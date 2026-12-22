pragma Singleton
import QtQuick 2.12

QtObject {
    property bool dayMode: false
    property color accentColor: "#3a60be"
    property color backgroundColor: "#1e1e20"
    property color blue: "#01dcfc"
    property color bpmSliderBarColor: blue
    property color buttonActiveColor: white
    property color buttonDisableColor: lightGray
    property int buttonFontPixelSize: 10
    property color buttonNormalColor: midGray
    property color crossfaderBarColor: blue
    property color crossfaderOrientationColor: lightGray
    property color darkGray: "#0f0f0f"
    property color darkGray2: "#2e2e2e"
    property color darkGray3: "#3F3F3F"
    property color darkGray4: "#202020"
    property color deckActiveColor: white
    property color deckBackgroundColor: darkGray
    property color deckBeatjumpBackgroundColor: midGray3
    property color deckBeatjumpLabelColor: darkGray3
    property color deckEmptyCoverArt: darkGray3
    property color deckInfoBarBackgroundColor: '#0e0e0e'
    property color deckLineColor: darkGray2
    property color deckLoopBackgroundColor: midGray3
    property color deckLoopLabelColor: darkGray3
    property color deckTextColor: lightGray2
    property color effectColor: yellow
    property color effectUnitColor: red
    property color embeddedBackgroundColor: "#a0000000"
    property color eqFxColor: red
    property color eqHighColor: white
    property color eqLowColor: white
    property color eqMidColor: white
    property string fontFamily: "Open Sans"
    property color gainKnobColor: blue
    property color green: "#85c85b"
    property string imgBpmSliderBackground: "images/slider_bpm.svg"
    property string imgButton: "images/button.svg"
    property string imgButtonPressed: "images/button_pressed.svg"
    property string imgCrossfaderBackground: "images/slider_crossfader.svg"
    property string imgCrossfaderHandle: "images/slider_handle_crossfader.svg"
    property string imgCueButton: ""
    property string imgCueButtonPressed: ""
    property string imgJogwheel: ""
    property string imgKnob: "images/knob.svg"
    property string imgKnobMini: "images/miniknob.svg"
    property string imgKnobMiniShadow: "images/miniknob_shadow.svg"
    property string imgKnobShadow: "images/knob_shadow.svg"
    property string imgMicDuckingSlider: "images/slider_micducking.svg"
    property string imgMicDuckingSliderHandle: "images/slider_handle_micducking.svg"
    property string imgPaperBackground: ""
    property string imgPlayButton: ""
    property string imgPlayButtonPressed: ""
    property string imgPopupBackground: imgButton
    property string imgSectionBackground: "images/section.svg"
    property string imgSliderHandle: "images/slider_handle.svg"
    property string imgVolumeSliderBackground: "images/slider_volume.svg"
    property color cueActiveColor: "#ff9800"
    property string customDeckUrl: ""
    property string customMixerUrl: ""
    property bool editHotcueColors: false
    property int waveformBpmLabelMode: 1
    property bool beatgridBarOnlyChanges: true
    property string quantizeGridValue: "1"
    property bool smartSyncMode: true
    property bool syncBarAlign: true
    property int syncHoldDisableMs: 450
    property real deckStartTimeSec: 0.0
    property real deckBrakeTimeSec: 0.0
    property var favoriteFxIds: []
    property string activeSlipmatUrl: "images/slipmats/slipmat_reloop_edge.svg"
    property string activeSlipmatUrlDeck1: "images/slipmats/slipmat_reloop_edge.svg"
    property string activeSlipmatUrlDeck2: "images/slipmats/slipmat_reloop_edge.svg"
    property string defaultSlipmatUrl: "images/slipmats/slipmat_reloop_edge.svg"
    property string defaultSlipmatUrlDeck1: "images/slipmats/slipmat_reloop_edge.svg"
    property string defaultSlipmatUrlDeck2: "images/slipmats/slipmat_reloop_edge.svg"
    property bool syncSlipmatsBothDecks: true
    property var customSlipmats: []
    property var hiddenSlipmatIds: []
    property color padTrayColor: "transparent"
    property color playActiveColor: "#00e676"
    property color knobBackgroundColor: "#262626"
    property color libraryPanelSplitterBackground: "#1e1e1e"
    property color libraryPanelSplitterHandle: "#5f5f5f"
    property color libraryPanelSplitterHandleActive: "#7a7a7a"
    property color lightGray: "#747474"
    property color lightGray2: "#b0b0b0"
    property color lightGray3: "#939393"
    property color midGray: "#696969"
    property color midGray2: "#676767"
    property color midGray3: "#626262"
    property color panelSplitterBackground: backgroundColor
    property color panelSplitterHandle: midGray
    property color panelSplitterHandleActive: lightGray2
    property color pflActiveButtonColor: blue
    property color red: "#ea2a4e"
    property color samplerColor: blue
    property color sunkenBackgroundColor: "#0C0C0C"
    property color textColor: lightGray2
    property int textFontPixelSize: 14
    property color toolbarActiveColor: white
    property color toolbarBackgroundColor: darkGray2
    property color volumeSliderBarColor: blue
    property color warningColor: "#7D3B3B"
    property color waveformBeatColor: lightGray
    property color waveformCursorColor: white
    property color waveformMarkerDefault: '#ff7a01'
    property color waveformMarkerIntroOutroColor: '#2c5c9a'
    property color waveformMarkerLabel: Qt.rgba(255, 255, 255, 0.8)
    property color waveformMarkerLoopColor: '#00b400'
    property color waveformMarkerLoopColorDisabled: '#FFFFFF'
    property color waveformPostrollColor: midGray
    property color waveformPrerollColor: midGray
    property color white: "#D9D9D9"
    property color yellow: "#fca001"

    // ---- Android port: colors of the library that were written into the
    // components. Skins can change them, see "Skins" in
    // packaging/android/README.md ----
    property color libraryScrollHandle: "#546e7a"
    property color libraryScrollHandleHovered: "#78909c"
    property color libraryScrollHandlePressed: "#00e5ff"
    property color libraryScrollTrack: "#181a20"
    property color libraryActionBackground: "#2e3440"
    property color libraryActionDisabledBackground: "#262930"
    property color libraryActionText: "#ffffff"
    property color libraryActionDisabledText: "#78909c"
    property color libraryDeck1Background: "#1565c0"
    property color libraryDeck1Pressed: "#64b5f6"
    property color libraryDeck2Background: "#e65100"
    property color libraryDeck2Pressed: "#ffb74d"
    property color libraryConfirmBackground: "#1565c0"
    property color librarySuccessColor: "#69f0ae"
    property color librarySourceBarBackground: "#181b22"
    property color librarySourceBarBorder: "#282d3b"
    property color librarySourceTabBackground: "#222733"
    property color librarySourceTabText: "#90a4ae"
    property color libraryLocalTabColor: "#00e5ff"
    property color libraryLocalTabBackground: "#1e3a47"
    property color libraryStreamingTabColor: "#00ffff"
    property color libraryStreamingTabText: "#80deea"
    property color libraryStreamingTabBackground: "#004d40"
    property color libraryKeyMatchColor: "#00e676"
    property color libraryKeyMatchBackground: "#00c85333"
    property color libraryKeyHarmonicColor: "#00b0ff"
    property color libraryKeyHarmonicText: "#00e5ff"
    property color libraryKeyHarmonicBackground: "#00b0ff22"
    property color libraryBackgroundColor: "#1e1e20"
    property color librarySunkenBackgroundColor: "#0C0C0C"

    // Deterministic reset back to Classic defaults (prevents light/custom skin
    // backgrounds or assets from leaking into Classic on Qt 6 QML singletons).
    function resetToDefaults() {
        dayMode = false;
        accentColor = "#3a60be";
        backgroundColor = "#1e1e20";
        toolbarBackgroundColor = "#2e2e2e";
        toolbarActiveColor = "#D9D9D9";
        deckBackgroundColor = "#0f0f0f";
        deckInfoBarBackgroundColor = "#0e0e0e";
        deckLineColor = "#2e2e2e";
        deckActiveColor = "#D9D9D9";
        deckTextColor = "#b0b0b0";
        sunkenBackgroundColor = "#0C0C0C";
        padTrayColor = "transparent";
        panelSplitterBackground = "#1e1e20";
        buttonNormalColor = "#696969";
        buttonActiveColor = "#D9D9D9";
        playActiveColor = "#00e676";
        cueActiveColor = "#ff9800";
        knobBackgroundColor = "#262626";
        pflActiveButtonColor = "#01dcfc";
        customDeckUrl = "";
        customMixerUrl = "";
        editHotcueColors = false;
        imgPaperBackground = "";
        imgSectionBackground = "images/section.svg";
        imgButton = "images/button.svg";
        imgButtonPressed = "images/button_pressed.svg";
        imgPopupBackground = "images/button.svg";
        imgPlayButton = "";
        imgPlayButtonPressed = "";
        imgCueButton = "";
        imgCueButtonPressed = "";
        imgJogwheel = "";
        imgKnob = "images/knob.svg";
        imgKnobShadow = "images/knob_shadow.svg";
        imgKnobMini = "images/miniknob.svg";
        imgKnobMiniShadow = "images/miniknob_shadow.svg";
        imgSliderHandle = "images/slider_handle.svg";
        imgCrossfaderHandle = "images/slider_handle_crossfader.svg";
        imgBpmSliderBackground = "images/slider_bpm.svg";
        imgVolumeSliderBackground = "images/slider_volume.svg";
        imgCrossfaderBackground = "images/slider_crossfader.svg";
    }
}
