import "." as Skin
import Mixxx 1.0 as Mixxx
import Qt5Compat.GraphicalEffects
import QtQuick 2.12
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window 2.12
import "Theme"

ApplicationWindow {
    id: root

    readonly property bool isMobile: Qt.platform.os === "android" || Qt.platform.os === "ios"
    // The main window of the skin, for the settings that depend on it
    readonly property var skinItem: content.item
    readonly property int designWidth: 1792
    readonly property int designHeight: 1008
    readonly property real uiScale: {
        if (!isMobile) {
            return 1.0;
        }
        const manual = Mixxx.MobileApp.uiScaleMode;
        if (manual > 0.4) {
            return manual;
        }
        if (root.width > 0 && root.height > 0 && (root.width < 840 || root.height < 390)) {
            return Math.max(0.62, Math.min(root.width / 840.0, root.height / 390.0));
        }
        return 1.0;
    }

    color: Theme.backgroundColor
    flags: isMobile ? (Qt.Window | Qt.ExpandedClientAreaHint) : Qt.Window
    topPadding: 0
    bottomPadding: 0
    leftPadding: 0
    rightPadding: 0
    readonly property real safeLeft: isMobile ? (SafeArea.margins.left / uiScale) : 0
    readonly property real safeRight: isMobile ? (SafeArea.margins.right / uiScale) : 0
    readonly property real safeTop: isMobile ? (SafeArea.margins.top / uiScale) : 0
    height: isMobile ? Screen.height : designHeight
    menuBar: content.item ? content.item.menuBar : null
    minimumHeight: isMobile ? 0 : 300
    minimumWidth: isMobile ? 0 : 680
    visible: true
    width: isMobile ? Screen.width : designWidth

    // Back (also swiping in from the edge of the screen) closes the window
    // when nothing on it takes the key, which quits Mixxx in the middle of a
    // set: on mobile it asks first.
    property bool quitConfirmed: false

    onClosing: close => {
        if (root.isMobile && !root.quitConfirmed) {
            close.accepted = false;
            quitPopup.open();
        }
    }

    function quit() {
        root.quitConfirmed = true;
        Qt.quit();
    }

    function updateVisibility() {
        if (!Mixxx.Core.ready) {
            return;
        }
        root.visibility = Mixxx.Config.configStartInFullscreenKey || isMobile
                ? Window.FullScreen
                : Window.Windowed;
    }

    function openQuickLoad(group) {
        if (content.item && typeof content.item.openQuickLoad === "function") {
            content.item.openQuickLoad(group);
        }
    }

    function openAudioSettings() {
        if (content.item && typeof content.item.openAudioSettings === "function") {
            content.item.openAudioSettings();
        }
    }

    // The main window of the selected skin: "Classic" is MainWindow.qml
    // next to this file, the others are in Skins/<name>/MainWindow.qml
    function skinSource(skin) {
        if (skin === "Classic" || Mixxx.MobileApp.skinsIn(Qt.resolvedUrl("Skins/")).indexOf(skin) < 0) {
            return Qt.resolvedUrl("MainWindow.qml");
        }
        return Qt.resolvedUrl("Skins/" + skin + "/MainWindow.qml");
    }
    // The values of the Theme singleton before any skin changed them
    property var themeDefaults: null

    // A skin can change the shared colors (Theme) through a skinTheme
    // property of its main window, e.g. {"accentColor": "#1e5fb4"}. The
    // values of the previous skin are undone first.
    function applySkinTheme(skinTheme) {
        if (root.themeDefaults === null) {
            const defaults = {};
            for (const key in Theme) {
                if (key !== "objectName" && typeof Theme[key] !== "function") {
                    defaults[key] = Theme[key];
                }
            }
            root.themeDefaults = defaults;
        }
        for (const key in root.themeDefaults) {
            Theme[key] = root.themeDefaults[key];
        }
        const protectedKeys = {
            "darkGray": true,
            "darkGray2": true,
            "darkGray3": true,
            "darkGray4": true,
            "white": true,
            "textColor": true,
            "lightGray": true,
            "lightGray2": true,
            "lightGray3": true,
            "midGray": true,
            "midGray2": true,
            "midGray3": true
        };
        for (const key in (skinTheme || {})) {
            if (protectedKeys[key] || key.startsWith("library")) {
                continue;
            }
            if (key in root.themeDefaults) {
                Theme[key] = skinTheme[key];
            } else {
                console.warn("Unknown Theme property in the skin:", key);
            }
        }
    }
    function loadSkin() {
        if (!Mixxx.Core.ready) {
            return;
        }
        if (root.themeDefaults !== null) {
            root.applySkinTheme(null);
        }
        content.loadStarted = Date.now();
        content.setSource(root.skinSource(Mixxx.MobileApp.skin), {
            "applicationWindow": root
        });
    }

    Connections {
        target: Mixxx.Core
        function onReadyChanged() {
            root.updateVisibility();
            root.loadSkin();
        }
    }
    // Switched at once; the decks keep playing. The old skin is unloaded
    // first: both skins create the same [Skin] controls (e.g. SHIFT + LOAD of
    // a controller), which the new one can only create once the old one is
    // gone, and the Loader deletes the old one later.
    Connections {
        target: Mixxx.MobileApp
        function onSkinChanged() {
            content.source = "";
            skinSwitchTimer.restart();
        }
    }
    Timer {
        id: skinSwitchTimer

        interval: 150
        onTriggered: {
            gc();
            root.loadSkin();
        }
    }

    Component.onCompleted: {
        root.updateVisibility();
        root.loadSkin();
    }

    Item {
        id: viewport
        anchors.fill: parent

        Loader {
            id: content

            readonly property bool scaled: Math.abs(root.uiScale - 1.0) > 0.001
            x: 0
            y: 0
            width: scaled ? (viewport.width / root.uiScale) : viewport.width
            height: scaled ? (viewport.height / root.uiScale) : viewport.height
            transform: Scale {
                origin.x: 0
                origin.y: 0
                xScale: content.scaled ? root.uiScale : 1.0
                yScale: content.scaled ? root.uiScale : 1.0
            }

            active: Mixxx.Core.ready
            // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
            // Created at once behind the splash screen: asynchronously, the window
            // was only built in the time left between frames, and with the
            // waveforms already drawing that took over a minute on a tablet
            // (~9 s of work). The settings window is built afterwards in the
            // background (see Settings.qml).
            asynchronous: false
            property double loadStarted: 0
            // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
            onStatusChanged: {
                if (status === Loader.Ready) {
                    // [AI-GENERATED DISCLAIMER START: Autonomously generated by an AI agent]
                    console.info("Skin", Mixxx.MobileApp.skin, "loaded in", Date.now() - content.loadStarted, "ms");
                    // [AI-GENERATED DISCLAIMER END: Autonomously generated by an AI agent]
                    root.applySkinTheme(item.skinTheme);
                }
                if (status === Loader.Error) {
                    if (Mixxx.MobileApp.skin !== "Classic") {
                        // A broken skin must not lock the user out
                        console.error("Failed to load the skin", Mixxx.MobileApp.skin, "- using Classic");
                        Mixxx.MobileApp.skin = "Classic";
                        return;
                    }
                    console.error("Failed to load the Mixxx main window")
                    root.quit()
                }
            }
        }
    }
    // Updates found by the check at startup (see Mixxx.AppUpdate). Created
    // once the core is ready, like the rest of the UI that uses Mixxx.
    Loader {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        // Below the top bar of the skins, so that their buttons stay usable
        anchors.topMargin: 84
        z: 1000
        active: Mixxx.Core.ready
        sourceComponent: Column {
            spacing: 6

            Skin.AppUpdateBanner {
                anchors.horizontalCenter: parent.horizontalCenter
                onInstallRequested: updateInstallPopup.open()
            }

            Skin.UpstreamUpdateBanner {
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    Skin.AppUpdateInstallPopup {
        id: updateInstallPopup
    }

    Popup {
        id: quitPopup

        anchors.centerIn: Overlay.overlay
        width: Math.min(460, root.width - 40)
        modal: true
        dim: true
        padding: 18

        background: Rectangle {
            color: "#181b24"
            radius: 10
            border.color: "#ff5252"
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: qsTr("Quit Mixxx?")
                font.bold: true
                font.pixelSize: 15
                color: Theme.white
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("The music stops. The loaded tracks and the settings are saved.")
                font.pixelSize: 12
                color: "#b0bec5"
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 140
                    text: qsTr("Cancel")
                    onClicked: quitPopup.close()
                }

                Item {
                    Layout.fillWidth: true
                }

                Skin.Button {
                    Layout.preferredHeight: 44
                    Layout.preferredWidth: 140
                    activeColor: "#ff5252"
                    backgroundColor: "#4a1c1c"
                    normalColor: "#ff8a80"
                    font.bold: true
                    text: qsTr("QUIT")
                    onClicked: root.quit()
                }
            }
        }
    }

    Rectangle {
        id: splash
        anchors.fill: parent
        color: "#0a0a0c"
        z: 99999
        visible: opacity > 0

        property real progress: 0.0
        property bool fadingOut: false

        opacity: fadingOut ? 0.0 : 1.0
        Behavior on opacity {
            NumberAnimation { duration: 250; easing.type: Easing.InOutQuad }
        }

        Timer {
            id: loadProgressTimer
            interval: 35
            running: !splash.fadingOut && splash.visible
            repeat: true
            onTriggered: {
                var isReady = (content.status === Loader.Ready && content.item !== null);

                if (!isReady) {
                    if (splash.progress < 0.35) {
                        splash.progress = Math.min(0.35, splash.progress + 0.045);
                    } else if (splash.progress < 0.75) {
                        splash.progress = Math.min(0.75, splash.progress + 0.025);
                    } else if (splash.progress < 0.94) {
                        splash.progress = Math.min(0.94, splash.progress + 0.012);
                    }
                } else {
                    splash.progress = 1.0;
                    loadProgressTimer.stop();
                    dismissTimer.start();
                }
            }
        }

        Timer {
            id: dismissTimer
            interval: 100
            repeat: false
            onTriggered: {
                splash.fadingOut = true;
            }
        }

        ColumnLayout {
            id: splashContent
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 500)
            spacing: 22

            // Logo limpio centrado (MIXXX BY DOS INDIVIDUOS) sobre fondo oscuro
            Item {
                id: heroCard
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(parent.width * 0.86, 420)
                Layout.preferredHeight: Layout.preferredWidth * (226.21 / 603.06)
                opacity: 0

                property real slideOffset: 8
                transform: Translate { y: heroCard.slideOffset }

                ParallelAnimation {
                    running: true
                    NumberAnimation { target: heroCard; property: "opacity"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
                    NumberAnimation { target: heroCard; property: "slideOffset"; from: 8; to: 0; duration: 420; easing.type: Easing.OutCubic }
                }

                Image {
                    anchors.fill: parent
                    source: "qrc:/images/branding/splash_logo_dosindividuos.svg"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    antialiasing: true
                }
            }

            // Minimalist monochrome progress bar + aligned status label
            ColumnLayout {
                id: progressSection
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(280, parent.width)
                spacing: 8
                opacity: 0

                NumberAnimation {
                    target: progressSection
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 450
                    easing.type: Easing.OutCubic
                    running: true
                }

                Rectangle {
                    id: progressTrack
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    radius: 2
                    color: "#16181f"
                    border.color: "#282c36"
                    border.width: 1
                    clip: true

                    Rectangle {
                        id: progressFill
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: Math.max(4, parent.width * splash.progress)
                        radius: 2
                        color: "#ffffff"

                        Behavior on width {
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: splash.progress >= 1.0 ? qsTr("Ready to mix!") : (splash.progress > 0.7 ? qsTr("Optimizing DJ controls...") : (splash.progress > 0.35 ? qsTr("Loading library and decks...") : qsTr("Starting audio engine...")))
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: "#9aa0ac"
                }
            }
        }

        // Bottom-right signature + build version
        ColumnLayout {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 48
            anchors.bottomMargin: 24
            spacing: 2

            Text {
                Layout.alignment: Qt.AlignRight
                text: "by Dosindividuos"
                color: "#e6e9f0"
                font.pixelSize: 13
                font.bold: true
                font.letterSpacing: 0.6
            }

            Text {
                Layout.alignment: Qt.AlignRight
                text: "v" + Mixxx.MobileApp.packageVersion
                color: "#8c93a0"
                font.pixelSize: 11
                font.weight: Font.Medium
            }
        }
    }
}
