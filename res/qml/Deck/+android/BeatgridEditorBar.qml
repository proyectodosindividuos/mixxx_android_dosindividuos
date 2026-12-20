import QtQuick
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx

// Compact Anchored Dynamic Beatgrid Editor Bar (6–8 px corners, zero ovals)
Rectangle {
    id: root

    property string group: "[Channel1]"
    readonly property var player: Mixxx.PlayerManager.getPlayer(root.group)
    signal closed()

    visible: false
    color: "#12161E"
    border.color: "#2B3444"
    border.width: 1
    radius: 8
    implicitHeight: 68

    onVisibleChanged: {
        if (visible && player) {
            player.beginBeatgridEdit();
        }
    }

    component GridBtn: Rectangle {
        id: btn
        property string label: ""
        property color bg: "#1E2532"
        property color stroke: "#364152"
        property color fg: "#E2E8F0"
        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: 26
        radius: 6
        color: ma.pressed ? Qt.lighter(bg, 1.25) : bg
        border.color: stroke
        border.width: 1

        Text {
            anchors.centerIn: parent
            text: btn.label
            color: btn.fg
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            onClicked: btn.clicked()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 4

        // Row 1: Anchor actions + Cancel / Save
        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            GridBtn {
                label: qsTr("Anclar Inicio")
                bg: "#0C3B54"
                stroke: "#0EA5E9"
                fg: "#7DD3FC"
                onClicked: if (root.player) root.player.anchorSetStart()
            }
            GridBtn {
                label: qsTr("Compás")
                onClicked: if (root.player) root.player.anchorAddDownbeat()
            }
            GridBtn {
                label: qsTr("Beat")
                onClicked: if (root.player) root.player.anchorAddBeat()
            }
            GridBtn {
                label: qsTr("Eliminar")
                bg: "#2D191C"
                stroke: "#DC2626"
                fg: "#FCA5A5"
                onClicked: if (root.player) root.player.anchorRemoveNearest()
            }
            GridBtn {
                label: qsTr("⇄ Serato")
                bg: "#182436"
                stroke: "#3898EC"
                fg: "#93C5FD"
                onClicked: if (root.player) root.player.importSeratoBeatgridFromFile(true)
            }
            GridBtn {
                label: qsTr("Cancelar")
                bg: "#262B35"
                stroke: "#475569"
                onClicked: {
                    if (root.player) root.player.cancelBeatgridEdit();
                    root.visible = false;
                    root.closed();
                }
            }
            GridBtn {
                label: qsTr("Guardar")
                bg: "#12422B"
                stroke: "#12B76A"
                fg: "#6EE7B7"
                onClicked: {
                    if (root.player) root.player.saveBeatgridEdit();
                    root.visible = false;
                    root.closed();
                }
            }
        }

        // Row 2: Adjust spacing / Shift segment / Live anchor status
        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Text {
                text: qsTr("Ajustar")
                color: "#94A3B8"
                font.pixelSize: 10
                font.bold: true
            }
            GridBtn {
                Layout.fillWidth: false
                Layout.preferredWidth: 44
                label: "←"
                onClicked: if (root.player) root.player.anchorAdjustSpacing(0.995)
            }
            GridBtn {
                Layout.fillWidth: false
                Layout.preferredWidth: 44
                label: "→"
                onClicked: if (root.player) root.player.anchorAdjustSpacing(1.005)
            }

            Item { Layout.preferredWidth: 8 }

            Text {
                text: qsTr("Mover")
                color: "#94A3B8"
                font.pixelSize: 10
                font.bold: true
            }
            GridBtn {
                Layout.fillWidth: false
                Layout.preferredWidth: 44
                label: "<"
                onClicked: if (root.player) root.player.anchorShiftSegment(-5.0)
            }
            GridBtn {
                Layout.fillWidth: false
                Layout.preferredWidth: 44
                label: ">"
                onClicked: if (root.player) root.player.anchorShiftSegment(5.0)
            }

            Item { Layout.fillWidth: true }

            Text {
                color: "#38BDF8"
                font.pixelSize: 10
                font.bold: true
                text: root.player
                      ? qsTr("Anclas: %1 · Tramo: %2 BPM").arg(root.player.beatgridAnchorCount).arg(root.player.beatgridSegmentBpm.toFixed(1))
                      : ""
            }
        }
    }
}
