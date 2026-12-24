#include "qml/qmlcontrollerlearningproxy.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSet>
#include <QThread>
#include <QUrl>
#ifdef Q_OS_ANDROID
#include <QCoreApplication>
#include <QJniObject>
#endif

#include "control/controlobject.h"
#include "control/controlpushbutton.h"
#include "controllers/controllermanager.h"
#include "controllers/learningutils.h"
#include "controllers/midi/legacymidicontrollermapping.h"
#include "controllers/midi/midicontroller.h"
#include "controllers/midi/midiutils.h"
#include "moc_qmlcontrollerlearningproxy.cpp"
#include "qml/qmlpreferencesproxy.h"

namespace mixxx {
namespace qml {

namespace {

// A control is learned once its messages stop for this long (a knob turned
// sends many)
constexpr int kSettleMillis = 250;

struct ControlSemantics {
    QString buttonMode{QStringLiteral("momentary")};
    QString knobMode{QStringLiteral("normal")};
    bool isButton{true};
};

ControlSemantics classifyControlSemantics(const ConfigKey& key) {
    ControlSemantics result;
    const QString& item = key.item;

    // 1. Relative encoders / jogs / browse (Mixxx / Serato / Rekordbox / Reloop Ready)
    if (item == QLatin1String("MoveVertical") ||
            item == QLatin1String("MoveHorizontal") ||
            item == QLatin1String("SelectTrackKnob") ||
            item == QLatin1String("jog") ||
            item == QLatin1String("wheel") ||
            item == QLatin1String("waveform_zoom") ||
            item == QLatin1String("beatloop_size") ||
            item == QLatin1String("beatjump") ||
            item == QLatin1String("loop_move")) {
        result.isButton = false;
        result.knobMode = QStringLiteral("relative");
        return result;
    }

    // 2. One-shot triggers (fire on press, ignore release)
    if (item == QLatin1String("LoadSelectedTrack") ||
            item == QLatin1String("eject") ||
            item == QLatin1String("start") ||
            item == QLatin1String("CloneFromDeck") ||
            item == QLatin1String("smart_sync") ||
            item == QLatin1String("sync_disable") ||
            item == QLatin1String("pad_mode_cue") ||
            item == QLatin1String("pad_mode_stem") ||
            item == QLatin1String("pad_mode_loop") ||
            item == QLatin1String("pad_mode_grid") ||
            item == QLatin1String("beatgrid_start") ||
            item == QLatin1String("beatgrid_downbeat") ||
            item == QLatin1String("beatgrid_beat") ||
            item == QLatin1String("beatgrid_remove") ||
            item == QLatin1String("beatgrid_clear_all") ||
            item == QLatin1String("beatgrid_adjust_down") ||
            item == QLatin1String("beatgrid_adjust_up") ||
            item == QLatin1String("beatgrid_shift_left") ||
            item == QLatin1String("beatgrid_shift_right") ||
            item == QLatin1String("beatgrid_save") ||
            item == QLatin1String("beatgrid_cancel") ||
            item == QLatin1String("analyze_deck") ||
            item == QLatin1String("reanalyze_beats") ||
            item == QLatin1String("tracksense_scan") ||
            item == QLatin1String("waveform_split_stems") ||
            item == QLatin1String("beatgrid_popup") ||
            item == QLatin1String("analyze_selected_grid") ||
            item == QLatin1String("analyze_selected_all") ||
            item == QLatin1String("load_selected_deck1") ||
            item == QLatin1String("load_selected_deck2") ||
            item == QLatin1String("toggle_smart_sync") ||
            item == QLatin1String("toggle_bar_align") ||
            item == QLatin1String("toggle_speed_reset") ||
            item == QLatin1String("beatjump_forward") ||
            item == QLatin1String("beatjump_backward") ||
            item == QLatin1String("beatjump_size_halve") ||
            item == QLatin1String("beatjump_size_double") ||
            item == QLatin1String("beatloop_activate") ||
            item == QLatin1String("loop_halve") ||
            item == QLatin1String("loop_double") ||
            item == QLatin1String("reloop_andstop") ||
            item == QLatin1String("cue_clear") ||
            (item.startsWith(QLatin1String("hotcue_")) && item.endsWith(QLatin1String("_clear"))) ||
            (item.startsWith(QLatin1String("beatloop_")) &&
                    (item.endsWith(QLatin1String("_toggle")) ||
                            item.endsWith(QLatin1String("_activate"))))) {
        result.isButton = true;
        result.buttonMode = QStringLiteral("trigger");
        return result;
    }

    // 3. Latching toggles (press to switch on/off)
    if (item == QLatin1String("play") ||
            item == QLatin1String("sync_enabled") ||
            item == QLatin1String("keylock") ||
            item == QLatin1String("quantize") ||
            item == QLatin1String("slip_enabled") ||
            item == QLatin1String("pfl") ||
            item == QLatin1String("mute") ||
            item == QLatin1String("reverse") ||
            item == QLatin1String("reloop_toggle") ||
            item == QLatin1String("loop_enabled") ||
            item == QLatin1String("enabled") ||
            item == QLatin1String("vinylcontrol_enabled") ||
            item == QLatin1String("headSplit") ||
            item == QLatin1String("talkover") ||
            item == QLatin1String("passthrough") ||
            item == QLatin1String("scene_on") ||
            item == QLatin1String("xpad_overdub") ||
            item == QLatin1String("fx_source_input") ||
            item == QLatin1String("fx_source_xpad") ||
            item == QLatin1String("beatlock") ||
            item == QLatin1String("bpmlock") ||
            (item.startsWith(QLatin1String("group_")) && item.endsWith(QLatin1String("_enable")))) {
        result.isButton = true;
        result.buttonMode = QStringLiteral("toggle");
        return result;
    }

    // 4. Hold / Momentary buttons (active while held)
    if (item == QLatin1String("cue_default") ||
            item == QLatin1String("cue_gotoandplay") ||
            item == QLatin1String("cue_gotoandstop") ||
            item == QLatin1String("reverseroll") ||
            item == QLatin1String("sync_key") ||
            item == QLatin1String("beatsync") ||
            item == QLatin1String("beatsync_tempo") ||
            item == QLatin1String("rate_temp_up") ||
            item == QLatin1String("rate_temp_down") ||
            item == QLatin1String("rate_perm_up") ||
            item == QLatin1String("rate_perm_down") ||
            (item.startsWith(QLatin1String("hotcue_")) && item.endsWith(QLatin1String("_activate"))) ||
            (item.startsWith(QLatin1String("beatlooproll_")) && item.endsWith(QLatin1String("_activate")))) {
        result.isButton = true;
        result.buttonMode = QStringLiteral("momentary");
        return result;
    }

    // 5. Fallback to Mixxx engine ControlObject / ControlPushButton metadata
    if (ControlObject::exists(key)) {
        if (ControlObject* pControl = ControlObject::getControl(key)) {
            if (auto* pButton = qobject_cast<ControlPushButton*>(pControl)) {
                result.isButton = true;
                switch (pButton->getButtonMode()) {
                case mixxx::control::ButtonMode::Toggle:
                case mixxx::control::ButtonMode::PowerWindow:
                    result.buttonMode = QStringLiteral("toggle");
                    break;
                case mixxx::control::ButtonMode::Trigger:
                    result.buttonMode = QStringLiteral("trigger");
                    break;
                case mixxx::control::ButtonMode::Push:
                case mixxx::control::ButtonMode::LongPressLatching:
                default:
                    result.buttonMode = QStringLiteral("momentary");
                    break;
                }
                return result;
            }
            result.isButton = false;
            result.knobMode = QStringLiteral("normal");
            return result;
        }
    }

    return result;
}

QList<MidiController*> availableMidiControllers() {
    QList<MidiController*> result;
    const auto pManager = QmlControllerManagerProxy::manager();
    if (!pManager) {
        return result;
    }
    const auto controllers = pManager->getControllers();
    for (Controller* pController : controllers) {
        auto* pMidi = qobject_cast<MidiController*>(pController);
        if (pMidi && pMidi->isInputDevice()) {
            result.append(pMidi);
        }
    }
    return result;
}

QString describe(const MidiInputMappings& mappings) {
    QStringList parts;
    for (const MidiInputMapping& mapping : mappings) {
        const MidiOpCode opCode = MidiUtils::opCodeFromStatus(mapping.key.status);
        const QString number = QStringLiteral("0x%1").arg(
                QString::number(mapping.key.control, 16).toUpper().rightJustified(2, '0'));
        QString kind;
        switch (opCode) {
        case MidiOpCode::NoteOn:
        case MidiOpCode::NoteOff:
            kind = QStringLiteral("note %1").arg(number);
            break;
        case MidiOpCode::ControlChange:
            kind = QStringLiteral("CC %1").arg(number);
            break;
        case MidiOpCode::PitchBendChange:
            kind = QStringLiteral("pitch bend");
            break;
        default:
            kind = number;
            break;
        }
        parts.append(QStringLiteral("%1, ch %2")
                             .arg(kind)
                             .arg(MidiUtils::channelFromStatus(mapping.key.status) + 1));
    }
    parts.removeDuplicates();
    return parts.join(QStringLiteral(" · "));
}

// The function prefix of the script of learned mappings
const QString kScriptPrefix = QStringLiteral("LearnedMap");

/// A note off as the note on of its note, other messages as they are
MidiKey normalized(MidiKey key) {
    if (MidiUtils::opCodeFromStatus(key.status) == MidiOpCode::NoteOff) {
        return MidiKey(static_cast<unsigned char>(0x90 | (key.status & 0x0F)), key.control);
    }
    return key;
}

bool isNote(MidiKey key) {
    return MidiUtils::opCodeFromStatus(key.status) == MidiOpCode::NoteOn;
}

QString describeKey(MidiKey key) {
    const QString number = QStringLiteral("0x%1").arg(
            QString::number(key.control, 16).toUpper().rightJustified(2, '0'));
    return QStringLiteral("%1 %2, ch %3")
            .arg(isNote(key) ? QStringLiteral("note") : QStringLiteral("CC"),
                    number)
            .arg(MidiUtils::channelFromStatus(key.status) + 1);
}

/// The JavaScript of the learned mappings: SHIFT layers, long and double
/// presses, combinations, toggles, knob modes and lights. The entries and the
/// SHIFT buttons are written before it by writeScript().
const char* const kScriptBody = R"JS(
LearnedMap.LONG_MS = 500;
LearnedMap.DOUBLE_MS = 300;
// Functions that a button switches on and off when its mode is "auto"
LearnedMap.toggles = ["play", "sync_enabled", "keylock", "quantize", "slip_enabled", "pfl", "mute",
    "reverse", "reloop_toggle", "loop_enabled", "enabled", "vinylcontrol_enabled", "headSplit",
    "talkover", "passthrough", "scene_on", "xpad_overdub", "fx_source_input", "fx_source_xpad",
    "beatlock", "bpmlock"];
// Functions that fire once on press and ignore release
LearnedMap.triggers = ["LoadSelectedTrack", "eject", "start", "CloneFromDeck",
    "beatjump_forward", "beatjump_backward", "beatjump_size_halve", "beatjump_size_double",
    "beatloop_activate", "loop_halve", "loop_double", "reloop_andstop", "cue_clear"];
LearnedMap.held = {};
LearnedMap.state = {};

LearnedMap.keyOf = function(status, control) {
    let type = status & 0xF0;
    if (type === 0x80) {
        type = 0x90;
    }
    return (type | (status & 0x0F)) + ":" + control;
};

LearnedMap.isToggle = function(entry) {
    if (entry.buttonMode === "toggle") {
        return true;
    }
    if (entry.buttonMode === "momentary" || entry.buttonMode === "trigger") {
        return false;
    }
    return LearnedMap.toggles.indexOf(entry.item) >= 0;
};

LearnedMap.isTrigger = function(entry) {
    if (entry.buttonMode === "trigger") {
        return true;
    }
    if (entry.buttonMode === "toggle" || entry.buttonMode === "momentary") {
        return false;
    }
    return LearnedMap.triggers.indexOf(entry.item) >= 0;
};

LearnedMap.down = function(entry) {
    if (LearnedMap.isToggle(entry)) {
        engine.setValue(entry.group, entry.item, engine.getValue(entry.group, entry.item) ? 0 : 1);
    } else {
        engine.setValue(entry.group, entry.item, 1);
    }
};

LearnedMap.up = function(entry) {
    if (!LearnedMap.isToggle(entry) && !LearnedMap.isTrigger(entry)) {
        engine.setValue(entry.group, entry.item, 0);
    }
};

LearnedMap.pulse = function(entry) {
    LearnedMap.down(entry);
    LearnedMap.up(entry);
};

LearnedMap.init = function() {
    LearnedMap.entries.forEach(function(entry) {
        if (!entry.button && entry.knobMode === "soft") {
            engine.softTakeover(entry.group, entry.item, true);
        }
        if (entry.button && entry.led && entry.trigger === "press") {
            engine.makeConnection(entry.group, entry.item, function(value) {
                midi.sendShortMsg(entry.status, entry.control, value > 0 ? 0x7F : 0x00);
            }).trigger();
        }
    });
};

LearnedMap.shutdown = function() {
    LearnedMap.entries.forEach(function(entry) {
        if (entry.button && entry.led) {
            midi.sendShortMsg(entry.status, entry.control, 0x00);
        }
    });
};

/// The layer of the held SHIFT buttons
LearnedMap.layer = function() {
    if (LearnedMap.shifts[0] && LearnedMap.held[LearnedMap.shifts[0]]) {
        return "shift1";
    }
    if (LearnedMap.shifts[1] && LearnedMap.held[LearnedMap.shifts[1]]) {
        return "shift2";
    }
    return "press";
};

LearnedMap.knob = function(entry, value, status) {
    if (entry.knobMode === "relative") {
        const delta = value < 64 ? value : value - 128;
        if (entry.item === "beatloop_size") {
            let v = engine.getValue(entry.group, entry.item) || 4.0;
            v = delta > 0 ? v * 2 : v / 2;
            engine.setValue(entry.group, entry.item, Math.max(0.03125, Math.min(32, v)));
        } else if (entry.item === "jog" || entry.group === "[Library]") {
            engine.setValue(entry.group, entry.item, delta);
        } else {
            const parameter = engine.getParameter(entry.group, entry.item) + delta / 100;
            engine.setParameter(entry.group, entry.item, Math.max(0, Math.min(1, parameter)));
        }
        return;
    }
    let parameter = value / 127;
    if (entry.knobMode === "invert") {
        parameter = 1 - parameter;
    }
    engine.setParameter(entry.group, entry.item, parameter);
};

LearnedMap.input = function(channel, control, value, status) {
    const key = LearnedMap.keyOf(status, control);
    const type = status & 0xF0;
    const pressed = (type === 0x90 || type === 0xB0) && value > 0;
    if (type === 0x90 || type === 0x80 || type === 0xB0) {
        LearnedMap.held[key] = pressed;
    }
    if (LearnedMap.shifts.indexOf(key) >= 0) {
        return;
    }
    const entries = LearnedMap.entries.filter(function(entry) {
        return entry.key === key;
    });
    if (entries.length === 0) {
        return;
    }
    const layer = LearnedMap.layer();
    if (!entries[0].button) {
        const knob = entries.find(function(entry) {
            return entry.trigger === layer;
        }) || entries.find(function(entry) {
            return entry.trigger === "press";
        });
        if (knob) {
            LearnedMap.knob(knob, value, status);
        }
        return;
    }

    const state = LearnedMap.state[key] || (LearnedMap.state[key] = {});
    const of = function(trigger) {
        return entries.filter(function(entry) {
            return entry.trigger === trigger;
        });
    };
    if (pressed) {
        // A combination: the other button is held
        const combos = entries.filter(function(entry) {
            return entry.trigger === "combo" && LearnedMap.held[entry.combo];
        });
        if (combos.length > 0) {
            combos.forEach(LearnedMap.down);
            state.active = combos;
            return;
        }
        const longs = of("long");
        const doubles = of("double");
        if (layer !== "press" || (longs.length === 0 && doubles.length === 0)) {
            state.active = of(layer);
            state.active.forEach(LearnedMap.down);
            return;
        }
        // Waiting to know whether it is a long, double or plain press
        state.pending = true;
        state.longFired = false;
        if (longs.length > 0) {
            state.longTimer = engine.beginTimer(LearnedMap.LONG_MS, function() {
                state.longTimer = 0;
                state.longFired = true;
                longs.forEach(LearnedMap.down);
            }, true);
        }
        return;
    }

    if (state.active) {
        state.active.forEach(LearnedMap.up);
        state.active = null;
        return;
    }
    if (!state.pending) {
        return;
    }
    state.pending = false;
    if (state.longFired) {
        of("long").forEach(LearnedMap.up);
        return;
    }
    if (state.longTimer) {
        engine.stopTimer(state.longTimer);
        state.longTimer = 0;
    }
    const doubles = of("double");
    if (doubles.length === 0) {
        of("press").forEach(LearnedMap.pulse);
        return;
    }
    if (state.tapTimer) {
        engine.stopTimer(state.tapTimer);
        state.tapTimer = 0;
        doubles.forEach(LearnedMap.pulse);
        return;
    }
    state.tapTimer = engine.beginTimer(LearnedMap.DOUBLE_MS, function() {
        state.tapTimer = 0;
        of("press").forEach(LearnedMap.pulse);
    }, true);
};
)JS";

const QString kProfilesDir = QStringLiteral("/storage/emulated/0/Mixxx/profiles/");

QString safeProfileSlug(const QString& name) {
    QString slug = name.trimmed();
    slug.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9 _.-]")), QStringLiteral("_"));
    slug.replace(QLatin1Char(' '), QLatin1Char('_'));
    return slug;
}

} // namespace

