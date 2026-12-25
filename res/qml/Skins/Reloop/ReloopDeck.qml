import "../.." as Skin
import "../../Deck" as DeckComponent
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../../Theme"
import "../../CamelotUtils.js" as CamelotUtils

// Reloop RP-8000 MK2 Hybrid Turntable Deck
// - Authentic identical left-to-right orientation on Deck 1 and Deck 2
// - 8 strictly 1:1 square translucent RGB silicone pads (2x4 recessed vertical bank)
// - Large 1:1 chrome stroboscopic platter (no tonearm) with clean single time readout
// - Bottom transport row: START/STOP, CUE, SYNC (left) + DVS (right under jog)
// - Right column: white 7-segment LED BPM display, +/-8 / +/-16 range, cyan-line pitch fader
// - Thin crisp LED rims (1px) and strict zero-overflow proportional layouts
Rectangle {
    id: root

    property string group: "[Channel1]"
    property var currentTrack: null
    property int padMode: 0 // 0: Hotcue, 1: Stems, 2: Loop, 3: Beatgrid

    readonly property bool isDeck1: group === "[Channel1]"
    readonly property bool isDeck2: group === "[Channel2]"
    readonly property int deckNum: isDeck1 ? 1 : (isDeck2 ? 2 : (group === "[Channel3]" ? 3 : 4))
    readonly property bool isRemoteSlave: Mixxx.DualDeck.isMaster && ((Mixxx.DualDeck.slaveDecks || []).indexOf(deckNum) !== -1)
    readonly property var deckPlayer: Mixxx.PlayerManager.getPlayer(group)
    readonly property var activeTrack: currentTrack ? currentTrack : (deckPlayer ? deckPlayer.currentTrack : null)
    readonly property string musicalKeyText: CamelotUtils.toCamelot(keyControl.value, (activeTrack && activeTrack.keyText) ? activeTrack.keyText : "", Mixxx.KeyUtils)
    readonly property color musicalKeyColor: CamelotUtils.camelotColor(musicalKeyText)
    readonly property color cyanLed: "#18C8FF"
    readonly property color amberLed: "#F5B427"
    readonly property color coralLed: "#FB7185"
    readonly property color greenLed: "#22C55E"
    readonly property color orangeLed: "#F97316"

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
    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: playToggleControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: cueControl; group: root.group; key: "cue_default" }
    Mixxx.ControlProxy { id: syncControl; group: root.group; key: "sync_enabled" }
    Mixxx.ControlProxy { id: beatSyncPhaseControl; group: root.group; key: "beatsync_phase" }
    Mixxx.ControlProxy { id: scratchEnableControl; group: root.group; key: "scratch_position_enable" }
    property bool hardwareMode: false
    property bool syncPhaseReleased: false
    Connections {
        target: syncControl
        function onValueChanged() {
            if (syncControl.value <= 0) root.syncPhaseReleased = false;
        }
    }
    Connections {
        target: scratchEnableControl
        function onValueChanged() {
            if (scratchEnableControl.value > 0 && syncControl.value > 0) {
                root.syncPhaseReleased = true;
            }
        }
    }
    Mixxx.ControlProxy { id: slipControl; group: root.group; key: "slip_enabled" }
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
    Mixxx.ControlProxy { id: pflControl; group: root.group; key: "pfl" }
    Mixxx.ControlProxy { id: ejectControl; group: root.group; key: "eject" }
    Mixxx.ControlProxy { id: keyControl; group: root.group; key: "visual_key" }
    Mixxx.ControlProxy { id: syncKeyControl; group: root.group; key: "sync_key" }
    Mixxx.ControlProxy { id: dvsControl; group: root.group; key: "vinylcontrol_enabled" }
    Mixxx.ControlProxy { id: bpmControl; group: root.group; key: "bpm" }
    Mixxx.ControlProxy { id: rateControl; group: root.group; key: "rate" }
    Mixxx.ControlProxy { id: rateRangeControl; group: root.group; key: "rateRange" }
    Mixxx.ControlProxy { id: durationControl; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: playPosControl; group: root.group; key: "playposition"; updateInterval: 100 }
    Mixxx.ControlProxy { id: beatjumpSizeControl; group: root.group; key: "beatjump_size" }
    Mixxx.ControlProxy { id: beatjumpSizeHalveControl; group: root.group; key: "beatjump_size_halve" }
    Mixxx.ControlProxy { id: beatjumpSizeDoubleControl; group: root.group; key: "beatjump_size_double" }
    Mixxx.ControlProxy { id: beatjumpBackControl; group: root.group; key: "beatjump_backward" }
    Mixxx.ControlProxy { id: beatjumpFwdControl; group: root.group; key: "beatjump_forward" }
    Mixxx.ControlProxy { id: loopEnabledControl; group: root.group; key: "loop_enabled" }
    Mixxx.ControlProxy { id: loopInControl; group: root.group; key: "loop_in" }
    Mixxx.ControlProxy { id: loopOutControl; group: root.group; key: "loop_out" }
    Mixxx.ControlProxy { id: loopStartPosControl; group: root.group; key: "loop_start_position" }
    Mixxx.ControlProxy { id: reloopControl; group: root.group; key: "reloop_toggle" }
    Mixxx.ControlProxy { id: beatGridTapControl; group: root.group; key: "beats_translate_curpos" }
    Mixxx.ControlProxy { id: beatGridLeftControl; group: root.group; key: "beats_translate_earlier" }
    Mixxx.ControlProxy { id: beatGridRightControl; group: root.group; key: "beats_translate_later" }
    Mixxx.ControlProxy { id: bpmDoubleControl; group: root.group; key: "beats_set_double" }
    Mixxx.ControlProxy { id: bpmHalveControl; group: root.group; key: "beats_set_halve" }

    property int timeDisplayMode: 0 // 0: elapsed / total, 1: -remaining, 2: elapsed

    function fmtSec(sec) {
        const s = Math.max(0, Math.floor(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function formatTimeText(pos, dur, mode) {
        if (dur <= 0) return "--:--";
        const clamped = Math.max(0, Math.min(1, pos));
        const cur = dur * clamped;
        const rem = dur * (1.0 - clamped);
        if (mode === 0) return fmtSec(cur) + " / " + fmtSec(dur);
        if (mode === 1) return "-" + fmtSec(rem);
        return fmtSec(cur);
    }

    // Reusable tactile Reloop button background with thin crisp LED border
    component ReloopBtn: Rectangle {
        property bool active: false
        property bool pressed: false
        property color ledColor: root.cyanLed
        property bool alwaysTintBorder: false
        radius: 3
        border.width: 1
        border.color: (active || alwaysTintBorder) ? ledColor : "#343A45"
        gradient: Gradient {
            GradientStop { position: 0.0; color: pressed ? "#0E1217" : (active ? Qt.tint("#171C24", Qt.rgba(ledColor.r, ledColor.g, ledColor.b, 0.22)) : "#23272E") }
            GradientStop { position: 1.0; color: pressed ? "#0A0C10" : (active ? Qt.tint("#0E1218", Qt.rgba(ledColor.r, ledColor.g, ledColor.b, 0.14)) : "#14171C") }
        }
    }

    readonly property bool isSingleDeckBooth: root.hardwareMode && root.width > root.height * 2.35

    Loader {
        id: singleDeckBoothLoader
        anchors.fill: parent
        z: 10
        active: root.isSingleDeckBooth
        visible: active
        source: Qt.resolvedUrl("ReloopSingleDeckBooth.qml")
        onLoaded: {
            if (item) {
                item.group = Qt.binding(function() { return root.group; });
                item.currentTrack = Qt.binding(function() { return root.currentTrack; });
                item.padMode = root.padMode;
                item.requestSwitchDeck.connect(function(targetDeck) {
                    var p = root.parent;
                    while (p) {
                        if (typeof p.manualSingleDeck === "number") {
                            p.manualSingleDeck = targetDeck;
                            return;
                        }
                        p = p.parent;
                    }
                });
                item.requestOpenQuickLoad.connect(function(deckGroup) {
                    var p = root.parent;
                    while (p) {
                        if (typeof p.openQuickLoad === "function") {
                            p.openQuickLoad(deckGroup);
                            return;
                        }
                        p = p.parent;
                    }
                });
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 2
        spacing: 2
        visible: !root.isSingleDeckBooth

        // 1. SPACIOUS RELOOP OLED INFOBAR (BPM/%Pitch, Time, Key, PFL, LOAD, Eject — full title lives on Waveform)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 28
            Layout.minimumHeight: 28
            Layout.maximumHeight: 28
            spacing: 2

            // BPM + %Pitch Box
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 74
                radius: 4
                color: "#090B0F"
                border.width: 1
                border.color: root.isDeck1 ? "#18C8FF" : (root.isDeck2 ? "#F97316" : "#22C55E")

                Column {
                    anchors.centerIn: parent
                    spacing: 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.isRemoteSlave
                              ? (Mixxx.DualDeck.slaveBpm > 0 ? Mixxx.DualDeck.slaveBpm.toFixed(2) + " BPM" : "--.-- BPM")
                              : (trackLoadedControl.value > 0 ? bpmControl.value.toFixed(2) + " BPM" : "--.-- BPM")
                        color: "#F8FAFC"
                        font.bold: true
                        font.pixelSize: 10
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        readonly property double pct: root.isRemoteSlave ? Mixxx.DualDeck.slavePitch : (rateControl.value * rateRangeControl.value * 100)
                        text: (pct >= 0 ? "+" : "") + pct.toFixed(1) + "%"
                        color: root.isDeck1 ? "#38BDF8" : (root.isDeck2 ? "#FB923C" : "#4ADE80")
                        font.bold: true
                        font.pixelSize: 8
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    onClicked: beatgridAnchorPopup.open()
                }
            }

            // Time Readout (tap to cycle elapsed/total, -remaining, elapsed)
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 74
                radius: 4
                color: "#090B0F"
                border.width: (isEnding || loadFlashRect.opacity > 0.05) ? 2 : 1
                border.color: isEnding ? "#EF4444" : (loadFlashRect.opacity > 0.05 ? "#38BDF8" : "#2C323C")
                readonly property double remainingSecs: durationControl.value > 0 ? Math.max(0, (1.0 - playPosControl.value) * durationControl.value) : 999
                readonly property bool isEnding: trackLoadedControl.value > 0 && remainingSecs <= 30 && (root.isRemoteSlave ? Mixxx.DualDeck.slavePlaying : playControl.value > 0)

                Rectangle {
                    id: loadFlashRect
                    anchors.fill: parent
                    radius: parent.radius
                    color: "#38BDF8"
                    opacity: 0
                    SequentialAnimation on opacity {
                        id: loadFlashAnim
                        running: false
                        NumberAnimation { to: 0.45; duration: 110 }
                        NumberAnimation { to: 0.0; duration: 280 }
                    }
                }
                Connections {
                    target: trackLoadedControl
                    function onValueChanged() {
                        if (trackLoadedControl.value > 0) loadFlashAnim.restart();
                    }
                }
                SequentialAnimation on opacity {
                    running: Boolean(parent.isEnding)
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 350 }
                    NumberAnimation { to: 1.0; duration: 350 }
                    onRunningChanged: if (!running) parent.opacity = 1.0
                }

                Text {
                    anchors.centerIn: parent
                    text: root.formatTimeText(playPosControl.value, durationControl.value, root.timeDisplayMode)
                    color: "#F1F5F9"
                    font.bold: true
                    font.family: "monospace"
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.timeDisplayMode = (root.timeDisplayMode + 1) % 3
                }
            }

            // Key Badge (real-time Camelot 1A-12B; tap to trigger Key Sync)
            Rectangle {
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: 36
                radius: 4
                color: Qt.rgba(root.musicalKeyColor.r, root.musicalKeyColor.g, root.musicalKeyColor.b, root.musicalKeyText === "--" ? 0.08 : 0.18)
                border.width: syncKeyMa.pressed ? 2 : 1
                border.color: syncKeyMa.pressed ? "#38BDF8" : (root.musicalKeyText === "--" ? "#1D3547" : root.musicalKeyColor)

                Text {
                    anchors.centerIn: parent
                    text: root.musicalKeyText
                    color: root.musicalKeyText === "--" ? "#64748B" : root.musicalKeyColor
                    font.bold: true
                    font.pixelSize: 10
                }
                MouseArea {
                    id: syncKeyMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) {
                            Mixxx.ControllerLearning.tapUiControl(root.group, "sync_key");
                            return;
                        }
                        syncKeyControl.trigger();
                    }
                }
            }

            // PFL (Headphone CUE — only shown in Deck when Mixer is hidden, per Rule 8)
            ReloopBtn {
                visible: root.hardwareMode
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: 46
                active: pflControl.value > 0
                pressed: topPflMa.pressed
                ledColor: root.cyanLed
                Row {
                    anchors.centerIn: parent
                    spacing: 3
                    Image {
                        width: 12
                        height: 12
                        anchors.verticalCenter: parent.verticalCenter
                        source: Qt.resolvedUrl("../../images/icons/tabler/headphones.svg")
                        sourceSize: Qt.size(24, 24)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "CUE"
                        font.bold: true
                        font.pixelSize: 8
                        color: pflControl.value > 0 ? "#E0F7FF" : "#E2E8F0"
                    }
                }
                MouseArea {
                    id: topPflMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "pfl"); return; }
                        pflControl.value = pflControl.value > 0 ? 0 : 1;
                    }
                }
            }

            // LOAD Button
            Rectangle {
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: 46
                radius: 4
                color: root.isDeck1 ? "#1565C0" : (root.isDeck2 ? "#E65100" : "#16A34A")
                opacity: loadMa.pressed ? 0.78 : 1.0

                Text {
                    anchors.centerIn: parent
                    text: "LOAD"
                    color: "#FFFFFF"
                    font.bold: true
                    font.pixelSize: 9
                }
                MouseArea {
                    id: loadMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) {
                            Mixxx.ControllerLearning.tapUiControl(root.group, "LoadSelectedTrack");
                            return;
                        }
                        if (typeof root.Window?.window?.openQuickLoad === "function") {
                            root.Window.window.openQuickLoad(root.group);
                        }
                    }
                }
            }

            // EJECT Button (crisp white Tabler SVG icon, full comfortable size)
            ReloopBtn {
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: 30
                pressed: ejectMa.pressed
                ledColor: root.coralLed
                Image {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    source: Qt.resolvedUrl("../../images/icons/tabler/player-eject.svg")
                    sourceSize: Qt.size(36, 36)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                MouseArea {
                    id: ejectMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "eject"); return; }
                        ejectControl.trigger();
                    }
                }
            }
        }

        // 1b. FULL-TRACK WAVEFORM OVERVIEW (26 px, click/scrub anywhere — space taken from top RGB waves)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 26
            Layout.minimumHeight: 26
            Layout.maximumHeight: 26
            radius: 4
            color: "#090B0F"
            border.width: 1
            border.color: "#242B38"
            clip: true

            Skin.WaveformOverview {
                anchors.fill: parent
                anchors.margins: 1
                group: root.group
            }
        }

        // 2. COMPACT UTILITY & BEATJUMP / LOOP BAR (Proportional, NO duplicate Q — Q is in TopBar)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 18
            Layout.minimumHeight: 18
            Layout.maximumHeight: 18
            spacing: 2

            // SLIP
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 40
                active: slipControl.value > 0
                pressed: slipMa.pressed
                ledColor: root.cyanLed
                Text {
                    anchors.centerIn: parent
                    text: "SLIP"
                    font.bold: true
                    font.pixelSize: 8
                    color: parent.active ? "#E0F7FF" : "#CBD5E1"
                }
                MouseArea {
                    id: slipMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "slip_enabled"); return; }
                        slipControl.value = slipControl.value > 0 ? 0 : 1;
                    }
                }
            }

            // KEYLOCK
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 40
                active: keylockControl.value > 0
                pressed: keyMa.pressed
                ledColor: root.cyanLed
                Text {
                    anchors.centerIn: parent
                    text: "KEY"
                    font.bold: true
                    font.pixelSize: 8
                    color: parent.active ? "#E0F7FF" : "#CBD5E1"
                }
                MouseArea {
                    id: keyMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "keylock"); return; }
                        keylockControl.value = keylockControl.value > 0 ? 0 : 1;
                    }
                }
            }

            // BEATJUMP BACK (Coral thin LED rim)
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 26
                alwaysTintBorder: true
                pressed: bjBackMa.pressed
                ledColor: root.coralLed
                Text { anchors.centerIn: parent; text: "◀"; font.bold: true; font.pixelSize: 8; color: "#FFE4E6" }
                MouseArea {
                    id: bjBackMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_backward"); return; }
                        if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("beatjump", -(beatjumpSizeControl.value || 4)); return; }
                        beatjumpBackControl.trigger();
                    }
                }
            }

            // BEATJUMP SIZE HALVE (÷2)
            ReloopBtn {
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: 19
                Layout.minimumWidth: 18
                pressed: bjHalveMa.pressed
                ledColor: root.cyanLed
                Text {
                    anchors.centerIn: parent
                    text: "÷2"
                    color: "#CBD5E1"
                    font.bold: true
                    font.pixelSize: 7
                }
                MouseArea {
                    id: bjHalveMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) {
                            Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_size_halve");
                            return;
                        }
                        beatjumpSizeHalveControl.trigger();
                    }
                }
            }

            // BEATJUMP SIZE OLED (read-only display; adjust via ÷2 and ×2 buttons)
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 26
                Layout.minimumWidth: 22
                radius: 3
                color: "#090B0E"
                border.color: "#2C323C"
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: (beatjumpSizeControl.value || 4) + "B"
                    color: "#F1F5F9"
                    font.bold: true
                    font.pixelSize: 8
                }
            }

            // BEATJUMP SIZE DOUBLE (×2)
            ReloopBtn {
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.preferredWidth: 19
                Layout.minimumWidth: 18
                pressed: bjDoubleMa.pressed
                ledColor: root.cyanLed
                Text {
                    anchors.centerIn: parent
                    text: "×2"
                    color: "#CBD5E1"
                    font.bold: true
                    font.pixelSize: 7
                }
                MouseArea {
                    id: bjDoubleMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) {
                            Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_size_double");
                            return;
                        }
                        beatjumpSizeDoubleControl.trigger();
                    }
                }
            }

            // BEATJUMP FORWARD (Coral thin LED rim)
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 26
                alwaysTintBorder: true
                pressed: bjFwdMa.pressed
                ledColor: root.coralLed
                Text { anchors.centerIn: parent; text: "▶"; font.bold: true; font.pixelSize: 8; color: "#FFE4E6" }
                MouseArea {
                    id: bjFwdMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_forward"); return; }
                        if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("beatjump", beatjumpSizeControl.value || 4); return; }
                        beatjumpFwdControl.trigger();
                    }
                }
            }

            // MANUAL LOOP IN (Amber thin LED rim)
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 26
                active: loopStartPosControl.value >= 0
                alwaysTintBorder: true
                pressed: loopInMa.pressed
                ledColor: root.amberLed
                Text {
                    anchors.centerIn: parent
                    text: "IN"
                    font.bold: true
                    font.pixelSize: 8
                    color: "#FEF3C7"
                }
                MouseArea {
                    id: loopInMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "loop_in"); return; }
                        loopInControl.trigger();
                    }
                }
            }

            // MANUAL LOOP OUT / EXIT (Amber thin LED rim)
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 30
                active: loopEnabledControl.value > 0
                alwaysTintBorder: true
                pressed: loopOutMa.pressed
                ledColor: root.amberLed
                Text {
                    anchors.centerIn: parent
                    text: "OUT"
                    font.bold: true
                    font.pixelSize: 8
                    color: "#FEF3C7"
                }
                MouseArea {
                    id: loopOutMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "loop_out"); return; }
                        if (loopEnabledControl.value > 0) {
                            reloopControl.trigger();
                        } else {
                            loopOutControl.trigger();
                        }
                    }
                }
            }
        }

        // 3. RP-8000 MK2 MAIN DECK SURFACE (Identical Left-to-Right on Deck 1 & Deck 2)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4

            // LEFT + CENTER: Pads + Chrome Strobe Platter on top, Transport Row below
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 4

                    // A. LEFT PAD COLUMN: Expanded 2x2 Pad Modes + Snug 2x4 STRICT 1:1 SQUARE RGB Pads (ZERO dead black space)
                    ColumnLayout {
                        id: padColumn
                        Layout.fillHeight: true
                        Layout.fillWidth: false
                        Layout.preferredWidth: 74
                        Layout.minimumWidth: 64
                        Layout.maximumWidth: 92
                        spacing: 3

                        readonly property real padGap: 3
                        readonly property real padMargin: 3
                        readonly property real maxSqFromWidth: Math.floor((width - padMargin * 2 - padGap) / 2)
                        readonly property real maxSqFromHeight: Math.floor((height - 32 - spacing - padMargin * 2 - padGap * 3) / 4)
                        readonly property real padSqSize: Math.max(16, Math.min(maxSqFromWidth, maxSqFromHeight))
                        readonly property real exactTrayHeight: padSqSize * 4 + padGap * 3 + padMargin * 2

                        // 2x2 Pad Mode Selector (fills remaining height above snug padTray comfortably)
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 28
                            columns: 2
                            rows: 2
                            columnSpacing: 2
                            rowSpacing: 2

                            Repeater {
                                model: [
                                    { label: "CUE",  mode: 0, midiKey: "pad_mode_cue" },
                                    { label: "STEM", mode: 1, midiKey: "pad_mode_stem" },
                                    { label: "LOOP", mode: 2, midiKey: "pad_mode_loop" },
                                    { label: "GRID", mode: 3, midiKey: "pad_mode_grid" }
                                ]
                                ReloopBtn {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    active: root.padMode === modelData.mode
                                    pressed: pmMa.pressed
                                    ledColor: root.cyanLed
                                    Mixxx.ControlProxy {
                                        group: root.group
                                        key: modelData.midiKey
                                        onValueChanged: { if (value > 0) root.padMode = modelData.mode; }
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.bold: true
                                        font.pixelSize: 8
                                        color: parent.active ? "#E0F7FF" : "#94A3B8"
                                    }
                                    MouseArea {
                                        id: pmMa
                                        anchors.fill: parent
                                        onClicked: {
                                            if (Mixxx.ControllerLearning.active) {
                                                Mixxx.ControllerLearning.tapUiControl(root.group, modelData.midiKey);
                                                return;
                                            }
                                            root.padMode = modelData.mode;
                                        }
                                    }
                                }
                            }
                        }

                        // Snug Recessed Dark Pad Bezel (exact height of 2x4 1:1 square pads — zero wasted black space)
                        Rectangle {
                            id: padTray
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: padColumn.exactTrayHeight
                            Layout.minimumHeight: padColumn.exactTrayHeight
                            Layout.maximumHeight: padColumn.exactTrayHeight
                            radius: 5
                            color: "#0A0C10"
                            border.color: "#292F3A"
                            border.width: 1
                            clip: true

                            // MODE 0: 8 HOTCUES — STRICTLY 1:1 SQUARE RGB SILICONE PADS
                            Item {
                                id: hotcueGridWrap
                                anchors.fill: parent
                                anchors.margins: 3
                                visible: root.padMode === 0

                                readonly property real padGap: 3
                                readonly property real sqSize: Math.max(14, Math.floor(Math.min((width - padGap) / 2, (height - padGap * 3) / 4)))

                                Grid {
                                    anchors.centerIn: parent
                                    columns: 2
                                    spacing: hotcueGridWrap.padGap

                                    Repeater {
                                        model: 8
                                        Item {
                                            required property int index
                                            width: hotcueGridWrap.sqSize
                                            height: width

                                            Skin.Hotcue {
                                                id: hotcue
                                                property real lastPlayPos: -1
                                                Mixxx.ControlProxy { id: hcPosProxy; group: root.group; key: "hotcue_" + (index + 1) + "_position" }
                                                Mixxx.ControlProxy { id: hcSamplesProxy; group: root.group; key: "track_samples" }
                                                SequentialAnimation {
                                                    id: hcPassPulse
                                                    ParallelAnimation {
                                                        NumberAnimation { target: hotcue; property: "scale"; from: 1.0; to: 1.08; duration: 90 }
                                                        NumberAnimation { target: hcPassFlash; property: "opacity"; from: 0.0; to: 0.9; duration: 80 }
                                                    }
                                                    ParallelAnimation {
                                                        NumberAnimation { target: hotcue; property: "scale"; to: 1.0; duration: 160 }
                                                        NumberAnimation { target: hcPassFlash; property: "opacity"; to: 0.0; duration: 170 }
                                                    }
                                                }
                                                Rectangle {
                                                    id: hcPassFlash
                                                    anchors.fill: parent
                                                    radius: 4
                                                    color: "transparent"
                                                    border.color: "#FFFFFF"
                                                    border.width: 2.5
                                                    opacity: 0
                                                    z: 10
                                                }
                                                Connections {
                                                    target: playPosControl
                                                    function onValueChanged() {
                                                        if (playControl.value <= 0 || hcPosProxy.value < 0 || hcSamplesProxy.value <= 0) {
                                                            hotcue.lastPlayPos = playPosControl.value;
                                                            return;
                                                        }
                                                        const cueNorm = hcPosProxy.value / hcSamplesProxy.value;
                                                        if (hotcue.lastPlayPos >= 0 && hotcue.lastPlayPos < cueNorm && playPosControl.value >= cueNorm) {
                                                            hcPassPulse.restart();
                                                        }
                                                        hotcue.lastPlayPos = playPosControl.value;
                                                    }
                                                }
                                                activate: !root.isRemoteSlave && !Mixxx.ControllerLearning.active && !Theme.editHotcueColors && padMa.pressedButtons === Qt.LeftButton && !padPopup.opened
                                                group: root.group
                                                hotcueNumber: index + 1
                                                onIsSetChanged: { if (!isSet) padPopup.close(); }
                                            }
                                            Skin.HotcuePopup { id: padPopup; hotcue: hotcue }

                                            Image {
                                                id: padBaseImg
                                                anchors.fill: parent
                                                source: Qt.resolvedUrl("images/pad_silicone_3d.png")
                                                sourceSize: Qt.size(128, 128)
                                                fillMode: Image.Stretch
                                                smooth: true
                                                opacity: hotcue.isSet ? (padMa.pressed ? 0.85 : 1.0) : 0.28
                                            }
                                            Rectangle {
                                                anchors.fill: padBaseImg
                                                radius: 3
                                                visible: hotcue.isSet
                                                color: Qt.rgba(hotcue.color.r, hotcue.color.g, hotcue.color.b, 0.72)
                                            }
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 3
                                                color: "transparent"
                                                border.width: (Theme.editHotcueColors && hotcue.isSet) ? 2 : 1
                                                border.color: (Theme.editHotcueColors && hotcue.isSet) ? "#FBBF24" : (hotcue.isSet ? Qt.lighter(hotcue.color, 1.25) : "#2C3340")
                                            }
                                            Text {
                                                anchors.centerIn: parent
                                                text: index + 1
                                                font.bold: true
                                                font.pixelSize: Math.max(8, Math.round(parent.width * 0.42))
                                                color: hotcue.isSet ? "#0B0D10" : "#64748B"
                                            }
                                            MouseArea {
                                                id: padMa
                                                anchors.fill: parent
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                pressAndHoldInterval: 450
                                                onPressed: {
                                                    if (Mixxx.ControllerLearning.active) {
                                                        Mixxx.ControllerLearning.tapUiControl(root.group, "hotcue_" + (index + 1) + "_activate");
                                                        return;
                                                    }
                                                    if (root.deckPlayer && root.deckPlayer.preTriggerMode) {
                                                        root.deckPlayer.armPreTrigger("hotcue:" + (index + 1));
                                                        return;
                                                    }
                                                    if (Theme.editHotcueColors) {
                                                        if (hotcue.isSet) padPopup.open();
                                                        return;
                                                    }
                                                    if (root.isRemoteSlave) {
                                                        Mixxx.DualDeck.sendDeckCommand("hotcue_press", index + 1);
                                                    }
                                                }
                                                onReleased: {
                                                    if (root.isRemoteSlave && !Mixxx.ControllerLearning.active && !Theme.editHotcueColors) {
                                                        Mixxx.DualDeck.sendDeckCommand("hotcue_release", index + 1);
                                                    }
                                                }
                                                onPressAndHold: {
                                                    // Intentionally empty: pads remain pure HOLD in live mode.
                                                    // Use TopBar "Edit" button to change Hotcue colors safely.
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // MODE 1: STEMS (4 channels)
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 3
                                visible: root.padMode === 1
                                spacing: 3

                                Repeater {
                                    model: [
                                        { label: "DRUMS", stemIdx: 1, col: "#EF4444" },
                                        { label: "BASS",  stemIdx: 2, col: "#F59E0B" },
                                        { label: "INST",  stemIdx: 3, col: "#22C55E" },
                                        { label: "VOX",   stemIdx: 4, col: "#18C8FF" }
                                    ]
                                    ReloopBtn {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        readonly property bool isPtArmed: !!(root.deckPlayer && root.deckPlayer.isPreTriggerArmed("stem_mute:" + modelData.stemIdx))
                                        active: stemMute.value <= 0 || isPtArmed
                                        pressed: stMa.pressed
                                        ledColor: isPtArmed ? "#F59E0B" : modelData.col
                                        Mixxx.ControlProxy { id: stemMute; group: "[Channel" + root.deckNum + "_Stem" + modelData.stemIdx + "]"; key: "mute" }
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.bold: true
                                            font.pixelSize: 8
                                            color: stemMute.value > 0 ? "#64748B" : "#FFFFFF"
                                        }
                                        MouseArea {
                                            id: stMa
                                            anchors.fill: parent
                                            onClicked: {
                                                if (Mixxx.ControllerLearning.active) {
                                                    Mixxx.ControllerLearning.tapUiControl("[Channel" + root.deckNum + "_Stem" + modelData.stemIdx + "]", "mute");
                                                    return;
                                                }
                                                if (root.deckPlayer && root.deckPlayer.preTriggerMode) {
                                                    root.deckPlayer.armPreTrigger("stem_mute:" + modelData.stemIdx);
                                                    return;
                                                }
                                                stemMute.value = stemMute.value > 0 ? 0 : 1;
                                            }
                                        }
                                    }
                                }
                            }

                            // MODE 2: LOOPS (1/4 .. 16 + RELOOP) — 1:1 SQUARE PADS
                            Item {
                                id: loopGridWrap
                                anchors.fill: parent
                                anchors.margins: 3
                                visible: root.padMode === 2

                                readonly property real padGap: 3
                                readonly property real sqSize: Math.max(14, Math.floor(Math.min((width - padGap) / 2, (height - padGap * 3) / 4)))

                                Grid {
                                    anchors.centerIn: parent
                                    columns: 2
                                    spacing: loopGridWrap.padGap

                                    Repeater {
                                        model: [0.25, 0.5, 1, 2, 4, 8, 16, 0]
                                        ReloopBtn {
                                            required property real modelData
                                            width: loopGridWrap.sqSize
                                            height: width
                                            readonly property bool isReloop: modelData === 0
                                            Mixxx.ControlProxy { id: loopBtn; group: root.group; key: isReloop ? "reloop_toggle" : ("beatloop_" + modelData + "_toggle") }
                                            Mixxx.ControlProxy { id: loopAct; group: root.group; key: isReloop ? "loop_enabled" : ("beatloop_" + modelData + "_enabled") }
                                            active: loopAct.value > 0
                                            pressed: lpMa.pressed
                                            ledColor: root.amberLed
                                            Text {
                                                anchors.centerIn: parent
                                                text: isReloop ? "RLP" : (modelData < 1 ? ("1/" + Math.round(1 / modelData)) : (modelData + "B"))
                                                font.bold: true
                                                font.pixelSize: 7
                                                color: parent.active ? "#FEF3C7" : "#CBD5E1"
                                            }
                                            MouseArea {
                                                id: lpMa
                                                anchors.fill: parent
                                                onClicked: {
                                                    if (Mixxx.ControllerLearning.active) {
                                                        Mixxx.ControllerLearning.tapUiControl(root.group, isReloop ? "reloop_toggle" : ("beatloop_" + modelData + "_toggle"));
                                                        return;
                                                    }
                                                    loopBtn.trigger();
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // MODE 3: DIRECT ANCHORED BEATGRID EDITOR
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 3
                                visible: root.padMode === 3
                                spacing: 2
                                onVisibleChanged: {
                                    if (visible) {
                                        var p = Mixxx.PlayerManager.getPlayer(root.group);
                                        if (p && !p.beatgridEditing) p.beginBeatgridEdit();
                                    }
                                }

                                ReloopBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    pressed: bgStartMa.pressed; ledColor: "#0EA5E9"
                                    Mixxx.ControlProxy { group: root.group; key: "beatgrid_start"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorSetStart() }
                                    Text { anchors.centerIn: parent; text: "INICIO"; font.bold: true; font.pixelSize: 8; color: "#7DD3FC" }
                                    MouseArea { id: bgStartMa; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_start"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorSetStart(); } }
                                }
                                ReloopBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    pressed: bgBarMa.pressed; ledColor: "#38BDF8"
                                    Mixxx.ControlProxy { group: root.group; key: "beatgrid_downbeat"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorAddDownbeat() }
                                    Text { anchors.centerIn: parent; text: "COMPÁS"; font.bold: true; font.pixelSize: 8; color: "#E2E8F0" }
                                    MouseArea { id: bgBarMa; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_downbeat"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAddDownbeat(); } }
                                }
                                ReloopBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    pressed: bgBeatMa.pressed; ledColor: "#38BDF8"
                                    Mixxx.ControlProxy { group: root.group; key: "beatgrid_beat"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorAddBeat() }
                                    Text { anchors.centerIn: parent; text: "BEAT"; font.bold: true; font.pixelSize: 8; color: "#E2E8F0" }
                                    MouseArea { id: bgBeatMa; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_beat"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAddBeat(); } }
                                }
                                ReloopBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    pressed: bgDelMa.pressed; ledColor: "#DC2626"
                                    Mixxx.ControlProxy { group: root.group; key: "beatgrid_remove"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorRemoveNearest() }
                                    Mixxx.ControlProxy { group: root.group; key: "beatgrid_clear_all"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.clearBeatgridAll() }
                                    Text { anchors.centerIn: parent; text: "BORRAR"; font.bold: true; font.pixelSize: 8; color: "#FCA5A5" }
                                    MouseArea {
                                        id: bgDelMa
                                        anchors.fill: parent
                                        pressAndHoldInterval: 600
                                        property bool held: false
                                        onPressed: held = false
                                        onPressAndHold: {
                                            if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_clear_all"); return; }
                                            held = true;
                                            var p = Mixxx.PlayerManager.getPlayer(root.group);
                                            if (p) p.clearBeatgridAll();
                                        }
                                        onClicked: {
                                            if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_remove"); return; }
                                            if (!held) {
                                                var p = Mixxx.PlayerManager.getPlayer(root.group);
                                                if (p) p.anchorRemoveNearest();
                                            }
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgAjL.pressed; ledColor: root.cyanLed
                                        Mixxx.ControlProxy { group: root.group; key: "beatgrid_adjust_down"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorAdjustSpacing(0.985) }
                                        Text { anchors.centerIn: parent; text: "← AJ"; font.bold: true; font.pixelSize: 7; color: "#E2E8F0" }
                                        MouseArea { id: bgAjL; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_adjust_down"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAdjustSpacing(0.985); } }
                                    }
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgAjR.pressed; ledColor: root.cyanLed
                                        Mixxx.ControlProxy { group: root.group; key: "beatgrid_adjust_up"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorAdjustSpacing(1.015) }
                                        Text { anchors.centerIn: parent; text: "AJ →"; font.bold: true; font.pixelSize: 7; color: "#E2E8F0" }
                                        MouseArea { id: bgAjR; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_adjust_up"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAdjustSpacing(1.015); } }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgMvL.pressed; ledColor: root.cyanLed
                                        Mixxx.ControlProxy { group: root.group; key: "beatgrid_shift_left"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorShiftSegment(-15.0) }
                                        Text { anchors.centerIn: parent; text: "< MV"; font.bold: true; font.pixelSize: 7; color: "#E2E8F0" }
                                        MouseArea { id: bgMvL; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_shift_left"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorShiftSegment(-15.0); } }
                                    }
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgMvR.pressed; ledColor: root.cyanLed
                                        Mixxx.ControlProxy { group: root.group; key: "beatgrid_shift_right"; onValueChanged: if (value > 0 && root.deckPlayer) root.deckPlayer.anchorShiftSegment(15.0) }
                                        Text { anchors.centerIn: parent; text: "MV >"; font.bold: true; font.pixelSize: 7; color: "#E2E8F0" }
                                        MouseArea { id: bgMvR; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_shift_right"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorShiftSegment(15.0); } }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgX2.pressed; ledColor: root.cyanLed
                                        Text { anchors.centerIn: parent; text: "×2"; font.bold: true; font.pixelSize: 8; color: "#E2E8F0" }
                                        MouseArea { id: bgX2; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beats_set_double"); return; } bpmDoubleControl.trigger(); } }
                                    }
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgD2.pressed; ledColor: root.cyanLed
                                        Text { anchors.centerIn: parent; text: "÷2"; font.bold: true; font.pixelSize: 8; color: "#E2E8F0" }
                                        MouseArea { id: bgD2; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beats_set_halve"); return; } bpmHalveControl.trigger(); } }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgCancelMa.pressed; ledColor: "#64748B"
                                        Mixxx.ControlProxy { group: root.group; key: "beatgrid_cancel"; onValueChanged: if (value > 0) { if (root.deckPlayer) root.deckPlayer.cancelBeatgridEdit(); root.padMode = 0; } }
                                        Text { anchors.centerIn: parent; text: "✕"; font.bold: true; font.pixelSize: 9; color: "#CBD5E1" }
                                        MouseArea { id: bgCancelMa; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_cancel"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.cancelBeatgridEdit(); root.padMode = 0; } }
                                    }
                                    ReloopBtn {
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        pressed: bgSaveMa.pressed; ledColor: "#12B76A"
                                        Mixxx.ControlProxy { group: root.group; key: "beatgrid_save"; onValueChanged: if (value > 0) { if (root.deckPlayer) root.deckPlayer.saveBeatgridEdit(); root.padMode = 0; } }
                                        Text { anchors.centerIn: parent; text: "OK"; font.bold: true; font.pixelSize: 8; color: "#6EE7B7" }
                                        MouseArea { id: bgSaveMa; anchors.fill: parent; onClicked: { if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "beatgrid_save"); return; } var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.saveBeatgridEdit(); root.padMode = 0; } }
                                    }
                                }
                            }
                        }
                    }

                    // B. CENTER: 1:1 RP-8000 MK2 CHROME STROBE PLATTER + 4 ROUND CORNER BUTTONS
                    // Exact Euclidean clearance against all 4 corner circles guarantees ZERO overlap on any screen size.
                    Item {
                        id: platterArea
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 150
                        Layout.minimumWidth: 110
                        clip: true

                        readonly property real btnMargin: 2
                        readonly property real btnGap: 4
                        readonly property real syncSize: 26
                        readonly property real dvsSize: 26
                        readonly property real cueSize: 34
                        readonly property real playSize: 42

                        readonly property real cx: width / 2
                        readonly property real cy: Math.round(height * 0.50)

                        readonly property real rTopLeft: Math.hypot(cx - (btnMargin + syncSize / 2), cy - (btnMargin + syncSize / 2)) - syncSize / 2 - btnGap
                        readonly property real rTopRight: Math.hypot((width - btnMargin - dvsSize / 2) - cx, cy - (btnMargin + dvsSize / 2)) - dvsSize / 2 - btnGap
                        readonly property real rBotLeft: Math.hypot(cx - (btnMargin + cueSize / 2), (height - btnMargin - cueSize / 2) - cy) - cueSize / 2 - btnGap
                        readonly property real rBotRight: Math.hypot((width - btnMargin - playSize / 2) - cx, (height - btnMargin - playSize / 2) - cy) - playSize / 2 - btnGap
                        readonly property real rEdges: Math.min(cx - 2, cy - 2, height - cy - 2)
                        readonly property real platterRadius: Math.max(36, Math.floor(Math.min(rEdges, rTopLeft, rTopRight, rBotLeft, rBotRight)))

                        Item {
                            id: platterContainer
                            x: Math.round(platterArea.cx - platterArea.platterRadius)
                            y: Math.round(platterArea.cy - platterArea.platterRadius)
                            width: platterArea.platterRadius * 2
                            height: width

                            // Motor-driven metal strobe platter (33 1/3 RPM = 200 deg/s, scaled by pitch/start/brake/rim nudge).
                            // Independent of vinyl scratch: when the DJ holds the slipmat in vinyl mode, the metal platter keeps spinning!
                            property real platterMotorAngle: 0
                            Mixxx.ControlProxy { id: jogNudgeControl; group: root.group; key: "jog" }
                            Timer {
                                interval: 33
                                repeat: true
                                property real lastTickMs: 0
                                running: (playControl.value > 0) || playRoundBtn.brakingActive || playRoundBtn.startingActive
                                onRunningChanged: {
                                    if (running) {
                                        lastTickMs = Date.now();
                                    }
                                }
                                onTriggered: {
                                    const now = Date.now();
                                    const dt = lastTickMs > 0 ? Math.min(0.1, (now - lastTickMs) / 1000.0) : 0.033;
                                    lastTickMs = now;
                                    const ratio = Math.max(0.0, rateRatioControl.value || 0.0);
                                    const nudge = Math.max(-0.5, Math.min(0.5, (jogNudgeControl.value || 0.0) * 0.06));
                                    const degPerSec = 200.0 * Math.max(0.0, ratio + nudge);
                                    platterContainer.platterMotorAngle = (platterContainer.platterMotorAngle + degPerSec * dt) % 360.0;
                                }
                            }

                            Image {
                                anchors.fill: parent
                                source: Qt.resolvedUrl("images/platter_rp8000_flat.png")
                                sourceSize: Qt.size(384, 384)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                rotation: platterContainer.platterMotorAngle
                            }

                            // Stationary overhead lighting overlay (keeps reflections fixed while platter spins)
                            Image {
                                anchors.fill: parent
                                source: Qt.resolvedUrl("images/platter_light_overlay.svg")
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            DeckComponent.TouchSpinny {
                                id: platterSpinny
                                anchors.fill: parent
                                group: root.group
                                indicatorVisible: true

                                // Slipmat layer: follows actual audio/scratch/DVS position independently from the metal platter
                                indicator: Item {
                                    width: platterSpinny.width
                                    height: platterSpinny.height

                                    Item {
                                        anchors.centerIn: parent
                                        width: Math.round(parent.width * 0.82)
                                        height: width
                                        layer.enabled: true

                                        Image {
                                            id: slipmatSrcImg
                                            anchors.fill: parent
                                            visible: false
                                            asynchronous: true
                                            cache: true
                                            sourceSize: Qt.size(256, 256)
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
                                            id: slipmatCircleMask
                                            anchors.fill: parent
                                            radius: width / 2
                                            visible: false
                                        }

                                        OpacityMask {
                                            anchors.fill: parent
                                            source: slipmatSrcImg
                                            maskSource: slipmatCircleMask
                                        }
                                    }
                                }
                            }

                            // Fixed metallic center spindle cap on top of the spinning slipmat
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.max(6, Math.round(parent.width * 0.06))
                                height: width
                                radius: width / 2
                                color: "#CBD5E1"
                                border.color: "#475569"
                                border.width: 1
                                z: 2
                            }

                            TapHandler {
                                enabled: Mixxx.ControllerLearning.active
                                onTapped: Mixxx.ControllerLearning.tapUiControl(root.group, "jog")
                            }

                            // Long-press on empty turntable (no track loaded) opens per-deck Slipmat selector
                            MouseArea {
                                anchors.fill: parent
                                enabled: !Mixxx.ControllerLearning.active && trackLoadedControl.value <= 0
                                pressAndHoldInterval: 450
                                propagateComposedEvents: true
                                onPressed: mouse => mouse.accepted = true
                                onPressAndHold: {
                                    let p = root.parent;
                                    while (p) {
                                        if (typeof p.openSlipmatPicker === "function") {
                                            p.openSlipmatPicker(root.isDeck1 ? 1 : (root.isDeck2 ? 2 : 0));
                                            return;
                                        }
                                        p = p.parent;
                                    }
                                    if (root.Window.window && typeof root.Window.window.openSlipmatPicker === "function") {
                                        root.Window.window.openSlipmatPicker(root.isDeck1 ? 1 : (root.isDeck2 ? 2 : 0));
                                    }
                                }
                            }
                        }

                        // TOP-LEFT ROUND BUTTON: SYNC (Smart SYNC: tap=match+lock both, tap when ON=align Bar 1, hold=disable)
                        ReloopBtn {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: platterArea.btnMargin
                            width: platterArea.syncSize
                            height: platterArea.syncSize
                            radius: width / 2
                            z: 4
                            active: syncControl.value > 0
                            pressed: syncMa.pressed
                            ledColor: syncLeaderControl.value > 0 ? "#F59E0B" : "#38BDF8"
                            Mixxx.ControlProxy { id: syncLeaderControl; group: root.group; key: "sync_leader" }
                            Text {
                                anchors.centerIn: parent
                                text: "SYNC"
                                font.bold: true
                                font.pixelSize: 7
                                color: parent.active ? (syncLeaderControl.value > 0 ? "#FEF3C7" : "#E0F7FF") : "#CBD5E1"
                            }
                            MouseArea {
                                id: syncMa
                                anchors.fill: parent
                                pressAndHoldInterval: Theme.syncHoldDisableMs
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(root.group, "smart_sync");
                                        return;
                                    }
                                    if (Theme.smartSyncMode && root.deckPlayer) {
                                        root.deckPlayer.smartSyncTap(Theme.syncBarAlign);
                                    } else {
                                        syncControl.value = syncControl.value > 0 ? 0 : 1;
                                    }
                                }
                                onPressAndHold: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(root.group, "sync_disable");
                                        return;
                                    }
                                    if (root.deckPlayer) {
                                        root.deckPlayer.disableSync();
                                    } else {
                                        syncControl.value = 0;
                                    }
                                }
                            }
                        }

                        // TOP-RIGHT ROUND BUTTON: DVS (compact 1:1 circle)
                        ReloopBtn {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: platterArea.btnMargin
                            width: platterArea.dvsSize
                            height: platterArea.dvsSize
                            radius: width / 2
                            z: 4
                            active: dvsControl.value > 0
                            pressed: dvsMa.pressed
                            ledColor: root.cyanLed
                            Text {
                                anchors.centerIn: parent
                                text: "DVS"
                                font.bold: true
                                font.pixelSize: 7
                                color: parent.active ? "#E0F7FF" : "#94A3B8"
                            }
                            MouseArea {
                                id: dvsMa
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "vinylcontrol_enabled"); return; }
                                    dvsControl.value = dvsControl.value > 0 ? 0 : 1;
                                }
                            }
                        }

                        // BOTTOM-LEFT ROUND BUTTON: CUE (1:1 circle, larger than SYNC & DVS)
                        ReloopBtn {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.margins: platterArea.btnMargin
                            width: platterArea.cueSize
                            height: platterArea.cueSize
                            radius: width / 2
                            z: 4
                            active: cueControl.value > 0
                            alwaysTintBorder: true
                            pressed: cueMa.pressed
                            ledColor: root.orangeLed
                            Text {
                                anchors.centerIn: parent
                                text: "CUE"
                                font.bold: true
                                font.pixelSize: 9
                                color: "#FDBA74"
                            }
                            MouseArea {
                                id: cueMa
                                anchors.fill: parent
                                onPressed: {
                                    if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "cue_default"); return; }
                                    if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("cue", 1); return; }
                                    cueControl.value = 1;
                                }
                                onReleased: {
                                    if (Mixxx.ControllerLearning.active) return;
                                    if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("cue", 0); return; }
                                    cueControl.value = 0;
                                }
                                onCanceled: {
                                    if (Mixxx.ControllerLearning.active) return;
                                    if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("cue", 0); return; }
                                    cueControl.value = 0;
                                }
                            }
                        }

                        // BOTTOM-RIGHT ROUND BUTTON: PLAY / PAUSE (1:1 circle, largest — native vector icons, never missing on Android)
                        ReloopBtn {
                            id: playRoundBtn
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            anchors.margins: platterArea.btnMargin
                            width: platterArea.playSize
                            height: platterArea.playSize
                            radius: width / 2
                            z: 4
                            readonly property bool isPlaying: root.isRemoteSlave ? Mixxx.DualDeck.slavePlaying : (playControl.value > 0)
                            readonly property bool shouldBlink: trackLoadedControl.value > 0 && !isPlaying
                            active: isPlaying
                            alwaysTintBorder: true
                            pressed: playMa.pressed
                            ledColor: root.greenLed

                            // Hardware booth blink: pulsing green ring when paused with a loaded track
                            Rectangle {
                                id: playBlinkRing
                                anchors.fill: parent
                                anchors.margins: 1
                                radius: width / 2
                                color: "transparent"
                                border.color: "#22C55E"
                                border.width: 2.5
                                visible: playRoundBtn.shouldBlink
                                SequentialAnimation on opacity {
                                    running: playRoundBtn.shouldBlink
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0.25; to: 1.0; duration: 480 }
                                    NumberAnimation { from: 1.0; to: 0.25; duration: 480 }
                                }
                            }

                            // Vector Play Triangle (shown when paused)
                            Image {
                                visible: !playRoundBtn.isPlaying
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: 1
                                width: 17
                                height: 17
                                source: Qt.resolvedUrl("images/icon_play.svg")
                                sourceSize: Qt.size(34, 34)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            // Native Vector Pause Bars (shown when playing — 100% crisp on all Android devices)
                            Row {
                                visible: playRoundBtn.isPlaying
                                anchors.centerIn: parent
                                spacing: 4
                                Rectangle {
                                    width: 5
                                    height: 15
                                    radius: 1.5
                                    color: "#4ADE80"
                                }
                                Rectangle {
                                    width: 5
                                    height: 15
                                    radius: 1.5
                                    color: "#4ADE80"
                                }
                            }

                            Mixxx.ControlProxy { id: rateRatioControl; group: root.group; key: "rate_ratio" }
                            property bool brakingActive: false
                            property bool startingActive: false
                            property real savedRateRatio: 1.0
                            property real rampElapsedMs: 0
                            Timer {
                                id: turntableRampTimer
                                interval: 20
                                repeat: true
                                onTriggered: {
                                    const durMs = playRoundBtn.brakingActive
                                                  ? (Theme.deckBrakeTimeSec * 1000)
                                                  : (Theme.deckStartTimeSec * 1000);
                                    playRoundBtn.rampElapsedMs += interval;
                                    const t = Math.min(1.0, durMs > 0 ? playRoundBtn.rampElapsedMs / durMs : 1.0);
                                    if (playRoundBtn.brakingActive) {
                                        rateRatioControl.value = Math.max(0.01, playRoundBtn.savedRateRatio * (1.0 - t));
                                        if (t >= 1.0) {
                                            turntableRampTimer.stop();
                                            playRoundBtn.brakingActive = false;
                                            playToggleControl.value = 0;
                                            rateRatioControl.value = playRoundBtn.savedRateRatio;
                                        }
                                    } else if (playRoundBtn.startingActive) {
                                        rateRatioControl.value = Math.max(0.01, playRoundBtn.savedRateRatio * t);
                                        if (t >= 1.0) {
                                            turntableRampTimer.stop();
                                            playRoundBtn.startingActive = false;
                                            rateRatioControl.value = playRoundBtn.savedRateRatio;
                                        }
                                    } else {
                                        turntableRampTimer.stop();
                                    }
                                }
                            }

                            MouseArea {
                                id: playMa
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "play"); return; }
                                    if (root.deckPlayer && root.deckPlayer.preTriggerMode) { root.deckPlayer.armPreTrigger("play_toggle"); return; }
                                    if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("play", parent.isPlaying ? 0 : 1); return; }
                                    if (playRoundBtn.isPlaying) {
                                        if (Theme.deckBrakeTimeSec > 0.01) {
                                            if (!playRoundBtn.brakingActive && !playRoundBtn.startingActive) {
                                                playRoundBtn.savedRateRatio = rateRatioControl.value > 0.05 ? rateRatioControl.value : 1.0;
                                            }
                                            playRoundBtn.startingActive = false;
                                            playRoundBtn.brakingActive = true;
                                            playRoundBtn.rampElapsedMs = 0;
                                            turntableRampTimer.restart();
                                        } else {
                                            turntableRampTimer.stop();
                                            playRoundBtn.brakingActive = false;
                                            playToggleControl.value = 0;
                                        }
                                    } else {
                                        if (Theme.deckStartTimeSec > 0.01) {
                                            playRoundBtn.savedRateRatio = rateRatioControl.value > 0.05 ? rateRatioControl.value : 1.0;
                                            rateRatioControl.value = 0.02;
                                            playToggleControl.value = 1;
                                            playRoundBtn.brakingActive = false;
                                            playRoundBtn.startingActive = true;
                                            playRoundBtn.rampElapsedMs = 0;
                                            turntableRampTimer.restart();
                                        } else {
                                            turntableRampTimer.stop();
                                            playRoundBtn.startingActive = false;
                                            playToggleControl.value = 1;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // C. RIGHT PITCH COLUMN: +/-8 / +/-16 + Full-Height Cyan-Line Pitch Fader (NO duplicate BPM box)
            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: false
                Layout.preferredWidth: 50
                Layout.minimumWidth: 46
                Layout.maximumWidth: 54
                spacing: 2

                // Single Pitch Range Cycle Button (±8% -> ±16% -> ±50% -> ±8%)
                ReloopBtn {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 20
                    Layout.minimumHeight: 20
                    Layout.maximumHeight: 20
                    active: true
                    pressed: pitchRangeMa.pressed
                    ledColor: CamelotUtils.pitchRangeColor(rateRangeControl.value)

                    Text {
                        anchors.centerIn: parent
                        text: CamelotUtils.pitchRangeText(rateRangeControl.value)
                        font.bold: true
                        font.pixelSize: 9
                        color: CamelotUtils.pitchRangeColor(rateRangeControl.value)
                    }
                    MouseArea {
                        id: pitchRangeMa
                        anchors.fill: parent
                        onClicked: {
                            if (Mixxx.ControllerLearning.tapUiControl(root.group, "rateRange")) return;
                            const nextRange = CamelotUtils.nextPitchRange(rateRangeControl.value);
                            if (root.isRemoteSlave) {
                                Mixxx.DualDeck.sendDeckCommand(root.deckNum, "rateRange", nextRange);
                            } else {
                                rateRangeControl.value = nextRange;
                            }
                        }
                    }
                }

                // Vertical Recessed Pitch Fader with Cyan Center-Line Cap
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 4
                    color: "#0A0C10"
                    border.color: "#262C36"
                    border.width: 1
                    clip: true

                    Skin.ControlFader {
                        anchors.fill: parent
                        anchors.margins: 2
                        group: root.group
                        key: "rate"
                        bar.enabled: false
                        backgroundMargin: 0
                        bg: Qt.resolvedUrl("images/fader_track_v.svg")
                        fg: Qt.resolvedUrl("images/fader_cap_cyan_v.png")
                        handleImage.width: 22
                        handleImage.height: 14
                    }
                }
            }
        }
    }

    Popup {
        id: beatgridAnchorPopup
        parent: Overlay.overlay
        width: Math.min(720, parent ? parent.width - 24 : 680)
        height: 78
        x: parent ? (parent.width - width) / 2 : 0
        y: parent ? Math.max(54, parent.height * 0.24) : 120
        padding: 4
        modal: false
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Item {}
        contentItem: DeckComponent.BeatgridEditorBar {
            group: root.group
            visible: beatgridAnchorPopup.visible
            onClosed: beatgridAnchorPopup.close()
        }
    }
}
