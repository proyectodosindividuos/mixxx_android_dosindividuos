import QtQuick
import QtQuick.Layouts

// Unified Graphite Industrial + ELYSIUM Dark Card (immune to light-skin Theme overrides)
Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property color accentColor: "#FF6A1A"
    property int cardPadding: 12
    default property alias contentData: bodyColumn.data
    property alias headerAction: headerRightSlot.data

    color: "#1D2128"
    radius: 8
    border.color: "#323945"
    border.width: 1
    implicitHeight: mainColumn.implicitHeight + cardPadding * 2

    ColumnLayout {
        id: mainColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: root.cardPadding
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            visible: root.title.length > 0 || root.subtitle.length > 0
            spacing: 8

            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: root.accentColor
                Layout.alignment: Qt.AlignVCenter
            }

            Text {
                Layout.fillWidth: true
                text: root.title
                color: "#EEF2F7"
                font.pixelSize: 12
                font.bold: true
                font.letterSpacing: 0.6
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            Text {
                visible: root.subtitle.length > 0
                text: root.subtitle
                color: "#8E98A8"
                font.pixelSize: 10
                font.family: "monospace"
                verticalAlignment: Text.AlignVCenter
            }

            RowLayout {
                id: headerRightSlot
                spacing: 6
                Layout.alignment: Qt.AlignVCenter
            }
        }

        ColumnLayout {
            id: bodyColumn
            Layout.fillWidth: true
            spacing: 8
        }
    }
}
