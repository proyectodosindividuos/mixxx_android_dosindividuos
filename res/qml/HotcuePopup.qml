import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import "Theme"

Popup {
    id: root

    required property Hotcue hotcue

    parent: Overlay.overlay
    anchors.centerIn: Overlay.overlay
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    contentHeight: colorGrid.implicitHeight + clearButton.implicitHeight + 12
    contentWidth: colorGrid.implicitWidth
    dim: true
    focus: true
    modal: true
    padding: 10

    background: Rectangle {
        color: "#161b24"
        border.color: "#323946"
        border.width: 1
        radius: 8
    }
    enter: Transition {
        NumberAnimation {
            duration: 100
            from: 0
            properties: "opacity"
            to: 1
        }
    }
    exit: Transition {
        NumberAnimation {
            duration: 100
            from: 1
            properties: "opacity"
            to: 0
        }
    }

    Grid {
        id: colorGrid

        columns: 6
        spacing: 6

        Repeater {
            model: Mixxx.Config.hotcueColorPalette

            Rectangle {
                required property color modelData

                border.color: Qt.colorEqual(modelData, root.hotcue.color) ? "#ffffff" : "#2b3240"
                border.width: Qt.colorEqual(modelData, root.hotcue.color) ? 2 : 1
                color: modelData
                height: 36
                radius: 6
                width: 36

                MouseArea {
                    anchors.fill: parent

                    onClicked: {
                        root.hotcue.setColor(parent.color);
                        root.close();
                    }
                }
            }
        }
    }
    Skin.Button {
        id: clearButton

        activeColor: Theme.deckActiveColor
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: colorGrid.bottom
        anchors.topMargin: 8
        text: qsTr("Clear")

        onPressed: root.hotcue.clear = 1
        onReleased: root.hotcue.clear = 0
    }
}
