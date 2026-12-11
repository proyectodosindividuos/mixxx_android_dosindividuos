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
        if (!Mixxx.ControllerLearning.active) {
            Mixxx.ControllerLearning.startAuto();
        }
        return true;
    }

    function autoModeShort() {
        if (!Mixxx.ControllerLearning.autoDetectedIsButton) {
            return Mixxx.ControllerLearning.autoDetectedKnobMode === "relative" ? "REL" : "ABS";
        }
        const bm = Mixxx.ControllerLearning.autoDetectedButtonMode;
        if (bm === "toggle") return "TOGG";
        if (bm === "trigger") return "TRIG";
        return "HOLD";
    }

    function applyButtonMode(mode) {
        if (Mixxx.ControllerLearning.listening || !Mixxx.ControllerLearning.selectedControlMapped) {
            Mixxx.ControllerLearning.uiButtonMode = mode;
            return;
        }
        const resolved = (mode === "auto") ? Mixxx.ControllerLearning.autoDetectedButtonMode : mode;
        Mixxx.ControllerLearning.updateSelectedModes(resolved, "");
        root.statusText = qsTr("✓ %1 -> modo %2").arg(Mixxx.ControllerLearning.selectedControlLabel).arg(resolved.toUpperCase());
    }

    function applyKnobMode(mode) {
        if (Mixxx.ControllerLearning.listening || !Mixxx.ControllerLearning.selectedControlMapped) {
            Mixxx.ControllerLearning.uiKnobMode = mode;
            return;
        }
        Mixxx.ControllerLearning.updateSelectedModes("", mode);
        root.statusText = qsTr("✓ %1 -> perilla %2").arg(Mixxx.ControllerLearning.selectedControlLabel).arg(mode.toUpperCase());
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
            const dev = Mixxx.ControllerLearning.activeControllerName || "MIDI";
            root.statusText = qsTr("✓ [%1] %2 -> %3 · Toca otro control en pantalla").arg(dev).arg(key).arg(description);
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

        // AUTO-DETECTED CONTROLLER BADGE
        Rectangle {
            Layout.preferredWidth: 112
            Layout.preferredHeight: 24
            radius: 3
            color: "#141923"
            border.color: Mixxx.ControllerLearning.listening ? "#ffb300" : "#283444"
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
                    if (list.length === 0) return qsTr("Sin MIDI");
                    if (Mixxx.ControllerLearning.hasAutoDetected && Mixxx.ControllerLearning.activeControllerName) {
                        return Mixxx.ControllerLearning.activeControllerName;
                    }
                    return qsTr("Auto (%1 MIDI)").arg(list.length);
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

        // BUTTON MODE CHIPS: AUTO | TOGG | HOLD | TRIG
        Rectangle {
            readonly property bool sel: Mixxx.ControllerLearning.listening
                ? Mixxx.ControllerLearning.uiButtonMode === "auto"
                : !Mixxx.ControllerLearning.selectedControlMapped
            Layout.preferredWidth: 62
            Layout.preferredHeight: 22
            radius: 3
            color: sel ? "#006999" : "#141923"
            border.color: sel ? "#00e5ff" : "#283444"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "AUTO·" + root.autoModeShort()
                color: sel ? "#ffffff" : "#94a3b8"
                font.bold: true
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.applyButtonMode("auto")
            }
        }

        Repeater {
            model: [
                { l: "TOGG", v: "toggle" },
                { l: "HOLD", v: "momentary" },
                { l: "TRIG", v: "trigger" }
            ]

            Rectangle {
                required property var modelData
                readonly property bool sel: Mixxx.ControllerLearning.listening
                    ? Mixxx.ControllerLearning.uiButtonMode === modelData.v
                    : (Mixxx.ControllerLearning.selectedControlMapped && Mixxx.ControllerLearning.selectedButtonMode === modelData.v)
                Layout.preferredWidth: 34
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
                    onClicked: root.applyButtonMode(modelData.v)
                }
            }
        }

        // KNOB MODE CHIPS: REL | INV
        Rectangle {
            readonly property bool sel: Mixxx.ControllerLearning.listening
                ? Mixxx.ControllerLearning.uiKnobMode === "relative"
                : (Mixxx.ControllerLearning.selectedControlMapped && Mixxx.ControllerLearning.selectedKnobMode === "relative")
            Layout.preferredWidth: 30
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
                onClicked: root.applyKnobMode(sel ? "normal" : "relative")
            }
        }

        Rectangle {
            readonly property bool sel: Mixxx.ControllerLearning.listening
                ? Mixxx.ControllerLearning.uiKnobMode === "invert"
                : (Mixxx.ControllerLearning.selectedControlMapped && Mixxx.ControllerLearning.selectedKnobMode === "invert")
            Layout.preferredWidth: 28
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
                onClicked: root.applyKnobMode(sel ? "normal" : "invert")
            }
        }

        // UNASSIGN SELECTED CONTROL
        Rectangle {
            visible: Mixxx.ControllerLearning.selectedControlMapped && !Mixxx.ControllerLearning.listening
            Layout.preferredWidth: 30
            Layout.preferredHeight: 22
            radius: 3
            color: "#3b1518"
            border.color: "#ef5350"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "DEL"
                color: "#ff8a80"
                font.bold: true
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    const lbl = Mixxx.ControllerLearning.selectedControlLabel;
                    Mixxx.ControllerLearning.unassignSelectedControl();
                    root.statusText = qsTr("Desasignado: %1").arg(lbl);
                }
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
                    const saved = Mixxx.ControllerLearning.saveAll();
                    root.statusText = saved ? qsTr("Guardado: %1 · Sigue mapeando o pulsa X").arg(saved) : qsTr("Sin cambios para guardar");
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
