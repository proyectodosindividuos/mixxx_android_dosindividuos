import QtQuick 2.12

Rectangle {
    id: root

    property color pulseColor: "#00e5ff"
    property Item targetScaleItem: parent

    anchors.fill: parent
    radius: parent && parent.radius !== undefined ? parent.radius : 3
    color: pulseColor
    border.color: "#ffffff"
    border.width: 1
    opacity: 0
    z: 10
    visible: opacity > 0.01

    function trigger(customColor) {
        if (customColor !== undefined) {
            pulseColor = customColor;
        }
        pulseAnim.restart();
    }

    ParallelAnimation {
        id: pulseAnim

        NumberAnimation {
            target: root
            property: "opacity"
            from: 0.50
            to: 0.0
            duration: 180
            easing.type: Easing.OutCubic
        }
        SequentialAnimation {
            running: false
            NumberAnimation {
                target: root.targetScaleItem
                property: "scale"
                from: 0.95
                to: 1.0
                duration: 180
                easing.type: Easing.OutBack
            }
        }
    }
}
