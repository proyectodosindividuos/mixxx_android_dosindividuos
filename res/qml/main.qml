import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls
import QtQuick.Window 2.12
import "Theme"

ApplicationWindow {
    id: root

    readonly property bool isMobile: Qt.platform.os === "android" || Qt.platform.os === "ios"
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
    height: isMobile ? Screen.height : designHeight
    menuBar: content.item ? content.item.menuBar : null
    minimumHeight: isMobile ? 0 : 300
    minimumWidth: isMobile ? 0 : 680
    visible: true
    width: isMobile ? Screen.width : designWidth

    function updateVisibility() {
        if (!Mixxx.Core.ready) {
            return;
        }
        root.visibility = Mixxx.Config.configStartInFullscreenKey || isMobile
                ? Window.FullScreen
                : Window.Windowed;
    }

    Connections {
        target: Mixxx.Core
        function onReadyChanged() {
            root.updateVisibility();
        }
    }

    Component.onCompleted: root.updateVisibility()

    Loader {
        id: content

        x: 0
        y: 0
        width: root.width / root.uiScale
        height: root.height / root.uiScale
        transform: Scale {
            origin.x: 0
            origin.y: 0
            xScale: root.uiScale
            yScale: root.uiScale
        }

        active: Mixxx.Core.ready
        asynchronous: true
        onStatusChanged: {
            if (status === Loader.Error) {
                console.error("Failed to load the Mixxx main window")
                Qt.quit()
            }
        }
        sourceComponent: Component {
            MainWindow {
                applicationWindow: root
            }
        }
    }
    Rectangle {
        id: splash
        visible: opacity > 0
        color: "#0a0d14"
        anchors.fill: parent

        property bool ready: false

        Component.onCompleted: {
            ready = true
        }

        // Brillo radial sutil azul/cyan detrás del logo
        Rectangle {
            anchors.centerIn: logo
            width: Math.min(parent.width * 0.65, 420)
            height: width * 0.55
            radius: width / 2
            opacity: logo.opacity * 0.22
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#00e5ff" }
                GradientStop { position: 0.6; color: "#1d4ed8" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        states: [
            State {
                when: splash.ready && content.status != Loader.Ready

                PropertyChanges {
                    logo.opacity: 1
                }
            },
            State {
                when: content.status == Loader.Ready && content.active

                PropertyChanges {
                    splash.opacity: 0
                }
            }
        ]
        Image {
            id: logo
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.62, 420)
            height: width * (226.21 / 603.06)
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: "qrc:/images/branding/splash_logo_dosindividuos.svg"
            opacity: 0

            Behavior on opacity {
                NumberAnimation { duration: 450; easing.type: Easing.InOutQuad }
            }
        }

        Text {
            id: versionText
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 14
            anchors.bottomMargin: 10
            font.pixelSize: 11
            font.bold: true
            color: "#64748b"
            opacity: logo.opacity
            text: Qt.application.version && Qt.application.version.length > 0 ? ("v" + Qt.application.version) : ""
        }

        Behavior on opacity {
            NumberAnimation { duration: 400; easing.type: Easing.InOutQuad }
        }
    }
}
