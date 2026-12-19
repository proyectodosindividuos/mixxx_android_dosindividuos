import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Controls 2.15
import QtQuick.Layouts
import "../Theme"

Rectangle {
    id: root

    property bool active: false
    property string tooltipTitle: ""
    property string tooltipText: ""

    signal pressed

    implicitWidth: 20
    implicitHeight: 20
    width: 20
    height: 20
    border.color: (root.active || tipPopup.visible) ? "#3898EC" : "#6B7687"
    border.width: 1
    color: (root.active || tipPopup.visible) ? "#163047" : "#1C212B"
    radius: height / 2

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        anchors.margins: -6

        onClicked: {
            if (root.tooltipText.length > 0) {
                if (tipPopup.visible) {
                    tipPopup.close();
                } else {
                    tipPopup.open();
                }
            }
            root.pressed();
        }
    }

    Text {
        anchors.centerIn: parent
        color: (root.active || tipPopup.visible) ? "#7CC4FA" : "#C5CEDB"
        font.pixelSize: 12
        font.bold: true
        text: "i"
    }

    Popup {
        id: tipPopup

        x: Math.max(-220, Math.min(24, -width + root.width))
        y: root.height + 6
        width: 280
        padding: 10
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: "#151A22"
            border.color: "#3898EC"
            border.width: 1
            radius: 8
        }

        contentItem: ColumnLayout {
            spacing: 4

            Text {
                Layout.fillWidth: true
                visible: root.tooltipTitle.length > 0
                color: "#7CC4FA"
                font.pixelSize: 12
                font.bold: true
                wrapMode: Text.WordWrap
                text: root.tooltipTitle
            }

            Text {
                Layout.fillWidth: true
                color: "#E2E8F0"
                font.pixelSize: 11
                lineHeight: 1.25
                wrapMode: Text.WordWrap
                text: root.tooltipText
            }
        }
    }
}
