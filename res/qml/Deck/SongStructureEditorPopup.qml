import ".." as Skin
import Mixxx 1.0 as Mixxx
import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Layouts

// Song Structure Editor Modal (Fase 1 — TrackSense 100% fidelity)
// - Full-track sections timeline with live playhead & Automix 2.0 MIX-IN / MIX-OUT brackets
// - Beatgrid-quantized Split at playhead, Merge with previous, Nudge start -1B/+1B
// - 8 Section Types (Intro, Verse, Buildup, Drop, Breakdown, Outro, Chorus, Bridge)
// - Magic Cue Points preview & apply (preserving manual Hotcues by default)
Popup {
    id: root

    property string group: "[Channel1]"
    readonly property var player: Mixxx.PlayerManager.getPlayer(root.group)
    readonly property var sections: player ? player.trackSections : []
    readonly property bool hasStructure: !!(player && player.hasTrackSense && sections.length > 0)
    property int selectedIndex: 0
    property string statusMsg: ""

    readonly property var sectionTypes: [
        { typeInt: 0, label: "INTRO",     color: "#2563EB" },
        { typeInt: 1, label: "VERSE",     color: "#059669" },
        { typeInt: 2, label: "BUILDUP",   color: "#D97706" },
        { typeInt: 3, label: "DROP",      color: "#DC2626" },
        { typeInt: 6, label: "CHORUS",    color: "#E11D48" },
        { typeInt: 4, label: "BREAKDOWN", color: "#0284C7" },
        { typeInt: 7, label: "BRIDGE",    color: "#7C3AED" },
        { typeInt: 5, label: "OUTRO",     color: "#EA580C" }
    ]

    Mixxx.ControlProxy {
        id: playPosCtrl
        group: root.group
        key: "playposition"
        updateInterval: 80
    }
    Mixxx.ControlProxy {
        id: bpmCtrl
        group: root.group
        key: "bpm"
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    width: parent ? Math.min(parent.width - 28, 960) : 780
    height: parent ? Math.min(parent.height - 24, 460) : 400
    modal: true
    focus: true
    padding: 12
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    onOpened: {
        statusMsg = "";
        if (player && player.currentSectionIndex >= 0 && player.currentSectionIndex < sections.length) {
            selectedIndex = player.currentSectionIndex;
        } else {
            selectedIndex = 0;
        }
    }

    onSectionsChanged: {
        if (selectedIndex >= sections.length) {
            selectedIndex = Math.max(0, sections.length - 1);
        }
    }

    background: Rectangle {
        color: "#0B0E14"
        border.color: "#3898EC"
        border.width: 1
        radius: 10
    }

    function flashStatus(msg) {
        statusMsg = msg;
        statusClearTimer.restart();
    }

    Timer {
        id: statusClearTimer
        interval: 3000
        repeat: false
        onTriggered: root.statusMsg = ""
    }

    readonly property var selectedSec: (selectedIndex >= 0 && selectedIndex < sections.length) ? sections[selectedIndex] : null

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: "#F8FAFC"
                    font.bold: true
                    font.pixelSize: 13
                    text: {
                        const deckLbl = root.group === "[Channel1]" ? "Deck 1" : (root.group === "[Channel2]" ? "Deck 2" : root.group);
                        const trk = player && player.currentTrack ? player.currentTrack : null;
                        const title = trk && trk.title ? trk.title : qsTr("Sin pista");
                        return qsTr("Song Structure Editor — %1 · %2").arg(deckLbl).arg(title);
                    }
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    color: "#94A3B8"
                    font.pixelSize: 10
                    text: {
                        const bpmStr = bpmCtrl.value > 0 ? bpmCtrl.value.toFixed(1) + " BPM" : "-- BPM";
                        const cnt = root.sections.length;
                        const editedTag = (player && player.trackSenseUserEdited) ? qsTr(" · Editado por usuario") : "";
                        return bpmStr + " · " + cnt + " " + qsTr("secciones") + editedTag + (root.statusMsg.length > 0 ? (" · " + root.statusMsg) : "");
                    }
                }
            }

            Skin.Button {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 104
                backgroundColor: "#182030"
                normalColor: "#CBD5E1"
                font.bold: true
                font.pixelSize: 10
                text: qsTr("Re-analizar IA")
                onClicked: {
                    if (player) {
                        player.scanTrackSense(true);
                        root.flashStatus(qsTr("Analizando estructura..."));
                    }
                }
            }

            Skin.Button {
                Layout.preferredHeight: 28
                Layout.preferredWidth: 112
                activeColor: "#22C55E"
                backgroundColor: "#15803D"
                normalColor: "#FFFFFF"
                font.bold: true
                font.pixelSize: 10
                text: qsTr("Guardar y Cerrar")
                onClicked: root.close()
            }
        }

        // Full-Track Timeline: Automix 2.0 Brackets + Clickable Sections + Playhead
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 104
            radius: 8
            color: "#090C12"
            border.color: "#2B384E"
            border.width: 1
            clip: true

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Row A: Automix 2.0 MIX-IN / MIX-OUT Brackets
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22

                    Rectangle {
                        anchors.fill: parent
                        color: "#0D121C"
                    }

                    Repeater {
                        model: root.sections
                        delegate: Item {
                            required property var modelData
                            required property int index
                            readonly property bool isMixIn: player && player.mixInSectionIndex === index
                            readonly property bool isMixOut: player && player.mixOutSectionIndex === index
                            visible: isMixIn || isMixOut
                            x: Math.round(modelData.startFraction * parent.width)
                            width: Math.max(24, Math.round((modelData.endFraction - modelData.startFraction) * parent.width))
                            height: parent.height

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 4
                                color: isMixIn ? "#2822C55E" : "#2EF97316"
                                border.width: 1
                                border.color: isMixIn ? "#22C55E" : "#F97316"

                                Text {
                                    anchors.centerIn: parent
                                    text: isMixIn ? qsTr("MIX-IN") : qsTr("MIX-OUT")
                                    color: isMixIn ? "#86EFAC" : "#FED7AA"
                                    font.bold: true
                                    font.pixelSize: 8
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !(player && (player.mixInSectionIndex >= 0 || player.mixOutSectionIndex >= 0))
                        text: qsTr("Corchetes Automix 2.0 en automático (usa Fijar MIX-IN / MIX-OUT abajo para personalizar)")
                        color: "#64748B"
                        font.pixelSize: 9
                    }
                }

                // Row B: Selectable Color-Coded Section Blocks
                Item {
                    id: sectionsTimeline
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30

                    Repeater {
                        model: root.sections
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            x: Math.round(modelData.startFraction * sectionsTimeline.width)
                            width: Math.max(12, Math.round((modelData.endFraction - modelData.startFraction) * sectionsTimeline.width))
                            height: sectionsTimeline.height
                            color: modelData.color
                            border.width: root.selectedIndex === index ? 2 : 1
                            border.color: root.selectedIndex === index ? "#FFFFFF" : "#090C12"
                            opacity: root.selectedIndex === index ? 1.0 : 0.82

                            Text {
                                anchors.centerIn: parent
                                width: parent.width - 4
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: modelData.label + (width > 56 ? (" (" + modelData.bars + "B)") : "")
                                color: "#FFFFFF"
                                font.bold: true
                                font.pixelSize: 9
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.selectedIndex = index
                                onDoubleClicked: {
                                    root.selectedIndex = index;
                                    if (player) player.jumpToSection(index);
                                }
                            }
                        }
                    }
                }

                // Row C: Interactive Scrub Bar + Live Playhead
                Item {
                    id: scrubArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // Section energy bars visualization
                    Repeater {
                        model: root.sections
                        delegate: Rectangle {
                            required property var modelData
                            x: Math.round(modelData.startFraction * scrubArea.width)
                            width: Math.max(4, Math.round((modelData.endFraction - modelData.startFraction) * scrubArea.width))
                            anchors.bottom: parent.bottom
                            height: Math.max(8, Math.round(scrubArea.height * Math.max(0.2, Math.min(0.95, modelData.energy))))
                            color: Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.35)
                            border.width: 1
                            border.color: Qt.rgba(modelData.color.r, modelData.color.g, modelData.color.b, 0.55)
                        }
                    }

                    // Live Playhead
                    Rectangle {
                        x: Math.round(Math.max(0, Math.min(1, playPosCtrl.value)) * scrubArea.width) - 1
                        width: 2
                        height: scrubArea.height
                        color: "#FFFFFF"
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: mouse => {
                            if (scrubArea.width > 0) {
                                playPosCtrl.value = Math.max(0, Math.min(1, mouse.x / scrubArea.width));
                            }
                        }
                        onPositionChanged: mouse => {
                            if (pressed && scrubArea.width > 0) {
                                playPosCtrl.value = Math.max(0, Math.min(1, mouse.x / scrubArea.width));
                            }
                        }
                    }
                }
            }
        }

        // Bottom Controls: Left = Section Editing, Right = Automix Brackets & Magic Cues
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // Left Card: Edit Selected Section
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1.15
                radius: 8
                color: "#111622"
                border.color: "#243044"
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        color: "#93C5FD"
                        font.bold: true
                        font.pixelSize: 10
                        text: root.selectedSec
                                ? qsTr("SECCIÓN: %1 (%2 compases) — Doble toque en barra para saltar").arg(root.selectedSec.label.toUpperCase()).arg(root.selectedSec.bars)
                                : qsTr("SIN SECCIONES — Pulsa Re-analizar IA")
                    }

                    // Split / Merge / Nudge -1B / Nudge +1B
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            activeColor: "#38BDF8"
                            backgroundColor: "#1D4ED8"
                            normalColor: "#FFFFFF"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Dividir aquí")
                            onClicked: {
                                if (Mixxx.ControllerLearning.tapUiControl(root.group, "tracksense_struct_split")) return;
                                if (player && player.splitSectionAtPlayhead()) {
                                    root.flashStatus(qsTr("Sección dividida en beatgrid"));
                                } else {
                                    root.flashStatus(qsTr("Mueve el playhead dentro de una sección"));
                                }
                            }
                        }

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            enabled: root.selectedIndex > 0
                            backgroundColor: "#182030"
                            normalColor: enabled ? "#E2E8F0" : "#64748B"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Unir anterior")
                            onClicked: {
                                if (player && player.mergeSectionWithPrevious(root.selectedIndex)) {
                                    root.selectedIndex = Math.max(0, root.selectedIndex - 1);
                                    root.flashStatus(qsTr("Secciones unidas"));
                                }
                            }
                        }

                        Skin.Button {
                            Layout.preferredWidth: 54
                            Layout.preferredHeight: 28
                            enabled: root.selectedIndex > 0
                            backgroundColor: "#182030"
                            normalColor: enabled ? "#E2E8F0" : "#64748B"
                            font.bold: true
                            font.pixelSize: 9
                            text: "-1B"
                            onClicked: {
                                if (player && player.nudgeSectionStart(root.selectedIndex, -1)) {
                                    root.flashStatus(qsTr("Inicio movido -1 compás"));
                                }
                            }
                        }

                        Skin.Button {
                            Layout.preferredWidth: 54
                            Layout.preferredHeight: 28
                            enabled: root.selectedIndex > 0
                            backgroundColor: "#182030"
                            normalColor: enabled ? "#E2E8F0" : "#64748B"
                            font.bold: true
                            font.pixelSize: 9
                            text: "+1B"
                            onClicked: {
                                if (player && player.nudgeSectionStart(root.selectedIndex, 1)) {
                                    root.flashStatus(qsTr("Inicio movido +1 compás"));
                                }
                            }
                        }
                    }

                    Text {
                        color: "#94A3B8"
                        font.bold: true
                        font.pixelSize: 9
                        text: qsTr("CAMBIAR TIPO DE SECCIÓN")
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 4
                        rowSpacing: 5
                        columnSpacing: 5

                        Repeater {
                            model: root.sectionTypes
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isCurrentType: root.selectedSec && root.selectedSec.typeInt === modelData.typeInt
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 26
                                radius: 6
                                color: modelData.color
                                border.width: isCurrentType ? 2 : 1
                                border.color: isCurrentType ? "#FFFFFF" : "#1E293B"
                                opacity: isCurrentType ? 1.0 : 0.78

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: "#FFFFFF"
                                    font.bold: true
                                    font.pixelSize: 9
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (player && player.setSectionType(root.selectedIndex, modelData.typeInt)) {
                                            root.flashStatus(qsTr("Tipo cambiado a %1").arg(modelData.label));
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Right Card: Automix 2.0 Brackets + Magic Cues
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1.0
                radius: 8
                color: "#111622"
                border.color: "#243044"
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Text {
                        color: "#93C5FD"
                        font.bold: true
                        font.pixelSize: 10
                        text: qsTr("CORCHETES AUTOMIX 2.0 & MAGIC CUES")
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            activeColor: "#F59E0B"
                            backgroundColor: "#451A03"
                            normalColor: "#FCD34D"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr(">> Pre-Disparar aquí")
                            onClicked: {
                                if (player) {
                                    player.armPreTrigger("section:" + root.selectedIndex);
                                    root.flashStatus(qsTr("Salto armado en cola Pre-Trigger"));
                                }
                            }
                        }

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            activeColor: "#0EA5E9"
                            backgroundColor: "#0C4A6E"
                            normalColor: "#BAE6FD"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Pre-Align aquí")
                            onClicked: {
                                if (Mixxx.ControllerLearning.tapUiControl(root.group, "tracksense_prealign")) return;
                                if (player && player.preAlignToOtherDeck(root.selectedIndex)) {
                                    root.flashStatus(qsTr("Deck alineado en fase con el Deck en vivo"));
                                }
                            }
                        }
                    }

                    // Active Pre-Trigger Queue strip (tap chip to cancel)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        visible: !!(player && player.preTriggerQueue && player.preTriggerQueue.length > 0)

                        Text {
                            color: "#FCD34D"
                            font.bold: true
                            font.pixelSize: 8
                            text: "COLA:"
                        }

                        Repeater {
                            model: player ? player.preTriggerQueue : []
                            delegate: Rectangle {
                                required property var modelData
                                height: 18
                                width: qtLbl.implicitWidth + 10
                                radius: 4
                                color: "#451A03"
                                border.color: "#F59E0B"
                                border.width: 1
                                Text {
                                    id: qtLbl
                                    anchors.centerIn: parent
                                    color: "#FDE68A"
                                    font.bold: true
                                    font.pixelSize: 8
                                    text: modelData.label + " x"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: if (player) player.removePreTriggerAt(modelData.index)
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Skin.Button {
                            Layout.preferredHeight: 18
                            Layout.preferredWidth: 50
                            backgroundColor: "#3B1219"
                            normalColor: "#FCA5A5"
                            font.bold: true
                            font.pixelSize: 8
                            text: qsTr("Limpiar")
                            onClicked: {
                                if (Mixxx.ControllerLearning.tapUiControl(root.group, "tracksense_pretrigger_clear")) return;
                                if (player) player.clearPreTriggerQueue();
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            activeColor: "#22C55E"
                            backgroundColor: (player && player.mixInSectionIndex === root.selectedIndex) ? "#14532D" : "#182030"
                            normalColor: "#86EFAC"
                            font.bold: true
                            font.pixelSize: 9
                            text: (player && player.mixInSectionIndex === root.selectedIndex) ? qsTr("Quitar MIX-IN") : qsTr("Fijar MIX-IN")
                            onClicked: {
                                if (player) {
                                    player.setMixInSection(root.selectedIndex);
                                    root.flashStatus(qsTr("Corchete MIX-IN actualizado"));
                                }
                            }
                        }

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            activeColor: "#F97316"
                            backgroundColor: (player && player.mixOutSectionIndex === root.selectedIndex) ? "#7C2D12" : "#182030"
                            normalColor: "#FED7AA"
                            font.bold: true
                            font.pixelSize: 9
                            text: (player && player.mixOutSectionIndex === root.selectedIndex) ? qsTr("Quitar MIX-OUT") : qsTr("Fijar MIX-OUT")
                            onClicked: {
                                if (player) {
                                    player.setMixOutSection(root.selectedIndex);
                                    root.flashStatus(qsTr("Corchete MIX-OUT actualizado"));
                                }
                            }
                        }
                    }

                    // Preview of up to 8 section cues
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 2
                        rowSpacing: 4
                        columnSpacing: 4

                        Repeater {
                            model: Math.min(8, root.sections.length)
                            delegate: Rectangle {
                                required property int index
                                readonly property var sec: root.sections[index]
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 22
                                radius: 5
                                color: "#0C1018"
                                border.color: sec ? sec.color : "#243044"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 4

                                    Text {
                                        text: "CUE " + (index + 1)
                                        color: sec ? sec.color : "#94A3B8"
                                        font.bold: true
                                        font.pixelSize: 8
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignRight
                                        elide: Text.ElideRight
                                        text: sec ? sec.label : ""
                                        color: "#E2E8F0"
                                        font.bold: true
                                        font.pixelSize: 9
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Skin.Button {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            activeColor: "#38BDF8"
                            backgroundColor: "#1D4ED8"
                            normalColor: "#FFFFFF"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Aplicar Magic Cues (seguro)")
                            onClicked: {
                                if (player) {
                                    player.applyMagicCuesWithRules(false);
                                    root.flashStatus(qsTr("Magic Cues aplicados sin pisar manuales"));
                                }
                            }
                        }

                        Skin.Button {
                            Layout.preferredWidth: 88
                            Layout.preferredHeight: 28
                            backgroundColor: "#3B1219"
                            normalColor: "#FCA5A5"
                            font.bold: true
                            font.pixelSize: 9
                            text: qsTr("Regenerar")
                            onClicked: {
                                if (player) {
                                    player.applyMagicCuesWithRules(true);
                                    root.flashStatus(qsTr("Magic Cues regenerados"));
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
