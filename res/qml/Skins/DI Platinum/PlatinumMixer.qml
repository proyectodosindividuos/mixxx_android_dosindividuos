import "../.." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Layouts
import "../../Theme"

// DI Platinum — 4-Column Modular Brushed Aluminum Mixer
// - Col 1 & 4: Color-coded genuinely rotating 3D knobs (HIGH blue, MID green,
//   LOW orange, FILTER white) + QuickFX Preset selector
// - Col 2 & 3: GAIN (silver bevel), neutral platinum Volume Fader, 10-LED VU strip,
//   and Headphone CUE (PFL — sole location when Mixer is visible)
// - Bottom full-width Crossfader with 1/2 deck assignment + 100% MIDI Learn
Rectangle {
    id: root

    property var groups: ["[Channel1]", "[Channel2]"]
    property bool show4decks: false

    implicitWidth: 204
    implicitHeight: 240
    color: "#D4DAE3"
    radius: 7
    border.color: "#9AA5B4"
    border.width: 1
    clip: true

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("images/panel_alu_matte.png")
        fillMode: Image.Tile
        opacity: 0.96
    }

    readonly property string g1: groups && groups.length > 0 ? groups[0] : "[Channel1]"
    readonly property string g2: groups && groups.length > 1 ? groups[1] : "[Channel2]"
    readonly property color accentBlue: "#3898EC"
    readonly property color inkDark: "#18202C"

    Mixxx.ControlProxy {
        id: xfaderDisabledControl
        group: "[Master]"
        key: "crossfader_disabled"
    }

    // Reusable 1:1 Rotating Aluminum Knob Cell
    component PlatinumKnobCell: Item {
        id: kCell
        property string label: ""
        property color labelColor: "#334155"
        property string knobGroup: ""
        property string knobKey: ""
        property string statusKey: ""
        property bool invertStatusOpacity: false
        property color arcColor: "#3898EC"
        property url knobImg: Qt.resolvedUrl("images/knob_silver_bevel.png")

        readonly property real knobSide: Math.max(18, Math.floor(Math.min(width - 2, height - 10)))

        Mixxx.ControlProxy {
            id: stCtrl
            group: kCell.knobGroup
            key: kCell.statusKey !== "" ? kCell.statusKey : kCell.knobKey
        }

        Column {
            anchors.centerIn: parent
            spacing: 1

            Item {
                width: kCell.knobSide
                height: kCell.knobSide
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: kCell.statusKey === "" ? 1.0 : (kCell.invertStatusOpacity ? (stCtrl.value > 0 ? 1.0 : 0.45) : (stCtrl.value > 0 ? 0.45 : 1.0))

                Skin.ControlKnob {
                    anchors.fill: parent
                    group: kCell.knobGroup
                    key: kCell.knobKey
                    color: kCell.arcColor
                    backgroundSource: kCell.knobImg
                }

                TapHandler {
                    enabled: kCell.statusKey !== "" && !Mixxx.ControllerLearning.active
                    onDoubleTapped: stCtrl.value = stCtrl.value > 0 ? 0 : 1
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: kCell.label
                font.bold: true
                font.pixelSize: 6
                color: kCell.labelColor
                visible: kCell.label !== ""
            }
        }
    }

    // Outer EQ Column (HIGH blue, MID green, LOW orange, FILTER white + QuickFX Preset)
    component PlatinumEqColumn: ColumnLayout {
        id: eqCol
        required property string chGroup
        spacing: 2

        PlatinumKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "HIGH"
            labelColor: "#1D4ED8"
            knobGroup: "[EqualizerRack1_" + eqCol.chGroup + "_Effect1]"
            knobKey: "parameter3"
            statusKey: "button_parameter3"
            arcColor: "#3898EC"
            knobImg: Qt.resolvedUrl("images/knob_alu_blue.png")
        }

        PlatinumKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "MID"
            labelColor: "#15803D"
            knobGroup: "[EqualizerRack1_" + eqCol.chGroup + "_Effect1]"
            knobKey: "parameter2"
            statusKey: "button_parameter2"
            arcColor: "#22C55E"
            knobImg: Qt.resolvedUrl("images/knob_alu_green.png")
        }

        PlatinumKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "LOW"
            labelColor: "#C2410C"
            knobGroup: "[EqualizerRack1_" + eqCol.chGroup + "_Effect1]"
            knobKey: "parameter1"
            statusKey: "button_parameter1"
            arcColor: "#F97316"
            knobImg: Qt.resolvedUrl("images/knob_alu_orange.png")
        }

        PlatinumKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "FILTER"
            labelColor: "#0F172A"
            knobGroup: "[QuickEffectRack1_" + eqCol.chGroup + "]"
            knobKey: "super1"
            statusKey: "enabled"
            invertStatusOpacity: true
            arcColor: root.accentBlue
            knobImg: Qt.resolvedUrl("images/knob_alu_white.png")
        }

        Mixxx.ControlProxy {
            id: fxSelect
            group: "[QuickEffectRack1_" + eqCol.chGroup + "]"
            key: "loaded_chain_preset"
        }

        Skin.ComboBox {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 16
            Layout.minimumHeight: 16
            Layout.maximumHeight: 16
            clip: true
            currentIndex: fxSelect.value == -1 ? 0 : fxSelect.value
            font.pixelSize: 7
            indicator.width: 0
            model: Mixxx.EffectsManager.quickChainPresetModel
            popupMaxItem: 8
            popupWidth: 185
            spacing: 1
            textRole: "display"
            onActivated: index => {
                fxSelect.value = index;
            }
        }
    }

    // Inner Channel Column (GAIN silver, Volume Fader, 10-LED VU, Headphone CUE)
    component PlatinumChannelColumn: ColumnLayout {
        id: chCol
        required property string chGroup
        spacing: 3

        Mixxx.ControlProxy { id: pflCtrl; group: chCol.chGroup; key: "pfl" }
        Mixxx.ControlProxy { id: vuCtrl; group: chCol.chGroup; key: "vu_meter" }

        PlatinumKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 40
            Layout.minimumHeight: 34
            Layout.maximumHeight: 44
            label: "GAIN"
            labelColor: "#334155"
            knobGroup: chCol.chGroup
            knobKey: "pregain"
            arcColor: root.accentBlue
            knobImg: Qt.resolvedUrl("images/knob_silver_bevel.png")
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 3
                color: "#B4BECC"
                border.color: "#8E9AAF"
                border.width: 1
                clip: true

                Skin.ControlFader {
                    anchors.fill: parent
                    anchors.margins: 1
                    group: chCol.chGroup
                    key: "volume"
                    bar.enabled: false
                    backgroundMargin: 0
                    bg: Qt.resolvedUrl("images/fader_track_v.svg")
                    fg: Qt.resolvedUrl("images/fader_cap_platinum_v.png")
                    handleImage.width: 24
                    handleImage.height: 14
                }
            }

            // 10-segment Vertical Micro-LED VU Strip
            Rectangle {
                Layout.fillHeight: true
                Layout.fillWidth: false
                Layout.preferredWidth: 8
                Layout.minimumWidth: 8
                Layout.maximumWidth: 8
                radius: 2
                color: "#0B0E14"
                border.color: "#475569"
                border.width: 1

                Column {
                    anchors.fill: parent
                    anchors.margins: 1
                    spacing: 1

                    Repeater {
                        model: 10
                        Rectangle {
                            required property int index
                            readonly property int segFromBottom: 9 - index
                            readonly property real threshold: segFromBottom / 10.0
                            readonly property bool lit: vuCtrl.value > threshold
                            readonly property color segColor: segFromBottom >= 8 ? "#EF4444" : (segFromBottom >= 6 ? "#F59E0B" : "#22C55E")
                            width: parent.width
                            height: Math.max(2, (parent.height - 9) / 10)
                            radius: 1
                            color: lit ? segColor : "#1E293B"
                        }
                    }
                }
            }
        }

        // Headphone CUE (PFL) Button
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 20
            Layout.minimumHeight: 20
            Layout.maximumHeight: 20
            radius: 4
            color: pflCtrl.value > 0 ? "#1D4ED8" : "#1E293B"
            border.width: 1
            border.color: pflCtrl.value > 0 ? root.accentBlue : "#475569"

            Row {
                anchors.centerIn: parent
                spacing: 3
                Image {
                    width: 11
                    height: 11
                    anchors.verticalCenter: parent.verticalCenter
                    source: Qt.resolvedUrl("../../images/icons/tabler/headphones.svg")
                    sourceSize: Qt.size(22, 22)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CUE"
                    font.bold: true
                    font.pixelSize: 7
                    color: "#FFFFFF"
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (Mixxx.ControllerLearning.tapUiControl(chCol.chGroup, "pfl")) return;
                    pflCtrl.value = pflCtrl.value > 0 ? 0 : 1;
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 4

        // Main 4-Column Mixer Body
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3

            PlatinumEqColumn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                chGroup: root.g1
            }

            PlatinumChannelColumn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                chGroup: root.g1
            }

            PlatinumChannelColumn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                chGroup: root.g2
            }

            PlatinumEqColumn {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                chGroup: root.g2
            }
        }

        // Bottom Crossfader Bar with 1/2 Assignment
        Rectangle {
            visible: xfaderDisabledControl.value <= 0
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            Layout.minimumHeight: 26
            Layout.maximumHeight: 30
            radius: 4
            color: "#C4CCD8"
            border.color: "#8E9AAF"
            border.width: 1

            Mixxx.ControlProxy { id: orient1; group: root.g1; key: "orientation" }
            Mixxx.ControlProxy { id: orient2; group: root.g2; key: "orientation" }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 2
                spacing: 3

                // Deck 1 Left/Center Assignment
                Column {
                    Layout.preferredWidth: 16
                    Layout.fillHeight: true
                    spacing: 2

                    Rectangle {
                        width: parent.width
                        height: Math.floor((parent.height - 2) / 2)
                        radius: 2
                        color: orient1.value === 0 ? root.accentBlue : "#94A3B8"
                        Text {
                            anchors.centerIn: parent
                            text: "1"
                            font.bold: true
                            font.pixelSize: 6
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.tapUiControl(root.g1, "orientation_left")) return;
                                orient1.value = (orient1.value === 0) ? 1 : 0;
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Math.floor((parent.height - 2) / 2)
                        radius: 2
                        color: orient2.value === 0 ? root.accentBlue : "#94A3B8"
                        Text {
                            anchors.centerIn: parent
                            text: "2"
                            font.bold: true
                            font.pixelSize: 6
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.tapUiControl(root.g2, "orientation_left")) return;
                                orient2.value = (orient2.value === 0) ? 1 : 0;
                            }
                        }
                    }
                }

                // Horizontal Platinum Crossfader
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Skin.ControlFader {
                        anchors.fill: parent
                        group: "[Master]"
                        key: "crossfader"
                        orientation: Qt.Horizontal
                        bar.enabled: false
                        backgroundMargin: 0
                        bg: Qt.resolvedUrl("images/fader_track_h.svg")
                        fg: Qt.resolvedUrl("images/fader_cap_platinum_h.png")
                        handleImage.width: 14
                        handleImage.height: 22
                    }
                }

                // Deck 1/2 Right Assignment
                Column {
                    Layout.preferredWidth: 16
                    Layout.fillHeight: true
                    spacing: 2

                    Rectangle {
                        width: parent.width
                        height: Math.floor((parent.height - 2) / 2)
                        radius: 2
                        color: orient1.value === 2 ? "#EA580C" : "#94A3B8"
                        Text {
                            anchors.centerIn: parent
                            text: "1"
                            font.bold: true
                            font.pixelSize: 6
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.tapUiControl(root.g1, "orientation_right")) return;
                                orient1.value = (orient1.value === 2) ? 1 : 2;
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Math.floor((parent.height - 2) / 2)
                        radius: 2
                        color: orient2.value === 2 ? "#EA580C" : "#94A3B8"
                        Text {
                            anchors.centerIn: parent
                            text: "2"
                            font.bold: true
                            font.pixelSize: 6
                            color: "#FFFFFF"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (Mixxx.ControllerLearning.tapUiControl(root.g2, "orientation_right")) return;
                                orient2.value = (orient2.value === 2) ? 1 : 2;
                            }
                        }
                    }
                }
            }
        }
    }
}
