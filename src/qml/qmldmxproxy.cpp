#include "qml/qmldmxproxy.h"

#include <QClipboard>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QStandardPaths>
#include <QXmlStreamReader>
#include <cmath>

#ifdef Q_OS_ANDROID
#include <QJniEnvironment>
#include <QJniObject>
#endif

#include "control/controlpotmeter.h"
#include "control/controlproxy.h"
#include "control/controlpushbutton.h"
#include "moc_qmldmxproxy.cpp"

namespace mixxx {
namespace qml {

namespace {
constexpr int kUniverseSize = 512;
constexpr int kMaxMidiScenes = 16;
constexpr int kTickIntervalMs = 40; // 25 Hz per dmx_engine_logic.json
constexpr quint16 kPcWsPort = 9999;
constexpr char kWsGuid[] = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
} // namespace

QmlDmxProxy::QmlDmxProxy(QObject* parent)
        : QObject(parent),
          m_universe(kUniverseSize, 0) {
#ifdef Q_OS_ANDROID
    m_lightsDirectory = QStringLiteral("/storage/emulated/0/Mixxx/lights");
#else
    m_lightsDirectory = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) +
            QStringLiteral("/Mixxx/lights");
#endif
    QDir().mkpath(m_lightsDirectory);

    QSettings settings;
    m_pcHost = settings.value(QStringLiteral("DMX/pcHost"), QStringLiteral("192.168.0.10")).toString();

    initDefaultLightingState();
    initControls();
    buildDefaultDemoScenes();

    // Auto-install bundled lighting files
    const QStringList bundledFiles = {
            QStringLiteral("show_luces.qxw"),
            QStringLiteral("custom_scenes.json"),
    };
    for (const QString& fname : bundledFiles) {
        const QString target = m_lightsDirectory + QLatin1Char('/') + fname;
        const QString bundled = QStringLiteral("assets:/lights/") + fname;
        if (QFile::exists(bundled)) {
            if (!QFile::exists(target) || fname == QLatin1String("show_luces.qxw")) {
                if (QFile::exists(target)) {
                    QFile::remove(target);
                }
                QFile::copy(bundled, target);
            }
        }
    }

    refreshProjects();
    const QString targetShow = m_lightsDirectory + QStringLiteral("/show_luces.qxw");
    if (QFile::exists(targetShow)) {
        loadProject(targetShow);
    }

