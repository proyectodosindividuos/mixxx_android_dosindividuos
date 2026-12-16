import "../.." as Skin
import "../../Deck" as DeckComponent
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../../Theme"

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
    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play_indicator" }
    Mixxx.ControlProxy { id: playToggleControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: cueControl; group: root.group; key: "cue_default" }
    Mixxx.ControlProxy { id: syncControl; group: root.group; key: "sync_enabled" }
    Mixxx.ControlProxy { id: slipControl; group: root.group; key: "slip_enabled" }
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
    Mixxx.ControlProxy { id: quantizeControl; group: root.group; key: "quantize" }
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
    Mixxx.ControlProxy { id: bpmDoubleControl; group: root.group; key: "bpm_double" }
    Mixxx.ControlProxy { id: bpmHalveControl; group: root.group; key: "bpm_halve" }

    function formatRemaining(pos, dur) {
        if (dur <= 0) return "--:--";
        const rem = Math.max(0, Math.round(dur * (1.0 - Math.max(0, Math.min(1, pos)))));
        const m = Math.floor(rem / 60);
        const s = rem % 60;
        return "-" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 3

        // 1. OLED INFOBAR (Title, Artist, Key, PFL Headphones CUE, Eject)
        DeckComponent.InfoBar {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 34
            Layout.minimumHeight: 34
            Layout.maximumHeight: 34
            group: root.group
            rightColumnWidth: 72
        }

        // 2. SPACIOUS UTILITY & BEATJUMP / LOOP BAR (Proportional, zero overflow)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 20
            Layout.minimumHeight: 20
            Layout.maximumHeight: 20
            spacing: 2

            // SLIP
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 36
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

            // QUANTIZE
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 28
                active: quantizeControl.value > 0
                pressed: qMa.pressed
                ledColor: root.cyanLed
                Text {
                    anchors.centerIn: parent
                    text: "Q"
                    font.bold: true
                    font.pixelSize: 8
                    color: parent.active ? "#E0F7FF" : "#CBD5E1"
                }
                MouseArea {
                    id: qMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "quantize"); return; }
                        if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("quantize", quantizeControl.value > 0 ? 0 : 1); return; }
                        quantizeControl.value = quantizeControl.value > 0 ? 0 : 1;
                    }
                }
            }

            // KEYLOCK
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 34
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

            // BEATJUMP SIZE OLED
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 28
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
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        const sizes = [0.25, 0.5, 1, 2, 4, 8, 16, 32];
                        const idx = sizes.indexOf(beatjumpSizeControl.value);
                        beatjumpSizeControl.value = sizes[(idx + 1) % sizes.length];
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

            // LOOP IN/OUT (Amber thin LED rim)
            ReloopBtn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 46
                active: loopEnabledControl.value > 0
                alwaysTintBorder: true
                pressed: loopIoMa.pressed
                ledColor: root.amberLed
                Text {
                    anchors.centerIn: parent
                    text: "IN/OUT"
                    font.bold: true
                    font.pixelSize: 8
                    color: "#FEF3C7"
                }
                MouseArea {
                    id: loopIoMa
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "reloop_toggle"); return; }
                        reloopControl.trigger();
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

                    // A. LEFT PAD COLUMN: 2x2 Pad Modes + Recessed 2x4 STRICT 1:1 SQUARE RGB Pads
                    ColumnLayout {
                        Layout.fillHeight: true
                        Layout.fillWidth: false
                        Layout.preferredWidth: 74
                        Layout.minimumWidth: 64
                        Layout.maximumWidth: 92
                        spacing: 3

                        // 2x2 Pad Mode Selector
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.preferredHeight: 28
                            Layout.minimumHeight: 28
                            Layout.maximumHeight: 28
                            columns: 2
                            rows: 2
                            columnSpacing: 2
                            rowSpacing: 2

                            Repeater {
                                model: [
                                    { label: "CUE",  mode: 0 },
                                    { label: "STEM", mode: 1 },
                                    { label: "LOOP", mode: 2 },
                                    { label: "GRID", mode: 3 }
                                ]
                                ReloopBtn {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    active: root.padMode === modelData.mode
                                    pressed: pmMa.pressed
                                    ledColor: root.cyanLed
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.bold: true
                                        font.pixelSize: 7
                                        color: parent.active ? "#E0F7FF" : "#94A3B8"
                                    }
                                    MouseArea {
                                        id: pmMa
                                        anchors.fill: parent
                                        onClicked: root.padMode = modelData.mode
                                    }
                                }
                            }
                        }

                        // Recessed Dark Pad Bezel
                        Rectangle {
                            id: padTray
                            Layout.fillWidth: true
                            Layout.fillHeight: true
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
                                                activate: !root.isRemoteSlave && !Mixxx.ControllerLearning.active && padMa.pressedButtons === Qt.LeftButton && !padPopup.opened
                                                group: root.group
                                                hotcueNumber: index + 1
                                                onIsSetChanged: { if (!isSet) padPopup.close(); }
                                            }
                                            Skin.HotcuePopup { id: padPopup; hotcue: hotcue }

                                            Image {
                                                id: padBaseImg
                                                anchors.fill: parent
                                                source: Qt.resolvedUrl("images/pad_silicone_3d.png")
                                                fillMode: Image.Stretch
                                                smooth: true
                                                opacity: hotcue.isSet ? (padMa.pressed ? 0.85 : 1.0) : 0.28
                                            }
                                            ColorOverlay {
                                                anchors.fill: padBaseImg
                                                source: padBaseImg
                                                visible: hotcue.isSet
                                                color: Qt.rgba(hotcue.color.r, hotcue.color.g, hotcue.color.b, 0.80)
                                            }
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 3
                                                color: "transparent"
                                                border.width: 1
                                                border.color: hotcue.isSet ? Qt.lighter(hotcue.color, 1.25) : "#2C3340"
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
                                                    if (root.isRemoteSlave) {
                                                        Mixxx.DualDeck.sendDeckCommand("hotcue_press", index + 1);
                                                    }
                                                }
                                                onReleased: {
                                                    if (root.isRemoteSlave && !Mixxx.ControllerLearning.active) {
                                                        Mixxx.DualDeck.sendDeckCommand("hotcue_release", index + 1);
                                                    }
                                                }
                                                onPressAndHold: {
                                                    if (!root.isRemoteSlave && hotcue.isSet) padPopup.open();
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
                                        active: stemMute.value <= 0
                                        pressed: stMa.pressed
                                        ledColor: modelData.col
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
                                            onClicked: stemMute.value = stemMute.value > 0 ? 0 : 1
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
                                                onClicked: loopBtn.trigger()
                                            }
                                        }
                                    }
                                }
                            }

                            // MODE 3: BEATGRID
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 3
                                visible: root.padMode === 3
                                spacing: 2

                                Repeater {
                                    model: [
                                        { label: "SET",  proxy: beatGridTapControl },
                                        { label: "◀ GR", proxy: beatGridLeftControl },
                                        { label: "GR ▶", proxy: beatGridRightControl },
                                        { label: "×2",   proxy: bpmDoubleControl },
                                        { label: "÷2",   proxy: bpmHalveControl }
                                    ]
                                    ReloopBtn {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        pressed: bgMa.pressed
                                        ledColor: root.cyanLed
                                        Text { anchors.centerIn: parent; text: modelData.label; font.bold: true; font.pixelSize: 8; color: "#E2E8F0" }
                                        MouseArea { id: bgMa; anchors.fill: parent; onClicked: modelData.proxy.trigger() }
                                    }
                                }
                            }
                        }
                    }

                    // B. CENTER: LARGE 1:1 RP-8000 MK2 CHROME STROBE PLATTER (ZERO OVERLAP)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 130
                        Layout.minimumWidth: 96
                        clip: true

                        Item {
                            id: platterContainer
                            anchors.centerIn: parent
                            width: Math.max(72, Math.min(parent.width, parent.height) - 2)
                            height: width

                            Image {
                                anchors.fill: parent
                                source: Qt.resolvedUrl("images/platter_rp8000.png")
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            DeckComponent.TouchSpinny {
                                id: platterSpinny
                                anchors.fill: parent
                                group: root.group
                                indicatorVisible: trackLoadedControl.value > 0

                                indicator: Item {
                                    width: platterSpinny.width
                                    height: platterSpinny.height
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: Math.round(parent.height * 0.12)
                                        width: 3
                                        height: Math.round(parent.height * 0.16)
                                        radius: 1.5
                                        color: root.cyanLed
                                    }
                                }
                            }

                            // Clean Center Label: Single Large Time Readout + Subtle RELOOP Silkscreen
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.round(platterContainer.width * 0.38)
                                height: width
                                radius: width / 2
                                color: "#0B0D11"
                                border.color: "#2C323D"
                                border.width: 1

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 6
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.formatRemaining(playPosControl.value, durationControl.value)
                                        color: "#F8FAFC"
                                        font.bold: true
                                        font.family: "monospace"
                                        font.pixelSize: Math.max(10, Math.round(parent.width * 0.28))
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 9
                                    }

                                    Text {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: "RELOOP"
                                        color: "#94A3B8"
                                        font.bold: true
                                        font.letterSpacing: 1.2
                                        font.pixelSize: Math.max(6, Math.round(parent.width * 0.14))
                                    }
                                }
                            }
                        }
                    }
                }

                // BOTTOM TRANSPORT ROW: PLAY, CUE, SYNC (left) + DVS (right under jog)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 26
                    Layout.minimumHeight: 26
                    Layout.maximumHeight: 26
                    spacing: 4

                    // START/STOP (PLAY)
                    ReloopBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 44
                        readonly property bool isPlaying: root.isRemoteSlave ? Mixxx.DualDeck.slavePlaying : (playControl.value > 0)
                        active: isPlaying
                        alwaysTintBorder: true
                        pressed: playMa.pressed
                        ledColor: root.greenLed
                        Text {
                            anchors.centerIn: parent
                            text: parent.isPlaying ? "❚❚" : "▶"
                            font.bold: true
                            font.pixelSize: 11
                            color: parent.isPlaying ? "#4ADE80" : "#E2E8F0"
                        }
                        MouseArea {
                            id: playMa
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "play"); return; }
                                if (root.isRemoteSlave) { Mixxx.DualDeck.sendDeckCommand("play", parent.isPlaying ? 0 : 1); return; }
                                playToggleControl.value = playToggleControl.value > 0 ? 0 : 1;
                            }
                        }
                    }

                    // CUE
                    ReloopBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 44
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

                    // SYNC
                    ReloopBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 44
                        active: syncControl.value > 0
                        pressed: syncMa.pressed
                        ledColor: root.cyanLed
                        Text {
                            anchors.centerIn: parent
                            text: "SYNC"
                            font.bold: true
                            font.pixelSize: 9
                            color: parent.active ? "#E0F7FF" : "#CBD5E1"
                        }
                        MouseArea {
                            id: syncMa
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, "sync_enabled"); return; }
                                syncControl.value = syncControl.value > 0 ? 0 : 1;
                            }
                        }
                    }

                    Item { Layout.fillWidth: true; Layout.preferredWidth: 16 }

                    // DVS (right, under jog)
                    ReloopBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 42
                        active: dvsControl.value > 0
                        pressed: dvsMa.pressed
                        ledColor: root.cyanLed
                        Text {
                            anchors.centerIn: parent
                            text: "DVS"
                            font.bold: true
                            font.pixelSize: 9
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
                }
            }

            // C. RIGHT PITCH COLUMN: 7-Segment LED BPM + +/-8 / +/-16 + Cyan-Line Pitch Fader
            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: false
                Layout.preferredWidth: 54
                Layout.minimumWidth: 50
                Layout.maximumWidth: 58
                spacing: 2

                // White 7-Segment LED BPM Display
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 20
                    Layout.minimumHeight: 20
                    Layout.maximumHeight: 20
                    radius: 3
                    color: "#06080B"
                    border.color: "#2C323C"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: root.isRemoteSlave
                              ? (Mixxx.DualDeck.slaveBpm > 0 ? Mixxx.DualDeck.slaveBpm.toFixed(1) : "--.-")
                              : (trackLoadedControl.value > 0 ? bpmControl.value.toFixed(1) : "--.-")
                        color: "#F8FAFC"
                        font.bold: true
                        font.family: "monospace"
                        font.pixelSize: 11
                    }
                }

                // Pitch Percentage Readout
                Text {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 11
                    Layout.minimumHeight: 11
                    Layout.maximumHeight: 11
                    horizontalAlignment: Text.AlignHCenter
                    readonly property double pct: root.isRemoteSlave ? Mixxx.DualDeck.slavePitch : (rateControl.value * rateRangeControl.value * 100)
                    text: (pct >= 0 ? "+" : "") + pct.toFixed(1) + "%"
                    color: root.cyanLed
                    font.bold: true
                    font.family: "monospace"
                    font.pixelSize: 8
                }

                // Pitch Range (+/-8 & +/-16/50)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 16
                    Layout.minimumHeight: 16
                    Layout.maximumHeight: 16
                    spacing: 2

                    ReloopBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: Math.abs(rateRangeControl.value - 0.08) < 0.01
                        pressed: r8Ma.pressed
                        ledColor: root.cyanLed
                        Text { anchors.centerIn: parent; text: "±8"; font.bold: true; font.pixelSize: 7; color: parent.active ? "#E0F7FF" : "#94A3B8" }
                        MouseArea { id: r8Ma; anchors.fill: parent; onClicked: rateRangeControl.value = 0.08 }
                    }
                    ReloopBtn {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: rateRangeControl.value >= 0.15
                        pressed: r16Ma.pressed
                        ledColor: root.cyanLed
                        Text {
                            anchors.centerIn: parent
                            text: rateRangeControl.value >= 0.45 ? "±50" : "±16"
                            font.bold: true
                            font.pixelSize: 7
                            color: parent.active ? "#E0F7FF" : "#94A3B8"
                        }
                        MouseArea {
                            id: r16Ma
                            anchors.fill: parent
                            onClicked: rateRangeControl.value = (Math.abs(rateRangeControl.value - 0.16) < 0.01) ? 0.50 : 0.16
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

                // Subtle Hardware Silkscreen
                Text {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 9
                    Layout.minimumHeight: 9
                    Layout.maximumHeight: 9
                    horizontalAlignment: Text.AlignHCenter
                    text: "RP-8000 MK2"
                    color: "#64748B"
                    font.bold: true
                    font.pixelSize: 6
                    font.letterSpacing: 0.5
                }
            }
        }
    }
}
