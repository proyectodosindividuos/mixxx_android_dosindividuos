import Mixxx 1.0 as Mixxx
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick 2.12
import ".." as Skin
import "." as DeckComponent
import "../Theme"

Item {
    id: root

    property color buttonColor: trackLoadedControl.value > 0 ? Theme.buttonActiveColor : Theme.buttonDisableColor
    required property string group
    property var deck: null

    Mixxx.ControlProxy {
        id: trackLoadedControl

        group: root.group
        key: "track_loaded"
    }
    RowLayout {
        id: toolbarRow
        anchors.fill: parent
        spacing: 4

        Skin.ControlButton {
            id: reverseButton

            Layout.alignment: Qt.AlignVCenter
            activeColor: Theme.deckActiveColor
            group: root.group
            implicitHeight: 22
            implicitWidth: 22
            key: "reverse"

            contentItem: Shape {
                anchors.fill: parent
                antialiasing: true
                layer.enabled: true
                layer.samples: 4

                ShapePath {
                    fillColor: root.buttonColor
                    startX: 5
                    startY: 11
                    strokeColor: 'transparent'

                    PathLine {
                        x: 20
                        y: 4
                    }
                    PathLine {
                        x: 20
                        y: 18
                    }
                    PathLine {
                        x: 5
                        y: 11
                    }
                }
            }
        }

        // Vinyl control (see Skin.VinylDeckState). Always visible so DJ can toggle DVS & mode directly.
        Skin.VinylDeckState {
            id: vinyl

            group: root.group
        }

        // Manual TrackSense AI Auto-Cue button (tap: scan/rescan beat-locked cues, hold: clear AI cues)
        Rectangle {
            id: aiCueButton

            readonly property var player: Mixxx.PlayerManager.getPlayer(root.group)
            readonly property bool loaded: trackLoadedControl.value > 0
            readonly property bool hasAi: !!(player && player.hasTrackSense)
            readonly property bool scanning: !!(player && player.trackSenseAnalyzing)

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: aiCueTxt.implicitWidth + 10
            Layout.preferredHeight: 22
            radius: 3
            color: scanning ? "#0c4a6e" : (hasAi ? "#103b25" : (aiCueMouse.pressed ? "#1d3a5c" : "#152236"))
            border.color: scanning ? "#38bdf8" : (hasAi ? "#24e07a" : "#38bdf8")
            border.width: 1
            visible: loaded

            Text {
                id: aiCueTxt
                anchors.centerIn: parent
                text: aiCueButton.scanning ? "SCAN.." : (aiCueButton.hasAi ? "AI OK" : "AI CUE")
                font.bold: true
                font.pixelSize: 9
                color: aiCueButton.scanning ? "#7dd3fc" : (aiCueButton.hasAi ? "#6effaf" : "#7dd3fc")
            }
            MouseArea {
                id: aiCueMouse
                anchors.fill: parent
                onClicked: {
                    if (aiCueButton.player && !aiCueButton.scanning) {
                        aiCueButton.player.scanTrackSense(true);
                    }
                }
                onPressAndHold: {
                    if (aiCueButton.player && !aiCueButton.scanning) {
                        aiCueButton.player.clearMagicCues();
                    }
                }
            }
        }

        Row {
            id: vinylControlsRow

            Layout.alignment: Qt.AlignVCenter
            spacing: 3
            visible: true

            Rectangle {
                id: vinylButton

                width: vinylText.implicitWidth + 10
                height: 22
                radius: 3
                color: vinyl.on ? Qt.darker(vinyl.statusColor, 1.5) : "#1a1e24"
                border.color: vinyl.on ? "#ffffff" : (vinyl.routed ? "#00e5ff" : "#2f3745")
                border.width: 1

                Text {
                    id: vinylText

                    anchors.centerIn: parent
                    text: vinyl.on ? "DVS " + vinyl.modeName : (vinyl.routed ? "DVS OFF" : "DVS")
                    font.bold: true
                    font.pixelSize: 9
                    color: vinyl.on ? "#ffffff" : (vinyl.routed ? "#cfd8dc" : "#78909c")
                }
                MouseArea {
                    anchors.fill: parent

                    onClicked: vinyl.toggle()
                    onPressAndHold: vinyl.nextMode()
                }
            }

            Rectangle {
                id: vinylModeButton

                width: vinylModeText.implicitWidth + 8
                height: 22
                radius: 3
                visible: vinyl.on || vinyl.routed
                color: "#141820"
                border.color: "#3a4558"
                border.width: 1

                Text {
                    id: vinylModeText

                    anchors.centerIn: parent
                    text: vinyl.modeName
                    font.bold: true
                    font.pixelSize: 9
                    color: "#00e5ff"
                }
                MouseArea {
                    anchors.fill: parent

                    onClicked: vinyl.nextMode()
                }
            }
        }

        Item {
            Layout.fillWidth: true
        }

        // Direct Beatgrid & Stems quick buttons in wide / single-deck mode
        Row {
            id: wideQuickRow
            Layout.alignment: Qt.AlignVCenter
            spacing: 3
            visible: !padSwitcher.visible && root.width >= 440

            Mixxx.ControlProxy { id: beatsEarlierProxy; group: root.group; key: "beats_translate_earlier" }
            Mixxx.ControlProxy { id: beatsCurPosProxy; group: root.group; key: "beats_translate_curpos" }
            Mixxx.ControlProxy { id: beatsLaterProxy; group: root.group; key: "beats_translate_later" }
            Mixxx.ControlProxy { id: beatsSlowerProxy; group: root.group; key: "beats_adjust_slower" }
            Mixxx.ControlProxy { id: beatsFasterProxy; group: root.group; key: "beats_adjust_faster" }

            Repeater {
                model: [
                    { label: "<", color: "#cfd8dc", border: "#323946", bg: "#1a1e24", key: "beats_translate_earlier", proxy: beatsEarlierProxy },
                    { label: "1", color: "#ffcc80", border: "#ffa726", bg: "#263238", key: "beats_translate_curpos", proxy: beatsCurPosProxy },
                    { label: ">", color: "#cfd8dc", border: "#323946", bg: "#1a1e24", key: "beats_translate_later", proxy: beatsLaterProxy },
                    { label: "-", color: "#80deea", border: "#323946", bg: "#1a1e24", key: "beats_adjust_slower", proxy: beatsSlowerProxy },
                    { label: "+", color: "#80deea", border: "#323946", bg: "#1a1e24", key: "beats_adjust_faster", proxy: beatsFasterProxy }
                ]
                delegate: Rectangle {
                    required property var modelData
                    width: 24
                    height: 22
                    radius: 3
                    color: modelData.bg
                    border.color: modelData.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: modelData.color
                        font.bold: true
                        font.pixelSize: 9
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (Mixxx.ControllerLearning.active) {
                                Mixxx.ControllerLearning.tapUiControl(root.group, modelData.key);
                                return;
                            }
                            if (modelData.proxy) {
                                modelData.proxy.trigger();
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: root.width >= 540 && root.deck !== null
                width: 34
                height: 22
                radius: 3
                color: (root.deck && root.deck.mobilePadView === 0) ? "#1a1e24" : "#1f3a3d"
                border.color: "#26c6da"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "STM"
                    color: "#80deea"
                    font.bold: true
                    font.pixelSize: 8
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.deck) {
                            root.deck.mobilePadView = (root.deck.mobilePadView === 0) ? 1 : 0;
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            visible: wideQuickRow.visible
        }

        Row {
            id: padSwitcher
            Layout.alignment: Qt.AlignVCenter
            spacing: 4
            visible: root.deck ? root.deck.width < 520 : false

            Rectangle {
                id: cueBtn
                width: 44
                height: 22
                radius: 3
                color: (root.deck && root.deck.mobilePadView === 0) ? ((root.group === "[Channel2]") ? "#e65100" : "#1565c0") : "#1a1e24"
                border.color: (root.deck && root.deck.mobilePadView === 0) ? "#ffffff" : "#2f3745"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "PADS"
                    font.bold: true
                    font.pixelSize: 9
                    color: (root.deck && root.deck.mobilePadView === 0) ? "#ffffff" : "#9da5b4"
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.deck) root.deck.mobilePadView = 0;
                    }
                }
            }

            Rectangle {
                id: loopBtn
                width: 50
                height: 22
                radius: 3
                color: (root.deck && root.deck.mobilePadView === 1) ? "#00838f" : "#1a1e24"
                border.color: (root.deck && root.deck.mobilePadView === 1) ? "#ffffff" : "#2f3745"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "IN / OUT"
                    font.bold: true
                    font.pixelSize: 8
                    color: (root.deck && root.deck.mobilePadView === 1) ? "#ffffff" : "#9da5b4"
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.deck) root.deck.mobilePadView = 1;
                    }
                }
            }
        }

        // Opens the beatgrid corrections. Compact next to the pad switcher of
        // narrow decks.
        Skin.Button {
            id: beatgridButton

            readonly property bool compact: padSwitcher.visible

            Layout.alignment: Qt.AlignVCenter
            implicitHeight: 22
            implicitWidth: Math.max(36, implicitContentWidth + leftPadding + rightPadding)
            enabled: trackLoadedControl.value > 0
            text: compact ? qsTr("GRID") : qsTr("Beatgrid")
            visible: root.width > 210

            onClicked: beatgridPopup.open()
        }

        Skin.ControlButton {
            id: ejectButton

            Layout.alignment: Qt.AlignVCenter
            activeColor: Theme.deckActiveColor
            group: root.group
            implicitHeight: 22
            implicitWidth: 22
            key: "eject"

            contentItem: Item {
                anchors.fill: parent

                Shape {
                    antialiasing: true
                    height: 10
                    layer.enabled: true
                    layer.samples: 4
                    width: 15

                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        top: parent.top
                        topMargin: 5
                    }
                    ShapePath {
                        fillColor: root.buttonColor
                        startX: 7.5
                        startY: 0
                        strokeColor: 'transparent'

                        PathLine {
                            x: 15
                            y: 10
                        }
                        PathLine {
                            x: 0
                            y: 10
                        }
                        PathLine {
                            x: 7.5
                            y: 0
                        }
                    }
                }
                Rectangle {
                    color: root.buttonColor
                    height: 2
                    width: 15

                    anchors {
                        bottom: parent.bottom
                        bottomMargin: 3
                        horizontalCenter: parent.horizontalCenter
                    }
                }
            }
        }
    }
    DeckComponent.BeatgridPopup {
        id: beatgridPopup

        group: root.group
    }
}
