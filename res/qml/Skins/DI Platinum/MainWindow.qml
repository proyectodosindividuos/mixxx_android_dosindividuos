import "../.." as Skin
import QtQuick
import QtQuick.Controls

// DI Platinum: Modular Brushed-Aluminum Hardware Skin
// - Matte anodized aluminum chassis with color-coded rotating 3D aluminum knobs
//   (Blue HIGH, Green MID, Orange LOW, White FILTER, Silver GAIN)
// - Perforated graphite turntable platter with single large OLED time display
// - Strictly 1:1 square dome performance pads (CUE / STEM / LOOP / GRID)
// - Neutral platinum/black faders with crisp white center index line
// - Isolated from Settings & Library shared Theme tokens
Item {
    id: root

    required property ApplicationWindow applicationWindow
    property alias menuBar: baseWindow.menuBar

    readonly property var skinTheme: ({
            "accentColor": "#3898EC",
            "backgroundColor": "#D4DAE3",
            "toolbarBackgroundColor": "#141821",
            "deckBackgroundColor": "#D4DAE3",
            "deckInfoBarBackgroundColor": "#0B0E14",
            "sunkenBackgroundColor": "#C4CCD8",
            "padTrayColor": "#BCC5D2",
            "deckTextColor": "#18202C",
            "buttonNormalColor": "#1E293B",
            "buttonActiveColor": "#3898EC",
            "playActiveColor": "#16A34A",
            "cueActiveColor": "#EA580C",
            "customDeckUrl": "Skins/DI Platinum/PlatinumDeck.qml",
            "customMixerUrl": "Skins/DI Platinum/PlatinumMixer.qml",
            "imgPaperBackground": "Skins/DI Platinum/images/panel_alu_matte.png",
            "imgKnob": "Skins/DI Platinum/images/knob_silver_bevel.png",
            "imgKnobShadow": "Skins/DI Platinum/images/knob_ring.svg",
            "imgKnobMini": "Skins/DI Platinum/images/knob_silver_bevel.png",
            "imgKnobMiniShadow": "Skins/DI Platinum/images/knob_ring.svg",
            "imgSliderHandle": "Skins/DI Platinum/images/fader_cap_platinum_v.png",
            "imgCrossfaderHandle": "Skins/DI Platinum/images/fader_cap_platinum_h.png",
            "imgBpmSliderBackground": "Skins/DI Platinum/images/fader_track_v.svg",
            "imgVolumeSliderBackground": "Skins/DI Platinum/images/fader_track_v.svg",
            "imgCrossfaderBackground": "Skins/DI Platinum/images/fader_track_h.svg",
            "imgJogwheel": "Skins/DI Platinum/images/jog_perforated_graphite.png"
        })

    function openQuickLoad(group) {
        baseWindow.openQuickLoad(group);
    }

    function openAudioSettings() {
        baseWindow.openAudioSettings();
    }

    Skin.MainWindow {
        id: baseWindow

        anchors.fill: parent
        applicationWindow: root.applicationWindow
    }
}
