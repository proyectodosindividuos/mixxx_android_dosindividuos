import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick
import "Effects" as Effects

Item {
    id: root

    implicitHeight: columns.implicitHeight > 0 ? columns.implicitHeight : (showFourUnitsControl.value > 0 ? 170 : 85)
    height: visible ? implicitHeight : 0
    clip: true

    Row {
        id: columns

        width: root.width

        Column {
            width: parent.width / 2

            Effects.EffectUnit {
                unitNumber: 1
                width: parent.width
            }
            Effects.EffectUnit {
                unitNumber: 3
                visible: showFourUnitsControl.value > 0
                width: parent.width
            }
        }
        Column {
            width: parent.width / 2

            Effects.EffectUnit {
                unitNumber: 2
                width: parent.width
            }
            Effects.EffectUnit {
                unitNumber: 4
                visible: showFourUnitsControl.value > 0
                width: parent.width
            }
        }
    }
    Skin.SectionBackground {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.horizontalCenter
        anchors.top: parent.top
        z: -1
    }
    Skin.SectionBackground {
        anchors.bottom: parent.bottom
        anchors.left: parent.horizontalCenter
        anchors.right: parent.right
        anchors.top: parent.top
        z: -1
    }
    Mixxx.ControlProxy {
        id: showFourUnitsControl

        group: "[Skin]"
        key: "show_4effectunits"
    }

    // Default routing: FX 1 (left) -> Deck 1, FX 2 (right) -> Deck 2
    Mixxx.ControlProxy { id: fx1Deck1Ctrl; group: "[EffectRack1_EffectUnit1]"; key: "group_[Channel1]_enable" }
    Mixxx.ControlProxy { id: fx2Deck2Ctrl; group: "[EffectRack1_EffectUnit2]"; key: "group_[Channel2]_enable" }

    function applySavedOrDefaultFx() {
        let state = {};
        try {
            const raw = Mixxx.MobileLibrary.loadFxState();
            if (raw && raw.length > 2) {
                state = JSON.parse(raw);
            }
        } catch (e) {
            state = {};
        }
        // Apply default deck routing if user never saved an explicit override
        if (!state.routingInitialized) {
            fx1Deck1Ctrl.value = 1;
            fx2Deck2Ctrl.value = 1;
            state.routingInitialized = true;
            try {
                Mixxx.MobileLibrary.saveFxState(JSON.stringify(state));
            } catch (e) {}
        }
        // Restore all 6 saved effect slots (FX1_1..3, FX2_1..3)
        if (state.slots && typeof state.slots === "object") {
            for (let u = 1; u <= 2; ++u) {
                const unit = Mixxx.EffectsManager.getEffectUnit(u);
                if (!unit) continue;
                for (let s = 1; s <= 3; ++s) {
                    const key = u + "_" + s;
                    const savedId = state.slots[key];
                    if (typeof savedId === "string") {
                        const slot = unit.getEffectSlot(s);
                        if (slot && slot.effectId !== savedId) {
                            slot.effectId = savedId;
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        fx1Deck1Ctrl.value = 1;
        fx2Deck2Ctrl.value = 1;
        fxRestoreTimer.start();
    }

    Timer {
        id: fxRestoreTimer
        interval: 600
        repeat: false
        onTriggered: root.applySavedOrDefaultFx()
    }
}