QmlControllerLearningProxy::QmlControllerLearningProxy(QObject* pParent)
        : QObject(pParent),
          m_listening(false),
          m_listenShift(-1) {
    m_settleTimer.setSingleShot(true);
    m_settleTimer.setInterval(kSettleMillis);
    connect(&m_settleTimer, &QTimer::timeout, this, &QmlControllerLearningProxy::slotSettled);

    // Ensure universal UI-action ControlPushButtons exist for hardware MIDI mapping.
    auto ensureBtn = [](const QString& group, const QString& item) {
        const ConfigKey ck(group, item);
        if (!ControlObject::exists(ck)) {
            auto* pBtn = new ControlPushButton(ck);
            pBtn->setButtonMode(mixxx::control::ButtonMode::Trigger);
            pBtn->setParent(qApp);
        }
    };
    const QStringList deckKeys = {
            QStringLiteral("pad_mode_cue"),
            QStringLiteral("pad_mode_stem"),
            QStringLiteral("pad_mode_loop"),
            QStringLiteral("pad_mode_grid"),
            QStringLiteral("beatgrid_start"),
            QStringLiteral("beatgrid_downbeat"),
            QStringLiteral("beatgrid_beat"),
            QStringLiteral("beatgrid_remove"),
            QStringLiteral("beatgrid_clear_all"),
            QStringLiteral("beatgrid_adjust_down"),
            QStringLiteral("beatgrid_adjust_up"),
            QStringLiteral("beatgrid_shift_left"),
            QStringLiteral("beatgrid_shift_right"),
            QStringLiteral("beatgrid_cancel"),
            QStringLiteral("beatgrid_save"),
            QStringLiteral("analyze_deck"),
            QStringLiteral("reanalyze_beats"),
            QStringLiteral("tracksense_scan"),
            QStringLiteral("waveform_split_stems"),
            QStringLiteral("beatgrid_popup"),
    };
    for (int d = 1; d <= 4; ++d) {
        const QString g = QStringLiteral("[Channel%1]").arg(d);
        for (const QString& k : deckKeys) {
            ensureBtn(g, k);
        }
    }
    ensureBtn(QStringLiteral("[Library]"), QStringLiteral("analyze_selected_grid"));
    ensureBtn(QStringLiteral("[Library]"), QStringLiteral("analyze_selected_all"));
    ensureBtn(QStringLiteral("[Library]"), QStringLiteral("load_selected_deck1"));
    ensureBtn(QStringLiteral("[Library]"), QStringLiteral("load_selected_deck2"));
    ensureBtn(QStringLiteral("[App]"), QStringLiteral("toggle_smart_sync"));
    ensureBtn(QStringLiteral("[App]"), QStringLiteral("toggle_bar_align"));
    ensureBtn(QStringLiteral("[App]"), QStringLiteral("toggle_speed_reset"));
    if (const auto pManager = QmlControllerManagerProxy::manager()) {
        connect(pManager.get(),
                &ControllerManager::devicesChanged,
                this,
                &QmlControllerLearningProxy::controllersChanged);
    }
    refreshProfiles();
}

