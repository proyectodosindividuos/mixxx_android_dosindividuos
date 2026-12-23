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
#include <algorithm>
#include <array>
#include <cmath>
#include <functional>

#ifdef Q_OS_ANDROID
#include <QJniEnvironment>
#include <QJniObject>
#endif

#include "control/controlpotmeter.h"
#include "control/controlproxy.h"
#include "control/controlpushbutton.h"
#include "mixer/playerinfo.h"
#include "moc_qmldmxproxy.cpp"
#include "qml/dmxtrackstorage.h"
#include "track/track.h"

namespace mixxx {
namespace qml {

namespace {
constexpr int kUniverseSize = 512;
constexpr int kMaxMidiScenes = 16;
constexpr int kTickIntervalMs = 40; // 25 Hz per dmx_engine_logic.json
constexpr quint16 kPcWsPort = 9999;
constexpr int kBankVersion = 2;
constexpr double kTwoPi = 6.283185307179586;
constexpr double kPanUnitsPerDeg = 255.0 / 540.0;
constexpr double kTiltUnitsPerDeg = 255.0 / 270.0;
// Motor cycle length in beats, index 0..7 => 64B, 32B, 16B, 8B, 4B, 2B, 1B, 1/2B
constexpr double kBeatsTable[8] = {64.0, 32.0, 16.0, 8.0, 4.0, 2.0, 1.0, 0.5};
// 17CH moving head map (0-based): see res/lights/Generic-Moving-Head-17CH-DualTilt-Laser.json
constexpr int kChPan = 0;
constexpr int kChTilt1 = 1;
constexpr int kChTilt2 = 2;
constexpr int kChSpeed = 3;
constexpr int kChDimmer = 4;
constexpr int kChStrobe = 5;
constexpr int kChRed = 6;
constexpr int kChGreen = 7;
constexpr int kChBlue = 8;
constexpr int kChWhite = 9;
constexpr int kChPlatinum = 10;
constexpr int kChLaserRed = 11;
constexpr int kChLaserGreen = 12;
constexpr int kChMacroLight = 13; // always 0
constexpr int kChMacroMotor = 14; // always 0 (would make the head spin by itself)
constexpr int kChMacroAuto = 15;  // always 0
constexpr int kChReset = 16;      // always 0
// Palette shared by EQ color, beat colors, FX and scenes. Row = {R, G, B, W, PLATINO}.
// 0 ROJO 1 VERDE 2 AZUL 3 BLANCO 4 PLATINO 5 MORADO 6 CIAN 7 AMBAR 8 ROSA
constexpr int kColorCount = 9;
constexpr double kColorTable[kColorCount][5] = {
        {1.0, 0.0, 0.0, 0.0, 0.0},
        {0.0, 1.0, 0.0, 0.0, 0.0},
        {0.0, 0.0, 1.0, 0.0, 0.0},
        {0.0, 0.0, 0.0, 1.0, 0.0},
        {0.0, 0.0, 0.0, 0.0, 1.0},
        {0.75, 0.0, 1.0, 0.0, 0.0},
        {0.0, 1.0, 1.0, 0.0, 0.0},
        {1.0, 0.45, 0.0, 0.0, 0.0},
        {1.0, 0.1, 0.55, 0.05, 0.0},
};

QStringList collectCategories(const QList<DmxFunction>& list) {
    QStringList cats;
    for (const auto& fn : list) {
        if (!fn.category.isEmpty() && !cats.contains(fn.category)) {
            cats.append(fn.category);
        }
    }
    return cats;
}

const QStringList& transientStateKeys() {
    static const QStringList keys = {
            QStringLiteral("scene_free_mode"),
            QStringLiteral("current_scene"),
            QStringLiteral("motors_parked"),
            QStringLiteral("calib_active"),
            QStringLiteral("calib_pan"),
            QStringLiteral("calib_tilt1"),
            QStringLiteral("calib_tilt2"),
            QStringLiteral("test_until_ms"),
            QStringLiteral("fade_close_duration"),
            QStringLiteral("hotcue_mode"),
            QStringLiteral("hotcue_color_source"),
    };
    return keys;
}

QVariantMap defaultFxRule(const QString& source, const QString& behavior) {
    return QVariantMap{
            {QStringLiteral("source"), source},
            {QStringLiteral("behavior"), behavior},
            {QStringLiteral("color"), 1},
            {QStringLiteral("dimmer"), 1},
            {QStringLiteral("motor"), 0},
            {QStringLiteral("strobe"), 0},
            {QStringLiteral("laser"), 0},
            {QStringLiteral("intensity"), 0.8},
            {QStringLiteral("enabled"), 1},
    };
}
} // namespace

double QmlDmxProxy::normalizeUnit(double v) {
    if (v > 1.0) {
        v /= 255.0;
    }
    return qBound(0.0, v, 1.0);
}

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
    initDefaultVenueTargets();
    loadVenueTargetsJson();
    initDefaultEqBands();
    loadEqBandsJson();
    initControls();
    buildDefaultDemoScenes();

    // Auto-install bundled lighting files. The scene bank is replaced when the
    // installed one is older than kBankVersion (the old copy is kept as a backup).
    const QStringList bundledFiles = {
            QStringLiteral("show_luces.qxw"),
            QStringLiteral("custom_scenes.json"),
    };
    for (const QString& fname : bundledFiles) {
        const QString target = m_lightsDirectory + QLatin1Char('/') + fname;
        const QString bundled = QStringLiteral("assets:/lights/") + fname;
        if (!QFile::exists(bundled)) {
            continue;
        }
        bool install = !QFile::exists(target);
        if (fname == QLatin1String("show_luces.qxw")) {
            install = true;
        } else if (!install) {
            QFile f(target);
            int ver = 0;
            if (f.open(QIODevice::ReadOnly)) {
                ver = QJsonDocument::fromJson(f.readAll()).object().value(QStringLiteral("bank_version")).toInt(0);
            }
            if (ver < kBankVersion) {
                const QString backup = m_lightsDirectory + QStringLiteral("/custom_scenes.v%1.bak.json").arg(ver);
                QFile::remove(backup);
                QFile::rename(target, backup);
                install = true;
            }
        }
        if (install) {
            if (QFile::exists(target)) {
                QFile::remove(target);
            }
            QFile::copy(bundled, target);
            QFile::setPermissions(target, QFile::permissions(target) | QFileDevice::WriteUser | QFileDevice::WriteOwner);
        }
    }

