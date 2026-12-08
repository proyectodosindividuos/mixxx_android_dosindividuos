import "." as Skin
import Mixxx 1.0 as Mixxx

Skin.Button {
    id: root

    required property string group
    required property string key
    property bool toggleable: false

    function toggle() {
        controlBehavior.toggleControl();
    }

    highlight: controlBehavior.isActive
    onPressed: {
        if (Mixxx.ControllerLearning.active) {
            Mixxx.ControllerLearning.tapUiControl(root.group, root.key);
            return;
        }
        controlBehavior.pressPrimary();
    }
    onReleased: {
        if (Mixxx.ControllerLearning.active) {
            return;
        }
        controlBehavior.releasePrimary();
    }

    ControlProxyButtonBehavior {
        id: controlBehavior

        group: root.group
        key: root.key
        toggleable: root.toggleable
        handlePointerInput: false
    }
}
