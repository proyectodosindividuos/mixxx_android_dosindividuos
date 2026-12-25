import "../.." as Skin
import "../../Deck" as DeckComponent
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../../Effects" as Effects
import "../../Theme"
import "../../CamelotUtils.js" as CamelotUtils

// Reloop RP-8000 MK2 + ELITE — Wide 1-Deck Booth View (1D1 / 1D2)
// - InfoBar with wide [D1][D2] deck switcher at the right end (no Q, no PFL, no duplicate %)
// - 4 mirrored non-overlapping zones:
//   1D1: [Pads] [Platter + LCD + Pitch] [2-col Mixer] [12-btn Beatgrid + FX Unit]
//   1D2: [Pads] [2-col Mixer] [Platter + LCD + Pitch] [12-btn Beatgrid + FX Unit]
// - Zero dead vertical space, 100% MIDI Learn tapUiControl, 100% LINK Slave forwarding,
//   zero Unicode emojis/symbols (100% SVG / Canvas).
Rectangle {
    id: root

    property string group: "[Channel1]"
    property var currentTrack: null
    property int padMode: 0 // 0: CUE, 1: STEM, 2: AUTO, 3: MAN, 4: SMP, 5: ROLL, 6: PTCH
    signal requestSwitchDeck(int deckNum)
    signal requestOpenQuickLoad(string deckGroup)

    readonly property bool isDeck1: group === "[Channel1]"
    readonly property bool isDeck2: group === "[Channel2]"
    readonly property int deckNum: isDeck1 ? 1 : 2
    readonly property bool isRemoteSlave: Mixxx.DualDeck.isMaster && ((Mixxx.DualDeck.slaveDecks || []).indexOf(deckNum) !== -1)
    readonly property var deckPlayer: Mixxx.PlayerManager.getPlayer(group)
    readonly property var activeTrack: currentTrack ? currentTrack : (deckPlayer ? deckPlayer.currentTrack : null)
    readonly property string musicalKeyText: CamelotUtils.toCamelot(keyControl.value, (activeTrack && activeTrack.keyText) ? activeTrack.keyText : "", Mixxx.KeyUtils)
    readonly property string eqGroup: "[EqualizerRack1_" + root.group + "_Effect1]"
    readonly property string qfxGroup: "[QuickEffectRack1_" + root.group + "]"
    readonly property int fxUnitNum: isDeck2 ? 2 : 1
    readonly property string fxUnitGroup: "[EffectRack1_EffectUnit" + fxUnitNum + "]"

    readonly property color accentColor: isDeck2 ? "#F97316" : "#18C8FF"
    readonly property color cyanLed: "#18C8FF"
    readonly property color amberLed: "#F5B427"
    readonly property color greenLed: "#22C55E"
    readonly property color orangeLed: "#F97316"
    readonly property color roseLed: "#FB7185"

    property bool playBlinkOn: true
    property int timeDisplayMode: 0
    property real platterMotorAngle: 0
    property real motorSpeedRatio: 0

    color: "#111317"
    radius: 7
    border.color: "#2A2F38"
    border.width: 1
    clip: true

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("images/chassis_anodized_black.png")
        fillMode: Image.Tile
        opacity: 0.94
    }

    // Core Mixxx Controls
    Mixxx.ControlProxy { id: trackLoadedControl; group: root.group; key: "track_loaded" }
    Mixxx.ControlProxy { id: playIndicatorControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: playToggleControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: cueControl; group: root.group; key: "cue_default" }
    Mixxx.ControlProxy { id: syncControl; group: root.group; key: "sync_enabled" }
    Mixxx.ControlProxy { id: slipControl; group: root.group; key: "slip_enabled" }
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
    Mixxx.ControlProxy { id: pitchUpControl; group: root.group; key: "pitch_up" }
    Mixxx.ControlProxy { id: pitchDownControl; group: root.group; key: "pitch_down" }
    Mixxx.ControlProxy { id: pflControl; group: root.group; key: "pfl" }
    Mixxx.ControlProxy { id: ejectControl; group: root.group; key: "eject" }
    Mixxx.ControlProxy { id: keyControl; group: root.group; key: "visual_key" }
    Mixxx.ControlProxy { id: dvsControl; group: root.group; key: "vinylcontrol_enabled" }
    Mixxx.ControlProxy { id: bpmControl; group: root.group; key: "bpm" }
    Mixxx.ControlProxy { id: rateControl; group: root.group; key: "rate" }
    Mixxx.ControlProxy { id: rateRangeControl; group: root.group; key: "rateRange" }
    Mixxx.ControlProxy { id: durationControl; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: playPosControl; group: root.group; key: "playposition"; updateInterval: 100 }
    Mixxx.ControlProxy { id: scratchEnableControl; group: root.group; key: "scratch_position_enable" }
    Mixxx.ControlProxy { id: jogControl; group: root.group; key: "jog" }
    Mixxx.ControlProxy { id: vuControl; group: root.group; key: "vu_meter" }
    Mixxx.ControlProxy { id: beatjumpSizeControl; group: root.group; key: "beatjump_size" }
    Mixxx.ControlProxy { id: beatjumpHalveControl; group: root.group; key: "beatjump_size_halve" }
    Mixxx.ControlProxy { id: beatjumpDoubleControl; group: root.group; key: "beatjump_size_double" }
    Mixxx.ControlProxy { id: beatjumpBackControl; group: root.group; key: "beatjump_backward" }
    Mixxx.ControlProxy { id: beatjumpFwdControl; group: root.group; key: "beatjump_forward" }
    Mixxx.ControlProxy { id: loopInControl; group: root.group; key: "loop_in" }
    Mixxx.ControlProxy { id: loopOutControl; group: root.group; key: "loop_out" }
    Mixxx.ControlProxy { id: reloopControl; group: root.group; key: "reloop_toggle" }
    Mixxx.ControlProxy { id: loopExitControl; group: root.group; key: "loop_exit" }
    Mixxx.ControlProxy { id: loopHalveControl; group: root.group; key: "loop_halve" }
    Mixxx.ControlProxy { id: loopDoubleControl; group: root.group; key: "loop_double" }
    Mixxx.ControlProxy { id: beatGridCurPosControl; group: root.group; key: "beats_translate_curpos" }
    Mixxx.ControlProxy { id: beatGridEarlierControl; group: root.group; key: "beats_translate_earlier" }
    Mixxx.ControlProxy { id: beatGridLaterControl; group: root.group; key: "beats_translate_later" }
    Mixxx.ControlProxy { id: bpmDoubleControl; group: root.group; key: "beats_set_double" }
    Mixxx.ControlProxy { id: bpmHalveControl; group: root.group; key: "beats_set_halve" }
    Mixxx.ControlProxy { id: beatGridCancelControl; group: root.group; key: "beatgrid_cancel" }
    Mixxx.ControlProxy { id: beatGridSaveControl; group: root.group; key: "beatgrid_save" }
    // Trigger ControlObjects for bidirectional controller <-> screen pad mode sync
    Mixxx.SkinControlCreator { group: root.group; key: "pad_mode_hotcue"; buttonMode: Mixxx.SkinControlCreator.Trigger }
    Mixxx.SkinControlCreator { group: root.group; key: "pad_mode_stems"; buttonMode: Mixxx.SkinControlCreator.Trigger }
    Mixxx.SkinControlCreator { group: root.group; key: "pad_mode_autoloop"; buttonMode: Mixxx.SkinControlCreator.Trigger }
    Mixxx.SkinControlCreator { group: root.group; key: "pad_mode_manualloop"; buttonMode: Mixxx.SkinControlCreator.Trigger }
    Mixxx.SkinControlCreator { group: root.group; key: "pad_mode_sampler"; buttonMode: Mixxx.SkinControlCreator.Trigger }
    Mixxx.SkinControlCreator { group: root.group; key: "pad_mode_looproll"; buttonMode: Mixxx.SkinControlCreator.Trigger }
    Mixxx.SkinControlCreator { group: root.group; key: "pad_mode_pitchplay"; buttonMode: Mixxx.SkinControlCreator.Trigger }

    Mixxx.ControlProxy { group: root.group; key: "pad_mode_hotcue"; onValueChanged: { if (value > 0) root.padMode = 0; } }
    Mixxx.ControlProxy { group: root.group; key: "pad_mode_stems"; onValueChanged: { if (value > 0) root.padMode = 1; } }
    Mixxx.ControlProxy { group: root.group; key: "pad_mode_autoloop"; onValueChanged: { if (value > 0) root.padMode = 2; } }
    Mixxx.ControlProxy { group: root.group; key: "pad_mode_manualloop"; onValueChanged: { if (value > 0) root.padMode = 3; } }
    Mixxx.ControlProxy { group: root.group; key: "pad_mode_sampler"; onValueChanged: { if (value > 0) root.padMode = 4; } }
    Mixxx.ControlProxy { group: root.group; key: "pad_mode_looproll"; onValueChanged: { if (value > 0) root.padMode = 5; } }
    Mixxx.ControlProxy { group: root.group; key: "pad_mode_pitchplay"; onValueChanged: { if (value > 0) root.padMode = 6; } }

    // Blinking Play LED when paused
    Timer {
        interval: 480
        repeat: true
        running: playIndicatorControl.value <= 0
        onTriggered: root.playBlinkOn = !root.playBlinkOn
    }

    // Independent motor platter timer (stops completely when paused & settled)
    Timer {
        interval: 33
        repeat: true
        running: (playIndicatorControl.value > 0) || Math.abs(root.motorSpeedRatio) > 0.002
        onTriggered: {
            const playing = playIndicatorControl.value > 0;
            const target = playing ? (1.0 + rateControl.value * rateRangeControl.value) : 0.0;
            const alpha = playing ? 0.24 : 0.14;
            root.motorSpeedRatio += (target - root.motorSpeedRatio) * alpha;
            if (Math.abs(root.motorSpeedRatio) > 0.002) {
                const nudge = Math.max(-0.5, Math.min(0.5, jogControl.value * 0.08));
                root.platterMotorAngle = (root.platterMotorAngle + (3.2 * (root.motorSpeedRatio + nudge))) % 360;
            }
        }
    }

    function sendCtrl(key, val) {
        if (root.isRemoteSlave) {
            Mixxx.DualDeck.sendDeckCommand(root.deckNum, key, val);
        }
    }

    function pulseCtrl(proxy, key) {
        if (Mixxx.ControllerLearning.tapUiControl(root.group, key)) return;
        if (root.isRemoteSlave) {
            Mixxx.DualDeck.sendDeckCommand(root.deckNum, key, 1);
        } else {
            proxy.value = 1;
        }
    }

    function toggleCtrl(proxy, key) {
        if (Mixxx.ControllerLearning.tapUiControl(root.group, key)) return;
        const nextVal = proxy.value > 0 ? 0 : 1;
        if (root.isRemoteSlave) {
            Mixxx.DualDeck.sendDeckCommand(root.deckNum, key, nextVal);
        } else {
            proxy.value = nextVal;
        }
    }

    function fmtSec(sec) {
        const s = Math.max(0, Math.floor(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function formatTimeText(pos, dur, mode) {
        if (dur <= 0) return "--:--";
        const c = Math.max(0, Math.min(1, pos));
        if (mode === 0) return fmtSec(dur * c) + " / " + fmtSec(dur);
        if (mode === 1) return "-" + fmtSec(dur * (1.0 - c));
        return fmtSec(dur * c);
    }

    function formatBeatjumpSize(val) {
        const v = Number(val);
        if (isNaN(v) || v <= 0) return "4B";
        if (v < 1) {
            const denom = Math.round(1 / v);
            return "1/" + denom + "B";
        }
        return Math.round(v) + "B";
    }

    // Technical flat-bevel button (6px radius, never pill)
    component BoothBtn: Rectangle {
        property bool active: false
        property bool pressed: false
        property color ledColor: root.cyanLed
        property string label: ""
        property color labelColor: active ? "#FFFFFF" : "#CBD5E1"
        property int fontSize: 9
        radius: 3
        border.width: 1
        border.color: active ? ledColor : "#343A45"
        gradient: Gradient {
            GradientStop { position: 0.0; color: pressed ? "#0E1217" : (active ? Qt.tint("#171C24", Qt.rgba(ledColor.r, ledColor.g, ledColor.b, 0.22)) : "#23272E") }
            GradientStop { position: 1.0; color: pressed ? "#0A0C10" : (active ? Qt.tint("#0E1218", Qt.rgba(ledColor.r, ledColor.g, ledColor.b, 0.14)) : "#14171C") }
        }
        Text {
            anchors.centerIn: parent
            text: parent.label
            color: parent.labelColor
            font.bold: true
            font.pixelSize: parent.fontSize
            visible: parent.label !== ""
        }
    }

    // Vector arrow canvas (zero Unicode arrows)
    component ArrowCanvas: Canvas {
        property color strokeColor: "#F8FAFC"
        property bool pointRight: true
        property bool filled: true
        onStrokeColorChanged: requestPaint()
        onPointRightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.fillStyle = strokeColor.toString();
            ctx.strokeStyle = strokeColor.toString();
            ctx.lineWidth = 2;
            ctx.beginPath();
            if (filled) {
                if (pointRight) {
                    ctx.moveTo(width * 0.25, height * 0.16);
                    ctx.lineTo(width * 0.80, height * 0.50);
                    ctx.lineTo(width * 0.25, height * 0.84);
                } else {
                    ctx.moveTo(width * 0.75, height * 0.16);
                    ctx.lineTo(width * 0.20, height * 0.50);
                    ctx.lineTo(width * 0.75, height * 0.84);
                }
                ctx.closePath();
                ctx.fill();
            } else {
                if (pointRight) {
                    ctx.moveTo(width * 0.32, height * 0.20);
                    ctx.lineTo(width * 0.68, height * 0.50);
                    ctx.lineTo(width * 0.32, height * 0.80);
                } else {
                    ctx.moveTo(width * 0.68, height * 0.20);
                    ctx.lineTo(width * 0.32, height * 0.50);
                    ctx.lineTo(width * 0.68, height * 0.80);
                }
                ctx.stroke();
            }
        }
    }

    // Knob cell for 2-col Mixer
    component MixerKnobCell: Item {
        id: mkCell
        property string label: ""
        property string knobGroup: ""
        property string knobKey: ""
        property string statusKey: ""
        property bool invertOpacity: false
        property color arcColor: "#FFFFFF"
        property url knobImg: Qt.resolvedUrl("images/knob_elite_eq.png")
        readonly property real side: Math.max(22, Math.floor(Math.min(width - 2, height - 11)))

        Mixxx.ControlProxy { id: stCtrl; group: mkCell.knobGroup; key: mkCell.statusKey !== "" ? mkCell.statusKey : mkCell.knobKey }

        Column {
            anchors.centerIn: parent
            spacing: 1
            Item {
                width: mkCell.side
                height: mkCell.side
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: mkCell.statusKey === "" ? 1.0 : (mkCell.invertOpacity ? (stCtrl.value > 0 ? 1.0 : 0.45) : (stCtrl.value > 0 ? 0.45 : 1.0))
                Skin.ControlKnob {
                    anchors.fill: parent
                    group: mkCell.knobGroup
                    key: mkCell.knobKey
                    color: mkCell.arcColor
                    backgroundSource: mkCell.knobImg
                }
                TapHandler {
                    enabled: mkCell.statusKey !== "" && !Mixxx.ControllerLearning.active
                    onDoubleTapped: stCtrl.value = stCtrl.value > 0 ? 0 : 1
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: mkCell.label
                color: "#94A3B8"
                font.bold: true
                font.pixelSize: 7
            }
        }
    }

    component FxSlotRow: RowLayout {
        id: fxSlot
        property int slotNum: 1
        readonly property string slotGroup: "[EffectRack1_EffectUnit" + root.fxUnitNum + "_Effect" + slotNum + "]"
        readonly property Mixxx.EffectSlotProxy slotProxy: Mixxx.EffectsManager.getEffectSlot(root.fxUnitNum, slotNum)
        Mixxx.ControlProxy { id: slotEnCtrl; group: fxSlot.slotGroup; key: "enabled" }
        spacing: 4
        Layout.fillWidth: true
        Layout.preferredHeight: 21
        Layout.minimumHeight: 19
        Layout.maximumHeight: 22

        BoothBtn {
            Layout.preferredWidth: 34
            Layout.fillHeight: true
            active: slotEnCtrl.value > 0
            pressed: slotEnMa.pressed
            ledColor: "#F59E0B"
            label: "ON"
            fontSize: 8
            MouseArea {
                id: slotEnMa
                anchors.fill: parent
                onClicked: {
                    if (Mixxx.ControllerLearning.tapUiControl(fxSlot.slotGroup, "enabled")) return;
                    slotEnCtrl.value = slotEnCtrl.value > 0 ? 0 : 1;
                }
            }
        }

        Effects.EffectSelector {
            Layout.fillWidth: true
            Layout.fillHeight: true
            slot: fxSlot.slotProxy
        }

        Item {
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            Skin.ControlKnob {
                anchors.fill: parent
                group: fxSlot.slotGroup
                key: "meta"
                color: "#F59E0B"
                backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 2
        spacing: 2

        // 1. INFOBAR (BPM, Title, Time, Key, LOAD, EJECT + wide [D1][D2] at the right end)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            Layout.minimumHeight: 26
            Layout.maximumHeight: 26
            spacing: 2

            // BPM (no duplicate % pitch — lives in RP-8000 LCD)
            Rectangle {
                Layout.preferredWidth: 108
                Layout.fillHeight: true
                radius: 6
                color: "#090B0F"
                border.width: 1
                border.color: root.accentColor
                Text {
                    anchors.centerIn: parent
                    text: root.isRemoteSlave
                          ? (Mixxx.DualDeck.slaveBpm > 0 ? Mixxx.DualDeck.slaveBpm.toFixed(2) + " BPM" : "--.-- BPM")
                          : (trackLoadedControl.value > 0 ? bpmControl.value.toFixed(2) + " BPM" : "--.-- BPM")
                    color: "#F8FAFC"
                    font.bold: true
                    font.pixelSize: 12
                }
            }

            // Track Title / Artist
            Rectangle {
                Layout.fillWidth: true
                Layout.minimumWidth: 80
                Layout.fillHeight: true
                radius: 6
                color: "#090B0F"
                border.width: 1
                border.color: "#2A2F38"
                clip: true
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 8
                    spacing: 0
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.activeTrack ? (root.activeTrack.title || qsTr("Sin titulo")) : qsTr("Sin pista cargada")
                        color: "#F1F5F9"
                        font.bold: true
                        font.pixelSize: 10
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: root.activeTrack ? (root.activeTrack.artist || "") : ""
                        color: "#8DA2B8"
                        font.pixelSize: 8
                        visible: text !== ""
                    }
                }
            }

            // Time readout
            Rectangle {
                Layout.preferredWidth: 96
                Layout.fillHeight: true
                radius: 6
                color: "#090B0F"
                border.width: 1
                border.color: "#2A2F38"
                Text {
                    anchors.centerIn: parent
                    text: root.formatTimeText(playPosControl.value, durationControl.value, root.timeDisplayMode)
                    color: "#E2E8F0"
                    font.bold: true
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.timeDisplayMode = (root.timeDisplayMode + 1) % 3
                }
            }

            // Camelot Key
            Rectangle {
                Layout.preferredWidth: 42
                Layout.fillHeight: true
                radius: 6
                color: "#0C192C"
                border.width: 1
                border.color: "#0284C7"
                Text {
                    anchors.centerIn: parent
                    text: root.musicalKeyText !== "" ? root.musicalKeyText : "--"
                    color: "#38BDF8"
                    font.bold: true
                    font.pixelSize: 10
                }
            }

            // LOAD
            BoothBtn {
                Layout.preferredWidth: 54
                Layout.fillHeight: true
                active: true
                pressed: loadMa.pressed
                ledColor: root.accentColor
                label: "LOAD"
                fontSize: 9
                MouseArea {
                    id: loadMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "LoadSelectedTrack")) return;
                        root.requestOpenQuickLoad(root.group);
                    }
                }
            }

            // EJECT (SVG icon)
            BoothBtn {
                Layout.preferredWidth: 34
                Layout.fillHeight: true
                pressed: ejectMa.pressed
                Image {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    source: Qt.resolvedUrl("../../images/icons/tabler/player-eject.svg")
                    sourceSize: Qt.size(28, 28)
                }
                MouseArea {
                    id: ejectMa
                    anchors.fill: parent
                    onClicked: root.pulseCtrl(ejectControl, "eject")
                }
            }

            // Wide direct [D1] [D2] switcher at the right end of InfoBar
            Rectangle {
                Layout.preferredWidth: 128
                Layout.fillHeight: true
                radius: 6
                color: "#090B0F"
                border.width: 1
                border.color: "#2A2F38"
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4
                    BoothBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: root.isDeck1
                        ledColor: "#18C8FF"
                        label: "D1"
                        fontSize: 11
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.requestSwitchDeck(1)
                        }
                    }
                    BoothBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: root.isDeck2
                        ledColor: "#F97316"
                        label: "D2"
                        fontSize: 11
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.requestSwitchDeck(2)
                        }
                    }
                }
            }
        }

        // 2. MAIN 4-ZONE BOOTH ROW (zero dead space, mirrored between 1D1 and 1D2)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3

            // ZONE A: AUTOLOOP + IN/OUT | BEATJUMP | SLIP + KEY SHIFT | 7-MODE 1:1 RGB PADS
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 29
                radius: 5
                color: "#111317"
                border.width: 1
                border.color: "#2A2F38"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 2

                    // Compact top controls (leaves maximum vertical space for 2x4 1:1 pads!)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        spacing: 2

                        Text { text: "AUTOLOOP"; color: root.accentColor; font.bold: true; font.pixelSize: 8 }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4
                            Repeater {
                                model: [
                                    { lbl: "1/2", k: "beatloop_0.5_toggle" },
                                    { lbl: "1",   k: "beatloop_1_toggle" },
                                    { lbl: "2",   k: "beatloop_2_toggle" },
                                    { lbl: "4",   k: "beatloop_4_toggle" },
                                    { lbl: "8",   k: "beatloop_8_toggle" },
                                    { lbl: "16",  k: "beatloop_16_toggle" }
                                ]
                                delegate: BoothBtn {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.minimumHeight: 18
                                    Layout.preferredHeight: 22
                                    pressed: alMa.pressed
                                    label: modelData.lbl
                                    Mixxx.ControlProxy { id: alCtrl; group: root.group; key: modelData.k }
                                    active: alCtrl.value > 0
                                    ledColor: root.cyanLed
                                    MouseArea {
                                        id: alMa
                                        anchors.fill: parent
                                        onClicked: root.pulseCtrl(alCtrl, modelData.k)
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4
                            BoothBtn {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18
                                Layout.preferredHeight: 20
                                pressed: linMa.pressed
                                label: "IN"
                                ledColor: root.amberLed
                                MouseArea { id: linMa; anchors.fill: parent; onClicked: root.pulseCtrl(loopInControl, "loop_in") }
                            }
                            BoothBtn {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18
                                Layout.preferredHeight: 20
                                pressed: loutMa.pressed
                                label: "OUT"
                                ledColor: root.amberLed
                                MouseArea { id: loutMa; anchors.fill: parent; onClicked: root.pulseCtrl(loopOutControl, "loop_out") }
                            }
                        }

                        Text { text: "BEATJUMP"; color: root.accentColor; font.bold: true; font.pixelSize: 8 }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 4
                            BoothBtn {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 14
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18; Layout.preferredHeight: 20
                                active: true
                                ledColor: "#F43F5E"
                                pressed: bjbMa.pressed
                                ArrowCanvas { anchors.centerIn: parent; width: 12; height: 12; pointRight: false; strokeColor: "#FDA4AF" }
                                MouseArea { id: bjbMa; anchors.fill: parent; onClicked: root.pulseCtrl(beatjumpBackControl, "beatjump_backward") }
                            }
                            BoothBtn {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 11
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18; Layout.preferredHeight: 20
                                label: "/2"
                                pressed: bjhMa.pressed
                                MouseArea { id: bjhMa; anchors.fill: parent; onClicked: root.pulseCtrl(beatjumpHalveControl, "beatjump_size_halve") }
                            }
                            Rectangle {
                                Layout.preferredWidth: 44
                                Layout.fillHeight: true
                                Layout.minimumHeight: 24
                                radius: 6
                                color: "#0A0C10"
                                border.width: 1
                                border.color: "#343A45"
                                Text {
                                    anchors.centerIn: parent
                                    text: root.formatBeatjumpSize(beatjumpSizeControl.value)
                                    color: "#FBBF24"
                                    font.bold: true
                                    font.pixelSize: 9
                                }
                            }
                            BoothBtn {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 11
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18; Layout.preferredHeight: 20
                                label: "x2"
                                pressed: bjdMa.pressed
                                MouseArea { id: bjdMa; anchors.fill: parent; onClicked: root.pulseCtrl(beatjumpDoubleControl, "beatjump_size_double") }
                            }
                            BoothBtn {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 14
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18; Layout.preferredHeight: 20
                                active: true
                                ledColor: "#F43F5E"
                                pressed: bjfMa.pressed
                                ArrowCanvas { anchors.centerIn: parent; width: 12; height: 12; pointRight: true; strokeColor: "#FDA4AF" }
                                MouseArea { id: bjfMa; anchors.fill: parent; onClicked: root.pulseCtrl(beatjumpFwdControl, "beatjump_forward") }
                            }
                        }

                        // SLIP + Key Shift with wide < / > buttons and compact Key center
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 5
                            BoothBtn {
                                Layout.preferredWidth: 58
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18; Layout.preferredHeight: 20
                                active: slipControl.value > 0
                                ledColor: root.cyanLed
                                pressed: slipMa.pressed
                                label: "SLIP"
                                MouseArea { id: slipMa; anchors.fill: parent; onClicked: root.toggleCtrl(slipControl, "slip_enabled") }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 18; Layout.preferredHeight: 20
                                radius: 6
                                color: "#0A0C10"
                                border.width: 1
                                border.color: "#2A2F38"
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    spacing: 3
                                    BoothBtn {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        pressed: kdMa.pressed
                                        ArrowCanvas { anchors.centerIn: parent; width: 11; height: 11; pointRight: false; filled: false; strokeColor: "#F8FAFC" }
                                        MouseArea { id: kdMa; anchors.fill: parent; onClicked: root.pulseCtrl(pitchDownControl, "pitch_down") }
                                    }
                                    BoothBtn {
                                        Layout.preferredWidth: 50
                                        Layout.fillHeight: true
                                        active: keylockControl.value > 0
                                        ledColor: root.cyanLed
                                        pressed: klMa.pressed
                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 2
                                            Image { width: 10; height: 10; anchors.verticalCenter: parent.verticalCenter; source: Qt.resolvedUrl("../../images/icons/tabler/music.svg"); sourceSize: Qt.size(20, 20) }
                                            Text { text: root.musicalKeyText !== "" ? root.musicalKeyText : "--"; color: "#38BDF8"; font.bold: true; font.pixelSize: 9; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        MouseArea { id: klMa; anchors.fill: parent; onClicked: root.toggleCtrl(keylockControl, "keylock") }
                                    }
                                    BoothBtn {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        pressed: kuMa.pressed
                                        ArrowCanvas { anchors.centerIn: parent; width: 11; height: 11; pointRight: true; filled: false; strokeColor: "#F8FAFC" }
                                        MouseArea { id: kuMa; anchors.fill: parent; onClicked: root.pulseCtrl(pitchUpControl, "pitch_up") }
                                    }
                                }
                            }
                        }
                    }

                    // Separator + 7-Mode Bidirectional Performance Pad Selector
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#2A2F38" }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 18
                        Layout.minimumHeight: 18
                        Layout.maximumHeight: 18
                        z: 5
                        spacing: 2
                        Repeater {
                            model: [
                                { lbl: "CUE",  m: 0, col: "#22D3EE" },
                                { lbl: "STEM", m: 1, col: "#34D399" },
                                { lbl: "AUTO", m: 2, col: "#38BDF8" },
                                { lbl: "MAN",  m: 3, col: "#FBBF24" },
                                { lbl: "SMP",  m: 4, col: "#C084FC" },
                                { lbl: "ROLL", m: 5, col: "#FB7185" },
                                { lbl: "PTCH", m: 6, col: "#818CF8" }
                            ]
                            delegate: BoothBtn {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                active: root.padMode === modelData.m
                                ledColor: modelData.col
                                label: modelData.lbl
                                fontSize: 7
                                border.color: active ? modelData.col : "#3B4A62"
                                MouseArea {
                                    anchors.fill: parent
                                    z: 6
                                    onClicked: {
                                        const modeKeys = ["pad_mode_hotcue", "pad_mode_stems", "pad_mode_autoloop", "pad_mode_manualloop", "pad_mode_sampler", "pad_mode_looproll", "pad_mode_pitchplay"];
                                        if (Mixxx.ControllerLearning.tapUiControl(root.group, modeKeys[modelData.m])) return;
                                        root.padMode = modelData.m;
                                        root.sendCtrl(modeKeys[modelData.m], 1);
                                    }
                                }
                            }
                        }
                    }

                    // 8 strictly 1:1 square RGB Performance Pads — sized from REAL height & width (ZERO clipping!)
                    Item {
                        id: padGridWrap
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 40
                        clip: true

                        readonly property real padGap: 3
                        readonly property real sqSize: Math.max(16, Math.floor(Math.min((width - padGap * 3) / 4, (height - padGap) / 2)))

                        Grid {
                            anchors.centerIn: parent
                            columns: 4
                            spacing: padGridWrap.padGap

                            Repeater {
                                model: 8
                                delegate: Item {
                                    id: rgbPad
                                    required property int index
                                    readonly property int pIdx: index + 1
                                    width: padGridWrap.sqSize
                                    height: width

                                    Skin.Hotcue {
                                        id: boothHc
                                        visible: false
                                        activate: root.padMode === 0 && !root.isRemoteSlave && !Mixxx.ControllerLearning.active && !Theme.editHotcueColors && boothPadMa.pressedButtons === Qt.LeftButton && !boothHcPopup.opened
                                        group: root.group
                                        hotcueNumber: rgbPad.pIdx
                                        onIsSetChanged: { if (!isSet) boothHcPopup.close(); }
                                    }
                                    Skin.HotcuePopup { id: boothHcPopup; hotcue: boothHc }

                                    Item {
                                        anchors.fill: parent
                                        property color modeCol: {
                                            if (root.padMode === 0) return boothHc.isSet ? boothHc.color : "#2C3340";
                                            if (root.padMode === 1) return ["#18C8FF", "#22C55E", "#F5B427", "#FB7185", "#343A45", "#343A45", "#343A45", "#343A45"][index];
                                            if (root.padMode === 2) return "#18C8FF";
                                            if (root.padMode === 3) return index < 4 ? "#F5B427" : "#343A45";
                                            if (root.padMode === 4) return "#A855F7";
                                            if (root.padMode === 5) return "#FB7185";
                                            return index === 4 ? "#18C8FF" : "#6366F1";
                                        }
                                        Image {
                                            id: pad3dImg
                                            anchors.fill: parent
                                            source: Qt.resolvedUrl("images/pad_silicone_3d.png")
                                            sourceSize: Qt.size(128, 128)
                                            fillMode: Image.Stretch
                                            smooth: true
                                            opacity: (root.padMode === 0 && !boothHc.isSet) ? 0.28 : (boothPadMa.pressed ? 0.78 : 1.0)
                                        }
                                        Rectangle {
                                            anchors.fill: pad3dImg
                                            radius: 3
                                            visible: root.padMode !== 0 || boothHc.isSet
                                            color: Qt.rgba(parent.modeCol.r, parent.modeCol.g, parent.modeCol.b, 0.72)
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 3
                                            color: "transparent"
                                            border.width: (root.padMode === 0 && Theme.editHotcueColors && boothHc.isSet) ? 2 : 1
                                            border.color: (root.padMode === 0 && Theme.editHotcueColors && boothHc.isSet) ? "#FBBF24" : ((root.padMode === 0 && !boothHc.isSet) ? "#2C3340" : Qt.lighter(parent.modeCol, 1.25))
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            width: parent.width - 4
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            color: (root.padMode === 0 && boothHc.isSet) ? "#0B0D10" : "#FFFFFF"
                                            font.bold: true
                                            font.pixelSize: 8
                                            text: {
                                                // Hotcues: NO numbers, only label if assigned!
                                                if (root.padMode === 0) return (boothHc.isSet && boothHc.label) ? boothHc.label : "";
                                                if (root.padMode === 1) return ["DRUMS", "BASS", "INSTR", "VOCAL", "ACAP", "INST", "ECHO", "RESET"][index];
                                                if (root.padMode === 2) return ["1/4", "1/2", "1", "2", "4", "8", "16", "32"][index];
                                                if (root.padMode === 3) return ["IN", "OUT", "RELP", "EXIT", "/2", "x2", "MV-", "MV+"][index];
                                                if (root.padMode === 4) return "S" + rgbPad.pIdx;
                                                if (root.padMode === 5) return ["1/16", "1/8", "1/4", "1/2", "1", "2", "4", "8"][index];
                                                return ["-4", "-3", "-2", "-1", "0", "+1", "+2", "+3"][index];
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: boothPadMa
                                        anchors.fill: parent
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        pressAndHoldInterval: 450
                                        onPressed: mouse => {
                                            if (root.padMode === 0) {
                                                const k = "hotcue_" + rgbPad.pIdx + "_activate";
                                                if (Mixxx.ControllerLearning.tapUiControl(root.group, k)) return;
                                                if (root.isRemoteSlave) {
                                                    Mixxx.DualDeck.sendDeckCommand("hotcue_press", rgbPad.pIdx);
                                                }
                                            } else if (root.padMode === 5) {
                                                const rolls = ["0.0625", "0.125", "0.25", "0.5", "1", "2", "4", "8"];
                                                const k = "beatlooproll_" + rolls[rgbPad.index] + "_activate";
                                                if (Mixxx.ControllerLearning.tapUiControl(root.group, k)) return;
                                                if (!root.isRemoteSlave) rollProxies.itemAt(rgbPad.index).value = 1;
                                            }
                                        }
                                        onReleased: {
                                            if (root.padMode === 0 && root.isRemoteSlave) {
                                                Mixxx.DualDeck.sendDeckCommand("hotcue_release", rgbPad.pIdx);
                                            } else if (root.padMode === 5 && !root.isRemoteSlave) {
                                                rollProxies.itemAt(rgbPad.index).value = 0;
                                            }
                                        }
                                        onPressAndHold: {
                                            if (root.padMode === 0 && boothHc.isSet) {
                                                boothHcPopup.open();
                                            }
                                        }
                                        onClicked: mouse => {
                                            if (root.padMode === 0 && (mouse.button === Qt.RightButton || Theme.editHotcueColors) && boothHc.isSet) {
                                                boothHcPopup.open();
                                            } else if (root.padMode === 1 && rgbPad.index < 4) {
                                                const sk = "stem_" + (rgbPad.index + 1) + "_mute";
                                                if (Mixxx.ControllerLearning.tapUiControl(root.group, sk)) return;
                                                const p = stemProxies.itemAt(rgbPad.index);
                                                p.value = p.value > 0 ? 0 : 1;
                                            } else if (root.padMode === 2) {
                                                const al = ["0.25", "0.5", "1", "2", "4", "8", "16", "32"];
                                                const ak = "beatloop_" + al[rgbPad.index] + "_toggle";
                                                if (Mixxx.ControllerLearning.tapUiControl(root.group, ak)) return;
                                                autoLoopProxies.itemAt(rgbPad.index).value = 1;
                                            } else if (root.padMode === 3) {
                                                const mk = [loopInControl, loopOutControl, reloopControl, loopExitControl, loopHalveControl, loopDoubleControl, beatGridEarlierControl, beatGridLaterControl][rgbPad.index];
                                                const kn = ["loop_in", "loop_out", "reloop_toggle", "loop_exit", "loop_halve", "loop_double", "beats_translate_earlier", "beats_translate_later"][rgbPad.index];
                                                root.pulseCtrl(mk, kn);
                                            } else if (root.padMode === 4) {
                                                const sgrp = "[Sampler" + rgbPad.pIdx + "]";
                                                if (Mixxx.ControllerLearning.tapUiControl(sgrp, "cue_gotoandplay")) return;
                                                samplerProxies.itemAt(rgbPad.index).value = 1;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Dynamic ControlProxy pools for pads (zero JS leaks)
                    Repeater { id: hotcueProxies; model: 8; delegate: Mixxx.ControlProxy { group: root.group; key: "hotcue_" + (index + 1) + "_activate" } }
                    Repeater { id: stemProxies; model: 4; delegate: Mixxx.ControlProxy { group: "[Channel" + root.deckNum + "_Stem" + (index + 1) + "]"; key: "mute" } }
                    Repeater { id: autoLoopProxies; model: ["0.25", "0.5", "1", "2", "4", "8", "16", "32"]; delegate: Mixxx.ControlProxy { required property string modelData; group: root.group; key: "beatloop_" + modelData + "_toggle" } }
                    Repeater { id: rollProxies; model: ["0.0625", "0.125", "0.25", "0.5", "1", "2", "4", "8"]; delegate: Mixxx.ControlProxy { required property string modelData; group: root.group; key: "beatlooproll_" + modelData + "_activate" } }
                    Repeater { id: samplerProxies; model: 8; delegate: Mixxx.ControlProxy { group: "[Sampler" + (index + 1) + "]"; key: "cue_gotoandplay" } }
                }
            }

            // 1D2 Mirror Slot: Mixer to the LEFT of Platter
            Loader {
                id: mixerLeftLoader
                active: root.isDeck2
                visible: active
                Layout.preferredWidth: 154
                Layout.fillHeight: true
                sourceComponent: mixerComponent
            }

            // ZONE B: CENTER PLATTER + 4 ROUND CORNER BUTTONS + RP-8000 MK2 LCD & PITCH
            Rectangle {
                id: centerZone
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 34
                radius: 5
                color: "#111317"
                border.width: 1
                border.color: "#2A2F38"

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 6

                    // Platter stage with exact Euclidean clearance for 4 corner circular buttons
                    Item {
                        id: platterStage
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        readonly property real btnSmall: 28
                        readonly property real btnCue: 32
                        readonly property real btnPlay: 36
                        readonly property real gap: 4
                        readonly property real cx: width * 0.5
                        readonly property real cy: height * 0.5
                        readonly property real maxByCorners: Math.min(
                            Math.hypot(cx - btnSmall * 0.5, cy - btnSmall * 0.5) - btnSmall * 0.5 - gap,
                            Math.hypot(cx - (width - btnSmall * 0.5), cy - btnSmall * 0.5) - btnSmall * 0.5 - gap,
                            Math.hypot(cx - btnCue * 0.5, cy - (height - btnCue * 0.5)) - btnCue * 0.5 - gap,
                            Math.hypot(cx - (width - btnPlay * 0.5), cy - (height - btnPlay * 0.5)) - btnPlay * 0.5 - gap
                        )
                        readonly property real platterDia: Math.max(96, Math.min(width - 4, height - 4, maxByCorners * 2))

                        Image {
                            width: platterStage.platterDia
                            height: platterStage.platterDia
                            anchors.centerIn: parent
                            source: Qt.resolvedUrl("images/platter_rp8000_flat.png")
                            sourceSize: Qt.size(512, 512)
                            rotation: root.platterMotorAngle
                            smooth: true
                        }

                        // Stationary overhead lighting overlay (keeps reflections fixed while platter spins)
                        Image {
                            width: platterStage.platterDia
                            height: platterStage.platterDia
                            anchors.centerIn: parent
                            source: Qt.resolvedUrl("images/platter_light_overlay.svg")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        DeckComponent.TouchSpinny {
                            id: boothSpinny
                            anchors.centerIn: parent
                            width: platterStage.platterDia
                            height: width
                            group: root.group
                            indicatorVisible: true
                            indicator: Item {
                                width: boothSpinny.width
                                height: boothSpinny.height
                                Item {
                                    anchors.centerIn: parent
                                    width: Math.round(parent.width * 0.82)
                                    height: width
                                    layer.enabled: true

                                    Image {
                                        id: boothSlipmatImg
                                        anchors.fill: parent
                                        visible: false
                                        asynchronous: true
                                        cache: true
                                        sourceSize: Qt.size(320, 320)
                                        source: {
                                            const u = Theme.syncSlipmatsBothDecks
                                                      ? (Theme.activeSlipmatUrl || "")
                                                      : ((root.isDeck1 ? Theme.activeSlipmatUrlDeck1 : Theme.activeSlipmatUrlDeck2) || Theme.activeSlipmatUrl || "");
                                            if (u.startsWith("file://") || u.startsWith("content://") || u.startsWith("assets:") || u.startsWith("qrc:")) {
                                                return u;
                                            }
                                            return Qt.resolvedUrl("../../" + u);
                                        }
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                    }

                                    Rectangle {
                                        id: boothSlipmatMask
                                        anchors.fill: parent
                                        radius: width / 2
                                        visible: false
                                    }

                                    OpacityMask {
                                        anchors.fill: parent
                                        source: boothSlipmatImg
                                        maskSource: boothSlipmatMask
                                    }
                                }
                            }
                        }

                        // Fixed metallic center spindle cap on top of spinning slipmat
                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(6, Math.round(platterStage.platterDia * 0.055))
                            height: width
                            radius: width / 2
                            color: "#CBD5E1"
                            border.color: "#475569"
                            border.width: 1
                            z: 4
                        }

                        // Long-press empty platter opens per-deck Slipmat selector
                        TapHandler {
                            enabled: trackLoadedControl.value <= 0
                            onLongPressed: {
                                var p = root.parent;
                                while (p) {
                                    if (typeof p.openSlipmatPicker === "function") {
                                        p.openSlipmatPicker(root.deckNum);
                                        return;
                                    }
                                    p = p.parent;
                                }
                            }
                        }

                        // SYNC (top-left round)
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            width: platterStage.btnSmall
                            height: width
                            radius: width * 0.5
                            color: syncControl.value > 0 ? "#0C4A6E" : "#141A24"
                            border.width: 2
                            border.color: "#38BDF8"
                            Text { anchors.centerIn: parent; text: "SYNC"; color: "#7DD3FC"; font.bold: true; font.pixelSize: 8 }
                            MouseArea { anchors.fill: parent; onClicked: root.toggleCtrl(syncControl, "sync_enabled") }
                        }

                        // DVS (top-right round)
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            width: platterStage.btnSmall
                            height: width
                            radius: width * 0.5
                            color: dvsControl.value > 0 ? "#065F46" : "#141A24"
                            border.width: 2
                            border.color: dvsControl.value > 0 ? "#34D399" : "#64748B"
                            Text { anchors.centerIn: parent; text: "DVS"; color: dvsControl.value > 0 ? "#6EE7B7" : "#CBD5E1"; font.bold: true; font.pixelSize: 8 }
                            MouseArea { anchors.fill: parent; onClicked: root.toggleCtrl(dvsControl, "vinylcontrol_enabled") }
                        }

                        // CUE (bottom-left round)
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            width: platterStage.btnCue
                            height: width
                            radius: width * 0.5
                            color: cueMa.pressed ? "#7C2D12" : "#141A24"
                            border.width: 2
                            border.color: "#F97316"
                            Text { anchors.centerIn: parent; text: "CUE"; color: "#FB923C"; font.bold: true; font.pixelSize: 9 }
                            MouseArea {
                                id: cueMa
                                anchors.fill: parent
                                onPressed: {
                                    if (Mixxx.ControllerLearning.tapUiControl(root.group, "cue_default")) return;
                                    if (root.isRemoteSlave) root.sendCtrl("cue_default", 1);
                                    else cueControl.value = 1;
                                }
                                onReleased: {
                                    if (!root.isRemoteSlave) cueControl.value = 0;
                                    else root.sendCtrl("cue_default", 0);
                                }
                            }
                        }

                        // PLAY / PAUSE (bottom-right round, 52px bigger, blinks when paused, shows pause bars when playing)
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: platterStage.btnPlay
                            height: width
                            radius: width * 0.5
                            color: playIndicatorControl.value > 0 ? "#065F46" : "#0F2922"
                            border.width: 2.5
                            border.color: playIndicatorControl.value > 0 ? "#34D399" : (root.playBlinkOn ? "#10B981" : "#064E3B")
                            opacity: playIndicatorControl.value > 0 ? 1.0 : (root.playBlinkOn ? 1.0 : 0.72)

                            // Pause bars when playing
                            Row {
                                anchors.centerIn: parent
                                spacing: 4
                                visible: playIndicatorControl.value > 0
                                Rectangle { width: 5; height: 16; radius: 1; color: "#34D399" }
                                Rectangle { width: 5; height: 16; radius: 1; color: "#34D399" }
                            }
                            // Play triangle when paused
                            ArrowCanvas {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                visible: playIndicatorControl.value <= 0
                                pointRight: true
                                strokeColor: "#34D399"
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.toggleCtrl(playToggleControl, "play")
                            }
                        }
                    }

                    // RP-8000 MK2 Pitch column (7-seg LCD + single cyclic ±8/±16/±50 button + fader)
                    Rectangle {
                        Layout.preferredWidth: 74
                        Layout.fillHeight: true
                        radius: 7
                        color: "#0A0C10"
                        border.width: 1
                        border.color: "#262C36"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 4
                            spacing: 4

                            Rp8000SevenSegLcd {
                                id: pitchLcd
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                value: root.isRemoteSlave ? Mixxx.DualDeck.slavePitch : (rateControl.value * rateRangeControl.value * 100)
                                overlayColor: CamelotUtils.pitchRangeColor(rateRangeControl.value)
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "rateRange")) return;
                                        const nextR = CamelotUtils.nextPitchRange(rateRangeControl.value);
                                        if (root.isRemoteSlave) root.sendCtrl("rateRange", nextR);
                                        else rateRangeControl.value = nextR;
                                        pitchLcd.flashText(CamelotUtils.pitchRangeText(nextR), 1200);
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Skin.ControlFader {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    group: root.group
                                    key: "rate"
                                    bar.enabled: false
                                    backgroundMargin: 0
                                    bg: Qt.resolvedUrl("images/fader_track_v.svg")
                                    fg: Qt.resolvedUrl("images/fader_cap_cyan_v.png")
                                    handleImage.width: 30
                                    handleImage.height: 16
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "PITCH"
                                color: "#64748B"
                                font.bold: true
                                font.pixelSize: 7
                            }
                        }
                    }
                }
            }

            // 1D1 Slot: Mixer to the RIGHT of Platter
            Loader {
                id: mixerRightLoader
                active: !root.isDeck2
                visible: active
                Layout.preferredWidth: 154
                Layout.fillHeight: true
                sourceComponent: mixerComponent
            }

            // ZONE D: 12-BUTTON BEATGRID + FULL 3-SLOT FX UNIT RACK (FX 1 on 1D1, FX 2 on 1D2)
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 27
                radius: 5
                color: "#111317"
                border.width: 1
                border.color: "#2A2F38"

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 2

                    Text { text: "BEATGRID"; color: root.accentColor; font.bold: true; font.pixelSize: 8 }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 4
                        rowSpacing: 3
                        columnSpacing: 3

                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "INICIO"; labelColor: "#38BDF8"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridCurPosControl, "beats_translate_curpos") } }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "COMPAS"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridCurPosControl, "beats_translate_curpos") } }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "BEAT"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridCurPosControl, "beats_translate_curpos") } }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "BORRAR"; labelColor: "#FDA4AF"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridCancelControl, "beatgrid_cancel") } }

                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "< AJ"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridEarlierControl, "beats_translate_earlier") } }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "AJ >"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridLaterControl, "beats_translate_later") } }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "< MV"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridEarlierControl, "beats_translate_earlier") } }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "MV >"; fontSize: 7; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridLaterControl, "beats_translate_later") } }

                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "x2"; fontSize: 8; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(bpmDoubleControl, "beats_set_double") } }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; label: "/2"; fontSize: 8; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(bpmHalveControl, "beats_set_halve") } }
                        BoothBtn {
                            Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 19
                            Image { anchors.centerIn: parent; width: 11; height: 11; source: Qt.resolvedUrl("../../images/icons/tabler/x.svg"); sourceSize: Qt.size(22, 22) }
                            MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridCancelControl, "beatgrid_cancel") }
                        }
                        BoothBtn { Layout.fillWidth: true; Layout.fillHeight: true; Layout.minimumHeight: 16; Layout.preferredHeight: 18; active: true; ledColor: "#10B981"; label: "OK"; labelColor: "#34D399"; fontSize: 8; MouseArea { anchors.fill: parent; onClicked: root.pulseCtrl(beatGridSaveControl, "beatgrid_save") } }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#2A2F38" }

                    Text { text: "FX " + root.fxUnitNum + " UNIDAD"; color: root.accentColor; font.bold: true; font.pixelSize: 8 }

                    FxSlotRow { slotNum: 1 }
                    FxSlotRow { slotNum: 2 }
                    FxSlotRow { slotNum: 3 }

                    // FX Unit bottom bar (D/W, PFL, Super, routing 1/2/M)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        Layout.minimumHeight: 38
                        radius: 7
                        color: "#0A0C10"
                        border.width: 1
                        border.color: "#262C36"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 4
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4
                                BoothBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; label: "D/W"; fontSize: 8
                                    Mixxx.ControlProxy { id: fxShowCtrl; group: root.fxUnitGroup; key: "mix_mode" }
                                    active: fxShowCtrl.value > 0
                                    MouseArea { anchors.fill: parent; onClicked: { if (!Mixxx.ControllerLearning.tapUiControl(root.fxUnitGroup, "mix_mode")) fxShowCtrl.value = fxShowCtrl.value > 0 ? 0 : 1; } }
                                }
                                BoothBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; label: "PFL"; fontSize: 8
                                    Mixxx.ControlProxy { id: fxPflCtrl; group: root.fxUnitGroup; key: "group_[Headphone]_enable" }
                                    active: fxPflCtrl.value > 0
                                    ledColor: "#F59E0B"
                                    MouseArea { anchors.fill: parent; onClicked: { if (!Mixxx.ControllerLearning.tapUiControl(root.fxUnitGroup, "group_[Headphone]_enable")) fxPflCtrl.value = fxPflCtrl.value > 0 ? 0 : 1; } }
                                }
                                Item { Layout.preferredWidth: 26; Layout.preferredHeight: 26; Skin.ControlKnob { anchors.fill: parent; group: root.fxUnitGroup; key: "mix"; color: "#F43F5E"; backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png") } }
                                Item { Layout.preferredWidth: 26; Layout.preferredHeight: 26; Skin.ControlKnob { anchors.fill: parent; group: root.fxUnitGroup; key: "super1"; color: "#F43F5E"; backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png") } }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 16
                                spacing: 2
                                Repeater {
                                    model: [
                                        { lbl: "1", key: "group_[Channel1]_enable" },
                                        { lbl: "2", key: "group_[Channel2]_enable" },
                                        { lbl: "M", key: "group_[Master]_enable" }
                                    ]
                                    delegate: BoothBtn {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        label: modelData.lbl
                                        fontSize: 8
                                        Mixxx.ControlProxy { id: rtCtrl; group: root.fxUnitGroup; key: modelData.key }
                                        active: rtCtrl.value > 0
                                        ledColor: "#3B82F6"
                                        MouseArea { anchors.fill: parent; onClicked: { if (!Mixxx.ControllerLearning.tapUiControl(root.fxUnitGroup, modelData.key)) rtCtrl.value = rtCtrl.value > 0 ? 0 : 1; } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Reusable 2-column Mixer component (mounted left of platter on 1D2, right on 1D1)
    Component {
        id: mixerComponent
        Rectangle {
            radius: 5
            color: "#101216"
            border.width: 1
            border.color: "#2E343E"

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 4

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "CH " + root.deckNum + " MIXER"
                    color: root.accentColor
                    font.bold: true
                    font.pixelSize: 8
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 5

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 2
                        MixerKnobCell { Layout.fillWidth: true; Layout.fillHeight: true; label: "GAIN"; knobGroup: root.group; knobKey: "pregain"; arcColor: root.cyanLed }
                        MixerKnobCell { Layout.fillWidth: true; Layout.fillHeight: true; label: "HIGH"; knobGroup: root.eqGroup; knobKey: "parameter3"; statusKey: "button_parameter3" }
                        MixerKnobCell { Layout.fillWidth: true; Layout.fillHeight: true; label: "MID"; knobGroup: root.eqGroup; knobKey: "parameter2"; statusKey: "button_parameter2" }
                        MixerKnobCell { Layout.fillWidth: true; Layout.fillHeight: true; label: "LOW"; knobGroup: root.eqGroup; knobKey: "parameter1"; statusKey: "button_parameter1" }
                        MixerKnobCell { Layout.fillWidth: true; Layout.fillHeight: true; label: "FILTER"; knobGroup: root.qfxGroup; knobKey: "super1"; statusKey: "enabled"; invertOpacity: true; arcColor: root.cyanLed; knobImg: Qt.resolvedUrl("images/knob_elite_filter_silver.png") }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 5

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 7
                            color: "#0A0C10"
                            border.width: 1
                            border.color: "#262C36"

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 4
                                spacing: 3

                                Rectangle {
                                    Layout.preferredWidth: 7
                                    Layout.fillHeight: true
                                    radius: 3
                                    color: "#0A0C10"
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: Math.max(0, Math.min(1, vuControl.value)) * parent.height
                                        radius: 2
                                        color: vuControl.value > 0.85 ? "#EF4444" : (vuControl.value > 0.65 ? "#F59E0B" : "#10B981")
                                    }
                                }

                                Skin.ControlFader {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    group: root.group
                                    key: "volume"
                                    bar.enabled: false
                                    backgroundMargin: 0
                                    bg: Qt.resolvedUrl("images/fader_track_v.svg")
                                    fg: Qt.resolvedUrl("images/fader_cap_cyan_v.png")
                                    handleImage.width: 28
                                    handleImage.height: 16
                                }

                                Rectangle {
                                    Layout.preferredWidth: 7
                                    Layout.fillHeight: true
                                    radius: 3
                                    color: "#0A0C10"
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: Math.max(0, Math.min(1, vuControl.value)) * parent.height
                                        radius: 2
                                        color: vuControl.value > 0.85 ? "#EF4444" : (vuControl.value > 0.65 ? "#F59E0B" : "#10B981")
                                    }
                                }
                            }
                        }

                        BoothBtn {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            active: pflControl.value > 0
                            ledColor: "#F59E0B"
                            pressed: pflMa.pressed
                            Row {
                                anchors.centerIn: parent
                                spacing: 3
                                Image { width: 12; height: 12; anchors.verticalCenter: parent.verticalCenter; source: Qt.resolvedUrl("../../images/icons/tabler/headphones.svg"); sourceSize: Qt.size(24, 24) }
                                Text { text: "CUE"; color: "#FDE68A"; font.bold: true; font.pixelSize: 9; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea { id: pflMa; anchors.fill: parent; onClicked: root.toggleCtrl(pflControl, "pfl") }
                        }
                    }
                }
            }
        }
    }
}