    connect(&m_timer, &QTimer::timeout, this, &QmlDmxProxy::onTick);
    m_timer.start(kTickIntervalMs);

#ifdef Q_OS_ANDROID
    // Auto-connect uDMX at startup when physically attached (avoids prompting when absent).
    QTimer::singleShot(2500, this, [this]() {
        if (m_slaveMode || m_connected) {
            return;
        }
        QJniObject ctx = QNativeInterface::QAndroidApplication::context();
        const bool present = QJniObject::callStaticMethod<jboolean>(
                "org/mixxx/UdmxHelper",
                "isDevicePresent",
                "(Landroid/content/Context;)Z",
                ctx.object());
        if (present) {
            connectUdmx();
        }
    });
#endif
}

QmlDmxProxy::~QmlDmxProxy() {
    m_timer.stop();
    disconnectUdmx();
    disconnectPcWs();
}

QmlDmxProxy* QmlDmxProxy::create(QQmlEngine* pQmlEngine, [[maybe_unused]] QJSEngine* pJsEngine) {
    return new QmlDmxProxy(pQmlEngine);
}

void QmlDmxProxy::initDefaultLightingState() {
    // 6-Module Lighting Rack defaults matching lighting_rack_spec.json
    m_lightingState = QVariantMap{
            // 1. EQ COLOR
            {QStringLiteral("band_low_active"), 1},
            {QStringLiteral("band_mid_active"), 1},
            {QStringLiteral("band_high_active"), 0},
            {QStringLiteral("color_low"), 2},   // L: AZUL
            {QStringLiteral("color_mid"), 4},   // M: PLATINO
            {QStringLiteral("color_high"), 3},  // H: BLANCO
            {QStringLiteral("eq_tricolor_active"), 0},
            {QStringLiteral("dimmer_eq_dominant"), 0},
            // 2. DIMMER
            {QStringLiteral("vol_dimmer_enabled"), 1},
            {QStringLiteral("beat_transient_enabled"), 1},
            {QStringLiteral("invert_duck_active"), 0},
            {QStringLiteral("master_dimmer"), 1.0},
            {QStringLiteral("pump_depth"), 0.55},
            {QStringLiteral("dimmer_min"), 0.15},
            {QStringLiteral("dimmer_max"), 1.0},
            // 3. BEAT SYNC
            {QStringLiteral("rhythm_source"), 0},          // 0: GRID, 1: AUDIO
            {QStringLiteral("beat_divider"), 2},           // index into [1/8, 1/4, 1/2, 1, 2, 4, 8, 16, 32, 64] -> 2 BEATS
            {QStringLiteral("flash_head_color"), 2},       // 0:OFF, 1:BLANCO, 2:PLATINO, 3:ROJO, 4:VERDE, 5:AZUL, 6:ALTERNO
            {QStringLiteral("flash_heads_enabled"), 1},
            {QStringLiteral("flash_laser_red_enabled"), 0},
            {QStringLiteral("flash_laser_green_enabled"), 0},
            {QStringLiteral("sync_offset"), 0.5},          // 0.0..1.0 (-200..+200ms)
            // 4. TRANSPORT / MOTORES
            {QStringLiteral("motor_preset"), 4},           // 0..12 (4 = BOOMERANG 90)
            {QStringLiteral("pan_speed"), 2},              // 0..5
            {QStringLiteral("tilt_speed"), 2},             // 0..5
            {QStringLiteral("tilt_mode"), 0},              // 0..4
            {QStringLiteral("pan_direction"), 0},          // 0..1
            {QStringLiteral("motor_speed_mode"), 0},       // 0:BPM, 1:SEG
            {QStringLiteral("scratch_dvs_enabled"), 1},
            {QStringLiteral("scratch_fx_mode"), 1},        // 0:SOLO TILT, 1:FULL
            // 5. FX LIGHT
            {QStringLiteral("fx_reactive_enabled"), 1},
            {QStringLiteral("fx_palette"), 0},             // 0..5
            {QStringLiteral("fx_flash_speed"), 0},
            {QStringLiteral("fx_tilt_shake"), 0},
            {QStringLiteral("strobe_rate"), 0.0},
            // 6. ESCENAS & MASTER
            {QStringLiteral("current_scene"), 0},
            {QStringLiteral("scene_free_mode"), 1},        // SHOW MASTER ON (#00FF88)
            {QStringLiteral("fade_close_duration"), 2},    // 0:0s, 1:5s, 2:10s, 3:15s, 4:30s
            {QStringLiteral("hotcue_mode"), 1},            // 0..3
            {QStringLiteral("hotcue_color_source"), 0},    // 0:Pad, 1..4:RGBW, 5:Platino
    };
}

void QmlDmxProxy::initControls() {
    m_pBlackoutControl = std::make_unique<ControlPushButton>(
            ConfigKey(QStringLiteral("[DMX]"), QStringLiteral("blackout")));
    m_pBlackoutControl->setButtonMode(mixxx::control::ButtonMode::Toggle);
    connect(m_pBlackoutControl.get(), &ControlObject::valueChanged, this, [this](double v) {
        setBlackout(v > 0.0);
    });

    m_pStrobeControl = std::make_unique<ControlPushButton>(
            ConfigKey(QStringLiteral("[DMX]"), QStringLiteral("strobe")));
    connect(m_pStrobeControl.get(), &ControlObject::valueChanged, this, [this](double v) {
        setStrobe(v > 0.0);
    });

    m_pAutoBpmControl = std::make_unique<ControlPushButton>(
            ConfigKey(QStringLiteral("[DMX]"), QStringLiteral("auto_bpm")));
    m_pAutoBpmControl->setButtonMode(mixxx::control::ButtonMode::Toggle);
    connect(m_pAutoBpmControl.get(), &ControlObject::valueChanged, this, [this](double v) {
        setAutoBpm(v > 0.0);
    });

    m_pMasterDimmerControl = std::make_unique<ControlPotmeter>(
            ConfigKey(QStringLiteral("[DMX]"), QStringLiteral("master_dimmer")), 0.0, 1.0);
    m_pMasterDimmerControl->set(1.0);
    connect(m_pMasterDimmerControl.get(), &ControlObject::valueChanged, this, [this](double v) {
        setMasterDimmer(v);
    });

    m_sceneControls.reserve(kMaxMidiScenes);
    for (int i = 0; i < kMaxMidiScenes; ++i) {
        auto pBtn = std::make_unique<ControlPushButton>(
                ConfigKey(QStringLiteral("[DMX]"), QStringLiteral("scene_%1").arg(i + 1)));
        connect(pBtn.get(), &ControlObject::valueChanged, this, [this, i](double v) {
            if (v > 0.0) {
                triggerScene(i);
            }
        });
        m_sceneControls.push_back(std::move(pBtn));
    }

    m_pMasterBpm = std::make_unique<ControlProxy>(QStringLiteral("[Channel1]"), QStringLiteral("bpm"), this);
    m_pMainVu = std::make_unique<ControlProxy>(QStringLiteral("[Main]"), QStringLiteral("vu_meter"), this);
    m_pCh1Play = std::make_unique<ControlProxy>(QStringLiteral("[Channel1]"), QStringLiteral("play"), this);
    m_pCh1Beat = std::make_unique<ControlProxy>(QStringLiteral("[Channel1]"), QStringLiteral("beat_active"), this);
    m_pCh2Play = std::make_unique<ControlProxy>(QStringLiteral("[Channel2]"), QStringLiteral("play"), this);
    m_pCh2Beat = std::make_unique<ControlProxy>(QStringLiteral("[Channel2]"), QStringLiteral("beat_active"), this);
    m_pCh1EqLow = std::make_unique<ControlProxy>(QStringLiteral("[EqualizerRack1_[Channel1]_Effect1]"), QStringLiteral("parameter1"), this);
    m_pCh1EqMid = std::make_unique<ControlProxy>(QStringLiteral("[EqualizerRack1_[Channel1]_Effect1]"), QStringLiteral("parameter2"), this);
    m_pCh1EqHigh = std::make_unique<ControlProxy>(QStringLiteral("[EqualizerRack1_[Channel1]_Effect1]"), QStringLiteral("parameter3"), this);

    // HotCue LIFO proxies for Deck 1 & Deck 2 (pads 1..8)
    for (int ch = 1; ch <= 2; ++ch) {
        const QString grp = QStringLiteral("[Channel%1]").arg(ch);
        for (int pad = 1; pad <= 8; ++pad) {
            auto pHc = std::make_unique<ControlProxy>(grp, QStringLiteral("hotcue_%1_activate").arg(pad), this);
            pHc->connectValueChanged(this, [this, pad](double v) {
                dispatchHotCueLifo(pad, v > 0.0);
            });
            m_hotcueProxies.push_back(std::move(pHc));
        }
    }
}

void QmlDmxProxy::setStatus(const QString& text) {
    if (m_statusText != text) {
        m_statusText = text;
        emit statusChanged();
    }
}

void QmlDmxProxy::setPcHost(const QString& host) {
    if (m_pcHost != host) {
        m_pcHost = host;
        QSettings settings;
        settings.setValue(QStringLiteral("DMX/pcHost"), host);
        emit wsConnectionChanged();
    }
}

void QmlDmxProxy::setLightingParam(const QString& key, const QVariant& value) {
    if (m_slaveMode) {
        return;
    }
    if (m_lightingState.value(key) != value) {
        m_lightingState.insert(key, value);
        if (key == QLatin1String("master_dimmer")) {
            setMasterDimmer(value.toDouble());
        } else if (key == QLatin1String("eq_tricolor_active")) {
            setTricolorEq(value.toBool());
        } else if (key == QLatin1String("strobe_rate")) {
            setStrobe(value.toDouble() > 0.05);
        }
        emit lightingStateChanged();
        sendWsSyncState(QVariantMap{{key, value}});
    }
}

void QmlDmxProxy::cycleLightingParam(const QString& key, int maxStates) {
    if (m_slaveMode || maxStates <= 0) {
        return;
    }
    const int cur = m_lightingState.value(key).toInt();
    const int next = (cur + 1) % maxStates;
    setLightingParam(key, next);
}

void QmlDmxProxy::dispatchHotCueLifo(int pad1Based, bool pressed) {
    if (m_slaveMode || m_blackout) {
        return;
    }
    const int hcMode = m_lightingState.value(QStringLiteral("hotcue_mode"), 1).toInt();
    if (hcMode == 3) {
        m_hotcueFlashActive = false;
        return;
    }
    // LIFO Coalescing: always keep only the latest immediate state
    m_hotcueLastPad = pad1Based;
    m_hotcueFlashActive = pressed;
    if (pressed && hcMode == 2) {
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        if (now - m_lastMicroShakeMs >= 200) {
            m_lastMicroShakeMs = now;
            m_universe[0] = static_cast<char>(qBound(0, static_cast<quint8>(m_universe[0]) + 10, 255));
        }
    }
}

void QmlDmxProxy::applyColorByIndex(int colorIdx, QByteArray& out) const {
    // 0: Rojo, 1: Verde, 2: Azul, 3: Blanco, 4/5: Platino (Immutable CH11=152, RGBW=0)
    switch (colorIdx) {
    case 0:
        out[6] = static_cast<char>(255); out[7] = 0; out[8] = 0; out[9] = 0; out[10] = 0;
        break;
    case 1:
        out[6] = 0; out[7] = static_cast<char>(255); out[8] = 0; out[9] = 0; out[10] = 0;
        break;
    case 2:
        out[6] = 0; out[7] = 0; out[8] = static_cast<char>(255); out[9] = 0; out[10] = 0;
        break;
    case 3:
        out[6] = 0; out[7] = 0; out[8] = 0; out[9] = static_cast<char>(255); out[10] = 0;
        break;
    case 4:
    case 5:
    default:
        // Immutable Platinum rule: CH 11 = 152, RGBW CH 7-10 = 0
        out[6] = 0; out[7] = 0; out[8] = 0; out[9] = 0; out[10] = static_cast<char>(152);
        break;
    }
}

void QmlDmxProxy::buildDefaultDemoScenes() {
    m_playableFunctions.clear();
    m_functionsById.clear();

    auto addScene = [this](int id, const QString& name, const QList<DmxChannelValue>& vals) {
        DmxFunction fn;
        fn.id = id;
        fn.name = name;
        fn.isChaser = false;
        fn.values = vals;
        m_functionsById.insert(id, fn);
        m_playableFunctions.append(fn);
    };

    addScene(1, tr("All Full (Ch 1–10)"), {{5, 255}, {6, 255}, {7, 255}, {8, 255}, {9, 255}, {10, 0}});
    addScene(2, tr("Warm Red"), {{5, 255}, {6, 255}, {7, 0}, {8, 0}, {9, 0}, {10, 0}});
    addScene(3, tr("Neon Green"), {{5, 255}, {6, 0}, {7, 255}, {8, 0}, {9, 0}, {10, 0}});
    addScene(4, tr("Deep Blue"), {{5, 255}, {6, 0}, {7, 0}, {8, 255}, {9, 0}, {10, 0}});
    addScene(5, tr("Platino CH11"), {{5, 255}, {6, 0}, {7, 0}, {8, 0}, {9, 0}, {10, 152}});
    addScene(6, tr("Cyan Club"), {{5, 255}, {6, 0}, {7, 255}, {8, 255}, {9, 0}, {10, 0}});

    m_currentProjectName = tr("Built-in Presets");
    emit projectLoaded();
}

void QmlDmxProxy::connectUdmx() {
#ifdef Q_OS_ANDROID
    QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const bool ok = QJniObject::callStaticMethod<jboolean>(
            "org/mixxx/UdmxHelper",
            "connect",
            "(Landroid/content/Context;)Z",
            ctx.object());
    m_connected = ok;
    if (ok) {
        m_deviceName = QJniObject::callStaticMethod<jstring>(
                "org/mixxx/UdmxHelper",
                "deviceName")
                               .toString();
        setStatus(tr("uDMX connected: %1").arg(m_deviceName));
    } else {
        m_deviceName.clear();
        setStatus(tr("uDMX not found or awaiting USB permission"));
    }
    emit connectionChanged();
#else
    m_connected = false;
    m_deviceName = QStringLiteral("Desktop Stub");
    setStatus(tr("uDMX USB driver is Android-only"));
    emit connectionChanged();
#endif
}

void QmlDmxProxy::disconnectUdmx() {
#ifdef Q_OS_ANDROID
    QJniObject::callStaticMethod<void>("org/mixxx/UdmxHelper", "disconnect", "()V");
#endif
    if (m_connected || !m_deviceName.isEmpty()) {
        m_connected = false;
        m_deviceName.clear();
        emit connectionChanged();
        setStatus(tr("uDMX disconnected"));
    }
}

void QmlDmxProxy::connectPcWs(const QString& host) {
    disconnectPcWs();
    setPcHost(host.trimmed());
    if (m_pcHost.isEmpty()) {
        return;
    }
    m_wsHandshaked = false;
    m_wsConnected = false;
    m_wsRxBuffer.clear();

    m_pWsSocket = new QTcpSocket(this);
    connect(m_pWsSocket, &QTcpSocket::connected, this, [this]() {
        const QByteArray key = QByteArray("mixxxlightingwskey").toBase64();
        const QByteArray req =
                "GET /qlcplusWS HTTP/1.1\r\n"
                "Host: " + m_pcHost.toUtf8() + ":9999\r\n"
                "Upgrade: websocket\r\n"
                "Connection: Upgrade\r\n"
                "Sec-WebSocket-Key: " + key + "\r\n"
                "Sec-WebSocket-Version: 13\r\n\r\n";
        m_pWsSocket->write(req);
    });
    connect(m_pWsSocket, &QTcpSocket::readyRead, this, &QmlDmxProxy::onWsReadyRead);
    connect(m_pWsSocket, &QTcpSocket::disconnected, this, &QmlDmxProxy::onWsDisconnected);
    m_pWsSocket->connectToHost(m_pcHost, kPcWsPort);
    setStatus(tr("Connecting WS ws://%1:9999/qlcplusWS...").arg(m_pcHost));
}

void QmlDmxProxy::disconnectPcWs() {
    if (m_pWsSocket) {
        m_pWsSocket->abort();
        m_pWsSocket->deleteLater();
        m_pWsSocket = nullptr;
    }
    m_wsHandshaked = false;
    if (m_wsConnected) {
        m_wsConnected = false;
        emit wsConnectionChanged();
    }
}

void QmlDmxProxy::onWsReadyRead() {
    if (!m_pWsSocket) {
        return;
    }
    m_wsRxBuffer.append(m_pWsSocket->readAll());
    if (!m_wsHandshaked) {
        const int idx = m_wsRxBuffer.indexOf("\r\n\r\n");
        if (idx < 0) {
            return;
        }
        m_wsRxBuffer.remove(0, idx + 4);
        m_wsHandshaked = true;
        m_wsConnected = true;
        emit wsConnectionChanged();
        setStatus(tr("PC WS connected: ws://%1:9999/qlcplusWS").arg(m_pcHost));
        sendWsSyncState(m_lightingState);
    }

    for (const QByteArray& msg : decodeWsFrames(m_wsRxBuffer)) {
        const QJsonDocument doc = QJsonDocument::fromJson(msg);
        if (!doc.isObject()) {
            continue;
        }
        const QJsonObject obj = doc.object();
        if (obj.value(QStringLiteral("type")).toString() == QLatin1String("sync_state")) {
            const QJsonObject stateObj = obj.value(QStringLiteral("state")).toObject();
            bool changed = false;
            for (auto it = stateObj.constBegin(); it != stateObj.constEnd(); ++it) {
                const QVariant val = it.value().toVariant();
                if (m_lightingState.value(it.key()) != val) {
                    m_lightingState.insert(it.key(), val);
                    changed = true;
                }
            }
            if (changed) {
                emit lightingStateChanged();
            }
        }
    }
}

void QmlDmxProxy::onWsDisconnected() {
    m_wsHandshaked = false;
    if (m_wsConnected) {
        m_wsConnected = false;
        emit wsConnectionChanged();
        setStatus(tr("PC WS disconnected"));
    }
}

void QmlDmxProxy::sendWsSyncState(const QVariantMap& partial) {
    if (!m_wsConnected || !m_pWsSocket || !m_wsHandshaked) {
        return;
    }
    QJsonObject stateObj = QJsonObject::fromVariantMap(partial.isEmpty() ? m_lightingState : partial);
    QJsonObject msg{
            {QStringLiteral("type"), QStringLiteral("sync_state")},
            {QStringLiteral("state"), stateObj},
    };
    m_pWsSocket->write(encodeWsTextFrame(QJsonDocument(msg).toJson(QJsonDocument::Compact)));
}

QByteArray QmlDmxProxy::encodeWsTextFrame(const QByteArray& payload) {
    QByteArray frame;
    frame.append(static_cast<char>(0x81));
    const int len = payload.size();
    if (len < 126) {
        frame.append(static_cast<char>(len | 0x80)); // client-masked
    } else {
        frame.append(static_cast<char>(126 | 0x80));
        frame.append(static_cast<char>((len >> 8) & 0xFF));
        frame.append(static_cast<char>(len & 0xFF));
    }
    const char mask[4] = {0x12, 0x34, 0x56, 0x78};
    frame.append(mask, 4);
    for (int i = 0; i < len; ++i) {
        frame.append(static_cast<char>(payload[i] ^ mask[i % 4]));
    }
    return frame;
}

QList<QByteArray> QmlDmxProxy::decodeWsFrames(QByteArray& buffer) {
    QList<QByteArray> out;
    while (buffer.size() >= 2) {
        const quint8 b0 = static_cast<quint8>(buffer[0]);
        const quint8 b1 = static_cast<quint8>(buffer[1]);
        const bool masked = (b1 & 0x80) != 0;
        quint64 len = b1 & 0x7F;
        int offset = 2;
        if (len == 126) {
            if (buffer.size() < 4) break;
            len = (static_cast<quint8>(buffer[2]) << 8) | static_cast<quint8>(buffer[3]);
            offset = 4;
        }
        const int maskBytes = masked ? 4 : 0;
        if (static_cast<quint64>(buffer.size()) < static_cast<quint64>(offset + maskBytes) + len) {
            break;
        }
        QByteArray payload = buffer.mid(offset + maskBytes, static_cast<int>(len));
        if (masked) {
            for (int i = 0; i < payload.size(); ++i) {
                payload[i] = payload[i] ^ buffer[offset + (i % 4)];
            }
        }
        buffer.remove(0, offset + maskBytes + static_cast<int>(len));
        if ((b0 & 0x0F) == 0x01 || (b0 & 0x0F) == 0x00) {
            out.append(payload);
        }
    }
    return out;
}

void QmlDmxProxy::refreshProjects() {
    QDir dir(m_lightsDirectory);
    const QStringList files = dir.entryList({QStringLiteral("*.qxw")}, QDir::Files, QDir::Name);
    if (files != m_availableProjects) {
        m_availableProjects = files;
        emit projectsChanged();
    }
}

bool QmlDmxProxy::loadProject(const QString& filePath) {
    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly)) {
        setStatus(tr("Cannot open %1").arg(filePath));
        return false;
    }

    m_functionsById.clear();
    m_playableFunctions.clear();
    m_activeSceneIndex = -1;

    QXmlStreamReader xml(&file);
    DmxFunction currentFn;
    bool inFunction = false;
    bool inStep = false;
    int currentStepHold = 500;
    bool inFixtureVal = false;

    while (!xml.atEnd()) {
        xml.readNext();
        if (xml.isStartElement()) {
            const auto name = xml.name();
            if (name == QLatin1String("Function")) {
                const auto attrs = xml.attributes();
                const QString type = attrs.value(QStringLiteral("Type")).toString();
                if (type == QLatin1String("Scene") || type == QLatin1String("Chaser")) {
                    inFunction = true;
                    currentFn = DmxFunction{};
                    currentFn.id = attrs.value(QStringLiteral("ID")).toInt();
                    currentFn.name = attrs.value(QStringLiteral("Name")).toString();
                    currentFn.isChaser = (type == QLatin1String("Chaser"));
                }
            } else if (inFunction && !currentFn.isChaser && name == QLatin1String("FixtureVal")) {
                inFixtureVal = true;
            } else if (inFunction && currentFn.isChaser && name == QLatin1String("Step")) {
                inStep = true;
                currentStepHold = xml.attributes().value(QStringLiteral("Hold")).toInt();
                if (currentStepHold <= 0) {
                    currentStepHold = 500;
                }
            }
        } else if (xml.isCharacters() && inFunction) {
            if (inFixtureVal) {
                const QString text = xml.text().toString().trimmed();
                const QStringList parts = text.split(QLatin1Char(','), Qt::SkipEmptyParts);
                for (int i = 0; i + 1 < parts.size(); i += 2) {
                    const int ch = parts[i].toInt();
                    const int val = qBound(0, parts[i + 1].toInt(), 255);
                    if (ch >= 0 && ch < kUniverseSize) {
                        currentFn.values.append({ch, static_cast<quint8>(val)});
                    }
                }
            } else if (inStep) {
                const int sceneId = xml.text().toString().trimmed().toInt();
                currentFn.steps.append({sceneId, currentStepHold});
            }
        } else if (xml.isEndElement()) {
            const auto name = xml.name();
            if (name == QLatin1String("FixtureVal")) {
                inFixtureVal = false;
            } else if (name == QLatin1String("Step")) {
                inStep = false;
            } else if (name == QLatin1String("Function") && inFunction) {
                inFunction = false;
                m_functionsById.insert(currentFn.id, currentFn);
                if (!currentFn.name.startsWith(QLatin1String("[Step]"))) {
                    m_playableFunctions.append(currentFn);
                }
            }
        }
    }

    if (m_playableFunctions.isEmpty()) {
        buildDefaultDemoScenes();
        return false;
    }

    m_currentProjectName = QFileInfo(filePath).fileName();
    emit projectLoaded();
    emit activeSceneChanged();
    setStatus(tr("Loaded %1 (%2 scenes)").arg(m_currentProjectName).arg(m_playableFunctions.size()));
    return true;
}

