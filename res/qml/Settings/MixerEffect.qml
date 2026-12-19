import QtQuick
import QtQuick.Layouts
import QtQuick.Controls 2.15
import Mixxx 1.0 as Mixxx
import ".." as Skin

Category {
    id: root

    label: qsTr("Mixer y FX")
    selectedIndex: 0

    Mixxx.ControlProxy {
        id: xfaderMode
        group: "[Mixer Profile]"
        key: "xFaderMode"
    }
    Mixxx.ControlProxy {
        id: xfaderCurve
        group: "[Mixer Profile]"
        key: "xFaderCurve"
    }
    Mixxx.ControlProxy {
        id: xfaderCalibration
        group: "[Mixer Profile]"
        key: "xFaderCalibration"
    }
    Mixxx.ControlProxy {
        id: xfaderReverse
        group: "[Mixer Profile]"
        key: "xFaderReverse"
    }
    Mixxx.ControlProxy {
        id: softTakeover
        group: "[Controls]"
        key: "SoftTakeover"
    }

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

            // Compact 2/3-column grid for Mixer & Crossfader controls
            UiCard {
                Layout.fillWidth: true
                accentColor: "#3898EC"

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
                            text: qsTr("Curva y comportamiento del Crossfader")
                        }
                        InfoBubble {
                            tooltipTitle: qsTr("Crossfader")
                            tooltipText: qsTr("Ajusta qué tan rápido cambia el volumen al mover el crossfader: Suave para mezclas largas, Lineal o Scratch (corte rápido).")
                        }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.width >= 900 ? 3 : 2
                        columnSpacing: 10
                        rowSpacing: 8

                        // Preset curve buttons
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 4
                                RowLayout {
                                    Text {
                                        color: "#CBD5E1"
                                        font.pixelSize: 11
                                        font.bold: true
                                        text: qsTr("Perfil de curva")
                                    }
                                    InfoBubble {
                                        tooltipTitle: qsTr("Perfil de curva")
                                        tooltipText: qsTr("Suave (0.8): transición gradual. Lineal (2.5): mezcla directa. Scratch (20+): corte instantáneo al extremo.")
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    UiButton {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24
                                        fontSize: 10
                                        text: qsTr("Suave")
                                        checked: xfaderCurve.value <= 2.0
                                        onClicked: xfaderCurve.value = 0.8
                                    }
                                    UiButton {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24
                                        fontSize: 10
                                        text: qsTr("Lineal")
                                        checked: xfaderCurve.value > 2.0 && xfaderCurve.value < 12.0
                                        onClicked: xfaderCurve.value = 4.0
                                    }
                                    UiButton {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24
                                        fontSize: 10
                                        text: qsTr("Scratch")
                                        checked: xfaderCurve.value >= 12.0
                                        onClicked: xfaderCurve.value = 40.0
                                    }
                                }
                            }
                        }

                        // Additive vs Constant Power
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 4
                                RowLayout {
                                    Text {
                                        color: "#CBD5E1"
                                        font.pixelSize: 11
                                        font.bold: true
                                        text: qsTr("Modo de mezcla")
                                    }
                                    InfoBubble {
                                        tooltipTitle: qsTr("Aditiva vs Potencia constante")
                                        tooltipText: qsTr("Aditiva: ambos decks al 100% en el centro. Potencia constante: evita picos de volumen en el centro.")
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    UiButton {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24
                                        fontSize: 10
                                        text: qsTr("Aditiva")
                                        checked: Math.round(xfaderMode.value) === 0
                                        onClicked: xfaderMode.value = 0
                                    }
                                    UiButton {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24
                                        fontSize: 10
                                        text: qsTr("Const. Pwr")
                                        checked: Math.round(xfaderMode.value) === 1
                                        onClicked: xfaderMode.value = 1
                                    }
                                }
                            }
                        }

                        // Hamster / Invert
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            color: "#141922"
                            border.color: "#27303F"
                            radius: 6

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                Text {
                                    color: "#CBD5E1"
                                    font.pixelSize: 11
                                    font.bold: true
                                    text: qsTr("Invertir (Hamster)")
                                }
                                InfoBubble {
                                    tooltipTitle: qsTr("Crossfader Invertido")
                                    tooltipText: qsTr("Invierte izquierda y derecha del crossfader para técnicas de scratch.")
                                }
                                Item { Layout.fillWidth: true }
                                UiButton {
                                    Layout.preferredWidth: 68
                                    Layout.preferredHeight: 26
                                    fontSize: 10
                                    accentColor: "#FF6A1A"
                                    text: xfaderReverse.value > 0.5 ? "ON" : "OFF"
                                    checked: xfaderReverse.value > 0.5
                                    onClicked: xfaderReverse.value = xfaderReverse.value > 0.5 ? 0 : 1
                                }
                            }
                        }
                    }
                }
            }

            // ClubFX / Sound Color FX Status Card
            UiCard {
                Layout.fillWidth: true
                accentColor: "#A78BFA"

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        color: "#F2F4F7"
                        font.bold: true
                        font.pixelSize: 13
                        text: qsTr("Motor de Efectos activo: 48 ClubFX + 9 Sound Color FX")
                    }
                    InfoBubble {
                        tooltipTitle: qsTr("ClubFX y Sound Color FX")
                        tooltipText: qsTr("Tu compilación mantiene los 48 efectos ClubFX y 9 Sound Color FX propios de Dosindividuos, además del control directo desde el botón FX de la barra superior.")
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        color: "#1C2B22"
                        border.color: "#12B76A"
                        radius: 4
                        implicitWidth: okTxt.implicitWidth + 14
                        implicitHeight: 24
                        Text {
                            id: okTxt
                            anchors.centerIn: parent
                            color: "#6EE7B7"
                            font.pixelSize: 10
                            font.bold: true
                            text: qsTr("ACTIVO")
                        }
                    }
                }
            }
        }
    }
}
