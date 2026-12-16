import "../.." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Layouts
import "../../Theme"

// Reloop ELITE Central Battle Mixer
// - Dark matte-black anodized aluminum faceplate
// - Fluted black EQ/Gain knobs with white base skirt (1:1 circular)
// - Larger brushed silver TWEAK FX (Filter) knobs with glowing cyan LED ring
// - Headphone PFL CUE buttons with thin crisp cyan LED rim
// - Cyan-line channel faders + 4-column segmented LED VU (CH1 | ML | MR | CH2)
// - Horizontal cyan-line crossfader
Rectangle {
    id: root

    property var groups: ["[Channel1]", "[Channel2]"]
    property bool show4decks: false

    implicitWidth: 196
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

    Mixxx.ControlProxy { id: vuCh1; group: root.g1; key: "vu_meter" }
    Mixxx.ControlProxy { id: vuCh2; group: root.g2; key: "vu_meter" }
    Mixxx.ControlProxy { id: vuL; group: "[Master]"; key: "vu_meter_left" }
    Mixxx.ControlProxy { id: vuR; group: "[Master]"; key: "vu_meter_right" }
    Mixxx.ControlProxy { id: pfl1; group: root.g1; key: "pfl" }
    Mixxx.ControlProxy { id: pfl2; group: root.g2; key: "pfl" }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 3

        // 0. TECHNICAL HEADER SILKSCREEN
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 12
            Layout.minimumHeight: 12
            Layout.maximumHeight: 12
            spacing: 2
            Text { text: "CH 1"; font.bold: true; font.pixelSize: 7; color: "#94A3B8"; Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft }
            Text { text: "ELITE"; font.bold: true; font.pixelSize: 8; font.letterSpacing: 1.4; color: "#E2E8F0"; horizontalAlignment: Text.AlignHCenter }
            Text { text: "CH 2"; font.bold: true; font.pixelSize: 7; color: "#94A3B8"; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
        }

        // 1. ELITE KNOBS: GAIN, HIGH, MID, LOW (black/white) + TWEAK FX FILTER (larger silver + cyan ring)
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.maximumHeight: 114
            columns: 3
            rowSpacing: 2
            columnSpacing: 2

            // GAIN
            Skin.ControlKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                group: root.g1; key: "pregain"; color: root.cyanLed
                backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
            }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "GAIN"; font.bold: true; font.pixelSize: 7; color: "#CBD5E1" }
            Skin.ControlKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                group: root.g2; key: "pregain"; color: root.cyanLed
                backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
            }

            // HIGH
            Skin.EqKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                knob.color: "#FFFFFF"
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
                knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"
                knob.key: "parameter3"; statusKey: "button_parameter3"
            }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "HIGH"; font.bold: true; font.pixelSize: 7; color: "#CBD5E1" }
            Skin.EqKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                knob.color: "#FFFFFF"
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
                knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"
                knob.key: "parameter3"; statusKey: "button_parameter3"
            }

            // MID
            Skin.EqKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                knob.color: "#FFFFFF"
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
                knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"
                knob.key: "parameter2"; statusKey: "button_parameter2"
            }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "MID"; font.bold: true; font.pixelSize: 7; color: "#CBD5E1" }
            Skin.EqKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                knob.color: "#FFFFFF"
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
                knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"
                knob.key: "parameter2"; statusKey: "button_parameter2"
            }

            // LOW
            Skin.EqKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                knob.color: "#FFFFFF"
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
                knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"
                knob.key: "parameter1"; statusKey: "button_parameter1"
            }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "LOW"; font.bold: true; font.pixelSize: 7; color: "#CBD5E1" }
            Skin.EqKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                Layout.maximumWidth: 20; Layout.maximumHeight: 20
                knob.color: "#FFFFFF"
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_eq.png")
                knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"
                knob.key: "parameter1"; statusKey: "button_parameter1"
            }

            // TWEAK FX (FILTER) — Brushed Silver Knob with Cyan LED Ring
            Skin.QuickFxKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 26; Layout.preferredHeight: 26
                Layout.maximumWidth: 26; Layout.maximumHeight: 26
                group: "[QuickEffectRack1_" + root.g1 + "]"
                knob.color: root.cyanLed
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_filter_silver.png")
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "TWEAK\nFX"
                font.bold: true
                font.pixelSize: 7
                lineHeight: 0.9
                color: root.cyanLed
            }
            Skin.QuickFxKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 26; Layout.preferredHeight: 26
                Layout.maximumWidth: 26; Layout.maximumHeight: 26
                group: "[QuickEffectRack1_" + root.g2 + "]"
                knob.color: root.cyanLed
                knob.backgroundSource: Qt.resolvedUrl("images/knob_elite_filter_silver.png")
            }
        }

        // 2. PFL ROW (Headphones + CUE, thin cyan LED rim)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 18
            Layout.minimumHeight: 18
            Layout.maximumHeight: 18
            spacing: 4

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 3
                color: pfl1.value > 0 ? "#122430" : "#1A1D24"
                border.width: 1
                border.color: pfl1.value > 0 ? root.cyanLed : "#353B45"
                Text { anchors.centerIn: parent; text: "🎧 CUE"; font.bold: true; font.pixelSize: 8; color: pfl1.value > 0 ? "#E0F7FF" : "#CBD5E1" }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.g1, "pfl"); return; }
                        pfl1.value = pfl1.value > 0 ? 0 : 1;
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 3
                color: pfl2.value > 0 ? "#122430" : "#1A1D24"
                border.width: 1
                border.color: pfl2.value > 0 ? root.cyanLed : "#353B45"
                Text { anchors.centerIn: parent; text: "🎧 CUE"; font.bold: true; font.pixelSize: 8; color: pfl2.value > 0 ? "#E0F7FF" : "#CBD5E1" }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl(root.g2, "pfl"); return; }
                        pfl2.value = pfl2.value > 0 ? 0 : 1;
                    }
                }
            }
        }

        // 3. CHANNEL FADERS (CYAN LINE) + 4-COLUMN SEGMENTED LED VU (CH1 | ML | MR | CH2)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3

            Skin.ControlFader {
                Layout.fillHeight: true
                Layout.fillWidth: true
                group: root.g1
                key: "volume"
                bar.enabled: false
                backgroundMargin: 0
                bg: Qt.resolvedUrl("images/fader_track_v.svg")
                fg: Qt.resolvedUrl("images/fader_cap_cyan_v.png")
                handleImage.width: 28
                handleImage.height: 15
            }

            // 4-Column Smoked-Glass LED VU Meter (ELITE style: Green -> Amber -> Cyan Peak)
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 38
                Layout.minimumWidth: 36
                Layout.maximumWidth: 40
                radius: 4
                color: "#080A0D"
                border.color: "#2B313C"
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 8
                        spacing: 1
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "1"; font.pixelSize: 6; font.bold: true; color: "#94A3B8" }
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "L"; font.pixelSize: 6; font.bold: true; color: "#94A3B8" }
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "R"; font.pixelSize: 6; font.bold: true; color: "#94A3B8" }
                        Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "2"; font.pixelSize: 6; font.bold: true; color: "#94A3B8" }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 2

                        Repeater {
                            model: [vuCh1, vuL, vuR, vuCh2]
                            Column {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 1.5

                                Repeater {
                                    model: 12
                                    Rectangle {
                                        required property int index
                                        readonly property int segFromBottom: 11 - index
                                        readonly property real threshold: segFromBottom / 12.0
                                        readonly property bool lit: modelData.value > threshold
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
                }
            }

            Skin.ControlFader {
                Layout.fillHeight: true
                Layout.fillWidth: true
                group: root.g2
                key: "volume"
                bar.enabled: false
                backgroundMargin: 0
                bg: Qt.resolvedUrl("images/fader_track_v.svg")
                fg: Qt.resolvedUrl("images/fader_cap_cyan_v.png")
                handleImage.width: 28
                handleImage.height: 15
            }
        }

        // 4. HORIZONTAL CYAN-LINE CROSSFADER
        Skin.ControlFader {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 22
            Layout.minimumHeight: 22
            Layout.maximumHeight: 22
            group: "[Master]"
            key: "crossfader"
            bar.enabled: false
            backgroundMargin: 0
            bg: Qt.resolvedUrl("images/fader_track_h.svg")
            fg: Qt.resolvedUrl("images/fader_cap_cyan_h.png")
            handleImage.width: 15
            handleImage.height: 22
        }
    }
}