QVariantList QmlDmxProxy::scenes() const {
    QVariantList list;
    list.reserve(m_playableFunctions.size());
    for (int i = 0; i < m_playableFunctions.size(); ++i) {
        const auto& fn = m_playableFunctions[i];
        QString category = QStringLiteral("party");
        QString accent = QStringLiteral("#00E5FF");
        const QString lower = fn.name.toLower();
        if (lower.contains(QLatin1String("color")) || lower.contains(QLatin1String("rojo")) ||
                lower.contains(QLatin1String("azul")) || lower.contains(QLatin1String("verde")) ||
                lower.contains(QLatin1String("blanco")) || lower.contains(QLatin1String("platino"))) {
            category = QStringLiteral("color");
            accent = QStringLiteral("#FF3D57");
        } else if (lower.contains(QLatin1String("laser")) || lower.contains(QLatin1String("láser")) ||
                lower.contains(QLatin1String("strobo"))) {
            category = QStringLiteral("laser");
            accent = QStringLiteral("#00FF88");
        } else if (lower.contains(QLatin1String("pan")) || lower.contains(QLatin1String("tilt")) ||
                lower.contains(QLatin1String("tambor")) || lower.contains(QLatin1String("boomerang"))) {
            category = QStringLiteral("motion");
            accent = QStringLiteral("#FFD600");
        }

        QVariantMap item;
        item.insert(QStringLiteral("index"), i);
        item.insert(QStringLiteral("id"), fn.id);
        item.insert(QStringLiteral("name"), fn.name);
        item.insert(QStringLiteral("isChaser"), fn.isChaser);
        item.insert(QStringLiteral("category"), category);
        item.insert(QStringLiteral("accent"), accent);
        list.append(item);
    }
    return list;
}

