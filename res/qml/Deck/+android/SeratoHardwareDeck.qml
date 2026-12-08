import ".." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import QtQuick.Window
import "../Theme"
import "." as DeckComponent

Item {
    id: root

    required property var currentTrack
    required property string group
    property int padMode: 0 // 0: Hotcue, 1: Stems, 2: Saved Loops, 3: Beatgrid
    readonly property bool mirrored: root.group === "[Channel2]" || root.group === "[Channel4]"
    readonly property color deckAccent: {
        switch (root.group) {
        case "[Channel1]": return "#00b0ff";
        case "[Channel2]": return "#ff6d00";
        case "[Channel3]": return "#00e676";
        case "[Channel4]": return "#e040fb";
        default: return Theme.accentColor;
        }
    }

    property var loopWindowSizes: [2, 4, 8, 16]
    property int loopWindowOffset: 0 // shifts [0.25..32]
    readonly property var allBeatSizes: [0.0625, 0.125, 0.25, 0.5, 1, 2, 4, 8, 16, 32, 64]
    property int loopPageStart: 5 // index of 2 in allBeatSizes -> [2, 4, 8, 16]
    property int jumpPageStart: 5 // index of 2 in allBeatSizes -> [2, 4, 8, 16]

    function formatBeatLabel(val) {
        if (val === 0.0625) return "1/16";
        if (val === 0.125) return "1/8";
        if (val === 0.25) return "1/4";
        if (val === 0.5) return "1/2";
        return String(val);
    }

    function nextPitchRange() {
        const modes = [0.04, 0.06, 0.08, 0.10, 0.16, 0.24, 0.50, 1.0];
        let idx = 0;
        let best = Math.abs(rateRangeControl.value - modes[0]);
        for (let i = 1; i < modes.length; ++i) {
            const d = Math.abs(rateRangeControl.value - modes[i]);
            if (d < best) { best = d; idx = i; }
        }
        rateRangeControl.value = modes[(idx + 1) % modes.length];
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
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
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

    Skin.VinylDeckState { id: vinyl; group: root.group }

    Rectangle {
        anchors.fill: parent
        color: "#0b0d11"
        border.color: "#1e232e"
        border.width: 1
        radius: 4
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 4

        // ================= TOP: WAVEFORM OVERVIEW + TRACK INFO OVERLAY =================
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            color: "#12151c"
            radius: 4
            border.color: trackLoadedControl.value > 0 ? root.deckAccent : "#262b36"
            border.width: 1
            clip: true

            Skin.WaveformOverview {
                anchors.fill: parent
                group: root.group
            }

            // Subtle dark gradient scrim for readability over waveform
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 22
                color: "#aa0c0e13"
            }

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 2
                height: 20
                spacing: 4

                Rectangle {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    radius: 3
                    color: root.deckAccent

                    Text {
                        anchors.centerIn: parent
                        text: root.group.replace("[Channel", "").replace("]", "")
                        color: "#ffffff"
                        font.bold: true
                        font.pixelSize: 10
                    }
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.bold: true
                    font.pixelSize: 10
                    color: "#ffffff"
                    text: {
                        if (trackLoadedControl.value <= 0 || !root.currentTrack) {
                            return qsTr("Sin pista - Pulsa LOAD");
                        }
                        const artist = root.currentTrack.artist || "";
                        const title = root.currentTrack.title || qsTr("Pista cargada");
                        return artist.length > 0 ? (artist + " - " + title) : title;
                    }
                }

                Rectangle {
                    Layout.preferredWidth: dvsLabel.implicitWidth + 8
                    Layout.preferredHeight: 18
                    radius: 3
                    color: vinyl.on ? Qt.darker(vinyl.statusColor, 1.5) : "#1a1e24"
                    border.color: vinyl.on ? "#ffffff" : (vinyl.routed ? "#00e5ff" : "#323946")
                    border.width: 1

                    Text {
                        id: dvsLabel
                        anchors.centerIn: parent
                        text: vinyl.on ? "DVS " + vinyl.modeName : "DVS"
                        font.bold: true
                        font.pixelSize: 8
                        color: vinyl.on ? "#ffffff" : (vinyl.routed ? "#80deea" : "#78909c")
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: vinyl.toggle()
                        onPressAndHold: vinyl.nextMode()
                    }
                }

                Skin.Button {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 18
                    activeColor: root.deckAccent
                    backgroundColor: Qt.darker(root.deckAccent, 1.8)
                    normalColor: "#ffffff"
                    font.bold: true
                    font.pixelSize: 9
                    text: "LOAD"
                    onClicked: {
                        if (Window.window && Window.window.skinItem && typeof Window.window.skinItem.openQuickLoad === "function") {
                            Window.window.skinItem.openQuickLoad(root.group);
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
            LayoutMirroring.childrenInherit: true
            spacing: 4

            // 1. OUTER MODE SELECTOR (HOTCUE | STEM | SAVED LOOPS | GRID)
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: 32
                spacing: 3

                Repeater {
                    model: [
                        { label: "CUE", mode: 0, color: "#00b0ff" },
                        { label: "STM", mode: 1, color: "#ab47bc" },
                        { label: "LOP", mode: 2, color: "#26a69a" },
                        { label: "GRD", mode: 3, color: "#ffa726" }
                    ]

                    Skin.Button {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        activeColor: modelData.color
                        backgroundColor: root.padMode === modelData.mode ? modelData.color : "#171a21"
                        normalColor: root.padMode === modelData.mode ? "#0b0d11" : "#90a4ae"
                        font.bold: true
                        font.pixelSize: 8
                        text: modelData.label
                        onClicked: root.padMode = modelData.mode
                    }
                }
            }

            // 2. 4x2 PADS BANK (HOTCUE / STEMS / SAVED LOOPS / BEATGRID)
            Item {
                Layout.fillHeight: true
                Layout.fillWidth: true
                LayoutMirroring.enabled: false

                // MODE 0: HOTCUES 1-8
                GridLayout {
                    anchors.fill: parent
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
                                activate: padMouse.pressedButtons === Qt.LeftButton && !padPopup.opened
                                group: root.group
                                hotcueNumber: index + 1
                                onIsSetChanged: { if (!isSet) padPopup.close(); }
                            }
                            Skin.HotcuePopup { id: padPopup; hotcue: hotcue }

                            Rectangle {
                                anchors.fill: parent
                                radius: 3
                                color: hotcue.isSet ? hotcue.color : (padMouse.pressed ? "#323846" : "#181c24")
                                border.color: hotcue.isSet ? "#ffffff" : "#2c3340"
                                border.width: 1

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
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton && hotcue.isSet) padPopup.open();
                                    }
                                    onPressAndHold: { if (hotcue.isSet) padPopup.open(); }
                                }
                            }
                        }
                    }
                }

                // MODE 1: STEMS (4 CHANNELS)
                GridLayout {
                    anchors.fill: parent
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
                                enabled: stemCountControl.value >= modelData.idx
                                onClicked: stemMute.value = stemMute.value > 0 ? 0 : 1
                            }
                        }
                    }
                }

                // MODE 2: SAVED LOOPS (hotcue_9..16)
                GridLayout {
                    anchors.fill: parent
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

                // MODE 3: BEATGRID QUICK EDIT (MOVER / ESTIRAR / PUNTO FIJO / LOCK)
                GridLayout {
                    anchors.fill: parent
                    visible: root.padMode === 3
                    columns: 2
                    rows: 2
                    columnSpacing: 4
                    rowSpacing: 4

                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        backgroundColor: "#1b2029"
                        normalColor: "#ffffff"
                        font.bold: true
                        font.pixelSize: 9
                        text: qsTr("< MOVER")
                        onClicked: beatsEarlierControl.trigger()
                    }
                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        backgroundColor: "#1b2029"
                        normalColor: "#ffffff"
                        font.bold: true
                        font.pixelSize: 9
                        text: qsTr("MOVER >")
                        onClicked: beatsLaterControl.trigger()
                    }
                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        backgroundColor: "#263238"
                        normalColor: "#ffcc80"
                        font.bold: true
                        font.pixelSize: 9
                        text: qsTr("FIJAR AQUI")
                        onClicked: beatsCurPosControl.trigger()
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 2

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            backgroundColor: "#1b2029"
                            normalColor: "#80deea"
                            font.bold: true
                            font.pixelSize: 9
                            text: "-"
                            onClicked: beatsSlowerControl.trigger()
                        }
                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            backgroundColor: "#1b2029"
                            normalColor: "#80deea"
                            font.bold: true
                            font.pixelSize: 9
                            text: "+"
                            onClicked: beatsFasterControl.trigger()
                        }
                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            backgroundColor: beatsLockControl.value > 0 ? "#e65100" : "#1b2029"
                            normalColor: "#ffffff"
                            font.bold: true
                            font.pixelSize: 8
                            text: "LCK"
                            onClicked: beatsLockControl.value = beatsLockControl.value > 0 ? 0 : 1
                        }
                    }
                }
            }

            // 3. MIDDLE COLUMN: CUE / PLAY + AUTO-LOOP (2/4/8/16) + BEATJUMP (2/4/8/16 + ARROWS)
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: Math.min(176, Math.max(122, root.width * 0.34))
                LayoutMirroring.enabled: false
                spacing: 3

                // CUE & PLAY
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 3

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 3
                        color: cueMouse.pressed ? "#ef6c00" : "#1b2029"
                        border.color: "#ff9800"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "|<"
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: cueMouse
                            anchors.fill: parent
                            onPressed: cueControl.value = 1
                            onReleased: cueControl.value = 0
                            onCanceled: cueControl.value = 0
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 3
                        color: playControl.value > 0 ? "#2e7d32" : "#1b2029"
                        border.color: playControl.value > 0 ? "#69f0ae" : "#455a64"
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: ">"
                            color: "#ffffff"
                            font.bold: true
                            font.pixelSize: 14
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: playControl.value = playControl.value > 0 ? 0 : 1
                        }
                    }
                }

                // AUTO LOOP: < 2 4 8 16 >
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    spacing: 2

                    Skin.Button {
                        Layout.preferredWidth: 20
                        Layout.fillHeight: true
                        backgroundColor: "#14171f"
                        normalColor: "#b0bec5"
                        font.bold: true
                        font.pixelSize: 9
                        text: "<"
                        onClicked: { if (root.loopPageStart > 0) root.loopPageStart--; }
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

                    Skin.Button {
                        Layout.preferredWidth: 20
                        Layout.fillHeight: true
                        backgroundColor: "#14171f"
                        normalColor: "#b0bec5"
                        font.bold: true
                        font.pixelSize: 9
                        text: ">"
                        onClicked: { if (root.loopPageStart + 4 < root.allBeatSizes.length) root.loopPageStart++; }
                    }
                }

                // BEATJUMP: < 2 4 8 16 >
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    spacing: 2

                    Skin.Button {
                        Layout.preferredWidth: 20
                        Layout.fillHeight: true
                        backgroundColor: "#14171f"
                        normalColor: "#b0bec5"
                        font.bold: true
                        font.pixelSize: 9
                        text: "<"
                        onClicked: { if (root.jumpPageStart > 0) root.jumpPageStart--; }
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
                                onClicked: beatjumpSizeControl.value = beatVal
                            }
                        }
                    }

                    Skin.Button {
                        Layout.preferredWidth: 20
                        Layout.fillHeight: true
                        backgroundColor: "#14171f"
                        normalColor: "#b0bec5"
                        font.bold: true
                        font.pixelSize: 9
                        text: ">"
                        onClicked: { if (root.jumpPageStart + 4 < root.allBeatSizes.length) root.jumpPageStart++; }
                    }
                }

                // BEATJUMP ARROWS: BACK | FORWARD
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    spacing: 3

                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        backgroundColor: "#171a21"
                        normalColor: "#cfd8dc"
                        font.bold: true
                        font.pixelSize: 10
                        text: "<< JUMP"
                        onClicked: beatjumpBackwardControl.trigger()
                    }
                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        backgroundColor: "#171a21"
                        normalColor: "#cfd8dc"
                        font.bold: true
                        font.pixelSize: 10
                        text: "JUMP >>"
                        onClicked: beatjumpForwardControl.trigger()
                    }
                }
            }

            // 4. INNER PLATTER / RELOJ DE GIRO (BPM, PITCH %, RANGO, TIEMPOS, SYNC, EJECT)
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: Math.min(138, Math.max(96, root.height - 54))
                LayoutMirroring.enabled: false
                spacing: 2

                // SYNC / KEYLOCK ROW
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    spacing: 2

                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        activeColor: "#00b0ff"
                        backgroundColor: syncEnabledControl.value > 0 ? "#006999" : "#171a21"
                        normalColor: syncEnabledControl.value > 0 ? "#ffffff" : "#90a4ae"
                        font.bold: true
                        font.pixelSize: 8
                        text: syncEnabledControl.value > 0 ? "SYNC ON" : "SYNC OFF"
                        onClicked: syncEnabledControl.value = syncEnabledControl.value > 0 ? 0 : 1
                    }

                    Skin.Button {
                        Layout.preferredWidth: 32
                        Layout.fillHeight: true
                        activeColor: "#ffb300"
                        backgroundColor: keylockControl.value > 0 ? "#6d4c00" : "#171a21"
                        normalColor: keylockControl.value > 0 ? "#ffe082" : "#90a4ae"
                        font.bold: true
                        font.pixelSize: 8
                        text: "KEY"
                        onClicked: keylockControl.value = keylockControl.value > 0 ? 0 : 1
                    }
                }

                // CIRCULAR PLATTER WITH READOUTS INSIDE
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        id: platterCircle
                        anchors.centerIn: parent
                        readonly property real side: Math.max(76, Math.min(parent.width, parent.height) - 2)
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

                                Rectangle {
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

                        // INNER DATA HUB (BPM, PITCH %, RANGE, ELAPSED, REMAINING)
                        Rectangle {
                            anchors.centerIn: parent
                            width: platterCircle.width * 0.72
                            height: platterCircle.height * 0.72
                            radius: width / 2
                            color: "#cc0e1016"
                            border.color: "#262c38"
                            border.width: 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                spacing: 0

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: trackLoadedControl.value > 0 ? bpmControl.value.toFixed(1) : "--.-"
                                    color: "#ffffff"
                                    font.bold: true
                                    font.pixelSize: Math.max(11, platterCircle.width * 0.13)
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 4

                                    Text {
                                        readonly property double pct: rateControl.value * rateRangeControl.value * 100
                                        text: (pct >= 0 ? "+" : "") + pct.toFixed(1) + "%"
                                        color: "#80deea"
                                        font.bold: true
                                        font.pixelSize: 8
                                    }
                                    Text {
                                        text: "±" + Math.round(rateRangeControl.value * 100) + "%"
                                        color: "#ffcc80"
                                        font.bold: true
                                        font.pixelSize: 8
                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            onClicked: root.nextPitchRange()
                                        }
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    readonly property double elapsedSec: durationControl.value * playPositionControl.value
                                    text: trackLoadedControl.value > 0
                                          ? Mixxx.DurationFormatter.format(Math.max(0, elapsedSec), DeckComponent.TrackTime.Mode.Traditional)
                                          : "00:00"
                                    color: "#cfd8dc"
                                    font.pixelSize: 8
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    readonly property double remSec: durationControl.value * (1 - playPositionControl.value)
                                    text: trackLoadedControl.value > 0
                                          ? "-" + Mixxx.DurationFormatter.format(Math.max(0, remSec), DeckComponent.TrackTime.Mode.Traditional)
                                          : "-00:00"
                                    color: "#ff8a65"
                                    font.bold: true
                                    font.pixelSize: 8
                                }
                            }
                        }

                        // SMALL EJECT BUTTON AT BOTTOM-OUTER CORNER
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            width: 20
                            height: 20
                            radius: 10
                            color: "#1c2029"
                            border.color: "#455a64"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "^"
                                color: "#cfd8dc"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: ejectControl.trigger()
                            }
                        }
                    }
                }
            }
        }
    }
}
