import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "." as Skin

Rectangle {
    id: root

    signal closeRequested
    property string activeTab: "control" // "control" | "library"
    property int selectedPlaylistId: -1
    property string selectedCrateName: ""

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
                text: qsTr("📱 Dual-Deck (WS 9980 / HTTP 9981)")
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

            // Tab Switcher
            Skin.Button {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 120
                activeColor: "#448aff"
                backgroundColor: root.activeTab === "control" ? "#1a237e" : "#1c222e"
                normalColor: "#ffffff"
                text: qsTr("Conexión / Deck")
                font.bold: true
                font.pixelSize: 10
                onClicked: root.activeTab = "control"
            }

            Skin.Button {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 145
                activeColor: "#00e5ff"
                backgroundColor: root.activeTab === "library" ? "#123444" : "#1c222e"
                normalColor: "#ffffff"
                text: qsTr("📚 Música del Maestro")
                font.bold: true
                font.pixelSize: 10
                onClicked: {
                    root.activeTab = "library";
                    if (Mixxx.DualDeck.isSlave) {
                        Mixxx.DualDeck.requestMasterPlaylists();
                        Mixxx.DualDeck.searchMasterLibrary(searchField.text, root.selectedPlaylistId, root.selectedCrateName);
                    }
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

        // TAB 1: Connection + Kiosk Slave Deck Surface
        ColumnLayout {
            visible: root.activeTab === "control"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            // Connection / Role Setup Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Master Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 148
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
                            text: qsTr("🎛️ Teléfono Maestro (Audio + DMX + Servidor Archivos)")
                        }

                        Text {
                            color: "#cfd8dc"
                            font.pixelSize: 11
                            text: qsTr("IP Local: %1:9980 (HTTP :9981)  |  UDP 9982  |  Esclavos: %2 / 4")
                                  .arg(Mixxx.DualDeck.localAddress)
                                  .arg(Mixxx.DualDeck.connectedSlavesCount)
                        }

                        Item {
                            Layout.fillHeight: true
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
                    Layout.preferredHeight: 148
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
                            text: qsTr("📱 Teléfono Esclavo (Control Remoto + Extractor, Sin DMX)")
                        }

                        // Auto-discovered Masters on Wi-Fi / Hotspot
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                color: "#90a4ae"
                                font.pixelSize: 10
                                text: (Mixxx.DualDeck.discoveredMasters || []).length > 0
                                      ? qsTr("Detectados:")
                                      : qsTr("Buscando Maestro en Wi-Fi/Hotspot...")
                            }

                            Repeater {
                                model: Mixxx.DualDeck.discoveredMasters || []
                                Skin.Button {
                                    required property var modelData
                                    Layout.preferredHeight: 26
                                    Layout.preferredWidth: Math.max(120, implicitWidth + 16)
                                    activeColor: "#00e676"
                                    backgroundColor: "#103522"
                                    normalColor: "#ffffff"
                                    text: qsTr("⚡ %1").arg(modelData.host)
                                    font.bold: true
                                    font.pixelSize: 10
                                    onClicked: {
                                        masterIpField.text = modelData.host;
                                        Mixxx.DualDeck.connectSlave(modelData.host, Mixxx.DualDeck.assignedDeck);
                                    }
                                }
                            }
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
                                text: Mixxx.DualDeck.slaveTitle !== "" ? Mixxx.DualDeck.slaveTitle : qsTr("Telemetría del Maestro")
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
                            onClicked: Mixxx.DualDeck.sendDeckCommand("play")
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
                                onClicked: Mixxx.DualDeck.sendDeckCommand("hotcue_press", modelData)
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

        // TAB 2: Master Library Browser & Wi-Fi Track Extractor (for Slaves)
        ColumnLayout {
            visible: root.activeTab === "library"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // Search + Refresh Bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                TextField {
                    id: searchField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    placeholderText: qsTr("Buscar en playlists y biblioteca del Maestro (título o artista)...")
                    color: "#ffffff"
                    font.pixelSize: 13
                    background: Rectangle {
                        color: "#121722"
                        border.color: "#00e5ff"
                        border.width: 1
                        radius: 6
                    }
                    onTextChanged: {
                        if (Mixxx.DualDeck.isSlave) {
                            Mixxx.DualDeck.searchMasterLibrary(text, root.selectedPlaylistId, root.selectedCrateName);
                        }
                    }
                }

                Skin.Button {
                    Layout.preferredHeight: 36
                    Layout.preferredWidth: 110
                    activeColor: "#00e5ff"
                    backgroundColor: "#162430"
                    normalColor: "#ffffff"
                    text: qsTr("Buscar / Refrescar")
                    font.bold: true
                    font.pixelSize: 11
                    onClicked: {
                        Mixxx.DualDeck.requestMasterPlaylists();
                        Mixxx.DualDeck.searchMasterLibrary(searchField.text, root.selectedPlaylistId, root.selectedCrateName);
                    }
                }
            }

            // Download Progress Bar (when extracting)
            Rectangle {
                visible: Mixxx.DualDeck.downloading
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                color: "#102836"
                border.color: "#00e5ff"
                border.width: 1
                radius: 6

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 10

                    Text {
                        color: "#80d8ff"
                        font.bold: true
                        font.pixelSize: 11
                        text: qsTr("Extrayendo: %1 (%2%)")
                              .arg(Mixxx.DualDeck.downloadFileName)
                              .arg(Math.round(Mixxx.DualDeck.downloadProgress * 100))
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 8
                        radius: 4
                        color: "#090c10"

                        Rectangle {
                            height: parent.height
                            radius: 4
                            color: "#00e676"
                            width: parent.width * Mixxx.DualDeck.downloadProgress
                        }
                    }
                }
            }

            // Split: Playlists/Crates on Left, Tracks on Right
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // Left: Master Playlists & Crates
                Rectangle {
                    Layout.preferredWidth: 220
                    Layout.fillHeight: true
                    color: "#121722"
                    border.color: "#222a38"
                    border.width: 1
                    radius: 8

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        Text {
                            color: "#cfd8dc"
                            font.bold: true
                            font.pixelSize: 12
                            text: qsTr("PLAYLISTS / CRATES")
                        }

                        ListView {
                            id: playlistsView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: Mixxx.DualDeck.masterPlaylists || []

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool isSelected: (modelData.kind === "crate" && root.selectedCrateName === (modelData.crate_name || "")) ||
                                                                   (modelData.kind !== "crate" && root.selectedCrateName === "" && root.selectedPlaylistId === (modelData.id || -1))
                                width: playlistsView.width
                                height: 36
                                radius: 6
                                color: isSelected ? "#163547" : "#18202c"
                                border.color: isSelected ? "#00e5ff" : "#253042"
                                border.width: 1

                                Text {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    verticalAlignment: Text.AlignVCenter
                                    color: "#ffffff"
                                    elide: Text.ElideRight
                                    font.bold: isSelected
                                    font.pixelSize: 11
                                    text: modelData.name || ""
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (modelData.kind === "crate") {
                                            root.selectedPlaylistId = -2;
                                            root.selectedCrateName = modelData.crate_name || "";
                                        } else {
                                            root.selectedPlaylistId = modelData.id !== undefined ? modelData.id : -1;
                                            root.selectedCrateName = "";
                                        }
                                        Mixxx.DualDeck.searchMasterLibrary(searchField.text, root.selectedPlaylistId, root.selectedCrateName);
                                    }
                                }
                            }
                        }
                    }
                }

                // Right: Tracks from Master
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: "#121722"
                    border.color: "#222a38"
                    border.width: 1
                    radius: 8

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        Text {
                            color: "#00e5ff"
                            font.bold: true
                            font.pixelSize: 12
                            text: Mixxx.DualDeck.isSlave
                                  ? qsTr("CANCIONES DEL MAESTRO (%1 resultados)").arg((Mixxx.DualDeck.masterSearchResults || []).length)
                                  : qsTr("Conéctate como Esclavo en 'Conexión / Deck' para explorar y extraer música del Maestro")
                        }

                        ListView {
                            id: resultsList
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: Mixxx.DualDeck.masterSearchResults || []

                            delegate: Rectangle {
                                required property var modelData
                                readonly property var trackItem: modelData
                                width: resultsList.width
                                height: 48
                                radius: 6
                                color: "#18202c"
                                border.color: "#253042"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            color: "#ffffff"
                                            elide: Text.ElideRight
                                            font.bold: true
                                            font.pixelSize: 12
                                            text: trackItem.title || trackItem.file_name || ""
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            color: "#90a4ae"
                                            elide: Text.ElideRight
                                            font.pixelSize: 10
                                            text: (trackItem.artist ? (trackItem.artist + "  •  ") : "") +
                                                  (trackItem.bpm > 0 ? (trackItem.bpm.toFixed(1) + " BPM  •  ") : "") +
                                                  (trackItem.file_size > 0 ? ((trackItem.file_size / (1024 * 1024)).toFixed(1) + " MB") : "")
                                        }
                                    }

                                    Skin.Button {
                                        Layout.preferredHeight: 32
                                        Layout.preferredWidth: 104
                                        activeColor: "#00e676"
                                        backgroundColor: "#103522"
                                        normalColor: "#ffffff"
                                        text: qsTr("Cargar → D%1").arg(Mixxx.DualDeck.assignedDeck)
                                        font.bold: true
                                        font.pixelSize: 10
                                        onClicked: Mixxx.DualDeck.loadTrackOnMaster(trackItem, Mixxx.DualDeck.assignedDeck)
                                    }

                                    Skin.Button {
                                        Layout.preferredHeight: 32
                                        Layout.preferredWidth: 74
                                        activeColor: "#448aff"
                                        backgroundColor: "#1a237e"
                                        normalColor: "#ffffff"
                                        text: qsTr("⬇ Copia")
                                        font.bold: true
                                        font.pixelSize: 10
                                        onClicked: Mixxx.DualDeck.extractAndLoadTrack(trackItem, Mixxx.DualDeck.assignedDeck)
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
