import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "." as Skin

Rectangle {
    id: root

    signal closeRequested
    property int activeModule: 0 // 0:EQ COLOR, 1:DIMMER, 2:BEAT SYNC, 3:TRANSPORT, 4:FX LIGHT, 5:ESCENAS

    // Serato Pro Dark Unified Tokens (theme/theme_palette.json)
    readonly property color bgRack: "#0B0C0E"
    readonly property color bgPanel: "#121316"
    readonly property color bgBtnIdle: "#1A1C22"
    readonly property color borderIdle: "#2D313D"
    readonly property color textPrimary: "#D8DDE6"
    readonly property color accentCyan: "#00E5FF"
    readonly property color accentGreen: "#00FF88"
    readonly property color accentYellow: "#FFD600"
    readonly property color accentAmber: "#FF9100"
    readonly property color accentRed: "#FF3D57"
    readonly property color accentBlue: "#2979FF"
    readonly property color accentLime: "#9BFF00"

    readonly property var st: Mixxx.Dmx.lightingState || ({})

    function colorForIdx(idx) {
        switch (idx) {
        case 0: return accentRed;
        case 1: return accentGreen;
        case 2: return accentBlue;
        case 3: return "#FFFFFF";
        case 4: return "#C0D0E8"; // Platino
        default: return accentCyan;
        }
    }
    function colorName(idx) {
        return ["ROJO", "VERDE", "AZUL", "BLANCO", "PLATINO"][idx] || "ROJO";
    }

    color: bgRack
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 6

        // 1. MASTER TOP BAR (Zero horizontal overflow)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Image {
                Layout.preferredHeight: 24
                Layout.preferredWidth: 24
                source: "qrc:/images/branding/dosindividuos_icon.svg"
                fillMode: Image.PreserveAspectFit
            }

            // Live DMX fixture orb
            Rectangle {
                Layout.preferredHeight: 26
                Layout.preferredWidth: 26
                radius: 13
                color: Mixxx.Dmx.blackout ? "#000000" : Mixxx.Dmx.liveColor
                border.color: Mixxx.Dmx.livePlatinum ? "#FFFFFF" : borderIdle
                border.width: 2
            }

            // SHOW MASTER (#00FF88 black text ON / #FF3D57 white text OFF)
            Rectangle {
                readonly property bool isMasterOn: (st.scene_free_mode !== undefined ? st.scene_free_mode : 1) > 0
                Layout.preferredHeight: 30
                Layout.preferredWidth: 112
                radius: 6
                color: isMasterOn ? accentGreen : accentRed
                border.color: isMasterOn ? "#80FFC4" : "#FF8A9A"
                border.width: 2

                Text {
                    anchors.centerIn: parent
                    color: parent.isMasterOn ? "#000000" : "#FFFFFF"
                    font.bold: true
                    font.pixelSize: 10
                    text: parent.isMasterOn ? "SHOW MASTER: ON" : "SHOW MASTER: OFF"
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: Mixxx.Dmx.setLightingParam("scene_free_mode", parent.isMasterOn ? 0 : 1)
                }
            }

            // uDMX USB-OTG
            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 96
                activeColor: accentGreen
                backgroundColor: Mixxx.Dmx.connected ? "#0D3B26" : bgBtnIdle
                normalColor: Mixxx.Dmx.connected ? accentGreen : textPrimary
                text: Mixxx.Dmx.connected ? "● uDMX OK" : "○ uDMX USB"
                font.bold: true
                font.pixelSize: 10
                onClicked: Mixxx.Dmx.connected ? Mixxx.Dmx.disconnectUdmx() : Mixxx.Dmx.connectUdmx()
            }

            // WS PC (:9999/qlcplusWS)
            TextField {
                id: pcIpInput
                Layout.preferredWidth: 108
                Layout.preferredHeight: 30
                text: Mixxx.Dmx.pcHost
                placeholderText: "192.168.0.x"
                color: textPrimary
                font.pixelSize: 10
                background: Rectangle {
                    color: bgPanel
                    border.color: Mixxx.Dmx.wsConnected ? accentCyan : borderIdle
                    radius: 4
                }
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 82
                activeColor: accentCyan
                backgroundColor: Mixxx.Dmx.wsConnected ? "#003B46" : bgBtnIdle
                normalColor: Mixxx.Dmx.wsConnected ? accentCyan : textPrimary
                text: Mixxx.Dmx.wsConnected ? "● WS PC" : "○ WS :9999"
                font.bold: true
                font.pixelSize: 10
                onClicked: Mixxx.Dmx.wsConnected ? Mixxx.Dmx.disconnectPcWs() : Mixxx.Dmx.connectPcWs(pcIpInput.text)
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 108
                readonly property bool motorsStopped: (Mixxx.Dmx.lightingState.motor_preset === 12) && !Mixxx.Dmx.motorActive
                activeColor: "#FF9800"
                backgroundColor: motorsStopped ? bgBtnIdle : "#5C2D00"
                normalColor: motorsStopped ? textPrimary : "#FFB74D"
                text: motorsStopped ? "▶ MOTOR" : "⏹ PARAR MOTORES"
                font.bold: true
                font.pixelSize: 10
                onClicked: {
                    if (motorsStopped) {
                        Mixxx.Dmx.setLightingParam("motor_preset", 4);
                    } else {
                        Mixxx.Dmx.motorActive = false;
                        Mixxx.Dmx.setLightingParam("motor_preset", 12);
                    }
                }
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 74
                activeColor: accentRed
                backgroundColor: Mixxx.Dmx.blackout ? accentRed : bgBtnIdle
                normalColor: "#FFFFFF"
                text: "BLACKOUT"
                font.bold: true
                font.pixelSize: 10
                onClicked: Mixxx.Dmx.blackout = !Mixxx.Dmx.blackout
            }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 66
                activeColor: accentLime
                backgroundColor: bgBtnIdle
                normalColor: accentLime
                text: "TEST"
                font.bold: true
                font.pixelSize: 10
                onClicked: {
                    Mixxx.Dmx.blackout = false;
                    Mixxx.Dmx.setManualChannel(1, 128);
                    Mixxx.Dmx.setManualChannel(3, 128);
                    Mixxx.Dmx.setManualChannel(5, 128);
                    Mixxx.Dmx.setManualChannel(6, 255);
                    Mixxx.Dmx.setManualChannel(7, 255);
                    Mixxx.Dmx.setManualChannel(8, 255);
                    Mixxx.Dmx.setManualChannel(9, 255);
                    Mixxx.Dmx.setManualChannel(10, 255);
                    Mixxx.Dmx.setManualChannel(11, 0);
                }
            }

            Item { Layout.fillWidth: true }

            Skin.Button {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 64
                activeColor: accentRed
                backgroundColor: bgBtnIdle
                normalColor: textPrimary
                text: "Cerrar"
                font.bold: true
                font.pixelSize: 10
                onClicked: root.closeRequested()
            }
        }

        // 2. 6-MODULE TAB SELECTOR (EQ COLOR | DIMMER | BEAT SYNC | TRANSPORT | FX LIGHT | ESCENAS)
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: [
                    "1. EQ COLOR",
                    "2. DIMMER",
                    "3. BEAT SYNC",
                    "4. TRANSPORT",
                    "5. FX LIGHT",
                    "6. ESCENAS"
                ]
                Skin.Button {
                    required property string modelData
                    required property int index
                    readonly property bool isSel: root.activeModule === index
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    activeColor: accentCyan
                    backgroundColor: isSel ? "#003B46" : bgBtnIdle
                    normalColor: isSel ? accentCyan : textPrimary
                    font.bold: true
                    font.pixelSize: 10
                    text: modelData
                    onClicked: root.activeModule = index
                }
            }
        }

        // 3. MODULE CONTENT CONTAINER
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: bgPanel
            border.color: borderIdle
            border.width: 1
            radius: 8
            clip: true

            // MODULE 1: EQ COLOR
            ColumnLayout {
                visible: root.activeModule === 0
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    // Band toggles
                    Skin.Button {
                        readonly property bool on: (st.band_low_active || 0) > 0
                        height: 44; width: 110
                        backgroundColor: on ? accentRed : bgBtnIdle
                        activeColor: "#FF8A9A"
                        normalColor: "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: on ? "LOW: ON" : "LOW: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("band_low_active", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.band_mid_active || 0) > 0
                        height: 44; width: 110
                        backgroundColor: on ? accentGreen : bgBtnIdle
                        activeColor: "#80FFC4"
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "MID: ON" : "MID: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("band_mid_active", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.band_high_active || 0) > 0
                        height: 44; width: 110
                        backgroundColor: on ? accentBlue : bgBtnIdle
                        activeColor: "#82B1FF"
                        normalColor: "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: on ? "HIGH: ON" : "HIGH: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("band_high_active", on ? 0 : 1)
                    }

                    // Band Color Cyclers (reflecting real DMX color!)
                    Skin.Button {
                        readonly property int idx: st.color_low !== undefined ? st.color_low : 2
                        height: 44; width: 120
                        backgroundColor: root.colorForIdx(idx)
                        activeColor: "#FFFFFF"
                        normalColor: (idx === 3 || idx === 4 || idx === 1) ? "#000000" : "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: "L: " + root.colorName(idx)
                        onClicked: Mixxx.Dmx.cycleLightingParam("color_low", 5)
                    }
                    Skin.Button {
                        readonly property int idx: st.color_mid !== undefined ? st.color_mid : 4
                        height: 44; width: 120
                        backgroundColor: root.colorForIdx(idx)
                        activeColor: "#FFFFFF"
                        normalColor: (idx === 3 || idx === 4 || idx === 1) ? "#000000" : "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: "M: " + root.colorName(idx)
                        onClicked: Mixxx.Dmx.cycleLightingParam("color_mid", 5)
                    }
                    Skin.Button {
                        readonly property int idx: st.color_high !== undefined ? st.color_high : 3
                        height: 44; width: 120
                        backgroundColor: root.colorForIdx(idx)
                        activeColor: "#FFFFFF"
                        normalColor: (idx === 3 || idx === 4 || idx === 1) ? "#000000" : "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: "H: " + root.colorName(idx)
                        onClicked: Mixxx.Dmx.cycleLightingParam("color_high", 5)
                    }

                    Skin.Button {
                        readonly property bool on: (st.eq_tricolor_active || 0) > 0
                        height: 44; width: 135
                        backgroundColor: on ? accentAmber : bgBtnIdle
                        activeColor: accentYellow
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "EQ TRICOLOR: ON" : "EQ TRICOLOR: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("eq_tricolor_active", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.dimmer_eq_dominant || 0) > 0
                        height: 44; width: 135
                        backgroundColor: on ? accentCyan : bgBtnIdle
                        activeColor: "#FFFFFF"
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "DIM EQ: ON" : "DIM EQ: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("dimmer_eq_dominant", on ? 0 : 1)
                    }
                    Skin.Button {
                        height: 44; width: 135
                        backgroundColor: "#263238"
                        activeColor: "#FFFFFF"
                        normalColor: "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: "⚡ PLATINO CH11"
                        onClicked: Mixxx.Dmx.triggerPlatinum()
                    }
                }
            }

            // MODULE 2: DIMMER
            ColumnLayout {
                visible: root.activeModule === 1
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Skin.Button {
                        readonly property bool on: (st.vol_dimmer_enabled || 0) > 0
                        Layout.fillWidth: true; Layout.preferredHeight: 40
                        backgroundColor: on ? accentCyan : bgBtnIdle
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "VOL DIMMER: ON" : "VOL DIMMER: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("vol_dimmer_enabled", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.beat_transient_enabled || 0) > 0
                        Layout.fillWidth: true; Layout.preferredHeight: 40
                        backgroundColor: on ? accentAmber : bgBtnIdle
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "PULSO RITMO: ON" : "PULSO RITMO: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("beat_transient_enabled", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.invert_duck_active || 0) > 0
                        Layout.fillWidth: true; Layout.preferredHeight: 40
                        backgroundColor: on ? accentYellow : bgBtnIdle
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "DUCK: INVERTIDO" : "DUCK: NORMAL"
                        onClicked: Mixxx.Dmx.setLightingParam("invert_duck_active", on ? 0 : 1)
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 16
                    rowSpacing: 8

                    ColumnLayout {
                        Layout.fillWidth: true
                        Text { color: accentCyan; font.bold: true; font.pixelSize: 11; text: "MASTER DIMMER: " + Math.round((st.master_dimmer !== undefined ? st.master_dimmer : 1) * 100) + "%" }
                        Slider { Layout.fillWidth: true; from: 0; to: 1; value: st.master_dimmer !== undefined ? st.master_dimmer : 1; onMoved: Mixxx.Dmx.setLightingParam("master_dimmer", value) }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Text { color: accentAmber; font.bold: true; font.pixelSize: 11; text: "PUMP DEPTH: " + Math.round((st.pump_depth !== undefined ? st.pump_depth : 0.55) * 100) + "%" }
                        Slider { Layout.fillWidth: true; from: 0; to: 1; value: st.pump_depth !== undefined ? st.pump_depth : 0.55; onMoved: Mixxx.Dmx.setLightingParam("pump_depth", value) }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Text { color: accentGreen; font.bold: true; font.pixelSize: 11; text: "DIM MÍN: " + Math.round((st.dimmer_min !== undefined ? st.dimmer_min : 0.15) * 100) + "%" }
                        Slider { Layout.fillWidth: true; from: 0; to: 1; value: st.dimmer_min !== undefined ? st.dimmer_min : 0.15; onMoved: Mixxx.Dmx.setLightingParam("dimmer_min", value) }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Text { color: accentGreen; font.bold: true; font.pixelSize: 11; text: "DIM MÁX: " + Math.round((st.dimmer_max !== undefined ? st.dimmer_max : 1) * 100) + "%" }
                        Slider { Layout.fillWidth: true; from: 0; to: 1; value: st.dimmer_max !== undefined ? st.dimmer_max : 1; onMoved: Mixxx.Dmx.setLightingParam("dimmer_max", value) }
                    }
                }
            }

            // MODULE 3: BEAT SYNC
            ColumnLayout {
                visible: root.activeModule === 2
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Skin.Button {
                        readonly property int src: st.rhythm_source || 0
                        height: 40; width: 135
                        backgroundColor: accentGreen
                        normalColor: "#000000"
                        font.bold: true; font.pixelSize: 11
                        text: src === 0 ? "RITMO: GRID" : "RITMO: AUDIO"
                        onClicked: Mixxx.Dmx.cycleLightingParam("rhythm_source", 2)
                    }
                    Skin.Button {
                        height: 40; width: 44
                        backgroundColor: bgBtnIdle; normalColor: textPrimary
                        font.bold: true; text: "<"
                        onClicked: Mixxx.Dmx.setLightingParam("beat_divider", Math.max(0, (st.beat_divider || 4) - 1))
                    }
                    Skin.Button {
                        readonly property var divLabels: ["1/8 B", "1/4 B", "1/2 B", "1 BEAT", "2 BEATS", "4 BEATS", "8 BEATS", "16 BEATS", "32 BEATS", "64 BEATS", "AUTO"]
                        height: 40; width: 110
                        backgroundColor: "#003B46"; normalColor: accentCyan
                        font.bold: true; font.pixelSize: 11
                        text: divLabels[Math.min(10, st.beat_divider || 4)]
                        onClicked: Mixxx.Dmx.cycleLightingParam("beat_divider", 11)
                    }
                    Skin.Button {
                        height: 40; width: 44
                        backgroundColor: bgBtnIdle; normalColor: textPrimary
                        font.bold: true; text: ">"
                        onClicked: Mixxx.Dmx.setLightingParam("beat_divider", Math.min(10, (st.beat_divider || 4) + 1))
                    }
                    Skin.Button {
                        readonly property var fcLabels: ["BEAT: OFF", "BEAT: BLANCO", "BEAT: PLATINO", "BEAT: ROJO", "BEAT: VERDE", "BEAT: AZUL", "BEAT: ALTERNO"]
                        readonly property int fc: st.flash_head_color !== undefined ? st.flash_head_color : 2
                        height: 40; width: 130
                        backgroundColor: fc === 0 ? bgBtnIdle : (fc === 2 ? "#37474F" : accentBlue)
                        normalColor: "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: fcLabels[fc]
                        onClicked: Mixxx.Dmx.cycleLightingParam("flash_head_color", 7)
                    }
                    Skin.Button {
                        readonly property bool on: (st.flash_heads_enabled || 0) > 0
                        height: 40; width: 155
                        backgroundColor: on ? accentCyan : bgBtnIdle
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "CABEZA RÍTMICA: ON" : "CABEZA RÍTMICA: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("flash_heads_enabled", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.flash_laser_red_enabled || 0) > 0
                        height: 40; width: 120
                        backgroundColor: on ? accentRed : bgBtnIdle
                        normalColor: "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: on ? "LÁSER R: ON" : "LÁSER R: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("flash_laser_red_enabled", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.flash_laser_green_enabled || 0) > 0
                        height: 40; width: 120
                        backgroundColor: on ? accentGreen : bgBtnIdle
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "LÁSER G: ON" : "LÁSER G: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("flash_laser_green_enabled", on ? 0 : 1)
                    }
                }
            }

            // MODULE 4: TRANSPORT / MOTORES (PAN / TILT)
            ScrollView {
                visible: root.activeModule === 3
                anchors.fill: parent
                anchors.margins: 8
                clip: true

                ColumnLayout {
                    width: parent.width
                    spacing: 8

                    Text { color: accentCyan; font.bold: true; font.pixelSize: 11; text: "PRESET MOTOR (Boomerang / Robot / Giro / Fijo):" }
                    Flow {
                        Layout.fillWidth: true; spacing: 5
                        Repeater {
                            model: ["B 5°", "B 10°", "B 15°", "B 45°", "B 90°", "B 180°", "B 360°", "R 1°", "R 3°", "R 5°", "R 10°", "GIRO", "FIJO"]
                            Skin.Button {
                                required property string modelData
                                required property int index
                                readonly property bool sel: (st.motor_preset !== undefined ? st.motor_preset : 4) === index
                                height: 30; width: 64
                                backgroundColor: sel ? accentCyan : bgBtnIdle
                                normalColor: sel ? "#000000" : textPrimary
                                font.bold: true; font.pixelSize: 10
                                text: modelData
                                onClicked: Mixxx.Dmx.setLightingParam("motor_preset", index)
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true; spacing: 6
                        Text { color: textPrimary; font.bold: true; font.pixelSize: 10; text: "PAN:" }
                        Repeater {
                            model: ["16B", "8B", "4B", "2B", "1B", "1/2B"]
                            Skin.Button {
                                required property string modelData; required property int index
                                readonly property bool sel: (st.pan_speed !== undefined ? st.pan_speed : 2) === index
                                height: 28; width: 46
                                backgroundColor: sel ? accentCyan : bgBtnIdle
                                normalColor: sel ? "#000000" : textPrimary
                                font.bold: true; font.pixelSize: 10; text: modelData
                                onClicked: Mixxx.Dmx.setLightingParam("pan_speed", index)
                            }
                        }
                        Text { color: textPrimary; font.bold: true; font.pixelSize: 10; text: "TILT:" }
                        Repeater {
                            model: ["16B", "8B", "4B", "2B", "1B", "1/2B"]
                            Skin.Button {
                                required property string modelData; required property int index
                                readonly property bool sel: (st.tilt_speed !== undefined ? st.tilt_speed : 2) === index
                                height: 28; width: 46
                                backgroundColor: sel ? accentCyan : bgBtnIdle
                                normalColor: sel ? "#000000" : textPrimary
                                font.bold: true; font.pixelSize: 10; text: modelData
                                onClicked: Mixxx.Dmx.setLightingParam("tilt_speed", index)
                            }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater {
                            model: ["Opuesto", "Simétrico", "Solo Tilt", "Tilt Fijo", "Solo Tilt Sim"]
                            Skin.Button {
                                required property string modelData; required property int index
                                readonly property bool sel: (st.tilt_mode || 0) === index
                                height: 30; width: 88
                                backgroundColor: sel ? accentBlue : bgBtnIdle
                                normalColor: "#FFFFFF"
                                font.bold: true; font.pixelSize: 10; text: modelData
                                onClicked: Mixxx.Dmx.setLightingParam("tilt_mode", index)
                            }
                        }
                        Skin.Button {
                            readonly property bool on: (st.scratch_dvs_enabled || 0) > 0
                            height: 30; width: 120
                            backgroundColor: on ? accentCyan : bgBtnIdle
                            normalColor: on ? "#000000" : textPrimary
                            font.bold: true; font.pixelSize: 10
                            text: on ? "SCRATCH DVS: ON" : "SCRATCH DVS: OFF"
                            onClicked: Mixxx.Dmx.setLightingParam("scratch_dvs_enabled", on ? 0 : 1)
                        }
                        Skin.Button {
                            readonly property bool on: (st.scratch_fx_mode || 0) > 0
                            height: 30; width: 130
                            backgroundColor: on ? accentAmber : bgBtnIdle
                            normalColor: on ? "#000000" : textPrimary
                            font.bold: true; font.pixelSize: 10
                            text: on ? "SCRATCH FX: FULL" : "SCRATCH FX: TILT"
                            onClicked: Mixxx.Dmx.setLightingParam("scratch_fx_mode", on ? 0 : 1)
                        }
                    }
                }
            }

            // MODULE 5: FX LIGHT & STROBO
            ColumnLayout {
                visible: root.activeModule === 4
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10

                Flow {
                    Layout.fillWidth: true; spacing: 8
                    Skin.Button {
                        readonly property bool on: (st.fx_reactive_enabled || 0) > 0
                        height: 40; width: 130
                        backgroundColor: on ? accentAmber : bgBtnIdle
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "FX-LGT: ON" : "FX-LGT: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("fx_reactive_enabled", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property var pal: ["BLANCO+PLATINO", "ROJO+BLANCO", "AZUL+CYAN", "VERDE+LIMA", "ROJO+AZUL", "MULTICOLOR"]
                        readonly property int idx: st.fx_palette || 0
                        height: 40; width: 165
                        backgroundColor: "#263238"; normalColor: accentYellow
                        font.bold: true; font.pixelSize: 11
                        text: "FX: " + pal[idx]
                        onClicked: Mixxx.Dmx.cycleLightingParam("fx_palette", 6)
                    }
                    Skin.Button {
                        readonly property bool on: (st.fx_flash_speed || 0) > 0
                        height: 40; width: 130
                        backgroundColor: on ? accentRed : bgBtnIdle
                        normalColor: "#FFFFFF"
                        font.bold: true; font.pixelSize: 11
                        text: on ? "FX FLASH: ON" : "FX FLASH: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("fx_flash_speed", on ? 0 : 1)
                    }
                    Skin.Button {
                        readonly property bool on: (st.fx_tilt_shake || 0) > 0
                        height: 40; width: 130
                        backgroundColor: on ? accentCyan : bgBtnIdle
                        normalColor: on ? "#000000" : textPrimary
                        font.bold: true; font.pixelSize: 11
                        text: on ? "FX TILT: ON" : "FX TILT: OFF"
                        onClicked: Mixxx.Dmx.setLightingParam("fx_tilt_shake", on ? 0 : 1)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Text { color: accentYellow; font.bold: true; font.pixelSize: 11; text: "VELOCIDAD ESTROBO (CH 15): " + Math.round((st.strobe_rate || 0) * 100) + "%" }
                    Slider { Layout.fillWidth: true; from: 0; to: 1; value: st.strobe_rate || 0; onMoved: Mixxx.Dmx.setLightingParam("strobe_rate", value) }
                }
            }

            // MODULE 6: ESCENAS DINÁMICAS (Notes 118, 124, 128, 129)
            ColumnLayout {
                visible: root.activeModule === 5
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true; spacing: 6

                    Skin.Button {
                        height: 32; width: 70; backgroundColor: bgBtnIdle; normalColor: accentCyan
                        font.bold: true; font.pixelSize: 10; text: "< PREV"
                        onClicked: Mixxx.Dmx.triggerScene(Math.max(0, Mixxx.Dmx.activeSceneIndex - 1))
                    }
                    Skin.Button {
                        height: 32; width: 70; backgroundColor: bgBtnIdle; normalColor: accentCyan
                        font.bold: true; font.pixelSize: 10; text: "NEXT >"
                        onClicked: Mixxx.Dmx.triggerScene(Math.min((Mixxx.Dmx.scenes || []).length - 1, Mixxx.Dmx.activeSceneIndex + 1))
                    }
                    Skin.Button {
                        height: 32; width: 88; backgroundColor: bgBtnIdle; normalColor: accentGreen
                        font.bold: true; font.pixelSize: 10; text: "CAPTURAR"
                        onClicked: Mixxx.Dmx.captureCurrentScene()
                    }
                    Skin.Button {
                        height: 32; width: 88; backgroundColor: bgBtnIdle; normalColor: accentAmber
                        font.bold: true; font.pixelSize: 10; text: "RENOMBRAR"
                        onClicked: renamePopup.open()
                    }
                    Skin.Button {
                        height: 32; width: 76; backgroundColor: "#103522"; normalColor: accentGreen
                        font.bold: true; font.pixelSize: 10; text: "+ NUEVA"
                        onClicked: Mixxx.Dmx.createNewScene("")
                    }
                    Skin.Button {
                        readonly property var fades: ["FADE: 0s", "FADE: 5s", "FADE: 10s", "FADE: 15s", "FADE: 30s"]
                        height: 32; width: 82; backgroundColor: bgBtnIdle; normalColor: accentCyan
                        font.bold: true; font.pixelSize: 10
                        text: fades[st.fade_close_duration !== undefined ? st.fade_close_duration : 2]
                        onClicked: Mixxx.Dmx.cycleLightingParam("fade_close_duration", 5)
                    }
                    Skin.Button {
                        height: 32; width: 96; backgroundColor: bgBtnIdle; normalColor: accentLime
                        font.bold: true; font.pixelSize: 10
                        text: Mixxx.Dmx.currentProjectName === "custom_scenes.json" ? "show.qxw" : "custom.json"
                        onClicked: Mixxx.Dmx.currentProjectName === "custom_scenes.json"
                                   ? Mixxx.Dmx.loadProject(Mixxx.Dmx.lightsDirectory + "/show_luces.qxw")
                                   : Mixxx.Dmx.loadCustomScenesJson()
                    }
                }

                GridView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    cellHeight: 46
                    cellWidth: Math.max(135, Math.floor(width / Math.max(1, Math.floor(width / 145))))
                    model: Mixxx.Dmx.scenes || []

                    delegate: Item {
                        required property var modelData
                        readonly property bool isCurrent: Mixxx.Dmx.activeSceneIndex === modelData.index
                        width: GridView.view.cellWidth
                        height: GridView.view.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: 6
                            color: isCurrent ? "#003B46" : bgBtnIdle
                            border.color: isCurrent ? accentCyan : borderIdle
                            border.width: isCurrent ? 2 : 1

                            Text {
                                anchors.fill: parent
                                anchors.margins: 6
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                color: isCurrent ? "#FFFFFF" : textPrimary
                                elide: Text.ElideRight
                                font.bold: isCurrent
                                font.pixelSize: 10
                                text: modelData.name
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: Mixxx.Dmx.triggerScene(modelData.index)
                            }
                        }
                    }
                }
            }
        }
    }

    Popup {
        id: renamePopup
        modal: true
        anchors.centerIn: parent
        width: 320
        padding: 14
        background: Rectangle { color: bgPanel; border.color: accentAmber; border.width: 2; radius: 8 }
        ColumnLayout {
            width: parent.width; spacing: 10
            Text { color: accentAmber; font.bold: true; text: "Renombrar Escena Actual" }
            TextField {
                id: renameField
                Layout.fillWidth: true; color: "#FFFFFF"; placeholderText: "Nuevo nombre..."
                background: Rectangle { color: bgRack; border.color: borderIdle; radius: 4 }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight; spacing: 8
                Skin.Button { Layout.preferredHeight: 32; Layout.preferredWidth: 80; text: "Cancelar"; onClicked: renamePopup.close() }
                Skin.Button {
                    Layout.preferredHeight: 32; Layout.preferredWidth: 90
                    backgroundColor: accentAmber; normalColor: "#000000"; font.bold: true; text: "Guardar"
                    onClicked: { Mixxx.Dmx.renameCurrentScene(renameField.text); renamePopup.close(); }
                }
            }
        }
    }
}
