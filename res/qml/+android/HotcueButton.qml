import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12

Skin.Button {
    id: root

    required property int hotcueNumber
    required property string group

    text: hotcueNumber
    activeColor: hotcueBehavior.hotcueColor
    highlight: hotcueBehavior.isSet

    HotcueButtonBehavior {
        id: hotcueBehavior

        group: root.group
        hotcueNumber: root.hotcueNumber
        handlePointerInput: false

        onCleared: {
            popup.close();
        }

        onPopupRequested: function(mouseX, mouseY) {
            popup.x = mouseX;
            popup.y = mouseY;
            popup.open();
        }
    }

    Skin.HotcuePopup {
        id: popup

        hotcue: hotcue
    }

    Skin.Hotcue {
        id: hotcue

        group: root.group
        hotcueNumber: root.hotcueNumber
    }

    onPressed: {
        hotcueBehavior.pressPrimary();
    }
    onReleased: {
        hotcueBehavior.releasePrimary();
    }
    onCanceled: {
        hotcueBehavior.releasePrimary();
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton

        onPressed: function(mouse) {
            hotcueBehavior.pressSecondary(mouse.x, mouse.y);
        }
        onReleased: {
            hotcueBehavior.releaseSecondary();
        }
        onCanceled: {
            hotcueBehavior.releaseSecondary();
        }
    }

    // A touchscreen has no right mouse button, so a long press stands in for
    // it and opens the hotcue popup. The default DragThreshold policy only
    // takes a passive grab, leaving the button itself to handle the press.
    TapHandler {
        id: longPressHandler

        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.DragThreshold

        onLongPressed: {
            const position = longPressHandler.point.position;
            hotcueBehavior.pressSecondary(position.x, position.y);
            hotcueBehavior.releaseSecondary();
        }
    }

    // Playhead pass-over flash (white border + brief 1.0->1.07->1.0 scale)
    property real lastPlayPos: -1
    Mixxx.ControlProxy { id: hcPosProxy; group: root.group; key: "hotcue_" + root.hotcueNumber + "_position" }
    Mixxx.ControlProxy { id: hcSamplesProxy; group: root.group; key: "track_samples" }
    Mixxx.ControlProxy { id: hcPlayProxy; group: root.group; key: "play_indicator" }
    Mixxx.ControlProxy { id: hcPlayPosProxy; group: root.group; key: "playposition" }

    Rectangle {
        id: hcPassFlash
        anchors.fill: parent
        radius: 6
        color: "transparent"
        border.color: "#FFFFFF"
        border.width: 2.5
        opacity: 0
        z: 10
    }
    SequentialAnimation {
        id: hcPassPulse
        ParallelAnimation {
            NumberAnimation { target: hcPassFlash; property: "opacity"; from: 0.0; to: 0.95; duration: 80 }
            NumberAnimation { target: root; property: "scale"; from: 1.0; to: 1.07; duration: 90 }
        }
        ParallelAnimation {
            NumberAnimation { target: hcPassFlash; property: "opacity"; to: 0.0; duration: 170 }
            NumberAnimation { target: root; property: "scale"; to: 1.0; duration: 160 }
        }
    }
    Connections {
        target: hcPlayPosProxy
        function onValueChanged() {
            if (!hotcueBehavior.isSet || hcPlayProxy.value <= 0 || hcPosProxy.value < 0 || hcSamplesProxy.value <= 0) {
                root.lastPlayPos = hcPlayPosProxy.value;
                return;
            }
            const cueNorm = hcPosProxy.value / hcSamplesProxy.value;
            if (root.lastPlayPos >= 0 && root.lastPlayPos < cueNorm && hcPlayPosProxy.value >= cueNorm) {
                hcPassPulse.restart();
            }
            root.lastPlayPos = hcPlayPosProxy.value;
        }
    }
}
