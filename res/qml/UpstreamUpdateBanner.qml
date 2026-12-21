import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Mixxx 1.0 as Mixxx
import "." as Skin

// Secondary informational banner shown at startup when upstream JaviLabarumDJ/mixxx-android
// publishes a newer release than our synced base (1.12.0). Never installs JaviLabarumDJ's APK.
Rectangle {
    id: root

    readonly property var update: Mixxx.AppUpdate
    property bool dismissed: false

    visible: !dismissed && update.upstreamUpdateAvailable && !update.upstreamSkipped
    width: Math.min(720, Window.width - 24)
    height: 44
    radius: 8
    color: "#e61f1a12"
    border.color: "#ffb300"
    border.width: 1

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 6
        spacing: 8

        Text {
            text: "🔔"
            font.pixelSize: 15
        }

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            maximumLineCount: 2
            font.pixelSize: 11
            color: "#ffe082"
            text: qsTr("JaviLabarumDJ lanzó v%1 (base actual: 1.12.0) — revisar para integrar").arg(root.update.upstreamVersion)
        }

        Skin.Button {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 80
            text: qsTr("Omitir")
            onClicked: {
                root.update.skipUpstream();
                root.dismissed = true;
            }
        }

        Skin.Button {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 118
            activeColor: "#ffb300"
            backgroundColor: "#3a2a08"
            normalColor: "#ffe082"
            font.bold: true
            text: qsTr("VER GITHUB")
            onClicked: Qt.openUrlExternally(root.update.upstreamReleaseUrl)
        }

        Skin.Button {
            Layout.preferredHeight: 32
            Layout.preferredWidth: 36
            text: "×"
            font.pixelSize: 18
            onClicked: root.dismissed = true
        }
    }
}
