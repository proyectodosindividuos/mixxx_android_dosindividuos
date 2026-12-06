#include "qml/qmlseratosyncproxy.h"

#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QtEndian>

#include "control/controlobject.h"
#include "moc_qmlseratosyncproxy.cpp"

namespace mixxx {
namespace qml {

QmlSeratoSyncProxy::QmlSeratoSyncProxy(QObject* parent)
        : QObject(parent) {
    loadFlipsDatabase();
    scanCrates();

    connect(&m_flipTimer, &QTimer::timeout, this, &QmlSeratoSyncProxy::onFlipTick);
}

QmlSeratoSyncProxy* QmlSeratoSyncProxy::create(QQmlEngine* pQmlEngine, [[maybe_unused]] QJSEngine* pJsEngine) {
    return new QmlSeratoSyncProxy(pQmlEngine);
}

QString QmlSeratoSyncProxy::normalizeKey(const QString& input) {
    QString out;
    out.reserve(input.size());
    for (const QChar ch : input.toLower()) {
        if (ch.isLetterOrNumber()) {
            out.append(ch);
        }
    }
    return out;
}

void QmlSeratoSyncProxy::loadFlipsDatabase() {
    const QStringList candidates = {
            QStringLiteral("/storage/emulated/0/Mixxx/serato_flips_data.json"),
            QStringLiteral("assets:/serato/serato_flips_data.json"),
    };
    for (const QString& path : candidates) {
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly)) {
            continue;
        }
        const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
        if (!doc.isObject()) {
            continue;
        }
        const QJsonObject root = doc.object();
        for (auto it = root.constBegin(); it != root.constEnd(); ++it) {
            const QJsonObject trackObj = it.value().toObject();
            const QJsonArray flipsArr = trackObj.value(QStringLiteral("flips")).toArray();
            QList<SeratoFlipEntry> entries;
            for (const QJsonValue& fv : flipsArr) {
                const QJsonObject fo = fv.toObject();
                SeratoFlipEntry entry;
                entry.slot = fo.value(QStringLiteral("slot")).toInt();
                entry.name = fo.value(QStringLiteral("name")).toString();
                entry.loop = fo.value(QStringLiteral("loop")).toBool();
                const QJsonArray acts = fo.value(QStringLiteral("actions")).toArray();
                for (const QJsonValue& av : acts) {
                    const QJsonObject ao = av.toObject();
                    SeratoFlipAction act;
                    act.sourceSec = ao.value(QStringLiteral("source_sec")).toDouble();
                    act.targetSec = ao.value(QStringLiteral("target_sec")).toDouble();
                    act.isJump = ao.value(QStringLiteral("is_jump")).toBool();
                    entry.actions.append(act);
                }
                entries.append(entry);
            }
            if (!entries.isEmpty()) {
                m_flipsDb.insert(it.key(), entries);
            }
        }
        break;
    }
}

SeratoCrate QmlSeratoSyncProxy::parseSeratoCrateFile(const QString& filePath) const {
    SeratoCrate crate;
    const QFileInfo fi(filePath);
    crate.sourcePath = filePath;
    crate.isSmartCrate = fi.suffix().compare(QStringLiteral("scrate"), Qt::CaseInsensitive) == 0;
    crate.name = fi.completeBaseName().replace(QStringLiteral("%%"), QStringLiteral(" ▸ "));

    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly)) {
        return crate;
    }
    const QByteArray data = file.readAll();
    const uchar* ptr = reinterpret_cast<const uchar*>(data.constData());
    const int total = data.size();

    auto parseRange = [&](auto& self, int offset, int end, bool insideOtrk) -> void {
        int pos = offset;
        while (pos + 8 <= end) {
            const QByteArray tag = data.mid(pos, 4);
            const quint32 len = qFromBigEndian<quint32>(ptr + pos + 4);
            const int start = pos + 8;
            const int chunkEnd = qMin(start + static_cast<int>(len), end);
            if (tag == "otrk") {
                self(self, start, chunkEnd, true);
            } else if (insideOtrk && tag == "ptrk") {
                QString decoded;
                for (int i = start; i + 1 < chunkEnd; i += 2) {
                    const ushort code = qFromBigEndian<ushort>(ptr + i);
                    if (code != 0) {
                        decoded.append(QChar(code));
                    }
                }
                if (!decoded.isEmpty()) {
                    crate.tracks.append(decoded);
                }
            } else if (tag == "ruli") {
                crate.isSmartCrate = true;
            }
            pos = chunkEnd;
        }
    };
    parseRange(parseRange, 0, total, false);
    return crate;
}

SeratoCrate QmlSeratoSyncProxy::parseM3u8File(const QString& filePath) const {
    SeratoCrate crate;
    const QFileInfo fi(filePath);
    crate.sourcePath = filePath;
    crate.name = fi.completeBaseName();

    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return crate;
    }
    while (!file.atEnd()) {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (!line.isEmpty() && !line.startsWith(QLatin1Char('#'))) {
            crate.tracks.append(line);
        }
    }
    return crate;
}

void QmlSeratoSyncProxy::loadAndroidCratesBundle(const QString& jsonPath) {
    QFile file(jsonPath);
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    const QJsonArray arr = doc.isArray()
            ? doc.array()
            : doc.object().value(QStringLiteral("crates")).toArray();
    for (const QJsonValue& val : arr) {
        const QJsonObject obj = val.toObject();
        SeratoCrate crate;
        crate.name = obj.value(QStringLiteral("name")).toString();
        crate.sourcePath = jsonPath;
        crate.isSmartCrate = obj.value(QStringLiteral("isSmartCrate")).toBool();
        const QJsonArray trkArr = obj.value(QStringLiteral("tracks")).toArray();
        for (const QJsonValue& tv : trkArr) {
            crate.tracks.append(tv.toString());
        }
        if (!crate.name.isEmpty()) {
            m_crates.append(crate);
        }
    }
}

