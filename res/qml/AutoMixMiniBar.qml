import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Layouts
import "Theme"

// Discreet single-row quick-control strip shown in DJ View while AutoMix is active.
// Never overlaps Decks, Jogwheels, Pads, or Mixer.
Rectangle {
    id: root

    signal openQueueRequested()

    readonly property bool active: Mixxx.MobileLibrary.autoDjEnabled
    readonly property int queueCount: Mixxx.MobileLibrary.autoDjQueueCount
    readonly property string nextTrack: Mixxx.MobileLibrary.autoDjNextTrackText

    visible: active
    implicitHeight: active ? 28 : 0
    height: active ? 28 : 0
    color: "#071410"
    border.color: "#1a5c44"
    border.width: 1
    clip: true

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        spacing: 6

        Rectangle {
            Layout.preferredHeight: 20
            Layout.preferredWidth: statusRow.implicitWidth + 12
            radius: 4
            color: "#11382a"
            border.color: "#22c55e"
            border.width: 1

            Row {
                id: statusRow
                anchors.centerIn: parent
                spacing: 5

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#22c55e"
                }
                Text {
                    text: qsTr("AUTOMIX")
                    color: "#86efac"
                    font.bold: true
                    font.pixelSize: 10
                }
            }
        }

        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            color: "#cbd5e1"
            font.pixelSize: 10
            text: root.nextTrack.length > 0
                    ? qsTr("Sig: %1  ·  %2 en cola").arg(root.nextTrack).arg(root.queueCount)
                    : qsTr("%1 pista(s) en cola").arg(root.queueCount)
        }

        Skin.Button {
            Layout.preferredHeight: 22
            Layout.preferredWidth: Math.max(88, implicitWidth + 10)
            activeColor: "#38bdf8"
            backgroundColor: "#0c2d42"
            normalColor: "#bae6fd"
            font.bold: true
            font.pixelSize: 9
            text: qsTr("MEZCLAR AHORA")
            onClicked: Mixxx.MobileLibrary.fadeAutoDjNow()
        }

        Skin.Button {
            Layout.preferredHeight: 22
            Layout.preferredWidth: Math.max(58, implicitWidth + 10)
            activeColor: "#e2e8f0"
            backgroundColor: "#1b2331"
            normalColor: "#e2e8f0"
            font.bold: true
            font.pixelSize: 9
            text: qsTr("SALTAR")
            onClicked: Mixxx.MobileLibrary.skipAutoDjNext()
        }

        Skin.Button {
            Layout.preferredHeight: 22
            Layout.preferredWidth: Math.max(66, implicitWidth + 10)
            activeColor: "#fbbf24"
            backgroundColor: "#242014"
            normalColor: "#fde68a"
            font.bold: true
            font.pixelSize: 9
            text: qsTr("COLA (%1)").arg(root.queueCount)
            onClicked: root.openQueueRequested()
        }

        Skin.Button {
            Layout.preferredHeight: 22
            Layout.preferredWidth: Math.max(52, implicitWidth + 10)
            activeColor: "#fb7185"
            backgroundColor: "#4c121b"
            normalColor: "#fecdd3"
            font.bold: true
            font.pixelSize: 9
            text: qsTr("STOP")
            onClicked: Mixxx.MobileLibrary.toggleAutoDj(false)
        }
    }
}
