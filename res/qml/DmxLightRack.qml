import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx
import "." as Skin

Rectangle {
    id: root

    signal closeRequested
    property int activeTab: 0 // 0: CONTROL EN VIVO, 1: ESCENAS & SALÓN
    property string selectedCategory: "Todas"
    property string selectedTarget: "BOLA"
    property int assignDeck: 1

    // Unified dark hardware tokens
    readonly property color bgRack: "#060709"
    readonly property color bgPanel: "#121316"
    readonly property color bgCard: "#0E1014"
    readonly property color bgBtnIdle: "#1A1C22"
    readonly property color borderPanel: "#262A34"
    readonly property color borderIdle: "#2D313D"
    readonly property color textPrimary: "#D8DDE6"
    readonly property color textMuted: "#9AA4B4"
    readonly property color accentCyan: "#00E5FF"
    readonly property color accentGreen: "#00FF88"
    readonly property color accentYellow: "#FFD600"
    readonly property color accentAmber: "#FF9100"
    readonly property color accentRed: "#FF3D57"
    readonly property color accentBlue: "#2979FF"
    readonly property color accentPurple: "#A855F7"
    readonly property color accentPink: "#EC4899"

    readonly property var st: Mixxx.Dmx.lightingState || ({})
    readonly property var colorHexes: ["#FF3D57", "#00FF88", "#2979FF", "#FFFFFF", "#C0D0E8", "#A855F7", "#00E5FF", "#FF9100", "#EC4899"]
    readonly property var colorNames: ["ROJO", "VERDE", "AZUL", "BLANCO", "PLATINO", "MORADO", "CIAN", "AMBAR", "ROSA"]
    readonly property var colorShort: ["ROJ", "VER", "AZU", "BLA", "PLA", "MOR", "CIA", "AMB", "ROS"]
    readonly property var beatLabels: ["64B", "32B", "16B", "8B", "4B", "2B", "1B", "1/2B"]
    readonly property var modeLabels: ["FIJO", "BOOM", "ROBOT", "GIRO"]
    readonly property var targetNames: ["CENTRO", "PUBLICO", "TECHO", "PARED IZQ", "PARED DER", "BOLA"]
    readonly property var fxBehaviors: ["tint", "echo", "tail", "sweep", "strobe", "shake"]
    readonly property var fxBehaviorLabels: ["TINTE LP-HP", "ECO BEAT", "COLA SUAVE", "BARRIDO", "MICRO-STR", "AGITAR"]

    function tapLearn(key) {
        if (Mixxx.ControllerLearning.active) {
            Mixxx.ControllerLearning.tapUiControl("[DMX]", key);
            return true;
        }
        return false;
    }

    function filteredScenes() {
        const all = Mixxx.Dmx.scenes || [];
        if (root.selectedCategory === "Todas")
            return all;
        return all.filter(s => s.category === root.selectedCategory);
    }

    function activeSceneName() {
        const all = Mixxx.Dmx.scenes || [];
        const idx = Mixxx.Dmx.activeSceneIndex;
        if (idx >= 0 && idx < all.length)
            return all[idx].name;
        return "Manual";
    }

    color: bgRack
    clip: true

    // Compact reusable button helper inside the rack
    component RackBtn: Rectangle {
        id: rb
        property string label: ""
        property color bgColor: root.bgBtnIdle
        property color borderColor: root.borderIdle
        property color fgColor: root.textPrimary
        property color swatchColor: "transparent"
        property bool showSwatch: false
        property int fontPx: 9
        property string midiKey: ""
        signal clicked()

        radius: 6
        color: rbMouse.pressed ? Qt.lighter(bgColor, 1.35) : bgColor
        border.color: borderColor
        border.width: 1
        implicitHeight: 24
        implicitWidth: Math.max(40, rbRow.implicitWidth + 14)

        RowLayout {
            id: rbRow
            anchors.centerIn: parent
            spacing: 4
            Rectangle {
                visible: rb.showSwatch
                width: 9; height: 9; radius: 2
                color: rb.swatchColor
                border.color: "#66FFFFFF"
                border.width: 1
            }
            Text {
                text: rb.label
                color: rb.fgColor
                font.bold: true
                font.pixelSize: rb.fontPx
                elide: Text.ElideRight
            }
        }
        MouseArea {
            id: rbMouse
            anchors.fill: parent
            onClicked: {
                if (rb.midiKey.length > 0 && root.tapLearn(rb.midiKey))
                    return;
                rb.clicked();
            }
        }
    }

    // Small technical priority badge (1..6)
    component PriBadge: Rectangle {
        property string num: "1"
        width: 15; height: 15; radius: 4
        color: "#1F2430"
        border.color: "#2E3A4A"; border.width: 1
        Text { anchors.centerIn: parent; text: num; color: root.accentCyan; font.bold: true; font.pixelSize: 9 }
    }

    // Independent motor axis card (PAN / TILT 1 / TILT 2)
    component AxisCard: Rectangle {
        id: ac
        property string prefix: "pan"
        property string title: "PAN (CH 1)"
        property color accent: root.accentCyan
        property real maxDeg: 540
        property bool linkedFollow: false
        property string followLabel: ""

        readonly property int mode: st[prefix + "_mode"] !== undefined ? st[prefix + "_mode"] : 0
        readonly property real deg: st[prefix + "_deg"] !== undefined ? st[prefix + "_deg"] : 45
        readonly property int beatsIdx: st[prefix + "_beats"] !== undefined ? st[prefix + "_beats"] : 4
        readonly property int dir: st[prefix + "_dir"] !== undefined ? st[prefix + "_dir"] : 0
        readonly property string tgt: st[prefix + "_target"] || ""

        radius: 6
        color: root.bgCard
        border.color: root.borderPanel
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Text {
                    color: ac.accent; font.bold: true; font.pixelSize: 10
                    text: ac.title
                }
                Item { Layout.fillWidth: true }
                Text {
                    color: ac.linkedFollow ? "#82B1FF" : root.textMuted
                    font.pixelSize: 9; font.family: "monospace"
                    text: ac.linkedFollow
                          ? ac.followLabel
                          : (Math.round(ac.deg) + "° · " + (root.beatLabels[ac.beatsIdx] || "4B") + (ac.tgt ? " · " + ac.tgt : ""))
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 3
                opacity: ac.linkedFollow ? 0.45 : 1.0
                Repeater {
                    model: root.modeLabels
                    RackBtn {
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        fontPx: 8
                        label: modelData
                        bgColor: ac.mode === index ? Qt.rgba(ac.accent.r, ac.accent.g, ac.accent.b, 0.22) : root.bgBtnIdle
                        borderColor: ac.mode === index ? ac.accent : root.borderIdle
                        fgColor: ac.mode === index ? ac.accent : root.textMuted
                        midiKey: ac.prefix + "_mode"
                        onClicked: Mixxx.Dmx.setLightingParam(ac.prefix + "_mode", index)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                opacity: ac.linkedFollow ? 0.45 : 1.0

                Slider {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 20
                    from: 5; to: ac.maxDeg; stepSize: 5
                    value: Math.max(5, Math.min(ac.maxDeg, ac.deg))
                    onPressedChanged: if (pressed) root.tapLearn(ac.prefix + "_deg")
                    onMoved: Mixxx.Dmx.setLightingParam(ac.prefix + "_deg", value)
                }
                RackBtn {
                    Layout.preferredHeight: 22; Layout.preferredWidth: 40; fontPx: 8
                    label: root.beatLabels[ac.beatsIdx] || "4B"
                    borderColor: ac.accent
                    fgColor: ac.accent
                    midiKey: ac.prefix + "_beats"
                    onClicked: Mixxx.Dmx.cycleLightingParam(ac.prefix + "_beats", 8)
                }
                RackBtn {
                    Layout.preferredHeight: 22; Layout.preferredWidth: 42; fontPx: 8
                    label: ac.dir === 1 ? "INV" : "NORM"
                    bgColor: ac.dir === 1 ? "#3B141B" : root.bgBtnIdle
                    borderColor: ac.dir === 1 ? root.accentRed : root.borderIdle
                    fgColor: ac.dir === 1 ? "#FF8A9A" : root.textPrimary
                    midiKey: ac.prefix + "_dir"
                    onClicked: Mixxx.Dmx.setLightingParam(ac.prefix + "_dir", ac.dir === 1 ? 0 : 1)
                }
                RackBtn {
                    Layout.preferredHeight: 22; Layout.preferredWidth: 56; fontPx: 8
                    label: ac.tgt.length > 0 ? ac.tgt : "LIBRE"
                    borderColor: ac.tgt.length > 0 ? root.accentYellow : root.borderIdle
                    fgColor: ac.tgt.length > 0 ? root.accentYellow : root.textMuted
                    midiKey: ac.prefix + "_target"
                    onClicked: Mixxx.Dmx.cycleVenueTarget(ac.prefix)
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 5

        // 1. MASTER TOP BAR
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumHeight: 30
            Layout.preferredHeight: 30
            Layout.maximumHeight: 30
            spacing: 5

            Image {
                Layout.preferredHeight: 22; Layout.preferredWidth: 22
                source: "qrc:/images/branding/dosindividuos_icon.svg"
                fillMode: Image.PreserveAspectFit
            }

            Rectangle {
                Layout.preferredHeight: 22; Layout.preferredWidth: 22
                radius: 11
                color: Mixxx.Dmx.blackout ? "#000000" : Mixxx.Dmx.liveColor
                border.color: Mixxx.Dmx.livePlatinum ? "#FFFFFF" : "#3C4252"
                border.width: 2
            }

            RackBtn {
                readonly property bool isOn: (st.scene_free_mode !== undefined ? st.scene_free_mode : 1) > 0
                Layout.preferredHeight: 26; Layout.preferredWidth: 116; fontPx: 10
                label: isOn ? "SHOW MASTER: ON" : "SHOW MASTER: OFF"
                bgColor: isOn ? root.accentGreen : root.accentRed
                borderColor: isOn ? "#80FFC4" : "#FF8A9A"
                fgColor: isOn ? "#000000" : "#FFFFFF"
                midiKey: "show_master"
                onClicked: Mixxx.Dmx.setLightingParam("scene_free_mode", isOn ? 0 : 1)
            }

            RackBtn {
                Layout.preferredHeight: 26; Layout.preferredWidth: 82; fontPx: 9
                label: Mixxx.Dmx.connected ? "uDMX OK" : "uDMX USB"
                bgColor: Mixxx.Dmx.connected ? "#0D3B26" : root.bgBtnIdle
                borderColor: Mixxx.Dmx.connected ? root.accentGreen : root.borderIdle
                fgColor: Mixxx.Dmx.connected ? root.accentGreen : root.textPrimary
                onClicked: Mixxx.Dmx.connected ? Mixxx.Dmx.disconnectUdmx() : Mixxx.Dmx.connectUdmx()
            }

            TextField {
                id: pcIpInput
                Layout.preferredWidth: 96; Layout.preferredHeight: 26
                text: Mixxx.Dmx.pcHost
                placeholderText: "192.168.0.x"
                color: root.textPrimary
                font.pixelSize: 9
                padding: 4
                background: Rectangle {
                    color: root.bgPanel
                    border.color: Mixxx.Dmx.wsConnected ? root.accentCyan : root.borderIdle
                    radius: 6
                }
            }

            RackBtn {
                Layout.preferredHeight: 26; Layout.preferredWidth: 68; fontPx: 9
                label: Mixxx.Dmx.wsConnected ? "WS OK" : "WS :9999"
                bgColor: Mixxx.Dmx.wsConnected ? "#003B46" : root.bgBtnIdle
                borderColor: Mixxx.Dmx.wsConnected ? root.accentCyan : root.borderIdle
                fgColor: Mixxx.Dmx.wsConnected ? root.accentCyan : root.textPrimary
                onClicked: Mixxx.Dmx.wsConnected ? Mixxx.Dmx.disconnectPcWs() : Mixxx.Dmx.connectPcWs(pcIpInput.text)
            }

            RackBtn {
                readonly property bool parked: (st.motors_parked || 0) > 0
                Layout.preferredHeight: 26; Layout.preferredWidth: 108; fontPx: 9
                label: parked ? "REANUDAR MOT" : "PARAR MOTORES"
                bgColor: parked ? root.bgBtnIdle : "#4A2400"
                borderColor: parked ? root.borderIdle : root.accentAmber
                fgColor: parked ? root.textPrimary : "#FFB74D"
                midiKey: "park_motors"
                onClicked: Mixxx.Dmx.parkMotors()
            }

            RackBtn {
                Layout.preferredHeight: 26; Layout.preferredWidth: 74; fontPx: 9
                label: "BLACKOUT"
                bgColor: Mixxx.Dmx.blackout ? root.accentRed : root.bgBtnIdle
                borderColor: Mixxx.Dmx.blackout ? "#FF8A9A" : root.borderIdle
                fgColor: "#FFFFFF"
                midiKey: "blackout"
                onClicked: Mixxx.Dmx.blackout = !Mixxx.Dmx.blackout
            }

            RackBtn {
                Layout.preferredHeight: 26; Layout.preferredWidth: 52; fontPx: 9
                label: "TEST"
                fgColor: "#9BFF00"
                borderColor: "#4D7A00"
                midiKey: "test_lights"
                onClicked: Mixxx.Dmx.testLights()
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredHeight: 26
                Layout.maximumWidth: 170
                Layout.preferredWidth: Math.min(170, activeScText.implicitWidth + 14)
                radius: 6
                color: "#0B232A"
                border.color: "#8000E5FF"; border.width: 1
                Text {
                    id: activeScText
                    anchors.centerIn: parent
                    width: Math.min(154, implicitWidth)
                    text: root.activeSceneName()
                    color: root.accentCyan
                    font.bold: true; font.pixelSize: 9
                    elide: Text.ElideRight
                }
            }

            RackBtn {
                Layout.preferredHeight: 26; Layout.preferredWidth: 62; fontPx: 9
                label: "CERRAR"
                onClicked: root.closeRequested()
            }
        }

        // 2. TWO-TAB BAR (strictly fixed height so it never steals space from controls)
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.minimumHeight: 28
            Layout.preferredHeight: 28
            Layout.maximumHeight: 28
            spacing: 6

            RackBtn {
                Layout.fillWidth: true; Layout.fillHeight: false
                Layout.minimumHeight: 28; Layout.preferredHeight: 28; Layout.maximumHeight: 28
                fontPx: 10
                label: "1. CONTROL EN VIVO (EQ · DIMMER · BEAT · FX · MOTORES 3-EJES)"
                bgColor: root.activeTab === 0 ? "#003B46" : root.bgBtnIdle
                borderColor: root.activeTab === 0 ? root.accentCyan : root.borderIdle
                fgColor: root.activeTab === 0 ? root.accentCyan : root.textPrimary
                onClicked: root.activeTab = 0
            }
            RackBtn {
                Layout.fillWidth: true; Layout.fillHeight: false
                Layout.minimumHeight: 28; Layout.preferredHeight: 28; Layout.maximumHeight: 28
                fontPx: 10
                label: "2. ESCENAS & SALON (" + (Mixxx.Dmx.scenes || []).length + " ESCENAS · PUNTOS · MP3)"
                bgColor: root.activeTab === 1 ? "#003B46" : root.bgBtnIdle
                borderColor: root.activeTab === 1 ? root.accentCyan : root.borderIdle
                fgColor: root.activeTab === 1 ? root.accentCyan : root.textPrimary
                onClicked: root.activeTab = 1
            }
        }

        // 3. TAB 1 — CONTROL EN VIVO (3 COLUMNS + LIVE PRIORITY STRIP)
        ColumnLayout {
            visible: root.activeTab === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 5

                // COL 1: COLOR & BEAT
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1
                    clip: true
                    radius: 8; color: root.bgPanel; border.color: root.borderPanel; border.width: 1

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 6; spacing: 5

                        // EQ COLOR CARD
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumHeight: 118
                            Layout.preferredHeight: 118
                            Layout.maximumHeight: 126
                            clip: true
                            radius: 6; color: root.bgCard; border.color: root.borderPanel; border.width: 1

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 6; spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    PriBadge { num: "2" }
                                    Text {
                                        color: root.accentCyan; font.bold: true; font.pixelSize: 10
                                        text: "EQ COLOR (D" + Mixxx.Dmx.onAirDeck + " ON AIR)"
                                    }
                                    Item { Layout.fillWidth: true }
                                    RackBtn {
                                        readonly property bool on: (st.eq_tricolor_active !== undefined ? st.eq_tricolor_active : 1) > 0
                                        Layout.preferredHeight: 20; Layout.preferredWidth: 82; fontPx: 8
                                        label: on ? "EQ COLOR: ON" : "EQ COLOR: OFF"
                                        bgColor: on ? "#003B46" : root.bgBtnIdle
                                        borderColor: on ? root.accentCyan : root.borderIdle
                                        fgColor: on ? root.accentCyan : root.textMuted
                                        midiKey: "eq_color"
                                        onClicked: Mixxx.Dmx.setLightingParam("eq_tricolor_active", on ? 0 : 1)
                                    }
                                }

                                // Neutral ON/OFF toggles (no misleading colors)
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Repeater {
                                        model: [
                                            { label: "LOW", key: "band_low_active", midi: "band_low" },
                                            { label: "MID", key: "band_mid_active", midi: "band_mid" },
                                            { label: "HIGH", key: "band_high_active", midi: "band_high" }
                                        ]
                                        RackBtn {
                                            required property var modelData
                                            readonly property bool on: (st[modelData.key] !== undefined ? st[modelData.key] : 0) > 0
                                            Layout.fillWidth: true; Layout.preferredHeight: 26; fontPx: 9
                                            label: modelData.label + (on ? ": ON" : ": OFF")
                                            bgColor: on ? "#1F3A3D" : root.bgBtnIdle
                                            borderColor: on ? root.accentCyan : root.borderIdle
                                            fgColor: on ? "#FFFFFF" : root.textMuted
                                            midiKey: modelData.midi
                                            onClicked: Mixxx.Dmx.setLightingParam(modelData.key, on ? 0 : 1)
                                        }
                                    }
                                }

                                // Real per-band color pickers
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Repeater {
                                        model: [
                                            { prefix: "L: ", key: "color_low", midi: "color_low", def: 0 },
                                            { prefix: "M: ", key: "color_mid", midi: "color_mid", def: 2 },
                                            { prefix: "H: ", key: "color_high", midi: "color_high", def: 4 }
                                        ]
                                        RackBtn {
                                            required property var modelData
                                            readonly property int cIdx: st[modelData.key] !== undefined ? st[modelData.key] : modelData.def
                                            Layout.fillWidth: true; Layout.preferredHeight: 26; fontPx: 8
                                            showSwatch: true
                                            swatchColor: root.colorHexes[cIdx] || "#FFFFFF"
                                            label: modelData.prefix + (root.colorNames[cIdx] || "ROJO")
                                            midiKey: modelData.midi
                                            onClicked: Mixxx.Dmx.cycleLightingParam(modelData.key, 9)
                                        }
                                    }
                                }

                                // Live 3-band meters
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 2; color: "#20242E"
                                        Rectangle { width: parent.width * Mixxx.Dmx.liveEqLow; height: parent.height; radius: 2; color: root.colorHexes[st.color_low || 0] }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 2; color: "#20242E"
                                        Rectangle { width: parent.width * Mixxx.Dmx.liveEqMid; height: parent.height; radius: 2; color: root.colorHexes[st.color_mid !== undefined ? st.color_mid : 2] }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; Layout.preferredHeight: 5; radius: 2; color: "#20242E"
                                        Rectangle { width: parent.width * Mixxx.Dmx.liveEqHigh; height: parent.height; radius: 2; color: root.colorHexes[st.color_high !== undefined ? st.color_high : 4] }
                                    }
                                }
                            }
                        }

                        // BEAT SYNC & LASER CARD
                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            radius: 6; color: root.bgCard; border.color: root.borderPanel; border.width: 1

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 6; spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    PriBadge { num: "2" }
                                    Text { color: root.accentGreen; font.bold: true; font.pixelSize: 10; text: "BEAT SYNC & LASER" }
                                    Item { Layout.fillWidth: true }
                                    RackBtn {
                                        readonly property bool isAudio: (st.rhythm_source || 0) === 1
                                        Layout.preferredHeight: 20; Layout.preferredWidth: 92; fontPx: 8
                                        label: isAudio ? "FUENTE: AUDIO" : "FUENTE: GRID"
                                        bgColor: "#0D3B26"; borderColor: root.accentGreen; fgColor: root.accentGreen
                                        midiKey: "rhythm_audio"
                                        onClicked: Mixxx.Dmx.setLightingParam("rhythm_source", isAudio ? 0 : 1)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 3
                                    Text { color: root.textMuted; font.bold: true; font.pixelSize: 8; text: "CADA:" }
                                    Repeater {
                                        model: [
                                            { label: "1B", idx: 3 },
                                            { label: "2B", idx: 4 },
                                            { label: "4B", idx: 5 },
                                            { label: "8B", idx: 6 },
                                            { label: "16B", idx: 7 }
                                        ]
                                        RackBtn {
                                            required property var modelData
                                            readonly property bool sel: (st.beat_divider !== undefined ? st.beat_divider : 4) === modelData.idx
                                            Layout.fillWidth: true; Layout.preferredHeight: 24; fontPx: 8
                                            label: modelData.label
                                            bgColor: sel ? "#003B46" : root.bgBtnIdle
                                            borderColor: sel ? root.accentCyan : root.borderIdle
                                            fgColor: sel ? root.accentCyan : root.textPrimary
                                            midiKey: "beat_divider"
                                            onClicked: Mixxx.Dmx.setLightingParam("beat_divider", modelData.idx)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { color: root.textMuted; font.bold: true; font.pixelSize: 8; text: "CABEZA RITMICA (rotan por beat):" }
                                    Item { Layout.fillWidth: true }
                                    RackBtn {
                                        readonly property bool on: (st.flash_heads_enabled !== undefined ? st.flash_heads_enabled : 1) > 0
                                        Layout.preferredHeight: 18; Layout.preferredWidth: 46; fontPx: 8
                                        label: on ? "ON" : "OFF"
                                        bgColor: on ? "#003B46" : root.bgBtnIdle
                                        borderColor: on ? root.accentCyan : root.borderIdle
                                        fgColor: on ? root.accentCyan : root.textMuted
                                        midiKey: "flash_heads"
                                        onClicked: Mixxx.Dmx.setLightingParam("flash_heads_enabled", on ? 0 : 1)
                                    }
                                }

                                // Multi-color beat cycle selector (9 colors)
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 5; rowSpacing: 3; columnSpacing: 3
                                    Repeater {
                                        model: 9
                                        RackBtn {
                                            required property int index
                                            readonly property int mask: st.beat_colors_mask !== undefined ? st.beat_colors_mask : 16
                                            readonly property bool on: (mask & (1 << index)) !== 0
                                            Layout.fillWidth: true; Layout.preferredHeight: 24; fontPx: 8
                                            showSwatch: true
                                            swatchColor: root.colorHexes[index]
                                            label: root.colorShort[index]
                                            opacity: on ? 1.0 : 0.42
                                            borderColor: on ? root.colorHexes[index] : root.borderIdle
                                            midiKey: "beat_color_" + (index + 1)
                                            onClicked: Mixxx.Dmx.toggleBeatColor(index)
                                        }
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    RackBtn {
                                        readonly property bool on: (st.flash_laser_red_enabled || 0) > 0
                                        Layout.fillWidth: true; Layout.preferredHeight: 26; fontPx: 9
                                        showSwatch: true; swatchColor: root.accentRed
                                        label: on ? "LASER R: ON" : "LASER R: OFF"
                                        bgColor: on ? "#3B141B" : root.bgBtnIdle
                                        borderColor: on ? root.accentRed : root.borderIdle
                                        fgColor: on ? "#FF8A9A" : root.textMuted
                                        midiKey: "laser_red"
                                        onClicked: Mixxx.Dmx.setLightingParam("flash_laser_red_enabled", on ? 0 : 1)
                                    }
                                    RackBtn {
                                        readonly property bool on: (st.flash_laser_green_enabled || 0) > 0
                                        Layout.fillWidth: true; Layout.preferredHeight: 26; fontPx: 9
                                        showSwatch: true; swatchColor: root.accentGreen
                                        label: on ? "LASER G: ON" : "LASER G: OFF"
                                        bgColor: on ? "#0D3B26" : root.bgBtnIdle
                                        borderColor: on ? root.accentGreen : root.borderIdle
                                        fgColor: on ? root.accentGreen : root.textMuted
                                        midiKey: "laser_green"
                                        onClicked: Mixxx.Dmx.setLightingParam("flash_laser_green_enabled", on ? 0 : 1)
                                    }
                                }
                            }
                        }
                    }
                }

                // COL 2: DIMMER & FX RULES
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1
                    clip: true
                    radius: 8; color: root.bgPanel; border.color: root.borderPanel; border.width: 1

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 6; spacing: 5

                        // DIMMER MULTIPLICATIVO
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            Layout.minimumHeight: 132
                            Layout.preferredHeight: 134
                            Layout.maximumHeight: 142
                            clip: true
                            radius: 6; color: root.bgCard; border.color: root.borderPanel; border.width: 1

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 6; spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    PriBadge { num: "3" }
                                    Text { color: root.accentYellow; font.bold: true; font.pixelSize: 10; text: "DIMMER (MASTER x VOL x EQ x PULSO)" }
                                    Item { Layout.fillWidth: true }
                                    Text { color: root.accentGreen; font.bold: true; font.pixelSize: 9; font.family: "monospace"; text: Math.round(Mixxx.Dmx.liveDimmer * 100) + "%" }
                                }

                                RowLayout {
                                    Layout.fillWidth: true; spacing: 3
                                    Repeater {
                                        model: [
                                            { label: "VOL", key: "vol_dimmer_enabled", midi: "vol_dimmer", col: root.accentCyan },
                                            { label: "DIM EQ", key: "dimmer_eq_dominant", midi: "dim_eq", col: root.accentCyan },
                                            { label: "PULSO", key: "beat_transient_enabled", midi: "beat_pulse", col: root.accentAmber },
                                            { label: "DUCK", key: "invert_duck_active", midi: "duck_invert", col: root.accentYellow }
                                        ]
                                        RackBtn {
                                            required property var modelData
                                            readonly property bool on: (st[modelData.key] || 0) > 0
                                            Layout.fillWidth: true; Layout.preferredHeight: 24; fontPx: 8
                                            label: modelData.label === "DUCK" ? (on ? "DUCK: INV" : "DUCK: NORM") : (modelData.label + (on ? ": ON" : ": OFF"))
                                            bgColor: on ? Qt.rgba(modelData.col.r, modelData.col.g, modelData.col.b, 0.2) : root.bgBtnIdle
                                            borderColor: on ? modelData.col : root.borderIdle
                                            fgColor: on ? modelData.col : root.textMuted
                                            midiKey: modelData.midi
                                            onClicked: Mixxx.Dmx.setLightingParam(modelData.key, on ? 0 : 1)
                                        }
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true; columns: 2; columnSpacing: 8; rowSpacing: 2
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 0
                                        Text { color: root.accentCyan; font.bold: true; font.pixelSize: 8; text: "MASTER: " + Math.round((st.master_dimmer !== undefined ? st.master_dimmer : 1) * 100) + "%" }
                                        Slider {
                                            Layout.fillWidth: true; Layout.preferredHeight: 22; from: 0; to: 1
                                            value: st.master_dimmer !== undefined ? st.master_dimmer : 1
                                            onPressedChanged: if (pressed) root.tapLearn("master_dimmer")
                                            onMoved: Mixxx.Dmx.setLightingParam("master_dimmer", value)
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 0
                                        Text { color: root.accentAmber; font.bold: true; font.pixelSize: 8; text: "PUMP: " + Math.round((st.pump_depth !== undefined ? st.pump_depth : 0.55) * 100) + "%" }
                                        Slider {
                                            Layout.fillWidth: true; Layout.preferredHeight: 22; from: 0; to: 1
                                            value: st.pump_depth !== undefined ? st.pump_depth : 0.55
                                            onPressedChanged: if (pressed) root.tapLearn("pump_depth")
                                            onMoved: Mixxx.Dmx.setLightingParam("pump_depth", value)
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 0
                                        Text { color: root.accentGreen; font.bold: true; font.pixelSize: 8; text: "DIM MIN: " + Math.round((st.dimmer_min !== undefined ? st.dimmer_min : 0.15) * 100) + "%" }
                                        Slider {
                                            Layout.fillWidth: true; Layout.preferredHeight: 22; from: 0; to: 1
                                            value: st.dimmer_min !== undefined ? st.dimmer_min : 0.15
                                            onPressedChanged: if (pressed) root.tapLearn("dimmer_min")
                                            onMoved: Mixxx.Dmx.setLightingParam("dimmer_min", value)
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 0
                                        Text { color: root.accentGreen; font.bold: true; font.pixelSize: 8; text: "DIM MAX: " + Math.round((st.dimmer_max !== undefined ? st.dimmer_max : 1) * 100) + "%" }
                                        Slider {
                                            Layout.fillWidth: true; Layout.preferredHeight: 22; from: 0; to: 1
                                            value: st.dimmer_max !== undefined ? st.dimmer_max : 1
                                            onPressedChanged: if (pressed) root.tapLearn("dimmer_max")
                                            onMoved: Mixxx.Dmx.setLightingParam("dimmer_max", value)
                                        }
                                    }
                                }
                            }
                        }

                        // FX RULES + REAL STROBE CH6
                        Rectangle {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            radius: 6; color: root.bgCard; border.color: root.borderPanel; border.width: 1

                            ColumnLayout {
                                anchors.fill: parent; anchors.margins: 6; spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    PriBadge { num: "4" }
                                    Text { color: root.accentAmber; font.bold: true; font.pixelSize: 10; text: "REGLAS FX -> DMX" }
                                    Item { Layout.fillWidth: true }
                                    RackBtn {
                                        readonly property bool on: (st.fx_reactive_enabled !== undefined ? st.fx_reactive_enabled : 1) > 0
                                        Layout.preferredHeight: 19; Layout.preferredWidth: 42; fontPx: 8
                                        label: on ? "ON" : "OFF"
                                        borderColor: on ? root.accentAmber : root.borderIdle
                                        fgColor: on ? root.accentAmber : root.textMuted
                                        midiKey: "fx_reactive"
                                        onClicked: Mixxx.Dmx.setLightingParam("fx_reactive_enabled", on ? 0 : 1)
                                    }
                                    RackBtn {
                                        Layout.preferredHeight: 19; Layout.preferredWidth: 56; fontPx: 8
                                        label: "+ REGLA"
                                        borderColor: root.accentGreen; fgColor: root.accentGreen
                                        onClicked: Mixxx.Dmx.addFxRule("FX1", "echo")
                                    }
                                }

                                ListView {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    clip: true; spacing: 3
                                    model: Mixxx.Dmx.fxRules || []
                                    delegate: Rectangle {
                                        required property var modelData
                                        required property int index
                                        width: ListView.view.width; height: 28; radius: 5
                                        color: "#14171D"; border.color: "#262C38"; border.width: 1

                                        RowLayout {
                                            anchors.fill: parent; anchors.margins: 4; spacing: 3
                                            RackBtn {
                                                Layout.preferredHeight: 20; Layout.preferredWidth: 46; fontPx: 8
                                                label: modelData.source || "FX1"
                                                fgColor: (modelData.source === "FILTER") ? root.accentCyan : root.accentAmber
                                                onClicked: {
                                                    const srcs = ["FILTER", "FX1", "FX2", "FX3", "FX4"];
                                                    const i = (srcs.indexOf(modelData.source) + 1) % srcs.length;
                                                    Mixxx.Dmx.updateFxRule(index, "source", srcs[i]);
                                                }
                                            }
                                            RackBtn {
                                                Layout.fillWidth: true; Layout.preferredHeight: 20; fontPx: 7
                                                readonly property int bi: Math.max(0, root.fxBehaviors.indexOf(modelData.behavior || "tint"))
                                                label: root.fxBehaviorLabels[bi]
                                                onClicked: {
                                                    const ni = (bi + 1) % root.fxBehaviors.length;
                                                    Mixxx.Dmx.updateFxRule(index, "behavior", root.fxBehaviors[ni]);
                                                }
                                            }
                                            Repeater {
                                                model: [
                                                    { t: "C", k: "color" },
                                                    { t: "D", k: "dimmer" },
                                                    { t: "M", k: "motor" },
                                                    { t: "S", k: "strobe" },
                                                    { t: "L", k: "laser" }
                                                ]
                                                RackBtn {
                                                    required property var modelData
                                                    readonly property bool on: (parent.parent.modelData[modelData.k] || 0) > 0
                                                    Layout.preferredHeight: 20; Layout.preferredWidth: 20; fontPx: 8
                                                    label: modelData.t
                                                    bgColor: on ? "#003B46" : root.bgBtnIdle
                                                    borderColor: on ? root.accentCyan : root.borderIdle
                                                    fgColor: on ? root.accentCyan : "#5C6475"
                                                    onClicked: Mixxx.Dmx.updateFxRule(index, modelData.k, on ? 0 : 1)
                                                }
                                            }
                                            RackBtn {
                                                Layout.preferredHeight: 20; Layout.preferredWidth: 20; fontPx: 9
                                                label: "X"
                                                fgColor: root.accentRed
                                                onClicked: Mixxx.Dmx.removeFxRule(index)
                                            }
                                        }
                                    }
                                }

                                // Real Strobe CH 6
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.borderPanel }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    PriBadge { num: "5" }
                                    Text {
                                        color: root.accentYellow; font.bold: true; font.pixelSize: 9
                                        text: "STROBE REAL (CH 6): " + Math.round((st.strobe_rate || 0) * 100) + "%"
                                    }
                                    Slider {
                                        Layout.fillWidth: true; Layout.preferredHeight: 22
                                        from: 0; to: 1; value: st.strobe_rate || 0
                                        onPressedChanged: if (pressed) root.tapLearn("strobe_rate")
                                        onMoved: Mixxx.Dmx.setLightingParam("strobe_rate", value)
                                    }
                                }
                            }
                        }
                    }
                }

                // COL 3: 3-AXIS INDEPENDENT MOTORS
                Rectangle {
                    Layout.fillWidth: true; Layout.fillHeight: true; Layout.preferredWidth: 1
                    clip: true
                    radius: 8; color: root.bgPanel; border.color: root.borderPanel; border.width: 1

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 6; spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            PriBadge { num: "1" }
                            Text { color: root.accentCyan; font.bold: true; font.pixelSize: 10; text: "MOTORES 3-EJES (BPM · CH 4)" }
                            Item { Layout.fillWidth: true }
                            RackBtn {
                                readonly property int lk: st.tilt_link !== undefined ? st.tilt_link : 2
                                Layout.preferredHeight: 20; Layout.preferredWidth: 104; fontPx: 8
                                label: "TILT 1-2: " + (["LIBRE", "IGUAL", "OPUESTO"][lk] || "OPUESTO")
                                bgColor: lk === 0 ? root.bgBtnIdle : "#10254A"
                                borderColor: lk === 0 ? root.borderIdle : root.accentBlue
                                fgColor: lk === 0 ? root.textPrimary : "#82B1FF"
                                midiKey: "tilt_link"
                                onClicked: Mixxx.Dmx.cycleLightingParam("tilt_link", 3)
                            }
                        }

                        AxisCard {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            prefix: "pan"; title: "PAN (CH 1)"; accent: root.accentCyan; maxDeg: 540
                        }
                        AxisCard {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            prefix: "tilt1"; title: "TILT 1 (CH 2)"; accent: root.accentGreen; maxDeg: 270
                        }
                        AxisCard {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            readonly property int lk: st.tilt_link !== undefined ? st.tilt_link : 2
                            prefix: "tilt2"; title: "TILT 2 (CH 3)"; accent: root.accentAmber; maxDeg: 270
                            linkedFollow: lk !== 0
                            followLabel: lk === 1 ? "SIGUE TILT 1 (IGUAL)" : "SIGUE TILT 1 (OPUESTO)"
                        }
                    }
                }
            }

            // LIVE PRIORITY HIERARCHY BAR (1 -> 6)
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: 24
                Layout.preferredHeight: 24
                Layout.maximumHeight: 24
                clip: true
                radius: 6
                color: root.bgCard
                border.color: Mixxx.Dmx.livePriorityLevel >= 6 ? root.accentRed : root.borderPanel
                border.width: 1

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 5
                    Text { color: root.textMuted; font.bold: true; font.pixelSize: 8; text: "JERARQUIA:" }
                    Repeater {
                        model: [
                            { lvl: 1, name: "1 ESCENA", col: root.textPrimary },
                            { lvl: 2, name: "2 EQ/BEAT", col: root.accentCyan },
                            { lvl: 3, name: "3 DIMMER", col: root.accentYellow },
                            { lvl: 4, name: "4 FX", col: root.accentAmber },
                            { lvl: 5, name: "5 HOTCUE/STR", col: "#FFB74D" },
                            { lvl: 6, name: "6 BLACKOUT", col: root.accentRed }
                        ]
                        Rectangle {
                            required property var modelData
                            readonly property bool active: Mixxx.Dmx.livePriorityLevel >= modelData.lvl
                            Layout.preferredHeight: 16
                            Layout.preferredWidth: pLbl.implicitWidth + 10
                            radius: 4
                            color: active ? Qt.rgba(modelData.col.r, modelData.col.g, modelData.col.b, 0.24) : root.bgBtnIdle
                            Text { id: pLbl; anchors.centerIn: parent; text: modelData.name; color: active ? modelData.col : "#6A7282"; font.bold: true; font.pixelSize: 8 }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        color: Mixxx.Dmx.livePriorityLevel >= 6 ? root.accentRed : root.accentGreen
                        font.bold: true; font.pixelSize: 9; font.family: "monospace"
                        text: Mixxx.Dmx.liveWinnerSummary
                    }
                }
            }
        }

        // 4. TAB 2 — ESCENAS & SALÓN
        ColumnLayout {
            visible: root.activeTab === 1
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 5

            // Toolbar
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: 28
                Layout.preferredHeight: 28
                Layout.maximumHeight: 28
                spacing: 4
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 58; fontPx: 9; label: "PREV"
                    fgColor: root.accentCyan; midiKey: "scene_prev"
                    onClicked: Mixxx.Dmx.triggerScene(Math.max(0, Mixxx.Dmx.activeSceneIndex - 1))
                }
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 58; fontPx: 9; label: "NEXT"
                    fgColor: root.accentCyan; midiKey: "scene_next"
                    onClicked: Mixxx.Dmx.triggerScene(Math.min((Mixxx.Dmx.scenes || []).length - 1, Mixxx.Dmx.activeSceneIndex + 1))
                }
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 82; fontPx: 9; label: "CAPTURAR"
                    bgColor: "#0D3B26"; borderColor: root.accentGreen; fgColor: root.accentGreen
                    midiKey: "capture_scene"
                    onClicked: Mixxx.Dmx.captureCurrentScene()
                }
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 82; fontPx: 9; label: "RENOMBRAR"
                    fgColor: root.accentAmber
                    onClicked: { renameField.text = root.activeSceneName(); renamePopup.open(); }
                }
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 70; fontPx: 9; label: "+ NUEVA"
                    fgColor: root.accentGreen
                    onClicked: Mixxx.Dmx.createNewScene("")
                }
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 66; fontPx: 9; label: "BORRAR"
                    fgColor: root.accentRed
                    onClicked: Mixxx.Dmx.deleteCurrentScene()
                }
                RackBtn {
                    readonly property bool hasScene: Mixxx.Dmx.activeSceneIndex >= 0
                    Layout.preferredHeight: 26; Layout.preferredWidth: 78; fontPx: 9; label: "DETENER"
                    bgColor: hasScene ? "#3B141B" : root.bgBtnIdle
                    borderColor: hasScene ? root.accentRed : root.borderIdle
                    fgColor: hasScene ? "#FF8A9A" : root.textMuted
                    midiKey: "stop_scene"
                    onClicked: Mixxx.Dmx.stopScene()
                }

                Item { Layout.fillWidth: true }

                Text {
                    color: root.textMuted; font.pixelSize: 8; font.family: "monospace"
                    Layout.maximumWidth: 210; elide: Text.ElideRight
                    text: Mixxx.Dmx.trackAssignStatus.length > 0 ? Mixxx.Dmx.trackAssignStatus : "SIDECAR + MP3"
                }
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 42; fontPx: 9
                    label: "D" + root.assignDeck
                    fgColor: root.accentYellow; borderColor: root.accentYellow
                    onClicked: root.assignDeck = root.assignDeck === 1 ? 2 : 1
                }
                RackBtn {
                    Layout.preferredHeight: 26; Layout.preferredWidth: 112; fontPx: 9
                    label: "ASIGNAR A D" + root.assignDeck
                    bgColor: "#003B46"; borderColor: root.accentCyan; fgColor: root.accentCyan
                    midiKey: "assign_deck" + root.assignDeck
                    onClicked: Mixxx.Dmx.assignSceneToDeck(root.assignDeck)
                }
            }

            // Category filter strip
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: 26
                Layout.preferredHeight: 26
                Layout.maximumHeight: 26
                orientation: ListView.Horizontal; spacing: 4; clip: true
                model: ["Todas"].concat(Mixxx.Dmx.sceneCategories || [])
                delegate: RackBtn {
                    required property string modelData
                    readonly property bool sel: root.selectedCategory === modelData
                    height: 24; fontPx: 9
                    label: modelData
                    bgColor: sel ? "#003B46" : root.bgBtnIdle
                    borderColor: sel ? root.accentCyan : root.borderIdle
                    fgColor: sel ? root.accentCyan : root.textPrimary
                    onClicked: root.selectedCategory = modelData
                }
            }

            // 5-column scene grid
            GridView {
                id: sceneGrid
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                cellWidth: Math.floor(width / 5)
                cellHeight: Math.max(46, Math.floor(height / 3))
                model: root.filteredScenes()

                delegate: Item {
                    required property var modelData
                    readonly property bool isCurrent: Mixxx.Dmx.activeSceneIndex === modelData.index
                    width: sceneGrid.cellWidth; height: sceneGrid.cellHeight

                    Rectangle {
                        anchors.fill: parent; anchors.margins: 3; radius: 6
                        color: isCurrent ? "#003B46" : root.bgBtnIdle
                        border.color: isCurrent ? root.accentCyan : root.borderIdle
                        border.width: isCurrent ? 2 : 1

                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 6; spacing: 2
                            RowLayout {
                                Layout.fillWidth: true; spacing: 5
                                Rectangle {
                                    width: 9; height: 9; radius: 2
                                    color: modelData.accent || root.accentCyan
                                    border.color: "#66FFFFFF"; border.width: 1
                                }
                                Text {
                                    Layout.fillWidth: true
                                    color: isCurrent ? "#FFFFFF" : root.textPrimary
                                    font.bold: true; font.pixelSize: 10
                                    elide: Text.ElideRight
                                    text: modelData.name
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                color: root.textMuted; font.pixelSize: 8; font.family: "monospace"
                                elide: Text.ElideRight
                                text: modelData.info || modelData.category || ""
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Mixxx.Dmx.triggerScene(modelData.index)
                        }
                    }
                }
            }

            // Venue Targets calibration strip
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: 34
                Layout.preferredHeight: 34
                Layout.maximumHeight: 34
                clip: true
                radius: 6
                color: root.bgCard; border.color: root.borderPanel; border.width: 1

                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 5
                    readonly property bool isTargetPinned: (st.pan_mode === 0 && st.tilt1_mode === 0 && st.tilt2_mode === 0 &&
                        (st.pan_target || "").length > 0 && st.pan_target === st.tilt1_target && st.pan_target === st.tilt2_target)
                    readonly property string activeTargetName: isTargetPinned ? (st.pan_target || "") : ""
                    Text { color: root.accentYellow; font.bold: true; font.pixelSize: 9; text: "PUNTOS DEL SALON:" }
                    RackBtn {
                        Layout.preferredHeight: 24; Layout.preferredWidth: 92; fontPx: 8
                        label: "LIBRE / ESCENA"
                        bgColor: !parent.isTargetPinned ? "#003B46" : root.bgBtnIdle
                        borderColor: !parent.isTargetPinned ? root.accentCyan : root.borderIdle
                        fgColor: !parent.isTargetPinned ? root.accentCyan : root.textPrimary
                        midiKey: "clear_venue_target"
                        onClicked: Mixxx.Dmx.clearVenueTarget()
                    }
                    Repeater {
                        model: root.targetNames
                        RackBtn {
                            required property string modelData
                            readonly property bool sel: parent.activeTargetName === modelData
                            Layout.preferredHeight: 24; fontPx: 8
                            label: modelData
                            bgColor: sel ? "#3B3300" : root.bgBtnIdle
                            borderColor: sel ? root.accentYellow : root.borderIdle
                            fgColor: sel ? root.accentYellow : root.textPrimary
                            onClicked: {
                                root.selectedTarget = modelData;
                                Mixxx.Dmx.applyVenueTarget(modelData);
                            }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    RackBtn {
                        Layout.preferredHeight: 24; Layout.preferredWidth: 112; fontPx: 9
                        label: "CALIBRAR PUNTO"
                        bgColor: "#4A2400"; borderColor: root.accentAmber; fgColor: "#FFB74D"
                        onClicked: {
                            const pt = (Mixxx.Dmx.venueTargets || ({}))[root.selectedTarget] || { pan: 128, tilt1: 64, tilt2: 64 };
                            calibPan.value = pt.pan;
                            calibT1.value = pt.tilt1;
                            calibT2.value = pt.tilt2;
                            Mixxx.Dmx.setLightingParam("calib_pan", pt.pan);
                            Mixxx.Dmx.setLightingParam("calib_tilt1", pt.tilt1);
                            Mixxx.Dmx.setLightingParam("calib_tilt2", pt.tilt2);
                            Mixxx.Dmx.setLightingParam("calib_active", 1);
                            calibPopup.open();
                        }
                    }
                }
            }
        }
    }

    // Rename scene popup
    Popup {
        id: renamePopup
        modal: true; anchors.centerIn: parent; width: 320; padding: 14
        background: Rectangle { color: root.bgPanel; border.color: root.accentAmber; border.width: 2; radius: 8 }
        ColumnLayout {
            width: parent.width; spacing: 10
            Text { color: root.accentAmber; font.bold: true; font.pixelSize: 12; text: "Renombrar Escena Actual" }
            TextField {
                id: renameField
                Layout.fillWidth: true; color: "#FFFFFF"; placeholderText: "Nuevo nombre..."
                background: Rectangle { color: root.bgRack; border.color: root.borderIdle; radius: 6 }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight; spacing: 8
                RackBtn { Layout.preferredHeight: 30; Layout.preferredWidth: 80; label: "Cancelar"; onClicked: renamePopup.close() }
                RackBtn {
                    Layout.preferredHeight: 30; Layout.preferredWidth: 90
                    bgColor: root.accentAmber; borderColor: root.accentAmber; fgColor: "#000000"; label: "Guardar"
                    onClicked: { Mixxx.Dmx.renameCurrentScene(renameField.text); renamePopup.close(); }
                }
            }
        }
    }

    // Live venue point calibration popup
    Popup {
        id: calibPopup
        modal: true; anchors.centerIn: parent; width: 380; padding: 14
        onClosed: Mixxx.Dmx.setLightingParam("calib_active", 0)
        background: Rectangle { color: root.bgPanel; border.color: root.accentYellow; border.width: 2; radius: 8 }
        ColumnLayout {
            width: parent.width; spacing: 8
            Text { color: root.accentYellow; font.bold: true; font.pixelSize: 12; text: "Calibrar punto: " + root.selectedTarget }
            Text { color: root.textMuted; font.pixelSize: 10; text: "Ajusta los ejes en vivo hasta apuntar al lugar exacto y guarda." }
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.preferredWidth: 68; color: root.accentCyan; font.bold: true; font.pixelSize: 10; text: "PAN: " + Math.round(calibPan.value) }
                Slider { id: calibPan; Layout.fillWidth: true; from: 0; to: 255; stepSize: 1; onMoved: Mixxx.Dmx.setLightingParam("calib_pan", value) }
            }
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.preferredWidth: 68; color: root.accentGreen; font.bold: true; font.pixelSize: 10; text: "TILT 1: " + Math.round(calibT1.value) }
                Slider { id: calibT1; Layout.fillWidth: true; from: 0; to: 255; stepSize: 1; onMoved: Mixxx.Dmx.setLightingParam("calib_tilt1", value) }
            }
            RowLayout {
                Layout.fillWidth: true
                Text { Layout.preferredWidth: 68; color: root.accentAmber; font.bold: true; font.pixelSize: 10; text: "TILT 2: " + Math.round(calibT2.value) }
                Slider { id: calibT2; Layout.fillWidth: true; from: 0; to: 255; stepSize: 1; onMoved: Mixxx.Dmx.setLightingParam("calib_tilt2", value) }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight; spacing: 8
                RackBtn { Layout.preferredHeight: 30; Layout.preferredWidth: 80; label: "Cancelar"; onClicked: calibPopup.close() }
                RackBtn {
                    Layout.preferredHeight: 30; Layout.preferredWidth: 110
                    bgColor: root.accentYellow; borderColor: root.accentYellow; fgColor: "#000000"; label: "Guardar Punto"
                    onClicked: {
                        Mixxx.Dmx.calibrateVenueTarget(root.selectedTarget, Math.round(calibPan.value), Math.round(calibT1.value), Math.round(calibT2.value));
                        calibPopup.close();
                    }
                }
            }
        }
    }
}