QmlControllerLearningProxy::~QmlControllerLearningProxy() {
    disconnectController();
}

// static
QmlControllerLearningProxy* QmlControllerLearningProxy::create(QQmlEngine* pQmlEngine, QJSEngine*) {
    return new QmlControllerLearningProxy(pQmlEngine);
}

QStringList QmlControllerLearningProxy::controllers() const {
    QStringList names;
    for (MidiController* pController : availableMidiControllers()) {
        names.append(pController->getName());
    }
    return names;
}

QStringList QmlControllerLearningProxy::shifts() const {
    QStringList result;
    for (const auto& shift : m_shifts) {
        result.append(shift ? describeKey(*shift) : QString());
    }
    return result;
}

QStringList QmlControllerLearningProxy::learned() const {
    QStringList result;
    for (const ConfigKey& key : m_learnedKeys) {
        result.append(key.group + QLatin1Char(',') + key.item);
    }
    return result;
}

QString QmlControllerLearningProxy::activeControllerName() const {
    return m_pController ? m_pController->getName() : QString();
}

void QmlControllerLearningProxy::ensureControllerOpen(MidiController* pController) {
    if (!pController || pController->isOpen()) {
        return;
    }
    if (const auto pManager = QmlControllerManagerProxy::manager()) {
        auto pMapping = std::make_shared<LegacyMidiControllerMapping>();
        if (const auto pCurrent = pController->getMapping()) {
            if (const auto* pMidi = dynamic_cast<const LegacyMidiControllerMapping*>(pCurrent.get())) {
                pMapping = std::make_shared<LegacyMidiControllerMapping>(*pMidi);
            }
        }
        const Qt::ConnectionType connType =
                (pManager->thread() == QThread::currentThread())
                ? Qt::DirectConnection
                : Qt::BlockingQueuedConnection;
        QMetaObject::invokeMethod(
                pManager.get(),
                [pManager, pController, pMapping]() {
                    pManager->slotApplyMapping(pController, pMapping, true);
                },
                connType);
    }
}

void QmlControllerLearningProxy::saveCurrentSessionToMap() {
    if (!m_pController) {
        return;
    }
    SessionData data;
    data.learnedMappings = m_learnedMappings;
    data.learnedKeys = m_learnedKeys;
    data.entries = m_entries;
    data.shifts = m_shifts;
    m_sessions[m_pController.data()] = std::move(data);
}

void QmlControllerLearningProxy::switchActiveController(MidiController* pController) {
    if (!pController) {
        return;
    }
    if (m_pController == pController) {
        if (!m_hasAutoDetected) {
            m_hasAutoDetected = true;
            emit activeChanged();
        }
        return;
    }
    saveCurrentSessionToMap();
    if (m_pController) {
        if (!m_autoMode) {
            emit stopLearningRequested();
            disconnect(m_pController, &MidiController::messageReceived, this, &QmlControllerLearningProxy::slotMessageReceived);
        }
        disconnect(this, &QmlControllerLearningProxy::startLearningRequested, m_pController, &MidiController::startLearning);
        disconnect(this, &QmlControllerLearningProxy::stopLearningRequested, m_pController, &MidiController::stopLearning);
        disconnect(this, &QmlControllerLearningProxy::learnRequested, m_pController, &MidiController::learnTemporaryInputMappings);
        disconnect(this, &QmlControllerLearningProxy::clearRequested, m_pController, &MidiController::clearTemporaryInputMappings);
    }
    const SessionData nextData = m_sessions.value(pController);
    m_learnedMappings = nextData.learnedMappings;
    m_learnedKeys = nextData.learnedKeys;
    m_entries = nextData.entries;
    m_shifts = nextData.shifts;
    m_hasAutoDetected = true;
    connectController(pController);
    emit activeChanged();
    emit learnedChanged();
    emit shiftsChanged();
}

void QmlControllerLearningProxy::clearAutoConnections() {
    for (const auto& conn : std::as_const(m_autoConnections)) {
        disconnect(conn);
    }
    m_autoConnections.clear();
    for (const auto& pCtrl : std::as_const(m_autoControllers)) {
        if (pCtrl) {
            QMetaObject::invokeMethod(pCtrl.data(), "clearTemporaryInputMappings", Qt::QueuedConnection);
            QMetaObject::invokeMethod(pCtrl.data(), "stopLearning", Qt::QueuedConnection);
        }
    }
    m_autoControllers.clear();
    m_autoMode = false;
    m_hasAutoDetected = false;
    m_controllerLocked = false;
}

void QmlControllerLearningProxy::toggleControllerLock() {
    if (!m_pController) {
        return;
    }
    m_controllerLocked = !m_controllerLocked;
    emit activeChanged();
}

