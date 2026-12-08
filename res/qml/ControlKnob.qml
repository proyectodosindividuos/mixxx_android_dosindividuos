import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12

Skin.Knob {
    id: root

    property alias group: control.group
    property alias key: control.key

    value: control.parameter

    onTurned: {
        if (Mixxx.ControllerLearning.active) {
            return;
        }
        control.parameter = value;
    }

    Mixxx.ControlProxy {
        id: control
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
