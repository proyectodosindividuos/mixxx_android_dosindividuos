#include "qml/qmldmxproxy.h"

#include <QClipboard>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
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
constexpr int kTickIntervalMs = 30;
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

    initControls();
    buildDefaultDemoScenes();

    // Auto-install and load bundled show_luces.qxw so user needs zero manual setup
    const QString targetShow = m_lightsDirectory + QStringLiteral("/show_luces.qxw");
    const QString bundledShow = QStringLiteral("assets:/lights/show_luces.qxw");
    if (QFile::exists(bundledShow)) {
        if (QFile::exists(targetShow)) {
            QFile::remove(targetShow);
        }
        QFile::copy(bundledShow, targetShow);
    }

    refreshProjects();
    if (QFile::exists(targetShow)) {
        loadProject(targetShow);
    }

    connect(&m_timer, &QTimer::timeout, this, &QmlDmxProxy::onTick);
    m_timer.start(kTickIntervalMs);
}

QmlDmxProxy::~QmlDmxProxy() {
    m_timer.stop();
    disconnectUdmx();
}

QmlDmxProxy* QmlDmxProxy::create(QQmlEngine* pQmlEngine, [[maybe_unused]] QJSEngine* pJsEngine) {
    return new QmlDmxProxy(pQmlEngine);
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

    m_pMasterBpm = std::make_unique<ControlProxy>(
            QStringLiteral("[Channel1]"), QStringLiteral("bpm"), this);
}

void QmlDmxProxy::setStatus(const QString& text) {
    if (m_statusText != text) {
        m_statusText = text;
        emit statusChanged();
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

    addScene(1, tr("All Full (Ch 1–8)"), {{0, 255}, {1, 255}, {2, 255}, {3, 255}, {4, 255}, {5, 255}, {6, 255}, {7, 255}});
    addScene(2, tr("Warm Red"), {{0, 255}, {1, 255}, {2, 0}, {3, 0}});
    addScene(3, tr("Neon Green"), {{0, 255}, {1, 0}, {2, 255}, {3, 0}});
    addScene(4, tr("Deep Blue"), {{0, 255}, {1, 0}, {2, 0}, {3, 255}});
    addScene(5, tr("Fuchsia / UV"), {{0, 255}, {1, 255}, {2, 0}, {3, 180}});
    addScene(6, tr("Cyan Club"), {{0, 255}, {1, 0}, {2, 255}, {3, 255}});

    m_currentProjectName = tr("Built-in Presets (load .qxw)");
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
    QJniObject::callStaticMethod<void>(
            "org/mixxx/UdmxHelper",
            "disconnect");
#endif
    if (m_connected) {
        m_connected = false;
        m_deviceName.clear();
        emit connectionChanged();
    }
    setStatus(tr("uDMX disconnected"));
}

void QmlDmxProxy::refreshProjects() {
    QDir dir(m_lightsDirectory);
    QStringList files = dir.entryList(QStringList{QStringLiteral("*.qxw")}, QDir::Files, QDir::Name);
    if (files != m_availableProjects) {
        m_availableProjects = files;
        emit projectsChanged();
    }
}

bool QmlDmxProxy::loadProject(const QString& fileNameOrPath) {
    QString path = fileNameOrPath;
    if (!QFileInfo(path).isAbsolute()) {
        path = m_lightsDirectory + QStringLiteral("/") + fileNameOrPath;
    }
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        setStatus(tr("Could not open %1").arg(path));
        return false;
    }

    QHash<int, DmxFixture> fixtures;
    QHash<int, DmxFunction> functionsById;
    QList<DmxFunction> playable;

    QXmlStreamReader xml(&file);
    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement()) {
            continue;
        }
        const QStringView tag = xml.name();
        if (tag == QLatin1String("Fixture")) {
            DmxFixture fx;
            while (!(xml.isEndElement() && xml.name() == QLatin1String("Fixture")) && !xml.atEnd()) {
                xml.readNext();
                if (xml.isStartElement()) {
                    if (xml.name() == QLatin1String("ID")) {
                        fx.id = xml.readElementText().toInt();
                    } else if (xml.name() == QLatin1String("Name")) {
                        fx.name = xml.readElementText();
                    } else if (xml.name() == QLatin1String("Address")) {
                        fx.address = xml.readElementText().toInt();
                    } else if (xml.name() == QLatin1String("Channels")) {
                        fx.channels = xml.readElementText().toInt();
                    }
                }
            }
            fixtures.insert(fx.id, fx);
        } else if (tag == QLatin1String("Function")) {
            const auto attrs = xml.attributes();
            const QString type = attrs.value(QStringLiteral("Type")).toString();
            const int id = attrs.value(QStringLiteral("ID")).toInt();
            const QString name = attrs.value(QStringLiteral("Name")).toString();

            DmxFunction fn;
            fn.id = id;
            fn.name = name;
            fn.isChaser = (type == QLatin1String("Chaser"));

            while (!(xml.isEndElement() && xml.name() == QLatin1String("Function")) && !xml.atEnd()) {
                xml.readNext();
                if (xml.isStartElement()) {
                    if (!fn.isChaser && xml.name() == QLatin1String("FixtureVal")) {
                        const int fxId = xml.attributes().value(QStringLiteral("ID")).toInt();
                        const int baseAddr = fixtures.contains(fxId) ? fixtures.value(fxId).address : 0;
                        const QStringList tokens = xml.readElementText().split(QLatin1Char(','), Qt::SkipEmptyParts);
                        for (int i = 0; i + 1 < tokens.size(); i += 2) {
                            const int localCh = tokens[i].toInt();
                            const int val = qBound(0, tokens[i + 1].toInt(), 255);
                            const int dmxCh = baseAddr + localCh;
                            if (dmxCh >= 0 && dmxCh < kUniverseSize) {
                                fn.values.append({dmxCh, static_cast<quint8>(val)});
                            }
                        }
                    } else if (fn.isChaser && xml.name() == QLatin1String("Step")) {
                        DmxChaserStep step;
                        step.holdMs = qMax(50, xml.attributes().value(QStringLiteral("Hold")).toInt());
                        step.sceneId = xml.readElementText().toInt();
                        fn.steps.append(step);
                    }
                }
            }

            if (type == QLatin1String("Scene") || type == QLatin1String("Chaser")) {
                functionsById.insert(id, fn);
                // Skip internal QLC+ chaser step scenes (e.g. _S188_0) from the UI grid
                if (!name.startsWith(QLatin1String("_S"))) {
                    playable.append(fn);
                }
            }
        }
    }

    if (xml.hasError() || playable.isEmpty()) {
        setStatus(tr("No Scenes/Chasers found in %1").arg(QFileInfo(path).fileName()));
        return false;
    }

    m_fixtures = std::move(fixtures);
    m_functionsById = std::move(functionsById);
    m_playableFunctions = std::move(playable);
    m_activeSceneIndex = -1;
    m_chaserStepIndex = 0;
    m_currentProjectName = QFileInfo(path).fileName();

    setStatus(tr("Loaded %1 (%2 scenes/chasers)").arg(m_currentProjectName).arg(m_playableFunctions.size()));
    emit projectLoaded();
    emit activeSceneChanged();
    return true;
}