void QmlControllerLearningProxy::connectController(MidiController* pController) {
    m_pController = pController;
    if (!m_autoMode) {
        connect(pController,
                &MidiController::messageReceived,
                this,
                &QmlControllerLearningProxy::slotMessageReceived);
    }
    // On the controller thread, like DlgControllerLearning
    connect(this,
            &QmlControllerLearningProxy::startLearningRequested,
            pController,
            &MidiController::startLearning);
    connect(this,
            &QmlControllerLearningProxy::stopLearningRequested,
            pController,
            &MidiController::stopLearning);
    connect(this,
            &QmlControllerLearningProxy::learnRequested,
            pController,
            &MidiController::learnTemporaryInputMappings);
    connect(this,
            &QmlControllerLearningProxy::clearRequested,
            pController,
            &MidiController::clearTemporaryInputMappings);
    emit startLearningRequested();
}

void QmlControllerLearningProxy::disconnectController() {
    if (!m_pController) {
        return;
    }
    emit clearRequested();
    emit stopLearningRequested();
    disconnect(m_pController, nullptr, this, nullptr);
    disconnect(this, nullptr, m_pController, nullptr);
    m_pController.clear();
}

bool QmlControllerLearningProxy::startAuto() {
    const auto ctrls = availableMidiControllers();
    if (ctrls.isEmpty()) {
        return false;
    }
    cancel();
    m_autoMode = true;
    m_hasAutoDetected = false;
    for (MidiController* pCtrl : ctrls) {
        ensureControllerOpen(pCtrl);
        m_autoControllers.append(pCtrl);
        QMetaObject::invokeMethod(pCtrl, "startLearning", Qt::QueuedConnection);
        auto conn = connect(pCtrl,
                &MidiController::messageReceived,
                this,
                [this, pCtrl](unsigned char status, unsigned char control, unsigned char value) {
                    if (m_controllerLocked && m_pController && pCtrl != m_pController) {
                        return;
                    }
                    if (m_listening) {
                        switchActiveController(pCtrl);
                    }
                    slotMessageReceived(status, control, value);
                });
        m_autoConnections.append(conn);
    }
    connectController(ctrls.first());
    emit activeChanged();
    return true;
}

bool QmlControllerLearningProxy::start(int index) {
    const auto controllers = availableMidiControllers();
    if (index < 0 || index >= controllers.size()) {
        return false;
    }
    cancel();
    MidiController* pController = controllers[index];
    if (!pController->isOpen()) {
        const auto pManager = QmlControllerManagerProxy::manager();
        if (!pManager) {
            return false;
        }
        const QString name = pController->getName();
        const QPointer<QmlControllerLearningProxy> pSelf(this);
        const QPointer<MidiController> pControllerGuard(pController);
        const std::weak_ptr<ControllerManager> pManagerWeak(pManager);
        QMetaObject::invokeMethod(
                pManager.get(),
                [pSelf, pManagerWeak, pControllerGuard, name]() {
                    const auto pManager = pManagerWeak.lock();
                    if (!pManager || !pControllerGuard) {
                        return;
                    }
                    const bool opened = pManager->slotOpenController(pControllerGuard.data());
                    if (!pSelf) {
                        return;
                    }
                    QMetaObject::invokeMethod(
                            pSelf.data(),
                            [pSelf, pControllerGuard, name, opened]() {
                                if (pSelf && !opened &&
                                        pSelf->m_pController.data() == pControllerGuard.data()) {
                                    emit pSelf->openFailed(name);
                                }
                            },
                            Qt::QueuedConnection);
                },
                Qt::QueuedConnection);
    }
    connectController(pController);
    emit activeChanged();
    return true;
}

bool QmlControllerLearningProxy::startByName(const QString& controllerName) {
    const auto controllers = availableMidiControllers();
    for (int i = 0; i < controllers.size(); ++i) {
        if (controllers[i]->getName() == controllerName) {
            return start(i);
        }
    }
    return false;
}

void QmlControllerLearningProxy::listen(const QString& group, const QString& key) {
    if (!m_pController) {
        return;
    }
    m_listenKey = ConfigKey(group, key);
    m_listenOptions.clear();
    m_listenShift = -1;
    m_messages.clear();
    m_settleTimer.stop();
    m_listening = true;
    emit listeningChanged();
}

void QmlControllerLearningProxy::listenWith(
        const QString& group, const QString& key, const QVariantMap& options) {
    listen(group, key);
    m_listenOptions = options;
}

void QmlControllerLearningProxy::listenShift(int which) {
    if (!m_pController || which < 0 || which > 1) {
        return;
    }
    listen(QString(), QString());
    m_listenShift = which;
}

void QmlControllerLearningProxy::clearShift(int which) {
    if (which < 0 || which > 1) {
        return;
    }
    m_shifts[which].reset();
    emit shiftsChanged();
    emit learnedChanged();
}

void QmlControllerLearningProxy::stopListening() {
    m_settleTimer.stop();
    m_messages.clear();
    if (m_listening) {
        m_listening = false;
        emit listeningChanged();
    }
}

void QmlControllerLearningProxy::slotMessageReceived(
        unsigned char status, unsigned char control, unsigned char value) {
    const MidiOpCode opCode = MidiUtils::opCodeFromStatus(status);
    m_lastMessage = MidiUtils::isMessageTwoBytes(opCode)
            ? QStringLiteral("0x%1 0x%2 0x%3")
                      .arg(QString::number(status, 16).toUpper(),
                              QString::number(control, 16).toUpper().rightJustified(2, '0'),
                              QString::number(value, 16).toUpper().rightJustified(2, '0'))
            : QStringLiteral("0x%1 0x%2")
                      .arg(QString::number(status, 16).toUpper(),
                              QString::number(control, 16).toUpper().rightJustified(2, '0'));
    emit lastMessageChanged();
    if (!m_listening) {
        return;
    }
    m_messages.append(qMakePair(MidiKey(status, control), value));
    m_settleTimer.start();
}

