import "../.." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Layouts
import "../../Theme"

// DI Pocket: Integrated Perforated Metallic Mixer (Classic 4-column layout:
// HI/GAIN/GAIN/HI on top, MID/LOW/FILT flanking Volume Faders + Stereo LED VU,
// followed by PFL (🎧 CUE) and Wide Studio Crossfader — zero wasted space).
Rectangle {
    id: root

    property var groups: ["[Channel1]", "[Channel2]"]
    property bool show4decks: false

    implicitWidth: 204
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

        // 1. TOP 4-KNOB ROW: [HI 1] [GAIN 1] [GAIN 2] [HI 2]
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 40
            Layout.minimumHeight: 38
            Layout.maximumHeight: 40
            spacing: 2

            // HI 1
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Skin.EqKnob {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.maximumWidth: 28; Layout.maximumHeight: 28
                    color: "transparent"
                    knob.width: 28; knob.height: 28; knob.color: "#FFFFFF"
                    knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                    knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter3"; statusKey: "button_parameter3"
                }
                Text { Layout.alignment: Qt.AlignHCenter; text: "HI"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
            }

            // GAIN 1
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Skin.ControlKnob {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.maximumWidth: 28; Layout.maximumHeight: 28
                    group: root.g1; key: "pregain"; color: "#0284C7"
                    backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                }
                Text { Layout.alignment: Qt.AlignHCenter; text: "GAIN"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
            }

            // GAIN 2
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Skin.ControlKnob {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.maximumWidth: 28; Layout.maximumHeight: 28
                    group: root.g2; key: "pregain"; color: "#0284C7"
                    backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                }
                Text { Layout.alignment: Qt.AlignHCenter; text: "GAIN"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
            }

            // HI 2
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Skin.EqKnob {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.maximumWidth: 28; Layout.maximumHeight: 28
                    color: "transparent"
                    knob.width: 28; knob.height: 28; knob.color: "#FFFFFF"
                    knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                    knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter3"; statusKey: "button_parameter3"
                }
                Text { Layout.alignment: Qt.AlignHCenter; text: "HI"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
            }
        }

        // 2. INTEGRATED CENTER BLOCK: [MID/LOW/FILT 1] + [FADER 1 | VU | FADER 2] + [MID/LOW/FILT 2]
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            // LEFT KNOB COLUMN (MID 1, LOW 1, FILT 1)
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: 42
                Layout.minimumWidth: 38
                Layout.maximumWidth: 44
                spacing: 2

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Skin.EqKnob {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.maximumWidth: 26; Layout.maximumHeight: 26
                        color: "transparent"
                        knob.width: 26; knob.height: 26; knob.color: "#FFFFFF"
                        knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                        knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter2"; statusKey: "button_parameter2"
                    }
                    Text { Layout.alignment: Qt.AlignHCenter; text: "MID"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Skin.EqKnob {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.maximumWidth: 26; Layout.maximumHeight: 26
                        color: "transparent"
                        knob.width: 26; knob.height: 26; knob.color: "#FFFFFF"
                        knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                        knob.group: "[EqualizerRack1_" + root.g1 + "_Effect1]"; knob.key: "parameter1"; statusKey: "button_parameter1"
                    }
                    Text { Layout.alignment: Qt.AlignHCenter; text: "LOW"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Skin.QuickFxKnob {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; Layout.maximumWidth: 32; Layout.maximumHeight: 32
                        color: "transparent"
                        knob.width: 32; knob.height: 32; knob.color: "#E86825"
                        knob.backgroundSource: Qt.resolvedUrl("images/knob_filter_large.png")
                        group: "[QuickEffectRack1_" + root.g1 + "]"
                    }
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 28; Layout.preferredHeight: 11; radius: 2; color: "#E86825"
                        Text { anchors.centerIn: parent; text: "FILT"; font.bold: true; font.pixelSize: 7; color: "#FFFFFF" }
                    }
                }
            }

            // CENTER FADERS + STEREO LED VU
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                Skin.ControlFader {
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    group: root.g1
                    key: "volume"
                    bar.enabled: false
                    backgroundMargin: 0
                    bg: Qt.resolvedUrl("images/fader_track_v.svg")
                    fg: Qt.resolvedUrl("images/fader_cap_studio_white.png")
                    handleImage.width: 24
                    handleImage.height: 14
                }

                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 20
                    Layout.minimumWidth: 18
                    Layout.maximumWidth: 22
                    radius: 4
                    color: "#0B0D10"
                    border.color: "#2A2D34"
                    border.width: 1

                    Row {
                        anchors.fill: parent
                        anchors.margins: 2
                        spacing: 2

                        Column {
                            width: 6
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
                                    width: 6
                                    height: Math.max(2, (parent.height - 22.5) / 16)
                                    radius: 1
                                    color: lit ? segColor : "#1A1D24"
                                }
                            }
                        }

                        Column {
                            width: 6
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
                                    width: 6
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
                    handleImage.width: 24
                    handleImage.height: 14
                }
            }

            // RIGHT KNOB COLUMN (MID 2, LOW 2, FILT 2)
            ColumnLayout {
                Layout.fillHeight: true
                Layout.preferredWidth: 42
                Layout.minimumWidth: 38
                Layout.maximumWidth: 44
                spacing: 2

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Skin.EqKnob {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.maximumWidth: 26; Layout.maximumHeight: 26
                        color: "transparent"
                        knob.width: 26; knob.height: 26; knob.color: "#FFFFFF"
                        knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                        knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter2"; statusKey: "button_parameter2"
                    }
                    Text { Layout.alignment: Qt.AlignHCenter; text: "MID"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Skin.EqKnob {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.maximumWidth: 26; Layout.maximumHeight: 26
                        color: "transparent"
                        knob.width: 26; knob.height: 26; knob.color: "#FFFFFF"
                        knob.backgroundSource: Qt.resolvedUrl("images/knob_black_3d.png")
                        knob.group: "[EqualizerRack1_" + root.g2 + "_Effect1]"; knob.key: "parameter1"; statusKey: "button_parameter1"
                    }
                    Text { Layout.alignment: Qt.AlignHCenter; text: "LOW"; font.bold: true; font.pixelSize: 7; color: "#1B1F26" }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Skin.QuickFxKnob {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 32; Layout.preferredHeight: 32; Layout.maximumWidth: 32; Layout.maximumHeight: 32
                        color: "transparent"
                        knob.width: 32; knob.height: 32; knob.color: "#E86825"
                        knob.backgroundSource: Qt.resolvedUrl("images/knob_filter_large.png")
                        group: "[QuickEffectRack1_" + root.g2 + "]"
                    }
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 28; Layout.preferredHeight: 11; radius: 2; color: "#E86825"
                        Text { anchors.centerIn: parent; text: "FILT"; font.bold: true; font.pixelSize: 7; color: "#FFFFFF" }
                    }
                }
            }
        }

        // 3. PFL ROW (🎧 CUE)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 20
            Layout.minimumHeight: 20
            Layout.maximumHeight: 20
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