QVariantList QmlDmxProxy::scenes() const {
    QVariantList list;
    list.reserve(m_playableFunctions.size());
    for (int i = 0; i < m_playableFunctions.size(); ++i) {
        const auto& fn = m_playableFunctions[i];
        const QString lower = fn.name.toLower();
        QString category = QStringLiteral("other");
        QString accent = QStringLiteral("#00e5ff");

        if (fn.isChaser || lower.contains(QLatin1String("party"))) {
            category = QStringLiteral("party");
            accent = QStringLiteral("#ff9100");
        } else if (lower.contains(QLatin1String("laser"))) {
            category = QStringLiteral("laser");
            accent = lower.contains(QLatin1String("verde")) ? QStringLiteral("#00e676") : QStringLiteral("#ff1744");
        } else if (lower.contains(QLatin1String("pan")) || lower.contains(QLatin1String("tambor")) || lower.contains(QLatin1String("posicion"))) {
            category = QStringLiteral("motion");
            accent = QStringLiteral("#40c4ff");
        } else if (lower.contains(QLatin1String("color")) || lower.contains(QLatin1String("luz")) || lower.contains(QLatin1String("blackout")) || lower.contains(QLatin1String("full"))) {
            category = QStringLiteral("color");
            if (lower.contains(QLatin1String("rojo")) || lower.contains(QLatin1String("red"))) accent = QStringLiteral("#ff1744");
            else if (lower.contains(QLatin1String("verde")) || lower.contains(QLatin1String("green"))) accent = QStringLiteral("#00e676");
            else if (lower.contains(QLatin1String("azul")) || lower.contains(QLatin1String("blue"))) accent = QStringLiteral("#2979ff");
            else if (lower.contains(QLatin1String("amarillo")) || lower.contains(QLatin1String("yellow"))) accent = QStringLiteral("#ffea00");
            else if (lower.contains(QLatin1String("magenta")) || lower.contains(QLatin1String("fuchsia"))) accent = QStringLiteral("#ff00aa");
            else if (lower.contains(QLatin1String("cian")) || lower.contains(QLatin1String("cyan"))) accent = QStringLiteral("#00e5ff");
            else if (lower.contains(QLatin1String("blanca")) || lower.contains(QLatin1String("full"))) accent = QStringLiteral("#ffffff");
            else if (lower.contains(QLatin1String("blackout"))) accent = QStringLiteral("#546e7a");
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
    emit activeSceneChanged();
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
        emit stateChanged();
    }
}

void QmlDmxProxy::setTricolorEq(bool on) {
    if (m_tricolorEq != on) {
        m_tricolorEq = on;
        emit stateChanged();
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
    // Ensure shutter/dimmer CH 6 (idx 5) is open if zero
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

        fn.values.append({5, static_cast<quint8>(qBound(0, dimmer, 255))}); // CH 6 Dimmer
        fn.values.append({6, static_cast<quint8>(qBound(0, r, 255))});      // CH 7 R
        fn.values.append({7, static_cast<quint8>(qBound(0, g, 255))});      // CH 8 G
        fn.values.append({8, static_cast<quint8>(qBound(0, b, 255))});      // CH 9 B
        fn.values.append({9, static_cast<quint8>(qBound(0, w, 255))});      // CH 10 W
        fn.values.append({10, static_cast<quint8>(0)});                     // CH 11 Color Macro off
        fn.values.append({11, static_cast<quint8>(laserR ? 255 : 0)});      // CH 12 Laser R
        fn.values.append({12, static_cast<quint8>(laserG ? 255 : 0)});      // CH 13 Laser G
        if (strobe > 0) {
            fn.values.append({14, static_cast<quint8>(qBound(0, strobe, 255))}); // CH 15 Strobe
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

    if (m_slaveMode || m_blackout) {
        // out stays all zeroes (slave devices never output DMX)
    } else {
        if (m_activeSceneIndex >= 0 && m_activeSceneIndex < m_playableFunctions.size()) {
            const auto& fn = m_playableFunctions[m_activeSceneIndex];
            if (fn.isChaser && !fn.steps.isEmpty()) {
                const qint64 now = QDateTime::currentMSecsSinceEpoch();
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

        // 15 Hz Pan/Tilt oscillation motor
        if (m_motorActive) {
            m_motorPhase += 0.14;
            if (m_motorPhase > 6.28318530718) {
                m_motorPhase -= 6.28318530718;
            }
            const int pan = qBound(0, static_cast<int>(128.0 + 110.0 * std::sin(m_motorPhase)), 255);
            const int tilt1 = qBound(0, static_cast<int>(128.0 + 90.0 * std::cos(m_motorPhase)), 255);
            const int tilt2 = qBound(0, static_cast<int>(128.0 - 90.0 * std::cos(m_motorPhase)), 255);
            out[0] = static_cast<char>(pan);   // CH 1 Pan
            out[2] = static_cast<char>(tilt1); // CH 3 Tilt1
            out[4] = static_cast<char>(tilt2); // CH 5 Tilt2
        }

        // Auto-EQ Tricolor reactive RGB
        if (m_tricolorEq) {
            ControlObject* pVu = ControlObject::getControl(
                    ConfigKey(QStringLiteral("[Main]"), QStringLiteral("vu_meter")));
            const double vu = pVu ? qBound(0.0, pVu->get(), 1.0) : 0.5;
            const int r = qBound(0, static_cast<int>(255.0 * vu * (0.5 + 0.5 * std::sin(m_motorPhase * 1.5))), 255);
            const int g = qBound(0, static_cast<int>(255.0 * vu * (0.5 + 0.5 * std::sin(m_motorPhase * 1.5 + 2.094))), 255);
            const int b = qBound(0, static_cast<int>(255.0 * vu * (0.5 + 0.5 * std::sin(m_motorPhase * 1.5 + 4.188))), 255);
            out[5] = static_cast<char>(255); // CH 6 Dimmer open
            out[6] = static_cast<char>(r);
            out[7] = static_cast<char>(g);
            out[8] = static_cast<char>(b);
            out[9] = 0;
            out[10] = 0;
        }

        if (m_strobe) {
            m_strobePhase = !m_strobePhase;
            if (!m_strobePhase) {
                out.fill(0);
            }
        }

        if (m_masterDimmer < 0.999) {
            for (int i = 0; i < kUniverseSize; ++i) {
                const int v = static_cast<quint8>(out[i]);
                out[i] = static_cast<char>(qRound(v * m_masterDimmer));
            }
        }
    }

    // Update live fixture monitor (Ch 0=Pan, Ch 6=R, Ch 7=G, Ch 8=B, Ch 9=W, Ch 11=LaserR, Ch 12=LaserG)
    const int r = qMin(255, static_cast<quint8>(out[6]) + static_cast<quint8>(out[9]) / 2);
    const int g = qMin(255, static_cast<quint8>(out[7]) + static_cast<quint8>(out[9]) / 2);
    const int b = qMin(255, static_cast<quint8>(out[8]) + static_cast<quint8>(out[9]) / 2);
    const QString newColor = QStringLiteral("#%1%2%3")
                                     .arg(r, 2, 16, QLatin1Char('0'))
                                     .arg(g, 2, 16, QLatin1Char('0'))
                                     .arg(b, 2, 16, QLatin1Char('0'));
    const bool newLaserR = static_cast<quint8>(out[11]) > 0;
    const bool newLaserG = static_cast<quint8>(out[12]) > 0;
    const int newPan = static_cast<quint8>(out[0]);
    if (newColor != m_liveColor || newLaserR != m_liveLaserRed || newLaserG != m_liveLaserGreen || newPan != m_livePan) {
        m_liveColor = newColor;
        m_liveLaserRed = newLaserR;
        m_liveLaserGreen = newLaserG;
        m_livePan = newPan;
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
