import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls
import QtQuick.Layouts
import "Theme"

// Integrated AutoMix workspace embedded inside the Library (compact single-bar + flat list).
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

    color: "#090D14"
    border.color: "#1E293B"
    border.width: 1

    // Fixed mode (id: 2) always skips silence internally via FixedSkipSilence.
    readonly property var transitionModes: [
        { "id": 4, "tip": qsTr("Transicion por secciones"), "icon": "images/icons/tabler/layout-rows.svg" },
        { "id": 0, "tip": qsTr("Intro / Outro"), "icon": "images/icons/tabler/arrow-bar-to-right.svg" },
        { "id": 1, "tip": qsTr("Outro"), "icon": "images/icons/tabler/arrow-bar-right.svg" },
        { "id": 2, "tip": qsTr("Fijo (salta silencios)"), "icon": "images/icons/tabler/sliders-horizontal.svg" }
    ]

    component IconActionBtn: Rectangle {
        id: iconBtn

        required property string iconPath
        required property string tipText
        property bool active: false
        property bool enabledBtn: true
        property bool danger: false
        property color baseColor: "#172030"
        property color activeBgColor: "#1D4ED8"
        property color activeBorderColor: "#38BDF8"
        property int iconSize: 16
        signal clicked()

        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        radius: 6
        opacity: enabledBtn ? 1.0 : 0.4
        color: active
                ? activeBgColor
                : (btnMa.pressed ? "#263348" : (danger ? "#3B1219" : baseColor))
        border.width: 1
        border.color: active
                ? activeBorderColor
                : (danger ? "#7F1D1D" : (btnMa.pressed ? "#475569" : "#273247"))

        ToolTip.visible: btnMa.containsPress || tipTimer.running
        ToolTip.text: iconBtn.tipText
        ToolTip.delay: 0

        Timer {
            id: tipTimer
            interval: 1400
            repeat: false
        }

        Image {
            anchors.centerIn: parent
            width: iconBtn.iconSize
            height: iconBtn.iconSize
            source: Qt.resolvedUrl(iconBtn.iconPath)
            sourceSize.width: iconBtn.iconSize * 2
            sourceSize.height: iconBtn.iconSize * 2
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        MouseArea {
            id: btnMa
            anchors.fill: parent
            enabled: iconBtn.enabledBtn
            pressAndHoldInterval: 350
            onClicked: iconBtn.clicked()
            onPressAndHold: tipTimer.restart()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 4

        // Single ultra-compact toolbar (actions + transition + modes + VACIAR pinned right)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            radius: 6
            color: "#111722"
            border.color: "#222C3E"
            border.width: 1
            clip: true

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 5
                anchors.rightMargin: 5
                spacing: 4

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: actionBarRow.implicitWidth
                    contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    RowLayout {
                        id: actionBarRow
                        height: parent.height
                        spacing: 4

                        Skin.Button {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: Mixxx.MobileLibrary.autoDjEnabled ? 68 : 90
                            activeColor: Mixxx.MobileLibrary.autoDjEnabled ? "#EF4444" : "#22C55E"
                            backgroundColor: Mixxx.MobileLibrary.autoDjEnabled ? "#7F1D1D" : "#15803D"
                            normalColor: "#FFFFFF"
                            font.bold: true
                            font.pixelSize: 9
                            text: Mixxx.MobileLibrary.autoDjEnabled
                                    ? qsTr("DETENER")
                                    : qsTr("ACTIVAR")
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

                        IconActionBtn {
                            iconPath: "images/icons/tabler/playlist.svg"
                            tipText: qsTr("Lista / Caja")
                            baseColor: "#14273D"
                            onClicked: {
                                collectionPickerPopup.collections = Mixxx.MobileLibrary.autoDjCollections();
                                collectionPickerPopup.open();
                            }
                        }

                        IconActionBtn {
                            iconPath: "images/icons/tabler/arrows-exchange.svg"
                            tipText: qsTr("Mezclar ahora")
                            enabledBtn: Mixxx.MobileLibrary.autoDjEnabled
                            onClicked: Mixxx.MobileLibrary.fadeAutoDjNow()
                        }

                        IconActionBtn {
                            iconPath: "images/icons/tabler/player-skip-forward.svg"
                            tipText: qsTr("Saltar pista")
                            enabledBtn: Mixxx.MobileLibrary.autoDjQueueCount > 0
                            onClicked: Mixxx.MobileLibrary.skipAutoDjNext()
                        }

                        IconActionBtn {
                            iconPath: "images/icons/tabler/arrows-shuffle.svg"
                            tipText: qsTr("Aleatorio")
                            enabledBtn: Mixxx.MobileLibrary.autoDjQueueCount > 1
                            onClicked: Mixxx.MobileLibrary.shuffleAutoDjQueue()
                        }

                        IconActionBtn {
                            iconPath: "images/icons/tabler/wave-sine.svg"
                            tipText: qsTr("Flow Sort (armonia y BPM)")
                            baseColor: "#102836"
                            enabledBtn: Mixxx.MobileLibrary.autoDjQueueCount > 2
                            onClicked: {
                                const n = Mixxx.MobileLibrary.sortAutoDjByHarmony();
                                root.flowStatus = n > 0 ? qsTr("Armonia (%1)").arg(n) : "";
                            }
                        }

                        // Subtle divider
                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 20
                            color: "#2A3547"
                        }

                        // Transition seconds with clock SVG (replaces "Transicion:" label)
                        Image {
                            Layout.preferredWidth: 14
                            Layout.preferredHeight: 14
                            source: Qt.resolvedUrl("images/icons/tabler/clock.svg")
                            sourceSize.width: 28
                            sourceSize.height: 28
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        Skin.Button {
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: 24
                            backgroundColor: "#1B2333"
                            normalColor: "#FFFFFF"
                            font.bold: true
                            text: "-"
                            onClicked: Mixxx.MobileLibrary.autoDjTransitionSeconds = Math.max(1, Mixxx.MobileLibrary.autoDjTransitionSeconds - 1)
                        }

                        Text {
                            text: Mixxx.MobileLibrary.autoDjTransitionSeconds + "s"
                            color: "#38BDF8"
                            font.bold: true
                            font.pixelSize: 10
                            Layout.preferredWidth: 24
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Skin.Button {
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: 24
                            backgroundColor: "#1B2333"
                            normalColor: "#FFFFFF"
                            font.bold: true
                            text: "+"
                            onClicked: Mixxx.MobileLibrary.autoDjTransitionSeconds = Math.min(60, Mixxx.MobileLibrary.autoDjTransitionSeconds + 1)
                        }

                        // 4 transition mode SVG buttons (skip silence is always enforced)
                        Repeater {
                            model: root.transitionModes
                            IconActionBtn {
                                required property var modelData
                                iconPath: modelData.icon
                                tipText: modelData.tip
                                active: Mixxx.MobileLibrary.autoDjTransitionMode === modelData.id
                                onClicked: Mixxx.MobileLibrary.autoDjTransitionMode = modelData.id
                            }
                        }

                        Skin.Button {
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: 50
                            readonly property bool syncOn: Mixxx.MobileLibrary.autoDjAutoSync
                            activeColor: "#22C55E"
                            backgroundColor: syncOn ? "#14532D" : "#1B2333"
                            normalColor: syncOn ? "#86EFAC" : "#CBD5E1"
                            font.bold: true
                            font.pixelSize: 9
                            text: "SYNC"
                            onClicked: Mixxx.MobileLibrary.autoDjAutoSync = !syncOn
                        }
                    }
                }

                // Clear queue pinned on the right
                IconActionBtn {
                    iconPath: "images/icons/tabler/trash.svg"
                    tipText: qsTr("Vaciar cola")
                    danger: true
                    enabledBtn: Mixxx.MobileLibrary.autoDjQueueCount > 0
                    onClicked: {
                        root.flowStatus = "";
                        Mixxx.MobileLibrary.clearAutoDjQueue();
                    }
                }
            }
        }

        // Error banner (only shown when there is an active error)
        Text {
            visible: Mixxx.MobileLibrary.autoDjErrorText.length > 0
            Layout.fillWidth: true
            Layout.leftMargin: 4
            color: "#F87171"
            font.pixelSize: 10
            font.bold: true
            text: Mixxx.MobileLibrary.autoDjErrorText
            elide: Text.ElideRight
        }

        // Flat dense queue list (no boxed cards, maximum vertical rows)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            ListView {
                id: queueList
                anchors.fill: parent
                spacing: 0
                clip: true
                model: Mixxx.MobileLibrary.autoDjQueueTracks

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    width: queueList.width
                    height: 36
                    color: index === 0 ? "#102033" : (index % 2 === 0 ? "#0A0F17" : "#0D131D")

                    // Cyan accent bar on NEXT track
                    Rectangle {
                        visible: index === 0
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 3
                        color: "#38BDF8"
                    }

                    // Hairline bottom divider
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: "#1B2432"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: index === 0 ? 8 : 6
                        anchors.rightMargin: 4
                        spacing: 6

                        Text {
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignHCenter
                            text: index === 0 ? qsTr("SIG") : ("#" + modelData.position)
                            color: index === 0 ? "#7DD3FC" : "#64748B"
                            font.bold: true
                            font.pixelSize: 9
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                Layout.fillWidth: true
                                text: modelData.title
                                color: "#F8FAFC"
                                font.bold: true
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (modelData.artist ? modelData.artist + "  ·  " : "") + modelData.bpm + " BPM  ·  " + modelData.duration
                                color: "#94A3B8"
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }

                        IconActionBtn {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            iconSize: 14
                            iconPath: "images/icons/tabler/chevron-up.svg"
                            tipText: qsTr("Subir")
                            enabledBtn: index > 0
                            baseColor: "#141C29"
                            onClicked: Mixxx.MobileLibrary.moveAutoDjTrack(modelData.row, modelData.row - 1)
                        }
                        IconActionBtn {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            iconSize: 14
                            iconPath: "images/icons/tabler/chevron-down.svg"
                            tipText: qsTr("Bajar")
                            enabledBtn: index < queueList.count - 1
                            baseColor: "#141C29"
                            onClicked: Mixxx.MobileLibrary.moveAutoDjTrack(modelData.row, modelData.row + 1)
                        }
                        IconActionBtn {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            iconSize: 13
                            iconPath: "images/icons/tabler/x.svg"
                            tipText: qsTr("Quitar de la cola")
                            danger: true
                            onClicked: Mixxx.MobileLibrary.removeAutoDjTrack(modelData.row)
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: Mixxx.MobileLibrary.autoDjQueueCount === 0
                color: "#64748B"
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("La cola de AutoMix esta vacia.\nUsa el icono de lista/caja arriba o '+ AUTO' en la Biblioteca.")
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
                Rectangle {
                    Layout.preferredHeight: 26
                    Layout.preferredWidth: 26
                    radius: 6
                    color: closePickerMa.pressed ? "#334155" : "#1E293B"
                    border.color: "#334155"
                    border.width: 1

                    Image {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        source: Qt.resolvedUrl("images/icons/tabler/x.svg")
                        sourceSize.width: 28
                        sourceSize.height: 28
                        fillMode: Image.PreserveAspectFit
                    }
                    MouseArea {
                        id: closePickerMa
                        anchors.fill: parent
                        onClicked: collectionPickerPopup.close()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("Al elegir una Lista o Caja se reemplaza la cola actual para que puedas revisarla y luego pulsar ACTIVAR.")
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
