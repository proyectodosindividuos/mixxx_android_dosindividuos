import "../.." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Layouts
import "../../Theme"

// DI Pocket: Brushed Aluminum Mixer (#C9CAC5) with 1:1 knobs (Gain, HI, MID,
// LOW, Filter/QuickFX), PFL row, Channel Faders flanking stereo LED VU, and
// wide Crossfader.
Rectangle {
    id: root

    required property var groups
    property bool show4decks: false

    implicitWidth: 196
    implicitHeight: 360
    color: "#C9CAC5"
    radius: 8
    border.color: "#A4A6A0"
    border.width: 1

    readonly property string g1: groups && groups.length > 0 ? groups[0] : "[Channel1]"
    readonly property string g2: groups && groups.length > 1 ? groups[1] : "[Channel2]"

    Mixxx.ControlProxy { id: vuL; group: "[Master]"; key: "vu_meter_left" }
    Mixxx.ControlProxy { id: vuR; group: "[Master]"; key: "vu_meter_right" }
    Mixxx.ControlProxy { id: pfl1; group: root.g1; key: "pfl" }
    Mixxx.ControlProxy { id: pfl2; group: root.g2; key: "pfl" }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 3

        // 1. COMPACT 1:1 KNOBS BLOCK (GAIN, HI, MID, LOW, FILTER)
        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 2
            columnSpacing: 2

            // GAIN
            Skin.ControlKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; group: root.g1; key: "pregain"; color: "#0284C7" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "GAIN"; font.bold: true; font.pixelSize: 8; color: "#0284C7" }
            Skin.ControlKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; group: root.g2; key: "pregain"; color: "#0284C7" }

            // HI
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; knob.color: "#1B1F26"; knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter3"; statusKey: "button_parameter3" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "HI"; font.bold: true; font.pixelSize: 8; color: "#1B1F26" }
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; knob.color: "#1B1F26"; knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter3"; statusKey: "button_parameter3" }

            // MID
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; knob.color: "#1B1F26"; knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter2"; statusKey: "button_parameter2" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "MID"; font.bold: true; font.pixelSize: 8; color: "#1B1F26" }
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; knob.color: "#1B1F26"; knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter2"; statusKey: "button_parameter2" }

            // LOW
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; knob.color: "#1B1F26"; knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter1"; statusKey: "button_parameter1" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "LOW"; font.bold: true; font.pixelSize: 8; color: "#1B1F26" }
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; knob.color: "#1B1F26"; knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter1"; statusKey: "button_parameter1" }

            // FILTER (QuickFX)
            Skin.QuickFxKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; group: "[QuickEffectRack1_" + root.g1 + "]"; knob.color: "#E86825" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "FILT"; font.bold: true; font.pixelSize: 8; color: "#E86825" }
            Skin.QuickFxKnob { Layout.alignment: Qt.AlignHCenter; width: 26; height: 26; group: "[QuickEffectRack1_" + root.g2 + "]"; knob.color: "#E86825" }
        }

        // 2. PFL ROW
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            spacing: 4

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Skin.HardwareButtonBg { anchors.fill: parent; active: pfl1.value > 0; pressed: pfl1Ma.pressed; activeColor: "#E86825" }
                Text { anchors.centerIn: parent; text: "PFL 1"; font.bold: true; font.pixelSize: 8; color: pfl1.value > 0 ? "#FFFFFF" : "#1B1F26" }
                MouseArea { id: pfl1Ma; anchors.fill: parent; onClicked: pfl1.value = pfl1.value > 0 ? 0 : 1 }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Skin.HardwareButtonBg { anchors.fill: parent; active: pfl2.value > 0; pressed: pfl2Ma.pressed; activeColor: "#E86825" }
                Text { anchors.centerIn: parent; text: "PFL 2"; font.bold: true; font.pixelSize: 8; color: pfl2.value > 0 ? "#FFFFFF" : "#1B1F26" }
                MouseArea { id: pfl2Ma; anchors.fill: parent; onClicked: pfl2.value = pfl2.value > 0 ? 0 : 1 }
            }
        }

        // 3. CHANNEL FADERS + CENTRAL STEREO LED VU
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4

            Skin.ControlFader {
                Layout.fillHeight: true
                Layout.fillWidth: true
                group: root.g1
                key: "volume"
                barColor: "#E86825"
            }

            // Stereo LED VU Meter
            Row {
                Layout.fillHeight: true
                Layout.preferredWidth: 16
                spacing: 2

                Rectangle {
                    width: 7
                    height: parent.height
                    radius: 3
                    color: "#1B1F26"
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 1
                        height: Math.max(0, (parent.height - 2) * Math.min(1, vuL.value))
                        radius: 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#EF4444" }
                            GradientStop { position: 0.3; color: "#FACC15" }
                            GradientStop { position: 1.0; color: "#22C55E" }
                        }
                    }
                }
                Rectangle {
                    width: 7
                    height: parent.height
                    radius: 3
                    color: "#1B1F26"
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 1
                        height: Math.max(0, (parent.height - 2) * Math.min(1, vuR.value))
                        radius: 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#EF4444" }
                            GradientStop { position: 0.3; color: "#FACC15" }
                            GradientStop { position: 1.0; color: "#22C55E" }
                        }
                    }
                }
            }

            Skin.ControlFader {
                Layout.fillHeight: true
                Layout.fillWidth: true
                group: root.g2
                key: "volume"
                barColor: "#0284C7"
            }
        }

        // 4. WIDE CROSSFADER
        Skin.ControlFader {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            horizontal: true
            group: "[Master]"
            key: "crossfader"
            barColor: "#E86825"
            background: Theme.imgCrossfaderBackground
            handle: Theme.imgCrossfaderHandle
        }
    }
}
