import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "Theme"

// CueSeqPanel: Lightweight Cue & Censor Sequence Recorder ("CueSeq").
// Opens as a floating drawer from the TopBar "SEQ" button (0 px stolen from decks).
Rectangle {
    id: root

    property int targetDeck: 1
    readonly property string group: "[Channel" + targetDeck + "]"
    readonly property var player: Mixxx.PlayerManager.getPlayer(group)
    readonly property string trackKey: (player && player.currentTrack) ? (player.currentTrack.location || player.currentTrack.title || "") : ""

    property bool armed: false
    property bool recording: false
    property bool playing: false
    property bool seqEnabled: false
    property bool loopEnabled: false

    // Active working sequence: array of { pos: normalized 0..1, cue: 1..8 | "censor" }
    property var workingEvents: []
    property int playbackIdx: 0
    property double startPos: -1.0

    // Saved slots per track (in-memory session map: trackKey -> [slot0..slot3])
    property var slotsByTrack: ({})
    property int activeSlotIdx: -1

    signal closeRequested()

    color: "#12161f"
    border.color: root.recording ? "#EF4444" : (root.armed ? "#F59E0B" : "#323946")
    border.width: root.recording || root.armed ? 2 : 1
    radius: 8
    height: 118
    z: 40

    function currentSlots() {
        const key = root.trackKey;
        if (!key) return [];
        return root.slotsByTrack[key] || [];
    }

    function saveToFirstEmptySlot() {
        if (!root.trackKey || root.workingEvents.length === 0) return;
        const copyMap = Object.assign({}, root.slotsByTrack);
        const list = (copyMap[root.trackKey] || []).slice();
        const dur = durationProxy.value > 0 ? durationProxy.value : 0;
        const sec = root.startPos >= 0 ? Math.floor(root.startPos * dur) : 0;
        const mm = Math.floor(sec / 60);
        const ss = String(sec % 60).padStart(2, "0");
        const entry = {
            name: "Seq " + (list.length + 1),
            time: mm + ":" + ss,
            startPos: root.startPos,
            events: root.workingEvents.slice()
        };
        if (list.length < 4) {
            list.push(entry);
            root.activeSlotIdx = list.length - 1;
        } else {
            list[0] = entry;
            root.activeSlotIdx = 0;
        }
        copyMap[root.trackKey] = list;
        root.slotsByTrack = copyMap;
        root.recording = false;
        root.armed = false;
    }

    function loadSlot(idx) {
        const list = currentSlots();
        if (idx < 0 || idx >= list.length) return;
        const slot = list[idx];
        root.workingEvents = slot.events.slice();
        root.startPos = slot.startPos;
        root.activeSlotIdx = idx;
        root.playbackIdx = 0;
        root.playing = true;
        if (slot.startPos >= 0) {
            playPosProxy.value = slot.startPos;
        }
    }

    function deleteSlot(idx) {
        if (!root.trackKey) return;
        const copyMap = Object.assign({}, root.slotsByTrack);
        const list = (copyMap[root.trackKey] || []).slice();
        if (idx < 0 || idx >= list.length) return;
        list.splice(idx, 1);
        copyMap[root.trackKey] = list;
        root.slotsByTrack = copyMap;
        if (root.activeSlotIdx === idx) root.activeSlotIdx = -1;
    }

    function recordEvent(kind) {
        if (!root.armed && !root.recording) return;
        if (root.armed && !root.recording) {
            root.armed = false;
            root.recording = true;
            root.workingEvents = [];
            root.startPos = playPosProxy.value;
        }
        const ev = root.workingEvents.slice();
        ev.push({ pos: playPosProxy.value, cue: kind });
        root.workingEvents = ev;
    }

    function triggerEvent(ev) {
        if (!ev) return;
        if (ev.cue === "censor") {
            reverseRollProxy.value = 1;
            censorReleaseTimer.restart();
        } else if (ev.cue >= 1 && ev.cue <= 8) {
            playPosProxy.value = ev.pos;
        }
    }

    Timer {
        id: censorReleaseTimer
        interval: 260
        repeat: false
        onTriggered: reverseRollProxy.value = 0
    }

    Mixxx.ControlProxy { id: playPosProxy; group: root.group; key: "playposition"; updateInterval: 33 }
    Mixxx.ControlProxy { id: durationProxy; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: playProxy; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: reverseRollProxy; group: root.group; key: "reverseroll" }

    // Playback engine watching deck playposition
    Connections {
        target: playPosProxy
        function onValueChanged() {
            if (playProxy.value <= 0) return;
            const cur = playPosProxy.value;
            if (!root.playing && root.seqEnabled && root.startPos >= 0 && root.workingEvents.length > 0) {
                if (Math.abs(cur - root.startPos) < 0.004) {
                    root.playbackIdx = 0;
                    root.playing = true;
                }
            }
            if (root.playing && root.workingEvents.length > 0) {
                if (root.playbackIdx < root.workingEvents.length) {
                    const ev = root.workingEvents[root.playbackIdx];
                    if (cur >= ev.pos) {
                        root.triggerEvent(ev);
                        root.playbackIdx++;
                    }
                } else if (root.loopEnabled && root.startPos >= 0) {
                    root.playbackIdx = 0;
                    playPosProxy.value = root.startPos;
                } else {
                    root.playing = false;
                    root.playbackIdx = 0;
                }
            }
        }
    }

    // Observe Hotcues 1..8 while armed/recording
    Repeater {
        model: 8
        Item {
            required property int index
            Mixxx.ControlProxy {
                group: root.group
                key: "hotcue_" + (index + 1) + "_activate"
                onValueChanged: {
                    if (value > 0 && (root.armed || root.recording)) {
                        root.recordEvent(index + 1);
                    }
                }
            }
        }
    }

    // Blinking animation when armed/recording
    SequentialAnimation on border.color {
        running: root.armed && !root.recording
        loops: Animation.Infinite
        ColorAnimation { to: "#EF4444"; duration: 350 }
        ColorAnimation { to: "#7F1D1D"; duration: 350 }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 6

        // Top controls row
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "CueSeq"
                color: "#7DD3FC"
                font.bold: true
                font.pixelSize: 12
            }

            // Deck selector D1 / D2
            RowLayout {
                spacing: 3
                Repeater {
                    model: [1, 2]
                    Rectangle {
                        required property int modelData
                        width: 30; height: 26; radius: 6
                        color: root.targetDeck === modelData ? "#123857" : "#1C212C"
                        border.color: root.targetDeck === modelData ? "#38BDF8" : "#323A49"
                        Text { anchors.centerIn: parent; text: "D" + modelData; color: "#E0F7FF"; font.bold: true; font.pixelSize: 10 }
                        MouseArea { anchors.fill: parent; onClicked: root.targetDeck = modelData }
                    }
                }
            }

            // ● Record / Arm
            Rectangle {
                width: 44; height: 26; radius: 6
                color: root.recording ? "#DC2626" : (root.armed ? "#7F1D1D" : "#1E2430")
                border.color: (root.recording || root.armed) ? "#FCA5A5" : "#475569"
                Text { anchors.centerIn: parent; text: "●"; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.recording) {
                            root.recording = false;
                        } else if (root.armed) {
                            root.armed = false;
                        } else {
                            root.playing = false;
                            root.armed = true;
                        }
                    }
                }
            }

            // ▶ Play
            Rectangle {
                width: 40; height: 26; radius: 6
                color: root.playing ? "#065F46" : "#1E2430"
                border.color: root.playing ? "#34D399" : "#475569"
                Text { anchors.centerIn: parent; text: "▶"; color: root.playing ? "#A7F3D0" : "#E2E8F0"; font.pixelSize: 11; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.recording) {
                            root.recording = false;
                        }
                        if (root.workingEvents.length > 0) {
                            root.playbackIdx = 0;
                            root.playing = true;
                            if (root.startPos >= 0) playPosProxy.value = root.startPos;
                        }
                    }
                }
            }

            // ON/OFF auto-trigger
            Rectangle {
                width: 44; height: 26; radius: 6
                color: root.seqEnabled ? "#123857" : "#1E2430"
                border.color: root.seqEnabled ? "#38BDF8" : "#475569"
                Text { anchors.centerIn: parent; text: "ON"; color: root.seqEnabled ? "#7DD3FC" : "#94A3B8"; font.pixelSize: 10; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.recording || root.armed) {
                            root.recording = false;
                            root.armed = false;
                        } else {
                            root.seqEnabled = !root.seqEnabled;
                        }
                    }
                }
            }

            // Loop toggle
            Rectangle {
                width: 48; height: 26; radius: 6
                color: root.loopEnabled ? "#0F3D3E" : "#1E2430"
                border.color: root.loopEnabled ? "#2DD4BF" : "#475569"
                Text { anchors.centerIn: parent; text: "LOOP"; color: root.loopEnabled ? "#99F6E4" : "#94A3B8"; font.pixelSize: 9; font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: root.loopEnabled = !root.loopEnabled }
            }

            // Guardar
            Rectangle {
                width: 62; height: 26; radius: 6
                color: root.workingEvents.length > 0 ? "#1D4ED8" : "#1E2430"
                border.color: root.workingEvents.length > 0 ? "#60A5FA" : "#334155"
                Text { anchors.centerIn: parent; text: qsTr("Guardar"); color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: root.saveToFirstEmptySlot() }
            }

            // CENSOR (reverseroll hold)
            Rectangle {
                width: 66; height: 26; radius: 6
                color: censorMa.pressed ? "#B45309" : "#271F14"
                border.color: censorMa.pressed ? "#FBBF24" : "#92400E"
                Text { anchors.centerIn: parent; text: "CENSOR"; color: "#FDE68A"; font.pixelSize: 9; font.bold: true }
                MouseArea {
                    id: censorMa
                    anchors.fill: parent
                    onPressed: {
                        reverseRollProxy.value = 1;
                        if (root.armed || root.recording) root.recordEvent("censor");
                    }
                    onReleased: reverseRollProxy.value = 0
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.workingEvents.length + " ev"
                color: "#94A3B8"
                font.pixelSize: 10
                font.family: "monospace"
            }

            Rectangle {
                width: 28; height: 26; radius: 6
                color: "#1E2430"
                border.color: "#475569"
                Text { anchors.centerIn: parent; text: "✕"; color: "#CBD5E1"; font.pixelSize: 11; font.bold: true }
                MouseArea { anchors.fill: parent; onClicked: root.closeRequested() }
            }
        }

        // 4 saved slots row for active track
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    readonly property var slots: root.currentSlots()
                    readonly property bool hasSlot: index < slots.length
                    readonly property var slotData: hasSlot ? slots[index] : null

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 6
                    color: (root.activeSlotIdx === index && hasSlot) ? "#0F2B3A" : "#0B0F17"
                    border.color: (root.activeSlotIdx === index && hasSlot) ? "#38BDF8" : "#263040"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4

                        Text {
                            Layout.fillWidth: true
                            text: hasSlot ? (slotData.name + "  (" + slotData.time + ")") : ("Ranura " + (index + 1) + " vacía")
                            color: hasSlot ? "#E2E8F0" : "#475569"
                            font.pixelSize: 10
                            font.bold: hasSlot
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: hasSlot
                            width: 20; height: 20; radius: 4
                            color: "#361A1D"
                            Text { anchors.centerIn: parent; text: "×"; color: "#FCA5A5"; font.pixelSize: 11; font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: root.deleteSlot(index) }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.rightMargin: hasSlot ? 24 : 0
                        enabled: hasSlot
                        onClicked: root.loadSlot(index)
                    }
                }
            }
        }
    }
}