void QmlDmxProxy::triggerScene(int index) {
    if (index < 0 || index >= m_playableFunctions.size()) {
        return;
    }
    m_activeSceneIndex = index;
    m_chaserStepIndex = 0;
    m_lastStepMs = QDateTime::currentMSecsSinceEpoch();
    const auto& fn = m_playableFunctions[index];
    if (!fn.isChaser) {
        applySceneValues(fn, m_universe);
    } else if (!fn.steps.isEmpty() && m_functionsById.contains(fn.steps.first().sceneId)) {
        applySceneValues(m_functionsById.value(fn.steps.first().sceneId), m_universe);
    }
    setLightingParam(QStringLiteral("current_scene"), index);
    emit activeSceneChanged();
}

void QmlDmxProxy::captureCurrentScene() {
    if (m_slaveMode) {
        return;
    }
    DmxFunction fn;
    fn.id = m_playableFunctions.size() + 1000;
    fn.name = tr("Captura #%1").arg(m_playableFunctions.size() + 1);
    fn.isChaser = false;
    for (int ch = 0; ch < 17; ++ch) {
        fn.values.append({ch, static_cast<quint8>(m_universe[ch])});
    }
    m_functionsById.insert(fn.id, fn);
    m_playableFunctions.append(fn);
    m_activeSceneIndex = m_playableFunctions.size() - 1;
    saveCustomScenesJson();
    emit projectLoaded();
    emit activeSceneChanged();
    setStatus(tr("Escena capturada: %1").arg(fn.name));
}

