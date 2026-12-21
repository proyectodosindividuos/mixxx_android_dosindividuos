import QtQuick
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import ".." as Skin
import "../Theme"

Category {
    id: root

    label: qsTr("Analizador")
    selectedIndex: 0

    property bool analyzeOnLoad: true
    property bool bpmDetect: true
    property bool keyDetect: true
    property bool replayGainDetect: true
    property bool trackSenseAuto: true

    Flickable {
        anchors.fill: parent
        contentHeight: mainCol.implicitHeight + 24
        clip: true

        ColumnLayout {
            id: mainCol
            width: parent.width - 12
            x: 6
            y: 6
            spacing: 10

            UiCard {
                Layout.fillWidth: true
                accentColor: "#12B76A"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            color: "#F2F4F7"
                            font.bold: true
                            font.pixelSize: 13
                            text: qsTr("Análisis automático de pistas")
                        }
                        InfoBubble {
                            tooltipTitle: qsTr("Analizador")
                            tooltipText: qsTr("Controla qué datos se calculan automáticamente al cargar o escanear música en tu biblioteca (BPM, tonalidad Camelot, ReplayGain y TrackSense).")
                        }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.width >= 900 ? 3 : 2
                        columnSpacing: 10
                        rowSpacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Analizar al cargar") }
                                InfoBubble { tooltipTitle: qsTr("Analizar al cargar"); tooltipText: qsTr("Calcula onda, BPM y tonalidad al cargar una pista que aún no haya sido analizada.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#12B76A"; checked: root.analyzeOnLoad
                                    text: root.analyzeOnLoad ? "ON" : "OFF"
                                    onClicked: root.analyzeOnLoad = !root.analyzeOnLoad
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Detectar BPM") }
                                InfoBubble { tooltipTitle: qsTr("Detección de BPM"); tooltipText: qsTr("Genera el beatgrid automáticamente para Sync y Quantize.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#12B76A"; checked: root.bpmDetect
                                    text: root.bpmDetect ? "ON" : "OFF"
                                    onClicked: root.bpmDetect = !root.bpmDetect
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Detectar Tonalidad") }
                                InfoBubble { tooltipTitle: qsTr("Key / Camelot"); tooltipText: qsTr("Detecta la tonalidad musical en notación Camelot (1A–12B) para mezclas armónicas.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#12B76A"; checked: root.keyDetect
                                    text: root.keyDetect ? "ON" : "OFF"
                                    onClicked: root.keyDetect = !root.keyDetect
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("ReplayGain") }
                                InfoBubble { tooltipTitle: qsTr("ReplayGain"); tooltipText: qsTr("Equilibra el volumen percibido entre canciones grabadas a distinto nivel.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#12B76A"; checked: root.replayGainDetect
                                    text: root.replayGainDetect ? "ON" : "OFF"
                                    onClicked: root.replayGainDetect = !root.replayGainDetect
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("TrackSense / Cues") }
                                InfoBubble { tooltipTitle: qsTr("TrackSense y Magic Cues"); tooltipText: qsTr("Detecta automáticamente Intro, Outro y secciones de energía para AutoMix y cues rápidos.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#12B76A"; checked: root.trackSenseAuto
                                    text: root.trackSenseAuto ? "ON" : "OFF"
                                    onClicked: root.trackSenseAuto = !root.trackSenseAuto
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            color: "#141922"
                            border.color: "#12B76A"
                            radius: 6
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Motor Beatgrid") }
                                InfoBubble { tooltipTitle: qsTr("IA BeatThis Small"); tooltipText: qsTr("Red neuronal ONNX activa por defecto para detectar beats, BPM variable y el verdadero Tiempo 1 del compás en canciones clásicas u orgánicas. Si un archivo falla, usa Queen Mary automáticamente.") }
                                Item { Layout.fillWidth: true }
                                Text { color: "#12B76A"; font.pixelSize: 11; font.bold: true; text: "IA BeatThis" }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        UiButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            fontSize: 11
                            accentColor: "#12B76A"
                            text: qsTr("Analizar pendientes")
                            onClicked: Mixxx.MobileLibrary.rescanLibrary()
                        }
                        UiButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            fontSize: 11
                            variant: "secondary"
                            text: qsTr("Re-escanear biblioteca")
                            onClicked: Mixxx.MobileLibrary.rescanLibrary()
                        }
                    }
                }
            }

            // Rejilla y Control card (4 compact controls)
            UiCard {
                Layout.fillWidth: true
                accentColor: "#38BDF8"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text { color: "#F2F4F7"; font.bold: true; font.pixelSize: 13; text: qsTr("Rejilla y Control") }
                        InfoBubble { tooltipTitle: qsTr("Rejilla y Control"); tooltipText: qsTr("Configura cómo se muestran los cambios de BPM en la onda, el valor de cuantización y el bloqueo de decks en reproducción.") }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.width >= 900 ? 2 : 1
                        columnSpacing: 10
                        rowSpacing: 8

                        // Etiquetas BPM en onda
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 46
                            color: "#141922"; border.color: "#27303F"; radius: 6
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Etiquetas BPM onda") }
                                InfoBubble { tooltipTitle: qsTr("Etiquetas BPM"); tooltipText: qsTr("Ninguno: solo números de compás. Importantes: cambios mayores al 4%. Todos: cualquier cambio mayor al 1.2%.") }
                                Item { Layout.fillWidth: true }
                                Repeater {
                                    model: [
                                        { label: "No", val: 0 },
                                        { label: ">4%", val: 1 },
                                        { label: "Todo", val: 2 }
                                    ]
                                    UiButton {
                                        required property var modelData
                                        Layout.preferredWidth: 46; Layout.preferredHeight: 26; fontSize: 10
                                        accentColor: "#38BDF8"
                                        checked: Theme.waveformBpmLabelMode === modelData.val
                                        text: modelData.label
                                        onClicked: Theme.waveformBpmLabelMode = modelData.val
                                    }
                                }
                            }
                        }

                        // Cambios BPM BeatGrid
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 46
                            color: "#141922"; border.color: "#27303F"; radius: 6
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Cambios BPM BeatGrid") }
                                InfoBubble { tooltipTitle: qsTr("Cambios BPM"); tooltipText: qsTr("Solo barras: rejilla más fluida. En beats: mayor precisión en pistas grabadas en vivo.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    Layout.preferredWidth: 68; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#38BDF8"; checked: Theme.beatgridBarOnlyChanges
                                    text: qsTr("Barras")
                                    onClicked: Theme.beatgridBarOnlyChanges = true
                                }
                                UiButton {
                                    Layout.preferredWidth: 62; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#38BDF8"; checked: !Theme.beatgridBarOnlyChanges
                                    text: qsTr("Beats")
                                    onClicked: Theme.beatgridBarOnlyChanges = false
                                }
                            }
                        }

                        // Valor de Cuantización
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 46
                            color: "#141922"; border.color: "#27303F"; radius: 6
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Cuantización") }
                                InfoBubble { tooltipTitle: qsTr("Valor de Cuantización"); tooltipText: qsTr("Subdivisión de tiempo (1/16 a 4 beats) usada al activar el botón Q en la barra superior.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    readonly property var qVals: ["1/16", "1/8", "1/4", "1/2", "1", "2", "4"]
                                    Layout.preferredWidth: 74; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#38BDF8"; checked: true
                                    text: Theme.quantizeGridValue + " B ▾"
                                    onClicked: {
                                        const idx = qVals.indexOf(Theme.quantizeGridValue);
                                        Theme.quantizeGridValue = qVals[(idx + 1) % qVals.length];
                                    }
                                }
                            }
                        }

                        // Bloquear deck en reproducción
                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 46
                            color: "#141922"; border.color: "#27303F"; radius: 6
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 8; spacing: 6
                                Text { color: "#E2E8F0"; font.pixelSize: 11; font.bold: true; text: qsTr("Bloquear deck sonando") }
                                InfoBubble { tooltipTitle: qsTr("Bloquear deck en reproducción"); tooltipText: qsTr("Evita cargar o cambiar accidentalmente una canción en un deck que está reproduciendo.") }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    readonly property bool isLocked: Mixxx.Config.controlLoadWhenDeckPlaying === 0
                                    Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#F59E0B"; checked: isLocked
                                    text: isLocked ? "ON" : "OFF"
                                    onClicked: Mixxx.Config.controlLoadWhenDeckPlaying = isLocked ? 1 : 0
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
