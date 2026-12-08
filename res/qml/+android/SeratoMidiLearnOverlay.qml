import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Controls 2.15
import QtQuick.Layouts

Rectangle {
    id: root

    signal closeRequested

    property int controllerIndex: 0
    property int targetDeck: 1
    property string waitingKey: ""
    property string waitingLabel: ""
    property string statusText: qsTr("Toca una función y luego mueve o pulsa el control en tu hardware MIDI")
    property var learnedMap: ({})

    color: "#E80A0D14"
    border.color: "#00e5ff"
    border.width: 1
    radius: 8

    function ensureStarted() {
        const list = Mixxx.ControllerLearning.controllers || [];
        if (list.length === 0) {
            statusText = qsTr("No hay ningún controlador MIDI conectado/abierto.");
            return false;
        }
        if (controllerIndex >= list.length) {
            controllerIndex = 0;
        }
        if (!Mixxx.ControllerLearning.active) {
            Mixxx.ControllerLearning.start(controllerIndex);
        }
        return true;
    }

    function learnFunction(group, key, label) {
        if (!ensureStarted()) {
            return;
        }
        waitingKey = group + "," + key;
        waitingLabel = label;
        statusText = qsTr("Esperando MIDI para: %1 (Deck %2)...").arg(label).arg(root.targetDeck);
        Mixxx.ControllerLearning.listen(group, key);
    }

    Component.onCompleted: ensureStarted()
    Component.onDestruction: Mixxx.ControllerLearning.cancel()

    Connections {
        target: Mixxx.ControllerLearning

        function onControlLearned(group, key, description) {
            const map = Object.assign({}, root.learnedMap);
            map[group + "," + key] = description;
            root.learnedMap = map;
            root.waitingKey = "";
            root.statusText = qsTr("Asignado %1 -> %2").arg(root.waitingLabel || key).arg(description);
        }

        function onControlNotLearned(group, key) {
            root.waitingKey = "";
            root.statusText = qsTr("No se detectó señal MIDI válida. Intenta de nuevo.");
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        // HEADER: CONTROLLER SELECTOR + DECK TARGET + SAVE / CLOSE
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "MIDI LEARN"
                color: "#00e5ff"
                font.bold: true
                font.pixelSize: 13
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: 4
                color: "#141923"
                border.color: "#283444"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 12
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    color: "#f8fafc"
                    font.bold: true
                    font.pixelSize: 10
                    text: {
                        const list = Mixxx.ControllerLearning.controllers || [];
                        return list.length > 0 ? list[Math.min(root.controllerIndex, list.length - 1)] : qsTr("Sin controlador MIDI");
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        const list = Mixxx.ControllerLearning.controllers || [];
                        if (list.length > 1) {
                            Mixxx.ControllerLearning.cancel();
                            root.controllerIndex = (root.controllerIndex + 1) % list.length;
                            root.learnedMap = ({});
                            Mixxx.ControllerLearning.start(root.controllerIndex);
                        }
                    }
                }
            }

            Repeater {
                model: [1, 2, 3, 4]

                Rectangle {
                    required property int modelData
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 28
                    radius: 4
                    color: root.targetDeck === modelData ? "#006999" : "#141923"
                    border.color: root.targetDeck === modelData ? "#00e5ff" : "#283444"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "D" + modelData
                        color: "#ffffff"
                        font.bold: true
                        font.pixelSize: 10
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.targetDeck = modelData
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 82
                Layout.preferredHeight: 28
                radius: 4
                color: "#0d4a27"
                border.color: "#00e676"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: qsTr("GUARDAR")
                    color: "#69f0ae"
                    font.bold: true
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        const list = Mixxx.ControllerLearning.controllers || [];
                        if (list.length === 0) return;
                        const name = list[Math.min(root.controllerIndex, list.length - 1)] + " Serato";
                        const saved = Mixxx.ControllerLearning.save(name);
                        root.statusText = saved ? qsTr("Guardado: %1").arg(name) : qsTr("Error al guardar mapa MIDI.");
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 64
                Layout.preferredHeight: 28
                radius: 4
                color: "#241518"
                border.color: "#ef5350"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: qsTr("CERRAR")
                    color: "#ff8a80"
                    font.bold: true
                    font.pixelSize: 10
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.closeRequested()
                }
            }
        }

        // STATUS PILL
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            radius: 4
            color: root.waitingKey.length > 0 ? "#2e2008" : "#111620"
            border.color: root.waitingKey.length > 0 ? "#ffb300" : "#283444"
            border.width: 1

            Text {
                anchors.centerIn: parent
                width: parent.width - 16
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                color: root.waitingKey.length > 0 ? "#ffe082" : "#cfd8dc"
                font.bold: true
                font.pixelSize: 10
                text: root.statusText
            }
        }

        // INTUITIVE SERATO-STYLE CONTROL GRID
        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 6
            columnSpacing: 4
            rowSpacing: 4

            Repeater {
                model: {
                    const ch = "[Channel" + root.targetDeck + "]";
                    const eq = "[EqualizerRack1_[Channel" + root.targetDeck + "]_Effect1]";
                    const qf = "[QuickEffectRack1_[Channel" + root.targetDeck + "]]";
                    return [
                        { g: ch, k: "play", l: "PLAY" },
                        { g: ch, k: "cue_default", l: "CUE" },
                        { g: ch, k: "sync_enabled", l: "SYNC" },
                        { g: ch, k: "rate", l: "PITCH" },
                        { g: ch, k: "jog", l: "JOG" },
                        { g: ch, k: "LoadSelectedTrack", l: "LOAD" },

                        { g: ch, k: "hotcue_1_activate", l: "PAD 1" },
                        { g: ch, k: "hotcue_2_activate", l: "PAD 2" },
                        { g: ch, k: "hotcue_3_activate", l: "PAD 3" },
                        { g: ch, k: "hotcue_4_activate", l: "PAD 4" },
                        { g: ch, k: "hotcue_5_activate", l: "PAD 5" },
                        { g: ch, k: "hotcue_6_activate", l: "PAD 6" },

                        { g: ch, k: "hotcue_7_activate", l: "PAD 7" },
                        { g: ch, k: "hotcue_8_activate", l: "PAD 8" },
                        { g: ch, k: "loop_in", l: "LOOP IN" },
                        { g: ch, k: "loop_out", l: "LOOP OUT" },
                        { g: ch, k: "reloop_toggle", l: "RELOOP" },
                        { g: ch, k: "beatloop_4_toggle", l: "LOOP 4" },

                        { g: ch, k: "beatjump_4_backward", l: "JUMP -4" },
                        { g: ch, k: "beatjump_4_forward", l: "JUMP +4" },
                        { g: ch, k: "volume", l: "VOLUME" },
                        { g: ch, k: "pregain", l: "TRIM" },
                        { g: ch, k: "pfl", l: "PFL CUE" },
                        { g: qf, k: "super1", l: "FILTER" },

                        { g: eq, k: "parameter3", l: "EQ HIGH" },
                        { g: eq, k: "parameter2", l: "EQ MID" },
                        { g: eq, k: "parameter1", l: "EQ LOW" },
                        { g: "[Master]", k: "crossfader", l: "XFADER" },
                        { g: "[Library]", k: "MoveVertical", l: "BROWSE" },
                        { g: "[Sampler1]", k: "cue_gotoandplay", l: "SAMPLE 1" }
                    ];
                }

                Rectangle {
                    required property var modelData
                    readonly property string mapKey: modelData.g + "," + modelData.k
                    readonly property bool isWaiting: root.waitingKey === mapKey
                    readonly property bool isLearned: !!root.learnedMap[mapKey]

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 4
                    color: isWaiting ? "#3a2705" : (isLearned ? "#0d3522" : "#141923")
                    border.color: isWaiting ? "#ffb300" : (isLearned ? "#00e676" : "#283444")
                    border.width: 1

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 6
                        spacing: 1

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.l
                            color: isWaiting ? "#ffe082" : (isLearned ? "#69f0ae" : "#f8fafc")
                            font.bold: true
                            font.pixelSize: 9
                        }
                        Text {
                            visible: isLearned
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: root.learnedMap[mapKey] || ""
                            color: "#a5d6a7"
                            font.pixelSize: 7
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.learnFunction(modelData.g, modelData.k, modelData.l)
                    }
                }
            }
        }
    }
}