void QmlSeratoSyncProxy::scanCrates() {
    m_crates.clear();

    const QStringList searchDirs = {
            QStringLiteral("/storage/emulated/0/Music/_Serato_/Subcrates"),
            QStringLiteral("/storage/emulated/0/Music/_Serato_/SmartCrates"),
            QStringLiteral("/storage/emulated/0/Mixxx/Serato"),
            QStringLiteral("/storage/emulated/0/Mixxx/DriveSync"),
            QStringLiteral("/storage/emulated/0/Music/DriveSync"),
    };

    for (const QString& dirPath : searchDirs) {
        QDir dir(dirPath);
        if (!dir.exists()) {
            continue;
        }
        const QString bundlePath = dirPath + QStringLiteral("/android_crates_bundle.json");
        if (QFile::exists(bundlePath)) {
            loadAndroidCratesBundle(bundlePath);
        }
        QDirIterator it(dirPath,
                QStringList{QStringLiteral("*.crate"), QStringLiteral("*.scrate"), QStringLiteral("*.m3u8"), QStringLiteral("*.m3u")},
                QDir::Files,
                QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString filePath = it.next();
            if (filePath.endsWith(QStringLiteral(".m3u8"), Qt::CaseInsensitive) ||
                    filePath.endsWith(QStringLiteral(".m3u"), Qt::CaseInsensitive)) {
                m_crates.append(parseM3u8File(filePath));
            } else {
                m_crates.append(parseSeratoCrateFile(filePath));
            }
        }
    }

    m_statusText = tr("%1 Serato/DriveSync crates • %2 Flips")
                           .arg(m_crates.size())
                           .arg(m_flipsDb.size());
    emit cratesChanged();
    emit statusChanged();
}

QVariantList QmlSeratoSyncProxy::crates() const {
    QVariantList list;
    list.reserve(m_crates.size());
    for (int i = 0; i < m_crates.size(); ++i) {
        const auto& c = m_crates[i];
        QVariantMap item;
        item.insert(QStringLiteral("index"), i);
        item.insert(QStringLiteral("name"), c.name);
        item.insert(QStringLiteral("count"), c.tracks.size());
        item.insert(QStringLiteral("isSmart"), c.isSmartCrate);
        list.append(item);
    }
    return list;
}

void QmlSeratoSyncProxy::selectCrate(int index) {
    if (index < 0 || index >= m_crates.size()) {
        return;
    }
    const auto& c = m_crates[index];
    m_currentCrateName = c.name;
    m_currentTracks.clear();
    for (const QString& path : c.tracks) {
        QVariantMap item;
        const QFileInfo fi(path);
        item.insert(QStringLiteral("title"), fi.completeBaseName());
        item.insert(QStringLiteral("path"), path);
        m_currentTracks.append(item);
    }
    emit currentCrateChanged();
}

QVariantList QmlSeratoSyncProxy::getFlipsForTitle(const QString& titleOrFile) const {
    QVariantList list;
    const QString key = normalizeKey(titleOrFile);
    if (!m_flipsDb.contains(key)) {
        return list;
    }
    for (const auto& entry : m_flipsDb.value(key)) {
        QVariantMap item;
        item.insert(QStringLiteral("slot"), entry.slot);
        item.insert(QStringLiteral("name"), entry.name);
        item.insert(QStringLiteral("loop"), entry.loop);
        list.append(item);
    }
    return list;
}

void QmlSeratoSyncProxy::triggerFlip(int deck, int slot, const QString& titleOrFile) {
    const QString key = normalizeKey(titleOrFile);
    if (!m_flipsDb.contains(key)) {
        return;
    }
    for (const auto& entry : m_flipsDb.value(key)) {
        if (entry.slot == slot) {
            ActiveFlip af;
            af.active = true;
            af.entry = entry;
            af.lastPosSec = -1.0;
            m_activeFlips.insert(deck, af);
            if (!m_flipTimer.isActive()) {
                m_flipTimer.start(33);
            }
            emit flipStateChanged();
            return;
        }
    }
}

void QmlSeratoSyncProxy::stopFlip(int deck) {
    if (m_activeFlips.remove(deck) > 0) {
        if (m_activeFlips.isEmpty()) {
            m_flipTimer.stop();
        }
        emit flipStateChanged();
    }
}

bool QmlSeratoSyncProxy::isFlipActive(int deck) const {
    return m_activeFlips.value(deck).active;
}

void QmlSeratoSyncProxy::onFlipTick() {
    for (auto it = m_activeFlips.begin(); it != m_activeFlips.end(); ++it) {
        if (!it->active) {
            continue;
        }
        const QString group = QStringLiteral("[Channel%1]").arg(it.key());
        const double play = ControlObject::get(ConfigKey(group, QStringLiteral("play")));
        if (play <= 0.0) {
            continue;
        }
        const double duration = ControlObject::get(ConfigKey(group, QStringLiteral("duration")));
        const double normPos = ControlObject::get(ConfigKey(group, QStringLiteral("playposition")));
        if (duration <= 0.0) {
            continue;
        }
        const double curSec = normPos * duration;
        for (const auto& act : it->entry.actions) {
            if (act.isJump && it->lastPosSec >= 0.0 && it->lastPosSec < act.sourceSec && curSec >= act.sourceSec) {
                ControlObject::set(ConfigKey(group, QStringLiteral("playposition")),
                        qBound(0.0, act.targetSec / duration, 1.0));
                it->lastPosSec = act.targetSec;
                break;
            }
        }
        it->lastPosSec = curSec;
    }
}

} // namespace qml
} // namespace mixxx
