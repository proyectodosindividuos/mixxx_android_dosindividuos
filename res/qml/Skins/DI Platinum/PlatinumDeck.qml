import "../.." as Skin
import "../../Deck" as DeckComponent
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import "../../Theme"
import "../../CamelotUtils.js" as CamelotUtils

// DI Platinum — Modular Brushed Aluminum Deck
// - Zero redundant controls: PFL (Headphone CUE) only appears when Mixer is hidden
// - OLED InfoBar (32px): BPM / %Pitch, Musical Key, optional PFL, LOAD, Eject
// - Utility Strip (24px): SLIP, KEY, DVS, Beatjump -4 / +4 (long-press cycles size)
// - Identical left-to-right center on both Decks:
//   [2x4 1:1 Square Dome Pads] [1:1 Perforated Graphite Platter w/ single large time] [Pitch Fader + ±8/±16]
// - Bottom Transport (32px): PLAY, CUE, SYNC
// - 100% Bidirectional LINK Slave & 100% MIDI Learn
Rectangle {
    id: root

    property string group: "[Channel1]"
    property var currentTrack: null
    property int padMode: 0 // 0: Hotcue, 1: Stems, 2: Loop, 3: Beatgrid
    property int timeDisplayMode: 1 // 1: -remaining (default large), 0: elapsed

    readonly property bool isDeck1: group === "[Channel1]"
    readonly property bool isDeck2: group === "[Channel2]"
    readonly property int deckNum: isDeck1 ? 1 : (isDeck2 ? 2 : (group === "[Channel3]" ? 3 : 4))
    readonly property bool isRemoteSlave: Mixxx.DualDeck.isMaster && ((Mixxx.DualDeck.slaveDecks || []).indexOf(deckNum) !== -1)
    readonly property bool showDeckPfl: Mixxx.MobileApp.hideMixerForHardware || (parent && parent.parent && Boolean(parent.parent.hardwareMode))
    readonly property var deckPlayer: Mixxx.PlayerManager.getPlayer(group)
    readonly property var activeTrack: currentTrack ? currentTrack : (deckPlayer ? deckPlayer.currentTrack : null)
    readonly property string musicalKeyText: CamelotUtils.toCamelot(keyControl.value, (activeTrack && activeTrack.keyText) ? activeTrack.keyText : "", Mixxx.KeyUtils)
    readonly property color musicalKeyColor: CamelotUtils.camelotColor(musicalKeyText)

    readonly property color accentBlue: "#3898EC"
    readonly property color playGreen: "#16A34A"
    readonly property color cueOrange: "#EA580C"
    readonly property color dvsAmber: "#D97706"
    readonly property color inkDark: "#18202C"
    readonly property color inkMuted: "#475569"

    color: "#D4DAE3"
    radius: 7
    border.color: "#9AA5B4"
    border.width: 1
    clip: true

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("images/panel_alu_matte.png")
        fillMode: Image.Tile
        opacity: 0.96
    }

    // Core Mixxx Controls
    Mixxx.ControlProxy { id: trackLoadedControl; group: root.group; key: "track_loaded" }
    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play_indicator" }
    Mixxx.ControlProxy { id: playToggleControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: cueControl; group: root.group; key: "cue_default" }
    Mixxx.ControlProxy { id: syncControl; group: root.group; key: "sync_enabled" }
    Mixxx.ControlProxy { id: slipControl; group: root.group; key: "slip_enabled" }
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
    Mixxx.ControlProxy { id: pflControl; group: root.group; key: "pfl" }
    Mixxx.ControlProxy { id: ejectControl; group: root.group; key: "eject" }
    Mixxx.ControlProxy { id: keyControl; group: root.group; key: "visual_key" }
    Mixxx.ControlProxy { id: dvsControl; group: root.group; key: "vinylcontrol_enabled" }
    Mixxx.ControlProxy { id: bpmControl; group: root.group; key: "bpm" }
    Mixxx.ControlProxy { id: rateControl; group: root.group; key: "rate" }
    Mixxx.ControlProxy { id: rateRangeControl; group: root.group; key: "rateRange" }
    Mixxx.ControlProxy { id: durationControl; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: playPosControl; group: root.group; key: "playposition"; updateInterval: 100 }
    Mixxx.ControlProxy { id: beatjumpSizeControl; group: root.group; key: "beatjump_size" }
    Mixxx.ControlProxy { id: beatjumpBackControl; group: root.group; key: "beatjump_backward" }
    Mixxx.ControlProxy { id: beatjumpFwdControl; group: root.group; key: "beatjump_forward" }
    Mixxx.ControlProxy { id: loopEnabledControl; group: root.group; key: "loop_enabled" }
    Mixxx.ControlProxy { id: reloopControl; group: root.group; key: "reloop_toggle" }
    Mixxx.ControlProxy { id: beatGridTapControl; group: root.group; key: "beats_translate_curpos" }
    Mixxx.ControlProxy { id: beatGridLeftControl; group: root.group; key: "beats_translate_earlier" }
    Mixxx.ControlProxy { id: beatGridRightControl; group: root.group; key: "beats_translate_later" }
    Mixxx.ControlProxy { id: bpmDoubleControl; group: root.group; key: "beats_set_double" }
    Mixxx.ControlProxy { id: bpmHalveControl; group: root.group; key: "beats_set_halve" }

    function fmtSec(sec) {
        const s = Math.max(0, Math.floor(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function formatSingleTime(pos, dur, mode) {
        if (dur <= 0) return "--:--";
        const clamped = Math.max(0, Math.min(1, pos));
        if (mode === 1) return "-" + fmtSec(dur * (1.0 - clamped));
        return fmtSec(dur * clamped);
    }

    function cycleBeatjumpSize() {
        const sizes = [1, 2, 4, 8, 16, 32];
        const cur = Math.round(beatjumpSizeControl.value);
        const idx = sizes.indexOf(cur);
        const next = sizes[(idx + 1) % sizes.length];
        if (root.isRemoteSlave) {
            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "beatjump_size", next);
        } else {
            beatjumpSizeControl.value = next;
        }
    }

    // Reusable tactile aluminum keycap button
    component AluBtn: Rectangle {
        property bool active: false
        property bool pressed: false
        property color activeColor: root.accentBlue
        radius: 4
        border.width: 1
        border.color: active ? activeColor : "#94A3B8"
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: pressed ? "#BCC5D2" : (active ? Qt.tint("#E2E8F0", Qt.rgba(activeColor.r, activeColor.g, activeColor.b, 0.25)) : "#EDF1F6")
            }
            GradientStop {
                position: 1.0
                color: pressed ? "#AEB8C6" : (active ? Qt.tint("#CBD5E1", Qt.rgba(activeColor.r, activeColor.g, activeColor.b, 0.20)) : "#CFD6E1")
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 3

        // 1. OLED INFOBAR (32px): BPM / %Pitch, Key, optional PFL, LOAD, Eject
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            Layout.minimumHeight: 30
            Layout.maximumHeight: 34
            spacing: 3

            // Black OLED BPM + %Pitch Display
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 72
                radius: 4
                color: "#0B0E14"
                border.color: root.isDeck1 ? root.accentBlue : "#F97316"
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    spacing: 4

                    Text {
                        text: bpmControl.value > 0 ? bpmControl.value.toFixed(2) : "000.00"
                        font.bold: true
                        font.pixelSize: 13
                        font.family: "monospace"
                        color: "#F8FAFC"
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignRight
                        text: {
                            const pct = rateControl.value * rateRangeControl.value * 100.0;
                            return (pct >= 0 ? "+" : "") + pct.toFixed(1) + "%";
                        }
                        font.bold: true
                        font.pixelSize: 9
                        font.family: "monospace"
                        color: root.isDeck1 ? "#38BDF8" : "#FB923C"
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    onClicked: beatgridAnchorPopup.open()
                }
            }

            // OLED Musical Key Chip (real-time Camelot 1A-12B with harmonic wheel color)
            Rectangle {
                Layout.preferredWidth: 36
                Layout.fillHeight: true
                radius: 4
                color: "#0B0E14"
                border.color: root.musicalKeyText === "--" ? "#334155" : root.musicalKeyColor
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: root.musicalKeyText
                    font.bold: true
                    font.pixelSize: 10
                    font.family: "monospace"
                    color: root.musicalKeyText === "--" ? "#64748B" : root.musicalKeyColor
                }
            }

            // Headphone CUE (PFL) — ONLY visible when Mixer is hidden (no duplication)
            AluBtn {
                visible: root.showDeckPfl
                Layout.preferredWidth: 46
                Layout.fillHeight: true
                active: pflControl.value > 0
                pressed: deckPflMa.pressed
                activeColor: root.accentBlue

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
                        color: root.inkDark
                    }
                }
                MouseArea {
                    id: deckPflMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "pfl")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "pfl", pflControl.value > 0 ? 0 : 1);
                        } else {
                            pflControl.value = pflControl.value > 0 ? 0 : 1;
                        }
                    }
                }
            }

            // LOAD Button
            Rectangle {
                Layout.preferredWidth: 44
                Layout.fillHeight: true
                radius: 4
                color: loadMa.pressed ? "#1D4ED8" : (root.isDeck1 ? root.accentBlue : "#EA580C")
                border.color: root.isDeck1 ? "#1E40AF" : "#9A3412"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "LOAD"
                    font.bold: true
                    font.pixelSize: 9
                    color: "#FFFFFF"
                }
                MouseArea {
                    id: loadMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "LoadSelectedTrack")) return;
                        if (Window.window && typeof Window.window.openQuickLoad === "function") {
                            Window.window.openQuickLoad(root.group);
                        }
                    }
                }
            }

            // EJECT Button (crisp SVG icon)
            Rectangle {
                Layout.preferredWidth: 28
                Layout.fillHeight: true
                radius: 4
                color: ejectMa.pressed ? "#334155" : "#1E293B"
                border.color: "#475569"
                border.width: 1

                Image {
                    anchors.centerIn: parent
                    width: 13
                    height: 13
                    source: Qt.resolvedUrl("../../images/icons/tabler/player-eject.svg")
                    sourceSize: Qt.size(26, 26)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                MouseArea {
                    id: ejectMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "eject")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "eject", 1);
                        } else {
                            ejectControl.trigger();
                        }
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

        // 2. UTILITY STRIP (24px, 5 buttons): SLIP | KEY | DVS | < 4 | 4 >
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            Layout.minimumHeight: 22
            Layout.maximumHeight: 26
            spacing: 3

            // SLIP
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: slipControl.value > 0
                pressed: slipMa.pressed
                activeColor: "#EF4444"

                Text {
                    anchors.centerIn: parent
                    text: "SLIP"
                    font.bold: true
                    font.pixelSize: 8
                    color: slipControl.value > 0 ? "#B91C1C" : root.inkDark
                }
                MouseArea {
                    id: slipMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "slip_enabled")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "slip_enabled", slipControl.value > 0 ? 0 : 1);
                        } else {
                            slipControl.value = slipControl.value > 0 ? 0 : 1;
                        }
                    }
                }
            }

            // KEYLOCK
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: keylockControl.value > 0
                pressed: keyMa.pressed
                activeColor: root.accentBlue

                Text {
                    anchors.centerIn: parent
                    text: "KEY"
                    font.bold: true
                    font.pixelSize: 8
                    color: keylockControl.value > 0 ? "#0369A1" : root.inkDark
                }
                MouseArea {
                    id: keyMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "keylock")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "keylock", keylockControl.value > 0 ? 0 : 1);
                        } else {
                            keylockControl.value = keylockControl.value > 0 ? 0 : 1;
                        }
                    }
                }
            }

            // DVS
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: dvsControl.value > 0
                pressed: dvsMa.pressed
                activeColor: root.dvsAmber

                Text {
                    anchors.centerIn: parent
                    text: "DVS"
                    font.bold: true
                    font.pixelSize: 8
                    color: dvsControl.value > 0 ? "#B45309" : root.inkDark
                }
                MouseArea {
                    id: dvsMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "vinylcontrol_enabled")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "vinylcontrol_enabled", dvsControl.value > 0 ? 0 : 1);
                        } else {
                            dvsControl.value = dvsControl.value > 0 ? 0 : 1;
                        }
                    }
                }
            }

            // BEATJUMP BACKWARD (pressAndHold cycles size)
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                pressed: bjBackMa.pressed
                activeColor: root.accentBlue

                Text {
                    anchors.centerIn: parent
                    text: "◀ " + Math.max(1, Math.round(beatjumpSizeControl.value))
                    font.bold: true
                    font.pixelSize: 8
                    color: root.inkDark
                }
                MouseArea {
                    id: bjBackMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_backward")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "beatjump_backward", 1);
                        } else {
                            beatjumpBackControl.trigger();
                        }
                    }
                    onPressAndHold: root.cycleBeatjumpSize()
                }
            }

            // BEATJUMP FORWARD (pressAndHold cycles size)
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                pressed: bjFwdMa.pressed
                activeColor: root.accentBlue

                Text {
                    anchors.centerIn: parent
                    text: Math.max(1, Math.round(beatjumpSizeControl.value)) + " ▶"
                    font.bold: true
                    font.pixelSize: 8
                    color: root.inkDark
                }
                MouseArea {
                    id: bjFwdMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_forward")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "beatjump_forward", 1);
                        } else {
                            beatjumpFwdControl.trigger();
                        }
                    }
                    onPressAndHold: root.cycleBeatjumpSize()
                }
            }
        }

        // 3. FLEXIBLE CENTER ROW (identical L-to-R on both Decks)
        //    [Pad Bank 2x4 1:1] [Perforated Graphite Platter 1:1] [Pitch Fader]
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4

            // LEFT: 4-Mode Selector + Strictly 1:1 Square Dome Pad Bank (2x4)
            ColumnLayout {
                id: padColumn
                Layout.fillHeight: true
                Layout.preferredWidth: Math.max(76, Math.min(116, Math.floor(parent.width * 0.30)))
                Layout.minimumWidth: 72
                Layout.maximumWidth: 120
                spacing: 3

                // 2x2 Mode Tabs (CUE / STM / LP / GRD)
                GridLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    columns: 2
                    rowSpacing: 2
                    columnSpacing: 2

                    Repeater {
                        model: [
                            { label: "CUE", idx: 0 },
                            { label: "STM", idx: 1 },
                            { label: "LP",  idx: 2 },
                            { label: "GRD", idx: 3 }
                        ]
                        delegate: AluBtn {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            active: root.padMode === modelData.idx
                            pressed: modeMa.pressed
                            activeColor: root.accentBlue

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                font.bold: true
                                font.pixelSize: 8
                                color: root.padMode === modelData.idx ? "#0369A1" : root.inkDark
                            }
                            MouseArea {
                                id: modeMa
                                anchors.fill: parent
                                onClicked: root.padMode = modelData.idx
                            }
                        }
                    }
                }

                // Snug Recessed Pad Tray sized strictly to 2x4 1:1 square pads
                Item {
                    id: padHost
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property int padGap: 3
                    readonly property int trayPad: 4
                    readonly property int maxByW: Math.floor((width - trayPad * 2 - padGap) / 2)
                    readonly property int maxByH: Math.floor((height - trayPad * 2 - padGap * 3) / 4)
                    readonly property int padSide: Math.max(16, Math.min(maxByW, maxByH))
                    readonly property int trayW: padSide * 2 + padGap + trayPad * 2
                    readonly property int trayH: padSide * 4 + padGap * 3 + trayPad * 2

                    Rectangle {
                        id: padTray
                        anchors.centerIn: parent
                        width: root.padMode === 1 || root.padMode === 3 ? parent.width : padHost.trayW
                        height: root.padMode === 1 || root.padMode === 3 ? parent.height : padHost.trayH
                        radius: 5
                        color: "#BCC5D2"
                        border.color: "#94A3B8"
                        border.width: 1
                        clip: true

                        // MODE 0: HOTCUES (1-8 strictly 1:1 square dome pads)
                        Grid {
                            visible: root.padMode === 0
                            anchors.centerIn: parent
                            columns: 2
                            spacing: padHost.padGap

                            Repeater {
                                model: 8
                                delegate: Item {
                                    id: ptHcDelegate
                                    required property int index
                                    readonly property int cueNum: index + 1
                                    width: padHost.padSide
                                    height: padHost.padSide

                                    Mixxx.ControlProxy {
                                        id: hcStatus
                                        group: root.group
                                        key: "hotcue_" + cueNum + "_status"
                                    }
                                    Mixxx.ControlProxy {
                                        id: hcActivate
                                        group: root.group
                                        key: "hotcue_" + cueNum + "_activate"
                                    }
                                    Mixxx.ControlProxy {
                                        id: hcClear
                                        group: root.group
                                        key: "hotcue_" + cueNum + "_clear"
                                    }
                                    Mixxx.ControlProxy {
                                        id: hcColor
                                        group: root.group
                                        key: "hotcue_" + cueNum + "_color"
                                    }

                                    readonly property var fallbackPalette: [
                                        "#EF4444", "#F97316", "#EAB308", "#22C55E",
                                        "#06B6D4", "#3B82F6", "#A855F7", "#EC4899"
                                    ]
                                    readonly property bool isSet: hcStatus.value > 0
                                    readonly property color padColor: {
                                        const c = Math.round(hcColor.value);
                                        if (c > 0) {
                                            const r = ((c >> 16) & 255) / 255.0;
                                            const g = ((c >> 8) & 255) / 255.0;
                                            const b = (c & 255) / 255.0;
                                            return Qt.rgba(r, g, b, 1.0);
                                        }
                                        return fallbackPalette[index];
                                    }

                                    Image {
                                        anchors.fill: parent
                                        source: Qt.resolvedUrl(isSet ? "images/key_alu_dome_black.png" : "images/key_alu_dome_off.png")
                                        fillMode: Image.Stretch
                                        smooth: true
                                    }

                                    readonly property bool isPtArmed: !!(root.deckPlayer && root.deckPlayer.isPreTriggerArmed("hotcue:" + cueNum))
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: 4
                                        color: isSet ? Qt.rgba(padColor.r, padColor.g, padColor.b, 0.28) : "transparent"
                                        border.width: (isPtArmed || isSet) ? 2 : 1
                                        border.color: isPtArmed ? "#F59E0B" : (isSet ? padColor : "#94A3B8")
                                    }

                                    // Playhead pass-over flash (white border + brief 1.0->1.08->1.0 scale)
                                    property real lastPlayPos: -1
                                    Mixxx.ControlProxy { id: ptHcPos; group: root.group; key: "hotcue_" + cueNum + "_position" }
                                    Mixxx.ControlProxy { id: ptHcSamples; group: root.group; key: "track_samples" }
                                    Rectangle {
                                        id: ptHcFlash
                                        anchors.fill: parent
                                        radius: 4
                                        color: "transparent"
                                        border.color: "#FFFFFF"
                                        border.width: 2.5
                                        opacity: 0
                                        z: 10
                                    }
                                    SequentialAnimation {
                                        id: ptHcPulse
                                        ParallelAnimation {
                                            NumberAnimation { target: ptHcFlash; property: "opacity"; from: 0.0; to: 0.95; duration: 80 }
                                            NumberAnimation { target: ptHcDelegate; property: "scale"; from: 1.0; to: 1.07; duration: 90 }
                                        }
                                        ParallelAnimation {
                                            NumberAnimation { target: ptHcFlash; property: "opacity"; to: 0.0; duration: 170 }
                                            NumberAnimation { target: ptHcDelegate; property: "scale"; to: 1.0; duration: 160 }
                                        }
                                    }
                                    Connections {
                                        target: playPosControl
                                        function onValueChanged() {
                                            if (!ptHcDelegate.isSet || playControl.value <= 0 || ptHcPos.value < 0 || ptHcSamples.value <= 0) {
                                                ptHcDelegate.lastPlayPos = playPosControl.value;
                                                return;
                                            }
                                            const cueNorm = ptHcPos.value / ptHcSamples.value;
                                            if (ptHcDelegate.lastPlayPos >= 0 && ptHcDelegate.lastPlayPos < cueNorm && playPosControl.value >= cueNorm) {
                                                ptHcPulse.restart();
                                            }
                                            ptHcDelegate.lastPlayPos = playPosControl.value;
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: cueNum
                                        font.bold: true
                                        font.pixelSize: Math.max(9, Math.round(padHost.padSide * 0.38))
                                        color: isSet ? "#FFFFFF" : root.inkMuted
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onPressed: {
                                            if (Mixxx.ControllerLearning.tapUiControl(root.group, "hotcue_" + cueNum + "_activate")) return;
                                            if (root.deckPlayer && root.deckPlayer.preTriggerMode) {
                                                root.deckPlayer.armPreTrigger("hotcue:" + cueNum);
                                                return;
                                            }
                                            if (root.isRemoteSlave) {
                                                Mixxx.DualDeck.sendDeckCommand(root.deckNum, "hotcue_" + cueNum + "_activate", 1);
                                            } else {
                                                hcActivate.value = 1;
                                            }
                                        }
                                        onReleased: {
                                            if (Mixxx.ControllerLearning.active) return;
                                            if (root.isRemoteSlave) {
                                                Mixxx.DualDeck.sendDeckCommand(root.deckNum, "hotcue_" + cueNum + "_activate", 0);
                                            } else {
                                                hcActivate.value = 0;
                                            }
                                        }
                                        onPressAndHold: {
                                            if (Mixxx.ControllerLearning.active) return;
                                            if (root.isRemoteSlave) {
                                                Mixxx.DualDeck.sendDeckCommand(root.deckNum, "hotcue_" + cueNum + "_clear", 1);
                                            } else {
                                                hcClear.trigger();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // MODE 1: STEMS (4 vertical tactile buttons)
                        ColumnLayout {
                            visible: root.padMode === 1
                            anchors.fill: parent
                            anchors.margins: 4
                            spacing: 3

                            Repeater {
                                model: [
                                    { label: "DRUMS", stem: 1, col: "#EF4444" },
                                    { label: "BASS",  stem: 2, col: "#F59E0B" },
                                    { label: "INST",  stem: 3, col: "#22C55E" },
                                    { label: "VOX",   stem: 4, col: "#3898EC" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 4

                                    readonly property string stemGroup: "[" + root.group.slice(1, -1) + "_Stem" + modelData.stem + "]"
                                    Mixxx.ControlProxy {
                                        id: stemMute
                                        group: stemGroup
                                        key: "mute"
                                    }
                                    readonly property bool muted: stemMute.value > 0
                                    readonly property bool isPtArmed: !!(root.deckPlayer && root.deckPlayer.isPreTriggerArmed("stem_mute:" + modelData.stem))

                                    color: muted ? "#1E293B" : Qt.tint("#0F172A", Qt.rgba(Qt.color(modelData.col).r, Qt.color(modelData.col).g, Qt.color(modelData.col).b, 0.32))
                                    border.width: isPtArmed ? 2 : 1
                                    border.color: isPtArmed ? "#F59E0B" : (muted ? "#475569" : modelData.col)
                                    opacity: muted ? 0.55 : 1.0

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.bold: true
                                        font.pixelSize: 9
                                        color: muted ? "#94A3B8" : "#FFFFFF"
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            if (Mixxx.ControllerLearning.tapUiControl(stemGroup, "mute")) return;
                                            if (root.deckPlayer && root.deckPlayer.preTriggerMode) {
                                                root.deckPlayer.armPreTrigger("stem_mute:" + modelData.stem);
                                                return;
                                            }
                                            stemMute.value = muted ? 0 : 1;
                                        }
                                    }
                                }
                            }
                        }

                        // MODE 2: AUTO LOOP (2x4 strictly 1:1 square dome pads)
                        Grid {
                            visible: root.padMode === 2
                            anchors.centerIn: parent
                            columns: 2
                            spacing: padHost.padGap

                            Repeater {
                                model: [
                                    { label: "1/4", key: "beatloop_0.25_toggle" },
                                    { label: "1/2", key: "beatloop_0.5_toggle" },
                                    { label: "1B",  key: "beatloop_1_toggle" },
                                    { label: "2B",  key: "beatloop_2_toggle" },
                                    { label: "4B",  key: "beatloop_4_toggle" },
                                    { label: "8B",  key: "beatloop_8_toggle" },
                                    { label: "16B", key: "beatloop_16_toggle" },
                                    { label: "RLP", key: "reloop_toggle" }
                                ]
                                delegate: Item {
                                    required property var modelData
                                    width: padHost.padSide
                                    height: padHost.padSide

                                    Mixxx.ControlProxy {
                                        id: lpCtrl
                                        group: root.group
                                        key: modelData.key
                                    }
                                    readonly property bool isRlpActive: modelData.key === "reloop_toggle" && loopEnabledControl.value > 0

                                    Image {
                                        anchors.fill: parent
                                        source: Qt.resolvedUrl(isRlpActive ? "images/key_alu_dome_black.png" : "images/key_alu_dome_off.png")
                                        fillMode: Image.Stretch
                                        smooth: true
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        radius: 4
                                        color: isRlpActive ? "#333898EC" : "transparent"
                                        border.width: isRlpActive ? 2 : 1
                                        border.color: isRlpActive ? root.accentBlue : "#94A3B8"
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.bold: true
                                        font.pixelSize: 8
                                        color: isRlpActive ? "#FFFFFF" : root.inkDark
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            if (Mixxx.ControllerLearning.tapUiControl(root.group, modelData.key)) return;
                                            if (root.isRemoteSlave) {
                                                Mixxx.DualDeck.sendDeckCommand(root.deckNum, modelData.key, 1);
                                            } else {
                                                lpCtrl.trigger();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // MODE 3: DIRECT ANCHORED BEATGRID EDITOR
                        ColumnLayout {
                            visible: root.padMode === 3
                            anchors.fill: parent
                            anchors.margins: 4
                            spacing: 2
                            onVisibleChanged: {
                                if (visible) {
                                    var p = Mixxx.PlayerManager.getPlayer(root.group);
                                    if (p && !p.beatgridEditing) p.beginBeatgridEdit();
                                }
                            }

                            AluBtn {
                                Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgStartMa.pressed
                                Text { anchors.centerIn: parent; text: "INICIO"; font.bold: true; font.pixelSize: 8; color: "#0284C7" }
                                MouseArea { id: bgStartMa; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorSetStart(); } }
                            }
                            AluBtn {
                                Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgBarMa.pressed
                                Text { anchors.centerIn: parent; text: "COMPÁS"; font.bold: true; font.pixelSize: 8; color: root.inkDark }
                                MouseArea { id: bgBarMa; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAddDownbeat(); } }
                            }
                            AluBtn {
                                Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgBeatMa.pressed
                                Text { anchors.centerIn: parent; text: "BEAT"; font.bold: true; font.pixelSize: 8; color: root.inkDark }
                                MouseArea { id: bgBeatMa; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAddBeat(); } }
                            }
                            AluBtn {
                                Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgDelMa.pressed
                                Text { anchors.centerIn: parent; text: "BORRAR"; font.bold: true; font.pixelSize: 8; color: "#DC2626" }
                                MouseArea { id: bgDelMa; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorRemoveNearest(); } }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgAjL.pressed
                                    Text { anchors.centerIn: parent; text: "← AJ"; font.bold: true; font.pixelSize: 7; color: root.inkDark }
                                    MouseArea { id: bgAjL; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAdjustSpacing(0.995); } }
                                }
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgAjR.pressed
                                    Text { anchors.centerIn: parent; text: "AJ →"; font.bold: true; font.pixelSize: 7; color: root.inkDark }
                                    MouseArea { id: bgAjR; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorAdjustSpacing(1.005); } }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgMvL.pressed
                                    Text { anchors.centerIn: parent; text: "< MV"; font.bold: true; font.pixelSize: 7; color: root.inkDark }
                                    MouseArea { id: bgMvL; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorShiftSegment(-5.0); } }
                                }
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgMvR.pressed
                                    Text { anchors.centerIn: parent; text: "MV >"; font.bold: true; font.pixelSize: 7; color: root.inkDark }
                                    MouseArea { id: bgMvR; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.anchorShiftSegment(5.0); } }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgX2.pressed
                                    Mixxx.ControlProxy { id: bgDblCtrl; group: root.group; key: "beats_set_double" }
                                    Text { anchors.centerIn: parent; text: "×2"; font.bold: true; font.pixelSize: 8; color: root.inkDark }
                                    MouseArea { id: bgX2; anchors.fill: parent; onClicked: bgDblCtrl.trigger() }
                                }
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgD2.pressed
                                    Mixxx.ControlProxy { id: bgHlvCtrl; group: root.group; key: "beats_set_halve" }
                                    Text { anchors.centerIn: parent; text: "÷2"; font.bold: true; font.pixelSize: 8; color: root.inkDark }
                                    MouseArea { id: bgD2; anchors.fill: parent; onClicked: bgHlvCtrl.trigger() }
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgCancelMa.pressed
                                    Text { anchors.centerIn: parent; text: "✕"; font.bold: true; font.pixelSize: 9; color: root.inkDark }
                                    MouseArea { id: bgCancelMa; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.cancelBeatgridEdit(); } }
                                }
                                AluBtn {
                                    Layout.fillWidth: true; Layout.fillHeight: true; pressed: bgSaveMa.pressed
                                    Text { anchors.centerIn: parent; text: "OK"; font.bold: true; font.pixelSize: 8; color: "#15803D" }
                                    MouseArea { id: bgSaveMa; anchors.fill: parent; onClicked: { var p = Mixxx.PlayerManager.getPlayer(root.group); if (p) p.saveBeatgridEdit(); } }
                                }
                            }
                        }
                    }
                }
            }

            // CENTER: Perforated Graphite Platter (1:1 circle, always visible) + single large time readout
            Item {
                id: platterHost
                Layout.fillWidth: true
                Layout.fillHeight: true

                readonly property real platterSide: Math.max(76, Math.floor(Math.min(width - 4, height - 4)))

                Item {
                    id: platterContainer
                    anchors.centerIn: parent
                    width: platterHost.platterSide
                    height: platterHost.platterSide

                    // Base perforated graphite platter with real rotation via TouchSpinny
                    DeckComponent.TouchSpinny {
                        id: spinny
                        anchors.fill: parent
                        group: root.group
                        indicatorVisible: true

                        indicator: Image {
                            width: spinny.width
                            height: spinny.height
                            source: Qt.resolvedUrl("images/jog_perforated_graphite.png")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                    }

                    // TapHandler for MIDI Learn on jog
                    TapHandler {
                        enabled: Mixxx.ControllerLearning.active
                        onTapped: Mixxx.ControllerLearning.tapUiControl(root.group, "jog")
                    }

                    // Center OLED Single Large Time Readout
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(54, Math.round(platterContainer.width * 0.48))
                        height: Math.max(24, Math.round(platterContainer.width * 0.22))
                        radius: Math.round(height / 2)
                        color: "#E60B0E14"
                        border.width: 1
                        border.color: playControl.value > 0 ? root.accentBlue : "#475569"

                        Text {
                            anchors.centerIn: parent
                            text: root.formatSingleTime(playPosControl.value, durationControl.value, root.timeDisplayMode)
                            font.bold: true
                            font.pixelSize: Math.max(11, Math.round(parent.height * 0.52))
                            font.family: "monospace"
                            color: "#F8FAFC"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.timeDisplayMode = (root.timeDisplayMode === 1 ? 0 : 1)
                        }
                    }
                }
            }

            // RIGHT: Pitch Range (±8 / ±16) + Neutral Platinum Pitch Fader
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: 46
                Layout.minimumWidth: 42
                Layout.maximumWidth: 52
                spacing: 3

                // Single Pitch Range Cycle Button (±8% -> ±16% -> ±50% -> ±8%)
                AluBtn {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    active: true
                    pressed: pitchRangeMa.pressed
                    activeColor: CamelotUtils.pitchRangeColor(rateRangeControl.value)

                    Text {
                        anchors.centerIn: parent
                        text: CamelotUtils.pitchRangeText(rateRangeControl.value)
                        font.bold: true
                        font.pixelSize: 8
                        color: {
                            const v = rateRangeControl.value;
                            if (v >= 0.30) return "#B91C1C";
                            if (v >= 0.12) return "#B45309";
                            return "#0369A1";
                        }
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

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 4
                    color: "#B4BECC"
                    border.color: "#8E9AAF"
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
                        fg: Qt.resolvedUrl("images/fader_cap_platinum_v.png")
                        handleImage.width: 24
                        handleImage.height: 14
                    }
                }
            }
        }

        // 4. BOTTOM TRANSPORT ROW (32px): PLAY | CUE | SYNC
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            Layout.minimumHeight: 30
            Layout.maximumHeight: 36
            spacing: 4

            // PLAY / PAUSE
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: playControl.value > 0
                pressed: playMa.pressed
                activeColor: root.playGreen

                // Hardware booth blink: pulsing green ring when paused with a loaded track
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 6
                    color: "transparent"
                    border.color: "#16A34A"
                    border.width: 2
                    visible: trackLoadedControl.value > 0 && playControl.value <= 0
                    SequentialAnimation on opacity {
                        running: trackLoadedControl.value > 0 && playControl.value <= 0
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.25; to: 1.0; duration: 480 }
                        NumberAnimation { from: 1.0; to: 0.25; duration: 480 }
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 5

                    // Play triangle SVG when paused
                    Image {
                        visible: playControl.value <= 0
                        width: 12
                        height: 12
                        anchors.verticalCenter: parent.verticalCenter
                        source: Qt.resolvedUrl("images/icon_play.svg")
                        sourceSize: Qt.size(24, 24)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    // Crisp vector 2-bar Pause when playing
                    Row {
                        visible: playControl.value > 0
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Rectangle { width: 3; height: 11; radius: 1; color: root.playGreen }
                        Rectangle { width: 3; height: 11; radius: 1; color: root.playGreen }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: playControl.value > 0 ? "PAUSE" : "PLAY"
                        font.bold: true
                        font.pixelSize: 10
                        color: playControl.value > 0 ? "#15803D" : root.inkDark
                    }
                }
                MouseArea {
                    id: playMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "play")) return;
                        if (root.deckPlayer && root.deckPlayer.preTriggerMode) {
                            root.deckPlayer.armPreTrigger("play_toggle");
                            return;
                        }
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "play", playControl.value > 0 ? 0 : 1);
                        } else {
                            playToggleControl.value = playControl.value > 0 ? 0 : 1;
                        }
                    }
                }
            }

            // CUE
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: cueControl.value > 0
                pressed: cueMa.pressed
                activeColor: root.cueOrange

                Text {
                    anchors.centerIn: parent
                    text: "CUE"
                    font.bold: true
                    font.pixelSize: 10
                    color: cueControl.value > 0 ? "#C2410C" : root.inkDark
                }
                MouseArea {
                    id: cueMa
                    anchors.fill: parent
                    onPressed: {
                        if (Mixxx.ControllerLearning.tapUiControl(root.group, "cue_default")) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "cue_default", 1);
                        } else {
                            cueControl.value = 1;
                        }
                    }
                    onReleased: {
                        if (Mixxx.ControllerLearning.active) return;
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "cue_default", 0);
                        } else {
                            cueControl.value = 0;
                        }
                    }
                }
            }

            // SYNC
            AluBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: syncControl.value > 0
                pressed: syncMa.pressed
                activeColor: root.accentBlue

                Text {
                    anchors.centerIn: parent
                    text: "SYNC"
                    font.bold: true
                    font.pixelSize: 10
                    color: syncControl.value > 0 ? "#0369A1" : root.inkDark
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
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "sync_enabled", syncControl.value > 0 ? 0 : 1);
                        } else if (Theme.smartSyncMode && root.deckPlayer) {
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
                        if (root.isRemoteSlave) {
                            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "sync_enabled", 0);
                        } else if (root.deckPlayer) {
                            root.deckPlayer.disableSync();
                        } else {
                            syncControl.value = 0;
                        }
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
