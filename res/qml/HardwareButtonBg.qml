import QtQuick 2.12
import "Theme"

Item {
    id: root

    property bool active: false
    property bool pressed: false
    property color activeColor: Theme.deckActiveColor
    property bool showLedEdge: false
    property string customSource: ""
    property string customPressedSource: ""
    property bool circular: false

    readonly property string resolvedNormalSource: customSource !== "" ? customSource : Theme.imgButton
    readonly property string resolvedPressedSource: customPressedSource !== "" ? customPressedSource : (customSource !== "" ? customSource : Theme.imgButtonPressed)

    BorderImage {
        visible: !root.circular
        anchors.fill: parent
        source: (root.active || root.pressed) ? root.resolvedPressedSource : root.resolvedNormalSource
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        border {
            top: 6
            left: 6
            right: 6
            bottom: 6
        }
    }

    Image {
        visible: root.circular
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height)
        height: width
        source: (root.active || root.pressed) ? root.resolvedPressedSource : root.resolvedNormalSource
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    Rectangle {
        visible: !root.circular
        anchors.fill: parent
        anchors.margins: 2
        radius: 2
        color: root.activeColor
        opacity: root.pressed ? 0.42 : (root.active ? 0.28 : 0.0)
    }

    Rectangle {
        visible: !root.circular && (root.showLedEdge || root.active)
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
