import "." as Skin
import "Deck" as DeckComponent
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import "Theme"

Item {
    id: root

    required property ApplicationWindow applicationWindow
    property alias menuBar: nativeApplicationMenuLoader.item

    property alias editDeck: editDeckButton.checked
    property var focusedDeck: null
    // Always start in DJ 2 Decks view (viewMode: 1); user can still switch freely during session.
    property int viewMode: 1
    onViewModeChanged: Mixxx.MobileApp.mobileViewMode = viewMode
    // Items of the top bar hidden in Settings → Interface
    readonly property var hiddenTopBarItems: Mixxx.MobileApp.hiddenTopBarItems
    function topBarItemShown(name) {
        return root.hiddenTopBarItems.indexOf(name) < 0;
    }
    // The views of the top bar, by view mode
    readonly property var topBarViews: [{mode: 1, name: "dj"}, {mode: 3, name: "wave"}, {mode: 2, name: "lib"}, {mode: 0, name: "ctl"}]
    readonly property int shownTopBarViews: root.topBarViews.filter(view => root.topBarItemShown(view.name)).length
    // A hidden view is left for the first view still shown
    function leaveHiddenView() {
        const current = root.topBarViews.find(view => view.mode === root.viewMode);
        if (!current || root.topBarItemShown(current.name)) {
            return;
        }
        const first = root.topBarViews.find(view => root.topBarItemShown(view.name));
        if (first) {
            root.viewMode = first.mode;
        }
    }
    onHiddenTopBarItemsChanged: root.leaveHiddenView()
    Component.onCompleted: root.leaveHiddenView()
    property bool maximizeLibrary: viewMode === 2
    readonly property bool autoMixOpenInLibrary: !!(library.visible && library.item && library.item.showAutoMixView)
    readonly property int numDecks: 4
    readonly property int numPreviewDecks: 1
    readonly property int numSamplers: 16
    readonly property int waveformOverviewTypeRgb: 2
    readonly property bool show4decks: false
    property bool showEffects: false
    property bool showSamplers: false
    property var dvsDiagState: ({captureActive: false, deviceName: "", peakCh12: 0, peakCh34: 0, deck1Enabled: false, deck2Enabled: false})
    property string currentClockText: Qt.formatTime(new Date(), "HH:mm")

    property string quickLoadTarget: ""
    property bool quickLoadActive: false
    property int quickLoadReturnView: 1

    function openQuickLoad(group) {
        if (root.viewMode !== 2 && root.viewMode !== 0) {
            root.quickLoadReturnView = root.viewMode;
        }
        root.quickLoadTarget = (group && group.length > 0) ? group : "[Channel1]";
        root.quickLoadActive = true;
        if (library.item && library.item.showAutoMixView) {
            library.item.showAutoMixView = false;
        }
        root.viewMode = 2;
        Qt.callLater(() => {
            if (library.item && library.item.showAutoMixView) {
                library.item.showAutoMixView = false;
            }
        });
    }

    function toggleSeratoCrates() {
        seratoCratesLoader.active = !seratoCratesLoader.active;
    }

    function openDualDeckLink() {
        dualDeckLoader.active = true;
    }

    function openAudioSettings() {
        settingsPopup.openCategory(0, 0, false);
        settingsPopup.open();
    }

    Loader {
        id: nativeApplicationMenuLoader

        active: Qt.platform.os === "osx" || (Mixxx.Application.supportsGlobalMenuBar && root.applicationWindow.visibility !== Window.FullScreen)

        sourceComponent: Skin.MainMenuBar {
            actions: applicationMenuActions
        }
    }
    Skin.ApplicationMenuCommands {
        id: applicationMenuCommands

        applicationWindow: root.applicationWindow

        onShowDeveloperToolsRequested: {
            devToolsWindow.show();
            devToolsWindow.raise();
            devToolsWindow.requestActivate();
        }
    }
    Skin.ApplicationMenuActions {
        id: applicationMenuActions

        applicationWindow: root.applicationWindow
        commands: applicationMenuCommands
        numberOfDecks: root.show4decks ? root.numDecks : 2

        onFocusLibrarySearchRequested: {
            // The library stays loaded while hidden, show it first
            if (!library.visible) {
                root.viewMode = 2;
            }
            Qt.callLater(() => {
                if (library.item) {
                    library.item.focusSearch();
                }
            });
        }
    }
    Skin.LibraryScanSummaryDialog {
    }
    Mixxx.ControlProxy {
        group: "[App]"
        key: "num_decks"

        onInitializedChanged: {
            value = root.numDecks;
        }
    }
    Mixxx.ControlProxy {
        group: "[App]"
        key: "num_samplers"

        onInitializedChanged: {
            value = root.numSamplers;
        }
    }
    Mixxx.ControlProxy {
        group: "[App]"
        key: "num_preview_decks"

        onInitializedChanged: {
            value = root.numPreviewDecks;
        }
    }
    Mixxx.ControlProxy {
        group: "[Waveform]"
        key: "WaveformOverviewType"

        onInitializedChanged: {
            value = root.waveformOverviewTypeRgb;
        }
    }
    Mixxx.ControlProxy {
        id: headSplitControl
        group: "[Master]"
        key: "headSplit"
    }
    // Always start with Mixer visible for DJ 2 Decks; LINK Slave still switches automatically when live.
    property bool hideMixerForHardware: false
    onHideMixerForHardwareChanged: Mixxx.MobileApp.hideMixerForHardware = hideMixerForHardware

    property int manualSingleDeck: 0 // 0: off, 1: Deck 1, 2: Deck 2
    readonly property bool dualLinkSlaveActive: Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected
    readonly property bool dualLinkMasterActive: Mixxx.DualDeck.isMaster && Mixxx.DualDeck.connectedSlavesCount > 0
    readonly property bool manualSingleDeckMode: !dualLinkSlaveActive && !dualLinkMasterActive && manualSingleDeck > 0
    readonly property bool singleDeckLinkMode: dualLinkSlaveActive || dualLinkMasterActive || manualSingleDeckMode
    readonly property bool stackedLinkWaveforms: (dualLinkSlaveActive || dualLinkMasterActive) ? Mixxx.DualDeck.showStackedWaveform : manualSingleDeckMode
    readonly property bool hideOtherWaveformInLink: singleDeckLinkMode && !stackedLinkWaveforms
    readonly property int singleDeckNumber: {
        if (dualLinkSlaveActive) {
            return Math.max(1, Math.min(2, Mixxx.DualDeck.assignedDeck));
        }
        if (dualLinkMasterActive) {
            const slaves = Mixxx.DualDeck.slaveDecks || [];
            return (slaves.indexOf(1) !== -1 && slaves.indexOf(2) === -1) ? 2 : 1;
        }
        if (manualSingleDeckMode) {
            return manualSingleDeck;
        }
        return 1;
    }
    // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
    Mixxx.ControlProxy {
        id: deck1QuantizeControl
        group: "[Channel1]"
        key: "quantize"
    }
    Mixxx.ControlProxy {
        id: deck2QuantizeControl
        group: "[Channel2]"
        key: "quantize"
    }
    Mixxx.ControlProxy {
        id: deck3QuantizeControl
        group: "[Channel3]"
        key: "quantize"
    }
    Mixxx.ControlProxy {
        id: deck4QuantizeControl
        group: "[Channel4]"
        key: "quantize"
    }
    Mixxx.ControlProxy {
        id: xfaderDisabledControl
        group: "[Master]"
        key: "crossfader_disabled"
    }
    Mixxx.ControlProxy {
        id: masterVuLeftControl
        group: "[Master]"
        key: "vu_meter_left"
    }
    Mixxx.ControlProxy {
        id: masterVuRightControl
        group: "[Master]"
        key: "vu_meter_right"
    }
    Mixxx.ControlProxy {
        id: masterPeakControl
        group: "[Master]"
        key: "peak_indicator"
    }
    Mixxx.ControlProxy {
        id: masterGainProxy
        group: "[Master]"
        key: "gain"
    }
    Mixxx.ControlProxy {
        id: audioOverloadControl
        group: "[App]"
        key: "audio_latency_overload"
    }
    Mixxx.ControlProxy {
        id: masterGainControl
        group: "[Master]"
        key: "gain"
    }
    Mixxx.ControlProxy {
        id: headGainControl
        group: "[Master]"
        key: "headGain"
    }
    Mixxx.ControlProxy {
        id: headMixControl
        group: "[Master]"
        key: "headMix"
    }
    Mixxx.ControlProxy {
        id: micEnabledControl
        group: "[Microphone]"
        key: "enabled"
    }
    Mixxx.ControlProxy {
        id: micTalkoverControl
        group: "[Microphone]"
        key: "talkover"
    }
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.currentClockText = Qt.formatTime(new Date(), "HH:mm");
            root.dvsDiagState = Mixxx.MobileAudio.dvsDiagnostics();
        }
    }
    // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
    Image {
        anchors.fill: parent
        visible: Theme.imgPaperBackground !== ""
        source: Theme.imgPaperBackground !== "" ? Qt.resolvedUrl(Theme.imgPaperBackground) : ""
        fillMode: Image.PreserveAspectCrop
        z: -1
    }

    // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
    // Activity of the stations, watched from the top bar so a section
    // left playing with its panel closed is visible (and can be stopped
    // with a long press on its button). These proxies live as long as
    // the skin, unlike the ones inside the panels.
    Mixxx.ControlProxy {
        id: groovePlayControl
        group: "[GrooveStation]"
        key: "play"
    }
    Mixxx.ControlProxy {
        id: fxSceneOnControl
        group: "[FxStation]"
        key: "scene_on"
    }
    Mixxx.ControlProxy {
        id: fxIsolateLowControl
        group: "[FxStation]"
        key: "isolate_low"
    }
    Mixxx.ControlProxy {
        id: fxIsolateMidControl
        group: "[FxStation]"
        key: "isolate_mid"
    }
    Mixxx.ControlProxy {
        id: fxIsolateHighControl
        group: "[FxStation]"
        key: "isolate_high"
    }
    Mixxx.ControlProxy {
        id: fxLoopStepsControl
        group: "[FxStation]"
        key: "xpad_loop_steps"
    }
    Mixxx.ControlProxy {
        id: fxOverdubControl
        group: "[FxStation]"
        key: "xpad_overdub"
    }
    Mixxx.ControlProxy {
        id: fxDivisionControl
        group: "[FxStation]"
        key: "xpad_division"
    }
    Mixxx.ControlProxy {
        id: fxClearControl
        group: "[FxStation]"
        key: "xpad_clear"
    }
    readonly property bool grooveStationActive: groovePlayControl.value > 0
    readonly property bool fxStationActive: fxSceneOnControl.value > 0
            || Math.abs(fxIsolateLowControl.value) > 0.01
            || Math.abs(fxIsolateMidControl.value) > 0.01
            || Math.abs(fxIsolateHighControl.value) > 0.01
            || fxLoopStepsControl.value > 0
    property int samplerPlayingMask: 0
    readonly property bool samplerStationActive: samplerPlayingMask !== 0
    Repeater {
        model: root.numSamplers

        Item {
            id: samplerWatch
            required property int index
            visible: false

            Mixxx.ControlProxy {
                group: "[Sampler" + (samplerWatch.index + 1) + "]"
                key: "play"
                onValueChanged: {
                    const bit = 1 << samplerWatch.index;
                    root.samplerPlayingMask = value > 0
                            ? (root.samplerPlayingMask | bit)
                            : (root.samplerPlayingMask & ~bit);
                }
                Component.onCompleted: {
                    if (value > 0) {
                        root.samplerPlayingMask |= 1 << samplerWatch.index;
                    }
                }
            }
        }
    }
    // Standard effect rack: a unit with an enabled effect assigned to
    // Master or Headphone keeps sounding with the FX panel closed
    // (e.g. a metronome left on Master), so watch it from the top bar.
    property int fxRackActiveMask: 0
    readonly property bool fxRackActive: fxRackActiveMask !== 0
    Repeater {
        model: 4

        Item {
            id: fxUnitWatch
            required property int index
            visible: false
            readonly property string unitGroup: "[EffectRack1_EffectUnit" + (index + 1) + "]"
            readonly property bool unitActive: unitEnabledControl.value > 0
                    && (masterEnableControl.value > 0 || headphoneEnableControl.value > 0)
                    && (effect1EnabledControl.value > 0
                        || effect2EnabledControl.value > 0
                        || effect3EnabledControl.value > 0)
            onUnitActiveChanged: {
                const bit = 1 << fxUnitWatch.index;
                root.fxRackActiveMask = unitActive
                        ? (root.fxRackActiveMask | bit)
                        : (root.fxRackActiveMask & ~bit);
            }
            Component.onCompleted: {
                if (unitActive) {
                    root.fxRackActiveMask |= 1 << fxUnitWatch.index;
                }
            }

            Mixxx.ControlProxy {
                id: unitEnabledControl
                group: fxUnitWatch.unitGroup
                key: "enabled"
            }
            Mixxx.ControlProxy {
                id: masterEnableControl
                group: fxUnitWatch.unitGroup
                key: "group_[Master]_enable"
            }
            Mixxx.ControlProxy {
                id: headphoneEnableControl
                group: fxUnitWatch.unitGroup
                key: "group_[Headphone]_enable"
            }
            Mixxx.ControlProxy {
                id: effect1EnabledControl
                group: "[EffectRack1_EffectUnit" + (fxUnitWatch.index + 1) + "_Effect1]"
                key: "enabled"
            }
            Mixxx.ControlProxy {
                id: effect2EnabledControl
                group: "[EffectRack1_EffectUnit" + (fxUnitWatch.index + 1) + "_Effect2]"
                key: "enabled"
            }
            Mixxx.ControlProxy {
                id: effect3EnabledControl
                group: "[EffectRack1_EffectUnit" + (fxUnitWatch.index + 1) + "_Effect3]"
                key: "enabled"
            }
        }
    }
    function stopGrooveStation() {
        groovePlayControl.value = 0;
    }
    function stopFxStation() {
        fxSceneOnControl.value = 0;
        fxIsolateLowControl.value = 0;
        fxIsolateMidControl.value = 0;
        fxIsolateHighControl.value = 0;
        fxOverdubControl.value = 0;
        fxDivisionControl.value = 0;
        fxClearControl.value = 1;
        fxClearControl.value = 0;
    }
    // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
    Column {
        id: content

        anchors.fill: parent
        enabled: !quickLoadDrawer.opened && !settingsPopup.opened

        move: Transition {
            NumberAnimation {
                duration: 150
                properties: "x,y"
            }
        }

        Rectangle {
            id: toolbar

            color: Theme.toolbarBackgroundColor
            height: 38
            radius: 1
            width: parent.width
            z: 20

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.dayMode ? "#94a3b8" : "#263042"
            }

            Flickable {
                anchors.fill: parent
                anchors.leftMargin: root.applicationWindow.isMobile ? Math.max(6, root.applicationWindow.safeLeft + 4) : 6
                anchors.rightMargin: root.applicationWindow.isMobile ? Math.max(6, root.applicationWindow.safeRight + 4) : 6
                clip: true
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: Math.max(width, topBarLayout.implicitWidth)
                contentHeight: height

                RowLayout {
                    id: topBarLayout
                    width: Math.max(parent.width, implicitWidth)
                    height: parent.height
                    spacing: 6

                // === ZONA IZQUIERDA (FIJA): Logo + Vistas + LIB + MIX ===
                RowLayout {
                    id: leftZone
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 4

                    // Ícono de vinilo del nuevo logo (tocar abre Audio/DVS)
                    Rectangle {
                        id: logoSlot
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 28
                        radius: 6
                        color: Theme.dayMode ? "#0f172a" : "#111622"
                        border.color: Theme.accentColor
                        border.width: 1

                        Image {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            source: "qrc:/images/branding/topbar_vinyl_icon.svg"
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.openAudioSettings()
                        }
                    }

                    Skin.Button {
                        id: viewSelectorButton
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 60
                        visible: root.shownTopBarViews > 0
                        activeColor: Theme.accentColor
                        backgroundColor: Theme.dayMode ? "#dbe2ec" : "#181d27"
                        normalColor: Theme.dayMode ? "#0f172a" : "#ffffff"
                        font.bold: true
                        font.pixelSize: 10
                        text: (root.viewMode === 1 ? "DJ" : (root.viewMode === 3 ? qsTr("WAVE") : (root.viewMode === 2 ? qsTr("LIB") : qsTr("CTL")))) + " v"
                        onClicked: viewModeMenu.open()

                        Menu {
                            id: viewModeMenu
                            y: viewSelectorButton.height + 2

                            MenuItem {
                                text: "DJ"
                                onTriggered: root.viewMode = 1
                            }
                            MenuItem {
                                text: qsTr("WAVE")
                                onTriggered: root.viewMode = 3
                            }
                            MenuItem {
                                text: qsTr("LIB")
                                onTriggered: root.viewMode = 2
                            }
                            MenuItem {
                                text: qsTr("CTL")
                                onTriggered: root.viewMode = 0
                            }
                        }
                    }

                    Skin.Button {
                        id: libToggleButton
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 36
                        activeColor: "#38bdf8"
                        backgroundColor: (root.viewMode === 2 || root.maximizeLibrary) ? "#0c4a6e" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                        normalColor: (root.viewMode === 2 || root.maximizeLibrary) ? "#ffffff" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                        checkable: true
                        checked: root.viewMode === 2 || root.maximizeLibrary
                        text: "LIB"
                        font.bold: true
                        font.pixelSize: 10
                        onClicked: {
                            root.viewMode = (root.viewMode === 2) ? 1 : 2;
                        }
                    }

                    Skin.Button {
                        id: mixerToggleButton
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 48
                        activeColor: root.manualSingleDeckMode ? "#f97316" : "#22c55e"
                        backgroundColor: root.manualSingleDeckMode ? "#7c2d12" : "#14532d"
                        normalColor: "#ffffff"
                        checkable: false
                        checked: true
                        text: root.singleDeckLinkMode ? "1D" : "2D / MIX"
                        font.bold: true
                        font.pixelSize: 10
                        onClicked: {
                            // Simplified: only 2 Decks WITH Mixer <-> 1 Deck Booth (no 2D-without-mixer, no 1D1/1D2 cycle)
                            root.hideMixerForHardware = false;
                            if (root.manualSingleDeckMode) {
                                root.manualSingleDeck = 0;
                            } else {
                                root.manualSingleDeck = 1;
                            }
                        }
                    }
                }

                // === ZONA CENTRO (SCROLL SUAVE EN PANTALLAS ESTRECHAS): VU Master + Herramientas ===
                Flickable {
                    id: toolbarFlickable
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    contentWidth: toolbarRow.implicitWidth
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    RowLayout {
                        id: toolbarRow
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height
                        spacing: 4

                        // Vúmetro Master Estéreo L/R compacto + LED Clip (toque abre ajuste Master Gain)
                        Rectangle {
                            id: masterVuContainer
                            Layout.preferredWidth: 58
                            Layout.preferredHeight: 26
                            radius: 4
                            color: Theme.dayMode ? "#cbd5e1" : "#10141d"
                            border.color: masterPeakControl.value > 0 ? "#ef4444" : (Theme.dayMode ? "#94a3b8" : "#263042")
                            border.width: 1
                            MouseArea {
                                anchors.fill: parent
                                onClicked: masterGainPopup.open()
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.right: clipLed.left
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 4
                                anchors.rightMargin: 3
                                spacing: 3

                                // Canal L
                                Rectangle {
                                    width: parent.width
                                    height: 5
                                    radius: 2
                                    color: Theme.dayMode ? "#94a3b8" : "#1e2430"
                                    Rectangle {
                                        height: parent.height
                                        radius: 2
                                        width: Math.max(0, Math.min(1, masterVuLeftControl.value)) * parent.width
                                        color: masterVuLeftControl.value > 0.85 ? "#ef4444" : (masterVuLeftControl.value > 0.65 ? "#f59e0b" : "#22c55e")
                                    }
                                }
                                // Canal R
                                Rectangle {
                                    width: parent.width
                                    height: 5
                                    radius: 2
                                    color: Theme.dayMode ? "#94a3b8" : "#1e2430"
                                    Rectangle {
                                        height: parent.height
                                        radius: 2
                                        width: Math.max(0, Math.min(1, masterVuRightControl.value)) * parent.width
                                        color: masterVuRightControl.value > 0.85 ? "#ef4444" : (masterVuRightControl.value > 0.65 ? "#f59e0b" : "#22c55e")
                                    }
                                }
                            }

                            Rectangle {
                                id: clipLed
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                height: 12
                                radius: 2
                                color: masterPeakControl.value > 0 ? "#ff1744" : (Theme.dayMode ? "#94a3b8" : "#283142")
                            }
                        }

                        Skin.Button {
                            visible: root.topBarItemShown("quantize")
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 30
                            readonly property bool quantizeOn: {
                                if (Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected) {
                                    const g = Mixxx.DualDeck.assignedDeck;
                                    if (g === 1) return deck1QuantizeControl.value > 0;
                                    if (g === 2) return deck2QuantizeControl.value > 0;
                                    if (g === 3) return deck3QuantizeControl.value > 0;
                                    return deck4QuantizeControl.value > 0;
                                }
                                return deck1QuantizeControl.value > 0 || deck2QuantizeControl.value > 0 || deck3QuantizeControl.value > 0 || deck4QuantizeControl.value > 0;
                            }
                            activeColor: "#ff9a1f"
                            backgroundColor: quantizeOn ? "#e65100" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: quantizeOn ? "#ffffff" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: quantizeOn
                            text: "Q"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: {
                                if (Mixxx.ControllerLearning.active) {
                                    Mixxx.ControllerLearning.tapUiControl("[Channel1]", "quantize");
                                    return;
                                }
                                const next = quantizeOn ? 0 : 1;
                                deck1QuantizeControl.value = next;
                                deck2QuantizeControl.value = next;
                                deck3QuantizeControl.value = next;
                                deck4QuantizeControl.value = next;
                                if (Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected) {
                                    Mixxx.DualDeck.sendDeckCommand("quantize", next);
                                }
                            }
                        }

                        Skin.MobileRecordButton {
                            Layout.preferredHeight: 28
                        }

                        Skin.Button {
                            id: showEffectsButton
                            readonly property bool anyFxActive: root.showEffects || fxStationLoader.panel === "fx" || xyPadOverlay.visible
                            visible: root.topBarItemShown("fx")
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 42
                            activeColor: "#e040fb"
                            backgroundColor: anyFxActive ? "#4a148c" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: anyFxActive ? "#ea80fc" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: anyFxActive
                            text: "FX v"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: fxSelectorMenu.open()

                            Menu {
                                id: fxSelectorMenu
                                y: showEffectsButton.height + 2

                                MenuItem {
                                    text: (root.showEffects ? "● " : "") + "Barra FX"
                                    onTriggered: root.showEffects = !root.showEffects
                                }
                                MenuItem {
                                    text: (fxStationLoader.panel === "fx" ? "● " : "") + "FX Station"
                                    onTriggered: fxStationLoader.panel = fxStationLoader.panel === "fx" ? "" : "fx"
                                }
                                MenuItem {
                                    text: (xyPadOverlay.visible ? "● " : "") + "XY Pad"
                                    onTriggered: xyPadOverlay.visible = !xyPadOverlay.visible
                                }
                            }
                        }

                        Skin.Button {
                            visible: root.topBarItemShown("samples")
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 40
                            activeColor: "#ff9100"
                            backgroundColor: fxStationLoader.panel === "samples" ? "#5a2900" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: fxStationLoader.panel === "samples" ? "#ffb74d" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: fxStationLoader.panel === "samples"
                            text: "SMP"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: fxStationLoader.panel = fxStationLoader.panel === "samples" ? "" : "samples"
                        }

                        Skin.Button {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 40
                            activeColor: "#14b8a6"
                            backgroundColor: fxStationLoader.panel === "groove" ? "#134e4a" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: fxStationLoader.panel === "groove" ? "#5eead4" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: fxStationLoader.panel === "groove"
                            text: "GRV"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: fxStationLoader.panel = fxStationLoader.panel === "groove" ? "" : "groove"
                        }

                        Skin.Button {
                            id: seqTopBtn
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 40
                            activeColor: "#38BDF8"
                            backgroundColor: cueSeqPanel.visible ? "#0F2B3A" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: cueSeqPanel.visible ? "#7DD3FC" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: cueSeqPanel.visible
                            text: "SEQ"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: cueSeqPanel.visible = !cueSeqPanel.visible
                        }

                        Skin.Button {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: Mixxx.MobileLibrary.autoDjEnabled ? 54 : 44
                            activeColor: "#22c55e"
                            backgroundColor: (Mixxx.MobileLibrary.autoDjEnabled || (root.viewMode === 2 && library.item && library.item.showAutoMixView)) ? "#14532d" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: (Mixxx.MobileLibrary.autoDjEnabled || (root.viewMode === 2 && library.item && library.item.showAutoMixView)) ? "#86efac" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: Mixxx.MobileLibrary.autoDjEnabled || (root.viewMode === 2 && library.item && library.item.showAutoMixView)
                            text: Mixxx.MobileLibrary.autoDjEnabled ? "● AUTO" : "AUTO"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: {
                                if (root.viewMode === 2 && library.item && library.item.showAutoMixView) {
                                    root.viewMode = 1;
                                } else {
                                    root.openAutoMixInLibrary();
                                }
                            }
                        }

                        Skin.Button {
                            id: midiLearnTopButton
                            readonly property bool hasController: !!(Mixxx.ControllersManager && Mixxx.ControllersManager.controllers && Mixxx.ControllersManager.controllers.length > 0)
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 46
                            activeColor: "#00e5ff"
                            backgroundColor: seratoMidiLearnLoader.active ? "#0d3640" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: seratoMidiLearnLoader.active ? "#80deea" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: seratoMidiLearnLoader.active
                            text: (hasController ? "● " : "") + "MIDI"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: seratoMidiLearnLoader.active = !seratoMidiLearnLoader.active
                        }

                        Skin.Button {
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 44
                            activeColor: "#38bdf8"
                            backgroundColor: (dualDeckLoader.active || Mixxx.DualDeck.connected) ? "#0c4a6e" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: (dualDeckLoader.active || Mixxx.DualDeck.connected) ? "#7dd3fc" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: dualDeckLoader.active || Mixxx.DualDeck.connected
                            text: (Mixxx.DualDeck.connected ? "● " : "") + "LINK"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: dualDeckLoader.active = !dualDeckLoader.active
                        }

                        // Siempre visible (excepto en modo LINK Esclavo) para abrir el Rack DMX y activar/conectar uDMX o WS
                        Skin.Button {
                            visible: !Mixxx.DualDeck.isSlave
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 42
                            activeColor: dmxRackLoader.active ? "#f43f5e" : "#22c55e"
                            backgroundColor: dmxRackLoader.active
                                    ? "#881337"
                                    : ((Mixxx.Dmx.connected || Mixxx.Dmx.wsConnected)
                                            ? "#14532d"
                                            : (Theme.dayMode ? "#dbe2ec" : "#181d27"))
                            normalColor: dmxRackLoader.active
                                    ? "#fda4af"
                                    : ((Mixxx.Dmx.connected || Mixxx.Dmx.wsConnected)
                                            ? "#86efac"
                                            : (Theme.dayMode ? "#1e293b" : "#b0bec5"))
                            checkable: true
                            checked: dmxRackLoader.active
                            text: "DMX"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: dmxRackLoader.active = !dmxRackLoader.active
                        }

                        // Condicional: solo si hay micrófono configurado
                        Skin.Button {
                            visible: micEnabledControl.value > 0
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 38
                            activeColor: "#f59e0b"
                            backgroundColor: micTalkoverControl.value > 0 ? "#78350f" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: micTalkoverControl.value > 0 ? "#fde68a" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            checkable: true
                            checked: micTalkoverControl.value > 0
                            text: "MIC"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: micTalkoverControl.value = micTalkoverControl.value > 0 ? 0 : 1
                        }

                        // Condicional: solo cuando el Mixer está oculto
                        Skin.Button {
                            id: quickAudioButton
                            visible: root.hideMixerForHardware
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 48
                            activeColor: "#38bdf8"
                            backgroundColor: quickAudioPopup.opened ? "#0c4a6e" : (Theme.dayMode ? "#dbe2ec" : "#181d27")
                            normalColor: quickAudioPopup.opened ? "#ffffff" : (Theme.dayMode ? "#1e293b" : "#b0bec5")
                            text: "AUDIO"
                            font.bold: true
                            font.pixelSize: 10
                            onClicked: quickAudioPopup.opened ? quickAudioPopup.close() : quickAudioPopup.open()

                            Popup {
                                id: quickAudioPopup
                                y: quickAudioButton.height + 4
                                width: 220
                                padding: 10
                                background: Rectangle {
                                    color: Theme.dayMode ? "#f1f5f9" : "#141923"
                                    border.color: Theme.accentColor
                                    border.width: 1
                                    radius: 8
                                }
                                contentItem: ColumnLayout {
                                    spacing: 8
                                    Text {
                                        text: "Control Rápido de Audio"
                                        color: Theme.textColor
                                        font.bold: true
                                        font.pixelSize: 11
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Master"; color: Theme.textColor; font.pixelSize: 10; Layout.preferredWidth: 52 }
                                        Slider {
                                            Layout.fillWidth: true
                                            from: 0.0; to: 1.0
                                            value: masterGainControl.value
                                            onPressedChanged: if (pressed && Mixxx.ControllerLearning.active) Mixxx.ControllerLearning.tapUiControl("[Master]", "gain")
                                            onMoved: if (!Mixxx.ControllerLearning.active) masterGainControl.value = value
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Cue Vol"; color: Theme.textColor; font.pixelSize: 10; Layout.preferredWidth: 52 }
                                        Slider {
                                            Layout.fillWidth: true
                                            from: 0.0; to: 1.0
                                            value: headGainControl.value
                                            onPressedChanged: if (pressed && Mixxx.ControllerLearning.active) Mixxx.ControllerLearning.tapUiControl("[Master]", "headGain")
                                            onMoved: if (!Mixxx.ControllerLearning.active) headGainControl.value = value
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "Cue Mix"; color: Theme.textColor; font.pixelSize: 10; Layout.preferredWidth: 52 }
                                        Slider {
                                            Layout.fillWidth: true
                                            from: -1.0; to: 1.0
                                            value: headMixControl.value
                                            onPressedChanged: if (pressed && Mixxx.ControllerLearning.active) Mixxx.ControllerLearning.tapUiControl("[Master]", "headMix")
                                            onMoved: if (!Mixxx.ControllerLearning.active) headMixControl.value = value
                                        }
                                    }
                                }
                            }
                        }

                        // Stems queue indicator
                        Skin.Button {
                            id: stemsIndicator
                            readonly property bool active: Mixxx.Stems.pendingCount > 0
                            visible: active
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: active ? stemsIndicatorMetrics.width + 18 : 0
                            activeColor: Theme.accentColor
                            backgroundColor: Mixxx.Stems.hold !== "" ? "#4a3a12" : "#1e3a5f"
                            normalColor: "#ffffff"
                            font.bold: true
                            font.pixelSize: 10
                            text: Mixxx.Stems.hold !== ""
                                    ? `🎚 ⏸ ${Mixxx.Stems.pendingCount}`
                                    : `🎚 ${Math.round(Mixxx.Stems.progress * 100)}% · ${Mixxx.Stems.pendingCount}`
                            onClicked: stemsOverlay.openQueue()

                            TextMetrics {
                                id: stemsIndicatorMetrics
                                font.bold: true
                                font.pixelSize: 10
                                text: stemsIndicator.text
                            }
                        }

                        Skin.Button {
                            id: editDeckButton
                            Layout.preferredHeight: 28
                            Layout.preferredWidth: 42
                            activeColor: "#F59E0B"
                            checkable: true
                            checked: Theme.editHotcueColors
                            onCheckedChanged: Theme.editHotcueColors = checked
                            text: qsTr("Edit")
                            visible: true
                        }

                        DeckComponent.WaveStyleButton {
                            Layout.preferredHeight: 28
                            compact: root.width < 760
                        }
                    }
                }

                // === ZONA DERECHA (FIJA): Tema Día/Noche + Telemetría (USB/CPU/Batería/Hora) + Ajustes ===
                RowLayout {
                    id: rightZone
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 5

                    Skin.Button {
                        id: dayNightButton
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 28
                        activeColor: "#fbbf24"
                        backgroundColor: Theme.dayMode ? "#fef3c7" : "#181d27"
                        normalColor: Theme.dayMode ? "#b45309" : "#fde047"
                        text: Theme.dayMode ? "☀" : "🌙"
                        font.pixelSize: 12
                        onClicked: Theme.dayMode = !Theme.dayMode
                    }

                    // Bloque de telemetría USB/DVS + CPU + Batería + Hora
                    Rectangle {
                        id: telemetryBox
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: telemetryRow.implicitWidth + 12
                        radius: 6
                        color: Theme.dayMode ? "#cbd5e1" : "#10141d"
                        border.color: Theme.dayMode ? "#94a3b8" : "#242c3d"
                        border.width: 1

                        RowLayout {
                            id: telemetryRow
                            anchors.centerIn: parent
                            spacing: 6

                            // LED USB / DVS
                            Row {
                                spacing: 3
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 7
                                    height: 7
                                    radius: 3.5
                                    color: {
                                        if (root.dvsDiagState.captureActive) {
                                            const sig = (root.dvsDiagState.peakCh12 || 0) + (root.dvsDiagState.peakCh34 || 0);
                                            return sig > 0.005 ? "#22c55e" : "#f59e0b";
                                        }
                                        if (root.dvsDiagState.deviceName && root.dvsDiagState.deviceName.length > 0) {
                                            return "#f59e0b";
                                        }
                                        return "#64748b";
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "USB"
                                    font.bold: true
                                    font.pixelSize: 9
                                    color: (root.dvsDiagState.captureActive || (root.dvsDiagState.deviceName && root.dvsDiagState.deviceName.length > 0)) ? (Theme.dayMode ? "#0f172a" : "#e2e8f0") : "#64748b"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.openAudioSettings()
                                }
                            }

                            // LED CPU / Audio Overload
                            Row {
                                spacing: 3
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 7
                                    height: 7
                                    radius: 3.5
                                    color: audioOverloadControl.value > 0 ? "#ef4444" : "#22c55e"
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "CPU"
                                    font.bold: true
                                    font.pixelSize: 9
                                    color: audioOverloadControl.value > 0 ? "#ef4444" : (Theme.dayMode ? "#334155" : "#94a3b8")
                                }
                            }

                            // Batería
                            Text {
                                visible: Mixxx.Battery.isBatteryAvailable
                                text: (Mixxx.Battery.isCharging ? "⚡" : "🔋") + Math.round(Mixxx.Battery.percentage) + "%"
                                font.bold: true
                                font.pixelSize: 10
                                color: {
                                    if (Mixxx.Battery.isCharging) return "#22c55e";
                                    if (Mixxx.Battery.percentage <= 20) return "#ef4444";
                                    return Theme.dayMode ? "#0f172a" : "#e2e8f0";
                                }
                            }

                            // Hora actual
                            Text {
                                text: root.currentClockText
                                font.bold: true
                                font.pixelSize: 10
                                color: Theme.dayMode ? "#0f172a" : "#e2e8f0"
                            }
                        }
                    }

                    Skin.Button {
                        id: showPreferencesButton
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 34
                        activeColor: Theme.accentColor
                        checked: settingsPopup.opened
                        icon.height: 17
                        icon.source: "images/gear.svg"
                        icon.width: 17

                        onClicked: {
                            if (!settingsPopup.opened) {
                                settingsPopup.open();
                            }
                        }
                        onPressAndHold: root.openAudioSettings()

                        // Badge de actualización disponible
                        Rectangle {
                            visible: Mixxx.AppUpdate.upstreamUpdateAvailable
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 3
                            anchors.rightMargin: 3
                            width: 7
                            height: 7
                            radius: 3.5
                            color: "#22c55e"
                            border.color: "#0f172a"
                            border.width: 1
                        }
                    }
                }
                }
            }
        }

        Skin.AutoMixMiniBar {
            id: autoMixMiniBar
            visible: Mixxx.MobileLibrary.autoDjEnabled && root.viewMode !== 2 && !root.maximizeLibrary && !fxStationLoader.covering
            width: parent.width
            onOpenQueueRequested: root.openAutoMixInLibrary()
        }

        Skin.EffectRow {
            id: effects
            visible: root.showEffects && !fxStationLoader.covering
            width: parent.width
        }

        SplitView {
            id: splitView

            // Not drawn under the FX Station when it covers it
            visible: !fxStationLoader.covering
            height: parent.height - y
            orientation: Qt.Vertical
            width: parent.width

            handle: Rectangle {
                id: handleDelegate

                property color handleColor: SplitHandle.pressed || SplitHandle.hovered ? Theme.libraryPanelSplitterHandleActive : Theme.libraryPanelSplitterHandle
                property int handleSize: SplitHandle.pressed || SplitHandle.hovered ? 6 : 3

                clip: true
                color: Theme.libraryPanelSplitterBackground
                implicitHeight: 4
                implicitWidth: 8

                containmentMask: Item {
                    height: 8
                    width: splitView.width
                    x: (handleDelegate.width - width) / 2
                }

                RowLayout {
                    anchors.centerIn: parent

                    Repeater {
                        model: 3

                        Rectangle {
                            color: handleColor
                            height: handleSize
                            radius: handleSize
                            width: handleSize
                        }
                    }
                }
            }

            Item {
                id: waveforms

                readonly property real waveDeckBarHeight: root.viewMode === 3 ? Math.min(115, Math.max(86, Math.round(parent.height * 0.38))) : 0
                readonly property real scrollingHeight: Math.max(0, height - waveDeckBarHeight)
                readonly property bool showSyncStrip: !root.show4decks && !root.hideOtherWaveformInLink && (root.viewMode === 1 || root.viewMode === 3) && scrollingHeight > 44
                readonly property real syncStripHeight: showSyncStrip ? 22 : 0
                readonly property real availWaveHeight: Math.max(0, scrollingHeight - syncStripHeight)

                SplitView.fillHeight: root.viewMode === 3 || (root.viewMode === 1 && !library.visible)
                SplitView.minimumHeight: (root.viewMode === 1 && !root.maximizeLibrary && !root.autoMixOpenInLibrary) ? 56 : 0
                SplitView.maximumHeight: (root.viewMode === 1 && !root.maximizeLibrary && !root.autoMixOpenInLibrary) ? Math.max(100, Math.round(splitView.height * 0.38)) : Number.POSITIVE_INFINITY
                SplitView.preferredHeight: {
                    if (root.viewMode === 2 || root.maximizeLibrary || root.autoMixOpenInLibrary) return 0;
                    if (root.viewMode === 3) return splitView.height;
                    if (root.viewMode === 0) return Math.round(splitView.height * 0.42);
                    return Math.max(56, Math.min(122, Math.round(splitView.height * 0.28)));
                }
                visible: root.viewMode !== 2 && !root.maximizeLibrary && !root.autoMixOpenInLibrary

                FadeBehavior on visible {
                    fadeTarget: waveforms
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#0B0D10"
                    z: -1
                }

                Loader {
                    id: deck3waveform

                    readonly property string group: "[Channel3]"

                    active: root.show4decks
                    anchors.top: parent.top
                    height: waveforms.availWaveHeight / 4
                    width: root.width

                    sourceComponent: Component {
                        Skin.WaveformDisplay {
                            group: deck3waveform.group
                            isTouchMode: root.viewMode === 1

                            FadeBehavior on visible {
                                fadeTarget: deck3waveform
                            }
                        }
                    }
                }
                Skin.WaveformDisplay {
                    id: deck1waveform

                    anchors.top: root.show4decks ? deck3waveform.bottom : parent.top
                    group: "[Channel1]"
                    height: root.stackedLinkWaveforms
                            ? Math.round(waveforms.availWaveHeight * (root.singleDeckNumber === 1 ? 0.70 : 0.30))
                            : (root.hideOtherWaveformInLink
                               ? (root.singleDeckNumber === 1 ? waveforms.availWaveHeight : 0)
                               : (waveforms.availWaveHeight / (root.show4decks ? 4 : 2)))
                    isTouchMode: root.viewMode === 1 && (!root.singleDeckLinkMode || root.singleDeckNumber === 1)
                    visible: !root.hideOtherWaveformInLink || root.singleDeckNumber === 1
                    width: root.width
                }

                // Fixed-scale 22px Beat Match Display reserved BETWEEN Deck 1 and Deck 2 (zero overlap/clipping)
                Mixxx.TransientSyncStrip {
                    id: beatPhaseSyncStrip
                    visible: waveforms.showSyncStrip
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: deck1waveform.bottom
                    height: waveforms.syncStripHeight
                    z: 2
                    group1: "[Channel1]"
                    group2: "[Channel2]"
                    track1: Mixxx.PlayerManager.getPlayer("[Channel1]")?.currentTrack ?? null
                    track2: Mixxx.PlayerManager.getPlayer("[Channel2]")?.currentTrack ?? null
                    windowSeconds: 12.0
                    playMarkerPosition: Mixxx.Config.waveformPlayMarkerPosition
                }

                Skin.WaveformDisplay {
                    id: deck2waveform

                    anchors.top: (root.hideOtherWaveformInLink && root.singleDeckNumber === 2)
                                 ? parent.top
                                 : (beatPhaseSyncStrip.visible ? beatPhaseSyncStrip.bottom : deck1waveform.bottom)
                    group: "[Channel2]"
                    height: root.stackedLinkWaveforms
                            ? Math.round(waveforms.availWaveHeight * (root.singleDeckNumber === 2 ? 0.70 : 0.30))
                            : (root.hideOtherWaveformInLink
                               ? (root.singleDeckNumber === 2 ? waveforms.availWaveHeight : 0)
                               : (waveforms.availWaveHeight / (root.show4decks ? 4 : 2)))
                    isTouchMode: root.viewMode === 1 && (!root.singleDeckLinkMode || root.singleDeckNumber === 2)
                    visible: !root.hideOtherWaveformInLink || root.singleDeckNumber === 2
                    width: root.width
                }
                Loader {
                    id: deck4waveform

                    readonly property string group: "[Channel4]"

                    active: root.show4decks
                    anchors.top: deck2waveform.bottom
                    height: waveforms.availWaveHeight / 4
                    width: root.width

                    sourceComponent: Component {
                        Skin.WaveformDisplay {
                            group: deck4waveform.group
                            isTouchMode: root.viewMode === 1

                            FadeBehavior on visible {
                                fadeTarget: deck4waveform
                            }
                        }
                    }
                }

                WaveDeckBar {
                    id: waveDeckBar
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: waveforms.waveDeckBarHeight
                    visible: root.viewMode === 3
                    z: 10
                }
            }
            Item {
                id: lowerSection

                readonly property real maxDeckRowHeight: Math.max(150, Math.round(splitView.height * 0.80))
                readonly property real targetDeckHeight: (root.viewMode === 2 || root.maximizeLibrary) ? 70 : mixer.height

                SplitView.fillHeight: root.viewMode === 0 || root.viewMode === 2 || root.maximizeLibrary || (root.viewMode === 1 && library.visible)
                SplitView.minimumHeight: (root.viewMode === 1 && !root.maximizeLibrary) ? Math.min(targetDeckHeight, Math.round(splitView.height * 0.78)) : 60
                SplitView.preferredHeight: (root.viewMode === 1 && !library.visible) ? Math.min(targetDeckHeight, lowerSection.maxDeckRowHeight) : Math.round(splitView.height * 0.78)
                visible: root.viewMode !== 3

                Deck {
                    id: deck1

                    editMode: root.editDeck
                    group: "[Channel1]"
                    hardwareMode: root.hideMixerForHardware || root.singleDeckLinkMode
                    height: (root.viewMode === 2 || root.maximizeLibrary) ? 70 : root.show4decks ? mixer.height / 2 : mixer.height
                    minimized: root.viewMode === 2 || root.maximizeLibrary
                    visible: root.viewMode === 1 && !root.maximizeLibrary && (!root.singleDeckLinkMode || root.singleDeckNumber === 1)

                    Behavior on height {
                        SpringAnimation {
                            id: deck1HeightAnimation

                            damping: 0.2
                            duration: 500
                            spring: 2
                        }
                    }
                    states: [
                        State {
                            when: root.singleDeckLinkMode && root.singleDeckNumber === 1

                            AnchorChanges {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                target: deck1
                            }
                        },
                        State {
                            when: !root.singleDeckLinkMode && (root.maximizeLibrary || root.viewMode === 2 || root.hideMixerForHardware)

                            AnchorChanges {
                                anchors.right: parent.horizontalCenter
                                target: deck1
                            }
                        }
                    ]

                    onToggleFocus: {
                        root.focusedDeck = (root.focusedDeck === deck1) ? null : deck1;
                    }

                    anchors {
                        left: parent.left
                        right: mixer.left
                        top: parent.top
                    }
                }
                Mixer {
                    id: mixer

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    groups: [deck1.group, deck2.group, deck3.group, deck4.group]
                    height: (!root.show4decks && lowerSection.maxDeckRowHeight > 0) ? Math.min(implicitHeight, lowerSection.maxDeckRowHeight) : implicitHeight
                    show4decks: root.show4decks
                    visible: root.viewMode === 1 && !root.maximizeLibrary && !root.hideMixerForHardware && !root.singleDeckLinkMode
                    width: implicitWidth

                    Behavior on height {
                        SpringAnimation {
                            id: mixerHeightAnimation

                            damping: 0.2
                            duration: 500
                            spring: 2
                        }
                    }
                    states: [
                        State {
                            when: (!root.focusedDeck || root.width > 1400) && !root.maximizeLibrary && !root.hideMixerForHardware

                            AnchorChanges {
                                anchors.horizontalCenter: parent.horizontalCenter
                                target: mixer
                            }
                        }
                    ]
                    transitions: Transition {
                        AnchorAnimation {
                            duration: 200
                        }
                    }
                    FadeBehavior on visible {
                        fadeTarget: mixer
                    }
                }
                Deck {
                    id: deck2

                    editMode: root.editDeck
                    group: "[Channel2]"
                    hardwareMode: root.hideMixerForHardware || root.singleDeckLinkMode
                    height: (root.viewMode === 2 || root.maximizeLibrary) ? 70 : root.show4decks ? mixer.height / 2 : mixer.height
                    minimized: root.viewMode === 2 || root.maximizeLibrary
                    visible: root.viewMode === 1 && !root.maximizeLibrary && (!root.singleDeckLinkMode || root.singleDeckNumber === 2)

                    Behavior on height {
                        SpringAnimation {
                            id: deck2HeightAnimation

                            damping: 0.2
                            duration: 500
                            spring: 2
                        }
                    }
                    states: [
                        State {
                            when: root.singleDeckLinkMode && root.singleDeckNumber === 2

                            AnchorChanges {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                target: deck2
                            }
                        },
                        State {
                            when: !root.singleDeckLinkMode && (root.maximizeLibrary || root.viewMode === 2 || root.hideMixerForHardware)

                            AnchorChanges {
                                anchors.left: parent.horizontalCenter
                                target: deck2
                            }
                        }
                    ]

                    onToggleFocus: {
                        root.focusedDeck = (root.focusedDeck === deck2) ? null : deck2;
                    }

                    anchors {
                        left: mixer.right
                        right: parent.right
                        top: parent.top
                    }
                }
                Loader {
                    id: deck3

                    readonly property string group: "[Channel3]"

                    active: root.show4decks
                    height: active ? (root.maximizeLibrary ? 80 : mixer.height / 2) : 0

                    Behavior on height {
                        SpringAnimation {
                            id: deck3HeightAnimation

                            damping: 0.2
                            duration: 500
                            spring: 2
                        }
                    }
                    sourceComponent: Component {
                        Deck {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            editMode: root.editDeck
                            group: deck3.group
                            hardwareMode: root.hideMixerForHardware || root.singleDeckLinkMode
                            minimized: root.maximizeLibrary
                        }
                    }
                    states: [
                        State {
                            when: root.maximizeLibrary || root.viewMode === 2 || root.hideMixerForHardware

                            AnchorChanges {
                                anchors.right: parent.horizontalCenter
                                target: deck3
                            }
                        }
                    ]

                    anchors {
                        left: parent.left
                        right: mixer.left
                        top: deck1.bottom
                    }
                }
                Loader {
                    id: deck4

                    readonly property string group: "[Channel4]"

                    active: root.show4decks
                    height: active ? (root.maximizeLibrary ? 80 : mixer.height / 2) : 0

                    Behavior on height {
                        SpringAnimation {
                            id: deck4HeightAnimation

                            damping: 0.2
                            duration: 500
                            spring: 2
                        }
                    }
                    sourceComponent: Component {
                        Deck {
                            anchors.bottom: parent.bottom
                            anchors.right: parent.right
                            editMode: root.editDeck
                            group: deck4.group
                            hardwareMode: root.hideMixerForHardware || root.singleDeckLinkMode
                            minimized: root.maximizeLibrary
                        }
                    }
                    states: [
                        State {
                            when: root.maximizeLibrary || root.viewMode === 2 || root.hideMixerForHardware

                            AnchorChanges {
                                anchors.left: parent.horizontalCenter
                                target: deck4
                            }
                        }
                    ]

                    anchors {
                        left: mixer.right
                        right: parent.right
                        top: deck2.bottom
                    }
                }

                // Skin.SamplerRow {
                //     id: samplers
                //     visible: root.showSamplers
                //     width: parent.width

                //     Skin.FadeBehavior on visible {
                //         fadeTarget: samplers
                //     }
                // }
                Loader {
                    id: library

                    // Once loaded, the library stays loaded (only hidden) when
                    // switching to another view, so it keeps its search,
                    // selection and scroll position, like the deck loaders.
                    // Hidden, it ignores the controller (see Library.qml).
                    property bool keepLoaded: false

                    active: keepLoaded || root.viewMode === 0 || root.viewMode === 2 || root.maximizeLibrary || root.height - mixer.height >= 400
                    onLoaded: Qt.callLater(function() { keepLoaded = true; })
                    visible: root.viewMode === 0 || root.viewMode === 2 || root.maximizeLibrary || (root.viewMode === 1 && root.height - mixer.height >= 400)
                    width: parent.width

                    sourceComponent: Component {
                        Skin.Library {
                            anchors.fill: parent
                            acceptsController: !quickLoadDrawer.opened && !settingsPopup.opened
                            isQuickLoad: root.quickLoadActive
                            loadTarget: root.quickLoadTarget
                            onOpenDjViewRequested: {
                                root.quickLoadActive = false;
                                root.quickLoadTarget = "";
                                root.maximizeLibrary = false;
                                root.viewMode = 1;
                            }
                            onCloseRequested: {
                                root.quickLoadActive = false;
                                root.quickLoadTarget = "";
                                root.viewMode = root.quickLoadReturnView;
                            }
                            onSwitchDeckRequested: {
                                if (root.quickLoadTarget === "[Channel1]") {
                                    root.quickLoadTarget = "[Channel2]";
                                } else if (root.quickLoadTarget === "[Channel2]") {
                                    root.quickLoadTarget = "[Channel1]";
                                }
                            }
                        }
                    }
                    states: [
                        State {
                            when: root.viewMode === 0

                            AnchorChanges {
                                anchors.bottom: parent.bottom
                                anchors.top: parent.top
                                target: library
                            }
                            PropertyChanges {
                                target: library
                                visible: true
                            }
                        },
                        State {
                            when: root.maximizeLibrary || root.viewMode === 2

                            AnchorChanges {
                                anchors.bottom: parent.bottom
                                anchors.top: parent.top
                                target: library
                            }
                            PropertyChanges {
                                target: library
                                visible: true
                            }
                        },
                        State {
                            when: root.viewMode === 1 && root.height - mixer.height >= 400

                            AnchorChanges {
                                anchors.bottom: parent.bottom
                                anchors.top: mixer.bottom
                                target: library
                            }
                            PropertyChanges {
                                target: library
                                visible: true
                            }
                        },
                        State {
                            when: root.viewMode === 1 && root.height - mixer.height < 400

                            PropertyChanges {
                                target: library
                                visible: false
                            }
                        }
                    ]

                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        top: root.viewMode === 0 ? parent.top : mixer.bottom
                    }
                }
            }
        }
    }
    // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
    function openAutoMixInLibrary() {
        root.quickLoadActive = false;
        root.quickLoadTarget = "";
        root.viewMode = 2;
        Qt.callLater(() => {
            if (library.item) {
                library.item.librarySourceMode = 0;
                library.item.showAutoMixView = true;
            }
        });
    }

    Skin.AutoDjOverlay {
        id: autoDjOverlay

        anchors.fill: parent
        z: 96
        onOpenLibraryRequested: {
            root.viewMode = 2;
        }
    }
    // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
    Skin.Settings {
        id: settingsPopup

        mainWindow: root

        height: root.applicationWindow.isMobile ? parent.height : Math.min(840, parent.height)
        modal: true
        width: root.applicationWindow.isMobile ? parent.width : Math.min(1400, parent.width)
        x: root.applicationWindow.isMobile ? 0 : Math.round((parent.width - width) / 2)
        y: root.applicationWindow.isMobile ? 0 : Math.round((parent.height - height) / 2)

        // A plain dimming like Booth: a blur of the whole window was drawn
        // again on every frame while the settings were open
        Overlay.modal: Rectangle {
            color: "#99000000"
        }
    }

    // ================= CONTROLLER ACCESS TO THE SCREENS =================
    // [Skin] controls that controller mappings can use:
    // - mobile_library_toggle: shows the LIB view, or returns to the previous
    //   view if it is shown (SHIFT+LOAD on the DDJ-400 and DDJ-FLX4)
    // - mobile_loader_deck1/2: opens the deck loader of deck 1/2
    // Besides, LOAD 1/2 open the deck loader when no library is on screen,
    // instead of loading the track selected in a library that can't be seen.
    property int viewModeBeforeLibrary: 1
    // A ControlProxy only connects to its control if it exists when the
    // proxy is created, so the proxies of these [Skin] controls only get
    // their key once their SkinControlCreator has created them.
    property bool mobileControlsCreated: false

    function toggleLibraryView() {
        if (root.viewMode === 2) {
            root.viewMode = root.viewModeBeforeLibrary === 2 ? 1 : root.viewModeBeforeLibrary;
        } else {
            root.viewModeBeforeLibrary = root.viewMode;
            root.viewMode = 2;
        }
    }

    property bool slipmatControlsCreated: false

    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "slipmat_picker_open_d1"
        buttonMode: Mixxx.SkinControlCreator.Trigger
    }
    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "slipmat_picker_open_d2"
        buttonMode: Mixxx.SkinControlCreator.Trigger
    }
    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "slipmat_picker_next"
        buttonMode: Mixxx.SkinControlCreator.Trigger
    }
    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "slipmat_picker_prev"
        buttonMode: Mixxx.SkinControlCreator.Trigger
    }
    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "slipmat_picker_confirm"
        buttonMode: Mixxx.SkinControlCreator.Trigger
        Component.onCompleted: root.slipmatControlsCreated = true
    }

    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.slipmatControlsCreated ? "slipmat_picker_open_d1" : ""
        onValueChanged: value => {
            if (value > 0) {
                root.openSlipmatPicker(1);
            }
        }
    }
    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.slipmatControlsCreated ? "slipmat_picker_open_d2" : ""
        onValueChanged: value => {
            if (value > 0) {
                root.openSlipmatPicker(2);
            }
        }
    }
    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.slipmatControlsCreated ? "slipmat_picker_next" : ""
        onValueChanged: value => {
            if (value > 0) {
                slipmatPopup.stepSlipmatSelection(1);
            }
        }
    }
    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.slipmatControlsCreated ? "slipmat_picker_prev" : ""
        onValueChanged: value => {
            if (value > 0) {
                slipmatPopup.stepSlipmatSelection(-1);
            }
        }
    }
    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.slipmatControlsCreated ? "slipmat_picker_confirm" : ""
        onValueChanged: value => {
            if (value > 0) {
                slipmatPopup.close();
            }
        }
    }

    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "mobile_library_toggle"

        Component.onCompleted: root.mobileControlsCreated = true
    }

    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.mobileControlsCreated ? "mobile_library_toggle" : ""
        onValueChanged: value => {
            if (value > 0) {
                quickLoadDrawer.close();
                root.toggleLibraryView();
            }
        }
    }

    // Shows or hides the effects (FX), e.g. SHIFT + BEAT ▶ of the DDJ-FLX4
    property bool fxControlCreated: false
    // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
    property bool samplersControlCreated: false
    // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]

    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "mobile_fx_toggle"

        Component.onCompleted: root.fxControlCreated = true
    }
    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.fxControlCreated ? "mobile_fx_toggle" : ""
        onValueChanged: value => {
            if (value > 0) {
                root.showEffects = !root.showEffects;
            }
        }
    }

    // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
    Mixxx.SkinControlCreator {
        group: "[Skin]"
        key: "mobile_samplers_toggle"

        Component.onCompleted: root.samplersControlCreated = true
    }
    Mixxx.ControlProxy {
        group: "[Skin]"
        key: root.samplersControlCreated ? "mobile_samplers_toggle" : ""
        onValueChanged: value => {
            if (value > 0) {
                fxStationLoader.panel = fxStationLoader.panel === "samples" ? "" : "samples";
            }
        }
    }
    // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]

    Repeater {
        model: 2

        Item {
            id: deckLoaderAccess

            required property int index
            readonly property string group: `[Channel${index + 1}]`
            property bool controlCreated: false

            Mixxx.SkinControlCreator {
                group: "[Skin]"
                key: `mobile_loader_deck${deckLoaderAccess.index + 1}`

                Component.onCompleted: deckLoaderAccess.controlCreated = true
            }

            Mixxx.ControlProxy {
                group: "[Skin]"
                key: deckLoaderAccess.controlCreated ? `mobile_loader_deck${deckLoaderAccess.index + 1}` : ""
                onValueChanged: value => {
                    if (value > 0) {
                        root.openQuickLoad(deckLoaderAccess.group);
                    }
                }
            }

            Mixxx.ControlProxy {
                group: deckLoaderAccess.group
                key: "LoadSelectedTrack"
                onValueChanged: value => {
                    if (value <= 0) {
                        return;
                    }
                    if (quickLoadDrawer.opened) {
                        // The library of the deck loader loads the track,
                        // close it afterwards
                        Qt.callLater(quickLoadDrawer.close);
                    } else if (!library.visible) {
                        // Deferred, so the library of the deck loader doesn't
                        // also handle this press and load a track right away
                        Qt.callLater(root.openQuickLoad, deckLoaderAccess.group);
                    }
                }
            }
        }
    }

    // Single-library QuickLoad: avoid instantiating a duplicate Skin.Library
    // inside a modal Popup, which froze the UI when tapping LOAD.
    QtObject {
        id: quickLoadDrawer
        readonly property bool opened: false
        function open() {}
        function close() {}
    }

    // The queue of the stem separation and its notices
    Skin.StemsOverlay {
        id: stemsOverlay

        anchors.fill: parent
        z: 95
    }

    // The FX Station or the Groove Station, created only while open. In
    // place of the library when the library is shown, so the decks, the
    // mixer and the waveforms stay in view; otherwise over everything under
    // the top bar.
    Loader {
        id: fxStationLoader

        // "fx", "groove", "samples" or "" (closed)
        property string panel: ""

        // The same condition as the visibility of the library
        readonly property bool docked: root.viewMode === 0 || root.viewMode === 2 || root.maximizeLibrary || (root.viewMode === 1 && root.height - mixer.height >= 400)
        readonly property bool covering: active && !docked

        active: panel !== ""
        height: docked ? library.height : parent.height - 44
        width: parent.width
        x: 0
        // The position of the library in the window, also after the split
        // handle or the effects row moved it
        y: docked ? library.mapToItem(root, 0, 0).y + 0 * (library.y + lowerSection.y + splitView.y + effects.height) : 44
        z: 92
        // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
        sourceComponent: panel === "samples" ? samplerStationComponent : (panel === "groove" ? grooveStationComponent : fxStationComponent)
        // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]

        Component {
            id: fxStationComponent

            Skin.FxStation {
                onCloseRequested: fxStationLoader.panel = ""
            }
        }
        Component {
            id: grooveStationComponent

            Skin.GrooveStation {
                onCloseRequested: fxStationLoader.panel = ""
            }
        }
        // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
        Component {
            id: samplerStationComponent

            Skin.SamplerStation {
                onCloseRequested: fxStationLoader.panel = ""
                onPickLibraryForSampler: samplerNum => root.openQuickLoad("[Sampler" + samplerNum + "]")
            }
        }
        // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
    }

    Loader {
        id: dmxRackLoader
        active: false
        visible: !Mixxx.DualDeck.isSlave
        height: parent.height - 44
        width: parent.width
        x: 0
        y: 44
        z: 94
        sourceComponent: Skin.DmxLightRack {
            onCloseRequested: dmxRackLoader.active = false
        }
    }

    Loader {
        id: seratoMidiLearnLoader

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 42
        height: active ? 34 : 0
        active: false
        visible: active
        z: 95

        sourceComponent: Component {
            SeratoMidiHudBar {
                onCloseRequested: seratoMidiLearnLoader.active = false
            }
        }
    }

    Loader {
        id: seratoCratesLoader
        active: false
        height: parent.height - 44
        width: parent.width
        x: 0
        y: 44
        z: 95
        sourceComponent: Skin.SeratoCratesView {
            onCloseRequested: seratoCratesLoader.active = false
        }
    }

    Loader {
        id: dualDeckLoader
        active: false
        height: parent.height - 44
        width: parent.width
        x: 0
        y: 44
        z: 96
        sourceComponent: Skin.DualDeckView {
            onCloseRequested: dualDeckLoader.active = false
        }
    }

    Loader {
        id: vjStageLoader
        active: false
        anchors.fill: parent
        z: 98
        sourceComponent: Skin.VjStageView {
            onCloseRequested: vjStageLoader.active = false
        }
    }

    Connections {
        target: Mixxx.DualDeck
        function onStateChanged() {
            Mixxx.Dmx.slaveMode = Mixxx.DualDeck.isSlave;
            if (Mixxx.DualDeck.isSlave) {
                dmxRackLoader.active = false;
            }
        }
        function onTrackReadyForLocalDeck(localFileUrl, deckNum) {
            const player = Mixxx.PlayerManager.getPlayer("[Channel" + deckNum + "]");
            if (player) {
                player.loadTrackFromLocationUrl(localFileUrl, false);
            }
        }
    }

    Loader {
        id: samplerLoader

        active: root.showSamplers
        anchors.bottom: parent.bottom
        height: 170
        width: parent.width
        z: 91

        sourceComponent: Skin.SamplerRow {
            anchors.fill: parent
            samplerCount: 4
        }
    }

    Skin.XYPad {
        id: xyPadOverlay
        visible: false
        z: 90
        anchors.centerIn: parent
        width: Math.min(680, parent.width - 24)
        height: Math.min(380, parent.height - 50)
        onCloseRequested: visible = false
    }

    Skin.CueSeqPanel {
        id: cueSeqPanel
        visible: false
        z: 92
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 8
        onCloseRequested: visible = false
    }

    Popup {
        id: masterGainPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(300, (Overlay.overlay ? Overlay.overlay.width : 340) - 32)
        padding: 12

        background: Rectangle {
            color: "#14171f"
            border.color: "#38BDF8"
            border.width: 1
            radius: 8
        }

        ColumnLayout {
            width: parent.width
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: qsTr("Nivel de Salida Master")
                    color: "#7DD3FC"
                    font.bold: true
                    font.pixelSize: 12
                }
                Item { Layout.fillWidth: true }
                Text {
                    readonly property real dbVal: masterGainProxy.value > 0.001 ? (20.0 * Math.log(masterGainProxy.value) / Math.LN10) : -60.0
                    text: (dbVal <= -59 ? "-∞" : (dbVal >= 0 ? "+" : "") + dbVal.toFixed(1)) + " dB"
                    color: dbVal > 3.0 ? "#FCA5A5" : "#E2E8F0"
                    font.family: "monospace"
                    font.bold: true
                    font.pixelSize: 11
                }
            }

            Slider {
                Layout.fillWidth: true
                from: 0.0
                to: 4.0
                value: masterGainProxy.value
                onMoved: masterGainProxy.value = value
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: 6
                    color: "#123857"
                    border.color: "#38BDF8"
                    Text { anchors.centerIn: parent; text: "0 dB"; color: "#E0F7FF"; font.bold: true; font.pixelSize: 10 }
                    MouseArea { anchors.fill: parent; onClicked: masterGainProxy.value = 1.0 }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    radius: 6
                    color: "#1d222d"
                    border.color: "#323A49"
                    Text { anchors.centerIn: parent; text: qsTr("Cerrar"); color: "#CBD5E1"; font.bold: true; font.pixelSize: 10 }
                    MouseArea { anchors.fill: parent; onClicked: masterGainPopup.close() }
                }
            }
        }
    }

    function openSlipmatPicker(deck) {
        slipmatPopup.targetDeck = (deck === 1 || deck === 2) ? deck : 0;
        slipmatPopup.open();
    }

    FileDialog {
        id: slipmatFileDialog
        title: qsTr("Seleccionar imagen de Slipmat")
        nameFilters: ["Imágenes (*.png *.jpg *.jpeg *.webp)"]
        fileMode: FileDialog.OpenFile
        onAccepted: {
            const urlStr = selectedFile.toString();
            if (urlStr.length > 0) {
                const importedUrl = Mixxx.MobileLibrary.importCustomSlipmat(urlStr);
                const finalUrl = (importedUrl && importedUrl.length > 0) ? importedUrl : urlStr;
                const list = (Theme.customSlipmats || []).slice();
                let name = "";
                try {
                    const decoded = decodeURIComponent(urlStr.split("/").pop());
                    if (decoded.indexOf(":") < 0 && decoded.indexOf("image") !== 0) {
                        name = decoded.replace(/\.[^.]+$/, "");
                    }
                } catch (e) {}
                if (!name) name = qsTr("Slipmat #%1").arg(list.length + 1);
                list.push({ id: "custom_" + Date.now(), name: name, url: finalUrl });
                Theme.customSlipmats = list;
                slipmatPopup.applySlipmatUrl(finalUrl);
                slipmatPopup.saveSlipmatState();
            }
        }
    }

    Connections {
        target: Mixxx.DualDeck
        function onSlipmatsSynced() {
            slipmatPopup.loadSlipmatState();
        }
    }

    Popup {
        id: slipmatPopup
        property int targetDeck: 0 // 0 = Ambos, 1 = Deck 1, 2 = Deck 2
        property var pendingDeleteItem: null
        property int modelRev: 0
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(Math.round((Overlay.overlay ? Overlay.overlay.width : 800) * 0.94), 920)
        padding: 10

        Component.onCompleted: loadSlipmatState()

        function saveSlipmatState() {
            const obj = {
                activeSlipmatUrl: Theme.activeSlipmatUrl,
                activeSlipmatUrlDeck1: Theme.activeSlipmatUrlDeck1,
                activeSlipmatUrlDeck2: Theme.activeSlipmatUrlDeck2,
                defaultSlipmatUrl: Theme.defaultSlipmatUrl,
                defaultSlipmatUrlDeck1: Theme.defaultSlipmatUrlDeck1,
                defaultSlipmatUrlDeck2: Theme.defaultSlipmatUrlDeck2,
                syncSlipmatsBothDecks: Theme.syncSlipmatsBothDecks,
                customSlipmats: Theme.customSlipmats || [],
                hiddenSlipmatIds: Theme.hiddenSlipmatIds || []
            };
            Mixxx.MobileLibrary.saveSlipmatState(JSON.stringify(obj));
        }

        function loadSlipmatState() {
            const raw = Mixxx.MobileLibrary.loadSlipmatState();
            if (!raw || raw.length < 3) return;
            try {
                const s = JSON.parse(raw);
                if (Array.isArray(s.hiddenSlipmatIds)) {
                    Theme.hiddenSlipmatIds = s.hiddenSlipmatIds;
                }
                if (Array.isArray(s.customSlipmats)) {
                    Theme.customSlipmats = s.customSlipmats;
                }
                if (typeof s.syncSlipmatsBothDecks === "boolean") {
                    Theme.syncSlipmatsBothDecks = s.syncSlipmatsBothDecks;
                }
                if (s.defaultSlipmatUrl && s.defaultSlipmatUrl.length > 0 && !isRemovedBuiltInUrl(s.defaultSlipmatUrl)) {
                    Theme.defaultSlipmatUrl = s.defaultSlipmatUrl;
                }
                if (s.defaultSlipmatUrlDeck1 && s.defaultSlipmatUrlDeck1.length > 0 && !isRemovedBuiltInUrl(s.defaultSlipmatUrlDeck1)) {
                    Theme.defaultSlipmatUrlDeck1 = s.defaultSlipmatUrlDeck1;
                }
                if (s.defaultSlipmatUrlDeck2 && s.defaultSlipmatUrlDeck2.length > 0 && !isRemovedBuiltInUrl(s.defaultSlipmatUrlDeck2)) {
                    Theme.defaultSlipmatUrlDeck2 = s.defaultSlipmatUrlDeck2;
                }
                if (s.activeSlipmatUrl && s.activeSlipmatUrl.length > 0 && !isRemovedBuiltInUrl(s.activeSlipmatUrl)) {
                    Theme.activeSlipmatUrl = s.activeSlipmatUrl;
                }
                if (s.activeSlipmatUrlDeck1 && s.activeSlipmatUrlDeck1.length > 0 && !isRemovedBuiltInUrl(s.activeSlipmatUrlDeck1)) {
                    Theme.activeSlipmatUrlDeck1 = s.activeSlipmatUrlDeck1;
                }
                if (s.activeSlipmatUrlDeck2 && s.activeSlipmatUrlDeck2.length > 0 && !isRemovedBuiltInUrl(s.activeSlipmatUrlDeck2)) {
                    Theme.activeSlipmatUrlDeck2 = s.activeSlipmatUrlDeck2;
                }
                modelRev++;
            } catch (e) {}
        }

        function isRemovedBuiltInUrl(u) {
            return u.indexOf("slipmat_reloop_center.svg") >= 0 || u.indexOf("slipmat_neon_green.png") >= 0;
        }

        function resolveSlipmatSource(u) {
            const s = u || "";
            if (s.startsWith("file://") || s.startsWith("content://") || s.startsWith("assets:") || s.startsWith("qrc:")) {
                return s;
            }
            if (s.endsWith(".svg")) {
                return Qt.resolvedUrl(s);
            }
            return Qt.resolvedUrl("../" + s);
        }

        function applySlipmatUrl(url) {
            if (targetDeck === 1) {
                Theme.syncSlipmatsBothDecks = false;
                Theme.activeSlipmatUrlDeck1 = url;
            } else if (targetDeck === 2) {
                Theme.syncSlipmatsBothDecks = false;
                Theme.activeSlipmatUrlDeck2 = url;
            } else {
                Theme.syncSlipmatsBothDecks = true;
                Theme.activeSlipmatUrl = url;
                Theme.activeSlipmatUrlDeck1 = url;
                Theme.activeSlipmatUrlDeck2 = url;
            }
            saveSlipmatState();
        }

        function setDefaultSlipmatUrl(url) {
            if (targetDeck === 1) {
                Theme.defaultSlipmatUrlDeck1 = url;
            } else if (targetDeck === 2) {
                Theme.defaultSlipmatUrlDeck2 = url;
            } else {
                Theme.defaultSlipmatUrl = url;
                Theme.defaultSlipmatUrlDeck1 = url;
                Theme.defaultSlipmatUrlDeck2 = url;
            }
            saveSlipmatState();
        }

        function currentTargetUrl() {
            if (targetDeck === 1) return Theme.activeSlipmatUrlDeck1 || Theme.defaultSlipmatUrlDeck1 || Theme.activeSlipmatUrl;
            if (targetDeck === 2) return Theme.activeSlipmatUrlDeck2 || Theme.defaultSlipmatUrlDeck2 || Theme.activeSlipmatUrl;
            return Theme.activeSlipmatUrl || Theme.defaultSlipmatUrl;
        }

        function currentDefaultUrl() {
            if (targetDeck === 1) return Theme.defaultSlipmatUrlDeck1 || Theme.defaultSlipmatUrl;
            if (targetDeck === 2) return Theme.defaultSlipmatUrlDeck2 || Theme.defaultSlipmatUrl;
            return Theme.defaultSlipmatUrl;
        }

        readonly property var builtInSlipmats: [
            { id: "reloop_edge", name: qsTr("Reloop Eje"), url: "images/slipmats/slipmat_reloop_edge.svg" },
            { id: "reloop_emblem", name: qsTr("Reloop Imagotipo"), url: "images/slipmats/slipmat_reloop_emblem.svg" },
            { id: "classic_black", name: qsTr("Clásica Negra"), url: "images/slipmats/slipmat_black_classic.png" },
            { id: "vinyl_retro", name: qsTr("Vinilo Retro"), url: "images/slipmats/slipmat_vinyl_retro.png" },
            { id: "di_geo", name: qsTr("Geométrica DI"), url: "images/slipmats/slipmat_di_geo.png" },
            { id: "opart_chevron_blue_gold", name: qsTr("Óptico Chevron Azul y Oro"), url: "images/slipmats/slipmat_opart_chevron_blue_gold.png" },
            { id: "arcade_chomp_ghosts", name: qsTr("Arcade Fantasmas Retro"), url: "images/slipmats/slipmat_arcade_chomp_ghosts.png" },
            { id: "acid_smiley_black_yellow", name: qsTr("Smiley Acid Negro/Amarillo"), url: "images/slipmats/slipmat_acid_smiley_black_yellow.png" },
            { id: "ufo_rainbow_beam", name: qsTr("OVNI Rayo Arcoíris"), url: "images/slipmats/slipmat_ufo_rainbow_beam.png" },
            { id: "opart_turing_dome_bw", name: qsTr("Óptico Laberinto 3D B/N"), url: "images/slipmats/slipmat_opart_turing_dome_bw.png" },
            { id: "psychedelic_mandala_monochrome", name: qsTr("Mandala Radial Psicodélico"), url: "images/slipmats/slipmat_psychedelic_mandala_monochrome.png" },
            { id: "koi_yin_yang_gold_black", name: qsTr("Koi Yin-Yang Oro y Negro"), url: "images/slipmats/slipmat_koi_yin_yang_gold_black.png" }
        ]

        function visibleSlipmats() {
            const _rev = modelRev; // reactive dependency
            const hidden = Theme.hiddenSlipmatIds || [];
            const out = [];
            for (let i = 0; i < builtInSlipmats.length; ++i) {
                if (hidden.indexOf(builtInSlipmats[i].id) < 0) {
                    out.push(builtInSlipmats[i]);
                }
            }
            const customs = Theme.customSlipmats || [];
            for (let j = 0; j < customs.length; ++j) {
                out.push(customs[j]);
            }
            return out;
        }

        function refreshSlipmatModel() {
            const list = visibleSlipmats();
            slipmatListModel.clear();
            for (let i = 0; i < list.length; ++i) {
                slipmatListModel.append({
                    slipId: String(list[i].id || ""),
                    name: String(list[i].name || ""),
                    url: String(list[i].url || "")
                });
            }
            slipmatCount = slipmatListModel.count;
        }

        function appendSlipmatItem(idStr, nameStr, urlStr) {
            slipmatListModel.append({
                slipId: String(idStr || ""),
                name: String(nameStr || ""),
                url: String(urlStr || "")
            });
            slipmatCount = slipmatListModel.count;
        }

        ListModel {
            id: slipmatListModel
        }

        property int slipmatCount: 0

        onOpened: refreshSlipmatModel()

        function stepSlipmatSelection(dir) {
            const list = visibleSlipmats();
            if (!list || list.length === 0) return;
            const cur = currentTargetUrl();
            let idx = 0;
            for (let i = 0; i < list.length; ++i) {
                if (list[i].url === cur) {
                    idx = i;
                    break;
                }
            }
            const nextIdx = (idx + dir + list.length) % list.length;
            applySlipmatUrl(list[nextIdx].url);
            slipmatGridView.positionViewAtIndex(nextIdx, GridView.Contain);
        }

        function requestRemoveSlipmat(idStr, nameStr, urlStr) {
            if (slipmatListModel.count <= 1) return;
            pendingDeleteItem = {
                id: String(idStr || ""),
                name: String(nameStr || ""),
                url: String(urlStr || "")
            };
        }

        function confirmRemoveSlipmat() {
            const snap = pendingDeleteItem;
            pendingDeleteItem = null;
            if (!snap || !snap.url) return;
            if (slipmatListModel.count <= 1) return;
            Qt.callLater(function() {
                // Remove ONLY the single matching item from native ListModel (zero full rebuild!)
                let remIdx = -1;
                for (let i = 0; i < slipmatListModel.count; ++i) {
                    const row = slipmatListModel.get(i);
                    if (row && ((snap.id && row.slipId === snap.id) || row.url === snap.url)) {
                        remIdx = i;
                        break;
                    }
                }
                const fallback = (slipmatListModel.count > 1)
                                 ? (remIdx === 0 ? slipmatListModel.get(1).url : slipmatListModel.get(0).url)
                                 : "images/slipmats/slipmat_reloop_edge.svg";
                if (Theme.activeSlipmatUrl === snap.url) Theme.activeSlipmatUrl = fallback;
                if (Theme.activeSlipmatUrlDeck1 === snap.url) Theme.activeSlipmatUrlDeck1 = fallback;
                if (Theme.activeSlipmatUrlDeck2 === snap.url) Theme.activeSlipmatUrlDeck2 = fallback;
                if (Theme.defaultSlipmatUrl === snap.url) Theme.defaultSlipmatUrl = fallback;
                if (Theme.defaultSlipmatUrlDeck1 === snap.url) Theme.defaultSlipmatUrlDeck1 = fallback;
                if (Theme.defaultSlipmatUrlDeck2 === snap.url) Theme.defaultSlipmatUrlDeck2 = fallback;

                if (snap.id && snap.id.startsWith("custom_")) {
                    Theme.customSlipmats = (Theme.customSlipmats || []).filter(function(x) { return x && x.id !== snap.id; });
                } else if (snap.id) {
                    const h = (Theme.hiddenSlipmatIds || []).slice();
                    if (h.indexOf(snap.id) < 0) h.push(snap.id);
                    Theme.hiddenSlipmatIds = h;
                }
                saveSlipmatState();

                if (remIdx >= 0) {
                    slipmatListModel.remove(remIdx);
                }
                slipmatCount = slipmatListModel.count;

                if (snap.id && snap.id.startsWith("custom_")) {
                    Qt.callLater(function() {
                        Mixxx.MobileLibrary.deleteCustomSlipmatFile(snap.url);
                    });
                }
            });
        }

        function restoreDefaultSlipmats() {
            Theme.hiddenSlipmatIds = [];
            modelRev++;
            saveSlipmatState();
            refreshSlipmatModel();
        }

        background: Rectangle {
            color: "#14171f"
            border.color: "#38BDF8"
            border.width: 1
            radius: 10
        }

        Item {
            width: parent.width
            implicitHeight: slipmatMainCol.implicitHeight

            ColumnLayout {
                id: slipmatMainCol
                width: parent.width
                spacing: 8

                // SINGLE COMPACT TOP ROW
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: qsTr("Slipmats")
                        color: "#7DD3FC"
                        font.bold: true
                        font.pixelSize: 13
                    }

                    Rectangle {
                        Layout.preferredHeight: 20
                        Layout.preferredWidth: countLbl.implicitWidth + 10
                        radius: 6
                        color: "#0C1017"
                        border.color: "#2A3342"
                        Text {
                            id: countLbl
                            anchors.centerIn: parent
                            text: String(slipmatPopup.slipmatCount)
                            color: "#94A3B8"
                            font.pixelSize: 10
                            font.bold: true
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 16
                        color: "#2A3342"
                    }

                    Repeater {
                        model: [
                            { label: qsTr("Ambos"), val: 0 },
                            { label: qsTr("D1"), val: 1 },
                            { label: qsTr("D2"), val: 2 }
                        ]
                        Rectangle {
                            required property var modelData
                            readonly property bool sel: slipmatPopup.targetDeck === modelData.val
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: modelData.val === 0 ? 54 : 36
                            radius: 6
                            color: sel ? "#0E7490" : "#1E2430"
                            border.color: sel ? "#38BDF8" : "#334155"
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: sel ? "#FFFFFF" : "#CBD5E1"
                                font.pixelSize: 10
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: slipmatPopup.targetDeck = modelData.val
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Restore hidden built-ins (SVG icon only, visible when any built-in was removed)
                    Rectangle {
                        visible: (Theme.hiddenSlipmatIds || []).length > 0
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 28
                        radius: 6
                        color: "#1E2430"
                        border.color: "#334155"
                        border.width: 1
                        Image {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            source: Qt.resolvedUrl("images/icons/tabler/rotate-ccw.svg")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: slipmatPopup.restoreDefaultSlipmats()
                        }
                    }

                    // Upload custom image button (SVG icon ONLY — NO words!)
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 28
                        radius: 6
                        color: "#0E7490"
                        border.color: "#38BDF8"
                        border.width: 1
                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: Qt.resolvedUrl("images/icons/tabler/image-plus.svg")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (Qt.platform.os === "android") {
                                    slipmatGalleryPopup.openPicker();
                                } else {
                                    slipmatFileDialog.open();
                                }
                            }
                        }
                    }

                    // Camera capture button (Android native camera intent)
                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: 56
                        visible: Qt.platform.os === "android"
                        radius: 6
                        color: "#1E293B"
                        border.color: "#38BDF8"
                        border.width: 1
                        Text {
                            anchors.centerIn: parent
                            text: qsTr("Cámara")
                            color: "#E0F7FF"
                            font.bold: true
                            font.pixelSize: 9
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Mixxx.MobileApp.captureSlipmatFromCamera()
                        }
                    }

                    Timer {
                        interval: 450
                        repeat: true
                        running: slipmatPopup.visible && Qt.platform.os === "android"
                        onTriggered: {
                            const urlStr = Mixxx.MobileApp.takePendingSlipmatPath();
                            if (urlStr && urlStr.length > 0) {
                                slipmatCropPopup.openForUrl(urlStr);
                            }
                        }
                    }

                    // Close button (SVG icon only)
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 28
                        radius: 6
                        color: "#1d222d"
                        border.color: "#323A49"
                        border.width: 1
                        Image {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            source: Qt.resolvedUrl("images/icons/tabler/x.svg")
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: slipmatPopup.close()
                        }
                    }
                }

                // 2-ROW HORIZONTAL SCROLL GRID (6 cols visible on 2392x1080)
                GridView {
                    id: slipmatGridView
                    Layout.fillWidth: true
                    Layout.preferredHeight: 204
                    clip: true
                    flow: GridView.FlowTopToBottom
                    cellWidth: Math.max(106, Math.floor(width / 6))
                    cellHeight: 102
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.horizontal: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        height: 4
                    }
                    model: slipmatListModel
                    Component.onCompleted: slipmatPopup.refreshSlipmatModel()

                    delegate: Item {
                        width: slipmatGridView.cellWidth
                        height: slipmatGridView.cellHeight

                        readonly property string itemId: model.slipId || ""
                        readonly property string itemName: model.name || ""
                        readonly property string itemUrl: model.url || ""
                        readonly property bool isActive: slipmatPopup.currentTargetUrl() === itemUrl
                        readonly property bool isDefault: slipmatPopup.currentDefaultUrl() === itemUrl

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: 8
                            color: isActive ? "#0F2B3A" : "#0C1017"
                            border.color: isActive ? "#38BDF8" : "#2A3342"
                            border.width: isActive ? 2 : 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 5
                                spacing: 3

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 64
                                    Layout.preferredHeight: 64

                                    Image {
                                        id: slipThumbSrc
                                        anchors.fill: parent
                                        visible: false
                                        source: slipmatPopup.resolveSlipmatSource(itemUrl)
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                    }

                                    Rectangle {
                                        id: slipThumbMask
                                        anchors.fill: parent
                                        radius: width / 2
                                        visible: false
                                    }

                                    OpacityMask {
                                        anchors.fill: parent
                                        source: slipThumbSrc
                                        maskSource: slipThumbMask
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: itemName
                                    color: isActive ? "#E0F7FF" : "#CBD5E1"
                                    font.pixelSize: 9
                                    font.bold: isActive
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: slipmatPopup.applySlipmatUrl(itemUrl)
                            }

                            // Top-left: SVG Star button (set as default for Ambos/D1/D2)
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: 3
                                width: 19
                                height: 19
                                radius: 4
                                color: isDefault ? "#451A03" : "#14171F"
                                border.color: isDefault ? "#FBBF24" : "#334155"
                                border.width: 1
                                z: 3
                                Image {
                                    anchors.centerIn: parent
                                    width: 11
                                    height: 11
                                    source: Qt.resolvedUrl(isDefault ? "images/icons/tabler/star-filled.svg" : "images/icons/tabler/star.svg")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: slipmatPopup.setDefaultSlipmatUrl(itemUrl)
                                }
                            }

                            // Top-right: SVG Delete button (opens quick confirmation)
                            Rectangle {
                                visible: slipmatPopup.slipmatCount > 1
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 3
                                width: 19
                                height: 19
                                radius: 4
                                color: "#361A1D"
                                border.color: "#EF4444"
                                border.width: 1
                                z: 3
                                Image {
                                    anchors.centerIn: parent
                                    width: 10
                                    height: 10
                                    source: Qt.resolvedUrl("images/icons/tabler/x.svg")
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: slipmatPopup.requestRemoveSlipmat(itemId, itemName, itemUrl)
                                }
                            }
                        }
                    }
                }
            }

            // Quick Delete Confirmation Overlay
            Rectangle {
                visible: slipmatPopup.pendingDeleteItem !== null
                anchors.fill: parent
                radius: 8
                color: "#E60B0E14"
                z: 10

                MouseArea { anchors.fill: parent }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(290, parent.width - 24)
                    height: 104
                    radius: 10
                    color: "#14171F"
                    border.color: "#EF4444"
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Image {
                                Layout.preferredWidth: 36
                                Layout.preferredHeight: 36
                                source: slipmatPopup.pendingDeleteItem ? slipmatPopup.resolveSlipmatSource(slipmatPopup.pendingDeleteItem.url) : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    text: qsTr("¿Eliminar slipmat?")
                                    color: "#FCA5A5"
                                    font.bold: true
                                    font.pixelSize: 12
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: slipmatPopup.pendingDeleteItem ? slipmatPopup.pendingDeleteItem.name : ""
                                    color: "#CBD5E1"
                                    font.pixelSize: 10
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 78
                                Layout.preferredHeight: 28
                                radius: 6
                                color: "#1E2430"
                                border.color: "#334155"
                                Text {
                                    anchors.centerIn: parent
                                    text: qsTr("Cancelar")
                                    color: "#CBD5E1"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: slipmatPopup.pendingDeleteItem = null
                                }
                            }
                            Rectangle {
                                Layout.preferredWidth: 78
                                Layout.preferredHeight: 28
                                radius: 6
                                color: "#7F1D1D"
                                border.color: "#EF4444"
                                Text {
                                    anchors.centerIn: parent
                                    text: qsTr("Eliminar")
                                    color: "#FEE2E2"
                                    font.bold: true
                                    font.pixelSize: 10
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: slipmatPopup.confirmRemoveSlipmat()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: slipmatGalleryPopup
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(Math.round((Overlay.overlay ? Overlay.overlay.width : 800) * 0.94), 900)
        height: Math.min(Math.round((Overlay.overlay ? Overlay.overlay.height : 500) * 0.88), 460)
        padding: 10

        ListModel {
            id: deviceImagesModel
        }

        function openPicker() {
            deviceImagesModel.clear();
            try {
                const raw = Mixxx.MobileApp.listDeviceImagesJson(80);
                const arr = JSON.parse(raw || "[]");
                for (let i = 0; i < arr.length; ++i) {
                    if (arr[i] && arr[i].path) {
                        deviceImagesModel.append({
                            imgPath: String(arr[i].path),
                            imgName: String(arr[i].name || "")
                        });
                    }
                }
            } catch (e) {}
            open();
        }

        background: Rectangle {
            color: "#14171F"
            border.color: "#38BDF8"
            border.width: 1
            radius: 10
        }

        contentItem: ColumnLayout {
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    text: qsTr("Elegir foto del teléfono")
                    color: "#7DD3FC"
                    font.bold: true
                    font.pixelSize: 13
                    Layout.fillWidth: true
                }
                Rectangle {
                    Layout.preferredHeight: 28
                    Layout.preferredWidth: 108
                    radius: 6
                    color: "#1E293B"
                    border.color: "#38BDF8"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Más apps / Drive")
                        color: "#E0F7FF"
                        font.bold: true
                        font.pixelSize: 10
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            slipmatGalleryPopup.close();
                            Mixxx.MobileApp.pickSlipmatFromGallery();
                        }
                    }
                }
                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 28
                    radius: 6
                    color: "#1D222D"
                    border.color: "#323A49"
                    border.width: 1
                    Image {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        source: Qt.resolvedUrl("images/icons/tabler/x.svg")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: slipmatGalleryPopup.close()
                    }
                }
            }

            GridView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.max(92, Math.floor(width / 6))
                cellHeight: cellWidth
                model: deviceImagesModel
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Item {
                    width: GridView.view.cellWidth
                    height: GridView.view.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 6
                        color: "#0C1017"
                        border.color: "#2A3342"
                        border.width: 1
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 2
                            source: "file://" + (model.imgPath || "")
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize: Qt.size(160, 160)
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                const picked = model.imgPath || "";
                                slipmatGalleryPopup.close();
                                const urlStr = Mixxx.MobileApp.importLocalSlipmatNoCrop(picked);
                                if (urlStr && urlStr.length > 0) {
                                    slipmatCropPopup.openForUrl(urlStr);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: slipmatCropPopup
        property string sourceUrl: ""
        property real zoomFactor: 1.0
        property real panX: 0
        property real panY: 0
        property real rotDeg: 0
        modal: true
        focus: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(390, (Overlay.overlay ? Overlay.overlay.width : 600) - 24)
        padding: 12

        function openForUrl(urlStr) {
            sourceUrl = urlStr || "";
            zoomFactor = 1.0;
            panX = 0;
            panY = 0;
            rotDeg = 0;
            open();
        }

        function resetView() {
            zoomFactor = 1.0;
            panX = 0;
            panY = 0;
            rotDeg = 0;
        }

        background: Rectangle {
            color: "#14171F"
            border.color: "#38BDF8"
            border.width: 1
            radius: 10
        }

        contentItem: ColumnLayout {
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: qsTr("Encuadrar Slipmat (1:1)")
                    color: "#7DD3FC"
                    font.bold: true
                    font.pixelSize: 13
                    Layout.fillWidth: true
                }
                Text {
                    text: Math.round(slipmatCropPopup.zoomFactor * 100) + "%"
                    color: "#38BDF8"
                    font.bold: true
                    font.pixelSize: 11
                }
            }

            // Interactive 1:1 circular crop stage with real OpacityMask preview
            Item {
                id: cropStage
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 232
                Layout.preferredHeight: 232
                clip: true

                Rectangle {
                    anchors.fill: parent
                    color: "#090C12"
                    radius: 8
                }

                Item {
                    id: cropCaptureArea
                    anchors.fill: parent
                    visible: false

                    Rectangle {
                        anchors.fill: parent
                        color: "#090C12"
                    }

                    Image {
                        id: cropSrcImg
                        width: cropStage.width * slipmatCropPopup.zoomFactor
                        height: cropStage.height * slipmatCropPopup.zoomFactor
                        x: (cropStage.width - width) / 2 + slipmatCropPopup.panX
                        y: (cropStage.height - height) / 2 + slipmatCropPopup.panY
                        rotation: slipmatCropPopup.rotDeg
                        source: slipmatCropPopup.sourceUrl
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                }

                Rectangle {
                    id: cropPreviewMask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                }

                // Exact round slipmat preview (corners masked cleanly dark)
                OpacityMask {
                    anchors.fill: parent
                    source: cropCaptureArea
                    maskSource: cropPreviewMask
                }

                // Crisp cyan circle guide + center spindle dot
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.color: "#38BDF8"
                    border.width: 2
                    z: 3
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 12
                    height: 12
                    radius: 6
                    color: "#38BDF8"
                    opacity: 0.85
                    z: 3
                }

                PinchHandler {
                    id: cropPinch
                    target: null
                    property real startZoom: 1.0
                    onActiveChanged: if (active) startZoom = slipmatCropPopup.zoomFactor
                    onActiveScaleChanged: {
                        if (!active) return;
                        slipmatCropPopup.zoomFactor = Math.max(0.5, Math.min(4.0, startZoom * activeScale));
                    }
                }

                MouseArea {
                    id: cropDragMa
                    anchors.fill: parent
                    property real lastX: 0
                    property real lastY: 0
                    onPressed: mouse => {
                        lastX = mouse.x;
                        lastY = mouse.y;
                    }
                    onPositionChanged: mouse => {
                        const maxPan = cropStage.width * Math.max(0.5, slipmatCropPopup.zoomFactor * 0.55);
                        const nx = slipmatCropPopup.panX + (mouse.x - lastX);
                        const ny = slipmatCropPopup.panY + (mouse.y - lastY);
                        slipmatCropPopup.panX = Math.max(-maxPan, Math.min(maxPan, nx));
                        slipmatCropPopup.panY = Math.max(-maxPan, Math.min(maxPan, ny));
                        lastX = mouse.x;
                        lastY = mouse.y;
                    }
                }
            }

            // Clean custom cyan Zoom Slider (50% .. 400%)
            Slider {
                id: cropZoomSlider
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                from: 0.5
                to: 4.0
                stepSize: 0.05
                value: slipmatCropPopup.zoomFactor
                background: Rectangle {
                    x: cropZoomSlider.leftPadding
                    y: cropZoomSlider.topPadding + cropZoomSlider.availableHeight / 2 - height / 2
                    width: cropZoomSlider.availableWidth
                    height: 4
                    radius: 2
                    color: "#27303F"
                    Rectangle {
                        width: cropZoomSlider.visualPosition * parent.width
                        height: parent.height
                        color: "#38BDF8"
                        radius: 2
                    }
                }
                handle: Rectangle {
                    x: cropZoomSlider.leftPadding + cropZoomSlider.visualPosition * (cropZoomSlider.availableWidth - width)
                    y: cropZoomSlider.topPadding + cropZoomSlider.availableHeight / 2 - height / 2
                    width: 20
                    height: 20
                    radius: 10
                    color: cropZoomSlider.pressed ? "#7DD3FC" : "#0E7490"
                    border.color: "#38BDF8"
                    border.width: 2
                }
                onMoved: {
                    slipmatCropPopup.zoomFactor = value;
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // Rotate 90 deg button
                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 32
                    radius: 6
                    color: "#1E2430"
                    border.color: "#334155"
                    border.width: 1
                    Image {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        source: Qt.resolvedUrl("images/icons/tabler/rotate.svg")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: slipmatCropPopup.rotDeg = (slipmatCropPopup.rotDeg + 90) % 360
                    }
                }

                // Reset view button
                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 32
                    radius: 6
                    color: "#1E2430"
                    border.color: "#334155"
                    border.width: 1
                    Image {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        source: Qt.resolvedUrl("images/icons/tabler/rotate-ccw.svg")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: slipmatCropPopup.resetView()
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredWidth: 82
                    Layout.preferredHeight: 32
                    radius: 6
                    color: "#1E2430"
                    border.color: "#334155"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Cancelar")
                        color: "#CBD5E1"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            const oldUrl = slipmatCropPopup.sourceUrl;
                            slipmatCropPopup.close();
                            if (oldUrl && oldUrl.length > 0) {
                                Mixxx.MobileLibrary.deleteCustomSlipmatFile(oldUrl);
                            }
                        }
                    }
                }
                Rectangle {
                    Layout.preferredWidth: 82
                    Layout.preferredHeight: 32
                    radius: 6
                    color: "#0E7490"
                    border.color: "#38BDF8"
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Usar")
                        color: "#FFFFFF"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            const origUrl = slipmatCropPopup.sourceUrl;
                            const panXNorm = cropStage.width > 0 ? (slipmatCropPopup.panX / cropStage.width) : 0;
                            const panYNorm = cropStage.height > 0 ? (slipmatCropPopup.panY / cropStage.height) : 0;
                            let finalUrl = Mixxx.MobileApp.saveCroppedSlipmat(
                                    origUrl,
                                    slipmatCropPopup.zoomFactor,
                                    panXNorm,
                                    panYNorm,
                                    slipmatCropPopup.rotDeg);
                            if (!finalUrl || finalUrl.length === 0) {
                                finalUrl = origUrl;
                            }
                            slipmatCropPopup.close();
                            if (finalUrl && finalUrl.length > 0) {
                                const list = (Theme.customSlipmats || []).slice();
                                const newId = "custom_" + Date.now();
                                const name = qsTr("Slipmat #%1").arg(list.length + 1);
                                list.push({ id: newId, name: name, url: finalUrl });
                                Theme.customSlipmats = list;
                                slipmatPopup.applySlipmatUrl(finalUrl);
                                slipmatPopup.appendSlipmatItem(newId, name, finalUrl);
                                if (origUrl && origUrl !== finalUrl) {
                                    Qt.callLater(function() {
                                        Mixxx.MobileLibrary.deleteCustomSlipmatFile(origUrl);
                                    });
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
