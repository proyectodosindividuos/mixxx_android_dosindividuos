import QtQuick 2.12
import "Theme"

Item {
    id: root

    property bool active: false
    property bool pressed: false
    property color activeColor: Theme.deckActiveColor
    property bool showLedEdge: false

    BorderImage {
        anchors.fill: parent
        source: (root.active || root.pressed) ? Theme.imgButtonPressed : Theme.imgButton
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        border {
            top: 6
            left: 6
            right: 6
            bottom: 6
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 2
        color: root.activeColor
        opacity: root.pressed ? 0.42 : (root.active ? 0.28 : 0.0)
    }

    Rectangle {
        visible: root.showLedEdge || root.active
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 3
        anchors.rightMargin: 3
        height: 2
        radius: 1
        color: root.activeColor
        opacity: root.active ? 0.95 : 0.45
    }
}
