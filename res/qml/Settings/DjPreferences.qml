import QtQuick 2.12
import QtQuick.Controls 2.12 as Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import ".." as Skin
import "../Theme"

Category {
    id: root

    label: qsTr("Preferencias de DJ")
    property int subTabIndex: 0
    property bool advancedMode: Mixxx.MobileApp.settingsAdvancedMode

    // Reusable compact cell for label + (i) + control
    component PrefCell: Rectangle {
        id: cell
        property string titleText: ""
        property string tipTitle: ""
        property string tipText: ""
        property color cellBorder: "#27303F"
        default property alias controlData: ctrlRow.data

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        Layout.preferredHeight: 44
        clip: true
        color: "#141922"
        border.color: cellBorder
        border.width: 1
        radius: 6

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 6

            Text {
                color: "#E2E8F0"
                font.pixelSize: 11
                font.bold: true
                text: cell.titleText
                elide: Text.ElideRight
                Layout.fillWidth: true
                Layout.minimumWidth: 0
            }

            InfoBubble {
                visible: cell.tipText.length > 0
                tooltipTitle: cell.tipTitle.length > 0 ? cell.tipTitle : cell.titleText
                tooltipText: cell.tipText
            }

            RowLayout {
                id: ctrlRow
                spacing: 4
            }
        }
    }

    // Reusable compact 3-per-row slider cell
    component SliderCell: Rectangle {
        id: sCell
        property string titleText: ""
        property string tipText: ""
        property string valueText: ""
        default property alias sliderData: sBox.data

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        Layout.preferredHeight: 54
        clip: true
        color: "#141922"
        border.color: "#27303F"
        border.width: 1
        radius: 6

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 5
            anchors.bottomMargin: 5
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    color: "#E2E8F0"
                    font.pixelSize: 10
                    font.bold: true
                    text: sCell.titleText
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                InfoBubble {
                    visible: sCell.tipText.length > 0
                    tooltipTitle: sCell.titleText
                    tooltipText: sCell.tipText
                }
                Text {
                    color: "#38BDF8"
                    font.pixelSize: 10
                    font.bold: true
                    horizontalAlignment: Text.AlignRight
                    Layout.minimumWidth: 40
                    text: sCell.valueText
                }
            }

            Item {
                id: sBox
                Layout.fillWidth: true
                Layout.preferredHeight: 22
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: mainCol.implicitHeight + 18
        clip: true

        ColumnLayout {
            id: mainCol
            width: parent.width - 12
            x: 6
            y: 4
            spacing: 8

            readonly property int gridCols: width >= 720 ? 3 : (width >= 480 ? 2 : 1)
            readonly property int twoCols: width >= 480 ? 2 : 1

            // =================================================================
            // SUBTAB 0: SYNC Y TEMPO (4 opciones)
            // =================================================================
            UiCard {
                visible: root.subTabIndex === 0
                Layout.fillWidth: true
                accentColor: "#10B981"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Image {
                            source: "../images/ui_icons/icon_sliders.svg"
                            sourceSize: Qt.size(16, 16)
                            width: 14; height: 14
                        }
                        Text {
                            color: "#F2F4F7"
                            font.bold: true
                            font.pixelSize: 12
                            text: qsTr("SYNC INTELIGENTE Y TEMPO")
                        }
                        InfoBubble {
                            tooltipTitle: qsTr("SYNC inteligente")
                            tooltipText: qsTr("Toque 1 (OFF): iguala BPM al otro deck y enciende ambos SYNC dejando el otro deck fijo. Toque 2 (ON): alinea ambas rejillas al Tiempo 1 más cercano sin apagar SYNC. Mantener pulsado o SHIFT+SYNC: desactiva SYNC.")
                        }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.twoCols
                        columnSpacing: 8
                        rowSpacing: 8

                        PrefCell {
                            titleText: qsTr("Comportamiento SYNC")
                            tipText: qsTr("Inteligente: toque activa ambos SYNC (referencia = otro deck), segundo toque alinea al compás, pulsación larga o SHIFT apaga. Clásico: encendido/apagado simple.")
                            Mixxx.ControlProxy { group: "[App]"; key: "toggle_smart_sync"; onValueChanged: if (value > 0) Theme.smartSyncMode = !Theme.smartSyncMode }
                            UiButton {
                                Layout.preferredWidth: 82; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: Theme.smartSyncMode
                                text: Theme.smartSyncMode ? qsTr("Inteligente") : qsTr("Clásico")
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl("[App]", "toggle_smart_sync"); return; }
                                    Theme.smartSyncMode = !Theme.smartSyncMode;
                                }
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Alinear a Tiempo 1")
                            tipText: qsTr("Al volver a tocar SYNC estando activo, fuerza ambas rejillas al Tiempo 1 del compás más cercano.")
                            Mixxx.ControlProxy { group: "[App]"; key: "toggle_bar_align"; onValueChanged: if (value > 0) Theme.syncBarAlign = !Theme.syncBarAlign }
                            UiButton {
                                Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: Theme.syncBarAlign
                                text: Theme.syncBarAlign ? "ON" : "OFF"
                                onClicked: {
                                    if (Mixxx.ControllerLearning.active) { Mixxx.ControllerLearning.tapUiControl("[App]", "toggle_bar_align"); return; }
                                    Theme.syncBarAlign = !Theme.syncBarAlign;
                                }
                            }
                        }

                        PrefCell {
                            visible: root.advancedMode
                            titleText: qsTr("Algoritmo Sync Lock")
                            tipText: qsTr("Soft Leader mantiene un deck líder. Lock BPM fija el reloj interno cuando hay varios decks sincronizados.")
                            UiButton {
                                readonly property bool isSoft: Mixxx.Config.bpmSyncLockAlgorithm === 0
                                Layout.preferredWidth: 88; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: isSoft ? qsTr("Soft Leader") : qsTr("Lock BPM")
                                onClicked: Mixxx.Config.bpmSyncLockAlgorithm = isSoft ? 1 : 0
                            }
                        }

                        SliderCell {
                            visible: root.advancedMode
                            titleText: qsTr("Pulsación apagar SYNC")
                            tipText: qsTr("Tiempo en milisegundos para desactivar SYNC manteniendo pulsado el botón en pantalla.")
                            valueText: Theme.syncHoldDisableMs + " ms"
                            Controls.Slider {
                                anchors.fill: parent
                                from: 300; to: 1000; stepSize: 50
                                value: Theme.syncHoldDisableMs
                                onMoved: Theme.syncHoldDisableMs = Math.round(value)
                            }
                        }
                    }
                }
            }

            // =================================================================
            // SUBTAB 1: DECKS Y CARGA (5 opciones)
            // =================================================================
            UiCard {
                visible: root.subTabIndex === 1
                Layout.fillWidth: true
                accentColor: "#10B981"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Image {
                            source: "../images/icons/tabler/disc.svg"
                            sourceSize: Qt.size(16, 16)
                            width: 14; height: 14
                        }
                        Text {
                            color: "#F2F4F7"
                            font.bold: true
                            font.pixelSize: 12
                            text: qsTr("DECKS Y CARGA")
                        }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.twoCols
                        columnSpacing: 8
                        rowSpacing: 8

                        PrefCell {
                            titleText: qsTr("Reset Pitch 0% al cargar")
                            tipText: qsTr("Restaura automáticamente el fader de pitch/velocidad a 0% y el tono musical al cargar una pista nueva en el mismo deck.")
                            UiButton {
                                readonly property bool resetSpeedOn: Mixxx.Config.controlSpeedAutoReset === 1 || Mixxx.Config.controlSpeedAutoReset === 3
                                Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: resetSpeedOn
                                text: resetSpeedOn ? "ON" : "OFF"
                                onClicked: Mixxx.Config.controlSpeedAutoReset = resetSpeedOn ? 0 : 2
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Bloquear deck sonando")
                            tipText: qsTr("Evita cargar por error otra canción en un deck que está reproduciendo.")
                            UiButton {
                                readonly property int cur: Mixxx.Config.controlLoadWhenDeckPlaying
                                readonly property var labels: [qsTr("Rechazar"), qsTr("Permitir"), qsTr("Parar")]
                                Layout.preferredWidth: 78; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: cur === 0 ? "#F59E0B" : "#10B981"; checked: true
                                text: labels[cur] || qsTr("Rechazar")
                                onClicked: Mixxx.Config.controlLoadWhenDeckPlaying = (cur + 1) % 3
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Punto inicial al cargar")
                            tipText: qsTr("Define en qué punto se posiciona la canción recién cargada en el deck.")
                            UiButton {
                                readonly property int cur: Mixxx.Config.controlCueRecall
                                readonly property var labels: [qsTr("Inicio"), qsTr("Cue"), qsTr("Hotcue 1"), qsTr("1er sonido"), qsTr("Intro")]
                                Layout.preferredWidth: 88; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: labels[cur] || qsTr("Intro")
                                onClicked: Mixxx.Config.controlCueRecall = (cur + 1) % labels.length
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Doble toque LOAD clona")
                            tipText: qsTr("Duplica rápidamente el otro deck en el mismo punto (clonado instantáneo).")
                            UiButton {
                                Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: Mixxx.Config.controlCloneDeckOnLoadDoubleTap
                                text: Mixxx.Config.controlCloneDeckOnLoadDoubleTap ? "ON" : "OFF"
                                onClicked: Mixxx.Config.controlCloneDeckOnLoadDoubleTap = !Mixxx.Config.controlCloneDeckOnLoadDoubleTap
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Formato del tiempo")
                            tipText: qsTr("Formato numérico del reloj de los decks.")
                            UiButton {
                                readonly property int cur: Mixxx.Config.controlTimeFormat
                                readonly property var labels: [qsTr("MM:SS"), qsTr("MM:SS.cc"), qsTr("MM:SS.mmm"), qsTr("Segundos")]
                                Layout.preferredWidth: 88; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: labels[cur] || qsTr("MM:SS")
                                onClicked: Mixxx.Config.controlTimeFormat = (cur + 1) % labels.length
                            }
                        }

                        SliderCell {
                            titleText: qsTr("Tiempo de inicio")
                            tipText: qsTr("Velocidad con la que una canción arranca imitando un tocadiscos antiguo. 0.0 s es arranque instantáneo; hacia la derecha es más lento.")
                            valueText: Theme.deckStartTimeSec <= 0.01 ? qsTr("Rápido") : Theme.deckStartTimeSec.toFixed(1) + " s"
                            Controls.Slider {
                                anchors.fill: parent
                                from: 0.0; to: 4.0; stepSize: 0.1
                                value: Theme.deckStartTimeSec
                                onMoved: Theme.deckStartTimeSec = Math.round(value * 10) / 10
                            }
                        }

                        SliderCell {
                            titleText: qsTr("Tiempo de frenado")
                            tipText: qsTr("Velocidad con la que una canción se detiene simulando el sonido del vinilo. 0.0 s es frenado instantáneo; hacia la derecha es más lento.")
                            valueText: Theme.deckBrakeTimeSec <= 0.01 ? qsTr("Rápido") : Theme.deckBrakeTimeSec.toFixed(1) + " s"
                            Controls.Slider {
                                anchors.fill: parent
                                from: 0.0; to: 4.0; stepSize: 0.1
                                value: Theme.deckBrakeTimeSec
                                onMoved: Theme.deckBrakeTimeSec = Math.round(value * 10) / 10
                            }
                        }
                    }
                }
            }

            // =================================================================
            // SUBTAB 2: CUE Y KEYLOCK (4 opciones)
            // =================================================================
            UiCard {
                visible: root.subTabIndex === 2
                Layout.fillWidth: true
                accentColor: "#10B981"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Image {
                            source: "../images/ui_icons/icon_headphones.svg"
                            sourceSize: Qt.size(16, 16)
                            width: 14; height: 14
                        }
                        Text {
                            color: "#F2F4F7"
                            font.bold: true
                            font.pixelSize: 12
                            text: qsTr("CUE Y KEYLOCK")
                        }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.twoCols
                        columnSpacing: 8
                        rowSpacing: 8

                        PrefCell {
                            titleText: qsTr("Modo del botón CUE")
                            tipText: qsTr("Elige el comportamiento del botón CUE (Mixxx, CDJ, Denon, Numark).")
                            UiButton {
                                readonly property int cur: Mixxx.Config.controlCueDefault
                                readonly property var labels: [qsTr("Mixxx"), qsTr("Estándar"), qsTr("CDJ"), qsTr("Numark"), qsTr("Cup"), qsTr("Denon")]
                                Layout.preferredWidth: 84; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: true
                                text: labels[cur] || qsTr("Mixxx")
                                onClicked: Mixxx.Config.controlCueDefault = (cur + 1) % labels.length
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Intro Start con CUE")
                            tipText: qsTr("Mueve automáticamente el marcador Intro Start cuando actualizas el Cue principal.")
                            UiButton {
                                Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: Mixxx.Config.controlSetIntroStartAtMainCue
                                text: Mixxx.Config.controlSetIntroStartAtMainCue ? "ON" : "OFF"
                                onClicked: Mixxx.Config.controlSetIntroStartAtMainCue = !Mixxx.Config.controlSetIntroStartAtMainCue
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Modo Keylock")
                            tipText: qsTr("Original mantiene la tonalidad real de la canción. Actual fija la tonalidad en el momento de activar KEY.")
                            UiButton {
                                readonly property bool isOrig: Mixxx.Config.controlKeylockMode === 0
                                Layout.preferredWidth: 80; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: isOrig ? qsTr("Original") : qsTr("Actual")
                                onClicked: Mixxx.Config.controlKeylockMode = isOrig ? 1 : 0
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Al desactivar Keylock")
                            tipText: qsTr("Elige si al quitar Keylock se restaura la tonalidad bloqueada o se mantiene el ajuste.")
                            UiButton {
                                readonly property bool isReset: Mixxx.Config.controlKeyunlockMode === 0
                                Layout.preferredWidth: 84; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: isReset ? qsTr("Restaurar") : qsTr("Mantener")
                                onClicked: Mixxx.Config.controlKeyunlockMode = isReset ? 1 : 0
                            }
                        }
                    }
                }
            }

            // =================================================================
            // SUBTAB 3: JOG Y PITCH BEND (7 opciones)
            // =================================================================
            UiCard {
                visible: root.subTabIndex === 3
                Layout.fillWidth: true
                accentColor: "#10B981"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Image {
                            source: "../images/icons/tabler/adjustments-horizontal.svg"
                            sourceSize: Qt.size(16, 16)
                            width: 14; height: 14
                        }
                        Text {
                            color: "#F2F4F7"
                            font.bold: true
                            font.pixelSize: 12
                            text: qsTr("JOG Y PITCH BEND")
                        }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.gridCols
                        columnSpacing: 8
                        rowSpacing: 8

                        PrefCell {
                            titleText: qsTr("Rango Pitch")
                            tipText: qsTr("Rango por defecto del fader de pitch/tempo.")
                            UiButton {
                                readonly property var ranges: [4, 6, 8, 10, 16, 24, 50, 90]
                                Layout.preferredWidth: 62; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: true
                                text: "+/-" + Mixxx.Config.controlRateRange + "%"
                                onClicked: {
                                    const idx = ranges.indexOf(Mixxx.Config.controlRateRange);
                                    Mixxx.Config.controlRateRange = ranges[(idx + 1) % ranges.length];
                                }
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Invertir fader Pitch")
                            tipText: qsTr("Abajo acelera (+) y arriba frena (-), estilo tornamesa clásica.")
                            UiButton {
                                Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#10B981"; checked: Mixxx.Config.controlRateDir
                                text: Mixxx.Config.controlRateDir ? "ON" : "OFF"
                                onClicked: Mixxx.Config.controlRateDir = !Mixxx.Config.controlRateDir
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Pitch Bend")
                            tipText: qsTr("Suave (rampa lineal) o escalonado temporal al frenar/empujar el borde del plato.")
                            UiButton {
                                readonly property bool isLinear: Mixxx.Config.controlPitchBendBehaviour === 1
                                Layout.preferredWidth: 74; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: isLinear ? qsTr("Lineal") : qsTr("Escalón")
                                onClicked: Mixxx.Config.controlPitchBendBehaviour = isLinear ? 0 : 1
                            }
                        }

                        SliderCell {
                            titleText: qsTr("Sensibilidad Jog")
                            tipText: qsTr("Multiplicador en vivo para scratch, retroceso y plato táctil (100% = 1:1 vinilo real).")
                            valueText: Math.round(Mixxx.Config.controlJogSensitivity * 100) + "%"
                            Controls.Slider {
                                anchors.fill: parent
                                from: 0.50; to: 2.00; stepSize: 0.05
                                value: Mixxx.Config.controlJogSensitivity
                                onMoved: Mixxx.Config.controlJogSensitivity = value
                            }
                        }

                        SliderCell {
                            titleText: qsTr("Rampa Pitch Bend")
                            tipText: qsTr("Velocidad de aceleración del Pitch Bend lineal.")
                            valueText: Math.round(Mixxx.Config.controlRateRampSensitivity) + ""
                            Controls.Slider {
                                anchors.fill: parent
                                from: 100; to: 2500; stepSize: 100
                                value: Mixxx.Config.controlRateRampSensitivity
                                onMoved: Mixxx.Config.controlRateRampSensitivity = value
                            }
                        }

                        SliderCell {
                            visible: root.advancedMode
                            titleText: qsTr("Paso temp. fino")
                            tipText: qsTr("Ajuste fino de los botones temporales de pitch.")
                            valueText: Mixxx.Config.controlRateTempFine.toFixed(2)
                            Controls.Slider {
                                anchors.fill: parent
                                from: 0.05; to: 2.0; stepSize: 0.05
                                value: Mixxx.Config.controlRateTempFine
                                onMoved: Mixxx.Config.controlRateTempFine = value
                            }
                        }

                        SliderCell {
                            visible: root.advancedMode
                            titleText: qsTr("Paso perm. fino")
                            tipText: qsTr("Ajuste fino de los cambios permanentes de BPM.")
                            valueText: Mixxx.Config.controlRatePermFine.toFixed(2)
                            Controls.Slider {
                                anchors.fill: parent
                                from: 0.05; to: 2.0; stepSize: 0.05
                                value: Mixxx.Config.controlRatePermFine
                                onMoved: Mixxx.Config.controlRatePermFine = value
                            }
                        }
                    }
                }
            }

            // =================================================================
            // SUBTAB 4: REJILLA Y HOTCUES (6 opciones — sin selectores de paleta de pistas/hotcues)
            // =================================================================
            UiCard {
                visible: root.subTabIndex === 4
                Layout.fillWidth: true
                accentColor: "#38BDF8"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Image {
                            source: "../images/ui_icons/icon_wave.svg"
                            sourceSize: Qt.size(16, 16)
                            width: 14; height: 14
                        }
                        Text {
                            color: "#F2F4F7"
                            font.bold: true
                            font.pixelSize: 12
                            text: qsTr("REJILLA Y HOTCUES")
                        }
                        Item { Layout.fillWidth: true }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.twoCols
                        columnSpacing: 8
                        rowSpacing: 8

                        PrefCell {
                            titleText: qsTr("Cuantización (Q)")
                            tipText: qsTr("Subdivisión de tiempo (1/16 a 4 beats) usada al activar el botón Q en la barra superior.")
                            UiButton {
                                readonly property var qVals: ["1/16", "1/8", "1/4", "1/2", "1", "2", "4"]
                                Layout.preferredWidth: 72; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: Theme.quantizeGridValue + " B"
                                onClicked: {
                                    const idx = qVals.indexOf(Theme.quantizeGridValue);
                                    Theme.quantizeGridValue = qVals[(idx + 1) % qVals.length];
                                }
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Etiquetas BPM onda")
                            tipText: qsTr("No: solo números de compás. >4%: cambios importantes. Todo: cambios mayores al 1.2%.")
                            Repeater {
                                model: [
                                    { label: "No", val: 0 },
                                    { label: ">4%", val: 1 },
                                    { label: "Todo", val: 2 }
                                ]
                                UiButton {
                                    required property var modelData
                                    Layout.preferredWidth: 42; Layout.preferredHeight: 26; fontSize: 10
                                    accentColor: "#38BDF8"
                                    checked: Theme.waveformBpmLabelMode === modelData.val
                                    text: modelData.label
                                    onClicked: Theme.waveformBpmLabelMode = modelData.val
                                }
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Cambios BPM BeatGrid")
                            tipText: qsTr("Barras: rejilla más fluida. Beats: mayor precisión en pistas grabadas en vivo.")
                            UiButton {
                                Layout.preferredWidth: 58; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: Theme.beatgridBarOnlyChanges
                                text: qsTr("Barras")
                                onClicked: Theme.beatgridBarOnlyChanges = true
                            }
                            UiButton {
                                Layout.preferredWidth: 54; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: !Theme.beatgridBarOnlyChanges
                                text: qsTr("Beats")
                                onClicked: Theme.beatgridBarOnlyChanges = false
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Color inicial Hotcue")
                            tipText: qsTr("Índice de color predeterminado al crear un Hotcue nuevo.")
                            UiButton {
                                Layout.preferredWidth: 66; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: "#" + (Mixxx.Config.controlHotcueDefaultColorIndex + 1)
                                onClicked: Mixxx.Config.controlHotcueDefaultColorIndex = (Mixxx.Config.controlHotcueDefaultColorIndex + 1) % 8
                            }
                        }

                        PrefCell {
                            titleText: qsTr("Color inicial Loops")
                            tipText: qsTr("Índice de color predeterminado al guardar un Loop.")
                            UiButton {
                                Layout.preferredWidth: 66; Layout.preferredHeight: 26; fontSize: 10
                                accentColor: "#38BDF8"; checked: true
                                text: "#" + (Math.round(Mixxx.Config.controlLoopDefaultColorIndex) + 1)
                                onClicked: Mixxx.Config.controlLoopDefaultColorIndex = (Math.round(Mixxx.Config.controlLoopDefaultColorIndex) + 1) % 8
                            }
                        }
                    }
                }
            }
        }
    }
}
