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
    property bool showManualIp: false
    property int selectedManageDeck: -1

    Connections {
        target: Mixxx.DualDeck
        function onStateChanged() {
            if (Mixxx.DualDeck.autoCloseOnConnect && Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected) {
                root.closeRequested();
            }
        }
    }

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
                font.pixelSize: 15
                text: qsTr("🔗 LINK Multi-Deck")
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

            Rectangle {
                readonly property bool isUsbLan: Mixxx.DualDeck.networkTransport === "LAN USB"
                color: isUsbLan ? "#0d3b24" : "#112838"
                border.color: isUsbLan ? "#00e676" : "#38bdf8"
                border.width: 1
                height: 26
                radius: 6
                width: transportLbl.implicitWidth + 16

                Text {
                    id: transportLbl
                    anchors.centerIn: parent
                    color: parent.isUsbLan ? "#69f0ae" : "#7dd3fc"
                    font.bold: true
                    font.pixelSize: 10
                    text: (parent.isUsbLan ? "🔌 LAN USB" : "📶 Wi-Fi") + " · " + Mixxx.DualDeck.localAddress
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

        // TAB 1: Connection + Pro DJ Link 4-Deck Hub
        ScrollView {
            visible: root.activeTab === "control"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth

            ColumnLayout {
                width: parent.width
                spacing: 8

            // Connection / Role Setup Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Master Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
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
                            text: qsTr("🎛️ Maestro (Deck 1 + Audio)")
                        }

                        Text {
                            color: "#cfd8dc"
                            font.pixelSize: 11
                            text: Mixxx.DualDeck.isMaster
                                  ? qsTr("Activo · %1 · %2 esclavos").arg(Mixxx.DualDeck.localAddress).arg(Mixxx.DualDeck.connectedSlavesCount)
                                  : qsTr("Inicia el servidor para conectar otros teléfonos.")
                        }

                        Item { Layout.fillHeight: true }

                        Skin.Button {
                            Layout.preferredHeight: 34
                            Layout.fillWidth: true
                            activeColor: "#00e676"
                            backgroundColor: Mixxx.DualDeck.isMaster ? "#b71c1c" : "#103522"
                            normalColor: "#ffffff"
                            text: Mixxx.DualDeck.isMaster ? qsTr("Detener Maestro") : qsTr("Iniciar Maestro")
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
                    Layout.preferredHeight: 112
                    color: "#121722"
                    border.color: Mixxx.DualDeck.isSlave ? "#448aff" : "#222a38"
                    border.width: 1
                    radius: 8

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                color: "#82b1ff"
                                font.bold: true
                                font.pixelSize: 13
                                text: qsTr("📱 Esclavo (Sin Audio)")
                            }
                            Skin.Button {
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: 42
                                activeColor: "#546e7a"
                                backgroundColor: root.showManualIp ? "#263238" : "#181e29"
                                normalColor: "#b0bec5"
                                text: "IP"
                                font.bold: true
                                font.pixelSize: 9
                                onClicked: root.showManualIp = !root.showManualIp
                            }
                        }

                        // Auto-discovered Masters + Available Decks [2, 3, 4]
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                color: "#90a4ae"
                                font.pixelSize: 10
                                visible: (Mixxx.DualDeck.discoveredMasters || []).length === 0 && !Mixxx.DualDeck.isSlave
                                text: qsTr("Buscando Maestro...")
                            }

                            Repeater {
                                model: Mixxx.DualDeck.discoveredMasters || []
                                Skin.Button {
                                    required property var modelData
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: Math.max(120, implicitWidth + 16)
                                    activeColor: "#00e676"
                                    backgroundColor: "#103522"
                                    normalColor: "#ffffff"
                                    text: qsTr("⚡ Conectar (%1)").arg(modelData.host)
                                    font.bold: true
                                    font.pixelSize: 10
                                    onClicked: {
                                        masterIpField.text = modelData.host;
                                        const deck = Mixxx.DualDeck.assignedDeck >= 2 ? Mixxx.DualDeck.assignedDeck : 2;
                                        Mixxx.DualDeck.connectSlave(modelData.host, deck);
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Available Slave Decks (2, 3, 4)
                            Repeater {
                                model: [2, 3, 4]
                                Skin.Button {
                                    required property int modelData
                                    readonly property bool occupied: (Mixxx.DualDeck.occupiedDecks || []).indexOf(modelData) >= 0 && Mixxx.DualDeck.assignedDeck !== modelData
                                    Layout.preferredHeight: 28
                                    Layout.preferredWidth: 34
                                    activeColor: "#448aff"
                                    backgroundColor: Mixxx.DualDeck.assignedDeck === modelData ? "#1a237e" : (occupied ? "#26191b" : "#1c222e")
                                    normalColor: occupied ? "#ff8a80" : "#ffffff"
                                    text: "D" + modelData
                                    font.bold: true
                                    font.pixelSize: 10
                                    onClicked: {
                                        Mixxx.DualDeck.assignedDeck = modelData;
                                        if (Mixxx.DualDeck.isSlave && masterIpField.text.length > 0) {
                                            Mixxx.DualDeck.connectSlave(masterIpField.text, modelData);
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: root.showManualIp || Mixxx.DualDeck.isSlave

                            TextField {
                                id: masterIpField
                                visible: root.showManualIp
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                text: Mixxx.DualDeck.masterHost
                                placeholderText: "192.168.1.x"
                                color: "#ffffff"
                                font.pixelSize: 11
                                background: Rectangle {
                                    color: "#0b0e14"
                                    border.color: "#37474f"
                                    radius: 4
                                }
                            }

                            Skin.Button {
                                Layout.preferredHeight: 30
                                Layout.fillWidth: true
                                activeColor: "#448aff"
                                backgroundColor: Mixxx.DualDeck.isSlave ? "#b71c1c" : "#1a237e"
                                normalColor: "#ffffff"
                                text: Mixxx.DualDeck.isSlave ? qsTr("Desconectar") : qsTr("Conectar IP")
                                font.bold: true
                                font.pixelSize: 10
                                onClicked: {
                                    if (Mixxx.DualDeck.isSlave) {
                                        Mixxx.DualDeck.stopDualDeck();
                                    } else {
                                        const deck = Mixxx.DualDeck.assignedDeck >= 2 ? Mixxx.DualDeck.assignedDeck : 2;
                                        Mixxx.DualDeck.connectSlave(masterIpField.text, deck);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Pro DJ Link 4-Deck Network Map + Latency + Quick Settings + Go Mixxx
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: hubCol.implicitHeight + 20
                color: "#121722"
                border.color: Mixxx.DualDeck.connected ? "#1e3a5f" : "#222a38"
                border.width: 1
                radius: 8

                ColumnLayout {
                    id: hubCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    // 1. 4-Deck Visual Network Map (D1-D4) with spinning vinyl disc
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: Mixxx.DualDeck.deckMap
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isOccupied: !!modelData.occupied
                                readonly property bool isMasterCard: modelData.role === "master"
                                readonly property bool isMyDeck: (Mixxx.DualDeck.isMaster && modelData.deck === 1) ||
                                                                 (Mixxx.DualDeck.isSlave && modelData.deck === Mixxx.DualDeck.assignedDeck)
                                Layout.fillWidth: true
                                Layout.preferredHeight: 62
                                radius: 6
                                color: isMyDeck ? "#0f2942" : (isOccupied ? "#161f2e" : "#0d1118")
                                border.color: isMasterCard ? "#ff9100" : (isMyDeck ? "#00e5ff" : (isOccupied ? "#3b82f6" : "#1e2636"))
                                border.width: isMyDeck ? 2 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 6

                                    // Compact 32x32 Spinning Vinyl Disc
                                    Rectangle {
                                        Layout.preferredWidth: 32
                                        Layout.preferredHeight: 32
                                        radius: 16
                                        color: isOccupied ? "#090c12" : "#131822"
                                        border.color: isMasterCard ? "#ff9100" : (isOccupied ? "#38bdf8" : "#263042")
                                        border.width: 1.5
                                        visible: isOccupied

                                        RotationAnimation on rotation {
                                            from: 0
                                            to: 360
                                            duration: 1800
                                            loops: Animation.Infinite
                                            running: isOccupied && !!modelData.playing && root.visible
                                        }

                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 10
                                            height: 10
                                            radius: 5
                                            color: isMasterCard ? "#ff9100" : "#00e5ff"
                                        }
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.topMargin: 3
                                            width: 4
                                            height: 6
                                            radius: 2
                                            color: "#ffffff"
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text {
                                                text: "D" + modelData.deck + (isMasterCard ? " M" : (isOccupied ? "" : " · LIBRE"))
                                                color: isMasterCard ? "#ffb74d" : (isOccupied ? "#7dd3fc" : "#475569")
                                                font.bold: true
                                                font.pixelSize: 10
                                            }
                                            Text {
                                                visible: isOccupied && modelData.latencyMs > 0
                                                text: modelData.latencyMs + "ms"
                                                color: modelData.latencyMs <= 12 ? "#69f0ae" : "#fbbf24"
                                                font.pixelSize: 8
                                                font.bold: true
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: isOccupied ? (modelData.alias || ("Deck " + modelData.deck)) : qsTr("Disponible")
                                            color: isOccupied ? "#ffffff" : "#475569"
                                            font.bold: isOccupied
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: isOccupied && modelData.title ? modelData.title : (isOccupied && modelData.bpm > 0 ? modelData.bpm.toFixed(1) + " BPM" : "")
                                            color: "#94a3b8"
                                            font.pixelSize: 8
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: Mixxx.DualDeck.isMaster && modelData.role === "slave"
                                    onClicked: {
                                        root.selectedManageDeck = (root.selectedManageDeck === modelData.deck) ? -1 : modelData.deck;
                                    }
                                }
                            }
                        }
                    }

                    // Remote Slave Management Bar (when Master taps a Slave card)
                    RowLayout {
                        visible: Mixxx.DualDeck.isMaster && root.selectedManageDeck >= 2
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: qsTr("Mover Deck %1 a:").arg(root.selectedManageDeck)
                            color: "#93c5fd"
                            font.bold: true
                            font.pixelSize: 10
                        }
                        Repeater {
                            model: [2, 3, 4]
                            Skin.Button {
                                required property int modelData
                                Layout.preferredHeight: 26
                                Layout.preferredWidth: 38
                                backgroundColor: root.selectedManageDeck === modelData ? "#1d4ed8" : "#1e293b"
                                normalColor: "#ffffff"
                                font.bold: true
                                font.pixelSize: 10
                                text: "D" + modelData
                                onClicked: {
                                    Mixxx.DualDeck.reassignSlaveDeck(root.selectedManageDeck, modelData);
                                    root.selectedManageDeck = -1;
                                }
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Skin.Button {
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: 96
                            backgroundColor: "#7f1d1d"
                            normalColor: "#fecaca"
                            font.bold: true
                            font.pixelSize: 10
                            text: qsTr("Desconectar")
                            onClicked: {
                                Mixxx.DualDeck.disconnectSlaveByDeck(root.selectedManageDeck);
                                root.selectedManageDeck = -1;
                            }
                        }
                    }

                    // 2. Active Track Download Bar (ONLY visible while downloading)
                    Rectangle {
                        visible: Mixxx.DualDeck.downloading
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        radius: 4
                        color: "#0d1a26"
                        border.color: "#00e5ff"

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 8
                            Text {
                                text: qsTr("⬇ %1").arg(Mixxx.DualDeck.downloadFileName)
                                color: "#80deea"
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                Layout.preferredWidth: 160
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 6
                                radius: 3
                                color: "#1e293b"
                                Rectangle {
                                    height: parent.height
                                    radius: 3
                                    color: "#00e5ff"
                                    width: Math.max(0, Math.min(parent.width, parent.width * Mixxx.DualDeck.downloadProgress))
                                }
                            }
                            Text {
                                text: Math.round(Mixxx.DualDeck.downloadProgress * 100) + "%"
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: 10
                            }
                        }
                    }

                    // 3. Latency Meter + Device Alias + Quick LINK Toggles + Go Mixxx
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Latency badge + Ping button
                        Rectangle {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: latLbl.implicitWidth + 14
                            radius: 4
                            color: "#0f172a"
                            border.color: Mixxx.DualDeck.latencyMs >= 0 && Mixxx.DualDeck.latencyMs <= 12 ? "#00e676" : (Mixxx.DualDeck.latencyMs > 12 ? "#fbbf24" : "#334155")
                            Text {
                                id: latLbl
                                anchors.centerIn: parent
                                font.bold: true
                                font.pixelSize: 10
                                color: Mixxx.DualDeck.latencyMs >= 0 && Mixxx.DualDeck.latencyMs <= 12 ? "#69f0ae" : (Mixxx.DualDeck.latencyMs > 12 ? "#fde047" : "#94a3b8")
                                text: Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected
                                      ? (Mixxx.DualDeck.latencyMs >= 0 ? (Mixxx.DualDeck.latencyMs + " ms") : "... ms")
                                      : Mixxx.DualDeck.networkTransport
                            }
                        }

                        Skin.Button {
                            visible: Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 96
                            backgroundColor: "#172554"
                            normalColor: "#93c5fd"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Probar latencia")
                            onClicked: Mixxx.DualDeck.pingMaster()
                        }

                        // Editable Device Alias
                        TextField {
                            id: aliasField
                            Layout.preferredWidth: 120
                            Layout.preferredHeight: 28
                            text: Mixxx.DualDeck.deviceAlias
                            placeholderText: qsTr("Alias teléfono")
                            color: "#ffffff"
                            font.pixelSize: 10
                            onEditingFinished: Mixxx.DualDeck.deviceAlias = text
                            background: Rectangle {
                                color: "#0b0e14"
                                border.color: "#334155"
                                radius: 4
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 96
                            activeColor: "#00e676"
                            backgroundColor: "#0d472a"
                            normalColor: "#ffffff"
                            font.bold: true
                            font.pixelSize: 11
                            text: qsTr("Go Mixxx")
                            onClicked: root.closeRequested()
                        }
                    }

                    // Quick LINK Behavior Toggles
                    Flow {
                        Layout.fillWidth: true
                        spacing: 6

                        Skin.Button {
                            height: 24
                            width: 106
                            activeColor: "#00e5ff"
                            backgroundColor: Mixxx.DualDeck.autoReconnect ? "#0e3a4a" : "#18202c"
                            normalColor: Mixxx.DualDeck.autoReconnect ? "#80deea" : "#94a3b8"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Auto-reconectar")
                            onClicked: Mixxx.DualDeck.autoReconnect = !Mixxx.DualDeck.autoReconnect
                        }

                        Skin.Button {
                            height: 24
                            width: 72
                            activeColor: "#00e5ff"
                            backgroundColor: Mixxx.DualDeck.singleDeckMode ? "#0e3a4a" : "#18202c"
                            normalColor: Mixxx.DualDeck.singleDeckMode ? "#80deea" : "#94a3b8"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("1-Deck")
                            onClicked: Mixxx.DualDeck.singleDeckMode = !Mixxx.DualDeck.singleDeckMode
                        }

                        Skin.Button {
                            height: 24
                            width: 78
                            activeColor: "#ff9100"
                            backgroundColor: Mixxx.DualDeck.showStackedWaveform ? "#3b230a" : "#18202c"
                            normalColor: Mixxx.DualDeck.showStackedWaveform ? "#ffcc80" : "#94a3b8"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Stacked")
                            onClicked: Mixxx.DualDeck.showStackedWaveform = !Mixxx.DualDeck.showStackedWaveform
                        }

                        Skin.Button {
                            height: 24
                            width: 92
                            activeColor: "#00e676"
                            backgroundColor: Mixxx.DualDeck.showPhaseMeter ? "#0d3b24" : "#18202c"
                            normalColor: Mixxx.DualDeck.showPhaseMeter ? "#69f0ae" : "#94a3b8"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Phase Meter")
                            onClicked: Mixxx.DualDeck.showPhaseMeter = !Mixxx.DualDeck.showPhaseMeter
                        }

                        Skin.Button {
                            height: 24
                            width: 112
                            activeColor: "#448aff"
                            backgroundColor: Mixxx.DualDeck.autoCloseOnConnect ? "#172554" : "#18202c"
                            normalColor: Mixxx.DualDeck.autoCloseOnConnect ? "#93c5fd" : "#94a3b8"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Cerrar al conectar")
                            onClicked: Mixxx.DualDeck.autoCloseOnConnect = !Mixxx.DualDeck.autoCloseOnConnect
                        }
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
