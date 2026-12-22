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
                        columns: mainCol.width >= 720 ? 3 : (mainCol.width >= 480 ? 2 : 1)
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

        }
    }
}
