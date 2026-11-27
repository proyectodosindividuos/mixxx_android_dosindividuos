import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx

Rectangle {
    id: root

    signal closeRequested

    color: "#0d1117"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                color: "#ffffff"
                font.bold: true
                font.pixelSize: 16
                text: qsTr("💡 DMX Light Rack (uDMX + QLC+)")
            }

            Rectangle {
                color: Mixxx.Dmx.connected ? "#133a24" : "#3a1b1b"
                height: 28
                radius: 6
                width: statusLbl.implicitWidth + 16

                Text {
                    id: statusLbl
                    anchors.centerIn: parent
                    color: Mixxx.Dmx.connected ? "#69f0ae" : "#ff8a80"
                    font.bold: true
                    font.pixelSize: 11
                    text: Mixxx.Dmx.connected ? ("✓ " + Mixxx.Dmx.deviceName) : qsTr("uDMX Disconnected")
                }
            }

            Button {
                text: Mixxx.Dmx.connected ? qsTr("Disconnect") : qsTr("Connect uDMX")
                onClicked: {
                    if (Mixxx.Dmx.connected) {
                        Mixxx.Dmx.disconnectUdmx();
                    } else {
                        Mixxx.Dmx.connectUdmx();
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Button {
                text: qsTr("Close")
                onClicked: root.closeRequested()
            }
        }

        // QLC+ (.qxw) project loader row
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            border.color: "#232a35"
            color: "#141921"
            radius: 6

            RowLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 8

                Text {
                    color: "#90a4ae"
                    font.pixelSize: 12
                    text: qsTr("QLC+ (.qxw):")
                }

                ComboBox {
                    id: qxwCombo
                    Layout.fillWidth: true
                    model: Mixxx.Dmx.availableProjects
                    onActivated: index => {
                        if (index >= 0 && index < model.length) {
                            Mixxx.Dmx.loadProject(model[index]);
                        }
                    }
                }

                Button {
                    text: qsTr("Load")
                    enabled: qxwCombo.currentIndex >= 0
                    onClicked: Mixxx.Dmx.loadProject(qxwCombo.currentText)
                }

                Button {
                    text: qsTr("Scan")
                    onClicked: Mixxx.Dmx.refreshProjects()
                }

                Button {
                    text: qsTr("📋 Copy /lights path")
                    onClicked: Mixxx.Dmx.copyLightsPathToClipboard()
                }
            }
        }

        // Master DMX controls
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Button {
                checkable: true
                checked: Mixxx.Dmx.blackout
                text: qsTr("BLACKOUT")
                onClicked: Mixxx.Dmx.blackout = checked
            }

            Button {
                checkable: true
                checked: Mixxx.Dmx.strobe
                text: qsTr("STROBE")
                onClicked: Mixxx.Dmx.strobe = checked
            }

            Button {
                checkable: true
                checked: Mixxx.Dmx.autoBpm
                text: qsTr("SYNC BPM")
                onClicked: Mixxx.Dmx.autoBpm = checked
            }

            Text {
                color: "#cfd8dc"
                font.pixelSize: 12
                text: qsTr("Dimmer: %1%").arg(Math.round(Mixxx.Dmx.masterDimmer * 100))
            }

            Slider {
                Layout.fillWidth: true
                from: 0.0
                to: 1.0
                value: Mixxx.Dmx.masterDimmer
                onMoved: Mixxx.Dmx.masterDimmer = value
            }
        }

        // Scenes & Chasers Grid
        ScrollView {
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true

            GridLayout {
                columns: 4
                columnSpacing: 8
                rowSpacing: 8
                width: parent.width

                Repeater {
                    model: Mixxx.Dmx.scenes

                    Rectangle {
                        required property var modelData
                        readonly property bool active: Mixxx.Dmx.activeSceneIndex === modelData.index

                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        border.color: active ? "#00e5ff" : "#263238"
                        border.width: active ? 2 : 1
                        color: active ? "#122b38" : "#161b24"
                        radius: 8

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2
                            width: parent.width - 12

                            Text {
                                Layout.fillWidth: true
                                color: "#ffffff"
                                elide: Text.ElideRight
                                font.bold: true
                                font.pixelSize: 13
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData.name
                            }

                            Text {
                                Layout.fillWidth: true
                                color: modelData.isChaser ? "#ffd740" : "#90a4ae"
                                font.pixelSize: 10
                                horizontalAlignment: Text.AlignHCenter
                                text: (modelData.isChaser ? "CHASER" : "SCENE") + (modelData.index < 16 ? ("  •  MIDI #" + (modelData.index + 1)) : "")
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Mixxx.Dmx.triggerScene(modelData.index)
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            color: "#78909c"
            elide: Text.ElideRight
            font.pixelSize: 11
            text: Mixxx.Dmx.statusText || qsTr("Put your QLC+ .qxw files in: %1").arg(Mixxx.Dmx.lightsDirectory)
        }
    }
}
