import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls
import QtQuick.Layouts
import "Theme"

// Integrated AutoMix workspace embedded inside the Library (replaces the floating AutoDjOverlay modal).
Rectangle {
    id: root

    signal activateInDjRequested()

    property bool activeView: false
    property string flowStatus: ""

    onActiveViewChanged: {
        Mixxx.MobileLibrary.autoDjOverlayOpen = activeView;
        if (activeView) {
            Mixxx.MobileLibrary.refreshAutoDjQueue();
        }
    }
    Component.onDestruction: {
        if (activeView) {
            Mixxx.MobileLibrary.autoDjOverlayOpen = false;
        }
    }

    color: "#0c1018"
    border.color: "#1e293b"
    border.width: 1

    readonly property var transitionModes: [
        { "id": 4, "label": qsTr("SECCIONES") },
        { "id": 0, "label": qsTr("INTRO/OUTRO") },
        { "id": 1, "label": qsTr("OUTRO") },
        { "id": 2, "label": qsTr("FIJO") },
        { "id": 3, "label": qsTr("SALTAR SILENCIO") }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 6

        // Row 1: Single clean action bar with VACIAR always pinned on the right (zero overflow)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: 6
            color: "#121824"
            border.color: "#273247"
            border.width: 1
            clip: true

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 5

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: actionButtonsRow.implicitWidth
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    RowLayout {
                        id: actionButtonsRow
                        height: parent.height
                        spacing: 5

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.max(122, implicitWidth + 10)
                            activeColor: Mixxx.MobileLibrary.autoDjEnabled ? "#ef4444" : "#22c55e"
                            backgroundColor: Mixxx.MobileLibrary.autoDjEnabled ? "#7f1d1d" : "#15803d"
                            normalColor: "#ffffff"
                            font.bold: true
                            font.pixelSize: 10
                            text: Mixxx.MobileLibrary.autoDjEnabled
                                    ? qsTr("DETENER")
                                    : qsTr("ACTIVAR EN DJ")
                            onClicked: {
                                if (Mixxx.MobileLibrary.autoDjEnabled) {
                                    Mixxx.MobileLibrary.toggleAutoDj(false);
                                } else {
                                    if (Mixxx.MobileLibrary.toggleAutoDj(true)) {
                                        root.activateInDjRequested();
                                    }
                                }
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.max(96, implicitWidth + 12)
                            activeColor: "#3898EC"
                            backgroundColor: "#14273D"
                            normalColor: "#BAE6FD"
                            font.bold: true
                            font.pixelSize: 10
                            text: qsTr("LISTA / CAJA ▾")
                            onClicked: {
                                collectionPickerPopup.collections = Mixxx.MobileLibrary.autoDjCollections();
                                collectionPickerPopup.open();
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.max(70, implicitWidth + 10)
                            enabled: Mixxx.MobileLibrary.autoDjEnabled
                            activeColor: "#38bdf8"
                            backgroundColor: "#1a2333"
                            normalColor: enabled ? "#e2e8f0" : "#64748b"
                            font.bold: true
                            font.pixelSize: 10
                            text: qsTr("MEZCLAR")
                            onClicked: Mixxx.MobileLibrary.fadeAutoDjNow()
                        }

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.max(60, implicitWidth + 10)
                            enabled: Mixxx.MobileLibrary.autoDjQueueCount > 0
                            activeColor: "#38bdf8"
                            backgroundColor: "#1a2333"
                            normalColor: enabled ? "#e2e8f0" : "#64748b"
                            font.bold: true
                            font.pixelSize: 10
                            text: qsTr("SALTAR")
                            onClicked: Mixxx.MobileLibrary.skipAutoDjNext()
                        }

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.max(72, implicitWidth + 10)
                            enabled: Mixxx.MobileLibrary.autoDjQueueCount > 1
                            activeColor: "#38bdf8"
                            backgroundColor: "#1a2333"
                            normalColor: enabled ? "#e2e8f0" : "#64748b"
                            font.bold: true
                            font.pixelSize: 10
                            text: qsTr("ALEATORIO")
                            onClicked: Mixxx.MobileLibrary.shuffleAutoDjQueue()
                        }

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Math.max(78, implicitWidth + 10)
                            enabled: Mixxx.MobileLibrary.autoDjQueueCount > 2
                            activeColor: "#38bdf8"
                            backgroundColor: "#102836"
                            normalColor: enabled ? "#7dd3fc" : "#64748b"
                            font.bold: true
                            font.pixelSize: 10
                            text: qsTr("FLOW SORT")
                            onClicked: {
                                const n = Mixxx.MobileLibrary.sortAutoDjByHarmony();
                                root.flowStatus = n > 0 ? qsTr("Ordenado por armonía (%1)").arg(n) : "";
                            }
                        }
                    }
                }

                Skin.Button {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 64
                    enabled: Mixxx.MobileLibrary.autoDjQueueCount > 0
                    activeColor: "#ef4444"
                    backgroundColor: "#3b1219"
                    normalColor: enabled ? "#fca5a5" : "#64748b"
                    font.bold: true
                    font.pixelSize: 10
                    text: qsTr("VACIAR")
                    onClicked: {
                        root.flowStatus = "";
                        Mixxx.MobileLibrary.clearAutoDjQueue();
                    }
                }
            }
        }

        // Source Indicator Strip: always shows which Playlist/Crate is loaded in AutoMix
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            radius: 5
            color: Mixxx.MobileLibrary.autoDjSourceLabel.length > 0 ? "#0F2234" : "#111622"
            border.color: Mixxx.MobileLibrary.autoDjSourceLabel.length > 0 ? "#1D4ED8" : "#222C3E"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: 10
                    font.bold: true
                    color: Mixxx.MobileLibrary.autoDjSourceLabel.length > 0 ? "#93C5FD" : "#CBD5E1"
                    text: {
                        const cnt = Mixxx.MobileLibrary.autoDjQueueCount;
                        if (Mixxx.MobileLibrary.autoDjSourceLabel.length > 0) {
                            return qsTr("Fuente: %1 · %2 pistas").arg(Mixxx.MobileLibrary.autoDjSourceLabel).arg(cnt);
                        }
                        if (cnt === 0) {
                            return qsTr("Cola vacía — pulsa LISTA / CAJA ▾ para elegir qué música sonará");
                        }
                        if (cnt > 500) {
                            return qsTr("Cola manual · %1 pistas — pulsa VACIAR o elige en LISTA / CAJA ▾").arg(cnt);
                        }
                        return qsTr("Cola manual · %1 pistas").arg(cnt);
                    }
                }

                Text {
                    visible: root.flowStatus.length > 0
                    text: root.flowStatus
                    color: "#38BDF8"
                    font.pixelSize: 9
                    font.bold: true
                }
            }
        }

        // Row 2: Compact Transition Strip (horizontally scrollable if narrow)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: 6
            color: "#101520"
            border.color: "#222c3e"
            border.width: 1
            clip: true

            Flickable {
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                contentWidth: transitionRow.implicitWidth
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds

                RowLayout {
                    id: transitionRow
                    height: parent.height
                    spacing: 5

                    Text {
                        text: qsTr("Transición:")
                        color: "#94a3b8"
                        font.pixelSize: 10
                        font.bold: true
                    }

                    Skin.Button {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: 26
                        backgroundColor: "#1b2333"
                        normalColor: "#ffffff"
                        font.bold: true
                        text: "-"
                        onClicked: Mixxx.MobileLibrary.autoDjTransitionSeconds = Math.max(1, Mixxx.MobileLibrary.autoDjTransitionSeconds - 1)
                    }

                    Text {
                        text: Mixxx.MobileLibrary.autoDjTransitionSeconds + " s"
                        color: "#38bdf8"
                        font.bold: true
                        font.pixelSize: 11
                        Layout.preferredWidth: 30
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Skin.Button {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: 26
                        backgroundColor: "#1b2333"
                        normalColor: "#ffffff"
                        font.bold: true
                        text: "+"
                        onClicked: Mixxx.MobileLibrary.autoDjTransitionSeconds = Math.min(60, Mixxx.MobileLibrary.autoDjTransitionSeconds + 1)
                    }

                    Repeater {
                        model: root.transitionModes
                        Skin.Button {
                            required property var modelData
                            readonly property bool selectedMode: Mixxx.MobileLibrary.autoDjTransitionMode === modelData.id
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: Math.max(58, implicitWidth + 10)
                            activeColor: "#38bdf8"
                            backgroundColor: selectedMode ? "#1d4ed8" : "#1b2333"
                            normalColor: selectedMode ? "#ffffff" : "#cbd5e1"
                            font.bold: true
                            font.pixelSize: 9
                            text: modelData.label
                            onClicked: Mixxx.MobileLibrary.autoDjTransitionMode = modelData.id
                        }
                    }

                    Skin.Button {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: Math.max(76, implicitWidth + 10)
                        readonly property bool syncOn: Mixxx.MobileLibrary.autoDjAutoSync
                        activeColor: "#22c55e"
                        backgroundColor: syncOn ? "#14532d" : "#1b2333"
                        normalColor: syncOn ? "#86efac" : "#cbd5e1"
                        font.bold: true
                        font.pixelSize: 9
                        text: syncOn ? qsTr("AUTO SYNC ON") : qsTr("AUTO SYNC")
                        onClicked: Mixxx.MobileLibrary.autoDjAutoSync = !syncOn
                    }
                }
            }
        }

        // Error or Flow status banner
        Text {
            visible: Mixxx.MobileLibrary.autoDjErrorText.length > 0 || root.flowStatus.length > 0
            Layout.fillWidth: true
            color: Mixxx.MobileLibrary.autoDjErrorText.length > 0 ? "#f87171" : "#38bdf8"
            font.pixelSize: 10
            font.bold: true
            text: Mixxx.MobileLibrary.autoDjErrorText.length > 0
                    ? Mixxx.MobileLibrary.autoDjErrorText
                    : root.flowStatus
            elide: Text.ElideRight
        }

        // Queue List (capped at 200 visible rows for instant opening)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 6
            color: "#090d14"
            border.color: "#1e293b"
            border.width: 1
            clip: true

            ListView {
                id: queueList
                anchors.fill: parent
                anchors.margins: 4
                spacing: 4
                clip: true
                model: Mixxx.MobileLibrary.autoDjQueueTracks

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    width: queueList.width
                    height: 44
                    radius: 5
                    color: index === 0 ? "#121f33" : "#111724"
                    border.color: index === 0 ? "#38bdf8" : "#1f293b"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 22
                            radius: 4
                            color: index === 0 ? "#0c3a54" : "#1a2232"
                            Text {
                                anchors.centerIn: parent
                                text: index === 0 ? qsTr("SIG") : ("#" + modelData.position)
                                color: index === 0 ? "#7dd3fc" : "#94a3b8"
                                font.bold: true
                                font.pixelSize: 9
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: modelData.title
                                color: "#f8fafc"
                                font.bold: true
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (modelData.artist ? modelData.artist + "  ·  " : "") + modelData.bpm + " BPM  ·  " + modelData.duration
                                color: "#94a3b8"
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }

                        Skin.Button {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            enabled: index > 0
                            backgroundColor: "#1c2536"
                            normalColor: enabled ? "#e2e8f0" : "#475569"
                            font.bold: true
                            text: "▲"
                            onClicked: Mixxx.MobileLibrary.moveAutoDjTrack(modelData.row, modelData.row - 1)
                        }
                        Skin.Button {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            enabled: index < queueList.count - 1
                            backgroundColor: "#1c2536"
                            normalColor: enabled ? "#e2e8f0" : "#475569"
                            font.bold: true
                            text: "▼"
                            onClicked: Mixxx.MobileLibrary.moveAutoDjTrack(modelData.row, modelData.row + 1)
                        }
                        Skin.Button {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            backgroundColor: "#3b1219"
                            normalColor: "#fca5a5"
                            font.bold: true
                            text: "✕"
                            onClicked: Mixxx.MobileLibrary.removeAutoDjTrack(modelData.row)
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: Mixxx.MobileLibrary.autoDjQueueCount === 0
                color: "#64748b"
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("La cola de AutoMix está vacía.\nUsa 'LISTA / CAJA ▾' arriba o '+ AUTO ▾' en la Biblioteca para elegir qué música sonará.")
            }
        }
    }

    Popup {
        id: collectionPickerPopup
        property var collections: []

        anchors.centerIn: parent
        width: Math.min(parent.width - 24, 420)
        height: Math.min(parent.height - 24, 340)
        modal: true
        focus: true
        padding: 10
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: "#111622"
            border.color: "#3898EC"
            border.width: 1
            radius: 8
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Cargar Lista o Caja en AutoMix")
                    color: "#F8FAFC"
                    font.bold: true
                    font.pixelSize: 13
                }
                Skin.Button {
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: 28
                    backgroundColor: "#1E293B"
                    normalColor: "#E2E8F0"
                    text: "✕"
                    onClicked: collectionPickerPopup.close()
                }
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("Al elegir una Lista o Caja se reemplaza la cola actual para que puedas revisarla y luego pulsar ACTIVAR EN DJ.")
                color: "#94A3B8"
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: collectionPickerPopup.collections

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view ? ListView.view.width : 300
                    height: 36
                    radius: 5
                    color: itemMa.pressed ? "#1E3A5F" : "#171F2E"
                    border.color: modelData.type === "playlist" ? "#1E40AF" : "#92400E"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 18
                            radius: 3
                            color: modelData.type === "playlist" ? "#103522" : "#2B1D12"
                            border.color: modelData.type === "playlist" ? "#22C55E" : "#F59E0B"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: modelData.type === "playlist" ? qsTr("LISTA") : qsTr("CAJA")
                                color: modelData.type === "playlist" ? "#86EFAC" : "#FCD34D"
                                font.bold: true
                                font.pixelSize: 8
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.name
                            color: "#F1F5F9"
                            font.bold: true
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }

                        Text {
                            text: modelData.count + " " + qsTr("pistas")
                            color: "#94A3B8"
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        id: itemMa
                        anchors.fill: parent
                        onClicked: {
                            root.flowStatus = "";
                            Mixxx.MobileLibrary.loadCollectionIntoAutoDj(
                                    modelData.type, modelData.id, modelData.name);
                            collectionPickerPopup.close();
                        }
                    }
                }
            }
        }
    }
}
