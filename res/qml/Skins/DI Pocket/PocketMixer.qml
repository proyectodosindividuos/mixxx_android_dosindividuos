import "../.." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Layouts
import "../../Theme"

// DI Pocket: Perforated Metallic Mixer with 3D Black EQ/Gain Knobs, Larger
// Silver/Orange FILTER Knob, Contoured Studio Fader Caps, Stereo LED VU,
// and Wide Studio Crossfader.
Rectangle {
    id: root

    property var groups: ["[Channel1]", "[Channel2]"]
    property bool show4decks: false

    implicitWidth: 196
    implicitHeight: 256
    color: "#9C9E9A"
    radius: 8
    border.color: "#727470"
    border.width: 1
    clip: true

    Image {
        anchors.fill: parent
        source: "images/mixer_perforated_bg.png"
        fillMode: Image.Tile
    }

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

        // 1. 3D BLACK KNOBS (GAIN, HI, MID, LOW) + LARGER SILVER/ORANGE FILTER KNOB
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.maximumHeight: 104
            columns: 3
            rowSpacing: 1
            columnSpacing: 2

            // GAIN
            Skin.ControlKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; group: root.g1; key: "pregain"; color: "#0284C7"; backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png") }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "GAIN"; font.bold: true; font.pixelSize: 8; color: "#1B1F26" }
            Skin.ControlKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; group: root.g2; key: "pregain"; color: "#0284C7"; backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png") }

            // HI
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; color: "transparent"; knob.width: 18; knob.height: 18; knob.color: "#FFFFFF"; knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png"); knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter3"; statusKey: "button_parameter3" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "HI"; font.bold: true; font.pixelSize: 8; color: "#1B1F26" }
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; color: "transparent"; knob.width: 18; knob.height: 18; knob.color: "#FFFFFF"; knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png"); knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter3"; statusKey: "button_parameter3" }

            // MID
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; color: "transparent"; knob.width: 18; knob.height: 18; knob.color: "#FFFFFF"; knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png"); knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter2"; statusKey: "button_parameter2" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "MID"; font.bold: true; font.pixelSize: 8; color: "#1B1F26" }
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; color: "transparent"; knob.width: 18; knob.height: 18; knob.color: "#FFFFFF"; knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png"); knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter2"; statusKey: "button_parameter2" }

            // LOW
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; color: "transparent"; knob.width: 18; knob.height: 18; knob.color: "#FFFFFF"; knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png"); knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter1"; statusKey: "button_parameter1" }
            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "LOW"; font.bold: true; font.pixelSize: 8; color: "#1B1F26" }
            Skin.EqKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 18; Layout.preferredHeight: 18; Layout.maximumWidth: 18; Layout.maximumHeight: 18; color: "transparent"; knob.width: 18; knob.height: 18; knob.color: "#FFFFFF"; knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png"); knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter1"; statusKey: "button_parameter1" }

            // LARGER FILTER KNOB (~33% bigger, silver/dark-ring + orange mark)
            Skin.QuickFxKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 24; Layout.preferredHeight: 24; Layout.maximumWidth: 24; Layout.maximumHeight: 24; color: "transparent"; knob.width: 24; knob.height: 24; group: "[QuickEffectRack1_" + root.g1 + "]"; knob.color: "#E86825"; knob.backgroundSource: Qt.resolvedUrl("images/knob_filter_large.png") }
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 34
                Layout.preferredHeight: 14
                radius: 3
                color: "#E86825"
                Text { anchors.centerIn: parent; text: "FILT"; font.bold: true; font.pixelSize: 8; color: "#FFFFFF" }
            }
            Skin.QuickFxKnob { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 24; Layout.preferredHeight: 24; Layout.maximumWidth: 24; Layout.maximumHeight: 24; color: "transparent"; knob.width: 24; knob.height: 24; group: "[QuickEffectRack1_" + root.g2 + "]"; knob.color: "#E86825"; knob.backgroundSource: Qt.resolvedUrl("images/knob_filter_large.png") }
        }

        // 2. PFL ROW
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 18
            Layout.minimumHeight: 18
            Layout.maximumHeight: 18
            spacing: 4

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Skin.HardwareButtonBg { anchors.fill: parent; active: pfl1.value > 0; pressed: pfl1Ma.pressed; activeColor: "#E86825" }
                Text { anchors.centerIn: parent; text: "🎧 CUE"; font.bold: true; font.pixelSize: 8; color: pfl1.value > 0 ? "#FFFFFF" : "#1B1F26" }
                MouseArea { id: pfl1Ma; anchors.fill: parent; onClicked: pfl1.value = pfl1.value > 0 ? 0 : 1 }
            }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Skin.HardwareButtonBg { anchors.fill: parent; active: pfl2.value > 0; pressed: pfl2Ma.pressed; activeColor: "#E86825" }
                Text { anchors.centerIn: parent; text: "🎧 CUE"; font.bold: true; font.pixelSize: 8; color: pfl2.value > 0 ? "#FFFFFF" : "#1B1F26" }
                MouseArea { id: pfl2Ma; anchors.fill: parent; onClicked: pfl2.value = pfl2.value > 0 ? 0 : 1 }
            }
        }

        // 3. STUDIO CHANNEL FADERS + CENTRAL STEREO LED VU
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 4

            Skin.ControlFader {
                Layout.fillHeight: true
                Layout.fillWidth: true
                group: root.g1
                key: "volume"
                bar.enabled: false
                backgroundMargin: 0
                bg: Qt.resolvedUrl("images/fader_track_v.svg")
                fg: Qt.resolvedUrl("images/fader_cap_studio_white.png")
                handleImage.width: 28
                handleImage.height: 15
            }

            // Segmented 4-Zone OLED Stereo LED VU Meter (Cyan -> Green -> Yellow -> Red)
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 26
                radius: 4
                color: "#0B0D10"
                border.color: "#2A2D34"
                border.width: 1

                Row {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 2

                    // Left Channel (16 LED segments)
                    Column {
                        width: 7
                        height: parent.height
                        spacing: 1.5
                        Repeater {
                            model: 16
                            Rectangle {
                                required property int index
                                readonly property int segFromBottom: 15 - index
                                readonly property real threshold: segFromBottom / 16.0
                                readonly property bool lit: vuL.value > threshold
                                readonly property color segColor: segFromBottom >= 14 ? "#EF4444" : (segFromBottom >= 11 ? "#FACC15" : (segFromBottom >= 6 ? "#22C55E" : "#67E8F9"))
                                width: 7
                                height: Math.max(2, (parent.height - 22.5) / 16)
                                radius: 1
                                color: lit ? segColor : "#1A1D24"
                            }
                        }
                    }

                    // Center dB scale
                    Column {
                        width: 4
                        height: parent.height
                        Text { width: 4; horizontalAlignment: Text.AlignHCenter; text: "+4"; font.pixelSize: 5; color: "#EF4444" }
                        Item { width: 1; height: Math.max(1, (parent.height - 24) / 3) }
                        Text { width: 4; horizontalAlignment: Text.AlignHCenter; text: "0"; font.pixelSize: 5; color: "#67E8F9" }
                        Item { width: 1; height: Math.max(1, (parent.height - 24) / 3) }
                        Text { width: 4; horizontalAlignment: Text.AlignHCenter; text: "-10"; font.pixelSize: 5; color: "#67E8F9" }
                    }

                    // Right Channel (16 LED segments)
                    Column {
                        width: 7
                        height: parent.height
                        spacing: 1.5
                        Repeater {
                            model: 16
                            Rectangle {
                                required property int index
                                readonly property int segFromBottom: 15 - index
                                readonly property real threshold: segFromBottom / 16.0
                                readonly property bool lit: vuR.value > threshold
                                readonly property color segColor: segFromBottom >= 14 ? "#EF4444" : (segFromBottom >= 11 ? "#FACC15" : (segFromBottom >= 6 ? "#22C55E" : "#67E8F9"))
                                width: 7
                                height: Math.max(2, (parent.height - 22.5) / 16)
                                radius: 1
                                color: lit ? segColor : "#1A1D24"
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
                fg: Qt.resolvedUrl("images/fader_cap_studio_white.png")
                handleImage.width: 28
                handleImage.height: 15
            }
        }

        // 4. WIDE STUDIO CROSSFADER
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
            fg: Qt.resolvedUrl("images/xfader_cap_studio.png")
            handleImage.width: 15
            handleImage.height: 22
        }
    }
}