void QmlDmxProxy::renameCurrentScene(const QString& newName) {
    const QString trimmed = newName.trimmed();
    if (trimmed.isEmpty() || m_activeSceneIndex < 0 || m_activeSceneIndex >= m_playableFunctions.size()) {
        return;
    }
    m_playableFunctions[m_activeSceneIndex].name = trimmed;
    const int id = m_playableFunctions[m_activeSceneIndex].id;
    if (m_functionsById.contains(id)) {
        m_functionsById[id].name = trimmed;
    }
    saveCustomScenesJson();
    emit projectLoaded();
    emit activeSceneChanged();
}

void QmlDmxProxy::createNewScene(const QString& name) {
    const QString trimmed = name.trimmed().isEmpty()
            ? tr("Escena %1").arg(m_playableFunctions.size() + 1)
            : name.trimmed();
    DmxFunction fn;
    fn.id = m_playableFunctions.size() + 2000;
    fn.name = trimmed;
    fn.isChaser = false;
    for (int ch = 0; ch < 17; ++ch) {
        fn.values.append({ch, static_cast<quint8>(m_universe[ch])});
    }
    m_functionsById.insert(fn.id, fn);
    m_playableFunctions.append(fn);
    m_activeSceneIndex = m_playableFunctions.size() - 1;
    saveCustomScenesJson();
    emit projectLoaded();
    emit activeSceneChanged();
}

void QmlDmxProxy::saveCustomScenesJson() {
    const QString path = m_lightsDirectory + QStringLiteral("/custom_scenes.json");
    QJsonObject rootObj;
    for (int i = 0; i < m_playableFunctions.size(); ++i) {
        const auto& fn = m_playableFunctions[i];
        QJsonObject sc;
        sc.insert(QStringLiteral("name"), fn.name);
        sc.insert(QStringLiteral("master_dimmer"), static_cast<int>(m_masterDimmer * 255.0));
        QJsonArray col{0, 0, 0, 0};
        for (const auto& cv : fn.values) {
            if (cv.channel >= 6 && cv.channel <= 9) {
                col[cv.channel - 6] = static_cast<int>(cv.value);
            }
        }
        sc.insert(QStringLiteral("color_low"), col);
        rootObj.insert(QString::number(i), sc);
    }
    QFile f(path);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(rootObj).toJson(QJsonDocument::Indented));
    }
}

void QmlDmxProxy::setManualChannel(int channel1Based, int value) {
    const int idx = channel1Based - 1;
    if (idx < 0 || idx >= kUniverseSize) {
        return;
    }
    m_activeSceneIndex = -1;
    m_universe[idx] = static_cast<char>(qBound(0, value, 255));
    emit activeSceneChanged();
}

void QmlDmxProxy::setBlackout(bool on) {
    if (m_blackout != on) {
        m_blackout = on;
        if (m_pBlackoutControl) {
            m_pBlackoutControl->set(on ? 1.0 : 0.0);
        }
        emit stateChanged();
    }
}

void QmlDmxProxy::setStrobe(bool on) {
    if (m_strobe != on) {
        m_strobe = on;
        if (m_pStrobeControl) {
            m_pStrobeControl->set(on ? 1.0 : 0.0);
        }
        emit stateChanged();
    }
}

void QmlDmxProxy::setAutoBpm(bool on) {
    if (m_autoBpm != on) {
        m_autoBpm = on;
        if (m_pAutoBpmControl) {
            m_pAutoBpmControl->set(on ? 1.0 : 0.0);
        }
        emit stateChanged();
    }
}

void QmlDmxProxy::setMasterDimmer(double val) {
    const double clamped = qBound(0.0, val, 1.0);
    if (!qFuzzyCompare(m_masterDimmer, clamped)) {
        m_masterDimmer = clamped;
        if (m_pMasterDimmerControl) {
            m_pMasterDimmerControl->set(clamped);
        }
        m_lightingState.insert(QStringLiteral("master_dimmer"), clamped);
        emit stateChanged();
    }
}

void QmlDmxProxy::setTricolorEq(bool on) {
    if (m_tricolorEq != on) {
        m_tricolorEq = on;
        m_lightingState.insert(QStringLiteral("eq_tricolor_active"), on ? 1 : 0);
        emit stateChanged();
        emit lightingStateChanged();
    }
}

