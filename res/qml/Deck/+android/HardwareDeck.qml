import ".." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Window
import "../Theme"
import "../CamelotUtils.js" as CamelotUtils
import "." as DeckComponent

Item {
    id: root

    required property var currentTrack
    required property string group
    property int padMode: 0 // 0: Hotcue, 1: Stems, 2: Saved Loops, 3: Beatgrid
    property bool showStackedMaster: true
    readonly property bool mirrored: root.group === "[Channel2]" || root.group === "[Channel4]"
    readonly property int deckNumber: parseInt(root.group.replace("[Channel", "").replace("]", ""), 10) || 1
    readonly property bool isRemoteSlave: Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected && root.deckNumber === Mixxx.DualDeck.assignedDeck
    readonly property bool isLinkMasterActive: Mixxx.DualDeck.isMaster && Mixxx.DualDeck.connectedSlavesCount > 0 && root.group === "[Channel1]"
    readonly property bool isLinkPairActive: root.isRemoteSlave || root.isLinkMasterActive
    readonly property string stackedGroup: root.isRemoteSlave ? "[Channel1]" : ("[Channel" + Mixxx.DualDeck.primarySlaveDeck + "]")
    readonly property color deckAccent: {
        switch (root.group) {
        case "[Channel1]": return "#00b0ff";
        case "[Channel2]": return "#ff6d00";
        case "[Channel3]": return "#00e676";
        case "[Channel4]": return "#e040fb";
        default: return Theme.accentColor;
        }
    }

    readonly property var allBeatSizes: [0.0625, 0.125, 0.25, 0.5, 1, 2, 4, 8, 16, 32, 64]
    property int loopPageStart: 5 // [2, 4, 8, 16]
    property int jumpPageStart: 5 // [2, 4, 8, 16]

    function formatBeatLabel(val) {
        if (val === 0.0625) return "1/16";
        if (val === 0.125) return "1/8";
        if (val === 0.25) return "1/4";
        if (val === 0.5) return "1/2";
        return String(val);
    }

    function nextPitchRange() {
        const nextVal = CamelotUtils.nextPitchRange(rateRangeControl.value);
        if (root.isRemoteSlave) {
            Mixxx.DualDeck.sendDeckCommand(root.deckNum, "rateRange", nextVal);
        } else {
            rateRangeControl.value = nextVal;
        }
    }

    // Core Mixxx ControlProxies
    Mixxx.ControlProxy { id: trackLoadedControl; group: root.group; key: "track_loaded" }
    Mixxx.ControlProxy { id: bpmControl; group: root.group; key: "bpm"; updateInterval: 100 }
    Mixxx.ControlProxy { id: rateControl; group: root.group; key: "rate"; updateInterval: 100 }
    Mixxx.ControlProxy { id: rateRangeControl; group: root.group; key: "rateRange" }
    Mixxx.ControlProxy { id: durationControl; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: playPositionControl; group: root.group; key: "playposition"; updateInterval: 100 }
    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: cueControl; group: root.group; key: "cue_default" }
    Mixxx.ControlProxy { id: syncEnabledControl; group: root.group; key: "sync_enabled" }
    Mixxx.ControlProxy { id: ejectControl; group: root.group; key: "eject" }

    // Loop & Beatjump ControlProxies
    Mixxx.ControlProxy { id: loopEnabledControl; group: root.group; key: "loop_enabled" }
    Mixxx.ControlProxy { id: beatloopSizeControl; group: root.group; key: "beatloop_size" }
    Mixxx.ControlProxy { id: beatloopActivateControl; group: root.group; key: "beatloop_activate" }
    Mixxx.ControlProxy { id: beatjumpSizeControl; group: root.group; key: "beatjump_size" }
    Mixxx.ControlProxy { id: beatjumpBackwardControl; group: root.group; key: "beatjump_backward" }
    Mixxx.ControlProxy { id: beatjumpForwardControl; group: root.group; key: "beatjump_forward" }

    // Stems & Beatgrid ControlProxies
    Mixxx.ControlProxy { id: stemCountControl; group: root.group; key: "stem_count" }
    Mixxx.ControlProxy { id: beatsEarlierControl; group: root.group; key: "beats_translate_earlier" }
    Mixxx.ControlProxy { id: beatsLaterControl; group: root.group; key: "beats_translate_later" }
    Mixxx.ControlProxy { id: beatsCurPosControl; group: root.group; key: "beats_translate_curpos" }
    Mixxx.ControlProxy { id: beatsSlowerControl; group: root.group; key: "beats_adjust_slower" }
    Mixxx.ControlProxy { id: beatsFasterControl; group: root.group; key: "beats_adjust_faster" }
    Mixxx.ControlProxy { id: beatsLockControl; group: root.group; key: "bpmlock" }
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
    Mixxx.ControlProxy { id: slipControl; group: root.group; key: "slip_enabled" }
    Mixxx.ControlProxy { id: reverserollControl; group: root.group; key: "reverseroll" }
    Mixxx.ControlProxy { id: pflControl; group: root.group; key: "pfl" }

    Skin.VinylDeckState { id: vinyl; group: root.group }

    Skin.SectionBackground {
        anchors.fill: parent
    }
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: (root.isRemoteSlave || trackLoadedControl.value > 0) ? Qt.rgba(root.deckAccent.r, root.deckAccent.g, root.deckAccent.b, 0.45) : "#222b38"
        border.width: 1
        radius: 4
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 4

        // ================= TOP: PHASE METER + STACKED WAVEFORM + COMPACT OVERVIEW (TITLE/ARTIST + DVS/LOAD) =================
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: topDeckCol.implicitHeight + 6
            clip: true

            Skin.SectionBackground {
                anchors.fill: parent
            }
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                radius: 4
                border.color: (root.isRemoteSlave || trackLoadedControl.value > 0) ? Qt.rgba(root.deckAccent.r, root.deckAccent.g, root.deckAccent.b, 0.55) : "transparent"
                border.width: 1
            }

            ColumnLayout {
                id: topDeckCol
                anchors.fill: parent
                anchors.margins: 2
                spacing: 2

                // CDJ-3000 Phase Meter (Master top row vs Current Deck bottom row)
                DeckComponent.PhaseMeter {
                    Layout.fillWidth: true
                    visible: !root.isLinkPairActive || Mixxx.DualDeck.showPhaseMeter
                    group: root.group
                }

                // Stacked Peer Waveform when in Dual-Deck LINK mode (CDJ-3000 style on both Master & Slave)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    visible: root.isLinkPairActive && Mixxx.DualDeck.showStackedWaveform && root.showStackedMaster && root.stackedGroup !== root.group
                    color: "#090d14"
                    border.color: "#ff9100"
                    border.width: 1
                    radius: 2
                    clip: true

                    Skin.WaveformDisplay {
                        anchors.fill: parent
                        anchors.margins: 1
                        group: root.stackedGroup
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: 2
                        width: 48
                        height: 12
                        radius: 2
                        color: "#cc111827"
                        Text {
                            anchors.centerIn: parent
                            text: root.isRemoteSlave ? "MASTER" : ("DECK " + Mixxx.DualDeck.primarySlaveDeck)
                            color: "#ffb74d"
                            font.bold: true
                            font.pixelSize: 7
                        }
                    }
                }

                // Merged Row: WaveformOverview (with Title/Artist overlay) + STACK / DVS / LOAD
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    spacing: 4

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Skin.WaveformOverview {
                            anchors.fill: parent
                            group: root.group
                        }

                        // Compact Title / Artist badge overlaid cleanly over the overview
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.margins: 2
                            width: Math.min(parent.width - 4, trackOverlayLbl.implicitWidth + 10)
                            height: 15
                            radius: 3
                            color: "#b80b0e14"

                            Text {
                                id: trackOverlayLbl
                                anchors.fill: parent
                                anchors.leftMargin: 5
                                anchors.rightMargin: 5
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                font.bold: true
                                font.pixelSize: 9
                                color: "#ffffff"
                                text: {
                                    if (root.isRemoteSlave) {
                                        const sTitle = Mixxx.DualDeck.slaveTitle || "";
                                        const sArtist = Mixxx.DualDeck.slaveArtist || "";
                                        return sTitle.length > 0 ? (sArtist ? (sArtist + " - " + sTitle) : sTitle) : qsTr("LINK • Maestro");
                                    }
                                    if (trackLoadedControl.value <= 0 || !root.currentTrack) {
                                        return qsTr("Sin pista - Pulsa LOAD");
                                    }
                                    const t = root.currentTrack.title || qsTr("Pista cargada");
                                    const a = root.currentTrack.artist || "";
                                    return a.length > 0 ? (a + " - " + t) : t;
                                }
                            }
                        }
                    }

                    Item {
                        visible: root.isLinkPairActive
                        Layout.preferredWidth: stackLabel.implicitWidth + 10
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignVCenter

                        Skin.HardwareButtonBg {
                            anchors.fill: parent
                            active: root.showStackedMaster
                            pressed: stackMouse.pressed
                            activeColor: "#00e5ff"
                            showLedEdge: true
                        }
                        Text {
                            id: stackLabel
                            anchors.centerIn: parent
                            text: "STACK"
                            font.bold: true
                            font.pixelSize: 8
                            color: root.showStackedMaster ? "#ffffff" : "#90a4ae"
                        }
                        MouseArea {
                            id: stackMouse
                            anchors.fill: parent
                            onClicked: root.showStackedMaster = !root.showStackedMaster
                        }
                    }

                    Item {
                        Layout.preferredWidth: dvsLabel.implicitWidth + 10
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignVCenter

                        Skin.HardwareButtonBg {
                            anchors.fill: parent
                            active: vinyl.on
                            pressed: topDvsMouse.pressed
                            activeColor: vinyl.on ? vinyl.statusColor : (vinyl.routed ? "#00e5ff" : "#546e7a")
                            showLedEdge: vinyl.routed
                        }
                        Text {
                            id: dvsLabel
                            anchors.centerIn: parent
                            text: vinyl.on ? "DVS " + vinyl.modeName : "DVS"
                            font.bold: true
                            font.pixelSize: 8
                            color: vinyl.on ? "#ffffff" : (vinyl.routed ? "#80deea" : "#90a4ae")
                        }
                        MouseArea {
                            id: topDvsMouse
                            anchors.fill: parent
                            onClicked: dvsModeMenu.open()
                            onPressAndHold: vinyl.toggle()
                        }
                    }

                    Item {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignVCenter

                        Skin.HardwareButtonBg {
                            anchors.fill: parent
                            active: true
                            pressed: loadMouse.pressed
                            activeColor: root.deckAccent
                            showLedEdge: true
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "LOAD"
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 8
                        }
                        MouseArea {
                            id: loadMouse
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.active) {
                                    Mixxx.ControllerLearning.tapUiControl(root.group, "LoadSelectedTrack");
                                    return;
                                }
                                if (root.isRemoteSlave && Window.window && Window.window.skinItem && typeof Window.window.skinItem.openDualDeckLink === "function") {
                                    Window.window.skinItem.openDualDeckLink();
                                    return;
                                }
                                if (Window.window && Window.window.skinItem && typeof Window.window.skinItem.openQuickLoad === "function") {
                                    Window.window.skinItem.openQuickLoad(root.group);
                                }
                            }
                        }
                    }
                }
            }
        }

        // ================= MAIN DECK BODY (MIRRORED SERATO LAYOUT) =================
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            LayoutMirroring.enabled: root.mirrored
            LayoutMirroring.childrenInherit: false
            spacing: 4

            // 1. LEFT PAD SECTION (~42%): HORIZONTAL MODE SELECTOR + SQUARE PADS BANK
            ColumnLayout {
                readonly property real zone1W: Math.max(124, Math.round((parent.width - 8) * 0.42))
                Layout.fillHeight: true
                Layout.preferredWidth: zone1W
                Layout.minimumWidth: 112
                Layout.maximumWidth: zone1W + 8
                LayoutMirroring.enabled: false
                LayoutMirroring.childrenInherit: false
                clip: true
                spacing: 3

                // HORIZONTAL MODE SELECTOR (CUE | STM | LOP | GRD)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    Layout.minimumHeight: 20
                    Layout.maximumHeight: 20
                    spacing: 3

                    Repeater {
                        model: [
                            { label: "CUE", mode: 0, color: "#00b0ff" },
                            { label: "STM", mode: 1, color: "#ab47bc" },
                            { label: "LOP", mode: 2, color: "#26a69a" },
                            { label: "GRD", mode: 3, color: "#ffa726" }
                        ]

                        Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: root.padMode === modelData.mode
                                pressed: tabMouse.pressed
                                activeColor: modelData.color
                                showLedEdge: true
                            }
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: root.padMode === modelData.mode ? "#ffffff" : "#90a4ae"
                                font.bold: true
                                font.pixelSize: 8
                            }
                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                onClicked: root.padMode = modelData.mode
                            }
                        }
                    }
                }

                // 4x2 PADS BANK + LATERAL QUICK CONTROLS COLUMN
                RowLayout {
                    id: padRowContainer
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    LayoutMirroring.enabled: root.mirrored
                    LayoutMirroring.childrenInherit: false
                    spacing: 3

                    Item {
                        id: padBankContainer
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                        LayoutMirroring.enabled: false
                        LayoutMirroring.childrenInherit: false
                        clip: true

                        readonly property real padSide4x2: Math.max(16, Math.min((width - 9) / 4, (height - 3) / 2))
                        readonly property real padSide2x2: Math.max(22, Math.min((width - 4) / 2, (height - 4) / 2))

                        Rectangle {
                            anchors.fill: parent
                            visible: Theme.padTrayColor.a > 0.01
                            color: Theme.padTrayColor
                            radius: 6
                            border.color: "#2D3036"
                            border.width: 1
                        }

                // MODE 0: HOTCUES 1-8
                GridLayout {
                    anchors.centerIn: parent
                    width: padBankContainer.padSide4x2 * 4 + 9
                    height: padBankContainer.padSide4x2 * 2 + 3
                    visible: root.padMode === 0
                    columns: 4
                    rows: 2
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
                                activate: !root.isRemoteSlave && !Mixxx.ControllerLearning.active && padMouse.pressedButtons === Qt.LeftButton && !padPopup.opened
                                group: root.group
                                hotcueNumber: index + 1
                                onIsSetChanged: { if (!isSet) padPopup.close(); }
                            }
                            Mixxx.ControlProxy {
                                group: root.group
                                key: "hotcue_" + (index + 1) + "_activate"
                                onValueChanged: if (value > 0) hcPulse.trigger(hotcue.isSet ? hotcue.color : root.deckAccent)
                            }
                            Skin.HotcuePopup { id: padPopup; hotcue: hotcue }

                            Item {
                                id: hcRect
                                anchors.fill: parent

                                Skin.HardwareButtonBg {
                                    anchors.fill: parent
                                    active: hotcue.isSet
                                    pressed: padMouse.pressed
                                    activeColor: hotcue.isSet ? hotcue.color : root.deckAccent
                                    showLedEdge: hotcue.isSet
                                }

                                Skin.ButtonPulse { id: hcPulse; targetScaleItem: hcRect }

                                Text {
                                    anchors.centerIn: parent
                                    text: index + 1
                                    color: hotcue.isSet ? "#ffffff" : "#78909c"
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                                MouseArea {
                                    id: padMouse
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    anchors.fill: parent
                                    pressAndHoldInterval: 450
                                    onPressed: {
                                        if (root.isRemoteSlave && !Mixxx.ControllerLearning.active) {
                                            hcPulse.trigger(root.deckAccent);
                                            Mixxx.DualDeck.sendDeckCommand("hotcue_press", index + 1);
                                        }
                                    }
                                    onReleased: {
                                        if (root.isRemoteSlave && !Mixxx.ControllerLearning.active) {
                                            Mixxx.DualDeck.sendDeckCommand("hotcue_release", index + 1);
                                        }
                                    }
                                    onClicked: mouse => {
                                        if (Mixxx.ControllerLearning.active) {
                                            Mixxx.ControllerLearning.tapUiControl(root.group, "hotcue_" + (index + 1) + "_activate");
                                            return;
                                        }
                                        if (mouse.button === Qt.RightButton && hotcue.isSet) padPopup.open();
                                    }
                                    onPressAndHold: { if (!root.isRemoteSlave && hotcue.isSet) padPopup.open(); }
                                }
                            }
                        }
                    }
                }

                // MODE 1: STEMS (4 CHANNELS)
                GridLayout {
                    anchors.centerIn: parent
                    width: padBankContainer.padSide2x2 * 2 + 4
                    height: padBankContainer.padSide2x2 * 2 + 4
                    visible: root.padMode === 1
                    columns: 2
                    rows: 2
                    columnSpacing: 4
                    rowSpacing: 4

                    Repeater {
                        model: [
                            { idx: 1, label: "VOCAL", color: "#42a5f5" },
                            { idx: 2, label: "MELODY", color: "#ab47bc" },
                            { idx: 3, label: "BASS", color: "#ef5350" },
                            { idx: 4, label: "DRUMS", color: "#66bb6a" }
                        ]

                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 4

                            Mixxx.ControlProxy {
                                id: stemMute
                                group: root.group.replace("]", "_Stem" + modelData.idx + "]")
                                key: "mute"
                            }

                            readonly property bool active: stemCountControl.value >= modelData.idx && stemMute.value === 0
                            color: active ? modelData.color : "#171a21"
                            border.color: stemCountControl.value >= modelData.idx ? "#ffffff" : "#262b36"
                            border.width: 1
                            opacity: stemCountControl.value >= modelData.idx ? 1.0 : 0.45

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: Mixxx.ControllerLearning.active || stemCountControl.value >= modelData.idx
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(root.group.replace("]", "_Stem" + modelData.idx + "]"), "mute");
                                        return;
                                    }
                                    stemMute.value = stemMute.value > 0 ? 0 : 1;
                                }
                            }
                        }
                    }
                }

                // MODE 2: SAVED LOOPS (hotcue_9..16)
                GridLayout {
                    anchors.centerIn: parent
                    width: padBankContainer.padSide4x2 * 4 + 9
                    height: padBankContainer.padSide4x2 * 2 + 3
                    visible: root.padMode === 2
                    columns: 4
                    rows: 2
                    columnSpacing: 3
                    rowSpacing: 3

                    Repeater {
                        model: 8

                        Rectangle {
                            required property int index
                            readonly property int slotNum: index + 9
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 3

                            Mixxx.ControlProxy { id: slEnabled; group: root.group; key: "hotcue_" + slotNum + "_enabled" }
                            Mixxx.ControlProxy { id: slActive; group: root.group; key: "hotcue_" + slotNum + "_active" }
                            Mixxx.ControlProxy { id: slActivateLoop; group: root.group; key: "hotcue_" + slotNum + "_activateloop" }
                            Mixxx.ControlProxy { id: slSetLoop; group: root.group; key: "hotcue_" + slotNum + "_cueset" }
                            Mixxx.ControlProxy { id: slClear; group: root.group; key: "hotcue_" + slotNum + "_clear" }

                            color: slActive.value > 0 ? "#00bfa5" : (slEnabled.value > 0 ? "#00695c" : "#171a21")
                            border.color: slEnabled.value > 0 ? "#80cbc4" : "#2c3340"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "L" + (index + 1)
                                color: slEnabled.value > 0 ? "#ffffff" : "#78909c"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                pressAndHoldInterval: 500
                                onClicked: {
                                    if (slEnabled.value > 0) {
                                        slActivateLoop.trigger();
                                    } else {
                                        slSetLoop.trigger();
                                    }
                                }
                                onPressAndHold: {
                                    if (slEnabled.value > 0) slClear.trigger();
                                }
                            }
                        }
                    }
                }

                // MODE 3: BEATGRID (EQUAL WIDTH COLUMNS SO TEXT NEVER CLIPS)
                GridLayout {
                    anchors.fill: parent
                    visible: root.padMode === 3
                    columns: 2
                    rows: 2
                    columnSpacing: 3
                    rowSpacing: 3

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: 3
                        color: "#1b2029"
                        border.color: "#323946"
                        border.width: 1

                        Text { anchors.centerIn: parent; text: "< MOVER"; color: "#ffffff"; font.bold: true; font.pixelSize: 9 }
                        MouseArea { anchors.fill: parent; onClicked: beatsEarlierControl.trigger() }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: 3
                        color: "#1b2029"
                        border.color: "#323946"
                        border.width: 1

                        Text { anchors.centerIn: parent; text: "MOVER >"; color: "#ffffff"; font.bold: true; font.pixelSize: 9 }
                        MouseArea { anchors.fill: parent; onClicked: beatsLaterControl.trigger() }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: 3
                        color: "#263238"
                        border.color: "#ffa726"
                        border.width: 1

                        Text { anchors.centerIn: parent; text: "FIJAR 1"; color: "#ffcc80"; font.bold: true; font.pixelSize: 9 }
                        MouseArea { anchors.fill: parent; onClicked: beatsCurPosControl.trigger() }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        spacing: 2

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 3
                            color: "#1b2029"
                            border.color: "#323946"
                            border.width: 1

                            Text { anchors.centerIn: parent; text: "-"; color: "#80deea"; font.bold: true; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; onClicked: beatsSlowerControl.trigger() }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 3
                            color: "#1b2029"
                            border.color: "#323946"
                            border.width: 1

                            Text { anchors.centerIn: parent; text: "+"; color: "#80deea"; font.bold: true; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; onClicked: beatsFasterControl.trigger() }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 3
                            color: beatsLockControl.value > 0 ? "#e65100" : "#1b2029"
                            border.color: beatsLockControl.value > 0 ? "#ffffff" : "#323946"
                            border.width: 1

                            Text { anchors.centerIn: parent; text: "LCK"; color: "#ffffff"; font.bold: true; font.pixelSize: 8 }
                            MouseArea { anchors.fill: parent; onClicked: beatsLockControl.value = beatsLockControl.value > 0 ? 0 : 1 }
                        }
                    }
                }
                    } // end padBankContainer

                    // LATERAL QUICK-CONTROLS COLUMN NEXT TO PADS (RVR / DVS / PFL)
                    ColumnLayout {
                        Layout.preferredWidth: 34
                        Layout.minimumWidth: 32
                        Layout.maximumWidth: 36
                        Layout.fillHeight: true
                        LayoutMirroring.enabled: false
                        spacing: 3

                        // RVR (CENSOR / REVERSE ROLL)
                        Item {
                            id: rvrRect
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: reverserollControl.value > 0
                                pressed: rvrMouse.pressed
                                activeColor: "#ff5252"
                            }

                            Skin.ButtonPulse { id: rvrPulse; targetScaleItem: rvrRect; pulseColor: "#ff5252" }
                            Connections {
                                target: reverserollControl
                                function onValueChanged() { rvrPulse.trigger("#ff5252"); }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "RVR"
                                color: reverserollControl.value > 0 ? "#ffffff" : "#b0bec5"
                                font.bold: true
                                font.pixelSize: 8
                            }
                            MouseArea {
                                id: rvrMouse
                                anchors.fill: parent
                                onPressed: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(root.group, "reverseroll");
                                        return;
                                    }
                                    if (root.isRemoteSlave) {
                                        rvrPulse.trigger("#ff5252");
                                        Mixxx.DualDeck.sendDeckCommand("reverse", 1);
                                        return;
                                    }
                                    reverserollControl.value = 1;
                                }
                                onReleased: {
                                    if (Mixxx.ControllerLearning.active) return;
                                    if (root.isRemoteSlave) {
                                        Mixxx.DualDeck.sendDeckCommand("reverse", 0);
                                        return;
                                    }
                                    reverserollControl.value = 0;
                                }
                                onCanceled: {
                                    if (Mixxx.ControllerLearning.active) return;
                                    if (root.isRemoteSlave) {
                                        Mixxx.DualDeck.sendDeckCommand("reverse", 0);
                                        return;
                                    }
                                    reverserollControl.value = 0;
                                }
                            }
                        }

                        // DVS MODE QUICK MENU (OFF / ABS / REL / CONST)
                        Item {
                            id: lateralDvsButton
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: vinyl.on
                                pressed: latDvsMouse.pressed
                                activeColor: "#69f0ae"
                            }

                            Text {
                                anchors.centerIn: parent
                                text: !vinyl.on ? "DVS" : vinyl.modeName
                                color: vinyl.on ? "#ffffff" : "#90a4ae"
                                font.bold: true
                                font.pixelSize: 8
                            }
                            MouseArea {
                                id: latDvsMouse
                                anchors.fill: parent
                                onClicked: dvsModeMenu.open()
                                onPressAndHold: vinyl.toggle()
                            }

                            Menu {
                                id: dvsModeMenu
                                y: lateralDvsButton.height + 2
                                MenuItem {
                                    text: (!vinyl.on ? "● " : "") + qsTr("OFF (Desactivar DVS)")
                                    onTriggered: vinyl.setDvsMode(-1)
                                }
                                MenuItem {
                                    text: (vinyl.on && vinyl.mode === 0 ? "● " : "") + qsTr("ABS (Absolute)")
                                    onTriggered: vinyl.setDvsMode(0)
                                }
                                MenuItem {
                                    text: (vinyl.on && vinyl.mode === 1 ? "● " : "") + qsTr("REL (Relative)")
                                    onTriggered: vinyl.setDvsMode(1)
                                }
                                MenuItem {
                                    text: (vinyl.on && vinyl.mode === 2 ? "● " : "") + qsTr("CON (Constant)")
                                    onTriggered: vinyl.setDvsMode(2)
                                }
                            }
                        }

                        // PFL (HEADPHONE CUE)
                        Item {
                            id: pflRect
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: pflControl.value > 0
                                pressed: pflMouse.pressed
                                activeColor: "#00e5ff"
                            }

                            Skin.ButtonPulse { id: pflPulse; targetScaleItem: pflRect; pulseColor: "#00e5ff" }
                            Connections {
                                target: pflControl
                                function onValueChanged() { pflPulse.trigger("#00e5ff"); }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "PFL"
                                color: pflControl.value > 0 ? "#ffffff" : "#b0bec5"
                                font.bold: true
                                font.pixelSize: 8
                            }
                            MouseArea {
                                id: pflMouse
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(root.group, "pfl");
                                        return;
                                    }
                                    pflControl.value = pflControl.value > 0 ? 0 : 1;
                                }
                            }
                        }
                    }
                } // end padRowContainer
            } // end Zone 1 ColumnLayout

            // 3. MIDDLE COLUMN (~33%): CUE / PLAY + AUTO-LOOP + BEATJUMP
            ColumnLayout {
                readonly property real colW: Math.max(106, Math.round((parent.width - 8) * 0.33))
                Layout.fillHeight: true
                Layout.preferredWidth: colW
                Layout.minimumWidth: 100
                Layout.maximumWidth: colW + 4
                LayoutMirroring.enabled: false
                clip: true
                spacing: 2

                // CUE & PLAY
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 26
                    Layout.preferredHeight: 28
                    spacing: 3

                    Item {
                        id: cueRect
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Skin.HardwareButtonBg {
                            anchors.fill: parent
                            active: cueControl.value > 0
                            pressed: cueMouse.pressed
                            activeColor: Theme.cueActiveColor
                            customSource: Theme.imgCueButton
                            customPressedSource: Theme.imgCueButtonPressed
                            circular: Theme.imgCueButton !== ""
                            showLedEdge: true
                        }

                        Skin.ButtonPulse { id: cuePulse; targetScaleItem: cueRect; pulseColor: Theme.cueActiveColor }
                        Connections {
                            target: cueControl
                            function onValueChanged() { if (cueControl.value > 0) cuePulse.trigger(Theme.cueActiveColor); }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "CUE"
                            color: (cueMouse.pressed || cueControl.value > 0) ? "#ffb74d" : "#ffffff"
                            font.bold: true
                            font.pixelSize: 10
                        }
                        MouseArea {
                            id: cueMouse
                            anchors.fill: parent
                            onPressed: {
                                if (Mixxx.ControllerLearning.active) {
                                    Mixxx.ControllerLearning.tapUiControl(root.group, "cue_default");
                                    return;
                                }
                                if (root.isRemoteSlave) {
                                    cuePulse.trigger("#ff9800");
                                    Mixxx.DualDeck.sendDeckCommand("cue", 1);
                                    return;
                                }
                                cueControl.value = 1;
                            }
                            onReleased: {
                                if (Mixxx.ControllerLearning.active) return;
                                if (root.isRemoteSlave) {
                                    Mixxx.DualDeck.sendDeckCommand("cue", 0);
                                    return;
                                }
                                cueControl.value = 0;
                            }
                            onCanceled: {
                                if (Mixxx.ControllerLearning.active) return;
                                if (root.isRemoteSlave) {
                                    Mixxx.DualDeck.sendDeckCommand("cue", 0);
                                    return;
                                }
                                cueControl.value = 0;
                            }
                        }
                    }

                    Item {
                        id: playRect
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        readonly property bool isPlaying: root.isRemoteSlave ? Mixxx.DualDeck.slavePlaying : (playControl.value > 0)

                        Skin.HardwareButtonBg {
                            anchors.fill: parent
                            active: playRect.isPlaying
                            pressed: playMouse.pressed
                            activeColor: Theme.playActiveColor
                            customSource: Theme.imgPlayButton
                            customPressedSource: Theme.imgPlayButtonPressed
                            circular: Theme.imgPlayButton !== ""
                            showLedEdge: true
                        }

                        Skin.ButtonPulse { id: playPulse; targetScaleItem: playRect; pulseColor: Theme.playActiveColor }
                        Connections {
                            target: playControl
                            function onValueChanged() { playPulse.trigger(Theme.playActiveColor); }
                        }

                        Row {
                            anchors.centerIn: parent
                            spacing: 4
                            Shape {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10
                                height: 12
                                antialiasing: true
                                ShapePath {
                                    fillColor: playRect.isPlaying ? "#69f0ae" : "#ffffff"
                                    strokeColor: "transparent"
                                    startX: 1; startY: 1
                                    PathLine { x: 10; y: 6 }
                                    PathLine { x: 1; y: 11 }
                                    PathLine { x: 1; y: 1 }
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "PLAY"
                                color: playRect.isPlaying ? "#69f0ae" : "#ffffff"
                                font.bold: true
                                font.pixelSize: 10
                            }
                        }
                        MouseArea {
                            id: playMouse
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.active) {
                                    Mixxx.ControllerLearning.tapUiControl(root.group, "play");
                                    return;
                                }
                                if (root.isRemoteSlave) {
                                    playPulse.trigger("#69f0ae");
                                    Mixxx.DualDeck.sendDeckCommand("play_toggle", 1);
                                    return;
                                }
                                playControl.value = playControl.value > 0 ? 0 : 1;
                            }
                        }
                    }
                }

                // AUTO LOOP: < 2 4 8 16 >
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    Layout.maximumHeight: 18
                    spacing: 2

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.fillHeight: true
                        radius: 2
                        color: "#14171f"
                        border.color: "#262b36"
                        border.width: 1

                        Text { anchors.centerIn: parent; text: "<"; color: "#b0bec5"; font.bold: true; font.pixelSize: 9 }
                        MouseArea { anchors.fill: parent; onClicked: { if (root.loopPageStart > 0) root.loopPageStart--; } }
                    }

                    Repeater {
                        model: 4

                        Rectangle {
                            required property int index
                            readonly property double beatVal: root.allBeatSizes[Math.min(root.allBeatSizes.length - 1, root.loopPageStart + index)]
                            readonly property bool selected: Math.abs(beatloopSizeControl.value - beatVal) < 0.001
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 2
                            color: (selected && loopEnabledControl.value > 0) ? "#00838f" : "#12151c"
                            border.color: selected ? "#00e5ff" : "#262b36"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.formatBeatLabel(beatVal)
                                color: selected ? "#ffffff" : "#90a4ae"
                                font.bold: selected
                                font.pixelSize: 9
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(root.group, "beatloop_" + beatVal + "_toggle");
                                        return;
                                    }
                                    if (root.isRemoteSlave) {
                                        Mixxx.DualDeck.sendDeckCommand("loop_toggle", Math.max(1, Math.round(beatVal)));
                                        return;
                                    }
                                    if (selected && loopEnabledControl.value > 0) {
                                        beatloopActivateControl.trigger();
                                    } else {
                                        beatloopSizeControl.value = beatVal;
                                        if (loopEnabledControl.value <= 0) {
                                            beatloopActivateControl.trigger();
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.fillHeight: true
                        radius: 2
                        color: "#14171f"
                        border.color: "#262b36"
                        border.width: 1

                        Text { anchors.centerIn: parent; text: ">"; color: "#b0bec5"; font.bold: true; font.pixelSize: 9 }
                        MouseArea { anchors.fill: parent; onClicked: { if (root.loopPageStart + 4 < root.allBeatSizes.length) root.loopPageStart++; } }
                    }
                }

                // BEATJUMP: < 2 4 8 16 >
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    Layout.maximumHeight: 18
                    spacing: 2

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.fillHeight: true
                        radius: 2
                        color: "#14171f"
                        border.color: "#262b36"
                        border.width: 1

                        Text { anchors.centerIn: parent; text: "<"; color: "#b0bec5"; font.bold: true; font.pixelSize: 9 }
                        MouseArea { anchors.fill: parent; onClicked: { if (root.jumpPageStart > 0) root.jumpPageStart--; } }
                    }

                    Repeater {
                        model: 4

                        Rectangle {
                            required property int index
                            readonly property double beatVal: root.allBeatSizes[Math.min(root.allBeatSizes.length - 1, root.jumpPageStart + index)]
                            readonly property bool selected: Math.abs(beatjumpSizeControl.value - beatVal) < 0.001
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 2
                            color: "#12151c"
                            border.color: selected ? "#29b6f6" : "#262b36"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.formatBeatLabel(beatVal)
                                color: selected ? "#ffffff" : "#90a4ae"
                                font.bold: selected
                                font.pixelSize: 9
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_size");
                                        return;
                                    }
                                    beatjumpSizeControl.value = beatVal;
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.fillHeight: true
                        radius: 2
                        color: "#14171f"
                        border.color: "#262b36"
                        border.width: 1

                        Text { anchors.centerIn: parent; text: ">"; color: "#b0bec5"; font.bold: true; font.pixelSize: 9 }
                        MouseArea { anchors.fill: parent; onClicked: { if (root.jumpPageStart + 4 < root.allBeatSizes.length) root.jumpPageStart++; } }
                    }
                }

                // BEATJUMP ARROWS: << | >>
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 17
                    Layout.maximumHeight: 17
                    spacing: 3

                    Rectangle {
                        id: bjBackRect
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 2
                        color: "#171a21"
                        border.color: "#2c3340"
                        border.width: 1

                        Skin.ButtonPulse { id: bjBackPulse; targetScaleItem: bjBackRect; pulseColor: "#29b6f6" }
                        Connections {
                            target: beatjumpBackwardControl
                            function onValueChanged() { if (beatjumpBackwardControl.value > 0) bjBackPulse.trigger("#29b6f6"); }
                        }

                        Text { anchors.centerIn: parent; text: "<<"; color: "#cfd8dc"; font.bold: true; font.pixelSize: 9 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                bjBackPulse.trigger("#29b6f6");
                                if (Mixxx.ControllerLearning.active) {
                                    Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_backward");
                                    return;
                                }
                                if (root.isRemoteSlave) {
                                    Mixxx.DualDeck.sendDeckCommand("beatjump", -(beatjumpSizeControl.value || 4));
                                    return;
                                }
                                beatjumpBackwardControl.trigger();
                            }
                        }
                    }

                    Rectangle {
                        id: bjFwdRect
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 2
                        color: "#171a21"
                        border.color: "#2c3340"
                        border.width: 1

                        Skin.ButtonPulse { id: bjFwdPulse; targetScaleItem: bjFwdRect; pulseColor: "#29b6f6" }
                        Connections {
                            target: beatjumpForwardControl
                            function onValueChanged() { if (beatjumpForwardControl.value > 0) bjFwdPulse.trigger("#29b6f6"); }
                        }

                        Text { anchors.centerIn: parent; text: ">>"; color: "#cfd8dc"; font.bold: true; font.pixelSize: 9 }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                bjFwdPulse.trigger("#29b6f6");
                                if (Mixxx.ControllerLearning.active) {
                                    Mixxx.ControllerLearning.tapUiControl(root.group, "beatjump_forward");
                                    return;
                                }
                                if (root.isRemoteSlave) {
                                    Mixxx.DualDeck.sendDeckCommand("beatjump", beatjumpSizeControl.value || 4);
                                    return;
                                }
                                beatjumpForwardControl.trigger();
                            }
                        }
                    }
                }
            }

            // 4. INNER PLATTER / RELOJ DE GIRO (~25%)
            Item {
                readonly property real platW: Math.max(88, Math.min(134, Math.round((parent.width - 8) * 0.25)))
                Layout.fillHeight: true
                Layout.preferredWidth: platW
                Layout.minimumWidth: 84
                Layout.maximumWidth: platW + 4
                LayoutMirroring.enabled: false
                clip: true

                // CIRCULAR PLATTER WITH READOUTS INSIDE
                Rectangle {
                    id: platterCircle
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -10
                    readonly property real side: Math.max(72, Math.min(parent.width, parent.height - 22) - 2)
                    width: side
                    height: side
                    radius: side / 2
                    color: "#14171e"
                    border.color: trackLoadedControl.value > 0 ? root.deckAccent : "#2c3340"
                    border.width: 2

                    DeckComponent.TouchSpinny {
                        id: platterSpinny
                        anchors.fill: parent
                        group: root.group
                        indicatorVisible: trackLoadedControl.value > 0

                        indicator: Item {
                            width: platterSpinny.width
                            height: platterSpinny.height

                            Image {
                                anchors.fill: parent
                                anchors.margins: 2
                                visible: Theme.imgJogwheel !== ""
                                source: Theme.imgJogwheel !== "" ? Qt.resolvedUrl("../../" + Theme.imgJogwheel) : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            Rectangle {
                                visible: Theme.imgJogwheel === ""
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                anchors.topMargin: 3
                                width: 3
                                height: 14
                                radius: 1.5
                                color: root.deckAccent
                            }
                        }
                    }

                    // INNER DATA HUB (BPM, PITCH %, RANGE, ELAPSED / REMAINING - no clipping)
                    Rectangle {
                        anchors.centerIn: parent
                        width: platterCircle.width * 0.78
                        height: platterCircle.height * 0.78
                        radius: width / 2
                        color: "#cc0e1016"
                        border.color: "#262c38"
                        border.width: 1
                        clip: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 8
                            spacing: -1

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.isRemoteSlave
                                      ? (Mixxx.DualDeck.slaveBpm > 0 ? Mixxx.DualDeck.slaveBpm.toFixed(1) : "--.-")
                                      : (trackLoadedControl.value > 0 ? bpmControl.value.toFixed(1) : "--.-")
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: Math.max(9, Math.round(platterCircle.width * 0.12))
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 8
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 3

                                Text {
                                    readonly property double pct: root.isRemoteSlave ? Mixxx.DualDeck.slavePitch : (rateControl.value * rateRangeControl.value * 100)
                                    text: (pct >= 0 ? "+" : "") + pct.toFixed(1) + "%"
                                    color: "#80deea"
                                    font.bold: true
                                    font.pixelSize: Math.max(7, Math.round(platterCircle.width * 0.08))
                                }
                                Text {
                                    text: CamelotUtils.pitchRangeText(rateRangeControl.value)
                                    color: CamelotUtils.pitchRangeColor(rateRangeControl.value)
                                    font.bold: true
                                    font.pixelSize: Math.max(7, Math.round(platterCircle.width * 0.08))
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -3
                                        onClicked: {
                                            if (Mixxx.ControllerLearning.tapUiControl(root.group, "rateRange")) return;
                                            root.nextPitchRange();
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                readonly property double elapsedSec: root.isRemoteSlave ? (Mixxx.DualDeck.slavePositionMs / 1000.0) : (durationControl.value * playPositionControl.value)
                                text: (root.isRemoteSlave ? Mixxx.DualDeck.slaveDurationMs > 0 : trackLoadedControl.value > 0)
                                      ? Mixxx.DurationFormatter.format(Math.max(0, elapsedSec), DeckComponent.TrackTime.Mode.Traditional)
                                      : "00:00"
                                color: "#cfd8dc"
                                font.pixelSize: Math.max(7, Math.round(platterCircle.width * 0.075))
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 6
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                readonly property double remSec: root.isRemoteSlave ? ((Mixxx.DualDeck.slaveDurationMs - Mixxx.DualDeck.slavePositionMs) / 1000.0) : (durationControl.value * (1 - playPositionControl.value))
                                text: (root.isRemoteSlave ? Mixxx.DualDeck.slaveDurationMs > 0 : trackLoadedControl.value > 0)
                                      ? "-" + Mixxx.DurationFormatter.format(Math.max(0, remSec), DeckComponent.TrackTime.Mode.Traditional)
                                      : "-00:00"
                                color: "#ff8a65"
                                font.bold: true
                                font.pixelSize: Math.max(7, Math.round(platterCircle.width * 0.075))
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 6
                            }
                        }
                    }
                }

                // 4 ESQUINAS ALREDEDOR DEL PLATO: SYNC, KEY, SLIP, EJECT (^)
                // 1. TOP-INNER CORNER: SYNC
                Item {
                    id: syncRect
                    anchors.top: parent.top
                    anchors.left: root.mirrored ? undefined : parent.left
                    anchors.right: root.mirrored ? parent.right : undefined
                    width: 38
                    height: 18

                    Skin.HardwareButtonBg {
                        anchors.fill: parent
                        active: syncEnabledControl.value > 0
                        pressed: syncMouse.pressed
                        activeColor: "#00b0ff"
                    }

                    Skin.ButtonPulse { id: syncPulse; targetScaleItem: syncRect; pulseColor: "#80d8ff" }
                    Connections {
                        target: syncEnabledControl
                        function onValueChanged() { syncPulse.trigger("#80d8ff"); }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "SYNC"
                        color: syncEnabledControl.value > 0 ? "#ffffff" : "#90a4ae"
                        font.bold: true
                        font.pixelSize: 8
                    }
                    MouseArea {
                        id: syncMouse
                        anchors.fill: parent
                        onClicked: {
                            if (Mixxx.ControllerLearning.active) {
                                Mixxx.ControllerLearning.tapUiControl(root.group, "sync_enabled");
                                return;
                            }
                            if (root.isRemoteSlave) {
                                syncPulse.trigger("#80d8ff");
                                Mixxx.DualDeck.sendDeckCommand("sync", 1);
                                return;
                            }
                            syncEnabledControl.value = syncEnabledControl.value > 0 ? 0 : 1;
                        }
                    }
                }

                // 2. TOP-OUTER CORNER: KEYLOCK
                Item {
                    id: keyRect
                    anchors.top: parent.top
                    anchors.right: root.mirrored ? undefined : parent.right
                    anchors.left: root.mirrored ? parent.left : undefined
                    width: 34
                    height: 18

                    Skin.HardwareButtonBg {
                        anchors.fill: parent
                        active: keylockControl.value > 0
                        pressed: keyMouse.pressed
                        activeColor: "#9c27b0"
                    }

                    Skin.ButtonPulse { id: keyPulse; targetScaleItem: keyRect; pulseColor: "#c4b5fd" }
                    Connections {
                        target: keylockControl
                        function onValueChanged() { keyPulse.trigger("#c4b5fd"); }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "KEY"
                        color: keylockControl.value > 0 ? "#ffffff" : "#90a4ae"
                        font.bold: true
                        font.pixelSize: 8
                    }
                    MouseArea {
                        id: keyMouse
                        anchors.fill: parent
                        onClicked: {
                            if (Mixxx.ControllerLearning.active) {
                                Mixxx.ControllerLearning.tapUiControl(root.group, "keylock");
                                return;
                            }
                            if (root.isRemoteSlave) {
                                keyPulse.trigger("#c4b5fd");
                                Mixxx.DualDeck.sendDeckCommand("keylock", 1);
                                return;
                            }
                            keylockControl.value = keylockControl.value > 0 ? 0 : 1;
                        }
                    }
                }

                // 3. BOTTOM-INNER CORNER: SLIP
                Item {
                    id: slipRect
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 20
                    anchors.left: root.mirrored ? undefined : parent.left
                    anchors.right: root.mirrored ? parent.right : undefined
                    width: 34
                    height: 18

                    Skin.HardwareButtonBg {
                        anchors.fill: parent
                        active: slipControl.value > 0
                        pressed: slipMouse.pressed
                        activeColor: "#ff9800"
                    }

                    Skin.ButtonPulse { id: slipPulse; targetScaleItem: slipRect; pulseColor: "#fde68a" }
                    Connections {
                        target: slipControl
                        function onValueChanged() { slipPulse.trigger("#fde68a"); }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "SLIP"
                        color: slipControl.value > 0 ? "#ffffff" : "#90a4ae"
                        font.bold: true
                        font.pixelSize: 8
                    }
                    MouseArea {
                        id: slipMouse
                        anchors.fill: parent
                        onClicked: {
                            if (Mixxx.ControllerLearning.active) {
                                Mixxx.ControllerLearning.tapUiControl(root.group, "slip_enabled");
                                return;
                            }
                            slipControl.value = slipControl.value > 0 ? 0 : 1;
                        }
                    }
                }

                // 4. BOTTOM-OUTER CORNER: EJECT (^)
                Item {
                    id: ejectRect
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 20
                    anchors.right: root.mirrored ? undefined : parent.right
                    anchors.left: root.mirrored ? parent.left : undefined
                    width: 22
                    height: 18

                    Skin.HardwareButtonBg {
                        anchors.fill: parent
                        pressed: ejectMouse.pressed
                        activeColor: "#00e5ff"
                    }

                    Skin.ButtonPulse { id: ejectPulse; targetScaleItem: ejectRect; pulseColor: "#00e5ff" }
                    Connections {
                        target: ejectControl
                        function onValueChanged() { if (ejectControl.value > 0) ejectPulse.trigger("#00e5ff"); }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "^"
                        color: "#cfd8dc"
                        font.bold: true
                        font.pixelSize: 9
                    }
                    MouseArea {
                        id: ejectMouse
                        anchors.fill: parent
                        onClicked: {
                            if (Mixxx.ControllerLearning.active) {
                                Mixxx.ControllerLearning.tapUiControl(root.group, "eject");
                                return;
                            }
                            ejectControl.trigger();
                        }
                    }
                }

                // 5. BOTTOM ROW: 4 FX ASSIGN BUTTONS (FX1..FX4) - 100% MIDI LEARNABLE & LINK SYNCED
                RowLayout {
                    id: fxAssignRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 18
                    spacing: 2

                    Repeater {
                        model: [1, 2, 3, 4]
                        delegate: Item {
                            required property int modelData
                            readonly property string unitGroup: "[EffectRack1_EffectUnit" + modelData + "]"
                            readonly property string assignKey: "group_" + root.group + "_enable"
                            readonly property bool fxOn: fxEnableProxy.value > 0

                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Skin.HardwareButtonBg {
                                anchors.fill: parent
                                active: fxOn
                                pressed: fxMouse.pressed
                                activeColor: "#e040fb"
                            }

                            Mixxx.ControlProxy {
                                id: fxEnableProxy
                                group: unitGroup
                                key: assignKey
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "FX" + modelData
                                color: fxOn ? "#f3e5f5" : "#90a4ae"
                                font.bold: true
                                font.pixelSize: 8
                            }

                            MouseArea {
                                id: fxMouse
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl(unitGroup, assignKey);
                                        return;
                                    }
                                    const next = fxOn ? 0 : 1;
                                    fxEnableProxy.value = next;
                                    if (root.isRemoteSlave) {
                                        Mixxx.DualDeck.sendDeckCommand("fx_assign_" + modelData, next);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
