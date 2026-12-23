#pragma once

#include <QJsonObject>
#include <QString>

namespace mixxx {
namespace qml {

/// Dual-storage helper for per-track DMX scene assignments.
///
/// Read priority:
///   1. Sidecar file `<dir>/<baseName>.dmx.json` next to the audio file
///   2. Embedded ID3v2 `TXXX:MIXXX_DMX_SCENE` frame (gzip + base64 JSON) in MP3
///   3. Local cache `<lightsDir>/track_scenes/<sha1>.dmx.json`
///
/// Write behavior:
///   Attempts to write BOTH the sidecar file next to the audio file AND (if MP3)
///   the embedded ID3v2 `TXXX:MIXXX_DMX_SCENE` frame. Falls back cleanly to the
///   local cache when Android blocks write access to the audio directory.
class DmxTrackStorage {
  public:
    static bool loadForTrack(
            const QString& audioFilePath,
            const QString& lightsDirectory,
            QJsonObject* outPayload,
            QString* outSource);

    static bool saveForTrack(
            const QString& audioFilePath,
            const QString& lightsDirectory,
            const QJsonObject& payload,
            QString* outSource,
            QString* outError);

    static QString sidecarPathForTrack(const QString& audioFilePath);
    static QString localCachePathForTrack(const QString& audioFilePath, const QString& lightsDirectory);
};

} // namespace qml
} // namespace mixxx
