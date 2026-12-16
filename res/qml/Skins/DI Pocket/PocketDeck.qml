import "../.." as Skin
import "../../Deck" as DeckComponent
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import "../../Theme"

// DI Pocket: Bento-Box Metallic Deck with 100% Classic feature parity
// (No mirroring: identical left-to-right layout on Deck 1 and Deck 2,
// SYNC - CUE - PLAY transport, 3D top-down Hotcues with ColorOverlay).
Rectangle {
    id: root

    property string group: "[Channel1]"
    property var currentTrack: null
    property int padMode: 0 // 0: Hotcue, 1: Stems, 2: Loop, 3: Beatgrid

    readonly property bool isDeck1: group === "[Channel1]"
    readonly property bool isDeck2: group === "[Channel2]"
    readonly property bool mirrored: false
    readonly property color deckAccent: isDeck1 ? "#E86825" : (isDeck2 ? "#0284C7" : (group === "[Channel3]" ? "#16A34A" : "#9333EA"))
    readonly property int deckNum: isDeck1 ? 1 : (isDeck2 ? 2 : (group === "[Channel3]" ? 3 : 4))
    readonly property bool isRemoteSlave: Mixxx.DualDeck.isMaster && ((Mixxx.DualDeck.slaveDecks || []).indexOf(deckNum) !== -1)
    readonly property int beatjumpBars: Math.max(1, Math.round(beatjumpSizeControl.value || 4))

    color: "#B4B6B2"
    radius: 8
    border.color: "#8A8C88"
    border.width: 1
    clip: true

    Image {
        anchors.fill: parent
        source: "images/chassis_bg.png"
        fillMode: Image.Tile
        opacity: 0.92
    }

    // Core Mixxx Controls
    Mixxx.ControlProxy { id: trackLoadedControl; group: root.group; key: "track_loaded" }
    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play_indicator" }
    Mixxx.ControlProxy { id: playToggleControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: cueControl; group: root.group; key: "cue_default" }
    Mixxx.ControlProxy { id: syncControl; group: root.group; key: "sync_enabled" }
    Mixxx.ControlProxy { id: ejectControl; group: root.group; key: "eject" }
    Mixxx.ControlProxy { id: slipControl; group: root.group; key: "slip_enabled" }
    Mixxx.ControlProxy { id: pflControl; group: root.group; key: "pfl" }
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
    Mixxx.ControlProxy { id: quantizeControl; group: root.group; key: "quantize" }
    Mixxx.ControlProxy { id: reverseControl; group: root.group; key: "reverseroll" }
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

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 3

        // 1. OLED INFOBAR (Title, Key, BPM, Time, PFL)
        DeckComponent.InfoBar {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 34
            Layout.minimumHeight: 34
            Layout.maximumHeight: 34
            group: root.group
            rightColumnWidth: 72
        }

        // 2. COMPACT BENTO UTILITY STRIP (SLIP, EJECT, BEATJUMP, PAD MODES)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 22
            Layout.minimumHeight: 22
            Layout.maximumHeight: 22
            LayoutMirroring.enabled: root.mirrored
            LayoutMirroring.childrenInherit: false
            spacing: 2

            // SLIP
            Item {
                Layout.preferredWidth: 34
                Layout.fillHeight: true
                Skin.HardwareButtonBg {
                    anchors.fill: parent
                    active: slipControl.value > 0
                    pressed: slipMa.pressed
                    activeColor: "#E86825"
                }
                Text {
                    anchors.centerIn: parent
                    text: "SLIP"
                    font.bold: true
                    font.pixelSize: 9
                    color: slipControl.value > 0 ? "#ffffff" : "#1B1F26"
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

            // EJECT
            Item {
                Layout.preferredWidth: 26
                Layout.fillHeight: true
                Skin.HardwareButtonBg {
                    anchors.fill: parent
                    pressed: ejectMa.pressed
                    activeColor: "#EF4444"
                }
                Text {
                    anchors.centerIn: parent
                    text: "⏏"
                    font.bold: true
                    font.pixelSize: 11
                    color: "#DC2626"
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

            // BEATJUMP <<
            Item {
                Layout.preferredWidth: 26
                Layout.fillHeight: true
                Skin.HardwareButtonBg { anchors.fill: parent; pressed: bjBackMa.pressed; activeColor: root.deckAccent }
                Text { anchors.centerIn: parent; text: "◀◀"; font.bold: true; font.pixelSize: 9; color: "#1B1F26" }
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
                Layout.preferredWidth: 28
                Layout.fillHeight: true
                radius: 4
                color: "#141619"
                border.color: "#2D3036"
                border.width: 1
                Text {
                    anchors.centerIn: parent
                    text: (beatjumpSizeControl.value || 4) + "B"
                    color: "#ffffff"
                    font.bold: true
                    font.pixelSize: 9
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

            // BEATJUMP >>
            Item {
                Layout.preferredWidth: 26
                Layout.fillHeight: true
                Skin.HardwareButtonBg { anchors.fill: parent; pressed: bjFwdMa.pressed; activeColor: root.deckAccent }
                Text { anchors.centerIn: parent; text: "▶▶"; font.bold: true; font.pixelSize: 9; color: "#1B1F26" }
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

            Item { Layout.fillWidth: true }

            // PAD MODE TABS (HOT / STEM / LOOP / GRID)
            Repeater {
                model: [
                    { label: "HOT", mode: 0 },
                    { label: "STEM", mode: 1 },
                    { label: "LOOP", mode: 2 },
                    { label: "GRID", mode: 3 }
                ]
                Item {
                    required property var modelData
                    Layout.preferredWidth: 36
                    Layout.fillHeight: true
                    Skin.HardwareButtonBg {
                        anchors.fill: parent
                        active: root.padMode === modelData.mode
                        pressed: tabMa.pressed
                        activeColor: "#E86825"
                    }
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.bold: true
                        font.pixelSize: 8
                        color: root.padMode === modelData.mode ? "#ffffff" : "#1B1F26"
                    }
                    MouseArea {
                        id: tabMa
                        anchors.fill: parent
                        onClicked: root.padMode = modelData.mode
                    }
                }
            }
        }

        // 3. LOWER BENTO WORKSPACE (JOGWHEEL MODULE + DARK PAD BANK + QUICK/TEMPO)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            LayoutMirroring.enabled: root.mirrored
            LayoutMirroring.childrenInherit: false
            spacing: 3

            // A. BRUSHED METALLIC JOGWHEEL MODULE
            Rectangle {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 150
                Layout.minimumWidth: 110
                color: "#C5C7C3"
                radius: 8
                border.color: "#8A8C88"
                border.width: 1
                clip: true

                Image {
                    anchors.fill: parent
                    source: "images/chassis_bg.png"
                    fillMode: Image.Tile
                    opacity: 0.85
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 2

                    // 1:1 JOGWHEEL + LARGE OLED CENTER HUB
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            id: platterCircle
                            anchors.centerIn: parent
                            width: Math.max(72, Math.min(parent.width, parent.height) - 2)
                            height: width
                            radius: width / 2
                            color: "#1C1E21"

                            Image {
                                anchors.fill: parent
                                source: Theme.imgJogwheel !== "" ? Qt.resolvedUrl("../../" + Theme.imgJogwheel) : ""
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
                                        anchors.topMargin: 4
                                        width: 4
                                        height: 12
                                        radius: 2
                                        color: root.deckAccent
                                    }
                                }
                            }

                            // HIGH-LEGIBILITY OLED CENTER HUB
                            Rectangle {
                                id: oledHub
                                anchors.centerIn: parent
                                width: Math.round(platterCircle.width * 0.74)
                                height: width
                                radius: width / 2
                                color: "#141619"
                                border.color: "#2D3036"
                                border.width: 2

                                // Progress Arc
                                Shape {
                                    anchors.fill: parent
                                    antialiasing: true
                                    ShapePath {
                                        strokeColor: root.deckAccent
                                        strokeWidth: 3
                                        fillColor: "transparent"
                                        capStyle: ShapePath.RoundCap
                                        PathAngleArc {
                                            centerX: oledHub.width / 2
                                            centerY: oledHub.height / 2
                                            radiusX: oledHub.width / 2 - 4
                                            radiusY: oledHub.height / 2 - 4
                                            startAngle: -90
                                            sweepAngle: 360 * Math.max(0, Math.min(1, playPosControl.value))
                                        }
                                    }
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    width: parent.width - 14
                                    spacing: 0

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.isRemoteSlave
                                              ? (Mixxx.DualDeck.slaveBpm > 0 ? Mixxx.DualDeck.slaveBpm.toFixed(1) : "--.-")
                                              : (trackLoadedControl.value > 0 ? bpmControl.value.toFixed(1) : "--.-")
                                        color: "#FFFFFF"
                                        font.bold: true
                                        font.pixelSize: Math.max(12, Math.round(oledHub.width * 0.22))
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 10
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        readonly property double pct: root.isRemoteSlave ? Mixxx.DualDeck.slavePitch : (rateControl.value * rateRangeControl.value * 100)
                                        text: (pct >= 0 ? "+" : "") + pct.toFixed(1) + "%"
                                        color: root.deckAccent
                                        font.bold: true
                                        font.pixelSize: Math.max(10, Math.round(oledHub.width * 0.14))
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.formatRemaining(playPosControl.value, durationControl.value)
                                        color: "#E5E7EB"
                                        font.bold: true
                                        font.pixelSize: Math.max(10, Math.round(oledHub.width * 0.13))
                                    }
                                }
                            }
                        }
                    }

                    // TRANSPORT ROW: SYNC - CUE (RED 1:1) - PLAY (GREEN 1:1)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: 28
                        Layout.minimumHeight: 28
                        Layout.maximumHeight: 28
                        spacing: 4

                        // SYNC KEYCAP
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: syncControl.value > 0
                                pressed: syncMa.pressed
                                activeColor: "#E86825"
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "SYNC"
                                font.bold: true
                                font.pixelSize: 9
                                color: syncControl.value > 0 ? "#FFFFFF" : "#1B1F26"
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

                        // CUE (1:1 Red Circle)
                        Item {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: cueControl.value > 0
                                pressed: cueMa.pressed
                                activeColor: Theme.cueActiveColor
                                customSource: Theme.imgCueButton
                                customPressedSource: Theme.imgCueButtonPressed
                                circular: Theme.imgCueButton !== ""
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "CUE"
                                color: "#FFFFFF"
                                font.bold: true
                                font.pixelSize: 9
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

                        // PLAY (1:1 Green Circle)
                        Item {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            readonly property bool isPlaying: root.isRemoteSlave ? Mixxx.DualDeck.slavePlaying : (playControl.value > 0)

                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: parent.isPlaying
                                pressed: playMa.pressed
                                activeColor: Theme.playActiveColor
                                customSource: Theme.imgPlayButton
                                customPressedSource: Theme.imgPlayButtonPressed
                                circular: Theme.imgPlayButton !== ""
                            }
                            Text {
                                anchors.centerIn: parent
                                text: parent.isPlaying ? "❚❚" : "▶"
                                color: "#FFFFFF"
                                font.bold: true
                                font.pixelSize: 11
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
                    }
                }
            }

            // B. BRUSHED METALLIC PAD BANK (No plain black background)
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 130
                Layout.minimumWidth: 100
                Layout.fillHeight: true
                color: "#A4A6A2"
                radius: 8
                border.color: "#7E807C"
                border.width: 1
                clip: true

                Image {
                    anchors.fill: parent
                    source: "images/chassis_bg.png"
                    fillMode: Image.Tile
                    opacity: 0.78
                }

                // MODE 0: HOTCUES 1-8 (Full color when assigned, matte white when empty)
                GridLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    visible: root.padMode === 0
                    columns: 2
                    rows: 4
                    columnSpacing: 3
                    rowSpacing: 3

                    Repeater {
                        model: 8
                        Item {
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Skin.Hotcue {
                                id: hotcue
                                activate: !root.isRemoteSlave && !Mixxx.ControllerLearning.active && padMa.pressedButtons === Qt.LeftButton && !padPopup.opened
                                group: root.group
                                hotcueNumber: index + 1
                                onIsSetChanged: { if (!isSet) padPopup.close(); }
                            }
                            Skin.HotcuePopup { id: padPopup; hotcue: hotcue }

                            // Top-down 90-degree 3D keycap with dynamic ColorOverlay when assigned
                            Image {
                                id: keycapBaseImg
                                anchors.centerIn: parent
                                width: Math.max(24, Math.min(parent.width, parent.height))
                                height: width
                                source: Qt.resolvedUrl("../../" + Theme.imgButton)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                opacity: padMa.pressed ? 0.85 : 1.0
                            }
                            ColorOverlay {
                                anchors.fill: keycapBaseImg
                                source: keycapBaseImg
                                visible: hotcue.isSet
                                color: Qt.rgba(hotcue.color.r, hotcue.color.g, hotcue.color.b, 0.72)
                            }
                            Text {
                                anchors.centerIn: parent
                                text: index + 1
                                font.bold: true
                                font.pixelSize: 12
                                color: hotcue.isSet ? "#FFFFFF" : "#1B1F26"
                            }
                            MouseArea {
                                id: padMa
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                pressAndHoldInterval: 450
                                onPressed: {
                                    if (root.isRemoteSlave && !Mixxx.ControllerLearning.active) {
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

                // MODE 1: STEMS (4 channels)
                GridLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    visible: root.padMode === 1
                    columns: 1
                    rows: 4
                    rowSpacing: 3

                    Repeater {
                        model: [
                            { label: "DRUMS", stemIdx: 1, col: "#EF4444" },
                            { label: "BASS",  stemIdx: 2, col: "#F59E0B" },
                            { label: "INST",  stemIdx: 3, col: "#22C55E" },
                            { label: "VOX",   stemIdx: 4, col: "#3B82F6" }
                        ]
                        Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: 20
                            Mixxx.ControlProxy { id: stemMute; group: "[Channel" + root.deckNum + "_Stem" + modelData.stemIdx + "]"; key: "mute" }
                            Rectangle {
                                anchors.fill: parent
                                radius: 5
                                color: stemMute.value > 0 ? "#262930" : modelData.col
                                border.color: "#3A3F4B"
                                border.width: 1
                            }
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label + (stemMute.value > 0 ? " (MUTE)" : "")
                                font.bold: true
                                font.pixelSize: 10
                                color: "#FFFFFF"
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: stemMute.value = stemMute.value > 0 ? 0 : 1
                            }
                        }
                    }
                }

                // MODE 2: LOOPS (1/4 .. 16 + RELOOP)
                GridLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    visible: root.padMode === 2
                    columns: 2
                    rows: 4
                    columnSpacing: 3
                    rowSpacing: 3

                    Repeater {
                        model: [0.25, 0.5, 1, 2, 4, 8, 16, 0]
                        Item {
                            required property real modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            readonly property bool isReloop: modelData === 0
                            Mixxx.ControlProxy { id: loopBtn; group: root.group; key: isReloop ? "reloop_toggle" : ("beatloop_" + modelData + "_toggle") }
                            Mixxx.ControlProxy { id: loopAct; group: root.group; key: isReloop ? "loop_enabled" : ("beatloop_" + modelData + "_enabled") }

                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: loopAct.value > 0
                                pressed: loopMa.pressed
                                activeColor: "#E86825"
                            }
                            Text {
                                anchors.centerIn: parent
                                text: isReloop ? "RELOOP" : (modelData < 1 ? ("1/" + Math.round(1/modelData)) : (modelData + "B"))
                                font.bold: true
                                font.pixelSize: 10
                                color: loopAct.value > 0 ? "#FFFFFF" : "#1B1F26"
                            }
                            MouseArea {
                                id: loopMa
                                anchors.fill: parent
                                onClicked: loopBtn.trigger()
                            }
                        }
                    }
                }

                // MODE 3: BEATGRID
                GridLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    visible: root.padMode === 3
                    columns: 1
                    rows: 5
                    rowSpacing: 3

                    Repeater {
                        model: [
                            { label: "SET BEAT", proxy: beatGridTapControl },
                            { label: "◀ SHIFT",  proxy: beatGridLeftControl },
                            { label: "SHIFT ▶",  proxy: beatGridRightControl },
                            { label: "BPM ×2",   proxy: bpmDoubleControl },
                            { label: "BPM ÷2",   proxy: bpmHalveControl }
                        ]
                        Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: 20
                            Skin.HardwareButtonBg { anchors.fill: parent; pressed: bgMa.pressed; activeColor: "#E86825" }
                            Text { anchors.centerIn: parent; text: modelData.label; font.bold: true; font.pixelSize: 9; color: "#1B1F26" }
                            MouseArea { id: bgMa; anchors.fill: parent; onClicked: modelData.proxy.trigger() }
                        }
                    }
                }
            }

            // C. QUICK CONTROLS (RVR / DVS / PFL / KEY / QNT) + TEMPO FADER
            RowLayout {
                Layout.fillHeight: true
                Layout.fillWidth: false
                Layout.preferredWidth: 54
                Layout.minimumWidth: 54
                Layout.maximumWidth: 54
                spacing: 2

                ColumnLayout {
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    spacing: 2

                    Repeater {
                        model: [
                            { label: "RVR", key: "reverseroll", col: "#E86825", momentary: true },
                            { label: "DVS", key: "vinylcontrol_enabled", col: "#06B6D4", momentary: false },
                            { label: "🎧",  key: "pfl", col: "#E86825", momentary: false },
                            { label: "KEY", key: "keylock", col: "#22C55E", momentary: false },
                            { label: "QNT", key: "quantize", col: "#E86825", momentary: false }
                        ]
                        Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredHeight: 20
                            Mixxx.ControlProxy { id: qCtrl; group: root.group; key: modelData.key }
                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: qCtrl.value > 0
                                pressed: qMa.pressed
                                activeColor: modelData.col
                            }
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                font.bold: true
                                font.pixelSize: 8
                                color: qCtrl.value > 0 ? "#FFFFFF" : "#1B1F26"
                            }
                            MouseArea {
                                id: qMa
                                anchors.fill: parent
                                onPressed: {
                                    if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.group, modelData.key); return; }
                                    if (modelData.momentary) qCtrl.value = 1;
                                    else qCtrl.value = qCtrl.value > 0 ? 0 : 1;
                                }
                                onReleased: { if (modelData.momentary) qCtrl.value = 0; }
                                onCanceled: { if (modelData.momentary) qCtrl.value = 0; }
                            }
                        }
                    }
                }

                // TEMPO FADER
                Skin.ControlFader {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 24
                    Layout.minimumWidth: 24
                    Layout.maximumWidth: 24
                    group: root.group
                    key: "rate"
                    bar.enabled: false
                    backgroundMargin: 0
                    bg: Qt.resolvedUrl("images/fader_track_v.svg")
                    fg: Qt.resolvedUrl("images/fader_cap_studio_white.png")
                    handleImage.width: 22
                    handleImage.height: 14
                }
            }
        }
    }
}
