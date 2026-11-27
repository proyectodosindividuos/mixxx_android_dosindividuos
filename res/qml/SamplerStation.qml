import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "." as Skin

Rectangle {
    id: root

    signal closeRequested

    property int bank: 0 // 0 = Samplers 1-8, 1 = Samplers 9-16

    color: "#0d1117"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                color: "#ffffff"
                font.bold: true
                font.pixelSize: 16
                text: qsTr("🎛 Sampler Station (1–16)")
            }

            Button {
                checkable: true
                checked: root.bank === 0
                text: qsTr("Bank A (1–8)")
                onClicked: root.bank = 0
            }

            Button {
                checkable: true
                checked: root.bank === 1
                text: qsTr("Bank B (9–16)")
                onClicked: root.bank = 1
            }

            Item {
                Layout.fillWidth: true
            }

            Text {
                color: "#90a4ae"
                font.pixelSize: 11
                text: qsTr("Select a track in LIB and tap LOAD, or trigger from any DJ/MIDI pad")
            }

            Button {
                text: qsTr("Close")
                onClicked: root.closeRequested()
            }
        }

        GridLayout {
            Layout.fillHeight: true
            Layout.fillWidth: true
            columnSpacing: 8
            columns: 4
            rowSpacing: 8

            Repeater {
                model: 8

                Rectangle {
                    id: padCard

                    required property int index
                    readonly property int samplerNum: root.bank * 8 + index + 1
                    readonly property string group: "[Sampler" + samplerNum + "]"

                    Mixxx.ControlProxy {
                        id: playControl
                        group: padCard.group
                        key: "play"
                    }
                    Mixxx.ControlProxy {
                        id: cuePlayControl
                        group: padCard.group
                        key: "cue_gotoandplay"
                    }
                    Mixxx.ControlProxy {
                        id: stopControl
                        group: padCard.group
                        key: "stop"
                    }
                    Mixxx.ControlProxy {
                        id: repeatControl
                        group: padCard.group
                        key: "repeat"
                    }
                    Mixxx.ControlProxy {
                        id: loadControl
                        group: padCard.group
                        key: "LoadSelectedTrack"
                    }
                    Mixxx.ControlProxy {
                        id: ejectControl
                        group: padCard.group
                        key: "eject"
                    }
                    Mixxx.ControlProxy {
                        id: volControl
                        group: padCard.group
                        key: "volume"
                    }
                    Mixxx.ControlProxy {
                        id: trackLoadedControl
                        group: padCard.group
                        key: "track_loaded"
                    }
                    Mixxx.ControlProxy {
                        id: vuControl
                        group: padCard.group
                        key: "vu_meter"
                    }

                    readonly property bool isPlaying: playControl.value > 0
                    readonly property bool isLoaded: trackLoadedControl.value > 0

                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    border.color: isPlaying ? "#00e676" : (isLoaded ? "#3b4659" : "#1f2633")
                    border.width: isPlaying ? 2 : 1
                    color: isPlaying ? "#132a20" : "#161b24"
                    radius: 8

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                color: "#00e5ff"
                                font.bold: true
                                font.pixelSize: 13
                                text: "S" + padCard.samplerNum
                            }

                            Text {
                                Layout.fillWidth: true
                                color: padCard.isLoaded ? "#eceff1" : "#607d8b"
                                elide: Text.ElideRight
                                font.pixelSize: 11
                                text: padCard.isLoaded ? qsTr("Sample Loaded") : qsTr("Empty")
                            }

                            // Simple VU bar
                            Rectangle {
                                color: "#0b0e14"
                                height: 10
                                radius: 3
                                width: 34

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    color: vuControl.value > 0.85 ? "#ff5252" : "#00e676"
                                    radius: 3
                                    width: Math.max(0, Math.min(1, vuControl.value)) * parent.width
                                }
                            }
                        }

                        // Big Play/Cue Trigger Pad
                        Rectangle {
                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            color: padMouse.pressed ? "#00b0ff" : (padCard.isPlaying ? "#00c853" : (padCard.isLoaded ? "#263238" : "#1c222d"))
                            radius: 6

                            Text {
                                anchors.centerIn: parent
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: 14
                                text: padCard.isPlaying ? qsTr("PLAYING") : qsTr("TRIGGER")
                            }

                            MouseArea {
                                id: padMouse
                                anchors.fill: parent
                                onPressed: cuePlayControl.value = 1
                                onReleased: cuePlayControl.value = 0
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Button {
                                Layout.fillWidth: true
                                implicitHeight: 28
                                text: qsTr("STOP")
                                onClicked: {
                                    stopControl.value = 1;
                                    stopControl.value = 0;
                                }
                            }

                            Button {
                                Layout.fillWidth: true
                                checkable: true
                                checked: repeatControl.value > 0
                                implicitHeight: 28
                                text: qsTr("LOOP")
                                onClicked: repeatControl.value = checked ? 1 : 0
                            }

                            Button {
                                Layout.fillWidth: true
                                implicitHeight: 28
                                text: padCard.isLoaded ? qsTr("EJECT") : qsTr("LOAD")
                                onClicked: {
                                    if (padCard.isLoaded) {
                                        ejectControl.value = 1;
                                        ejectControl.value = 0;
                                    } else {
                                        loadControl.value = 1;
                                        loadControl.value = 0;
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                color: "#90a4ae"
                                font.pixelSize: 10
                                text: qsTr("VOL")
                            }

                            Slider {
                                Layout.fillWidth: true
                                from: 0.0
                                implicitHeight: 24
                                to: 1.0
                                value: volControl.value
                                onMoved: volControl.value = value
                            }
                        }
                    }
                }
            }
        }
    }
}
