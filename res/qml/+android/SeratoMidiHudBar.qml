import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    signal closeRequested

    property int controllerIndex: 0
    property string statusText: qsTr("Toca cualquier botón/fader/knob en pantalla para mapear")

    color: "#E80C111B"
    border.color: Mixxx.ControllerLearning.listening ? "#ffb300" : "#00e5ff"
    border.width: 1
    height: 34

    function ensureStarted() {
        const list = Mixxx.ControllerLearning.controllers || [];
        if (list.length === 0) {
            statusText = qsTr("Sin controlador MIDI conectado");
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

    Component.onCompleted: ensureStarted()
    Component.onDestruction: Mixxx.ControllerLearning.cancel()

    Connections {
        target: Mixxx.ControllerLearning

        function onListeningChanged() {
            if (Mixxx.ControllerLearning.listening) {
                root.statusText = qsTr("Mueve/pulsa en hardware -> %1").arg(Mixxx.ControllerLearning.uiListeningLabel);
            }
        }
        function onControlLearned(group, key, description) {
            root.statusText = qsTr("OK %1 -> %2").arg(key).arg(description);
        }
        function onControlNotLearned(group, key) {
            root.statusText = qsTr("Sin señal MIDI válida (%1)").arg(key);
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        spacing: 4

        // CONTROLLER SWITCHER
        Rectangle {
            Layout.preferredWidth: 112
            Layout.preferredHeight: 24
            radius: 3
            color: "#141923"
            border.color: "#283444"
            border.width: 1

            Text {
                anchors.centerIn: parent
                width: parent.width - 8
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                color: "#80deea"
                font.bold: true
                font.pixelSize: 9
                text: {
                    const list = Mixxx.ControllerLearning.controllers || [];
                    return list.length > 0 ? list[Math.min(root.controllerIndex, list.length - 1)] : qsTr("Sin MIDI");
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    const list = Mixxx.ControllerLearning.controllers || [];
                    if (list.length > 1) {
                        Mixxx.ControllerLearning.cancel();
                        root.controllerIndex = (root.controllerIndex + 1) % list.length;
                        Mixxx.ControllerLearning.start(root.controllerIndex);
                    }
                }
            }
        }

        // LIVE STATUS
        Text {
            Layout.fillWidth: true
            elide: Text.ElideRight
            color: Mixxx.ControllerLearning.listening ? "#ffe082" : "#e2e8f0"
            font.bold: true
            font.pixelSize: 9
            text: root.statusText
        }

        // BUTTON MODE CHIPS: AUTO | TRIG | TOGG
        Repeater {
            model: [
                { l: "AUTO", v: "auto" },
                { l: "TRIG", v: "momentary" },
                { l: "TOGG", v: "toggle" }
            ]

            Rectangle {
                required property var modelData
                readonly property bool sel: Mixxx.ControllerLearning.uiButtonMode === modelData.v
                Layout.preferredWidth: 36
                Layout.preferredHeight: 22
                radius: 3
                color: sel ? "#006999" : "#141923"
                border.color: sel ? "#00e5ff" : "#283444"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: modelData.l
                    color: sel ? "#ffffff" : "#94a3b8"
                    font.bold: true
                    font.pixelSize: 8
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Mixxx.ControllerLearning.uiButtonMode = modelData.v
                }
            }
        }

        // KNOB MODE CHIPS: REL | INV
        Rectangle {
            readonly property bool sel: Mixxx.ControllerLearning.uiKnobMode === "relative"
            Layout.preferredWidth: 32
            Layout.preferredHeight: 22
            radius: 3
            color: sel ? "#4a148c" : "#141923"
            border.color: sel ? "#e040fb" : "#283444"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "REL"
                color: sel ? "#ffffff" : "#94a3b8"
                font.bold: true
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: Mixxx.ControllerLearning.uiKnobMode = sel ? "normal" : "relative"
            }
        }

        Rectangle {
            readonly property bool sel: Mixxx.ControllerLearning.uiKnobMode === "invert"
            Layout.preferredWidth: 30
            Layout.preferredHeight: 22
            radius: 3
            color: sel ? "#4a148c" : "#141923"
            border.color: sel ? "#e040fb" : "#283444"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "INV"
                color: sel ? "#ffffff" : "#94a3b8"
                font.bold: true
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: Mixxx.ControllerLearning.uiKnobMode = sel ? "normal" : "invert"
            }
        }

        // RESTORE DEFAULT MAPPING
        Rectangle {
            Layout.preferredWidth: 64
            Layout.preferredHeight: 24
            radius: 3
            color: "#2b1d12"
            border.color: "#ff9100"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: qsTr("RESTAURAR")
                color: "#ffcc80"
                font.bold: true
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    Mixxx.ControllerLearning.resetToDefault();
                    root.statusText = qsTr("Mapa personalizado eliminado; selecciona preset en Controladoras.");
                }
            }
        }

        // SAVE
        Rectangle {
            Layout.preferredWidth: 58
            Layout.preferredHeight: 24
            radius: 3
            color: "#0d4a27"
            border.color: "#00e676"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: qsTr("GUARDAR")
                color: "#69f0ae"
                font.bold: true
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    const list = Mixxx.ControllerLearning.controllers || [];
                    if (list.length === 0) return;
                    const name = list[Math.min(root.controllerIndex, list.length - 1)] + " Serato";
                    const saved = Mixxx.ControllerLearning.save(name);
                    root.statusText = saved ? qsTr("Guardado: %1").arg(name) : qsTr("Sin cambios para guardar");
                    if (saved) root.closeRequested();
                }
            }
        }

        // EXIT
        Rectangle {
            Layout.preferredWidth: 42
            Layout.preferredHeight: 24
            radius: 3
            color: "#241518"
            border.color: "#ef5350"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "X"
                color: "#ff8a80"
                font.bold: true
                font.pixelSize: 9
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.closeRequested()
            }
        }
    }
}
