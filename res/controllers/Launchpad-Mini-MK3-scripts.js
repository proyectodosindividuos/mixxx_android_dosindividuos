// ==============================================================================
// Launchpad-Mini-MK3-scripts.js
// Native Template & Opt-In Programmer Mode (LP PROG) for Novation Launchpad Mini MK3
// Default: Drums / Keys / User modes (Novation Components) remain untouched
// ==============================================================================

var LaunchpadMiniMK3 = {
    isLearning: false,
    programmerMode: false,
    initTimerId: 0,
    hasOutput: true,

    enableProgrammerMode: function (enabled) {
        if (!LaunchpadMiniMK3.hasOutput) return;
        LaunchpadMiniMK3.programmerMode = !!enabled;
        try {
            if (typeof midi !== "undefined" && typeof midi.sendSysexMsg === "function") {
                var msg = [0xF0, 0x00, 0x20, 0x29, 0x02, 0x0D, 0x0E, enabled ? 0x01 : 0x00, 0xF7];
                midi.sendSysexMsg(msg, msg.length);
                print("[Launchpad-MK3] Modo Programador: " + (enabled ? "ACTIVO (Mixxx)" : "LIBRE (Components/Live)"));
            }
        } catch (e) {}
    },

    sendLed: function (status, pad, vel) {
        // Compuerta estricta: nunca enviar LEDs si LP PROG esta apagado o MIDIIN2
        if (!LaunchpadMiniMK3.hasOutput || !LaunchpadMiniMK3.programmerMode) return;
        try {
            if (typeof midi !== "undefined") {
                var color = (vel > 0) ? 21 : 0; // Verde vivo activo, apagado si 0
                if (typeof midi._origSendShortMsg === "function") {
                    midi._origSendShortMsg.call(midi, status, pad, color);
                } else if (typeof midi.sendShortMsg === "function") {
                    midi.sendShortMsg(status, pad, color);
                }
            }
        } catch (e) {}
    },

    refreshAllLeds: function () {
        if (!LaunchpadMiniMK3.hasOutput || !LaunchpadMiniMK3.programmerMode) return;
        if (typeof UniversalMidiLearn !== "undefined" && typeof UniversalMidiLearn.syncLedConnections === "function") {
            UniversalMidiLearn.syncLedConnections();
        }
    },

    init: function (id, debugging) {
        var devId = String(id || "");
        var isMidiIn2 = (devId.indexOf("MIDIIN2") !== -1);
        LaunchpadMiniMK3.hasOutput = !isMidiIn2;
        LaunchpadMiniMK3.programmerMode = false;
        print("[Launchpad-MK3] Inicializando Launchpad Mini MK3 (" + devId + ", hasOutput=" + LaunchpadMiniMK3.hasOutput + ")...");

        if (typeof UniversalMidiLearn !== "undefined") {
            UniversalMidiLearn.attachToController(LaunchpadMiniMK3, 1, "Launchpad Mini MK3");
        }

        // Enlace diferido resiliente (Seccion 3.2 GEMINI.md)
        var tryBindLearn = function () {
            try {
                var conn = engine.makeConnection("[Skin]", "midi_learn_active", function (val) {
                    LaunchpadMiniMK3.setLearnMode(val > 0);
                });
                var connProg = engine.makeConnection("[MidiLearn]", "lp_programmer_mode", function (val) {
                    LaunchpadMiniMK3.enableProgrammerMode(val > 0);
                    if (val > 0) LaunchpadMiniMK3.refreshAllLeds();
                });
                if (conn && connProg) {
                    if (LaunchpadMiniMK3.initTimerId) {
                        engine.stopTimer(LaunchpadMiniMK3.initTimerId);
                        LaunchpadMiniMK3.initTimerId = 0;
                    }
                    if (engine.getValue("[Skin]", "midi_learn_active") > 0) {
                        LaunchpadMiniMK3.setLearnMode(true);
                    }
                    if (engine.getValue("[MidiLearn]", "lp_programmer_mode") > 0) {
                        LaunchpadMiniMK3.enableProgrammerMode(true);
                    }
                }
            } catch (e) {}
        };
        LaunchpadMiniMK3.initTimerId = engine.beginTimer(1000, tryBindLearn, false);
        tryBindLearn();
    },

    shutdown: function () {
        if (LaunchpadMiniMK3.programmerMode) {
            LaunchpadMiniMK3.enableProgrammerMode(false);
        }
        print("[Launchpad-MK3] Desconectando Launchpad Mini MK3...");
    },

    setLearnMode: function (enabled) {
        LaunchpadMiniMK3.isLearning = enabled;
        if (typeof UniversalMidiLearn !== "undefined") {
            UniversalMidiLearn.learnActive = enabled;
        }
    },

    onMappingLearned: function (normStatus, control, targetId) {
        print("[Launchpad-MK3] Pad/Boton " + control + " (status " + normStatus + ") asignado al control #" + targetId);
    },

    padPress: function (channel, control, value, status, group) {
        if (typeof UniversalMidiLearn !== "undefined") {
            if (UniversalMidiLearn.handleHardwareMidi(1, channel, control, value, status, group)) {
                return;
            }
        }
    },

    padRelease: function (channel, control, value, status, group) {
        if (typeof UniversalMidiLearn !== "undefined") {
            if (UniversalMidiLearn.handleHardwareMidi(1, channel, control, value, status, group)) {
                return;
            }
        }
    },

    ccButton: function (channel, control, value, status, group) {
        if (typeof UniversalMidiLearn !== "undefined") {
            if (UniversalMidiLearn.handleHardwareMidi(1, channel, control, value, status, group)) {
                return;
            }
        }
    }
};