void QmlDmxProxy::setMotorActive(bool on) {
    if (m_motorActive != on) {
        m_motorActive = on;
        emit stateChanged();
    }
}

void QmlDmxProxy::setSlaveMode(bool on) {
    if (m_slaveMode != on) {
        m_slaveMode = on;
        if (m_slaveMode) {
            m_universe.fill(0);
            disconnectUdmx();
            disconnectPcWs();
        }
        emit stateChanged();
    }
}

void QmlDmxProxy::triggerPlatinum() {
    if (m_slaveMode) {
        return;
    }
    m_activeSceneIndex = -1;
    // Immutable Platinum rule: CH 11 (idx 10) = 152, RGBW CH 7-10 (idx 6..9) = 0
    m_universe[6] = 0;
    m_universe[7] = 0;
    m_universe[8] = 0;
    m_universe[9] = 0;
    m_universe[10] = static_cast<char>(152);
    if (static_cast<quint8>(m_universe[5]) == 0) {
        m_universe[5] = static_cast<char>(255);
    }
    emit activeSceneChanged();
}

bool QmlDmxProxy::loadCustomScenesJson() {
    QString path = m_lightsDirectory + QStringLiteral("/custom_scenes.json");
    if (!QFile::exists(path)) {
        const QString bundled = QStringLiteral("assets:/lights/custom_scenes.json");
        if (QFile::exists(bundled)) {
            QFile::copy(bundled, path);
        } else {
            return false;
        }
    }

    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        return false;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    if (!doc.isObject()) {
        return false;
    }

    const QJsonObject rootObj = doc.object();
    m_playableFunctions.clear();
    m_functionsById.clear();
    m_activeSceneIndex = -1;

    auto parseColor = [](const QJsonValue& val, int& r, int& g, int& b, int& w) {
        if (val.isArray()) {
            const QJsonArray arr = val.toArray();
            r = arr.size() > 0 ? arr[0].toInt() : 0;
            g = arr.size() > 1 ? arr[1].toInt() : 0;
            b = arr.size() > 2 ? arr[2].toInt() : 0;
            w = arr.size() > 3 ? arr[3].toInt() : 0;
        } else if (val.isObject()) {
            const QJsonObject o = val.toObject();
            r = o.value(QStringLiteral("r")).toInt();
            g = o.value(QStringLiteral("g")).toInt();
            b = o.value(QStringLiteral("b")).toInt();
            w = o.value(QStringLiteral("w")).toInt();
        }
    };

    int idCounter = 0;
    for (auto it = rootObj.constBegin(); it != rootObj.constEnd(); ++it) {
        if (!it.value().isObject()) {
            continue;
        }
        const QJsonObject sc = it.value().toObject();
        DmxFunction fn;
        fn.id = idCounter++;
        fn.name = sc.value(QStringLiteral("name")).toString(QStringLiteral("Scene %1").arg(it.key()));
        fn.isChaser = false;

        int r = 0, g = 0, b = 0, w = 0;
        parseColor(sc.value(QStringLiteral("color_low")), r, g, b, w);
        if (r == 0 && g == 0 && b == 0 && w == 0) {
            parseColor(sc.value(QStringLiteral("color_mid")), r, g, b, w);
        }

        const int dimmer = sc.value(QStringLiteral("master_dimmer")).toInt(255);
        const int strobe = sc.value(QStringLiteral("strobe_rate")).toInt(0);
        const bool laserR = sc.value(QStringLiteral("flash_laser_red_enabled")).toBool(false);
        const bool laserG = sc.value(QStringLiteral("flash_laser_green_enabled")).toBool(false);

        fn.values.append({5, static_cast<quint8>(qBound(0, dimmer, 255))});
        fn.values.append({6, static_cast<quint8>(qBound(0, r, 255))});
        fn.values.append({7, static_cast<quint8>(qBound(0, g, 255))});
        fn.values.append({8, static_cast<quint8>(qBound(0, b, 255))});
        fn.values.append({9, static_cast<quint8>(qBound(0, w, 255))});
        fn.values.append({10, static_cast<quint8>(0)});
        fn.values.append({11, static_cast<quint8>(laserR ? 255 : 0)});
        fn.values.append({12, static_cast<quint8>(laserG ? 255 : 0)});
        if (strobe > 0) {
            fn.values.append({14, static_cast<quint8>(qBound(0, strobe, 255))});
        }

        m_functionsById.insert(fn.id, fn);
        m_playableFunctions.append(fn);
    }

    m_currentProjectName = QStringLiteral("custom_scenes.json");
    emit projectLoaded();
    emit activeSceneChanged();
    setStatus(tr("Loaded custom_scenes.json (%1 scenes)").arg(m_playableFunctions.size()));
    return true;
}

void QmlDmxProxy::copyLightsPathToClipboard() {
    if (QClipboard* cb = QGuiApplication::clipboard()) {
        cb->setText(m_lightsDirectory);
        setStatus(tr("Copied path: %1").arg(m_lightsDirectory));
    }
}

void QmlDmxProxy::applySceneValues(const DmxFunction& fn, QByteArray& universe) {
    for (const auto& cv : fn.values) {
        if (cv.channel >= 0 && cv.channel < kUniverseSize) {
            universe[cv.channel] = static_cast<char>(cv.value);
        }
    }
}

