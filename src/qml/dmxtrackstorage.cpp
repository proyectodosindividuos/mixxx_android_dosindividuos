#include "qml/dmxtrackstorage.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>

#include <id3v2tag.h>
#include <mpegfile.h>
#include <textidentificationframe.h>

namespace mixxx {
namespace qml {

namespace {

constexpr char kTxxxDescription[] = "MIXXX_DMX_SCENE";

bool isMp3File(const QString& filePath) {
    return filePath.endsWith(QLatin1String(".mp3"), Qt::CaseInsensitive);
}

bool readJsonFile(const QString& path, QJsonObject* outPayload) {
    if (!outPayload || path.isEmpty() || !QFile::exists(path)) {
        return false;
    }
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return false;
    }
    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject()) {
        return false;
    }
    *outPayload = doc.object();
    return true;
}

bool writeJsonFile(const QString& path, const QJsonObject& payload) {
    if (path.isEmpty()) {
        return false;
    }
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    const qint64 written = file.write(QJsonDocument(payload).toJson(QJsonDocument::Indented));
    file.close();
    return written > 0;
}

bool readMp3Txxx(const QString& filePath, QJsonObject* outPayload) {
    if (!outPayload || !isMp3File(filePath) || !QFile::exists(filePath)) {
        return false;
    }
    const QByteArray localPath = QFile::encodeName(filePath);
    TagLib::MPEG::File mpegFile(localPath.constData());
    if (!mpegFile.isValid() || !mpegFile.ID3v2Tag()) {
        return false;
    }
    const TagLib::ID3v2::FrameList frames = mpegFile.ID3v2Tag()->frameListMap()["TXXX"];
    const TagLib::String targetDesc(kTxxxDescription, TagLib::String::UTF8);
    for (TagLib::ID3v2::Frame* pFrame : frames) {
        auto* pTextFrame = dynamic_cast<TagLib::ID3v2::UserTextIdentificationFrame*>(pFrame);
        if (!pTextFrame || pTextFrame->description() != targetDesc) {
            continue;
        }
        const TagLib::StringList fields = pTextFrame->fieldList();
        if (fields.size() < 2) {
            continue;
        }
        const QByteArray b64 = QByteArray::fromStdString(fields[1].to8Bit(true));
        const QByteArray compressed = QByteArray::fromBase64(b64);
        const QByteArray raw = qUncompress(compressed);
        if (raw.isEmpty()) {
            continue;
        }
        QJsonParseError err;
        const QJsonDocument doc = QJsonDocument::fromJson(raw, &err);
        if (err.error == QJsonParseError::NoError && doc.isObject()) {
            *outPayload = doc.object();
            return true;
        }
    }
    return false;
}

bool writeMp3Txxx(const QString& filePath, const QJsonObject& payload) {
    if (!isMp3File(filePath) || !QFile::exists(filePath)) {
        return false;
    }
    const QByteArray raw = QJsonDocument(payload).toJson(QJsonDocument::Compact);
    const QByteArray compressed = qCompress(raw, 6);
    const QByteArray b64 = compressed.toBase64();

    const QByteArray localPath = QFile::encodeName(filePath);
    TagLib::MPEG::File mpegFile(localPath.constData());
    if (!mpegFile.isValid()) {
        return false;
    }
    TagLib::ID3v2::Tag* pTag = mpegFile.ID3v2Tag(true);
    if (!pTag) {
        return false;
    }

    const TagLib::String targetDesc(kTxxxDescription, TagLib::String::UTF8);
    TagLib::ID3v2::FrameList existing = pTag->frameListMap()["TXXX"];
    TagLib::ID3v2::UserTextIdentificationFrame* pTarget = nullptr;
    for (TagLib::ID3v2::Frame* pFrame : existing) {
        auto* pTextFrame = dynamic_cast<TagLib::ID3v2::UserTextIdentificationFrame*>(pFrame);
        if (pTextFrame && pTextFrame->description() == targetDesc) {
            pTarget = pTextFrame;
            break;
        }
    }
    if (!pTarget) {
        pTarget = new TagLib::ID3v2::UserTextIdentificationFrame(TagLib::String::UTF8);
        pTarget->setDescription(targetDesc);
        pTag->addFrame(pTarget);
    }
    pTarget->setText(TagLib::String(b64.constData(), TagLib::String::UTF8));
    return mpegFile.save();
}

} // namespace

