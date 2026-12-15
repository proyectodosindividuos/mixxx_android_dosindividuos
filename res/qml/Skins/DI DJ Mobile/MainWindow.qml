import "../.." as Skin
import QtQuick
import QtQuick.Controls

// DI DJ Mobile (Dos Individuos): HandSketch Ink & Paper skin built on top of
// the full-featured Mixxx Android MainWindow (2 Decks + Mixer, 2 Decks
// no-mixer, 1 Deck LINK, Samplers Pro, FX, MIDI Learn, Auto DJ, DVS).
Item {
    id: root

    required property ApplicationWindow applicationWindow
    property alias menuBar: baseWindow.menuBar

    readonly property var skinTheme: ({
            "dayMode": true,
            "accentColor": "#0284c7",
            "backgroundColor": "#edece6",
            "toolbarBackgroundColor": "#e8e6de",
            "deckBackgroundColor": "#e8e6de",
            "deckInfoBarBackgroundColor": "#f5f4ee",
            "darkGray": "#edece6",
            "darkGray2": "#d7d5cc",
            "darkGray3": "#b8b5aa",
            "darkGray4": "#f5f4ee",
            "deckTextColor": "#1b1f26",
            "textColor": "#1b1f26",
            "white": "#1b1f26",
            "buttonNormalColor": "#1b1f26",
            "buttonActiveColor": "#0284c7",
            "imgPaperBackground": "Skins/DI DJ Mobile/images/paper_bg.png",
            "imgSectionBackground": "Skins/DI DJ Mobile/images/panel_paper.svg",
            "imgButton": "Skins/DI DJ Mobile/images/btn_normal.svg",
            "imgButtonPressed": "Skins/DI DJ Mobile/images/btn_active.svg",
            "imgKnob": "Skins/DI DJ Mobile/images/knob_photo.png",
            "imgKnobShadow": "Skins/DI DJ Mobile/images/knob_ring.svg",
            "imgKnobMini": "Skins/DI DJ Mobile/images/knob_photo.png",
            "imgKnobMiniShadow": "Skins/DI DJ Mobile/images/knob_ring.svg",
            "imgSliderHandle": "Skins/DI DJ Mobile/images/fader_cap.png",
            "imgCrossfaderHandle": "Skins/DI DJ Mobile/images/fader_cap.png",
            "imgBpmSliderBackground": "Skins/DI DJ Mobile/images/fader_track_v.svg",
            "imgVolumeSliderBackground": "Skins/DI DJ Mobile/images/fader_track_v.svg",
            "imgJogwheel": "Skins/DI DJ Mobile/images/jogwheel_photo.png"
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
