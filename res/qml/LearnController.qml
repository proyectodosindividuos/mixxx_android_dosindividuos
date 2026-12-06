import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Mixxx 1.0 as Mixxx

// Learn controller (Android): makes a mapping by pressing or moving each
// control of a MIDI controller, see QmlControllerLearningProxy. For players
// like CDJs, each one is learned with its own deck, so that two of them can
// be used at once.
Rectangle {
    id: root

    signal closeRequested

    property int deck: 1
    property string waitingFor: ""
    // "group,key" -> description of what was learned
    property var learnedText: ({})
    property string status: ""
    // How the next function learned is played: press (plain), shift1,
    // shift2, long, double or combo, and its modes
    property string trigger: "press"
    property string buttonMode: "auto"
    property string knobMode: "normal"
    property bool led: false
    readonly property bool plainOptions: trigger === "press" && buttonMode === "auto" && knobMode === "normal" && !led

    readonly property string deckGroup: "[Channel" + deck + "]"
    readonly property var sections: [
        {
            "title": qsTr("Transport"),
            "items": [["play", qsTr("Play / pause")], ["cue_default", qsTr("Cue")], ["sync_enabled", qsTr("Sync")], ["keylock", qsTr("Master tempo (key lock)")], ["quantize", qsTr("Quantize")], ["slip_enabled", qsTr("Slip")]]
        },
        {
            "title": qsTr("Tempo and jog"),
            "items": [["rate", qsTr("Tempo fader")], ["rate_temp_up", qsTr("Pitch bend +")], ["rate_temp_down", qsTr("Pitch bend −")], ["rateRange", qsTr("Tempo range")], ["jog", qsTr("Jog wheel (nudge)")], ["beatjump_4_forward", qsTr("Beat jump forward")], ["beatjump_4_backward", qsTr("Beat jump back")]]
        },
        {
            "title": qsTr("Hot cues"),
            "items": [["hotcue_1_activate", "Hot cue A"], ["hotcue_2_activate", "Hot cue B"], ["hotcue_3_activate", "Hot cue C"], ["hotcue_4_activate", "Hot cue D"], ["hotcue_5_activate", "Hot cue E"], ["hotcue_6_activate", "Hot cue F"], ["hotcue_7_activate", "Hot cue G"], ["hotcue_8_activate", "Hot cue H"]]
        },
        {
            "title": qsTr("Loops & Beatjump"),
            "items": [["loop_in", qsTr("Loop in")], ["loop_out", qsTr("Loop out")], ["reloop_toggle", qsTr("Reloop / exit")], ["loop_halve", qsTr("Loop ½")], ["loop_double", qsTr("Loop ×2")], ["beatloop_0.125_toggle", qsTr("Beatloop 1/8")], ["beatloop_0.25_toggle", qsTr("Beatloop 1/4")], ["beatloop_0.5_toggle", qsTr("Beatloop 1/2")], ["beatloop_1_toggle", qsTr("Beatloop 1")], ["beatloop_2_toggle", qsTr("Beatloop 2")], ["beatloop_4_toggle", qsTr("Beatloop 4")], ["beatloop_8_toggle", qsTr("Beatloop 8")], ["beatloop_16_toggle", qsTr("Beatloop 16")], ["beatjump_1_forward", qsTr("Beatjump +1")], ["beatjump_1_backward", qsTr("Beatjump −1")], ["beatjump_8_forward", qsTr("Beatjump +8")], ["beatjump_8_backward", qsTr("Beatjump −8")], ["beatjump_16_forward", qsTr("Beatjump +16")], ["beatjump_16_backward", qsTr("Beatjump −16")]]
        },
        {
            "title": qsTr("Stems (Deck %1)").arg(root.deck),
            "items": [["stem:1:mute", qsTr("Stem 1 (Vocals) Mute")], ["stem:1:volume", qsTr("Stem 1 (Vocals) Volume")], ["stem:2:mute", qsTr("Stem 2 (Drums) Mute")], ["stem:2:volume", qsTr("Stem 2 (Drums) Volume")], ["stem:3:mute", qsTr("Stem 3 (Bass) Mute")], ["stem:3:volume", qsTr("Stem 3 (Bass) Volume")], ["stem:4:mute", qsTr("Stem 4 (Other) Mute")], ["stem:4:volume", qsTr("Stem 4 (Other) Volume")]]
        },
        {
            "title": qsTr("Mixer of the deck"),
            "items": [["volume", qsTr("Channel fader")], ["pregain", qsTr("Trim")], ["pfl", qsTr("Headphones cue")], ["eq_high", qsTr("EQ high")], ["eq_mid", qsTr("EQ mid")], ["eq_low", qsTr("EQ low")], ["filter", qsTr("Filter")]]
        },
        {
            "title": qsTr("Samplers 1–8"),
            "items": [["sampler:1:cue_gotoandplay", qsTr("Sampler 1 Play/Cue")], ["sampler:1:start_stop", qsTr("Sampler 1 Start/Stop")], ["sampler:1:volume", qsTr("Sampler 1 Volume")], ["sampler:2:cue_gotoandplay", qsTr("Sampler 2 Play/Cue")], ["sampler:2:start_stop", qsTr("Sampler 2 Start/Stop")], ["sampler:2:volume", qsTr("Sampler 2 Volume")], ["sampler:3:cue_gotoandplay", qsTr("Sampler 3 Play/Cue")], ["sampler:3:start_stop", qsTr("Sampler 3 Start/Stop")], ["sampler:3:volume", qsTr("Sampler 3 Volume")], ["sampler:4:cue_gotoandplay", qsTr("Sampler 4 Play/Cue")], ["sampler:4:start_stop", qsTr("Sampler 4 Start/Stop")], ["sampler:4:volume", qsTr("Sampler 4 Volume")], ["sampler:5:cue_gotoandplay", qsTr("Sampler 5 Play/Cue")], ["sampler:5:start_stop", qsTr("Sampler 5 Start/Stop")], ["sampler:5:volume", qsTr("Sampler 5 Volume")], ["sampler:6:cue_gotoandplay", qsTr("Sampler 6 Play/Cue")], ["sampler:6:start_stop", qsTr("Sampler 6 Start/Stop")], ["sampler:6:volume", qsTr("Sampler 6 Volume")], ["sampler:7:cue_gotoandplay", qsTr("Sampler 7 Play/Cue")], ["sampler:7:start_stop", qsTr("Sampler 7 Start/Stop")], ["sampler:7:volume", qsTr("Sampler 7 Volume")], ["sampler:8:cue_gotoandplay", qsTr("Sampler 8 Play/Cue")], ["sampler:8:start_stop", qsTr("Sampler 8 Start/Stop")], ["sampler:8:volume", qsTr("Sampler 8 Volume")]]
        },
        {
            "title": qsTr("Samplers 9–16"),
            "items": [["sampler:9:cue_gotoandplay", qsTr("Sampler 9 Play/Cue")], ["sampler:9:volume", qsTr("Sampler 9 Volume")], ["sampler:10:cue_gotoandplay", qsTr("Sampler 10 Play/Cue")], ["sampler:10:volume", qsTr("Sampler 10 Volume")], ["sampler:11:cue_gotoandplay", qsTr("Sampler 11 Play/Cue")], ["sampler:11:volume", qsTr("Sampler 11 Volume")], ["sampler:12:cue_gotoandplay", qsTr("Sampler 12 Play/Cue")], ["sampler:12:volume", qsTr("Sampler 12 Volume")], ["sampler:13:cue_gotoandplay", qsTr("Sampler 13 Play/Cue")], ["sampler:13:volume", qsTr("Sampler 13 Volume")], ["sampler:14:cue_gotoandplay", qsTr("Sampler 14 Play/Cue")], ["sampler:14:volume", qsTr("Sampler 14 Volume")], ["sampler:15:cue_gotoandplay", qsTr("Sampler 15 Play/Cue")], ["sampler:15:volume", qsTr("Sampler 15 Volume")], ["sampler:16:cue_gotoandplay", qsTr("Sampler 16 Play/Cue")], ["sampler:16:volume", qsTr("Sampler 16 Volume")]]
        },
        {
            "title": qsTr("Effect Units 1–4"),
            "items": [["fxu:1:enabled", qsTr("FX Unit 1 On/Off")], ["fxu:1:mix", qsTr("FX Unit 1 Mix")], ["fxu:1:super1", qsTr("FX Unit 1 Super Knob")], ["fxu:1:deck", qsTr("FX Unit 1 → Deck %1").arg(root.deck)], ["fxu:1:eff1_meta", qsTr("FX Unit 1 Effect 1 Knob")], ["fxu:1:eff1_en", qsTr("FX Unit 1 Effect 1 On/Off")], ["fxu:2:enabled", qsTr("FX Unit 2 On/Off")], ["fxu:2:mix", qsTr("FX Unit 2 Mix")], ["fxu:2:super1", qsTr("FX Unit 2 Super Knob")], ["fxu:2:deck", qsTr("FX Unit 2 → Deck %1").arg(root.deck)], ["fxu:2:eff1_meta", qsTr("FX Unit 2 Effect 1 Knob")], ["fxu:2:eff1_en", qsTr("FX Unit 2 Effect 1 On/Off")], ["fxu:3:enabled", qsTr("FX Unit 3 On/Off")], ["fxu:3:mix", qsTr("FX Unit 3 Mix")], ["fxu:3:super1", qsTr("FX Unit 3 Super Knob")], ["fxu:3:deck", qsTr("FX Unit 3 → Deck %1").arg(root.deck)], ["fxu:4:enabled", qsTr("FX Unit 4 On/Off")], ["fxu:4:mix", qsTr("FX Unit 4 Mix")], ["fxu:4:super1", qsTr("FX Unit 4 Super Knob")], ["fxu:4:deck", qsTr("FX Unit 4 → Deck %1").arg(root.deck)]]
        },
        {
            "title": qsTr("Library"),
            "items": [["LoadSelectedTrack", qsTr("Load the selected track")], ["library_browse", qsTr("Browse knob")], ["library_focus", qsTr("Browse press (open / back)")], ["eject", qsTr("Eject")]]
        },
        {
            // "fx:" are controls of the FX Station, the same for every deck
            "title": qsTr("FX Station"),
            "items": [["fx:scene_on", qsTr("Scene FX on / off")], ["fx:scene_type", qsTr("Next scene")], ["fx:scene_dial", qsTr("Scene dial")], ["fx:scene_param1", qsTr("Scene time")], ["fx:scene_param2", qsTr("Scene feedback")], ["fx:isolate_mode", qsTr("Next isolate mode")], ["fx:isolate_low", qsTr("Isolate low")], ["fx:isolate_mid", qsTr("Isolate mid")], ["fx:isolate_high", qsTr("Isolate high")], ["fx:xpad_instrument", qsTr("Next X-Pad instrument")], ["fx:xpad_roll_2", qsTr("X-Pad roll 1/2 (hold)")], ["fx:xpad_roll_3", qsTr("X-Pad roll 1/4 (hold)")], ["fx:xpad_roll_4", qsTr("X-Pad roll 1/8 (hold)")], ["fx:xpad_roll_5", qsTr("X-Pad roll 1/16 (hold)")], ["fx:xpad_volume", qsTr("X-Pad level")], ["fx:xpad_pitch", qsTr("X-Pad pitch")], ["fx:xpad_overdub", qsTr("X-Pad overdub")], ["fx:xpad_clear", qsTr("X-Pad clear")], ["fx:release", qsTr("Release FX (hold)")], ["fx:release_type", qsTr("Next release type")], ["fx:fx_source_input", qsTr("FX source: input")], ["fx:fx_source_xpad", qsTr("FX source: X-Pad")], ["fx:tap", qsTr("Tap tempo")], ["fx:quantize", qsTr("Quantize of the FX Station")]]
        },
        {
            "title": qsTr("Main, Mic & Recording"),
            "items": [["crossfader", qsTr("Crossfader")], ["headMix", qsTr("Headphones mix")], ["headGain", qsTr("Headphones level")], ["main_gain", qsTr("Main level")], ["mic_talkover", qsTr("Microphone Talkover")], ["mic_volume", qsTr("Microphone Volume")], ["rec_toggle", qsTr("Record Toggle")]]
        },
        {
            "title": qsTr("DMX / Lights (uDMX & QLC+)"),
            "items": [["dmx:blackout", qsTr("DMX Blackout")], ["dmx:strobe", qsTr("DMX Strobe")], ["dmx:auto_bpm", qsTr("DMX Sync BPM")], ["dmx:master_dimmer", qsTr("DMX Master Dimmer")], ["dmx:scene_1", qsTr("DMX Scene 1")], ["dmx:scene_2", qsTr("DMX Scene 2")], ["dmx:scene_3", qsTr("DMX Scene 3")], ["dmx:scene_4", qsTr("DMX Scene 4")], ["dmx:scene_5", qsTr("DMX Scene 5")], ["dmx:scene_6", qsTr("DMX Scene 6")], ["dmx:scene_7", qsTr("DMX Scene 7")], ["dmx:scene_8", qsTr("DMX Scene 8")]]
        }
    ]

    // Where each function of the list goes in Mixxx
    function controlOf(item) {
        const n = root.deck;
        switch (item) {
        case "eq_high":
            return ["[EqualizerRack1_[Channel" + n + "]_Effect1]", "parameter3"];
        case "eq_mid":
            return ["[EqualizerRack1_[Channel" + n + "]_Effect1]", "parameter2"];
        case "eq_low":
            return ["[EqualizerRack1_[Channel" + n + "]_Effect1]", "parameter1"];
        case "filter":
            return ["[QuickEffectRack1_[Channel" + n + "]]", "super1"];
        case "library_browse":
            return ["[Library]", "MoveVertical"];
        case "library_focus":
            return ["[Library]", "GoToItem"];
        case "crossfader":
            return ["[Master]", "crossfader"];
        case "headMix":
            return ["[Master]", "headMix"];
        case "headGain":
            return ["[Master]", "headGain"];
        case "main_gain":
            return ["[Master]", "gain"];
        case "mic_talkover":
            return ["[Microphone]", "talkover"];
        case "mic_volume":
            return ["[Microphone]", "volume"];
        case "rec_toggle":
            return ["[Recording]", "toggle_recording"];
        default:
            if (item.startsWith("fx:"))
                return ["[FxStation]", item.slice(3)];
            if (item.startsWith("dmx:"))
                return ["[DMX]", item.slice(4)];
            if (item.startsWith("stem:")) {
                const parts = item.split(":");
                return ["[Channel" + n + "_Stem" + parts[1] + "]", parts[2]];
            }
            if (item.startsWith("sampler:")) {
                const parts = item.split(":");
                return ["[Sampler" + parts[1] + "]", parts[2]];
            }
            if (item.startsWith("fxu:")) {
                const parts = item.split(":");
                const u = parts[1];
                const k = parts[2];
                if (k === "deck")
                    return ["[EffectRack1_EffectUnit" + u + "]", "group_[Channel" + n + "]_enable"];
                if (k === "eff1_meta")
                    return ["[EffectRack1_EffectUnit" + u + "_Effect1]", "meta"];
                if (k === "eff1_en")
                    return ["[EffectRack1_EffectUnit" + u + "_Effect1]", "enabled"];
                return ["[EffectRack1_EffectUnit" + u + "]", k];
            }
            return [root.deckGroup, item];
        }
    }
    function keyOf(item) {
        const control = controlOf(item);
        return control[0] + "," + control[1];
    }

    color: "#0f1319"

    // A choice of the options of learning
    component OptionButton: Rectangle {
        id: optionButton

        property string text: ""
        property bool active: false
        signal clicked

        Layout.preferredHeight: 30
        Layout.preferredWidth: Math.max(64, optionLabel.implicitWidth + 16)
        border.color: active ? "#00e5ff" : "#2f3846"
        color: active ? "#0d3a44" : "#161b24"
        radius: 5

        Text {
            id: optionLabel

            anchors.centerIn: parent
            color: optionButton.active ? "#ffffff" : "#b0bec5"
            font.bold: true
            font.pixelSize: 11
            text: optionButton.text
        }
        MouseArea {
            anchors.fill: parent
            onClicked: optionButton.clicked()
        }
    }

    property string initialControllerName: ""

    Component.onCompleted: {
        const list = Mixxx.ControllerLearning.controllers;
        if (list.length > 0) {
            let idx = initialControllerName !== "" ? list.indexOf(initialControllerName) : -1;
            if (idx < 0)
                idx = 0;
            controllerChoice.currentIndex = idx;
            Mixxx.ControllerLearning.start(idx);
        }
    }
    Component.onDestruction: Mixxx.ControllerLearning.cancel()

    Connections {
        function onControlLearned(group, key, description) {
            if (group === "") {
                // A SHIFT button
                root.waitingFor = "";
                root.status = qsTr("Learned %1: %2").arg(key.toUpperCase()).arg(description);
                return;
            }
            const learned = root.learnedText;
            const learnKey = group + "," + key;
            // Several ways of playing one function are listed together
            learned[learnKey] = learned[learnKey] && description.indexOf(" · ") >= 0 ? learned[learnKey] + " | " + description : description;
            root.learnedText = learned;
            root.waitingFor = "";
            root.status = qsTr("Learned: %1").arg(description);
        }
        function onControlNotLearned(group, key) {
            root.waitingFor = "";
            root.status = qsTr("Nothing usable was received, try again");
        }

        target: Mixxx.ControllerLearning
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.fillWidth: true
                color: "#ffffff"
                font.bold: true
                font.pixelSize: 18
                text: qsTr("🎛 Learn controller")
            }
            Button {
                text: qsTr("Close")
                onClicked: root.closeRequested()
            }
        }
        Text {
            Layout.fillWidth: true
            color: "#90a4ae"
            font.pixelSize: 12
            text: qsTr("Tap LEARN next to a function, then press or move that control on your controller. With two players (e.g. two CDJs), learn each one with its own deck. Choose first how it is played: with SHIFT, on a long or double press, or as a combination (hold a button, then press the other one); those work once saved.")
            wrapMode: Text.WordWrap
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                color: "#cfd8dc"
                font.pixelSize: 13
                text: qsTr("Controller")
            }
            ComboBox {
                id: controllerChoice

                Layout.fillWidth: true
                model: Mixxx.ControllerLearning.controllers
                onActivated: index => {
                    root.learnedText = ({});
                    Mixxx.ControllerLearning.start(index);
                }
            }
            Text {
                color: "#cfd8dc"
                font.pixelSize: 13
                text: qsTr("Deck")
            }
            Repeater {
                model: 4

                Button {
                    required property int index

                    checkable: true
                    checked: root.deck === index + 1
                    implicitWidth: 44
                    text: index + 1
                    onClicked: root.deck = index + 1
                }
            }
        }
        // SHIFT buttons and how the next function is played
        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: 2

                RowLayout {
                    id: shiftRow

                    required property int index
                    readonly property string shiftKey: "shift" + (index + 1)
                    readonly property string learnedAs: Mixxx.ControllerLearning.shifts[index] || ""

                    spacing: 4

                    Text {
                        color: "#ffd740"
                        font.bold: true
                        font.pixelSize: 12
                        text: "SHIFT " + (shiftRow.index + 1) + ":"
                    }
                    Text {
                        color: shiftRow.learnedAs ? "#69f0ae" : "#78909c"
                        font.pixelSize: 11
                        text: shiftRow.learnedAs || qsTr("none")
                    }
                    OptionButton {
                        active: root.waitingFor === shiftRow.shiftKey
                        text: root.waitingFor === shiftRow.shiftKey ? qsTr("WAITING…") : qsTr("LEARN")
                        onClicked: {
                            root.waitingFor = shiftRow.shiftKey;
                            root.status = "";
                            Mixxx.ControllerLearning.listenShift(shiftRow.index);
                        }
                    }
                    OptionButton {
                        text: "✕"
                        visible: shiftRow.learnedAs !== ""
                        onClicked: Mixxx.ControllerLearning.clearShift(shiftRow.index)
                    }
                    Item {
                        width: 12
                    }
                }
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6

            Text {
                color: "#90a4ae"
                font.bold: true
                font.pixelSize: 11
                height: 30
                text: qsTr("Played:")
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: [["press", qsTr("Normal")], ["shift1", "SHIFT 1"], ["shift2", "SHIFT 2"], ["long", qsTr("Long press")], ["double", qsTr("Double press")], ["combo", qsTr("Combination")]]

                OptionButton {
                    required property var modelData

                    active: root.trigger === modelData[0]
                    text: modelData[1]
                    onClicked: root.trigger = modelData[0]
                }
            }
            Item {
                height: 30
                width: 10
            }
            Text {
                color: "#90a4ae"
                font.bold: true
                font.pixelSize: 11
                height: 30
                text: qsTr("Button:")
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: [["auto", qsTr("Auto")], ["momentary", qsTr("Momentary")], ["toggle", qsTr("On / off")]]

                OptionButton {
                    required property var modelData

                    active: root.buttonMode === modelData[0]
                    text: modelData[1]
                    onClicked: root.buttonMode = modelData[0]
                }
            }
            OptionButton {
                active: root.led
                text: qsTr("💡 Light")
                onClicked: root.led = !root.led
            }
            Item {
                height: 30
                width: 10
            }
            Text {
                color: "#90a4ae"
                font.bold: true
                font.pixelSize: 11
                height: 30
                text: qsTr("Knob:")
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: [["normal", qsTr("Normal")], ["invert", qsTr("Inverted")], ["relative", qsTr("Relative")], ["soft", qsTr("Soft takeover")]]

                OptionButton {
                    required property var modelData

                    active: root.knobMode === modelData[0]
                    text: modelData[1]
                    onClicked: root.knobMode = modelData[0]
                }
            }
        }

        // What the controller sends right now
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            color: Mixxx.ControllerLearning.listening ? "#3b2a10" : "#161b24"
            radius: 6

            Text {
                anchors.fill: parent
                anchors.margins: 8
                color: Mixxx.ControllerLearning.listening ? "#ffd740" : "#b0bec5"
                elide: Text.ElideRight
                font.pixelSize: 13
                text: Mixxx.ControllerLearning.controllers.length === 0 ? qsTr("No MIDI controller is connected and enabled") : (Mixxx.ControllerLearning.listening ? qsTr("Press or move the control now…  %1").arg(Mixxx.ControllerLearning.lastMessage) : (root.status.length > 0 ? root.status : qsTr("Last message: %1").arg(Mixxx.ControllerLearning.lastMessage || "—")))
                verticalAlignment: Text.AlignVCenter
            }
        }
        ListView {
            id: list

            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true
            model: root.sections
            spacing: 10

            delegate: ColumnLayout {
                id: sectionDelegate

                required property var modelData

                spacing: 4
                width: list.width

                Text {
                    color: "#00e5ff"
                    font.bold: true
                    font.pixelSize: 13
                    text: sectionDelegate.modelData.title
                }
                Repeater {
                    model: sectionDelegate.modelData.items

                    Rectangle {
                        id: row

                        required property var modelData
                        readonly property string learnKey: root.keyOf(modelData[0])
                        readonly property bool learned: root.learnedText[learnKey] !== undefined
                        readonly property bool waiting: root.waitingFor === learnKey

                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        border.color: waiting ? "#ffd740" : (learned ? "#69f0ae" : "#232a35")
                        color: "#141921"
                        radius: 6

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                color: "#ffffff"
                                elide: Text.ElideRight
                                font.pixelSize: 13
                                text: (row.learned ? "✓ " : "") + row.modelData[1]
                            }
                            Text {
                                color: "#69f0ae"
                                elide: Text.ElideLeft
                                font.pixelSize: 11
                                text: row.learned ? root.learnedText[row.learnKey] : ""
                                Layout.maximumWidth: row.width * 0.4
                            }
                            Button {
                                enabled: Mixxx.ControllerLearning.active
                                text: row.waiting ? qsTr("WAITING…") : qsTr("LEARN")
                                onClicked: {
                                    if (row.waiting) {
                                        Mixxx.ControllerLearning.stopListening();
                                        root.waitingFor = "";
                                        return;
                                    }
                                    const control = root.controlOf(row.modelData[0]);
                                    root.waitingFor = row.learnKey;
                                    root.status = "";
                                    if (root.plainOptions) {
                                        Mixxx.ControllerLearning.listen(control[0], control[1]);
                                    } else {
                                        Mixxx.ControllerLearning.listenWith(control[0], control[1], {
                                            "trigger": root.trigger,
                                            "buttonMode": root.buttonMode,
                                            "knobMode": root.knobMode,
                                            "led": root.led
                                        });
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            border.color: "#232a35"
            color: "#141921"
            radius: 6

            RowLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 6

                ComboBox {
                    id: customGroupPreset
                    Layout.preferredWidth: 150
                    model: [
                        "[Channel" + root.deck + "]",
                        "[Channel" + root.deck + "_Stem1]",
                        "[Sampler1]",
                        "[EffectRack1_EffectUnit1]",
                        "[GrooveStation]",
                        "[Master]",
                        "[Microphone]",
                        "[Library]"
                    ]
                    onActivated: index => customGroupField.text = model[index]
                }
                TextField {
                    id: customGroupField
                    Layout.fillWidth: true
                    placeholderText: qsTr("Group (e.g. [Channel1])")
                    text: "[Channel" + root.deck + "]"
                }
                TextField {
                    id: customKeyField
                    Layout.fillWidth: true
                    placeholderText: qsTr("Control key (e.g. play, super1)")
                }
                Button {
                    readonly property string customLearnKey: customGroupField.text.trim() + "," + customKeyField.text.trim()
                    readonly property bool waiting: root.waitingFor === customLearnKey && customLearnKey.length > 1
                    enabled: Mixxx.ControllerLearning.active && customGroupField.text.trim().length > 0 && customKeyField.text.trim().length > 0
                    text: waiting ? qsTr("WAITING…") : qsTr("FREE LEARN")
                    onClicked: {
                        if (waiting) {
                            Mixxx.ControllerLearning.stopListening();
                            root.waitingFor = "";
                            return;
                        }
                        const g = customGroupField.text.trim();
                        const k = customKeyField.text.trim();
                        root.waitingFor = g + "," + k;
                        root.status = "";
                        Mixxx.ControllerLearning.listen(g, k);
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            TextField {
                id: nameField

                Layout.fillWidth: true
                placeholderText: qsTr("Name of the mapping")
                text: controllerChoice.currentText.length > 0 ? controllerChoice.currentText + qsTr(" (deck %1)").arg(root.deck) : ""
            }
            Button {
                enabled: Mixxx.ControllerLearning.learned.length > 0
                text: qsTr("SAVE (%1)").arg(Mixxx.ControllerLearning.learned.length)
                onClicked: {
                    const path = Mixxx.ControllerLearning.save(nameField.text);
                    root.status = path.length > 0 ? qsTr("Saved and in use: %1").arg(path) : qsTr("The mapping couldn't be saved");
                    if (path.length > 0) {
                        root.learnedText = ({});
                        Mixxx.ControllerLearning.start(controllerChoice.currentIndex);
                    }
                }
            }
        }
    }
}
