import "../.." as Skin
import QtQuick
import QtQuick.Controls

// DI Pocket: Scandinavian industrial hardware skin (anodized aluminum / cream
// matte chassis, dark OLED info bars, sculpted white/orange keycaps, circular
// green Play / red Cue buttons, and matte white technical jogwheel with
// BPM, %Pitch and Track Time readout).
// Inherits 100% of Mixxx Android Classic features (2 Decks + Mixer, 2 Decks
// no-mixer, 1 Deck LINK, PFL, Eject, Beatjump, DVS, Gain, Filter, Samplers, FX,
// Auto DJ, MIDI Learn).
Item {
    id: root

    required property ApplicationWindow applicationWindow
    property alias menuBar: baseWindow.menuBar

    readonly property var skinTheme: ({
            "dayMode": true,
            "accentColor": "#E86825",
            "backgroundColor": "#B4B6B2",
            "toolbarBackgroundColor": "#A9ABA7",
            "deckBackgroundColor": "#B4B6B2",
            "deckInfoBarBackgroundColor": "#15171A",
            "sunkenBackgroundColor": "#A4A6A2",
            "padTrayColor": "#A4A6A2",
            "darkGray": "#B4B6B2",
            "darkGray2": "#9C9E9A",
            "darkGray3": "#7E807C",
            "darkGray4": "#ECECE6",
            "deckTextColor": "#1B1F26",
            "textColor": "#1B1F26",
            "white": "#1B1F26",
            "buttonNormalColor": "#1B1F26",
            "buttonActiveColor": "#E86825",
            "playActiveColor": "#22C55E",
            "cueActiveColor": "#EF4444",
            "customDeckUrl": "Skins/DI Pocket/PocketDeck.qml",
            "customMixerUrl": "Skins/DI Pocket/PocketMixer.qml",
            "imgPaperBackground": "Skins/DI Pocket/images/chassis_bg.png",
            "imgSectionBackground": "Skins/DI Pocket/images/panel_alu.svg",
            "imgButton": "Skins/DI Pocket/images/keycap_normal.png",
            "imgButtonPressed": "Skins/DI Pocket/images/keycap_active.png",
            "imgPlayButton": "Skins/DI Pocket/images/btn_play_round.png",
            "imgPlayButtonPressed": "Skins/DI Pocket/images/btn_play_round.png",
            "imgCueButton": "Skins/DI Pocket/images/btn_cue_round.png",
            "imgCueButtonPressed": "Skins/DI Pocket/images/btn_cue_round.png",
            "imgKnob": "Skins/DI Pocket/images/knob_black_3d.png",
            "imgKnobShadow": "Skins/DI Pocket/images/knob_ring.svg",
            "imgKnobMini": "Skins/DI Pocket/images/knob_black_3d.png",
            "imgKnobMiniShadow": "Skins/DI Pocket/images/knob_ring.svg",
            "imgSliderHandle": "Skins/DI Pocket/images/fader_cap_studio_white.png",
            "imgCrossfaderHandle": "Skins/DI Pocket/images/xfader_cap_studio.png",
            "imgBpmSliderBackground": "Skins/DI Pocket/images/fader_track_v.svg",
            "imgVolumeSliderBackground": "Skins/DI Pocket/images/fader_track_v.svg",
            "imgCrossfaderBackground": "Skins/DI Pocket/images/fader_track_h.svg",
            "imgJogwheel": "Skins/DI Pocket/images/jogwheel_matte_white.png"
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