    refreshProjects();
    if (!loadCustomScenesJson()) {
        const QString targetShow = m_lightsDirectory + QStringLiteral("/show_luces.qxw");
        if (QFile::exists(targetShow)) {
            loadProject(targetShow);
        }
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
    QVariantList rules;
    rules.append(defaultFxRule(QStringLiteral("FILTER"), QStringLiteral("tint")));
    rules.append(defaultFxRule(QStringLiteral("FX1"), QStringLiteral("echo")));
    rules.append(defaultFxRule(QStringLiteral("FX2"), QStringLiteral("tail")));

    m_lightingState = QVariantMap{
            // EQ COLOR
            {QStringLiteral("band_low_active"), 1},
            {QStringLiteral("band_mid_active"), 1},
            {QStringLiteral("band_high_active"), 0},
            {QStringLiteral("color_low"), 0},   // 0 ROJO 1 VERDE 2 AZUL 3 BLANCO 4 PLATINO
            {QStringLiteral("color_mid"), 2},
            {QStringLiteral("color_high"), 4},
            {QStringLiteral("eq_tricolor_active"), 1},
            {QStringLiteral("base_color"), -1}, // color used when EQ COLOR is OFF (-1 = keep raw universe)
            // DIMMER (final = master x vol x eq x pulse)
            {QStringLiteral("dimmer_eq_dominant"), 0},
            {QStringLiteral("vol_dimmer_enabled"), 1},
            {QStringLiteral("beat_transient_enabled"), 1},
            {QStringLiteral("invert_duck_active"), 0},
            {QStringLiteral("master_dimmer"), 1.0},
            {QStringLiteral("pump_depth"), 0.55},
            {QStringLiteral("dimmer_min"), 0.15},
            {QStringLiteral("dimmer_max"), 1.0},
            // BEAT SYNC
            {QStringLiteral("rhythm_source"), 0}, // 0 GRID/AUDIO mix, 1 AUDIO only
            {QStringLiteral("beat_divider"), 2},
            {QStringLiteral("beat_colors_mask"), 16}, // bit0 ROJO .. bit4 PLATINO
            {QStringLiteral("flash_heads_enabled"), 1},
            {QStringLiteral("flash_laser_red_enabled"), 0},
            {QStringLiteral("flash_laser_green_enabled"), 0},
            // MOTORS (3 independent axes). mode: 0 FIJO 1 BOOMERANG 2 ROBOT 3 GIRO
            {QStringLiteral("pan_mode"), 1},
            {QStringLiteral("pan_deg"), 60.0},
            {QStringLiteral("pan_beats"), 4},
            {QStringLiteral("pan_dir"), 0},
            {QStringLiteral("pan_target"), QString()},
            {QStringLiteral("pan_center"), 128},
            {QStringLiteral("tilt1_mode"), 1},
            {QStringLiteral("tilt1_deg"), 30.0},
            {QStringLiteral("tilt1_beats"), 4},
            {QStringLiteral("tilt1_dir"), 0},
            {QStringLiteral("tilt1_target"), QString()},
            {QStringLiteral("tilt1_center"), 64},
            {QStringLiteral("tilt2_mode"), 1},
            {QStringLiteral("tilt2_deg"), 30.0},
            {QStringLiteral("tilt2_beats"), 4},
            {QStringLiteral("tilt2_dir"), 0},
            {QStringLiteral("tilt2_target"), QString()},
            {QStringLiteral("tilt2_center"), 64},
            {QStringLiteral("tilt_link"), 2}, // 0 LIBRE 1 IGUAL 2 OPUESTO
            {QStringLiteral("ch4_auto"), 1},
            {QStringLiteral("ch4_invert"), 0},
            {QStringLiteral("motors_parked"), 0},
            {QStringLiteral("calib_active"), 0},
            {QStringLiteral("calib_pan"), 128},
            {QStringLiteral("calib_tilt1"), 64},
            {QStringLiteral("calib_tilt2"), 64},
            // FX LIGHT
            {QStringLiteral("strobe_rate"), 0.0},
            {QStringLiteral("fx_reactive_enabled"), 1},
            {QStringLiteral("fx_rules"), rules},
            // SCENES & MASTER
            {QStringLiteral("current_scene"), 0},
            {QStringLiteral("scene_free_mode"), 1},
            {QStringLiteral("fade_close_duration"), 2},
            {QStringLiteral("hotcue_mode"), 1},
            {QStringLiteral("hotcue_color_source"), 0},
    };
}

void QmlDmxProxy::initDefaultVenueTargets() {
    auto pt = [](int pan, int t1, int t2) {
        return QVariantMap{{QStringLiteral("pan"), pan}, {QStringLiteral("tilt1"), t1}, {QStringLiteral("tilt2"), t2}};
    };
    m_venueTargets = QVariantMap{
            {QStringLiteral("CENTRO"), pt(128, 64, 64)},
            {QStringLiteral("PUBLICO"), pt(128, 90, 90)},
            {QStringLiteral("TECHO"), pt(128, 30, 30)},
            {QStringLiteral("PARED IZQ"), pt(70, 64, 64)},
            {QStringLiteral("PARED DER"), pt(186, 64, 64)},
            {QStringLiteral("BOLA"), pt(128, 45, 45)},
    };
}

void QmlDmxProxy::loadVenueTargetsJson() {
    QFile f(m_lightsDirectory + QStringLiteral("/venue_targets.json"));
    if (!f.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject()) {
        return;
    }
    const QVariantMap loaded = doc.object().toVariantMap();
    for (auto it = loaded.constBegin(); it != loaded.constEnd(); ++it) {
        if (it.value().toMap().contains(QStringLiteral("pan"))) {
            m_venueTargets.insert(it.key(), it.value().toMap());
        }
    }
}

void QmlDmxProxy::saveVenueTargetsJson() {
    QFile f(m_lightsDirectory + QStringLiteral("/venue_targets.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(QJsonObject::fromVariantMap(m_venueTargets)).toJson(QJsonDocument::Indented));
    }
}

void QmlDmxProxy::calibrateVenueTarget(const QString& name, int pan, int tilt1, int tilt2) {
    if (name.isEmpty()) {
        return;
    }
    m_venueTargets.insert(name,
            QVariantMap{{QStringLiteral("pan"), qBound(0, pan, 255)},
                    {QStringLiteral("tilt1"), qBound(0, tilt1, 255)},
                    {QStringLiteral("tilt2"), qBound(0, tilt2, 255)}});
    saveVenueTargetsJson();
    emit venueTargetsChanged();
    setStatus(tr("Punto calibrado: %1").arg(name));
}

void QmlDmxProxy::applyVenueTarget(const QString& name) {
    if (!m_venueTargets.contains(name)) {
        return;
    }
    // Toggle off if all 3 axes are already pinned (FIJO) to this venue target
    const bool alreadyPinned =
            m_lightingState.value(QStringLiteral("pan_mode")).toInt() == 0 &&
            m_lightingState.value(QStringLiteral("tilt1_mode")).toInt() == 0 &&
            m_lightingState.value(QStringLiteral("tilt2_mode")).toInt() == 0 &&
            m_lightingState.value(QStringLiteral("pan_target")).toString() == name &&
            m_lightingState.value(QStringLiteral("tilt1_target")).toString() == name &&
            m_lightingState.value(QStringLiteral("tilt2_target")).toString() == name;
    if (alreadyPinned) {
        clearVenueTarget();
        return;
    }
    for (const char* prefix : {"pan", "tilt1", "tilt2"}) {
        setLightingParam(QString::fromLatin1(prefix) + QStringLiteral("_mode"), 0);
        setLightingParam(QString::fromLatin1(prefix) + QStringLiteral("_target"), name);
    }
    setLightingParam(QStringLiteral("motors_parked"), 0);
    setStatus(tr("Fijado en punto: %1").arg(name));
}

void QmlDmxProxy::clearVenueTarget() {
    if (m_slaveMode) {
        return;
    }
    if (m_activeSceneIndex >= 0 && m_activeSceneIndex < m_playableFunctions.size() &&
            !m_playableFunctions[m_activeSceneIndex].stateSnapshot.isEmpty()) {
        const QVariantMap snap = m_playableFunctions[m_activeSceneIndex].stateSnapshot;
        for (const char* prefix : {"pan", "tilt1", "tilt2"}) {
            const QString p = QString::fromLatin1(prefix);
            for (const char* suffix : {"_mode", "_deg", "_beats", "_dir", "_target", "_center"}) {
                const QString k = p + QString::fromLatin1(suffix);
                if (snap.contains(k)) {
                    setLightingParam(k, snap.value(k));
                }
            }
        }
        if (snap.contains(QStringLiteral("tilt_link"))) {
            setLightingParam(QStringLiteral("tilt_link"), snap.value(QStringLiteral("tilt_link")));
        }
        setLightingParam(QStringLiteral("motors_parked"), 0);
        setStatus(tr("Movimiento de escena restaurado: %1").arg(m_playableFunctions[m_activeSceneIndex].name));
        return;
    }
    for (const char* prefix : {"pan", "tilt1", "tilt2"}) {
        setLightingParam(QString::fromLatin1(prefix) + QStringLiteral("_target"), QString());
    }
    setLightingParam(QStringLiteral("motors_parked"), 0);
    setStatus(tr("Punto del salon liberado (Control en Vivo)"));
}

double QmlDmxProxy::resolveAxisCenter(const QString& prefix, int axisIdx, double fallback) const {
    const QString target = m_lightingState.value(prefix + QStringLiteral("_target")).toString();
    if (!target.isEmpty() && m_venueTargets.contains(target)) {
        static const char* kAxisKeys[3] = {"pan", "tilt1", "tilt2"};
        const QVariantMap pt = m_venueTargets.value(target).toMap();
        const QString key = QString::fromLatin1(kAxisKeys[qBound(0, axisIdx, 2)]);
        if (pt.contains(key)) {
            return qBound(0.0, pt.value(key).toDouble(), 255.0);
        }
    }
    const QVariant manual = m_lightingState.value(prefix + QStringLiteral("_center"));
    if (manual.isValid()) {
        return qBound(0.0, manual.toDouble(), 255.0);
    }
    return fallback;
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

    // Toggle controls mirrored from the lighting state (MIDI Learn coverage)
    auto makeToggle = [this](std::unique_ptr<ControlPushButton>& p, const char* ctl, const QString& key) {
        p = std::make_unique<ControlPushButton>(
                ConfigKey(QStringLiteral("[DMX]"), QString::fromLatin1(ctl)));
        p->setButtonMode(mixxx::control::ButtonMode::Toggle);
        p->set(m_lightingState.value(key).toInt() > 0 ? 1.0 : 0.0);
        connect(p.get(), &ControlObject::valueChanged, this, [this, key](double v) {
            setLightingParam(key, v > 0.0 ? 1 : 0);
        });
        m_toggleMirrors.emplace_back(p.get(), key);
    };
    makeToggle(m_pParkMotorsControl, "park_motors", QStringLiteral("motors_parked"));
    makeToggle(m_pEqColorControl, "eq_color", QStringLiteral("eq_tricolor_active"));
    makeToggle(m_pDimEqControl, "dim_eq", QStringLiteral("dimmer_eq_dominant"));
    makeToggle(m_pVolDimmerControl, "vol_dimmer", QStringLiteral("vol_dimmer_enabled"));
    makeToggle(m_pBeatPulseControl, "beat_pulse", QStringLiteral("beat_transient_enabled"));

    m_pTiltLinkControl = std::make_unique<ControlPushButton>(
            ConfigKey(QStringLiteral("[DMX]"), QStringLiteral("tilt_link")));
    connect(m_pTiltLinkControl.get(), &ControlObject::valueChanged, this, [this](double v) {
        if (v > 0.0) {
            cycleLightingParam(QStringLiteral("tilt_link"), 3);
        }
    });
    m_pCaptureSceneControl = std::make_unique<ControlPushButton>(
            ConfigKey(QStringLiteral("[DMX]"), QStringLiteral("capture_scene")));
    connect(m_pCaptureSceneControl.get(), &ControlObject::valueChanged, this, [this](double v) {
        if (v > 0.0) {
            captureCurrentScene();
        }
    });

    // Every actionable button/slider of the rack gets a real [DMX] control so it can be MIDI-learned.
    auto addToggle = [this](const char* ctl, const char* key) {
        auto p = std::make_unique<ControlPushButton>(
                ConfigKey(QStringLiteral("[DMX]"), QString::fromLatin1(ctl)));
        p->setButtonMode(mixxx::control::ButtonMode::Toggle);
        const QString k = QString::fromLatin1(key);
        p->set(m_lightingState.value(k).toInt() > 0 ? 1.0 : 0.0);
        connect(p.get(), &ControlObject::valueChanged, this, [this, k](double v) {
            setLightingParam(k, v > 0.0 ? 1 : 0);
        });
        m_toggleMirrors.emplace_back(p.get(), k);
        m_genericControls.push_back(std::move(p));
    };
    auto addCycle = [this](const char* ctl, const char* key, int states) {
        auto p = std::make_unique<ControlPushButton>(
                ConfigKey(QStringLiteral("[DMX]"), QString::fromLatin1(ctl)));
        const QString k = QString::fromLatin1(key);
        connect(p.get(), &ControlObject::valueChanged, this, [this, k, states](double v) {
            if (v > 0.0) {
                cycleLightingParam(k, states);
            }
        });
        m_genericControls.push_back(std::move(p));
    };
    auto addPush = [this](const char* ctl, std::function<void()> fn) {
        auto p = std::make_unique<ControlPushButton>(
                ConfigKey(QStringLiteral("[DMX]"), QString::fromLatin1(ctl)));
        connect(p.get(), &ControlObject::valueChanged, this, [fn](double v) {
            if (v > 0.0) {
                fn();
            }
        });
        m_genericControls.push_back(std::move(p));
    };
    auto addPot = [this](const char* ctl, const char* key, double lo, double hi) {
        auto p = std::make_unique<ControlPotmeter>(
                ConfigKey(QStringLiteral("[DMX]"), QString::fromLatin1(ctl)), 0.0, 1.0);
        const QString k = QString::fromLatin1(key);
        connect(p.get(), &ControlObject::valueChanged, this, [this, k, lo, hi](double v) {
            setLightingParam(k, lo + qBound(0.0, v, 1.0) * (hi - lo));
        });
        m_genericControls.push_back(std::move(p));
    };
    addToggle("show_master", "scene_free_mode");
    addToggle("band_low", "band_low_active");
    addToggle("band_mid", "band_mid_active");
    addToggle("band_high", "band_high_active");
    addToggle("duck_invert", "invert_duck_active");
    addToggle("flash_heads", "flash_heads_enabled");
    addToggle("laser_red", "flash_laser_red_enabled");
    addToggle("laser_green", "flash_laser_green_enabled");
    addToggle("rhythm_audio", "rhythm_source");
    addToggle("pan_dir", "pan_dir");
    addToggle("tilt1_dir", "tilt1_dir");
    addToggle("tilt2_dir", "tilt2_dir");
    addToggle("ch4_invert", "ch4_invert");
    addToggle("fx_reactive", "fx_reactive_enabled");
    addCycle("color_low", "color_low", kColorCount);
    addCycle("color_mid", "color_mid", kColorCount);
    addCycle("color_high", "color_high", kColorCount);
    addCycle("base_color", "base_color", kColorCount + 1);
    addCycle("beat_divider", "beat_divider", 8);
    addCycle("pan_mode", "pan_mode", 4);
    addCycle("tilt1_mode", "tilt1_mode", 4);
    addCycle("tilt2_mode", "tilt2_mode", 4);
    addCycle("pan_beats", "pan_beats", 8);
    addCycle("tilt1_beats", "tilt1_beats", 8);
    addCycle("tilt2_beats", "tilt2_beats", 8);
    addPot("strobe_rate", "strobe_rate", 0.0, 1.0);
    addPot("pump_depth", "pump_depth", 0.0, 1.0);
    addPot("dimmer_min", "dimmer_min", 0.0, 1.0);
    addPot("dimmer_max", "dimmer_max", 0.0, 1.0);
    addPot("pan_deg", "pan_deg", 5.0, 540.0);
    addPot("tilt1_deg", "tilt1_deg", 5.0, 270.0);
    addPot("tilt2_deg", "tilt2_deg", 5.0, 270.0);
    addPush("test_lights", [this]() { testLights(); });
    addPush("scene_prev", [this]() { triggerScene(std::max(0, m_activeSceneIndex - 1)); });
    addPush("scene_next", [this]() {
        triggerScene(std::min(static_cast<int>(m_playableFunctions.size()) - 1, m_activeSceneIndex + 1));
    });
    addPush("assign_deck1", [this]() { assignSceneToDeck(1); });
    addPush("assign_deck2", [this]() { assignSceneToDeck(2); });
    addPush("clear_venue_target", [this]() { clearVenueTarget(); });
    addPush("stop_scene", [this]() { stopScene(); });
    addPush("eq_spec_open", [this]() {
        m_eqSpecRequestBand = 0;
        emit eqSpecPopupRequested(0);
    });
    addPush("eq_spec_band_low", [this]() {
        m_eqSpecRequestBand = 0;
        emit eqSpecPopupRequested(0);
    });
    addPush("eq_spec_band_mid", [this]() {
        m_eqSpecRequestBand = 1;
        emit eqSpecPopupRequested(1);
    });
    addPush("eq_spec_band_high", [this]() {
        m_eqSpecRequestBand = 2;
        emit eqSpecPopupRequested(2);
    });
    addPush("pan_target", [this]() { cycleVenueTarget(QStringLiteral("pan")); });
    addPush("tilt1_target", [this]() { cycleVenueTarget(QStringLiteral("tilt1")); });
    addPush("tilt2_target", [this]() { cycleVenueTarget(QStringLiteral("tilt2")); });
    for (int i = 0; i < kColorCount; ++i) {
        addPush(QStringLiteral("beat_color_%1").arg(i + 1).toLatin1().constData(),
                [this, i]() { toggleBeatColor(i); });
    }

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

    auto proxy = [this](const QString& group, const QString& key) {
        return std::make_unique<ControlProxy>(group, key, this);
    };
    m_pMasterBpm = proxy(QStringLiteral("[Channel1]"), QStringLiteral("bpm"));
    m_pCh2Bpm = proxy(QStringLiteral("[Channel2]"), QStringLiteral("bpm"));
    m_pMainVu = proxy(QStringLiteral("[Main]"), QStringLiteral("vu_meter"));
    m_pCrossfader = proxy(QStringLiteral("[Master]"), QStringLiteral("crossfader"));
    m_pCh1Volume = proxy(QStringLiteral("[Channel1]"), QStringLiteral("volume"));
    m_pCh2Volume = proxy(QStringLiteral("[Channel2]"), QStringLiteral("volume"));
    m_pCh1Play = proxy(QStringLiteral("[Channel1]"), QStringLiteral("play"));
    m_pCh1Beat = proxy(QStringLiteral("[Channel1]"), QStringLiteral("beat_active"));
    m_pCh2Play = proxy(QStringLiteral("[Channel2]"), QStringLiteral("play"));
    m_pCh2Beat = proxy(QStringLiteral("[Channel2]"), QStringLiteral("beat_active"));
    for (int ch = 1; ch <= 2; ++ch) {
        const QString eq = QStringLiteral("[EqualizerRack1_[Channel%1]_Effect1]").arg(ch);
        auto& lo = ch == 1 ? m_pCh1EqLow : m_pCh2EqLow;
        auto& mi = ch == 1 ? m_pCh1EqMid : m_pCh2EqMid;
        auto& hi = ch == 1 ? m_pCh1EqHigh : m_pCh2EqHigh;
        lo = proxy(eq, QStringLiteral("parameter1"));
        mi = proxy(eq, QStringLiteral("parameter2"));
        hi = proxy(eq, QStringLiteral("parameter3"));
        (ch == 1 ? m_pCh1Filter : m_pCh2Filter) = proxy(
                QStringLiteral("[QuickEffectRack1_[Channel%1]]").arg(ch), QStringLiteral("super1"));
    }
    for (int unit = 1; unit <= 4; ++unit) {
        const QString grp = QStringLiteral("[EffectRack1_EffectUnit%1]").arg(unit);
        m_fxUnitMix.push_back(proxy(grp, QStringLiteral("mix")));
        m_fxUnitSuper.push_back(proxy(grp, QStringLiteral("super1")));
        m_fxUnitEnabled.push_back(proxy(grp, QStringLiteral("enabled")));
    }

    // Per-track scene auto-load when a track is loaded on a deck
    m_pCh1TrackLoaded = proxy(QStringLiteral("[Channel1]"), QStringLiteral("track_loaded"));
    m_pCh2TrackLoaded = proxy(QStringLiteral("[Channel2]"), QStringLiteral("track_loaded"));
    for (int deck = 1; deck <= 2; ++deck) {
        (deck == 1 ? m_pCh1TrackLoaded : m_pCh2TrackLoaded)
                ->connectValueChanged(this, [this, deck](double v) {
                    if (v > 0.0) {
                        QTimer::singleShot(500, this, [this, deck]() {
                            checkTrackSceneForDeck(deck, QString());
                        });
                    } else {
                        m_deckScene[deck - 1].clear();
                    }
                });
    }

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

void QmlDmxProxy::syncToggleControls() {
    for (const auto& mirror : m_toggleMirrors) {
        ControlPushButton* p = mirror.first;
        if (!p) {
            continue;
        }
        const double want = m_lightingState.value(mirror.second).toInt() > 0 ? 1.0 : 0.0;
        if (p->get() != want) {
            p->set(want);
        }
    }
}

void QmlDmxProxy::setLightingParam(const QString& key, const QVariant& value) {
    if (m_slaveMode) {
        return;
    }
    if (m_lightingState.value(key) != value) {
        QVariant stored = value;
        if (key == QLatin1String("master_dimmer") || key == QLatin1String("dimmer_min") ||
                key == QLatin1String("dimmer_max")) {
            stored = normalizeUnit(value.toDouble());
        }
        m_lightingState.insert(key, stored);
        if (key == QLatin1String("master_dimmer")) {
            setMasterDimmer(stored.toDouble());
        } else if (key == QLatin1String("eq_tricolor_active")) {
            m_tricolorEq = stored.toInt() > 0;
        } else if (key == QLatin1String("strobe_rate")) {
            setStrobe(stored.toDouble() > 0.05);
        }
        syncToggleControls();
        emit lightingStateChanged();
        if (key != QLatin1String("test_until_ms")) {
            sendWsSyncState(QVariantMap{{key, stored}});
        }
    }
}

void QmlDmxProxy::cycleLightingParam(const QString& key, int maxStates) {
    if (m_slaveMode || maxStates <= 0) {
        return;
    }
    const int cur = m_lightingState.value(key).toInt();
    if (key == QLatin1String("base_color")) {
        // -1 (keep scene colors) .. 8
        setLightingParam(key, cur >= kColorCount - 1 ? -1 : cur + 1);
        return;
    }
    const int next = (cur + 1) % maxStates;
    setLightingParam(key, next);
}

void QmlDmxProxy::cycleVenueTarget(const QString& axisPrefix) {
    if (axisPrefix != QLatin1String("pan") && axisPrefix != QLatin1String("tilt1") &&
            axisPrefix != QLatin1String("tilt2")) {
        return;
    }
    QStringList order{QString()};
    order.append(m_venueTargets.keys());
    const QString key = axisPrefix + QStringLiteral("_target");
    const int cur = static_cast<int>(order.indexOf(m_lightingState.value(key).toString()));
    setLightingParam(key, order.at((std::max(0, cur) + 1) % order.size()));
}

void QmlDmxProxy::toggleBeatColor(int colorIdx) {
    if (colorIdx < 0 || colorIdx >= kColorCount) {
        return;
    }
    const int mask = m_lightingState.value(QStringLiteral("beat_colors_mask"), 16).toInt();
    setLightingParam(QStringLiteral("beat_colors_mask"), mask ^ (1 << colorIdx));
}

void QmlDmxProxy::parkMotors() {
    const bool parked = m_lightingState.value(QStringLiteral("motors_parked")).toInt() > 0;
    m_motorActive = false;
    setLightingParam(QStringLiteral("motors_parked"), parked ? 0 : 1);
}

void QmlDmxProxy::testLights() {
    setBlackout(false);
    m_lightingState.insert(QStringLiteral("test_until_ms"),
            QDateTime::currentMSecsSinceEpoch() + 2500);
    setStatus(tr("TEST: luz blanca 100%% por 2.5 s, motores al centro"));
}

QVariantList QmlDmxProxy::fxRules() const {
    return m_lightingState.value(QStringLiteral("fx_rules")).toList();
}

void QmlDmxProxy::addFxRule(const QString& source, const QString& behavior) {
    QVariantList rules = fxRules();
    rules.append(defaultFxRule(source, behavior));
    setLightingParam(QStringLiteral("fx_rules"), rules);
}

void QmlDmxProxy::updateFxRule(int index, const QString& key, const QVariant& value) {
    QVariantList rules = fxRules();
    if (index < 0 || index >= rules.size()) {
        return;
    }
    QVariantMap rule = rules.at(index).toMap();
    rule.insert(key, value);
    rules[index] = rule;
    setLightingParam(QStringLiteral("fx_rules"), rules);
}

void QmlDmxProxy::removeFxRule(int index) {
    QVariantList rules = fxRules();
    if (index < 0 || index >= rules.size()) {
        return;
    }
    rules.removeAt(index);
    setLightingParam(QStringLiteral("fx_rules"), rules);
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
        m_lastMicroShakeMs = QDateTime::currentMSecsSinceEpoch();
    }
}

void QmlDmxProxy::applyColorByIndex(int colorIdx, QByteArray& out) const {
    // 0: Rojo, 1: Verde, 2: Azul, 3: Blanco, 4: Platino (Immutable CH11=152, RGBW=0)
    out[kChRed] = 0;
    out[kChGreen] = 0;
    out[kChBlue] = 0;
    out[kChWhite] = 0;
    out[kChPlatinum] = 0;
    switch (colorIdx) {
    case 0:
        out[kChRed] = static_cast<char>(255);
        break;
    case 1:
        out[kChGreen] = static_cast<char>(255);
        break;
    case 2:
        out[kChBlue] = static_cast<char>(255);
        break;
    case 3:
        out[kChWhite] = static_cast<char>(255);
        break;
    default:
        out[kChPlatinum] = static_cast<char>(152);
        break;
    }
}

void QmlDmxProxy::addWeightedColor(int colorIdx,
        double weight,
        double& r,
        double& g,
        double& b,
        double& w,
        double& platW) const {
    const int idx = qBound(0, colorIdx, kColorCount - 1);
    r += weight * kColorTable[idx][0];
    g += weight * kColorTable[idx][1];
    b += weight * kColorTable[idx][2];
    w += weight * kColorTable[idx][3];
    platW += weight * kColorTable[idx][4];
}

void QmlDmxProxy::buildDefaultDemoScenes() {
    m_playableFunctions.clear();
    m_functionsById.clear();

    auto addScene = [this](int id, const QString& name, const QList<DmxChannelValue>& vals) {
        DmxFunction fn;
        fn.id = id;
        fn.name = name;
        fn.category = tr("Demo");
        fn.isChaser = false;
        fn.values = vals;
        m_functionsById.insert(id, fn);
        m_playableFunctions.append(fn);
    };

    // Values use the real 17CH map: CH5 (idx 4) = master dimmer, CH7..10 (idx 6..9) = RGBW
    addScene(1, tr("Blanco Full"), {{4, 255}, {6, 0}, {7, 0}, {8, 0}, {9, 255}, {10, 0}});
    addScene(2, tr("Rojo"), {{4, 255}, {6, 255}, {7, 0}, {8, 0}, {9, 0}, {10, 0}});
    addScene(3, tr("Verde"), {{4, 255}, {6, 0}, {7, 255}, {8, 0}, {9, 0}, {10, 0}});
    addScene(4, tr("Azul"), {{4, 255}, {6, 0}, {7, 0}, {8, 255}, {9, 0}, {10, 0}});
    addScene(5, tr("Platino"), {{4, 255}, {6, 0}, {7, 0}, {8, 0}, {9, 0}, {10, 152}});
    addScene(6, tr("Cian"), {{4, 255}, {6, 0}, {7, 255}, {8, 255}, {9, 0}, {10, 0}});

    m_sceneCategories = collectCategories(m_playableFunctions);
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
    m_sceneCategories = collectCategories(m_playableFunctions);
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
        QString category = fn.category;
        QString accent = fn.colorHex;
        if (category.isEmpty()) {
            category = QStringLiteral("party");
            const QString lower = fn.name.toLower();
            if (lower.contains(QLatin1String("laser")) || lower.contains(QLatin1String("l\u00e1ser"))) {
                category = QStringLiteral("laser");
            }
        }
        if (accent.isEmpty()) {
            accent = QStringLiteral("#00E5FF");
        }

        QVariantMap item;
        item.insert(QStringLiteral("index"), i);
        item.insert(QStringLiteral("id"), fn.id);
        item.insert(QStringLiteral("name"), fn.name);
        item.insert(QStringLiteral("isChaser"), fn.isChaser);
        item.insert(QStringLiteral("category"), category);
        item.insert(QStringLiteral("accent"), accent);
        item.insert(QStringLiteral("info"), fn.summary);
        item.insert(QStringLiteral("hasState"), !fn.stateSnapshot.isEmpty());
        list.append(item);
    }
    return list;
}

QVariantMap QmlDmxProxy::currentSnapshot() const {
    QVariantMap snap = m_lightingState;
    for (const QString& key : transientStateKeys()) {
        snap.remove(key);
    }
    return snap;
}

void QmlDmxProxy::applyStateSnapshot(const QVariantMap& state) {
    if (m_slaveMode) {
        return;
    }
    static const QStringList kUnitKeys = {
            QStringLiteral("master_dimmer"),
            QStringLiteral("dimmer_min"),
            QStringLiteral("dimmer_max"),
            QStringLiteral("pump_depth"),
            QStringLiteral("strobe_rate"),
    };
    QVariantMap sent;
    for (auto it = state.constBegin(); it != state.constEnd(); ++it) {
        if (transientStateKeys().contains(it.key())) {
            continue;
        }
        QVariant v = it.value();
        if (kUnitKeys.contains(it.key())) {
            v = normalizeUnit(v.toDouble());
        }
        m_lightingState.insert(it.key(), v);
        sent.insert(it.key(), v);
    }
    m_lightingState.insert(QStringLiteral("calib_active"), 0);
    m_lightingState.insert(QStringLiteral("motors_parked"), 0);

    if (state.contains(QStringLiteral("master_dimmer"))) {
        m_masterDimmer = m_lightingState.value(QStringLiteral("master_dimmer")).toDouble();
        if (m_pMasterDimmerControl) {
            m_pMasterDimmerControl->set(m_masterDimmer);
        }
        emit stateChanged();
    }
    m_tricolorEq = m_lightingState.value(QStringLiteral("eq_tricolor_active")).toInt() > 0;
    setStrobe(m_lightingState.value(QStringLiteral("strobe_rate")).toDouble() > 0.05);
    syncToggleControls();
    if (state.contains(QStringLiteral("eq_bands")) && state.value(QStringLiteral("eq_bands")).canConvert<QVariantMap>()) {
        const QVariantMap sceneBands = state.value(QStringLiteral("eq_bands")).toMap();
        for (const char* bk : {"low", "mid", "high"}) {
            const QString bKey = QString::fromLatin1(bk);
            if (sceneBands.contains(bKey)) {
                m_eqBandsConfig.insert(bKey, sceneBands.value(bKey).toMap());
            }
        }
        emit eqBandsChanged();
    }
    emit lightingStateChanged();
    sendWsSyncState(sent);
}

void QmlDmxProxy::initDefaultEqBands() {
    m_eqBandsConfig = QVariantMap{
            {QStringLiteral("low"), QVariantMap{
                    {QStringLiteral("minHz"), 20.0},
                    {QStringLiteral("maxHz"), 250.0},
                    {QStringLiteral("thresh"), 0.12},
                    {QStringLiteral("gain"), 1.4},
                    {QStringLiteral("fall"), 0.55},
            }},
            {QStringLiteral("mid"), QVariantMap{
                    {QStringLiteral("minHz"), 250.0},
                    {QStringLiteral("maxHz"), 2500.0},
                    {QStringLiteral("thresh"), 0.12},
                    {QStringLiteral("gain"), 1.3},
                    {QStringLiteral("fall"), 0.55},
            }},
            {QStringLiteral("high"), QVariantMap{
                    {QStringLiteral("minHz"), 2500.0},
                    {QStringLiteral("maxHz"), 16000.0},
                    {QStringLiteral("thresh"), 0.10},
                    {QStringLiteral("gain"), 1.5},
                    {QStringLiteral("fall"), 0.60},
            }},
    };
}

void QmlDmxProxy::loadEqBandsJson() {
    QFile f(m_lightsDirectory + QStringLiteral("/eq_spectrum.json"));
    if (!f.open(QIODevice::ReadOnly)) {
        return;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    if (!doc.isObject()) {
        return;
    }
    const QVariantMap loaded = doc.object().toVariantMap();
    for (const char* bk : {"low", "mid", "high"}) {
        const QString bKey = QString::fromLatin1(bk);
        if (loaded.contains(bKey) && loaded.value(bKey).canConvert<QVariantMap>()) {
            m_eqBandsConfig.insert(bKey, loaded.value(bKey).toMap());
        }
    }
}

void QmlDmxProxy::saveEqBandsJson() {
    QFile f(m_lightsDirectory + QStringLiteral("/eq_spectrum.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(QJsonObject::fromVariantMap(m_eqBandsConfig)).toJson(QJsonDocument::Indented));
    }
}

void QmlDmxProxy::setSpectrumPopupOpen(bool open) {
    if (m_spectrumPopupOpen != open) {
        m_spectrumPopupOpen = open;
        emit spectrumPopupOpenChanged();
    }
}

void QmlDmxProxy::setEqBandParam(const QString& band, const QString& key, double value) {
    if (!m_eqBandsConfig.contains(band)) {
        return;
    }
    QVariantMap cfg = m_eqBandsConfig.value(band).toMap();
    double v = value;
    if (key == QLatin1String("minHz")) {
        v = qBound(20.0, value, 19500.0);
        if (v > cfg.value(QStringLiteral("maxHz"), 20000.0).toDouble() - 10.0) {
            v = cfg.value(QStringLiteral("maxHz"), 20000.0).toDouble() - 10.0;
        }
    } else if (key == QLatin1String("maxHz")) {
        v = qBound(30.0, value, 20000.0);
        if (v < cfg.value(QStringLiteral("minHz"), 20.0).toDouble() + 10.0) {
            v = cfg.value(QStringLiteral("minHz"), 20.0).toDouble() + 10.0;
        }
    } else if (key == QLatin1String("thresh")) {
        v = qBound(0.0, value, 0.95);
    } else if (key == QLatin1String("gain")) {
        v = qBound(0.2, value, 4.0);
    } else if (key == QLatin1String("fall")) {
        v = qBound(0.05, value, 0.95);
    }
    cfg.insert(key, v);
    m_eqBandsConfig.insert(band, cfg);
    saveEqBandsJson();
    emit eqBandsChanged();
}

void QmlDmxProxy::resetEqBandDefaults(const QString& band) {
    if (band == QLatin1String("low")) {
        m_eqBandsConfig.insert(band, QVariantMap{
                {QStringLiteral("minHz"), 20.0}, {QStringLiteral("maxHz"), 250.0},
                {QStringLiteral("thresh"), 0.12}, {QStringLiteral("gain"), 1.4}, {QStringLiteral("fall"), 0.55}});
    } else if (band == QLatin1String("mid")) {
        m_eqBandsConfig.insert(band, QVariantMap{
                {QStringLiteral("minHz"), 250.0}, {QStringLiteral("maxHz"), 2500.0},
                {QStringLiteral("thresh"), 0.12}, {QStringLiteral("gain"), 1.3}, {QStringLiteral("fall"), 0.55}});
    } else if (band == QLatin1String("high")) {
        m_eqBandsConfig.insert(band, QVariantMap{
                {QStringLiteral("minHz"), 2500.0}, {QStringLiteral("maxHz"), 16000.0},
                {QStringLiteral("thresh"), 0.10}, {QStringLiteral("gain"), 1.5}, {QStringLiteral("fall"), 0.60}});
    }
    saveEqBandsJson();
    emit eqBandsChanged();
}

void QmlDmxProxy::saveEqBandsToCurrentScene() {
    if (m_slaveMode || !ensureCustomBank()) {
        return;
    }
    if (m_activeSceneIndex >= 0 && m_activeSceneIndex < m_playableFunctions.size()) {
        auto& fn = m_playableFunctions[m_activeSceneIndex];
        fn.stateSnapshot.insert(QStringLiteral("eq_bands"), m_eqBandsConfig);
        m_functionsById[fn.id] = fn;
        saveCustomScenesJson();
        setStatus(tr("Rangos EQ guardados en escena: %1").arg(fn.name));
    } else {
        saveEqBandsJson();
        setStatus(tr("Rangos EQ guardados globalmente"));
    }
}

void QmlDmxProxy::stopScene() {
    if (m_slaveMode) {
        return;
    }
    m_activeSceneIndex = -1;
    m_chaserStepIndex = 0;
    m_lastAppliedDeck = 0;
    setLightingParam(QStringLiteral("current_scene"), -1);
    emit activeSceneChanged();
    setStatus(tr("Escena detenida — Control en Vivo"));
}

void QmlDmxProxy::triggerScene(int index) {
    if (index < 0 || index >= m_playableFunctions.size()) {
        return;
    }
    // Toggle off when clicking the scene that is already active
    if (index == m_activeSceneIndex) {
        stopScene();
        return;
    }
    m_activeSceneIndex = index;
    m_chaserStepIndex = 0;
    m_lastStepMs = QDateTime::currentMSecsSinceEpoch();
    const auto& fn = m_playableFunctions[index];
    if (!fn.stateSnapshot.isEmpty()) {
        applyStateSnapshot(fn.stateSnapshot);
    } else if (!fn.isChaser) {
        applySceneValues(fn, m_universe);
    } else if (!fn.steps.isEmpty() && m_functionsById.contains(fn.steps.first().sceneId)) {
        applySceneValues(m_functionsById.value(fn.steps.first().sceneId), m_universe);
    }
    setLightingParam(QStringLiteral("current_scene"), index);
    emit activeSceneChanged();
}

bool QmlDmxProxy::ensureCustomBank() {
    if (m_currentProjectName == QLatin1String("custom_scenes.json")) {
        return true;
    }
    return loadCustomScenesJson();
}

void QmlDmxProxy::captureCurrentScene() {
    if (m_slaveMode || !ensureCustomBank()) {
        return;
    }
    // CAPTURAR overwrites the active scene with the current rack state; with no active scene it creates one.
    if (m_activeSceneIndex >= 0 && m_activeSceneIndex < m_playableFunctions.size() &&
            !m_playableFunctions[m_activeSceneIndex].stateSnapshot.isEmpty()) {
        auto& fn = m_playableFunctions[m_activeSceneIndex];
        fn.stateSnapshot = currentSnapshot();
        m_functionsById[fn.id] = fn;
        saveCustomScenesJson();
        emit projectLoaded();
        emit activeSceneChanged();
        setStatus(tr("Escena guardada: %1").arg(fn.name));
        return;
    }
    createNewScene(tr("Captura #%1").arg(m_playableFunctions.size() + 1));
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
    setStatus(tr("Escena renombrada: %1").arg(trimmed));
}

void QmlDmxProxy::createNewScene(const QString& name) {
    if (m_slaveMode || !ensureCustomBank()) {
        return;
    }
    const QString trimmed = name.trimmed().isEmpty()
            ? tr("Escena %1").arg(m_playableFunctions.size() + 1)
            : name.trimmed();
    int maxId = 0;
    for (const auto& f : std::as_const(m_playableFunctions)) {
        maxId = std::max(maxId, f.id);
    }
    DmxFunction fn;
    fn.id = maxId + 1;
    fn.name = trimmed;
    fn.category = tr("Personalizadas");
    fn.colorHex = QStringLiteral("#00E5FF");
    fn.isChaser = false;
    fn.stateSnapshot = currentSnapshot();
    m_functionsById.insert(fn.id, fn);
    m_playableFunctions.append(fn);
    m_sceneCategories = collectCategories(m_playableFunctions);
    m_activeSceneIndex = m_playableFunctions.size() - 1;
    saveCustomScenesJson();
    emit projectLoaded();
    emit activeSceneChanged();
    setStatus(tr("Escena creada: %1").arg(trimmed));
}

void QmlDmxProxy::deleteCurrentScene() {
    if (m_slaveMode || m_activeSceneIndex < 0 || m_activeSceneIndex >= m_playableFunctions.size() ||
            !ensureCustomBank()) {
        return;
    }
    const DmxFunction fn = m_playableFunctions.takeAt(m_activeSceneIndex);
    m_functionsById.remove(fn.id);
    m_sceneCategories = collectCategories(m_playableFunctions);
    m_activeSceneIndex = -1;
    saveCustomScenesJson();
    emit projectLoaded();
    emit activeSceneChanged();
    setStatus(tr("Escena borrada: %1").arg(fn.name));
}

void QmlDmxProxy::saveCustomScenesJson() {
    if (m_currentProjectName != QLatin1String("custom_scenes.json")) {
        return;
    }
    QJsonArray arr;
    for (const auto& fn : std::as_const(m_playableFunctions)) {
        if (fn.stateSnapshot.isEmpty()) {
            continue;
        }
        QJsonObject sc;
        sc.insert(QStringLiteral("name"), fn.name);
        sc.insert(QStringLiteral("category"), fn.category);
        sc.insert(QStringLiteral("color"), fn.colorHex);
        sc.insert(QStringLiteral("summary"), fn.summary);
        sc.insert(QStringLiteral("state"), QJsonObject::fromVariantMap(fn.stateSnapshot));
        arr.append(sc);
    }
    QJsonObject rootObj;
    rootObj.insert(QStringLiteral("bank_version"), kBankVersion);
    rootObj.insert(QStringLiteral("scenes"), arr);
    QFile f(m_lightsDirectory + QStringLiteral("/custom_scenes.json"));
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(rootObj).toJson(QJsonDocument::Indented));
    } else {
        setStatus(tr("No se pudo guardar custom_scenes.json"));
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
        setLightingParam(QStringLiteral("eq_tricolor_active"), on ? 1 : 0);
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
    m_universe[kChRed] = 0;
    m_universe[kChGreen] = 0;
    m_universe[kChBlue] = 0;
    m_universe[kChWhite] = 0;
    m_universe[kChPlatinum] = static_cast<char>(152);
    emit activeSceneChanged();
}

bool QmlDmxProxy::loadCustomScenesJson() {
    QString path = m_lightsDirectory + QStringLiteral("/custom_scenes.json");
    if (!QFile::exists(path)) {
        const QString bundled = QStringLiteral("assets:/lights/custom_scenes.json");
        if (QFile::exists(bundled)) {
            QFile::copy(bundled, path);
            QFile::setPermissions(path, QFile::permissions(path) | QFileDevice::WriteUser | QFileDevice::WriteOwner);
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

    QList<DmxFunction> list;
    int idCounter = 0;
    auto addFromObject = [&](const QJsonObject& sc, const QString& fallbackName) {
        DmxFunction fn;
        fn.id = idCounter++;
        fn.name = sc.value(QStringLiteral("name")).toString(fallbackName);
        fn.category = sc.value(QStringLiteral("category")).toString();
        fn.colorHex = sc.value(QStringLiteral("color")).toString(QStringLiteral("#00E5FF"));
        fn.summary = sc.value(QStringLiteral("summary")).toString();
        // New format keeps the rack state under "state"; the legacy format is the state itself.
        const QJsonObject state = sc.contains(QStringLiteral("state"))
                ? sc.value(QStringLiteral("state")).toObject()
                : sc;
        fn.stateSnapshot = state.toVariantMap();
        for (const char* k : {"name", "category", "color", "summary"}) {
            fn.stateSnapshot.remove(QString::fromLatin1(k));
        }
        list.append(fn);
    };
    if (rootObj.value(QStringLiteral("scenes")).isArray()) {
        for (const QJsonValue& v : rootObj.value(QStringLiteral("scenes")).toArray()) {
            if (v.isObject()) {
                addFromObject(v.toObject(), tr("Escena %1").arg(list.size() + 1));
            }
        }
    } else {
        for (auto it = rootObj.constBegin(); it != rootObj.constEnd(); ++it) {
            if (it.value().isObject()) {
                addFromObject(it.value().toObject(), tr("Escena %1").arg(it.key()));
            }
        }
    }
    if (list.isEmpty()) {
        return false;
    }

    m_playableFunctions = list;
    m_functionsById.clear();
    for (const auto& fn : std::as_const(m_playableFunctions)) {
        m_functionsById.insert(fn.id, fn);
    }
    m_activeSceneIndex = -1;
    m_sceneCategories = collectCategories(m_playableFunctions);
    m_currentProjectName = QStringLiteral("custom_scenes.json");
    emit projectLoaded();
    emit activeSceneChanged();
    setStatus(tr("Banco de escenas: %1 escenas").arg(m_playableFunctions.size()));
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

// ---------------------------------------------------------------------------
// Per-track scene assignment: sidecar <name>.dmx.json + MP3 TXXX:MIXXX_DMX_SCENE
// ---------------------------------------------------------------------------

QString QmlDmxProxy::trackPathForDeck(int deck1Based) const {
    if (deck1Based < 1 || deck1Based > 2) {
        return QString();
    }
    const TrackPointer pTrack = PlayerInfo::instance().getTrackInfo(
            QStringLiteral("[Channel%1]").arg(deck1Based));
    return pTrack ? pTrack->getLocation() : QString();
}

bool QmlDmxProxy::assignSceneToDeck(int deck1Based) {
    const QString path = trackPathForDeck(deck1Based);
    if (path.isEmpty()) {
        m_trackAssignStatus = tr("D%1: carga una pista primero").arg(deck1Based);
        emit statusChanged();
        return false;
    }
    QString sceneName = tr("Estado actual");
    QString category;
    if (m_activeSceneIndex >= 0 && m_activeSceneIndex < m_playableFunctions.size()) {
        sceneName = m_playableFunctions[m_activeSceneIndex].name;
        category = m_playableFunctions[m_activeSceneIndex].category;
    }
    QJsonObject payload;
    payload.insert(QStringLiteral("version"), 1);
    payload.insert(QStringLiteral("scene_name"), sceneName);
    payload.insert(QStringLiteral("category"), category);
    payload.insert(QStringLiteral("state"), QJsonObject::fromVariantMap(currentSnapshot()));

    QString source;
    QString error;
    if (!DmxTrackStorage::saveForTrack(path, m_lightsDirectory, payload, &source, &error)) {
        m_trackAssignStatus = tr("D%1: no se pudo guardar (%2)").arg(deck1Based).arg(error);
        emit statusChanged();
        return false;
    }
    m_deckScene[deck1Based - 1] = payload.toVariantMap();
    m_deckSceneSource[deck1Based - 1] = source;
    m_lastAppliedDeck = deck1Based;
    m_trackAssignStatus = tr("D%1: '%2' guardada en %3").arg(deck1Based).arg(sceneName, source);
    emit statusChanged();
    return true;
}

void QmlDmxProxy::checkTrackSceneForDeck(int deck1Based, const QString& filePath) {
    if (deck1Based < 1 || deck1Based > 2) {
        return;
    }
    const QString path = filePath.isEmpty() ? trackPathForDeck(deck1Based) : filePath;
    m_deckScene[deck1Based - 1].clear();
    m_deckSceneSource[deck1Based - 1].clear();
    if (path.isEmpty()) {
        return;
    }
    QJsonObject payload;
    QString source;
    if (!DmxTrackStorage::loadForTrack(path, m_lightsDirectory, &payload, &source)) {
        m_trackAssignStatus = tr("D%1: sin escena asignada").arg(deck1Based);
        emit statusChanged();
        return;
    }
    m_deckScene[deck1Based - 1] = payload.toVariantMap();
    m_deckSceneSource[deck1Based - 1] = source;
    m_trackAssignStatus = tr("D%1: escena '%2' (%3)")
                                  .arg(deck1Based)
                                  .arg(payload.value(QStringLiteral("scene_name")).toString(), source);
    emit statusChanged();

    const bool otherPlaying = deck1Based == 1
            ? (m_pCh2Play && m_pCh2Play->get() > 0.0)
            : (m_pCh1Play && m_pCh1Play->get() > 0.0);
    if (deck1Based == m_onAirDeck || !otherPlaying) {
        m_onAirDeck = deck1Based;
        applyDeckScene(deck1Based);
    }
}

void QmlDmxProxy::applyDeckScene(int deck1Based) {
    if (deck1Based < 1 || deck1Based > 2) {
        return;
    }
    const QVariantMap payload = m_deckScene[deck1Based - 1];
    if (payload.isEmpty()) {
        return;
    }
    applyStateSnapshot(payload.value(QStringLiteral("state")).toMap());
    const QString name = payload.value(QStringLiteral("scene_name")).toString();
    m_activeSceneIndex = -1;
    for (int i = 0; i < m_playableFunctions.size(); ++i) {
        if (m_playableFunctions[i].name == name) {
            m_activeSceneIndex = i;
            break;
        }
    }
    m_lastAppliedDeck = deck1Based;
    emit activeSceneChanged();
}

void QmlDmxProxy::updateOnAirDeck(bool anyDeckPlaying) {
    if (!anyDeckPlaying) {
        return;
    }
    const bool play1 = m_pCh1Play && m_pCh1Play->get() > 0.0;
    const bool play2 = m_pCh2Play && m_pCh2Play->get() > 0.0;
    const double xf = m_pCrossfader ? m_pCrossfader->get() : 0.0;
    const double v1 = m_pCh1Volume ? m_pCh1Volume->get() : 1.0;
    const double v2 = m_pCh2Volume ? m_pCh2Volume->get() : 1.0;
    const double g1 = play1 ? v1 * (xf > 0.0 ? 1.0 - xf : 1.0) : 0.0;
    const double g2 = play2 ? v2 * (xf < 0.0 ? 1.0 + xf : 1.0) : 0.0;
    int next = m_onAirDeck;
    if (m_onAirDeck == 1 && g2 > g1 + 0.05) {
        next = 2;
    } else if (m_onAirDeck == 2 && g1 > g2 + 0.05) {
        next = 1;
    } else if (m_onAirDeck == 1 && !play1 && play2) {
        next = 2;
    } else if (m_onAirDeck == 2 && !play2 && play1) {
        next = 1;
    }
    if (next != m_onAirDeck) {
        m_onAirDeck = next;
        if (!m_deckScene[next - 1].isEmpty() && m_lastAppliedDeck != next) {
            applyDeckScene(next);
        }
    }
}

// ---------------------------------------------------------------------------
// Motor axis evaluation (PAN / TILT 1 / TILT 2 are fully independent)
// mode: 0 FIJO, 1 BOOMERANG (sine, there and back), 2 ROBOT (stepped), 3 GIRO (sawtooth sweep)
// ---------------------------------------------------------------------------

double QmlDmxProxy::computeAxisValue(
        const QString& prefix,
        int axisIdx,
        double beatsAdvance,
        double unitsPerDeg,
        double fallbackCenter,
        bool advance,
        double& phaseRef,
        double* pCycleBeats) const {
    if (pCycleBeats) {
        *pCycleBeats = 0.0;
    }
    const double center = resolveAxisCenter(prefix, axisIdx, fallbackCenter);
    int mode = m_lightingState.value(prefix + QStringLiteral("_mode"), 0).toInt();
    if (m_lightingState.value(QStringLiteral("motors_parked")).toInt() > 0) {
        mode = 0;
    }
    if (mode <= 0 || !advance) {
        return qBound(0.0, center, 255.0);
    }
    const int beatsIdx = qBound(0, m_lightingState.value(prefix + QStringLiteral("_beats"), 4).toInt(), 7);
    const double cycle = kBeatsTable[beatsIdx];
    if (pCycleBeats) {
        *pCycleBeats = cycle;
    }
    const double deg = std::max(0.0, m_lightingState.value(prefix + QStringLiteral("_deg"), 45.0).toDouble());
    const double dir = m_lightingState.value(prefix + QStringLiteral("_dir")).toInt() == 1 ? -1.0 : 1.0;

    phaseRef += dir * (beatsAdvance / cycle) * kTwoPi;
    if (std::abs(phaseRef) > kTwoPi * 4096.0) {
        phaseRef = std::fmod(phaseRef, kTwoPi * 4.0);
    }

    const double travel = deg * unitsPerDeg; // total peak-to-peak travel in DMX units
    double v = center;
    switch (mode) {
    case 1:
        v = center + 0.5 * travel * std::sin(phaseRef);
        break;
    case 2: {
        static const double kPattern[4] = {-1.0, 1.0, -0.5, 0.5};
        const long step = static_cast<long>(std::floor(phaseRef / kTwoPi));
        v = center + 0.5 * travel * kPattern[((step % 4) + 4) % 4];
        break;
    }
    case 3: {
        double f = phaseRef / kTwoPi;
        f -= std::floor(f);
        v = center + travel * (f - 0.5);
        break;
    }
    default:
        break;
    }
    return qBound(0.0, v, 255.0);
}

void QmlDmxProxy::onTick() {
    static int s_tickCount = 0;
    ++s_tickCount;

    QByteArray out(kUniverseSize, 0);
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    const double dtSec = kTickIntervalMs / 1000.0;
    const QVariantMap st = m_lightingState;
    auto I = [&st](const char* k, int d) { return st.value(QString::fromLatin1(k), d).toInt(); };
    auto D = [&st](const char* k, double d) { return st.value(QString::fromLatin1(k), d).toDouble(); };

    const bool showMaster = I("scene_free_mode", 1) > 0;

    // --- Audio / deck telemetry -------------------------------------------------------------
    const bool play1 = m_pCh1Play && m_pCh1Play->get() > 0.0;
    const bool play2 = m_pCh2Play && m_pCh2Play->get() > 0.0;
    const bool anyDeckPlaying = play1 || play2;
    if (anyDeckPlaying) {
        m_lastMusicPlayingMs = now;
    }
    updateOnAirDeck(anyDeckPlaying);
    const int deck = m_onAirDeck;

    const double vu = m_pMainVu ? qBound(0.0, m_pMainVu->get(), 1.0) : 0.0;
    m_vuEnvFast = m_vuEnvFast * 0.6 + vu * 0.4;
    m_vuEnvSlow = m_vuEnvSlow * 0.92 + vu * 0.08;
    const bool beatActive = (play1 && m_pCh1Beat && m_pCh1Beat->get() > 0.5) ||
            (play2 && m_pCh2Beat && m_pCh2Beat->get() > 0.5);
    const bool transientBeat = (m_vuEnvFast - m_vuEnvSlow) > 0.14;
    const bool useAudioSource = I("rhythm_source", 0) == 1;
    const bool rawBeat = useAudioSource ? transientBeat : (beatActive || transientBeat);

    if (rawBeat && !m_prevBeatActive) {
        ++m_beatCounter;
        static const int kDividers[] = {1, 1, 1, 1, 2, 4, 8, 16, 32, 64, 1};
        const int divIdx = qBound(0, I("beat_divider", 4), 10);
        if (m_beatCounter % kDividers[divIdx] == 0) {
            m_beatFlashUntilMs = now + 110;
            ++m_beatColorCursor;
            m_fxTailEnv = 1.0;
        }
    }
    m_prevBeatActive = rawBeat;
    const bool inBeatFlash = (now < m_beatFlashUntilMs);
    m_fxTailEnv *= 0.82;

    double bpm = deck == 2 ? (m_pCh2Bpm ? m_pCh2Bpm->get() : 0.0)
                           : (m_pMasterBpm ? m_pMasterBpm->get() : 0.0);
    if (bpm < 30.0) {
        bpm = deck == 2 ? (m_pMasterBpm ? m_pMasterBpm->get() : 0.0)
                        : (m_pCh2Bpm ? m_pCh2Bpm->get() : 0.0);
    }
    if (bpm < 30.0) {
        bpm = 120.0;
    }
    const double beatsAdvance = bpm / 60.0 * dtSec;

    // --- Output state tracked for the live monitor -----------------------------------------
    int level = 1;
    QString summary;
    double finalDim = 0.0;
    double eLow = 0.0;
    double eMid = 0.0;
    double eHigh = 0.0;

    // --- Live FFT Spectrum analysis (Main Mix lock-free tap) --------------------------------
    const QVariantMap lowCfg = m_eqBandsConfig.value(QStringLiteral("low")).toMap();
    const QVariantMap midCfg = m_eqBandsConfig.value(QStringLiteral("mid")).toMap();
    const QVariantMap highCfg = m_eqBandsConfig.value(QStringLiteral("high")).toMap();
    const float visualFall = static_cast<float>(qBound(0.1,
            (lowCfg.value(QStringLiteral("fall"), 0.55).toDouble() +
             midCfg.value(QStringLiteral("fall"), 0.55).toDouble() +
             highCfg.value(QStringLiteral("fall"), 0.60).toDouble()) / 3.0,
            0.95));
    const bool fftHasAudio = m_spectrumAnalyzer.update(visualFall);
    const double fftLow = m_spectrumAnalyzer.computeBandEnergy(0,
            static_cast<float>(lowCfg.value(QStringLiteral("minHz"), 20.0).toDouble()),
            static_cast<float>(lowCfg.value(QStringLiteral("maxHz"), 250.0).toDouble()),
            static_cast<float>(lowCfg.value(QStringLiteral("gain"), 1.4).toDouble()),
            static_cast<float>(lowCfg.value(QStringLiteral("thresh"), 0.12).toDouble()),
            static_cast<float>(lowCfg.value(QStringLiteral("fall"), 0.55).toDouble()));
    const double fftMid = m_spectrumAnalyzer.computeBandEnergy(1,
            static_cast<float>(midCfg.value(QStringLiteral("minHz"), 250.0).toDouble()),
            static_cast<float>(midCfg.value(QStringLiteral("maxHz"), 2500.0).toDouble()),
            static_cast<float>(midCfg.value(QStringLiteral("gain"), 1.3).toDouble()),
            static_cast<float>(midCfg.value(QStringLiteral("thresh"), 0.12).toDouble()),
            static_cast<float>(midCfg.value(QStringLiteral("fall"), 0.55).toDouble()));
    const double fftHigh = m_spectrumAnalyzer.computeBandEnergy(2,
            static_cast<float>(highCfg.value(QStringLiteral("minHz"), 2500.0).toDouble()),
            static_cast<float>(highCfg.value(QStringLiteral("maxHz"), 16000.0).toDouble()),
            static_cast<float>(highCfg.value(QStringLiteral("gain"), 1.5).toDouble()),
            static_cast<float>(highCfg.value(QStringLiteral("thresh"), 0.10).toDouble()),
            static_cast<float>(highCfg.value(QStringLiteral("fall"), 0.60).toDouble()));
    if (m_spectrumPopupOpen) {
        const auto& bars = m_spectrumAnalyzer.bars();
        if (m_spectrumBars.size() != static_cast<qsizetype>(bars.size())) {
            m_spectrumBars.resize(static_cast<qsizetype>(bars.size()));
        }
        for (size_t i = 0; i < bars.size(); ++i) {
            m_spectrumBars[static_cast<qsizetype>(i)] = static_cast<double>(bars[i]);
        }
        emit spectrumChanged();
    }

    const bool frozen = m_slaveMode || m_blackout || !showMaster;
    if (frozen) {
        // BLACKOUT / SHOW MASTER OFF: zero light, laser and strobe, freeze motors where they are.
        // CH14-16 stay at 0 so the head never starts an internal motor/auto/sound macro.
        out[kChPan] = static_cast<char>(m_lastFrozenPan);
        out[kChTilt1] = static_cast<char>(m_lastFrozenTilt1);
        out[kChTilt2] = static_cast<char>(m_lastFrozenTilt2);
        level = 6;
        summary = tr("GANA [6] BLACKOUT: luz 0%, motores congelados, CH14-16: 0");
    } else {
        out = m_universe;
        if (m_activeSceneIndex >= 0 && m_activeSceneIndex < m_playableFunctions.size()) {
            const auto& fn = m_playableFunctions[m_activeSceneIndex];
            if (fn.isChaser && !fn.steps.isEmpty()) {
                const auto& step = fn.steps[m_chaserStepIndex % fn.steps.size()];
                int holdMs = step.holdMs;
                if (m_autoBpm && bpm > 30.0) {
                    holdMs = qRound(60000.0 / bpm);
                }
                if (now - m_lastStepMs >= qMax(50, holdMs)) {
                    m_chaserStepIndex = (m_chaserStepIndex + 1) % fn.steps.size();
                    m_lastStepMs = now;
                    const auto& curStep = fn.steps[m_chaserStepIndex % fn.steps.size()];
                    if (m_functionsById.contains(curStep.sceneId)) {
                        applySceneValues(m_functionsById.value(curStep.sceneId), m_universe);
                    }
                }
                out = m_universe;
            }
        }
        // Channels the rack owns: never inherited from raw scene values.
        for (int ch : {kChPan, kChTilt1, kChTilt2, kChSpeed, kChDimmer, kChStrobe, kChMacroLight,
                     kChMacroMotor, kChMacroAuto, kChReset}) {
            out[ch] = 0;
        }

        const bool testing = now < st.value(QStringLiteral("test_until_ms"), 0).toLongLong();

        // --- 1/2. EQ COLOR + BEAT SYNC ------------------------------------------------------
        std::array<double, 5> col = {0, 0, 0, 0, 0}; // R G B W PLATINO
        bool colorOwned = false;
        QString colorSrc = tr("ESCENA");
        auto setColorIdx = [&col, &colorOwned](int idx) {
            const int i = qBound(0, idx, kColorCount - 1);
            for (size_t k = 0; k < 5; ++k) {
                col[k] = kColorTable[i][k];
            }
            colorOwned = true;
        };

        auto eqParam = [deck](const std::unique_ptr<ControlProxy>& p1, const std::unique_ptr<ControlProxy>& p2) {
            const auto& p = deck == 2 ? p2 : p1;
            // Mixxx EQ parameter is normalized 0..1 with 0.5 = flat: flat or boosted = full, killed = 0
            return p ? qBound(0.0, p->getParameter() * 2.0, 1.0) : 1.0;
        };
        const double eqL = eqParam(m_pCh1EqLow, m_pCh2EqLow);
        const double eqM = eqParam(m_pCh1EqMid, m_pCh2EqMid);
        const double eqH = eqParam(m_pCh1EqHigh, m_pCh2EqHigh);
        if (fftHasAudio) {
            eLow = eqL * fftLow;
            eMid = eqM * fftMid;
            eHigh = eqH * fftHigh;
        } else {
            eLow = eqL * qBound(0.0, 0.35 * vu + (inBeatFlash ? 0.65 : 0.0), 1.0);
            eMid = eqM * qBound(0.0, vu * 1.1, 1.0);
            eHigh = eqH * qBound(0.0, vu * 0.5 + qBound(0.0, (m_vuEnvFast - m_vuEnvSlow) * 4.0, 0.5), 1.0);
        }

        const bool eqOn = I("eq_tricolor_active", 1) > 0;
        if (eqOn) {
            double r = 0, g = 0, b = 0, w = 0, pl = 0;
            if (I("band_low_active", 1) > 0) {
                addWeightedColor(I("color_low", 0), eLow, r, g, b, w, pl);
            }
            if (I("band_mid_active", 1) > 0) {
                addWeightedColor(I("color_mid", 2), eMid, r, g, b, w, pl);
            }
            if (I("band_high_active", 0) > 0) {
                addWeightedColor(I("color_high", 4), eHigh, r, g, b, w, pl);
            }
            const double mx = std::max({r, g, b, w, pl});
            if (mx > 1.0) {
                r /= mx;
                g /= mx;
                b /= mx;
                w /= mx;
                pl /= mx;
            }
            col = {r, g, b, w, pl};
            colorOwned = true;
            colorSrc = QStringLiteral("EQ");
            level = std::max(level, 2);
        } else if (I("base_color", -1) >= 0) {
            setColorIdx(I("base_color", -1));
        }

        bool laserR = false;
        bool laserG = false;
        if (inBeatFlash) {
            const int mask = I("beat_colors_mask", 16) & 0x1FF;
            if (I("flash_heads_enabled", 1) > 0 && mask != 0) {
                int count = 0;
                for (int i = 0; i < kColorCount; ++i) {
                    count += (mask >> i) & 1;
                }
                int pick = m_beatColorCursor % count;
                for (int i = 0; i < kColorCount; ++i) {
                    if ((mask >> i) & 1) {
                        if (pick-- == 0) {
                            setColorIdx(i);
                            break;
                        }
                    }
                }
                colorSrc = QStringLiteral("BEAT");
                level = std::max(level, 2);
            }
            laserR = I("flash_laser_red_enabled", 0) > 0;
            laserG = I("flash_laser_green_enabled", 0) > 0;
        }

        // --- 4. FX rules (FILTER / FX Units -> color, dimmer, motors, strobe, laser) ------------
        struct FxOut {
            double dimMul = 1.0;
            double dimFloor = 0.0;
            double strobe = 0.0;
            double panOff = 0.0;
            double tiltOff = 0.0;
            bool laser = false;
            bool colorSet = false;
            std::array<double, 5> color = {0, 0, 0, 0, 0};
            double colorW = 0.0;
            bool active = false;
        } fx;
        double sweepA = 0.0;
        if (I("fx_reactive_enabled", 1) > 0) {
            const QVariantList rules = st.value(QStringLiteral("fx_rules")).toList();
            for (const QVariant& rv : rules) {
                const QVariantMap rule = rv.toMap();
                if (rule.value(QStringLiteral("enabled"), 1).toInt() <= 0) {
                    continue;
                }
                const QString src = rule.value(QStringLiteral("source")).toString();
                double lvl = 0.0; // FILTER: -1 (LP) .. +1 (HP); FX units: 0..1
                if (src == QLatin1String("FILTER")) {
                    const auto& pf = deck == 2 ? m_pCh2Filter : m_pCh1Filter;
                    lvl = pf ? (pf->getParameter() - 0.5) * 2.0 : 0.0;
                } else if (src.startsWith(QLatin1String("FX"))) {
                    const size_t unit = static_cast<size_t>(std::max(0, src.mid(2).toInt() - 1));
                    if (unit < m_fxUnitMix.size() && m_fxUnitEnabled[unit]->get() > 0.5) {
                        lvl = qBound(0.0, m_fxUnitMix[unit]->getParameter(), 1.0);
                    }
                }
                const double a = qBound(0.0,
                        std::abs(lvl) * rule.value(QStringLiteral("intensity"), 0.8).toDouble(),
                        1.0);
                if (a < 0.03) {
                    continue;
                }
                fx.active = true;
                const QString beh = rule.value(QStringLiteral("behavior")).toString();
                const bool dC = rule.value(QStringLiteral("color")).toInt() > 0;
                const bool dD = rule.value(QStringLiteral("dimmer")).toInt() > 0;
                const bool dM = rule.value(QStringLiteral("motor")).toInt() > 0;
                const bool dS = rule.value(QStringLiteral("strobe")).toInt() > 0;
                const bool dL = rule.value(QStringLiteral("laser")).toInt() > 0;
                auto unitColor = [](int idx) {
                    std::array<double, 5> c = {0, 0, 0, 0, 0};
                    const int i = qBound(0, idx, kColorCount - 1);
                    for (size_t k = 0; k < 5; ++k) {
                        c[k] = kColorTable[i][k];
                    }
                    return c;
                };

                if (beh == QLatin1String("tint")) {
                    // Filter knob left = low-pass (warm/dark), right = high-pass (bright/airy)
                    if (dC) {
                        fx.colorSet = true;
                        fx.color = unitColor(lvl < 0.0 ? I("color_low", 0) : I("color_high", 4));
                        fx.colorW = std::max(fx.colorW, a);
                    }
                    if (dD && lvl < 0.0) {
                        fx.dimMul *= 1.0 - 0.6 * a;
                    }
                    if (dM && lvl > 0.0) {
                        fx.tiltOff += std::sin(now * 0.03) * a * 12.0;
                    }
                    if (dS && lvl > 0.0) {
                        fx.strobe = std::max(fx.strobe, a * 0.5);
                    }
                    if (dL && lvl > 0.0) {
                        fx.laser = true;
                    }
                } else if (beh == QLatin1String("echo")) {
                    if (dD) {
                        fx.dimMul *= 1.0 - a * 0.7 * (1.0 - m_fxTailEnv);
                    }
                    if (dS && m_fxTailEnv > 0.6) {
                        fx.strobe = std::max(fx.strobe, a * 0.5);
                    }
                    if (dL && m_fxTailEnv > 0.5) {
                        fx.laser = true;
                    }
                    if (dM) {
                        fx.tiltOff += m_fxTailEnv * a * 10.0;
                    }
                } else if (beh == QLatin1String("tail")) {
                    if (dD) {
                        fx.dimFloor = std::max(fx.dimFloor, a * 0.6);
                    }
                    if (dM) {
                        fx.tiltOff += std::sin(now * 0.004) * a * 6.0;
                    }
                    if (dL) {
                        fx.laser = true;
                    }
                } else if (beh == QLatin1String("sweep")) {
                    sweepA = std::max(sweepA, a);
                    if (dC) {
                        const double h = (m_fxSweepPhase - std::floor(m_fxSweepPhase)) * 6.0;
                        const int hi = static_cast<int>(h) % 6;
                        const double f = h - std::floor(h);
                        double rr = 0, gg = 0, bb = 0;
                        switch (hi) {
                        case 0: rr = 1; gg = f; break;
                        case 1: rr = 1 - f; gg = 1; break;
                        case 2: gg = 1; bb = f; break;
                        case 3: gg = 1 - f; bb = 1; break;
                        case 4: rr = f; bb = 1; break;
                        default: rr = 1; bb = 1 - f; break;
                        }
                        fx.colorSet = true;
                        fx.color = {rr, gg, bb, 0, 0};
                        fx.colorW = std::max(fx.colorW, a);
                    }
                    if (dM) {
                        fx.panOff += std::sin(m_fxSweepPhase * kTwoPi) * a * 20.0;
                    }
                    if (dL && std::sin(m_fxSweepPhase * kTwoPi) > 0.0) {
                        fx.laser = true;
                    }
                } else if (beh == QLatin1String("strobe")) {
                    if (dS || !(dC || dD || dM || dL)) {
                        fx.strobe = std::max(fx.strobe, a);
                    }
                    if (dL && a > 0.3) {
                        fx.laser = true;
                    }
                    if (dD) {
                        fx.dimMul *= 1.0 - 0.3 * a;
                    }
                } else if (beh == QLatin1String("shake")) {
                    if (dM) {
                        fx.tiltOff += std::sin(now * 0.03) * a * 25.0;
                        fx.panOff += std::cos(now * 0.021) * a * 10.0;
                    }
                    if (dD) {
                        fx.dimMul *= 1.0 - 0.3 * a * (0.5 + 0.5 * std::sin(now * 0.02));
                    }
                    if (dS) {
                        fx.strobe = std::max(fx.strobe, a * 0.4);
                    }
                    if (dL && a > 0.4) {
                        fx.laser = true;
                    }
                }
            }
        }
        m_fxSweepPhase += 0.01 + 0.08 * sweepA;
        m_fxSweepPhase -= std::floor(m_fxSweepPhase);
        if (fx.colorSet) {
            for (size_t i = 0; i < 5; ++i) {
                col[i] = col[i] * (1.0 - fx.colorW) + fx.color[i] * fx.colorW;
            }
            colorOwned = true;
            colorSrc = QStringLiteral("FX");
        }
        if (fx.laser) {
            laserR = true;
            laserG = true;
        }
        if (fx.active) {
            level = std::max(level, 4);
        }

        // --- 5. HotCue LIFO flash overrides color (and optional lasers / micro shake) ---------
        double hotcuePanOff = 0.0;
        if (m_hotcueFlashActive) {
            const int hcMode = I("hotcue_mode", 1);
            const int hcCol = I("hotcue_color_source", 0);
            setColorIdx((hcCol == 0) ? ((m_hotcueLastPad - 1) % 5) : (hcCol - 1));
            colorSrc = QStringLiteral("HOTCUE");
            if (hcMode == 1) {
                laserR = true;
                laserG = true;
            }
            level = 5;
        }
        if (I("hotcue_mode", 1) == 2 && now - m_lastMicroShakeMs < 200) {
            hotcuePanOff = 10.0;
        }

        // --- 3. Dimmer: master x vol x eq x pulse (x fx) -------------------------------------
        double dimMin = normalizeUnit(D("dimmer_min", 0.15));
        double dimMax = normalizeUnit(D("dimmer_max", 1.0));
        if (dimMax < dimMin) {
            std::swap(dimMin, dimMax);
        }
        double volF = 1.0;
        double eqF = 1.0;
        double pulseF = 1.0;
        if (anyDeckPlaying) {
            if (I("vol_dimmer_enabled", 1) > 0) {
                const double pump = qBound(0.0, D("pump_depth", 0.55), 1.0);
                const double vuN = qBound(0.0, vu * 1.3, 1.0);
                volF = dimMin + (dimMax - dimMin) * ((1.0 - pump) + pump * vuN);
            }
            if (I("dimmer_eq_dominant", 0) > 0) {
                eqF = 0.2 + 0.8 * std::max({eLow, eMid, eHigh});
            }
            if (I("beat_transient_enabled", 1) > 0) {
                const bool invertDuck = I("invert_duck_active", 0) > 0;
                pulseF = invertDuck ? (inBeatFlash ? 0.4 : 1.0) : (inBeatFlash ? 1.0 : 0.7);
            }
            level = std::max(level, 3);
        }
        double dim = m_masterDimmer * volF * eqF * pulseF * fx.dimMul;
        if (!anyDeckPlaying && m_lastMusicPlayingMs > 0) {
            static const double kFadeSecs[] = {0.0, 5.0, 10.0, 15.0, 30.0};
            const int fadeIdx = qBound(0, I("fade_close_duration", 0), 4);
            const double fadeSec = kFadeSecs[fadeIdx];
            if (fadeSec > 0.0) {
                const double elapsedSec = static_cast<double>(now - m_lastMusicPlayingMs) / 1000.0;
                dim *= qBound(0.0, 1.0 - (elapsedSec / fadeSec), 1.0);
            }
        }
        dim = std::max(dim, fx.dimFloor * m_masterDimmer);
        if (testing) {
            dim = 1.0;
        }
        finalDim = qBound(0.0, dim, 1.0);
        out[kChDimmer] = static_cast<char>(qRound(255.0 * finalDim));

        // --- 6. Strobe (CH 6, real strobe channel) -----------------------------------------------
        double strobeRate = std::max(D("strobe_rate", 0.0), fx.strobe);
        if (m_strobe && strobeRate <= 0.05) {
            strobeRate = 0.6;
        }
        if (strobeRate > 0.02 && !testing) {
            out[kChStrobe] = static_cast<char>(qBound(10, qRound(10.0 + strobeRate * 245.0), 255));
            level = 5;
        }

        // --- Write color (platinum macro never mixes with RGBW) --------------------------------
        if (testing) {
            col = {0, 0, 0, 1, 0};
            colorOwned = true;
        }
        if (colorOwned) {
            const double mxRgbw = std::max({col[0], col[1], col[2], col[3]});
            if (col[4] > 0.0 && col[4] > mxRgbw) {
                out[kChRed] = 0;
                out[kChGreen] = 0;
                out[kChBlue] = 0;
                out[kChWhite] = 0;
                out[kChPlatinum] = static_cast<char>(152);
            } else {
                for (size_t i = 0; i < 4; ++i) {
                    out[kChRed + static_cast<int>(i)] = static_cast<char>(
                            qBound(0, qRound(255.0 * qBound(0.0, col[i], 1.0)), 255));
                }
                out[kChPlatinum] = 0;
            }
        }
        if (static_cast<quint8>(out[kChPlatinum]) == 152) {
            out[kChRed] = 0;
            out[kChGreen] = 0;
            out[kChBlue] = 0;
            out[kChWhite] = 0;
        }
        if (laserR) {
            out[kChLaserRed] = static_cast<char>(255);
        }
        if (laserG) {
            out[kChLaserGreen] = static_cast<char>(255);
        }

        // --- Motors: 3 independent axes + optional TILT link ------------------------------------
        const bool motionPlaying = anyDeckPlaying || m_motorActive;
        double cycPan = 0.0;
        double cycT1 = 0.0;
        double cycT2 = 0.0;
        double pan = computeAxisValue(QStringLiteral("pan"), 0, beatsAdvance, kPanUnitsPerDeg, 128.0,
                motionPlaying, m_panPhase, &cycPan);
        double t1 = computeAxisValue(QStringLiteral("tilt1"), 1, beatsAdvance, kTiltUnitsPerDeg, 64.0,
                motionPlaying, m_tilt1Phase, &cycT1);
        double t2 = 0.0;
        const int link = I("tilt_link", 2);
        if (link == 0) {
            t2 = computeAxisValue(QStringLiteral("tilt2"), 2, beatsAdvance, kTiltUnitsPerDeg, 64.0,
                    motionPlaying, m_tilt2Phase, &cycT2);
        } else {
            const double c1 = resolveAxisCenter(QStringLiteral("tilt1"), 1, 64.0);
            const double c2 = resolveAxisCenter(QStringLiteral("tilt2"), 2, 64.0);
            const double delta = t1 - c1;
            t2 = c2 + (link == 1 ? delta : -delta);
            cycT2 = cycT1;
        }
        pan += fx.panOff + hotcuePanOff;
        t1 += fx.tiltOff;
        t2 += fx.tiltOff;
        if (I("calib_active", 0) > 0) {
            pan = D("calib_pan", 128.0);
            t1 = D("calib_tilt1", 64.0);
            t2 = D("calib_tilt2", 64.0);
        } else if (testing) {
            pan = 128.0;
            t1 = 64.0;
            t2 = 64.0;
        }
        m_lastFrozenPan = qBound(0, qRound(pan), 255);
        m_lastFrozenTilt1 = qBound(0, qRound(t1), 255);
        m_lastFrozenTilt2 = qBound(0, qRound(t2), 255);
        out[kChPan] = static_cast<char>(m_lastFrozenPan);
        out[kChTilt1] = static_cast<char>(m_lastFrozenTilt1);
        out[kChTilt2] = static_cast<char>(m_lastFrozenTilt2);

        // CH 4: head speed follows the fastest moving axis (fast cycle => fast head). Many heads treat
        // 0 as fastest; ch4_invert flips it for fixtures where 255 is fastest.
        if (I("ch4_auto", 1) > 0 && motionPlaying) {
            double fastest = 0.0;
            for (double c : {cycPan, cycT1, cycT2}) {
                if (c > 0.0) {
                    fastest = fastest == 0.0 ? c : std::min(fastest, c);
                }
            }
            if (fastest > 0.0) {
                const double s = qBound(0.05, 1.0 - (std::log2(fastest) + 1.0) / 8.0, 1.0);
                const double v = I("ch4_invert", 0) > 0 ? s : 1.0 - s;
                out[kChSpeed] = static_cast<char>(qBound(0, qRound(255.0 * v), 255));
            }
        }

        // --- Live priority summary --------------------------------------------------------------
        const bool parked = I("motors_parked", 0) > 0;
        summary = tr("COLOR: %1  DIM: %2%  MOT: %3  CH14-16: 0")
                          .arg(colorSrc)
                          .arg(qRound(finalDim * 100.0))
                          .arg(parked ? tr("PARADOS") : tr("3-EJES"));
    }

    // --- Live fixture monitor (for UI & VJ Stage) -------------------------------------------------
    const bool isPlat = static_cast<quint8>(out[kChPlatinum]) == 152;
    const double dimNow = static_cast<quint8>(out[kChDimmer]) / 255.0;
    auto shade = [dimNow](int v) { return qMin(255, static_cast<int>(v * (0.15 + 0.85 * dimNow))); };
    const int r = isPlat ? shade(210) : shade(qMin(255, static_cast<quint8>(out[kChRed]) + static_cast<quint8>(out[kChWhite]) / 2));
    const int g = isPlat ? shade(225) : shade(qMin(255, static_cast<quint8>(out[kChGreen]) + static_cast<quint8>(out[kChWhite]) / 2));
    const int b = isPlat ? shade(255) : shade(qMin(255, static_cast<quint8>(out[kChBlue]) + static_cast<quint8>(out[kChWhite]) / 2));
    const QString newColor = QStringLiteral("#%1%2%3")
                                     .arg(r, 2, 16, QLatin1Char('0'))
                                     .arg(g, 2, 16, QLatin1Char('0'))
                                     .arg(b, 2, 16, QLatin1Char('0'));
    const bool newLaserR = static_cast<quint8>(out[kChLaserRed]) > 0;
    const bool newLaserG = static_cast<quint8>(out[kChLaserGreen]) > 0;
    const int newPan = static_cast<quint8>(out[kChPan]);
    const int newTilt1 = static_cast<quint8>(out[kChTilt1]);
    const int newTilt2 = static_cast<quint8>(out[kChTilt2]);
    const double newDim = dimNow;

    const bool summaryDue = (s_tickCount % 5 == 0) || level != m_livePriorityLevel;
    bool changed = newColor != m_liveColor || newLaserR != m_liveLaserRed || newLaserG != m_liveLaserGreen ||
            newPan != m_livePan || newTilt1 != m_liveTilt1 || newTilt2 != m_liveTilt2 ||
            isPlat != m_livePlatinum || inBeatFlash != m_liveBeatPulse ||
            std::abs(newDim - m_liveDimmer) > 0.004 || std::abs(vu - m_liveVu) > 0.004 ||
            deck != m_onAirDeck;
    if (!frozen && (std::abs(eLow - m_liveEqLow) > 0.02 || std::abs(eMid - m_liveEqMid) > 0.02 ||
                           std::abs(eHigh - m_liveEqHigh) > 0.02)) {
        changed = true;
    }
    if (summaryDue && (level != m_livePriorityLevel || summary != m_liveWinnerSummary)) {
        changed = true;
    }
    if (changed) {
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
        m_liveEqLow = eLow;
        m_liveEqMid = eMid;
        m_liveEqHigh = eHigh;
        if (summaryDue) {
            m_livePriorityLevel = level;
            m_liveWinnerSummary = summary;
        }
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