void QmlControllerLearningProxy::slotSettled() {
    if (!m_listening || m_messages.isEmpty()) {
        return;
    }
    // The buttons pressed, in order, and the values of each control
    QList<MidiKey> pressed;
    QHash<quint16, QSet<int>> values;
    MidiKey lastKey;
    for (const auto& [midiKey, value] : std::as_const(m_messages)) {
        const MidiKey key = normalized(midiKey);
        lastKey = key;
        const MidiOpCode opCode = MidiUtils::opCodeFromStatus(midiKey.status);
        values[key.key].insert(value);
        const bool press = (opCode == MidiOpCode::NoteOn || opCode == MidiOpCode::ControlChange) &&
                value > 0;
        if (press && !std::any_of(pressed.begin(), pressed.end(), [&key](const MidiKey& other) {
                return other.key == key.key;
            })) {
            pressed.append(key);
        }
    }

    if (m_listenShift >= 0) {
        const int which = m_listenShift;
        m_listenShift = -1;
        m_listening = false;
        m_messages.clear();
        emit listeningChanged();
        if (pressed.isEmpty()) {
            emit controlNotLearned(QString(), QString());
            return;
        }
        m_shifts[which] = pressed.first();
        emit shiftsChanged();
        emit learnedChanged();
        emit controlLearned(QString(),
                QStringLiteral("shift%1").arg(which + 1),
                describeKey(pressed.first()));
        return;
    }

    if (!m_listenOptions.isEmpty()) {
        const ControlSemantics sem = classifyControlSemantics(m_listenKey);
        Entry entry;
        entry.key = m_listenKey;
        entry.trigger = m_listenOptions.value(QStringLiteral("trigger"), QStringLiteral("press")).toString();
        const QString rawButtonMode = m_listenOptions.value(QStringLiteral("buttonMode"), QStringLiteral("auto")).toString();
        const QString rawKnobMode = m_listenOptions.value(QStringLiteral("knobMode"), QStringLiteral("normal")).toString();
        entry.buttonMode = (rawButtonMode == QLatin1String("auto")) ? sem.buttonMode : rawButtonMode;
        entry.knobMode = (rawKnobMode == QLatin1String("normal") && sem.knobMode == QLatin1String("relative"))
                ? QStringLiteral("relative")
                : rawKnobMode;
        entry.led = m_listenOptions.value(QStringLiteral("led")).toBool();
        if (entry.needsScript()) {
            m_listening = false;
            m_messages.clear();
            emit listeningChanged();
            const bool combo = entry.trigger == QLatin1String("combo");
            if (combo ? pressed.size() < 2 : (pressed.isEmpty() && values.isEmpty())) {
                emit controlNotLearned(entry.key.group, entry.key.item);
                return;
            }
            if (combo) {
                entry.combo = pressed.first();
                entry.midi = pressed.last();
            } else if (!pressed.isEmpty()) {
                entry.midi = pressed.last();
            } else {
                // A knob: only values moving, no press
                entry.midi = lastKey;
            }
            // A control change of more than on and off values is a knob
            const QSet<int> seen = values.value(entry.midi.key);
            entry.button = isNote(entry.midi) ||
                    std::all_of(seen.begin(), seen.end(), [](int value) {
                        return value == 0 || value == 127;
                    });
            for (int i = m_entries.size() - 1; i >= 0; --i) {
                if ((m_entries[i].key == entry.key && m_entries[i].trigger == entry.trigger) ||
                        (m_entries[i].midi.key == entry.midi.key && m_entries[i].trigger == entry.trigger)) {
                    m_entries.removeAt(i);
                }
            }
            for (int i = m_learnedMappings.size() - 1; i >= 0; --i) {
                const auto& existing = m_learnedMappings[i];
                const bool sameControl = std::holds_alternative<ConfigKey>(existing.control) &&
                        std::get<ConfigKey>(existing.control) == entry.key;
                const bool sameMidi = normalized(existing.key).key == entry.midi.key;
                if (sameControl || sameMidi) {
                    m_learnedMappings.removeAt(i);
                }
            }
            m_entries.append(entry);
            m_learnedKeys.removeAll(entry.key);
            m_learnedKeys.append(entry.key);
            emit learnedChanged();
            QString description = describeKey(entry.midi);
            if (combo) {
                description = describeKey(entry.combo) + QStringLiteral(" + ") + description;
            }
            if (m_autoMode) {
                saveAll();
            }
            m_selectedKey = entry.key;
            emit selectedControlChanged();
            emit controlLearned(entry.key.group,
                    entry.key.item,
                    description + QStringLiteral(" · ") + entry.buttonMode);
            return;
        }
    }
    const ConfigKey key = m_listenKey;
    const MidiInputMappings mappings = LearningUtils::guessMidiInputMappings(key, m_messages);
    m_listening = false;
    m_messages.clear();
    emit listeningChanged();
    if (mappings.isEmpty()) {
        emit controlNotLearned(key.group, key.item);
        return;
    }
    // A function learned again replaces what it had
    for (int i = m_learnedMappings.size() - 1; i >= 0; --i) {
        const auto& existing = m_learnedMappings[i];
        if (std::holds_alternative<ConfigKey>(existing.control) &&
                std::get<ConfigKey>(existing.control) == key) {
            m_learnedMappings.removeAt(i);
        }
    }
    m_learnedMappings.append(mappings);
    // Also as an entry, for the script when it shares its control with
    // functions learned with options
    {
        Entry entry;
        entry.key = key;
        entry.midi = normalized(mappings.first().key);
        entry.button = isNote(entry.midi) || mappings.first().options.testFlag(MidiOption::Button);
        entry.trigger = QStringLiteral("press");
        entry.buttonMode = QStringLiteral("auto");
        entry.knobMode = QStringLiteral("normal");
        for (int i = m_entries.size() - 1; i >= 0; --i) {
            if (m_entries[i].key == key && m_entries[i].trigger == entry.trigger) {
                m_entries.removeAt(i);
            }
        }
        m_entries.append(entry);
    }
    m_learnedKeys.removeAll(key);
    m_learnedKeys.append(key);
    emit learnRequested(mappings);
    emit learnedChanged();
    const QString desc = describe(mappings);
    if (m_autoMode) {
        saveAll();
    }
    m_selectedKey = key;
    emit selectedControlChanged();
    emit controlLearned(key.group, key.item, desc);
}

QString QmlControllerLearningProxy::writeScript(const QString& path) const {
    QJsonArray entries;
    QSet<quint16> scriptKeys;
    for (const auto& shift : m_shifts) {
        if (shift) {
            scriptKeys.insert(shift->key);
        }
    }
    for (const Entry& entry : m_entries) {
        if (entry.needsScript()) {
            scriptKeys.insert(entry.midi.key);
            if (entry.trigger == QLatin1String("combo")) {
                scriptKeys.insert(entry.combo.key);
            }
        }
    }
    const auto keyText = [](MidiKey key) {
        return QStringLiteral("%1:%2").arg(key.status).arg(key.control);
    };
    for (const Entry& entry : m_entries) {
        if (!scriptKeys.contains(entry.midi.key)) {
            continue;
        }
        QJsonObject object;
        object.insert(QStringLiteral("key"), keyText(entry.midi));
        object.insert(QStringLiteral("status"), entry.midi.status);
        object.insert(QStringLiteral("control"), entry.midi.control);
        object.insert(QStringLiteral("group"), entry.key.group);
        object.insert(QStringLiteral("item"), entry.key.item);
        object.insert(QStringLiteral("button"), entry.button);
        object.insert(QStringLiteral("trigger"), entry.trigger);
        object.insert(QStringLiteral("combo"),
                entry.trigger == QLatin1String("combo") ? keyText(entry.combo) : QString());
        object.insert(QStringLiteral("buttonMode"), entry.buttonMode);
        object.insert(QStringLiteral("knobMode"), entry.knobMode);
        object.insert(QStringLiteral("led"), entry.led);
        entries.append(object);
    }
    QJsonArray shifts;
    for (const auto& shift : m_shifts) {
        shifts.append(shift ? QJsonValue(keyText(*shift)) : QJsonValue());
    }
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return QString();
    }
    QByteArray text;
    text += "// Made with Learn controller on Android: the functions learned with\n"
            "// options (SHIFT, long and double presses, combinations, modes, lights)\n\n"
            "// eslint-disable-next-line no-var\n"
            "var LearnedMap = {};\n";
    text += "LearnedMap.entries = " +
            QJsonDocument(entries).toJson(QJsonDocument::Indented).trimmed() + ";\n";
    text += "LearnedMap.shifts = " + QJsonDocument(shifts).toJson(QJsonDocument::Compact) + ";\n";
    text += kScriptBody;
    if (file.write(text) != text.size()) {
        return QString();
    }
    return QFileInfo(path).fileName();
}

