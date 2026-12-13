import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Layouts

// Pioneer CDJ-3000 / Rekordbox style 2-row 4-beat Phase Meter
Rectangle {
    id: root

    required property string group
    property string masterGroup: {
        if (root.group === "[Channel1]" && Mixxx.DualDeck.isMaster && Mixxx.DualDeck.connectedSlavesCount > 0) {
            return "[Channel" + Mixxx.DualDeck.primarySlaveDeck + "]";
        }
        return root.group === "[Channel1]" ? "[Channel2]" : "[Channel1]";
    }
    property bool linkSlave: Mixxx.DualDeck.isSlave && Mixxx.DualDeck.connected
    property color masterColor: "#ff9100"
    property color deckColor: "#00e5ff"

    Mixxx.ControlProxy { id: localBeatDist; group: root.group; key: "beat_distance"; updateInterval: 16 }
    Mixxx.ControlProxy { id: masterBeatDist; group: root.masterGroup; key: "beat_distance"; updateInterval: 16 }
    Mixxx.ControlProxy { id: localPlay; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: masterPlay; group: root.masterGroup; key: "play" }

    readonly property real mDist: root.linkSlave ? Mixxx.DualDeck.masterBeatDistance : masterBeatDist.value
    readonly property real lDist: root.linkSlave ? Mixxx.DualDeck.slaveBeatDistance : localBeatDist.value
    readonly property real phaseDiff: {
        const d = Math.abs(mDist - lDist);
        return Math.min(d, 1.0 - d);
    }
    readonly property bool inPhase: (root.linkSlave ? (Mixxx.DualDeck.masterPlaying && Mixxx.DualDeck.slavePlaying) : (masterPlay.value > 0 && localPlay.value > 0)) && phaseDiff < 0.08

    height: 22
    radius: 3
    color: "#090c12"
    border.color: root.inPhase ? "#00e676" : "#1e2636"
    border.width: 1

    RowLayout {
        anchors.fill: parent
        anchors.margins: 3
        spacing: 6

        Text {
            text: root.inPhase ? "PHASE ✓" : "PHASE"
            color: root.inPhase ? "#69f0ae" : "#64748b"
            font.bold: true
            font.pixelSize: 8
            Layout.preferredWidth: 42
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Top Row: Master Phase (4 beat blocks + sliding cursor)
            Row {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 6
                spacing: 2

                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: (parent.width - 6) / 4
                        height: 6
                        radius: 1
                        color: "#1a2232"
                        border.color: "#2a3448"
                        border.width: 1
                    }
                }
            }
            Rectangle {
                x: Math.max(0, Math.min(parent.width - width, root.mDist * parent.width - width / 2))
                y: 0
                width: 4
                height: 7
                radius: 1
                color: root.masterColor
            }

            // Bottom Row: Current Deck Phase (4 beat blocks + sliding cursor)
            Row {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 6
                spacing: 2

                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: (parent.width - 6) / 4
                        height: 6
                        radius: 1
                        color: "#1a2232"
                        border.color: "#2a3448"
                        border.width: 1
                    }
                }
            }
            Rectangle {
                x: Math.max(0, Math.min(parent.width - width, root.lDist * parent.width - width / 2))
                y: parent.height - 7
                width: 4
                height: 7
                radius: 1
                color: root.inPhase ? "#00e676" : root.deckColor
            }
        }
    }
}