QString DmxTrackStorage::sidecarPathForTrack(const QString& audioFilePath) {
    if (audioFilePath.isEmpty()) {
        return QString();
    }
    const QFileInfo fi(audioFilePath);
    return fi.absolutePath() + QLatin1Char('/') + fi.completeBaseName() + QStringLiteral(".dmx.json");
}

QString DmxTrackStorage::localCachePathForTrack(
        const QString& audioFilePath,
        const QString& lightsDirectory) {
    if (audioFilePath.isEmpty() || lightsDirectory.isEmpty()) {
        return QString();
    }
    const QFileInfo fi(audioFilePath);
    const QByteArray key = (fi.fileName() + QLatin1Char('|') + QString::number(fi.size())).toUtf8();
    const QString hash = QString::fromLatin1(
            QCryptographicHash::hash(key, QCryptographicHash::Sha1).toHex().left(16));
    return lightsDirectory + QStringLiteral("/track_scenes/") + hash + QStringLiteral(".dmx.json");
}

bool DmxTrackStorage::loadForTrack(
        const QString& audioFilePath,
        const QString& lightsDirectory,
        QJsonObject* outPayload,
        QString* outSource) {
    if (!outPayload) {
        return false;
    }
    if (outSource) {
        outSource->clear();
    }
    if (audioFilePath.isEmpty()) {
        return false;
    }

    // 1. Priority: Sidecar file <name>.dmx.json next to the audio file
    if (readJsonFile(sidecarPathForTrack(audioFilePath), outPayload)) {
        if (outSource) {
            *outSource = QStringLiteral("SIDECAR");
        }
        return true;
    }

    // 2. Fallback: Embedded ID3v2 TXXX:MIXXX_DMX_SCENE inside MP3
    if (readMp3Txxx(audioFilePath, outPayload)) {
        if (outSource) {
            *outSource = QStringLiteral("MP3");
        }
        return true;
    }

    // 3. Fallback: Local cache inside Mixxx lights dir
    if (readJsonFile(localCachePathForTrack(audioFilePath, lightsDirectory), outPayload)) {
        if (outSource) {
            *outSource = QStringLiteral("LOCAL");
        }
        return true;
    }

    return false;
}

bool DmxTrackStorage::saveForTrack(
        const QString& audioFilePath,
        const QString& lightsDirectory,
        const QJsonObject& payload,
        QString* outSource,
        QString* outError) {
    if (outSource) {
        outSource->clear();
    }
    if (outError) {
        outError->clear();
    }
    if (audioFilePath.isEmpty()) {
        if (outError) {
            *outError = QStringLiteral("No track loaded");
        }
        return false;
    }

    const bool sidecarOk = writeJsonFile(sidecarPathForTrack(audioFilePath), payload);
    const bool mp3Ok = isMp3File(audioFilePath) && writeMp3Txxx(audioFilePath, payload);

    if (sidecarOk && mp3Ok) {
        if (outSource) {
            *outSource = QStringLiteral("SIDECAR+MP3");
        }
        return true;
    }
    if (sidecarOk) {
        if (outSource) {
            *outSource = QStringLiteral("SIDECAR");
        }
        return true;
    }
    if (mp3Ok) {
        if (outSource) {
            *outSource = QStringLiteral("MP3");
        }
        return true;
    }

    // 3. Fallback: Local cache (Android scoped storage / read-only folder)
    if (writeJsonFile(localCachePathForTrack(audioFilePath, lightsDirectory), payload)) {
        if (outSource) {
            *outSource = QStringLiteral("LOCAL");
        }
        return true;
    }

    if (outError) {
        *outError = QStringLiteral("Could not write sidecar, MP3 tag, or local cache");
    }
    return false;
}

} // namespace qml
} // namespace mixxx
