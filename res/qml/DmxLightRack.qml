import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "." as Skin

Rectangle {
    id: root

    signal closeRequested

    property string activeCategory: "all" // all, color, laser, motion, party

    readonly property var filteredScenes: {
        const all = Mixxx.Dmx.scenes || [];
        if (root.activeCategory === "all") {
            return all;
        }
        return all.filter(s => s.category === root.activeCategory);
    }

    color: "#0b0e14"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // 1. Header Bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                color: "#ffffff"
                font.bold: true
                font.pixelSize: 16
                text: qsTr("💡 Consola DMX — %1").arg(Mixxx.Dmx.currentProjectName)
            }

            Rectangle {
                color: Mixxx.Dmx.connected ? "#103522" : "#381818"
                border.color: Mixxx.Dmx.connected ? "#00e676" : "#ff5252"
                border.width: 1
                height: 28
                radius: 6
                width: statusLbl.implicitWidth + 18

                Text {
                    id: statusLbl
                    anchors.centerIn: parent
                    color: Mixxx.Dmx.connected ? "#69f0ae" : "#ff8a80"
                    font.bold: true
                    font.pixelSize: 12
                    text: Mixxx.Dmx.connected ? ("● " + Mixxx.Dmx.deviceName) : qsTr("○ uDMX Desconectado")
                }
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 118
                activeColor: "#00e5ff"
                backgroundColor: Mixxx.Dmx.connected ? "#162430" : "#0d3340"
                normalColor: "#ffffff"
                text: Mixxx.Dmx.connected ? qsTr("Desconectar") : qsTr("Conectar uDMX")
                font.bold: true
                font.pixelSize: 11
                onClicked: {
                    if (Mixxx.Dmx.connected) {
                        Mixxx.Dmx.disconnectUdmx();
                    } else {
                        Mixxx.Dmx.connectUdmx();
                    }
                }
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 130
                activeColor: "#b388ff"
                backgroundColor: Mixxx.Dmx.currentProjectName === "custom_scenes.json" ? "#2a1b4e" : "#1c222e"
                normalColor: "#ffffff"
                text: Mixxx.Dmx.currentProjectName === "custom_scenes.json" ? qsTr("Cargar show.qxw") : qsTr("custom_scenes.json")
                font.bold: true
                font.pixelSize: 10
                onClicked: {
                    if (Mixxx.Dmx.currentProjectName === "custom_scenes.json") {
                        Mixxx.Dmx.loadProject(Mixxx.Dmx.lightsDirectory + "/show_luces.qxw");
                    } else {
                        Mixxx.Dmx.loadCustomScenesJson();
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 74
                activeColor: "#ff4081"
                backgroundColor: "#222733"
                normalColor: "#ffffff"
                text: qsTr("Cerrar")
                font.bold: true
                font.pixelSize: 11
                onClicked: root.closeRequested()
            }
        }

        // 2. Live Fixture Monitor + Master Controls
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 74
            border.color: "#222a38"
            border.width: 1
            color: "#121722"
            radius: 8

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                // Live RGBW Fixture Orb
                Rectangle {
                    border.color: "#455a64"
                    border.width: 2
                    color: Mixxx.Dmx.blackout ? "#000000" : Mixxx.Dmx.liveColor
                    height: 48
                    radius: 24
                    width: 48

                    Text {
                        anchors.centerIn: parent
                        color: "#ffffff"
                        font.bold: true
                        font.pixelSize: 9
                        text: Mixxx.Dmx.blackout ? "OFF" : "RGBW"
                        style: Text.Outline
                        styleColor: "#000000"
                    }
                }

                // Live Laser & Pan Status
                ColumnLayout {
                    spacing: 4

                    RowLayout {
                        spacing: 6

                        Rectangle {
                            color: Mixxx.Dmx.liveLaserRed && !Mixxx.Dmx.blackout ? "#ff1744" : "#261418"
                            height: 18
                            radius: 4
                            width: 56

                            Text {
                                anchors.centerIn: parent
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: 10
                                text: "LASER R"
                            }
                        }

                        Rectangle {
                            color: Mixxx.Dmx.liveLaserGreen && !Mixxx.Dmx.blackout ? "#00e676" : "#12261b"
                            height: 18
                            radius: 4
                            width: 56

                            Text {
                                anchors.centerIn: parent
                                color: Mixxx.Dmx.liveLaserGreen && !Mixxx.Dmx.blackout ? "#000000" : "#90a4ae"
                                font.bold: true
                                font.pixelSize: 10
                                text: "LASER G"
                            }
                        }
                    }

                    // Pan Gauge
                    RowLayout {
                        spacing: 6

                        Text {
                            color: "#90a4ae"
                            font.pixelSize: 10
                            text: "PAN"
                        }

                        Rectangle {
                            color: "#090c10"
                            height: 8
                            radius: 4
                            width: 90

                            Rectangle {
                                color: "#40c4ff"
                                height: 8
                                radius: 4
                                width: 12
                                x: Math.max(0, Math.min(parent.width - width, (Mixxx.Dmx.livePan / 255.0) * (parent.width - width)))
                            }
                        }
                    }
                }

                // Master Action Buttons
                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 96
                    activeColor: "#ff1744"
                    backgroundColor: Mixxx.Dmx.blackout ? "#b71c1c" : "#24191c"
                    normalColor: "#ffffff"
                    checkable: true
                    checked: Mixxx.Dmx.blackout
                    text: "BLACKOUT"
                    font.bold: true
                    font.pixelSize: 11
                    onClicked: Mixxx.Dmx.blackout = checked
                }

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 84
                    activeColor: "#ffea00"
                    backgroundColor: Mixxx.Dmx.strobe ? "#f57f17" : "#242218"
                    normalColor: "#ffffff"
                    checkable: true
                    checked: Mixxx.Dmx.strobe
                    text: "STROBE"
                    font.bold: true
                    font.pixelSize: 11
                    onClicked: Mixxx.Dmx.strobe = checked
                }

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 88
                    activeColor: "#00e5ff"
                    backgroundColor: Mixxx.Dmx.autoBpm ? "#006064" : "#182228"
                    normalColor: "#ffffff"
                    checkable: true
                    checked: Mixxx.Dmx.autoBpm
                    text: "SYNC BPM"
                    font.bold: true
                    font.pixelSize: 11
                    onClicked: Mixxx.Dmx.autoBpm = checked
                }

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 74
                    activeColor: "#ffffff"
                    backgroundColor: "#2e3b4e"
                    normalColor: "#ffffff"
                    text: "TEST\nFULL"
                    font.bold: true
                    font.pixelSize: 10
                    onClicked: {
                        Mixxx.Dmx.blackout = false;
                        Mixxx.Dmx.setManualChannel(1, 128);
                        Mixxx.Dmx.setManualChannel(3, 128);
                        Mixxx.Dmx.setManualChannel(5, 128);
                        Mixxx.Dmx.setManualChannel(6, 255);
                        Mixxx.Dmx.setManualChannel(7, 255);
                        Mixxx.Dmx.setManualChannel(8, 255);
                        Mixxx.Dmx.setManualChannel(9, 255);
                        Mixxx.Dmx.setManualChannel(10, 255);
                        Mixxx.Dmx.setManualChannel(11, 0);
                    }
                }

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 86
                    activeColor: "#e0e0e0"
                    backgroundColor: "#263238"
                    normalColor: "#ffffff"
                    text: "PLATINO\nCH11"
                    font.bold: true
                    font.pixelSize: 10
                    onClicked: Mixxx.Dmx.triggerPlatinum()
                }

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 78
                    activeColor: "#ff4081"
                    backgroundColor: Mixxx.Dmx.tricolorEq ? "#880e4f" : "#221822"
                    normalColor: "#ffffff"
                    checkable: true
                    checked: Mixxx.Dmx.tricolorEq
                    text: "AUTO-EQ"
                    font.bold: true
                    font.pixelSize: 10
                    onClicked: Mixxx.Dmx.tricolorEq = checked
                }

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 76
                    activeColor: "#69f0ae"
                    backgroundColor: Mixxx.Dmx.motorActive ? "#1b5e20" : "#16241b"
                    normalColor: "#ffffff"
                    checkable: true
                    checked: Mixxx.Dmx.motorActive
                    text: "MOTOR\n15Hz"
                    font.bold: true
                    font.pixelSize: 10
                    onClicked: Mixxx.Dmx.motorActive = checked
                }

                // Master Dimmer
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        color: "#cfd8dc"
                        font.bold: true
                        font.pixelSize: 11
                        text: qsTr("MASTER DIMMER: %1%").arg(Math.round(Mixxx.Dmx.masterDimmer * 100))
                    }

                    Slider {
                        Layout.fillWidth: true
                        from: 0.0
                        to: 1.0
                        value: Mixxx.Dmx.masterDimmer
                        onMoved: Mixxx.Dmx.masterDimmer = value
                    }
                }
            }
        }

        // 3. Category Tabs
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { id: "all", label: qsTr("Todos") },
                    { id: "color", label: qsTr("🎨 Colores") },
                    { id: "laser", label: qsTr("⚡ Láser") },
                    { id: "motion", label: qsTr("🔄 Pan / Tambores") },
                    { id: "party", label: qsTr("🎉 Shows / Party") }
                ]

                Skin.Button {
                    required property var modelData
                    readonly property bool isCurrent: root.activeCategory === modelData.id

                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    activeColor: "#00e5ff"
                    backgroundColor: isCurrent ? "#103545" : "#181e29"
                    normalColor: isCurrent ? "#80d8ff" : "#b0bec5"
                    text: modelData.label
                    font.bold: isCurrent
                    font.pixelSize: 12
                    onClicked: root.activeCategory = modelData.id
                }
            }
        }

        // 4. Crisp Visual Scene / Chaser Pad Grid
        ScrollView {
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true
            contentWidth: availableWidth

            GridLayout {
                columns: 4
                columnSpacing: 8
                rowSpacing: 8
                width: parent.width

                Repeater {
                    model: root.filteredScenes

                    Rectangle {
                        required property var modelData
                        readonly property bool isActive: Mixxx.Dmx.activeSceneIndex === modelData.index
                        readonly property string accent: modelData.accent || "#00e5ff"

                        Layout.fillWidth: true
                        Layout.preferredHeight: 62
                        border.color: isActive ? accent : "#232c3b"
                        border.width: isActive ? 2 : 1
                        color: isActive ? "#192636" : "#141923"
                        radius: 8

                        // Left color accent bar
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.margins: 4
                            anchors.top: parent.top
                            color: accent
                            radius: 3
                            width: 6
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 8
                            anchors.topMargin: 6
                            anchors.bottomMargin: 6
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                color: "#ffffff"
                                elide: Text.ElideRight
                                font.bold: true
                                font.pixelSize: 13
                                text: modelData.name
                            }

                            Text {
                                Layout.fillWidth: true
                                color: modelData.isChaser ? "#ffd740" : "#90a4ae"
                                font.pixelSize: 10
                                text: (modelData.isChaser ? "CHASER" : "ESCENA") + (modelData.index < 16 ? ("  •  MIDI #" + (modelData.index + 1)) : "")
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
    }
}
