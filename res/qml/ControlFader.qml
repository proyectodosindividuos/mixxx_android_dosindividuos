import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12

Skin.Fader {
    id: root

    required property string group
    required property string key

    value: control.parameter

    onMoved: function (value) {
        if (Mixxx.ControllerLearning.active) {
            return;
        }
        control.parameter = value;
    }

    Mixxx.ControlProxy {
        id: control

        group: root.group
        key: root.key
    }
    TapHandler {
        enabled: Mixxx.ControllerLearning.active
        onTapped: Mixxx.ControllerLearning.tapUiControl(root.group, root.key)
    }
    TapHandler {
        enabled: !Mixxx.ControllerLearning.active
        onDoubleTapped: control.reset()
    }
    TapHandler {
        acceptedButtons: Qt.RightButton

        onTapped: control.reset()
    }
}
