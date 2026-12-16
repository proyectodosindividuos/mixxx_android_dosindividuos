import "../.." as Skin
import QtQuick
import QtQuick.Controls

// Reloop: Hybrid Turntable (RP-8000 MK2) + Battle Mixer (ELITE) hardware skin.
// Dark matte-black anodized aluminum chassis, chrome stroboscopic turntable
// platters, 1:1 square translucent RGB silicone pads, white 7-segment LED BPM
// displays, fluted black/white EQ knobs, brushed silver TWEAK FX filter knobs
// with electric cyan LED rings, cyan-line faders, and 4-column segmented VU.
// Inherits 100% of Mixxx Android Classic features (2 Decks + Mixer, 2 Decks
// no-mixer, 1 Deck LINK, PFL, Eject, Beatjump, DVS, Gain, Filter, Samplers, FX,
// Auto DJ, MIDI Learn).
Item {
    id: root

    required property ApplicationWindow applicationWindow
    property alias menuBar: baseWindow.menuBar

    readonly property var skinTheme: ({
            "accentColor": "#18C8FF",
            "backgroundColor": "#0E1014",
            "toolbarBackgroundColor": "#0C0E12",
            "deckBackgroundColor": "#12151A",
            "deckInfoBarBackgroundColor": "#090B0F",
            "sunkenBackgroundColor": "#0A0C10",
            "padTrayColor": "#0A0C10",
            "deckTextColor": "#E5E9F0",
            "buttonNormalColor": "#E5E9F0",
            "buttonActiveColor": "#18C8FF",
            "playActiveColor": "#22C55E",
            "cueActiveColor": "#F97316",
            "customDeckUrl": "Skins/Reloop/ReloopDeck.qml",
            "customMixerUrl": "Skins/Reloop/ReloopMixer.qml",
            "imgPaperBackground": "Skins/Reloop/images/chassis_anodized_black.png",
            "imgKnob": "Skins/Reloop/images/knob_elite_eq.png",
            "imgKnobShadow": "Skins/Reloop/images/knob_ring.svg",
            "imgKnobMini": "Skins/Reloop/images/knob_elite_eq.png",
            "imgKnobMiniShadow": "Skins/Reloop/images/knob_ring.svg",
            "imgSliderHandle": "Skins/Reloop/images/fader_cap_cyan_v.png",
            "imgCrossfaderHandle": "Skins/Reloop/images/fader_cap_cyan_h.png",
            "imgBpmSliderBackground": "Skins/Reloop/images/fader_track_v.svg",
            "imgVolumeSliderBackground": "Skins/Reloop/images/fader_track_v.svg",
            "imgCrossfaderBackground": "Skins/Reloop/images/fader_track_h.svg",
            "imgJogwheel": "Skins/Reloop/images/platter_rp8000.png"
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