void QmlDmxProxy::onTick() {
    QByteArray out(kUniverseSize, 0);
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    const bool showMaster = m_lightingState.value(QStringLiteral("scene_free_mode"), 1).toInt() > 0;

    // Sample audio & beat state from Mixxx engine
    const double vu = m_pMainVu ? qBound(0.0, m_pMainVu->get(), 1.0) : 0.0;
    m_vuEnvFast = m_vuEnvFast * 0.6 + vu * 0.4;
    m_vuEnvSlow = m_vuEnvSlow * 0.92 + vu * 0.08;
    const bool beatActive = (m_pCh1Play && m_pCh1Play->get() > 0.0 && m_pCh1Beat && m_pCh1Beat->get() > 0.5) ||
            (m_pCh2Play && m_pCh2Play->get() > 0.0 && m_pCh2Beat && m_pCh2Beat->get() > 0.5);
    const bool transientBeat = (m_vuEnvFast - m_vuEnvSlow) > 0.14;
    const bool useAudioSource = m_lightingState.value(QStringLiteral("rhythm_source"), 0).toInt() == 1;
    const bool rawBeat = useAudioSource ? transientBeat : (beatActive || transientBeat);

    if (rawBeat && !m_prevBeatActive) {
        ++m_beatCounter;
        static const int kDividers[] = {1, 1, 1, 1, 2, 4, 8, 16, 32, 64, 1};
        const int divIdx = qBound(0, m_lightingState.value(QStringLiteral("beat_divider"), 4).toInt(), 10);
        if (m_beatCounter % kDividers[divIdx] == 0) {
            m_beatFlashUntilMs = now + 110;
        }
    }
    m_prevBeatActive = rawBeat;
    const bool inBeatFlash = (now < m_beatFlashUntilMs);

    const bool anyDeckPlaying = (m_pCh1Play && m_pCh1Play->get() > 0.0) ||
            (m_pCh2Play && m_pCh2Play->get() > 0.0);
    if (anyDeckPlaying) {
        m_lastMusicPlayingMs = now;
    }

    if (m_slaveMode || m_blackout || !showMaster) {
        // Slave mode, blackout, or SHOW MASTER OFF -> park motors centered and zero dimmer/RGBW
        out[0] = static_cast<char>(128);
        out[2] = static_cast<char>(64);
        out[4] = static_cast<char>(64);
    } else {
        if (m_activeSceneIndex >= 0 && m_activeSceneIndex < m_playableFunctions.size()) {
            const auto& fn = m_playableFunctions[m_activeSceneIndex];
            if (fn.isChaser && !fn.steps.isEmpty()) {
                const auto& step = fn.steps[m_chaserStepIndex % fn.steps.size()];
                int holdMs = step.holdMs;
                if (m_autoBpm && m_pMasterBpm) {
                    const double bpm = m_pMasterBpm->get();
                    if (bpm > 30.0) {
                        holdMs = qRound(60000.0 / bpm);
                    }
                }
                if (now - m_lastStepMs >= qMax(50, holdMs)) {
                    m_chaserStepIndex = (m_chaserStepIndex + 1) % fn.steps.size();
                    m_lastStepMs = now;
                    const auto& curStep = fn.steps[m_chaserStepIndex % fn.steps.size()];
                    if (m_functionsById.contains(curStep.sceneId)) {
                        applySceneValues(m_functionsById.value(curStep.sceneId), m_universe);
                    }
                }
            }
        }
        out = m_universe;

        // 1. Motor Loop (25 Hz) matching dmx_engine_logic.json
        const int motorPreset = m_lightingState.value(QStringLiteral("motor_preset"), 4).toInt();
        const int panSpeedIdx = qBound(0, m_lightingState.value(QStringLiteral("pan_speed"), 2).toInt(), 5);
        const int tiltSpeedIdx = qBound(0, m_lightingState.value(QStringLiteral("tilt_speed"), 2).toInt(), 5);
        const int tiltMode = m_lightingState.value(QStringLiteral("tilt_mode"), 0).toInt();
        const int panDir = m_lightingState.value(QStringLiteral("pan_direction"), 0).toInt() == 1 ? -1 : 1;

        static const double kSpeedMult[] = {0.015, 0.03, 0.055, 0.09, 0.14, 0.22};
        static const double kPresetSpan[] = {5, 10, 15, 45, 90, 180, 360, 1, 3, 5, 10, 540, 0};
        const double spanDeg = kPresetSpan[qBound(0, motorPreset, 12)];

        if ((anyDeckPlaying || m_motorActive) && motorPreset != 12 && spanDeg > 0.0) {
            const double panAmp = qBound(0.0, (spanDeg / 540.0) * 127.0, 127.0);
            const double tiltAmp = qBound(0.0, (spanDeg / 270.0) * 90.0, 110.0);
            m_motorPhase += kSpeedMult[panSpeedIdx] * panDir;
            const double tiltPhase = m_motorPhase * (kSpeedMult[tiltSpeedIdx] / kSpeedMult[panSpeedIdx]);

            if (motorPreset >= 7 && motorPreset <= 10) {
                // Robot stepped presets
                const double stepVal = (motorPreset == 7 ? 1 : (motorPreset == 8 ? 3 : (motorPreset == 9 ? 5 : 10)));
                const int quantized = static_cast<int>(std::round((128.0 + 100.0 * std::sin(m_motorPhase)) / stepVal) * stepVal);
                out[0] = static_cast<char>(qBound(0, quantized, 255));
            } else if (tiltMode != 2 && tiltMode != 4) {
                out[0] = static_cast<char>(qBound(0, static_cast<int>(128.0 + panAmp * std::sin(m_motorPhase)), 255));
            }

            if (tiltMode == 0 || tiltMode == 2) {
                // Opuesto
                out[2] = static_cast<char>(qBound(0, static_cast<int>(128.0 + tiltAmp * std::cos(tiltPhase)), 255));
                out[4] = static_cast<char>(qBound(0, static_cast<int>(128.0 - tiltAmp * std::cos(tiltPhase)), 255));
            } else if (tiltMode == 1 || tiltMode == 4) {
                // Simetrico
                const int tv = qBound(0, static_cast<int>(128.0 + tiltAmp * std::cos(tiltPhase)), 255);
                out[2] = static_cast<char>(tv);
                out[4] = static_cast<char>(tv);
            } else {
                // Tilt Fijo
                out[2] = static_cast<char>(64);
                out[4] = static_cast<char>(64);
            }
        } else {
            // Music stopped or motor stopped -> centered rest position
            out[0] = static_cast<char>(128);
            out[2] = static_cast<char>(64);
            out[4] = static_cast<char>(64);
        }

        // 2. EQ & Color (3-Band reactive or Tricolor)
        const bool bandLowOn = m_lightingState.value(QStringLiteral("band_low_active"), 1).toInt() > 0;
        const bool bandMidOn = m_lightingState.value(QStringLiteral("band_mid_active"), 1).toInt() > 0;
        const bool bandHighOn = m_lightingState.value(QStringLiteral("band_high_active"), 0).toInt() > 0;
        const bool eqTricolor = m_tricolorEq || m_lightingState.value(QStringLiteral("eq_tricolor_active"), 0).toInt() > 0;

        if (eqTricolor) {
            const double eqL = m_pCh1EqLow ? qBound(0.0, m_pCh1EqLow->get(), 1.0) : 0.7;
            const double eqM = m_pCh1EqMid ? qBound(0.0, m_pCh1EqMid->get(), 1.0) : 0.7;
            const double eqH = m_pCh1EqHigh ? qBound(0.0, m_pCh1EqHigh->get(), 1.0) : 0.7;
            out[5] = static_cast<char>(255);
            out[6] = bandLowOn ? static_cast<char>(qBound(0, static_cast<int>(255.0 * vu * eqL), 255)) : 0;
            out[7] = bandMidOn ? static_cast<char>(qBound(0, static_cast<int>(255.0 * vu * eqM), 255)) : 0;
            out[8] = bandHighOn ? static_cast<char>(qBound(0, static_cast<int>(255.0 * vu * eqH), 255)) : 0;
            out[9] = 0;
            out[10] = 0;
        }

        // 3. Beat Sync Flash & Lasers
        if (inBeatFlash) {
            if (m_lightingState.value(QStringLiteral("flash_heads_enabled"), 1).toInt() > 0) {
                const int fc = m_lightingState.value(QStringLiteral("flash_head_color"), 2).toInt();
                if (fc == 1) applyColorByIndex(3, out);      // Blanco
                else if (fc == 2) applyColorByIndex(4, out); // Platino CH11=152
                else if (fc == 3) applyColorByIndex(0, out); // Rojo
                else if (fc == 4) applyColorByIndex(1, out); // Verde
                else if (fc == 5) applyColorByIndex(2, out); // Azul
            }
            if (m_lightingState.value(QStringLiteral("flash_laser_red_enabled"), 0).toInt() > 0) {
                out[11] = static_cast<char>(255);
            }
            if (m_lightingState.value(QStringLiteral("flash_laser_green_enabled"), 0).toInt() > 0) {
                out[12] = static_cast<char>(255);
            }
        }

        // 4. HotCue LIFO Flash override
        if (m_hotcueFlashActive) {
            const int hcMode = m_lightingState.value(QStringLiteral("hotcue_mode"), 1).toInt();
            const int hcCol = m_lightingState.value(QStringLiteral("hotcue_color_source"), 0).toInt();
            const int colIdx = (hcCol == 0) ? ((m_hotcueLastPad - 1) % 5) : (hcCol - 1);
            applyColorByIndex(colIdx, out);
            out[5] = static_cast<char>(255);
            if (hcMode == 1) {
                out[11] = static_cast<char>(255);
                out[12] = static_cast<char>(255);
            }
        }

        // 5. Dimmer + Vol-Dimmer + Pump Depth + Stop Fade-Out
        double dimScale = m_masterDimmer;
        const double dimMin = m_lightingState.value(QStringLiteral("dimmer_min"), 0.15).toDouble();
        const double dimMax = m_lightingState.value(QStringLiteral("dimmer_max"), 1.0).toDouble();
        if (m_lightingState.value(QStringLiteral("vol_dimmer_enabled"), 1).toInt() > 0) {
            const double pump = m_lightingState.value(QStringLiteral("pump_depth"), 0.55).toDouble();
            const bool invertDuck = m_lightingState.value(QStringLiteral("invert_duck_active"), 0).toInt() > 0;
            double reactive = inBeatFlash ? (invertDuck ? dimMin : dimMax) : (dimMin + vu * (dimMax - dimMin) * pump);
            dimScale *= qBound(0.0, reactive, 1.0);
        }
        if (!anyDeckPlaying && m_lastMusicPlayingMs > 0) {
            static const double kFadeSecs[] = {0.0, 5.0, 10.0, 15.0, 30.0};
            const int fadeIdx = qBound(0, m_lightingState.value(QStringLiteral("fade_close_duration"), 0).toInt(), 4);
            const double fadeSec = kFadeSecs[fadeIdx];
            if (fadeSec > 0.0) {
                const double elapsedSec = static_cast<double>(now - m_lastMusicPlayingMs) / 1000.0;
                const double fadeScale = qBound(0.0, 1.0 - (elapsedSec / fadeSec), 1.0);
                dimScale *= fadeScale;
            }
        }

        // 6. Strobe
        const double strobeRate = m_lightingState.value(QStringLiteral("strobe_rate"), 0.0).toDouble();
        if (m_strobe || strobeRate > 0.05) {
            m_strobePhase = !m_strobePhase;
            if (!m_strobePhase) {
                out[5] = 0;
                out[6] = 0; out[7] = 0; out[8] = 0; out[9] = 0;
            }
            out[14] = static_cast<char>(qBound(0, static_cast<int>(strobeRate * 255.0), 255));
        }

        // Apply Dimmer to CH 6 and RGBW/Platino
        if (dimScale < 0.999) {
            out[5] = static_cast<char>(qRound(static_cast<quint8>(out[5]) * dimScale));
            for (int c = 6; c <= 9; ++c) {
                out[c] = static_cast<char>(qRound(static_cast<quint8>(out[c]) * dimScale));
            }
        }
        // Immutable Platinum enforcement: if CH 11 == 152, force RGBW CH 7-10 = 0
        if (static_cast<quint8>(out[10]) == 152) {
            out[6] = 0; out[7] = 0; out[8] = 0; out[9] = 0;
        }
    }

    // Update live fixture monitor (for UI & VJ Stage)
    const bool isPlat = static_cast<quint8>(out[10]) == 152;
    const int r = isPlat ? 210 : qMin(255, static_cast<quint8>(out[6]) + static_cast<quint8>(out[9]) / 2);
    const int g = isPlat ? 225 : qMin(255, static_cast<quint8>(out[7]) + static_cast<quint8>(out[9]) / 2);
    const int b = isPlat ? 255 : qMin(255, static_cast<quint8>(out[8]) + static_cast<quint8>(out[9]) / 2);
    const QString newColor = QStringLiteral("#%1%2%3")
                                     .arg(r, 2, 16, QLatin1Char('0'))
                                     .arg(g, 2, 16, QLatin1Char('0'))
                                     .arg(b, 2, 16, QLatin1Char('0'));
    const bool newLaserR = static_cast<quint8>(out[11]) > 0;
    const bool newLaserG = static_cast<quint8>(out[12]) > 0;
    const int newPan = static_cast<quint8>(out[0]);
    const int newTilt1 = static_cast<quint8>(out[2]);
    const int newTilt2 = static_cast<quint8>(out[4]);
    const double newDim = static_cast<quint8>(out[5]) / 255.0;

    if (newColor != m_liveColor || newLaserR != m_liveLaserRed || newLaserG != m_liveLaserGreen ||
            newPan != m_livePan || newTilt1 != m_liveTilt1 || newTilt2 != m_liveTilt2 ||
            isPlat != m_livePlatinum || inBeatFlash != m_liveBeatPulse ||
            !qFuzzyCompare(newDim, m_liveDimmer) || !qFuzzyCompare(vu, m_liveVu)) {
        m_liveColor = newColor;
        m_liveLaserRed = newLaserR;
        m_liveLaserGreen = newLaserG;
        m_livePan = newPan;
        m_liveTilt1 = newTilt1;
        m_liveTilt2 = newTilt2;
        m_liveDimmer = newDim;
        m_livePlatinum = isPlat;
        m_liveBeatPulse = inBeatFlash;
        m_liveVu = vu;
        emit universeChanged();
    }

#ifdef Q_OS_ANDROID
    if (!m_slaveMode && m_connected) {
        QJniEnvironment env;
        jbyteArray jArr = env->NewByteArray(kUniverseSize);
        if (jArr) {
            env->SetByteArrayRegion(jArr, 0, kUniverseSize,
                    reinterpret_cast<const jbyte*>(out.constData()));
            const jboolean sent = QJniObject::callStaticMethod<jboolean>(
                    "org/mixxx/UdmxHelper",
                    "sendUniverse",
                    "([B)Z",
                    jArr);
            env->DeleteLocalRef(jArr);
            if (!sent) {
                m_connected = false;
                m_deviceName.clear();
                emit connectionChanged();
                setStatus(tr("uDMX disconnected"));
            }
        }
    }
#endif
}

} // namespace qml
} // namespace mixxx
