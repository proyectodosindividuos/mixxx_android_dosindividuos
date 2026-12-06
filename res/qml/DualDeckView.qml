import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "." as Skin

Rectangle {
    id: root

    signal closeRequested

    color: "#0b0e14"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Header Bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                color: "#ffffff"
                font.bold: true
                font.pixelSize: 16
                text: qsTr("📱 Dual-Deck Network (Puerto 9980)")
            }

            Rectangle {
                color: Mixxx.DualDeck.isMaster ? "#103522" : (Mixxx.DualDeck.isSlave ? "#1a237e" : "#222733")
                border.color: Mixxx.DualDeck.isMaster ? "#00e676" : (Mixxx.DualDeck.isSlave ? "#448aff" : "#546e7a")
                border.width: 1
                height: 26
                radius: 6
                width: roleLbl.implicitWidth + 18

                Text {
                    id: roleLbl
                    anchors.centerIn: parent
                    color: "#ffffff"
                    font.bold: true
                    font.pixelSize: 11
                    text: Mixxx.DualDeck.isMaster
                          ? qsTr("MAESTRO (%1 esclavos)").arg(Mixxx.DualDeck.connectedSlavesCount)
                          : (Mixxx.DualDeck.isSlave
                             ? qsTr("ESCLAVO DECK %1").arg(Mixxx.DualDeck.assignedDeck)
                             : qsTr("STANDALONE"))
                }
            }

            Text {
                Layout.fillWidth: true
                color: "#90a4ae"
                elide: Text.ElideRight
                font.pixelSize: 11
                text: Mixxx.DualDeck.statusText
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

        // Connection / Role Setup Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Master Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 110
                color: "#121722"
                border.color: Mixxx.DualDeck.isMaster ? "#00e676" : "#222a38"
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    Text {
                        color: "#69f0ae"
                        font.bold: true
                        font.pixelSize: 13
                        text: qsTr("🎛️ Teléfono Maestro (Audio + DMX)")
                    }

                    Text {
                        color: "#cfd8dc"
                        font.pixelSize: 11
                        text: qsTr("IP Local: %1:9980  |  Esclavos: %2 / 4")
                              .arg(Mixxx.DualDeck.localAddress)
                              .arg(Mixxx.DualDeck.connectedSlavesCount)
                    }

                    Skin.Button {
                        Layout.preferredHeight: 34
                        Layout.fillWidth: true
                        activeColor: "#00e676"
                        backgroundColor: Mixxx.DualDeck.isMaster ? "#b71c1c" : "#103522"
                        normalColor: "#ffffff"
                        text: Mixxx.DualDeck.isMaster ? qsTr("Detener Servidor Maestro") : qsTr("Iniciar como Maestro")
                        font.bold: true
                        font.pixelSize: 11
                        onClicked: {
                            if (Mixxx.DualDeck.isMaster) {
                                Mixxx.DualDeck.stopDualDeck();
                            } else {
                                Mixxx.DualDeck.startMaster();
                            }
                        }
                    }
                }
            }

            // Slave Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 110
                color: "#121722"
                border.color: Mixxx.DualDeck.isSlave ? "#448aff" : "#222a38"
                border.width: 1
                radius: 8

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    Text {
                        color: "#82b1ff"
                        font.bold: true
                        font.pixelSize: 13
                        text: qsTr("📱 Teléfono Esclavo (Kiosk Deck, Sin DMX)")
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        TextField {
                            id: masterIpField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            text: Mixxx.DualDeck.masterHost
                            placeholderText: "192.168.x.x"
                            color: "#ffffff"
                            font.pixelSize: 12
                            background: Rectangle {
                                color: "#0b0e14"
                                border.color: "#37474f"
                                radius: 4
                            }
                        }

                        Repeater {
                            model: [1, 2, 3, 4]
                            Skin.Button {
                                required property int modelData
                                Layout.preferredHeight: 32
                                Layout.preferredWidth: 32
                                activeColor: "#448aff"
                                backgroundColor: Mixxx.DualDeck.assignedDeck === modelData ? "#1a237e" : "#1c222e"
                                normalColor: "#ffffff"
                                text: "D" + modelData
                                font.bold: true
                                font.pixelSize: 10
                                onClicked: Mixxx.DualDeck.assignedDeck = modelData
                            }
                        }
                    }

                    Skin.Button {
                        Layout.preferredHeight: 34
                        Layout.fillWidth: true
                        activeColor: "#448aff"
                        backgroundColor: Mixxx.DualDeck.isSlave ? "#b71c1c" : "#1a237e"
                        normalColor: "#ffffff"
                        text: Mixxx.DualDeck.isSlave ? qsTr("Desconectar Esclavo") : qsTr("Conectar al Maestro")
                        font.bold: true
                        font.pixelSize: 11
                        onClicked: {
                            if (Mixxx.DualDeck.isSlave) {
                                Mixxx.DualDeck.stopDualDeck();
                            } else {
                                Mixxx.DualDeck.connectSlave(masterIpField.text, Mixxx.DualDeck.assignedDeck);
                            }
                        }
                    }
                }
            }
        }

        // Kiosk Slave Deck Surface (Strict: NO DMX controls)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: "#121722"
            border.color: Mixxx.DualDeck.isSlave ? "#448aff" : "#222a38"
            border.width: 1
            radius: 8

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Text {
                        color: "#82b1ff"
                        font.bold: true
                        font.pixelSize: 15
                        text: qsTr("DECK %1").arg(Mixxx.DualDeck.assignedDeck)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            Layout.fillWidth: true
                            color: "#ffffff"
                            elide: Text.ElideRight
                            font.bold: true
                            font.pixelSize: 15
                            text: Mixxx.DualDeck.slaveTitle !== "" ? Mixxx.DualDeck.slaveTitle : qsTr("Esperando telemetría del Maestro...")
                        }

                        Text {
                            Layout.fillWidth: true
                            color: "#90a4ae"
                            elide: Text.ElideRight
                            font.pixelSize: 12
                            text: Mixxx.DualDeck.slaveArtist
                        }
                    }

                    Text {
                        color: "#00e5ff"
                        font.bold: true
                        font.pixelSize: 16
                        text: Mixxx.DualDeck.slaveBpm.toFixed(1) + " BPM"
                    }

                    Text {
                        color: "#ffd54f"
                        font.bold: true
                        font.pixelSize: 13
                        text: (Mixxx.DualDeck.slavePitch >= 0 ? "+" : "") + (Mixxx.DualDeck.slavePitch * 100).toFixed(1) + "%"
                    }
                }

                // Progress bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 10
                    radius: 5
                    color: "#090c10"

                    Rectangle {
                        height: parent.height
                        radius: 5
                        color: "#448aff"
                        width: Mixxx.DualDeck.slaveDurationMs > 0
                               ? Math.max(0, Math.min(parent.width, (Mixxx.DualDeck.slavePositionMs / Mixxx.DualDeck.slaveDurationMs) * parent.width))
                               : 0
                    }
                }

                // Transport + Hot Cues
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        activeColor: "#00e676"
                        backgroundColor: Mixxx.DualDeck.slavePlaying ? "#1b5e20" : "#18202c"
                        normalColor: "#ffffff"
                        text: Mixxx.DualDeck.slavePlaying ? "PAUSE" : "PLAY"
                        font.bold: true
                        font.pixelSize: 15
                        onClicked: Mixxx.DualDeck.sendDeckCommand("play_toggle")
                    }

                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        activeColor: "#ff9100"
                        backgroundColor: "#2b1d12"
                        normalColor: "#ffffff"
                        text: "CUE"
                        font.bold: true
                        font.pixelSize: 15
                        onClicked: Mixxx.DualDeck.sendDeckCommand("cue")
                    }

                    Skin.Button {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        activeColor: "#00e5ff"
                        backgroundColor: "#122936"
                        normalColor: "#ffffff"
                        text: "SYNC"
                        font.bold: true
                        font.pixelSize: 14
                        onClicked: Mixxx.DualDeck.sendDeckCommand("sync")
                    }

                    Repeater {
                        model: [1, 2, 3, 4]
                        Skin.Button {
                            required property int modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            activeColor: "#b388ff"
                            backgroundColor: "#241b38"
                            normalColor: "#ffffff"
                            text: "HC " + modelData
                            font.bold: true
                            font.pixelSize: 13
                            onClicked: Mixxx.DualDeck.sendDeckCommand("hotcue", modelData)
                        }
                    }

                    Skin.Button {
                        Layout.preferredWidth: 58
                        Layout.fillHeight: true
                        activeColor: "#ffd54f"
                        backgroundColor: "#262218"
                        normalColor: "#ffffff"
                        text: "PITCH -"
                        font.bold: true
                        font.pixelSize: 11
                        onClicked: Mixxx.DualDeck.sendDeckCommand("pitch_delta", -0.01)
                    }

                    Skin.Button {
                        Layout.preferredWidth: 58
                        Layout.fillHeight: true
                        activeColor: "#ffd54f"
                        backgroundColor: "#262218"
                        normalColor: "#ffffff"
                        text: "PITCH +"
                        font.bold: true
                        font.pixelSize: 11
                        onClicked: Mixxx.DualDeck.sendDeckCommand("pitch_delta", 0.01)
                    }
                }
            }
        }
    }
}
