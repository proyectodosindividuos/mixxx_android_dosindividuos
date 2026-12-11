import "." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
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

        // AUTO-DETECTED CONTROLLER BADGE (tap to lock/unlock single controller)
        Rectangle {
            Layout.preferredWidth: 120
            Layout.preferredHeight: 24
            radius: 3
            color: Mixxx.ControllerLearning.controllerLocked ? "#1c2b18" : "#141923"
            border.color: Mixxx.ControllerLearning.controllerLocked
                ? "#00e676"
                : (Mixxx.ControllerLearning.listening ? "#ffb300" : "#283444")
            border.width: 1

            Text {
                anchors.centerIn: parent
                width: parent.width - 8
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                color: Mixxx.ControllerLearning.controllerLocked ? "#69f0ae" : "#80deea"
                font.bold: true
                font.pixelSize: 9
                text: {
                    const list = Mixxx.ControllerLearning.controllers || [];
                    if (list.length === 0) return qsTr("Sin MIDI");
                    if (Mixxx.ControllerLearning.controllerLocked && Mixxx.ControllerLearning.activeControllerName) {
                        return "🔒 " + Mixxx.ControllerLearning.activeControllerName;
                    }
                    if (Mixxx.ControllerLearning.hasAutoDetected && Mixxx.ControllerLearning.activeControllerName) {
                        return Mixxx.ControllerLearning.activeControllerName;
                    }
                    return qsTr("Auto (%1 MIDI)").arg(list.length);
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    Mixxx.ControllerLearning.toggleControllerLock();
                    if (Mixxx.ControllerLearning.controllerLocked) {
                        root.statusText = qsTr("🔒 Bloqueado a %1 (ignora otros equipos)").arg(Mixxx.ControllerLearning.activeControllerName);
                    } else {
                        root.statusText = qsTr("Detección automática abierta a todos los MIDI");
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

        // PROFILES
        Rectangle {
            Layout.preferredWidth: 58
            Layout.preferredHeight: 24
            radius: 3
            color: "#152238"
            border.color: "#40c4ff"
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: qsTr("PERFILES")
                color: "#80d8ff"
                font.bold: true
                font.pixelSize: 8
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    Mixxx.ControllerLearning.refreshProfiles();
                    profilesPopup.open();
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
                    Mixxx.ControllerLearning.refreshProfiles();
                    profileNameField.text = Mixxx.ControllerLearning.activeProfileName || qsTr("Mi Setup");
                    saveProfilePopup.open();
                    profileNameField.forceActiveFocus();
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

    // ================= SAVE NAMED PROFILE POPUP =================
    Popup {
        id: saveProfilePopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent ? parent.width - 32 : 360, 380)
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: "#0f1522"
            border.color: "#00e676"
            border.width: 1
            radius: 8
        }

        contentItem: ColumnLayout {
            spacing: 10

            Text {
                text: qsTr("Guardar perfil MIDI (multi-dispositivo)")
                color: "#69f0ae"
                font.bold: true
                font.pixelSize: 13
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("Incluye todos los dispositivos mapeados en esta sesión bajo un nombre específico:")
                color: "#94a3b8"
                font.pixelSize: 11
            }

            TextField {
                id: profileNameField
                Layout.fillWidth: true
                placeholderText: qsTr("Ej. Casa Launchpad + Reloop")
                color: "#ffffff"
                font.pixelSize: 12
                background: Rectangle {
                    color: "#161f30"
                    border.color: profileNameField.activeFocus ? "#00e5ff" : "#2a364f"
                    border.width: 1
                    radius: 4
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                visible: (Mixxx.ControllerLearning.savedProfiles || []).length > 0

                Repeater {
                    model: Mixxx.ControllerLearning.savedProfiles || []
                    Rectangle {
                        required property var modelData
                        width: chipTxt.implicitWidth + 14
                        height: 22
                        radius: 4
                        color: "#1a2538"
                        border.color: "#334155"
                        Text {
                            id: chipTxt
                            anchors.centerIn: parent
                            text: modelData.name
                            color: "#cbd5e1"
                            font.pixelSize: 10
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: profileNameField.text = modelData.name
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredWidth: 80
                    Layout.preferredHeight: 30
                    radius: 4
                    color: "#1e293b"
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Cancelar")
                        color: "#cbd5e1"
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: saveProfilePopup.close()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 110
                    Layout.preferredHeight: 30
                    radius: 4
                    color: "#0d4a27"
                    border.color: "#00e676"
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Guardar perfil")
                        color: "#69f0ae"
                        font.bold: true
                        font.pixelSize: 11
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            const name = profileNameField.text.trim();
                            if (!name) return;
                            const saved = Mixxx.ControllerLearning.saveNamedProfile(name);
                            saveProfilePopup.close();
                            root.statusText = saved
                                ? qsTr("✓ Perfil '%1' guardado (%2)").arg(name).arg(saved)
                                : qsTr("No hay controles mapeados para guardar");
                        }
                    }
                }
            }
        }
    }

    // ================= SAVED PROFILES LIST POPUP =================
    Popup {
        id: profilesPopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent ? parent.width - 32 : 400, 420)
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: "#0f1522"
            border.color: "#40c4ff"
            border.width: 1
            radius: 8
        }

        contentItem: ColumnLayout {
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Perfiles MIDI guardados")
                    color: "#80d8ff"
                    font.bold: true
                    font.pixelSize: 13
                }
                Rectangle {
                    Layout.preferredWidth: 68
                    Layout.preferredHeight: 24
                    radius: 4
                    color: "#1a2b3c"
                    border.color: "#00e5ff"
                    Text {
                        anchors.centerIn: parent
                        text: qsTr("Importar")
                        color: "#00e5ff"
                        font.bold: true
                        font.pixelSize: 10
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: importProfileDialog.open()
                    }
                }
                Text {
                    text: "X"
                    color: "#94a3b8"
                    font.bold: true
                    font.pixelSize: 13
                    MouseArea {
                        anchors.fill: parent
                        onClicked: profilesPopup.close()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: (Mixxx.ControllerLearning.savedProfiles || []).length === 0
                text: qsTr("Aún no hay perfiles guardados. Mapea controles y pulsa GUARDAR.")
                color: "#94a3b8"
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }

            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(240, contentHeight)
                clip: true
                spacing: 6
                model: Mixxx.ControllerLearning.savedProfiles || []
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 44
                    radius: 5
                    color: Mixxx.ControllerLearning.activeProfileName === modelData.name ? "#122b3d" : "#161f30"
                    border.color: Mixxx.ControllerLearning.activeProfileName === modelData.name ? "#00e5ff" : "#263248"

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: qsTr("%1 disp: %2").arg(modelData.deviceCount).arg(modelData.devicesLabel || "-")
                                color: "#94a3b8"
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 62
                            Layout.preferredHeight: 26
                            radius: 4
                            color: "#1b3a2b"
                            border.color: "#00e676"
                            Text {
                                anchors.centerIn: parent
                                text: qsTr("Compartir")
                                color: "#69f0ae"
                                font.bold: true
                                font.pixelSize: 9
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: Mixxx.ControllerLearning.shareProfile(modelData.name)
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 52
                            Layout.preferredHeight: 26
                            radius: 4
                            color: "#006999"
                            Text {
                                anchors.centerIn: parent
                                text: qsTr("Cargar")
                                color: "#ffffff"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    const ok = Mixxx.ControllerLearning.loadNamedProfile(modelData.name);
                                    profilesPopup.close();
                                    root.statusText = ok
                                        ? qsTr("✓ Perfil '%1' cargado").arg(modelData.name)
                                        : qsTr("No se encontraron los dispositivos de '%1'").arg(modelData.name);
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: 4
                            color: "#3b1518"
                            border.color: "#ef5350"
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: "#ff8a80"
                                font.bold: true
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: Mixxx.ControllerLearning.deleteNamedProfile(modelData.name)
                            }
                        }
                    }
                }
            }
        }
    }

    FileDialog {
        id: importProfileDialog
        title: qsTr("Importar perfil MIDI (.json)")
        nameFilters: ["Perfiles MIDI (*.json)", "Todos los archivos (*)"]
        onAccepted: {
            const imported = Mixxx.ControllerLearning.importProfile(selectedFile);
            profilesPopup.close();
            root.statusText = imported
                ? qsTr("✓ Perfil '%1' importado y cargado").arg(imported)
                : qsTr("Archivo de perfil MIDI no válido");
        }
    }
}
