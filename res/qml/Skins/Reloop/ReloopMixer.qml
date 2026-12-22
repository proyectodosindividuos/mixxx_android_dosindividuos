import "../.." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Layouts
import "../../Theme"

// Reloop ELITE Central Mixer — 4-Column Classic Integrity Layout
// - Full space utilization with zero overlapping knobs:
//   [EQ CH1 (HI/MID/LOW/FILTER/Preset)] [Fader CH1 (GAIN + Volume + VU + PFL)]
//   [Fader CH2 (GAIN + Volume + VU + PFL)] [EQ CH2 (HI/MID/LOW/FILTER/Preset)]
// - Bottom full-width Crossfader bar with 1/2 deck assignment buttons (Classic parity)
// - Uses Skin.ControlKnob directly (not fixed-36px EqKnob) so every knob scales
//   cleanly 1:1 to its cell with zero vertical or horizontal overlap.
Rectangle {
    id: root

    property var groups: ["[Channel1]", "[Channel2]"]
    property bool show4decks: false

    implicitWidth: 204
    implicitHeight: 256
    color: "#101216"
    radius: 7
    border.color: "#2E343E"
    border.width: 1
    clip: true

    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("images/chassis_anodized_black.png")
        fillMode: Image.Tile
        opacity: 0.96
    }

    readonly property string g1: groups && groups.length > 0 ? groups[0] : "[Channel1]"
    readonly property string g2: groups && groups.length > 1 ? groups[1] : "[Channel2]"
    readonly property color cyanLed: "#18C8FF"

    Mixxx.ControlProxy {
        id: xfaderDisabledControl
        group: "[Master]"
        key: "crossfader_disabled"
    }

    // Reusable 1:1 ELITE Knob Cell (guaranteed never to exceed cell bounds)
    component EliteKnobCell: Item {
        id: kCell
        property string label: ""
        property color labelColor: "#94A3B8"
        property string knobGroup: ""
        property string knobKey: ""
        property string statusKey: ""
        property bool invertStatusOpacity: false
        property color arcColor: "#FFFFFF"
        property url knobImg: Qt.resolvedUrl("images/knob_elite_eq.png")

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

    // Reusable Classic-style Outer EQ Column (HIGH, MID, LOW, TWEAK FX + QuickFX Preset)
    component EliteEqColumn: ColumnLayout {
        id: eqCol
        required property string chGroup
        spacing: 2

        EliteKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "HIGH"
            knobGroup: "[EqualizerRack1_" + eqCol.chGroup + "_Effect1]"
            knobKey: "parameter3"
            statusKey: "button_parameter3"
            arcColor: "#FFFFFF"
            knobImg: Qt.resolvedUrl("images/knob_elite_eq.png")
        }

        EliteKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "MID"
            knobGroup: "[EqualizerRack1_" + eqCol.chGroup + "_Effect1]"
            knobKey: "parameter2"
            statusKey: "button_parameter2"
            arcColor: "#FFFFFF"
            knobImg: Qt.resolvedUrl("images/knob_elite_eq.png")
        }

        EliteKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "LOW"
            knobGroup: "[EqualizerRack1_" + eqCol.chGroup + "_Effect1]"
            knobKey: "parameter1"
            statusKey: "button_parameter1"
            arcColor: "#FFFFFF"
            knobImg: Qt.resolvedUrl("images/knob_elite_eq.png")
        }

        EliteKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: true
            label: "FILTER"
            labelColor: root.cyanLed
            knobGroup: "[QuickEffectRack1_" + eqCol.chGroup + "]"
            knobKey: "super1"
            statusKey: "enabled"
            invertStatusOpacity: true
            arcColor: root.cyanLed
            knobImg: Qt.resolvedUrl("images/knob_elite_filter_silver.png")
        }

        Mixxx.ControlProxy {
            id: fxSelect
            group: "[QuickEffectRack1_" + eqCol.chGroup + "]"
            key: "loaded_chain_preset"
        }

        Skin.ComboBox {
            id: fxCombo
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 16
            Layout.minimumHeight: 16
            Layout.maximumHeight: 16
            clip: true
            currentIndex: fxSelect.value == -1 ? 0 : fxSelect.value
            displayText: (currentText || "").replace(/^Color\s+/i, "")
            font.pixelSize: 7
            indicator.width: 0
            model: Mixxx.EffectsManager.quickChainPresetModel
            popupMaxItem: 10
            popupWidth: 185
            spacing: 1
            textRole: "display"
            onActivated: index => {
                fxSelect.value = index;
            }
        }
    }

    // Reusable Classic-style Inner Channel Column (GAIN + Tall Volume Fader & VU + PFL CUE)
    component EliteChannelColumn: ColumnLayout {
        id: chCol
        required property string chGroup
        spacing: 3

        Mixxx.ControlProxy { id: pflCtrl; group: chCol.chGroup; key: "pfl" }
        Mixxx.ControlProxy { id: vuCtrl; group: chCol.chGroup; key: "vu_meter" }

        // GAIN Knob at top (matches HIGH knob row cleanly)
        EliteKnobCell {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 40
            Layout.minimumHeight: 36
            Layout.maximumHeight: 44
            label: "GAIN"
            knobGroup: chCol.chGroup
            knobKey: "pregain"
            arcColor: root.cyanLed
            knobImg: Qt.resolvedUrl("images/knob_elite_eq.png")
        }

        // Tall Channel Volume Fader + Segmented Vertical LED VU
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 3
                color: "#090B0E"
                border.color: "#252B35"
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
                    fg: Qt.resolvedUrl("images/fader_cap_cyan_v.png")
                    handleImage.width: 24
                    handleImage.height: 14
                }
            }

            // Segmented LED VU Strip (Green -> Amber -> Cyan Peak)
            Rectangle {
                Layout.fillHeight: true
                Layout.fillWidth: false
                Layout.preferredWidth: 8
                Layout.minimumWidth: 8
                Layout.maximumWidth: 8
                radius: 2
                color: "#07090C"
                border.color: "#252B35"
                border.width: 1

                Column {
                    anchors.fill: parent
                    anchors.margins: 1.5
                    spacing: 1.5

                    Repeater {
                        model: 12
                        Rectangle {
                            required property int index
                            readonly property int segFromBottom: 11 - index
                            readonly property real threshold: segFromBottom / 12.0
                            readonly property bool lit: vuCtrl.value > threshold
                            readonly property color segColor: segFromBottom >= 10 ? "#38BDF8" : (segFromBottom >= 7 ? "#FACC15" : "#22C55E")
                            width: parent.width
                            height: Math.max(2, (parent.height - 16.5) / 12)
                            radius: 1
                            color: lit ? segColor : "#171B22"
                        }
                    }
                }
            }
        }

        // PFL (Headphone CUE) Button with thin crisp cyan LED rim
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 20
            Layout.minimumHeight: 20
            Layout.maximumHeight: 20
            radius: 3
            color: pflCtrl.value > 0 ? "#122430" : "#1A1D24"
            border.width: 1
            border.color: pflCtrl.value > 0 ? root.cyanLed : "#353B45"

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
                    color: pflCtrl.value > 0 ? "#E0F7FF" : "#E2E8F0"
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (Mixxx.ControllerLearning.active) {
                        Mixxx.ControllerLearning.tapUiControl(chCol.chGroup, "pfl");
                        return;
                    }
                    pflCtrl.value = pflCtrl.value > 0 ? 0 : 1;
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 4

        // 1. 4-COLUMN CLASSIC-INTEGRITY MIXER BODY
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3

            EliteEqColumn {
                chGroup: root.g1
                Layout.fillHeight: true
                Layout.fillWidth: false
                Layout.preferredWidth: 44
                Layout.minimumWidth: 40
                Layout.maximumWidth: 48
            }

            EliteChannelColumn {
                chGroup: root.g1
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 50
                Layout.minimumWidth: 42
            }

            EliteChannelColumn {
                chGroup: root.g2
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 50
                Layout.minimumWidth: 42
            }

            EliteEqColumn {
                chGroup: root.g2
                Layout.fillHeight: true
                Layout.fillWidth: false
                Layout.preferredWidth: 44
                Layout.minimumWidth: 40
                Layout.maximumWidth: 48
            }
        }

        // 2. FULL-WIDTH CLASSIC CROSSFADER BAR (1/2 Assign + Horizontal Cyan Crossfader + 1/2 Assign)
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 30
            Layout.minimumHeight: 30
            Layout.maximumHeight: 30
            radius: 4
            color: "#090B0E"
            border.color: "#252B35"
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 2
                spacing: 3

                // Left Deck Crossfader Assignment (1 / 2)
                ColumnLayout {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 16
                    Layout.minimumWidth: 16
                    Layout.maximumWidth: 16
                    spacing: 1

                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 2
                            Mixxx.ControlProxy { id: orientL; group: "[Channel" + (index + 1) + "]"; key: "orientation_left" }
                            color: orientL.value > 0 ? "#122430" : "#181C22"
                            border.width: 1
                            border.color: orientL.value > 0 ? root.cyanLed : "#303642"
                            Text { anchors.centerIn: parent; text: String(index + 1); font.bold: true; font.pixelSize: 7; color: orientL.value > 0 ? "#E0F7FF" : "#94A3B8" }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl("[Channel" + (index + 1) + "]", "orientation_left");
                                        return;
                                    }
                                    orientL.value = orientL.value > 0 ? 0 : 1;
                                }
                            }
                        }
                    }
                }

                // Horizontal Cyan-Line Crossfader
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Skin.ControlFader {
                        id: crossfaderSlider
                        anchors.fill: parent
                        group: "[Master]"
                        key: "crossfader"
                        orientation: Qt.Horizontal
                        bar.enabled: false
                        backgroundMargin: 0
                        bg: Qt.resolvedUrl("images/fader_track_h.svg")
                        fg: Qt.resolvedUrl("images/fader_cap_cyan_h.png")
                        handleImage.width: 15
                        handleImage.height: 22
                        enabled: xfaderDisabledControl.value === 0
                        opacity: xfaderDisabledControl.value === 0 ? 1.0 : 0.25
                    }

                    Rectangle {
                        visible: xfaderDisabledControl.value > 0
                        anchors.centerIn: crossfaderSlider
                        width: xfOffLabel.implicitWidth + 10
                        height: 14
                        radius: 3
                        color: "#d9161b24"
                        border.color: "#F97316"
                        border.width: 1
                        Text {
                            id: xfOffLabel
                            anchors.centerIn: parent
                            text: "XF OFF"
                            color: "#FDBA74"
                            font.bold: true
                            font.pixelSize: 8
                        }
                    }
                }

                // Right Deck Crossfader Assignment (1 / 2)
                ColumnLayout {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 16
                    Layout.minimumWidth: 16
                    Layout.maximumWidth: 16
                    spacing: 1

                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 2
                            Mixxx.ControlProxy { id: orientR; group: "[Channel" + (index + 1) + "]"; key: "orientation_right" }
                            color: orientR.value > 0 ? "#122430" : "#181C22"
                            border.width: 1
                            border.color: orientR.value > 0 ? root.cyanLed : "#303642"
                            Text { anchors.centerIn: parent; text: String(index + 1); font.bold: true; font.pixelSize: 7; color: orientR.value > 0 ? "#E0F7FF" : "#94A3B8" }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) {
                                        Mixxx.ControllerLearning.tapUiControl("[Channel" + (index + 1) + "]", "orientation_right");
                                        return;
                                    }
                                    orientR.value = orientR.value > 0 ? 0 : 1;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