QString QmlControllerLearningProxy::save(const QString& name) {
    if (!m_pController || (m_learnedMappings.isEmpty() && m_entries.isEmpty())) {
        return QString();
    }
    // The mapping the controller had, and what was learned over it
    auto pMapping = std::make_shared<LegacyMidiControllerMapping>();
    if (const auto pCurrent = m_pController->getMapping()) {
        if (const auto* pMidi = dynamic_cast<const LegacyMidiControllerMapping*>(pCurrent.get())) {
            pMapping = std::make_shared<LegacyMidiControllerMapping>(*pMidi);
        }
    }
    for (const MidiInputMapping& mapping : std::as_const(m_learnedMappings)) {
        pMapping->removeInputMapping(mapping.key.key);
    }
    for (const MidiInputMapping& mapping : std::as_const(m_learnedMappings)) {
        pMapping->addInputMapping(mapping.key.key, mapping);
    }
    // (The script, below, takes over the controls it plays)
    const QString cleanName = name.trimmed().isEmpty() ? m_pController->getName() : name.trimmed();
    const QString directory = QStringLiteral("/storage/emulated/0/Mixxx/controllers/");
    QDir().mkpath(directory);
    QString fileName = cleanName;
    fileName.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9 _.-]")), QStringLiteral("_"));

    // The controls of the functions learned with options, and those sharing
    // them, go through the script
    QSet<quint16> scriptKeys;
    for (const auto& shift : m_shifts) {
        if (shift) {
            scriptKeys.insert(shift->key);
        }
    }
    for (const Entry& entry : std::as_const(m_entries)) {
        if (entry.needsScript()) {
            scriptKeys.insert(entry.midi.key);
            if (entry.trigger == QLatin1String("combo")) {
                scriptKeys.insert(entry.combo.key);
            }
        }
    }
    if (!scriptKeys.isEmpty()) {
        const QString scriptPath = directory + fileName + QStringLiteral("-scripts.js");
        const QString scriptName = writeScript(scriptPath);
        if (scriptName.isEmpty()) {
            return QString();
        }
        const bool hasLearnedScript = std::any_of(
                pMapping->getScriptFiles().cbegin(),
                pMapping->getScriptFiles().cend(),
                [](const LegacyControllerMapping::ScriptFileInfo& info) {
                    return info.identifier == kScriptPrefix;
                });
        if (!hasLearnedScript) {
            pMapping->addScriptFile(LegacyControllerMapping::ScriptFileInfo{scriptName,
                    kScriptPrefix,
                    QFileInfo(scriptPath),
                    LegacyControllerMapping::ScriptFileInfo::Type::Javascript,
                    false});
        }
        for (const quint16 rawKey : std::as_const(scriptKeys)) {
            MidiKey key;
            key.key = rawKey;
            QList<MidiKey> keys{key};
            if (isNote(key)) {
                keys.append(MidiKey(static_cast<unsigned char>(0x80 | (key.status & 0x0F)),
                        key.control));
            }
            for (const MidiKey& variant : keys) {
                pMapping->removeInputMapping(variant.key);
                pMapping->addInputMapping(variant.key,
                        MidiInputMapping(variant,
                                MidiOptions(MidiOption::Script),
                                ConfigKey(QStringLiteral("[Master]"),
                                        kScriptPrefix + QStringLiteral(".input"))));
            }
        }
    }
    pMapping->setName(cleanName);
    pMapping->setAuthor(QStringLiteral("Mixxx Android (learned)"));
    pMapping->setDescription(QStringLiteral("Made with Learn controller on Android for %1")
                                     .arg(m_pController->getName()));

    const QString path = directory + fileName + QStringLiteral(".midi.xml");
    pMapping->setFilePath(path);
    if (!pMapping->saveMapping(path)) {
        return QString();
    }

    // Used from now on (and remembered for this controller)
    // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
    // Weak references only: the controller may be unplugged before the
    // queued call runs on the ControllerManager thread.
    // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
    if (const auto pManager = QmlControllerManagerProxy::manager()) {
        const QPointer<MidiController> pControllerGuard(m_pController.data());
        const std::weak_ptr<ControllerManager> pManagerWeak(pManager);
        const bool keepLearning = m_autoMode;
        QMetaObject::invokeMethod(
                pManager.get(),
                [pManagerWeak, pControllerGuard, pMapping, keepLearning]() {
                    const auto pManager = pManagerWeak.lock();
                    if (pManager && pControllerGuard) {
                        pManager->slotApplyMapping(pControllerGuard.data(), pMapping, true);
                        if (keepLearning) {
                            QMetaObject::invokeMethod(pControllerGuard.data(), "startLearning", Qt::QueuedConnection);
                        }
                    }
                },
                Qt::QueuedConnection);
    }
    if (!m_autoMode) {
        m_learnedMappings.clear();
        m_learnedKeys.clear();
        m_entries.clear();
        m_shifts = {};
        emit learnedChanged();
        emit shiftsChanged();
        disconnectController();
        emit activeChanged();
    }
    return path;
}

QString QmlControllerLearningProxy::saveAll() {
    saveCurrentSessionToMap();
    QStringList savedNames;
    QPointer<MidiController> current = m_pController;
    for (auto it = m_sessions.begin(); it != m_sessions.end(); ++it) {
        MidiController* pCtrl = it.key();
        const SessionData& data = it.value();
        if (!pCtrl || (data.learnedMappings.isEmpty() && data.entries.isEmpty())) {
            continue;
        }
        m_pController = pCtrl;
        m_learnedMappings = data.learnedMappings;
        m_learnedKeys = data.learnedKeys;
        m_entries = data.entries;
        m_shifts = data.shifts;
        const QString name = pCtrl->getName() + QStringLiteral(" Serato");
        if (!save(name).isEmpty()) {
            savedNames.append(pCtrl->getName());
        }
    }
    if (current) {
        m_pController = current;
        const SessionData activeData = m_sessions.value(current);
        m_learnedMappings = activeData.learnedMappings;
        m_learnedKeys = activeData.learnedKeys;
        m_entries = activeData.entries;
        m_shifts = activeData.shifts;
    } else {
        m_learnedMappings.clear();
        m_learnedKeys.clear();
        m_entries.clear();
        m_shifts = {};
    }
    emit learnedChanged();
    emit shiftsChanged();
    emit activeChanged();
    return savedNames.join(QStringLiteral(", "));
}

void QmlControllerLearningProxy::cancel() {
    stopListening();
    clearAutoConnections();
    m_sessions.clear();
    m_learnedMappings.clear();
    m_learnedKeys.clear();
    m_entries.clear();
    m_shifts = {};
    emit shiftsChanged();
    emit learnedChanged();
    const bool wasActive = active();
    disconnectController();
    if (wasActive) {
        emit activeChanged();
    }
}

void QmlControllerLearningProxy::setUiButtonMode(const QString& mode) {
    if (m_uiButtonMode == mode) {
        return;
    }
    m_uiButtonMode = mode;
    if (m_listening && !m_listenOptions.isEmpty()) {
        m_listenOptions[QStringLiteral("buttonMode")] = mode;
    }
    emit uiOptionsChanged();
}

void QmlControllerLearningProxy::setUiKnobMode(const QString& mode) {
    if (m_uiKnobMode == mode) {
        return;
    }
    m_uiKnobMode = mode;
    if (m_listening && !m_listenOptions.isEmpty()) {
        m_listenOptions[QStringLiteral("knobMode")] = mode;
    }
    emit uiOptionsChanged();
}

QString QmlControllerLearningProxy::uiListeningLabel() const {
    if (!m_listening) {
        return QString();
    }
    return m_listenKey.group + QStringLiteral(" ") + m_listenKey.item;
}

QString QmlControllerLearningProxy::selectedControlLabel() const {
    if (m_selectedKey.group.isEmpty() || m_selectedKey.item.isEmpty()) {
        return QString();
    }
    return m_selectedKey.group + QStringLiteral(" ") + m_selectedKey.item;
}

bool QmlControllerLearningProxy::selectedControlMapped() const {
    if (m_selectedKey.group.isEmpty() || m_selectedKey.item.isEmpty()) {
        return false;
    }
    return std::any_of(m_entries.begin(), m_entries.end(), [this](const Entry& entry) {
        return entry.key == m_selectedKey;
    });
}

QString QmlControllerLearningProxy::selectedButtonMode() const {
    for (int i = m_entries.size() - 1; i >= 0; --i) {
        if (m_entries[i].key == m_selectedKey) {
            return m_entries[i].buttonMode;
        }
    }
    return m_autoDetectedButtonMode;
}

QString QmlControllerLearningProxy::selectedKnobMode() const {
    for (int i = m_entries.size() - 1; i >= 0; --i) {
        if (m_entries[i].key == m_selectedKey) {
            return m_entries[i].knobMode;
        }
    }
    return m_autoDetectedKnobMode;
}

void QmlControllerLearningProxy::tapUiControl(const QString& group, const QString& key) {
    if (!active() || group.isEmpty() || key.isEmpty()) {
        return;
    }
    const ConfigKey cfgKey(group, key);
    const ControlSemantics sem = classifyControlSemantics(cfgKey);
    m_autoDetectedButtonMode = sem.buttonMode;
    m_autoDetectedKnobMode = sem.knobMode;
    m_autoDetectedIsButton = sem.isButton;
    m_selectedKey = cfgKey;
    m_uiButtonMode = QStringLiteral("auto");
    m_uiKnobMode = QStringLiteral("normal");
    emit uiOptionsChanged();
    emit selectedControlChanged();

    QVariantMap opts;
    opts[QStringLiteral("trigger")] = QStringLiteral("press");
    opts[QStringLiteral("buttonMode")] = m_uiButtonMode;
    opts[QStringLiteral("knobMode")] = m_uiKnobMode;
    listenWith(group, key, opts);
}

void QmlControllerLearningProxy::updateSelectedModes(
        const QString& buttonMode, const QString& knobMode) {
    if (m_selectedKey.group.isEmpty() || m_selectedKey.item.isEmpty()) {
        return;
    }
    bool updated = false;
    for (Entry& entry : m_entries) {
        if (entry.key == m_selectedKey) {
            if (!buttonMode.isEmpty()) {
                entry.buttonMode = buttonMode;
            }
            if (!knobMode.isEmpty()) {
                entry.knobMode = knobMode;
            }
            updated = true;
        }
    }
    if (!updated) {
        return;
    }
    emit selectedControlChanged();
    emit learnedChanged();
    if (m_autoMode) {
        saveAll();
    }
}

void QmlControllerLearningProxy::unassignSelectedControl() {
    if (m_selectedKey.group.isEmpty() || m_selectedKey.item.isEmpty()) {
        return;
    }
    bool removed = false;
    for (int i = m_entries.size() - 1; i >= 0; --i) {
        if (m_entries[i].key == m_selectedKey) {
            m_entries.removeAt(i);
            removed = true;
        }
    }
    for (int i = m_learnedMappings.size() - 1; i >= 0; --i) {
        const auto& existing = m_learnedMappings[i];
        if (std::holds_alternative<ConfigKey>(existing.control) &&
                std::get<ConfigKey>(existing.control) == m_selectedKey) {
            m_learnedMappings.removeAt(i);
            removed = true;
        }
    }
    m_learnedKeys.removeAll(m_selectedKey);
    if (removed) {
        emit learnedChanged();
        emit selectedControlChanged();
        if (m_autoMode) {
            saveAll();
        }
    }
}

bool QmlControllerLearningProxy::resetToDefault() {
    QList<MidiController*> targets;
    if (m_autoMode) {
        targets = availableMidiControllers();
    } else if (m_pController) {
        targets.append(m_pController);
    }
    if (targets.isEmpty()) {
        return false;
    }
    const QString dirPath = QStringLiteral("/storage/emulated/0/Mixxx/controllers/");
    QDir dir(dirPath);
    const auto pManager = QmlControllerManagerProxy::manager();
    for (MidiController* pCtrl : targets) {
        if (!pCtrl) {
            continue;
        }
        QString cleanName = pCtrl->getName().trimmed();
        cleanName.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9 _.-]")), QStringLiteral("_"));
        if (dir.exists() && !cleanName.isEmpty()) {
            const QStringList files = dir.entryList(
                    {cleanName + QStringLiteral(" Serato*"), cleanName + QStringLiteral("__*")},
                    QDir::Files);
            for (const QString& f : files) {
                dir.remove(f);
            }
        }
        if (pManager) {
            QMetaObject::invokeMethod(
                    pManager.get(),
                    [pManager, pCtrl]() {
                        pManager->slotRestoreDefaultMapping(pCtrl);
                    },
                    Qt::QueuedConnection);
        }
    }
    m_activeProfileName.clear();
    emit profilesChanged();
    cancel();
    return true;
}

void QmlControllerLearningProxy::refreshProfiles() {
    QVariantList list;
    QDir dir(kProfilesDir);
    if (dir.exists()) {
        const QStringList files = dir.entryList({QStringLiteral("*.json")}, QDir::Files, QDir::Name);
        for (const QString& f : files) {
            QFile file(dir.filePath(f));
            if (!file.open(QIODevice::ReadOnly)) {
                continue;
            }
            const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
            if (!doc.isObject()) {
                continue;
            }
            const QJsonObject obj = doc.object();
            const QString name = obj.value(QStringLiteral("name")).toString();
            const QJsonArray devices = obj.value(QStringLiteral("devices")).toArray();
            QStringList devNames;
            for (const QJsonValue& dv : devices) {
                const QString dn = dv.toObject().value(QStringLiteral("deviceName")).toString();
                if (!dn.isEmpty()) {
                    devNames.append(dn);
                }
            }
            QVariantMap item;
            item[QStringLiteral("name")] = name.isEmpty() ? QFileInfo(f).baseName() : name;
            item[QStringLiteral("safeName")] = QFileInfo(f).baseName();
            item[QStringLiteral("deviceCount")] = devNames.size();
            item[QStringLiteral("devicesLabel")] = devNames.join(QStringLiteral(" + "));
            item[QStringLiteral("updatedAt")] = obj.value(QStringLiteral("updatedAt")).toString();
            list.append(item);
        }
    }
    m_savedProfiles = list;
    emit profilesChanged();
}

QString QmlControllerLearningProxy::saveNamedProfile(const QString& profileName) {
    const QString trimmed = profileName.trimmed();
    if (trimmed.isEmpty()) {
        return QString();
    }
    const QString slug = safeProfileSlug(trimmed);
    if (slug.isEmpty()) {
        return QString();
    }
    saveCurrentSessionToMap();

    QDir().mkpath(kProfilesDir);
    QJsonArray devicesArr;
    QStringList savedDevices;
    QPointer<MidiController> current = m_pController;

    for (auto it = m_sessions.begin(); it != m_sessions.end(); ++it) {
        MidiController* pCtrl = it.key();
        const SessionData& data = it.value();
        if (!pCtrl || (data.learnedMappings.isEmpty() && data.entries.isEmpty())) {
            continue;
        }
        m_pController = pCtrl;
        m_learnedMappings = data.learnedMappings;
        m_learnedKeys = data.learnedKeys;
        m_entries = data.entries;
        m_shifts = data.shifts;

        const QString mappingName = pCtrl->getName() + QStringLiteral("__") + slug;
        const QString savedXml = save(mappingName);
        if (savedXml.isEmpty()) {
            continue;
        }
        savedDevices.append(pCtrl->getName());

        QJsonObject devObj;
        devObj.insert(QStringLiteral("deviceName"), pCtrl->getName());
        devObj.insert(QStringLiteral("mappingPath"), savedXml);

        QJsonArray entriesArr;
        for (const Entry& e : data.entries) {
            QJsonObject eo;
            eo.insert(QStringLiteral("group"), e.key.group);
            eo.insert(QStringLiteral("item"), e.key.item);
            eo.insert(QStringLiteral("status"), e.midi.status);
            eo.insert(QStringLiteral("control"), e.midi.control);
            eo.insert(QStringLiteral("button"), e.button);
            eo.insert(QStringLiteral("trigger"), e.trigger);
            eo.insert(QStringLiteral("comboStatus"), e.combo.status);
            eo.insert(QStringLiteral("comboControl"), e.combo.control);
            eo.insert(QStringLiteral("buttonMode"), e.buttonMode);
            eo.insert(QStringLiteral("knobMode"), e.knobMode);
            eo.insert(QStringLiteral("led"), e.led);
            entriesArr.append(eo);
        }
        devObj.insert(QStringLiteral("entries"), entriesArr);

        QJsonArray mappingsArr;
        for (const MidiInputMapping& m : data.learnedMappings) {
            if (!std::holds_alternative<ConfigKey>(m.control)) {
                continue;
            }
            const ConfigKey ck = std::get<ConfigKey>(m.control);
            QJsonObject mo;
            mo.insert(QStringLiteral("status"), m.key.status);
            mo.insert(QStringLiteral("control"), m.key.control);
            mo.insert(QStringLiteral("options"), static_cast<int>(m.options.toInt()));
            mo.insert(QStringLiteral("group"), ck.group);
            mo.insert(QStringLiteral("item"), ck.item);
            mappingsArr.append(mo);
        }
        devObj.insert(QStringLiteral("learnedMappings"), mappingsArr);

        QJsonArray shiftsArr;
        for (const auto& s : data.shifts) {
            QJsonObject so;
            so.insert(QStringLiteral("set"), s.has_value());
            if (s) {
                so.insert(QStringLiteral("status"), s->status);
                so.insert(QStringLiteral("control"), s->control);
            }
            shiftsArr.append(so);
        }
        devObj.insert(QStringLiteral("shifts"), shiftsArr);
        devicesArr.append(devObj);
    }

    if (current) {
        m_pController = current;
        const SessionData activeData = m_sessions.value(current);
        m_learnedMappings = activeData.learnedMappings;
        m_learnedKeys = activeData.learnedKeys;
        m_entries = activeData.entries;
        m_shifts = activeData.shifts;
    }

    if (devicesArr.isEmpty()) {
        return QString();
    }

    QJsonObject rootObj;
    rootObj.insert(QStringLiteral("name"), trimmed);
    rootObj.insert(QStringLiteral("safeName"), slug);
    rootObj.insert(QStringLiteral("updatedAt"), QDateTime::currentDateTime().toString(Qt::ISODate));
    rootObj.insert(QStringLiteral("devices"), devicesArr);

    QFile outFile(kProfilesDir + slug + QStringLiteral(".json"));
    if (!outFile.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return QString();
    }
    outFile.write(QJsonDocument(rootObj).toJson(QJsonDocument::Indented));
    outFile.close();

    m_activeProfileName = trimmed;
    refreshProfiles();
    return savedDevices.join(QStringLiteral(", "));
}

bool QmlControllerLearningProxy::loadNamedProfile(const QString& profileName) {
    const QString slug = safeProfileSlug(profileName);
    if (slug.isEmpty()) {
        return false;
    }
    QFile inFile(kProfilesDir + slug + QStringLiteral(".json"));
    if (!inFile.open(QIODevice::ReadOnly)) {
        return false;
    }
    const QJsonDocument doc = QJsonDocument::fromJson(inFile.readAll());
    if (!doc.isObject()) {
        return false;
    }
    const QJsonObject rootObj = doc.object();
    const QJsonArray devicesArr = rootObj.value(QStringLiteral("devices")).toArray();
    const QList<MidiController*> connected = availableMidiControllers();

    m_sessions.clear();
    m_learnedMappings.clear();
    m_learnedKeys.clear();
    m_entries.clear();
    m_shifts = {};

    QPointer<MidiController> current = m_pController;
    bool appliedAny = false;

    for (const QJsonValue& dv : devicesArr) {
        const QJsonObject devObj = dv.toObject();
        const QString devName = devObj.value(QStringLiteral("deviceName")).toString();
        MidiController* pTarget = nullptr;
        for (MidiController* pCtrl : connected) {
            if (pCtrl && pCtrl->getName() == devName) {
                pTarget = pCtrl;
                break;
            }
        }
        if (!pTarget) {
            continue;
        }
        ensureControllerOpen(pTarget);

        SessionData data;
        const QJsonArray entriesArr = devObj.value(QStringLiteral("entries")).toArray();
        for (const QJsonValue& ev : entriesArr) {
            const QJsonObject eo = ev.toObject();
            Entry e;
            e.key = ConfigKey(eo.value(QStringLiteral("group")).toString(),
                    eo.value(QStringLiteral("item")).toString());
            e.midi = MidiKey(static_cast<unsigned char>(eo.value(QStringLiteral("status")).toInt()),
                    static_cast<unsigned char>(eo.value(QStringLiteral("control")).toInt()));
            e.button = eo.value(QStringLiteral("button")).toBool(true);
            e.trigger = eo.value(QStringLiteral("trigger")).toString(QStringLiteral("press"));
            e.combo = MidiKey(static_cast<unsigned char>(eo.value(QStringLiteral("comboStatus")).toInt()),
                    static_cast<unsigned char>(eo.value(QStringLiteral("comboControl")).toInt()));
            e.buttonMode = eo.value(QStringLiteral("buttonMode")).toString(QStringLiteral("momentary"));
            e.knobMode = eo.value(QStringLiteral("knobMode")).toString(QStringLiteral("normal"));
            e.led = eo.value(QStringLiteral("led")).toBool(false);
            data.entries.append(e);
            if (!data.learnedKeys.contains(e.key)) {
                data.learnedKeys.append(e.key);
            }
        }

        const QJsonArray mappingsArr = devObj.value(QStringLiteral("learnedMappings")).toArray();
        for (const QJsonValue& mv : mappingsArr) {
            const QJsonObject mo = mv.toObject();
            const MidiKey mk(static_cast<unsigned char>(mo.value(QStringLiteral("status")).toInt()),
                    static_cast<unsigned char>(mo.value(QStringLiteral("control")).toInt()));
            const MidiOptions opts = MidiOptions::fromInt(mo.value(QStringLiteral("options")).toInt());
            const ConfigKey ck(mo.value(QStringLiteral("group")).toString(),
                    mo.value(QStringLiteral("item")).toString());
            data.learnedMappings.append(MidiInputMapping(mk, opts, ck));
        }

        const QJsonArray shiftsArr = devObj.value(QStringLiteral("shifts")).toArray();
        for (int i = 0; i < 2 && i < shiftsArr.size(); ++i) {
            const QJsonObject so = shiftsArr[i].toObject();
            if (so.value(QStringLiteral("set")).toBool()) {
                data.shifts[i] = MidiKey(
                        static_cast<unsigned char>(so.value(QStringLiteral("status")).toInt()),
                        static_cast<unsigned char>(so.value(QStringLiteral("control")).toInt()));
            }
        }

        m_sessions.insert(pTarget, data);
        m_pController = pTarget;
        m_learnedMappings = data.learnedMappings;
        m_learnedKeys = data.learnedKeys;
        m_entries = data.entries;
        m_shifts = data.shifts;

        const QString mappingName = pTarget->getName() + QStringLiteral("__") + slug;
        if (!save(mappingName).isEmpty()) {
            appliedAny = true;
        }
    }

    if (current && m_sessions.contains(current)) {
        m_pController = current;
        const SessionData activeData = m_sessions.value(current);
        m_learnedMappings = activeData.learnedMappings;
        m_learnedKeys = activeData.learnedKeys;
        m_entries = activeData.entries;
        m_shifts = activeData.shifts;
    } else if (!m_sessions.isEmpty()) {
        m_pController = m_sessions.begin().key();
        const SessionData activeData = m_sessions.begin().value();
        m_learnedMappings = activeData.learnedMappings;
        m_learnedKeys = activeData.learnedKeys;
        m_entries = activeData.entries;
        m_shifts = activeData.shifts;
    }

    if (appliedAny) {
        m_activeProfileName = rootObj.value(QStringLiteral("name")).toString(profileName);
        emit profilesChanged();
    }
    emit learnedChanged();
    emit shiftsChanged();
    emit activeChanged();
    return appliedAny;
}

bool QmlControllerLearningProxy::deleteNamedProfile(const QString& profileName) {
    const QString slug = safeProfileSlug(profileName);
    if (slug.isEmpty()) {
        return false;
    }
    const bool removed = QFile::remove(kProfilesDir + slug + QStringLiteral(".json"));
    QDir ctrlDir(QStringLiteral("/storage/emulated/0/Mixxx/controllers/"));
    if (ctrlDir.exists()) {
        const QStringList files = ctrlDir.entryList(
                {QStringLiteral("*__") + slug + QStringLiteral(".*")}, QDir::Files);
        for (const QString& f : files) {
            ctrlDir.remove(f);
        }
    }
    if (safeProfileSlug(m_activeProfileName) == slug) {
        m_activeProfileName.clear();
    }
    refreshProfiles();
    return removed;
}

bool QmlControllerLearningProxy::shareProfile(const QString& profileName) {
    const QString slug = safeProfileSlug(profileName);
    if (slug.isEmpty()) {
        return false;
    }
    const QString filePath = kProfilesDir + slug + QStringLiteral(".json");
    if (!QFile::exists(filePath)) {
        return false;
    }
#ifdef Q_OS_ANDROID
    const QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    const QJniObject jPath = QJniObject::fromString(filePath);
    const QJniObject jName = QJniObject::fromString(profileName);
    return QJniObject::callStaticMethod<jboolean>(
                   "org/mixxx/AppUpdater",
                   "shareProfileFile",
                   "(Landroid/content/Context;Ljava/lang/String;Ljava/lang/String;)Z",
                   ctx.object(),
                   jPath.object<jstring>(),
                   jName.object<jstring>()) != JNI_FALSE;
#else
    return false;
#endif
}

QString QmlControllerLearningProxy::importProfile(const QString& fileUrlOrPath) {
    QString path = fileUrlOrPath.trimmed();
    if (path.isEmpty()) {
        return QString();
    }
    const QUrl url(path);
    if (url.isLocalFile()) {
        path = url.toLocalFile();
    }
    QFile inFile(path);
    if (!inFile.open(QIODevice::ReadOnly)) {
        return QString();
    }
    const QJsonDocument doc = QJsonDocument::fromJson(inFile.readAll());
    inFile.close();
    if (!doc.isObject()) {
        return QString();
    }
    QJsonObject obj = doc.object();
    const QJsonArray devicesArr = obj.value(QStringLiteral("devices")).toArray();
    if (devicesArr.isEmpty()) {
        return QString();
    }
    QString name = obj.value(QStringLiteral("name")).toString().trimmed();
    if (name.isEmpty()) {
        name = QFileInfo(path).baseName();
        obj.insert(QStringLiteral("name"), name);
    }
    const QString slug = safeProfileSlug(name);
    if (slug.isEmpty()) {
        return QString();
    }
    obj.insert(QStringLiteral("safeName"), slug);
    QDir().mkpath(kProfilesDir);
    QFile outFile(kProfilesDir + slug + QStringLiteral(".json"));
    if (!outFile.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return QString();
    }
    outFile.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
    outFile.close();

    refreshProfiles();
    loadNamedProfile(name);
    return name;
}

const QString kProfilesDir = QStringLiteral("/storage/emulated/0/Mixxx/profiles/");

QString safeProfileSlug(const QString& name) {
    QString slug = name.trimmed();
    slug.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9 _.-]")), QStringLiteral("_"));
    slug.replace(QLatin1Char(' '), QLatin1Char('_'));
    return slug;
}

} // namespace qml
const QString kProfilesDir = QStringLiteral("/storage/emulated/0/Mixxx/profiles/");

QString safeProfileSlug(const QString& name) {
    QString slug = name.trimmed();
    slug.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9 _.-]")), QStringLiteral("_"));
    slug.replace(QLatin1Char(' '), QLatin1Char('_'));
    return slug;
}

} // namespace mixxx
