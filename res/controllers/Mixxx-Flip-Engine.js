// ==============================================================================
// Mixxx-Flip-Engine.js
// Native Serato Flip Emulation Engine for Mixxx 2.5
// Supports real-time quantized cue jumping, looping, and DMX light sync (Note 96)
// ==============================================================================

var Mixxx_Flip_Engine = {
    deckState: {
        1: { available: false, active: false, loop: false, recording: false, isExecutingFlipJump: false, currentFlip: null, allFlips: [], recordActions: [], lastJumpTime: 0, currentSlot: 0, trackKey: "", trackDuration: 0, trackBpm: 0, trackArtist: "", trackTitle: "" },
        2: { available: false, active: false, loop: false, recording: false, isExecutingFlipJump: false, currentFlip: null, allFlips: [], recordActions: [], lastJumpTime: 0, currentSlot: 0, trackKey: "", trackDuration: 0, trackBpm: 0, trackArtist: "", trackTitle: "" },
        3: { available: false, active: false, loop: false, recording: false, isExecutingFlipJump: false, currentFlip: null, allFlips: [], recordActions: [], lastJumpTime: 0, currentSlot: 0, trackKey: "", trackDuration: 0, trackBpm: 0, trackArtist: "", trackTitle: "" },
        4: { available: false, active: false, loop: false, recording: false, isExecutingFlipJump: false, currentFlip: null, allFlips: [], recordActions: [], lastJumpTime: 0, currentSlot: 0, trackKey: "", trackDuration: 0, trackBpm: 0, trackArtist: "", trackTitle: "" }
    },
    timerId: 0,
    initialized: false,

    normalize: function(str) {
        if (!str) return "";
        return str.toLowerCase().replace(/[^a-z0-9]/g, "");
    },

    init: function(id, debugging) {
        print("[Mixxx-Flip-Engine] Inicializando motor Serato Flip en: " + id);
        
        // 1. Escuchar carga de temas en Decks 1 a 4
        for (var d = 1; d <= 4; d++) {
            (function(deck) {
                var group = "[Channel" + deck + "]";
                engine.makeConnection(group, "track_loaded", function(val) {
                    if (val > 0) {
                        Mixxx_Flip_Engine.onTrackLoaded(deck);
                    } else {
                        Mixxx_Flip_Engine.onTrackUnloaded(deck);
                    }
                });
            })(d);
        }

        // 2. Conectar controles de control de Flip ([Flip], deckX_active / loop / record / slot) de forma diferida
        //    tras renderizar el Skin Qt (Regla 3.2 GEMINI.md)
        engine.beginTimer(1500, function() {
            for (var d = 1; d <= 4; d++) {
                (function(deck) {
                    var group = "[Channel" + deck + "]";
                    try {
                        engine.makeConnection("[Flip]", "deck" + deck + "_active", function(val) {
                            Mixxx_Flip_Engine.deckState[deck].active = (val > 0);
                            print("[Mixxx-Flip-Engine] Deck " + deck + " FLIP Active = " + (val > 0));
                        });
                        engine.makeConnection("[Flip]", "deck" + deck + "_loop", function(val) {
                            Mixxx_Flip_Engine.deckState[deck].loop = (val > 0);
                            print("[Mixxx-Flip-Engine] Deck " + deck + " FLIP Loop = " + (val > 0));
                        });
                        engine.makeConnection("[Flip]", "deck" + deck + "_record", function(val) {
                            if (val > 0) {
                                Mixxx_Flip_Engine.startRecording(deck);
                            } else if (Mixxx_Flip_Engine.deckState[deck].recording) {
                                Mixxx_Flip_Engine.stopRecording(deck);
                            }
                        });
                        engine.makeConnection("[Flip]", "deck" + deck + "_slot", function(val) {
                            var slotNum = Math.round(val);
                            if (slotNum >= 1 && slotNum <= 6 && slotNum !== Mixxx_Flip_Engine.deckState[deck].currentSlot) {
                                Mixxx_Flip_Engine.selectSlot(deck, slotNum - 1);
                            }
                        });
                        // Captura O(1) de HotCues 1..8 durante grabacion Flip (Regla 7 anti-reentrancia)
                        for (var c = 1; c <= 8; c++) {
                            (function(cueIdx) {
                                engine.makeConnection(group, "hotcue_" + cueIdx + "_activate", function(val) {
                                    if (val > 0) {
                                        Mixxx_Flip_Engine.onHotcueTrigger(deck, cueIdx);
                                    }
                                });
                            })(c);
                        }
                    } catch (e) {}
                })(d);
            }

            // 3. Revisar si ya hay temas cargados al iniciar
            for (var d2 = 1; d2 <= 4; d2++) {
                if (engine.getValue("[Channel" + d2 + "]", "track_loaded") > 0) {
                    Mixxx_Flip_Engine.onTrackLoaded(d2);
                }
            }
            print("[Mixxx-Flip-Engine] Controles [Flip] del Skin enlazados correctamente.");
        }, true);

        // 4. Iniciar temporizador de alta precisión (cada 20ms = 50 verificaciones por segundo)
        if (!Mixxx_Flip_Engine.timerId) {
            Mixxx_Flip_Engine.timerId = engine.beginTimer(20, Mixxx_Flip_Engine.process);
        }

        Mixxx_Flip_Engine.initialized = true;
        print("[Mixxx-Flip-Engine] Motor Serato Flip listo y activo.");
    },

    shutdown: function() {
        if (Mixxx_Flip_Engine.timerId) {
            engine.stopTimer(Mixxx_Flip_Engine.timerId);
            Mixxx_Flip_Engine.timerId = 0;
        }
        print("[Mixxx-Flip-Engine] Motor Serato Flip detenido.");
    },

    // Busca el flip por duracion+BPM (Mixxx 2.5 no tiene engine.getPlayer)
    findByDuration: function(duration, bpm) {
        if (typeof SERATO_FLIPS_BY_DURATION === "undefined" || !duration) return null;
        var best = null, bestDiff = 1e9;
        for (var i = 0; i < SERATO_FLIPS_BY_DURATION.length; i++) {
            var e = SERATO_FLIPS_BY_DURATION[i];
            var dd = Math.abs(e.duration - duration);
            if (dd > 0.15) continue;
            var score = dd + ((bpm > 0 && e.bpm > 0) ? Math.abs(e.bpm - bpm) * 0.01 : 0);
            if (score < bestDiff) { bestDiff = score; best = e; }
        }
        return best ? SERATO_FLIPS_DB[best.key] : null;
    },

    onTrackLoaded: function(deck, attempt) {
        attempt = attempt || 0;
        var group = "[Channel" + deck + "]";
        var title = "";
        var artist = "";
        var trackData = null;

        // 1. Via getPlayer (Mixxx 2.6+/build propio)
        try {
            if (typeof engine.getPlayer === "function") {
                var player = engine.getPlayer(group);
                if (player) {
                    title = player.title || "";
                    artist = player.artist || "";
                }
            }
        } catch (e) {}

        var bestKey = "";
        if (title && typeof SERATO_FLIPS_DB !== "undefined") {
            var keyCombined = Mixxx_Flip_Engine.normalize(artist + " - " + title);
            var keyTitleOnly = Mixxx_Flip_Engine.normalize(title);
            if (SERATO_FLIPS_DB[keyCombined]) {
                trackData = SERATO_FLIPS_DB[keyCombined];
                bestKey = keyCombined;
            } else if (SERATO_FLIPS_DB[keyTitleOnly]) {
                trackData = SERATO_FLIPS_DB[keyTitleOnly];
                bestKey = keyTitleOnly;
            }
        }

        var duration = engine.getValue(group, "duration");
        var bpm = engine.getValue(group, "file_bpm");

        // 2. Fallback: duracion + BPM (Mixxx 2.5)
        if (!trackData) {
            if (!duration || duration <= 0) {
                // La duracion puede no estar lista aun: reintentar (max 10 x 300ms)
                if (attempt < 10) {
                    engine.beginTimer(300, function() { Mixxx_Flip_Engine.onTrackLoaded(deck, attempt + 1); }, true);
                    return;
                }
            } else {
                trackData = Mixxx_Flip_Engine.findByDuration(duration, bpm);
                if (trackData) {
                    artist = trackData.artist;
                    title = trackData.title;
                    bestKey = Mixxx_Flip_Engine.normalize(artist + " - " + title) || Mixxx_Flip_Engine.normalize(title);
                }
            }
        }

        var state = Mixxx_Flip_Engine.deckState[deck];
        state.trackDuration = duration || 0;
        state.trackBpm = bpm || 0;
        state.trackArtist = artist || "";
        state.trackTitle = title || "";
        state.trackKey = bestKey || ("dur_" + Math.round((duration || 0) * 1000));

        var primaryFlip = null;
        var primarySlotIdx = 0;
        if (trackData && trackData.flips && trackData.flips.length > 0) {
            for (var fi = 0; fi < trackData.flips.length; fi++) {
                if (trackData.flips[fi]) {
                    primaryFlip = trackData.flips[fi];
                    primarySlotIdx = fi;
                    break;
                }
            }
        }
        if (primaryFlip) {
            state.available = true;
            state.allFlips = trackData.flips;
            state.currentFlip = primaryFlip;
            state.currentSlot = primarySlotIdx + 1;
            state.active = primaryFlip.enabled;
            state.loop = primaryFlip.loop;
            state.lastJumpTime = 0;

            try {
                engine.setValue("[Flip]", "deck" + deck + "_available", 1);
                engine.setValue("[Flip]", "deck" + deck + "_slot", state.currentSlot);
                engine.setValue("[Flip]", "deck" + deck + "_active", primaryFlip.enabled ? 1 : 0);
                engine.setValue("[Flip]", "deck" + deck + "_loop", primaryFlip.loop ? 1 : 0);
                engine.setValue("[Flip]", "deck" + deck + "_record", 0);
            } catch (e) {}

            print("[Mixxx-Flip-Engine] *** FLIP ENCONTRADO EN DECK " + deck + " ***");
            print("                   Cancion: " + artist + " - " + title);
            print("                   Flip: \"" + primaryFlip.name + "\" (" + primaryFlip.actions.length + " acciones, Loop=" + primaryFlip.loop + ")");
        } else {
            state.available = false;
            state.allFlips = [];
            state.currentFlip = null;
            state.currentSlot = 1;
            state.active = false;
            state.loop = false;
            state.recording = false;
            state.recordActions = [];
            state.lastJumpTime = 0;
            try {
                engine.setValue("[Flip]", "deck" + deck + "_available", 0);
                engine.setValue("[Flip]", "deck" + deck + "_slot", 0);
                engine.setValue("[Flip]", "deck" + deck + "_active", 0);
                engine.setValue("[Flip]", "deck" + deck + "_loop", 0);
                engine.setValue("[Flip]", "deck" + deck + "_record", 0);
            } catch (e) {}
        }
    },

    onTrackUnloaded: function(deck) {
        var state = Mixxx_Flip_Engine.deckState[deck];
        if (state.trackKey) {
            print("[MIXXX_FLIP_UNLOAD] " + JSON.stringify({ deck: deck, key: state.trackKey }));
        }
        state.available = false;
        state.active = false;
        state.loop = false;
        state.recording = false;
        state.isExecutingFlipJump = false;
        state.currentFlip = null;
        state.allFlips = [];
        state.recordActions = [];
        state.currentSlot = 0;
        state.lastJumpTime = 0;
        state.trackKey = "";
        state.trackDuration = 0;
        state.trackBpm = 0;
        state.trackArtist = "";
        state.trackTitle = "";

        try {
            engine.setValue("[Flip]", "deck" + deck + "_available", 0);
            engine.setValue("[Flip]", "deck" + deck + "_slot", 0);
            engine.setValue("[Flip]", "deck" + deck + "_active", 0);
            engine.setValue("[Flip]", "deck" + deck + "_loop", 0);
            engine.setValue("[Flip]", "deck" + deck + "_record", 0);
        } catch (e) {}
    },

    selectSlot: function(deck, slotIdx) {
        var state = Mixxx_Flip_Engine.deckState[deck];
        if (slotIdx < 0 || slotIdx >= 6) return;
        state.currentSlot = slotIdx + 1;
        try {
            engine.setValue("[Flip]", "deck" + deck + "_slot", state.currentSlot);
        } catch (e) {}
        if (!state.allFlips || slotIdx >= state.allFlips.length || !state.allFlips[slotIdx]) {
            state.currentFlip = null;
            state.active = false;
            try {
                engine.setValue("[Flip]", "deck" + deck + "_active", 0);
            } catch (e) {}
            print("[Mixxx-Flip-Engine] Selected empty Flip Slot " + state.currentSlot + " on Deck " + deck);
            return;
        }
        state.currentFlip = state.allFlips[slotIdx];
        state.active = true;
        state.loop = !!state.currentFlip.loop;
        try {
            engine.setValue("[Flip]", "deck" + deck + "_active", 1);
            engine.setValue("[Flip]", "deck" + deck + "_loop", state.loop ? 1 : 0);
        } catch (e) {}
        print("[Mixxx-Flip-Engine] Selected Flip Slot " + state.currentSlot + ": " + state.currentFlip.name);
    },

    startRecording: function(deck) {
        var state = Mixxx_Flip_Engine.deckState[deck];
        var group = "[Channel" + deck + "]";
        var duration = engine.getValue(group, "duration") || state.trackDuration || 0;
        var pos = engine.getValue(group, "playposition") || 0;
        var curSec = pos * duration;
        state.recording = true;
        state.active = false;
        try { engine.setValue("[Flip]", "deck" + deck + "_active", 0); } catch (e) {}
        state.recordActions = [
            { type: 0, source_sec: curSec, target_sec: curSec, is_jump: false }
        ];
        print("[Mixxx-Flip-Engine] Deck " + deck + " FLIP RECORDING STARTED at " + curSec.toFixed(3) + "s");
    },

    onHotcueTrigger: function(deck, cueIdx) {
        var state = Mixxx_Flip_Engine.deckState[deck];
        if (!state.recording || state.isExecutingFlipJump) return;
        var group = "[Channel" + deck + "]";
        var duration = engine.getValue(group, "duration") || state.trackDuration || 0;
        var trackSamples = engine.getValue(group, "track_samples") || 0;
        var cuePos = engine.getValue(group, "hotcue_" + cueIdx + "_position");
        if (duration <= 0 || trackSamples <= 0 || cuePos <= 0) return;
        var curSec = (engine.getValue(group, "playposition") || 0) * duration;
        var cueSec = (cuePos / trackSamples) * duration;
        state.recordActions.push({
            type: 0,
            source_sec: curSec,
            target_sec: cueSec,
            is_jump: true
        });
    },

    stopRecording: function(deck) {
        var state = Mixxx_Flip_Engine.deckState[deck];
        if (!state.recording) return;
        state.recording = false;
        var group = "[Channel" + deck + "]";
        var duration = engine.getValue(group, "duration") || state.trackDuration || 0;
        var curSec = (engine.getValue(group, "playposition") || 0) * duration;
        state.recordActions.push({
            type: 0,
            source_sec: curSec,
            target_sec: curSec,
            is_jump: false
        });
        var slotIdx = (state.currentSlot >= 1 && state.currentSlot <= 6) ? (state.currentSlot - 1) : 0;
        var newFlip = {
            slot: slotIdx,
            name: "Mixxx Flip " + (slotIdx + 1),
            enabled: true,
            loop: state.loop,
            actions: state.recordActions.slice()
        };
        if (!state.allFlips) state.allFlips = [];
        state.allFlips[slotIdx] = newFlip;
        state.currentFlip = newFlip;
        state.available = true;
        state.active = true;
        state.currentSlot = slotIdx + 1;
        try {
            engine.setValue("[Flip]", "deck" + deck + "_available", 1);
            engine.setValue("[Flip]", "deck" + deck + "_slot", state.currentSlot);
            engine.setValue("[Flip]", "deck" + deck + "_active", 1);
        } catch (e) {}

        print("[MIXXX_FLIP_SAVE] " + JSON.stringify({
            deck: deck,
            key: state.trackKey,
            duration: duration,
            bpm: engine.getValue(group, "file_bpm") || state.trackBpm || 0,
            artist: state.trackArtist,
            title: state.trackTitle,
            slot: slotIdx,
            name: newFlip.name,
            loop: newFlip.loop,
            actions: newFlip.actions
        }));
    },

    toggleDeckActive: function(deck) {
        var current = engine.getValue("[Flip]", "deck" + deck + "_active");
        var next = current > 0 ? 0 : 1;
        engine.setValue("[Flip]", "deck" + deck + "_active", next);
        Mixxx_Flip_Engine.deckState[deck].active = (next > 0);
        print("[Mixxx-Flip-Engine] Toggle Deck " + deck + " Flip Active -> " + next);
        return next;
    },

    toggleDeckLoop: function(deck) {
        var current = engine.getValue("[Flip]", "deck" + deck + "_loop");
        var next = current > 0 ? 0 : 1;
        engine.setValue("[Flip]", "deck" + deck + "_loop", next);
        Mixxx_Flip_Engine.deckState[deck].loop = (next > 0);
        print("[Mixxx-Flip-Engine] Toggle Deck " + deck + " Flip Loop -> " + next);
        return next;
    },

    process: function() {
        var now = Date.now();
        for (var d = 1; d <= 4; d++) {
            var state = Mixxx_Flip_Engine.deckState[d];
            if (!state.active || !state.currentFlip) continue;

            var group = "[Channel" + d + "]";
            if (engine.getValue(group, "play") <= 0) continue;

            var duration = engine.getValue(group, "duration");
            if (!duration || duration <= 0) continue;

            var pos = engine.getValue(group, "playposition");
            var currentSec = pos * duration;

            var actions = state.currentFlip.actions;
            for (var i = 0; i < actions.length; i++) {
                var act = actions[i];
                var isEndAnchor = (!act.is_jump && i > 0 && i === actions.length - 1);
                if (!act.is_jump && !(state.loop && isEndAnchor)) continue;

                // Ventana de salto: si la posición actual está a menos de 55ms del punto origen
                // y han pasado más de 350ms desde el último salto para evitar rebotes
                var diff = currentSec - act.source_sec;
                if (diff >= -0.015 && diff <= 0.055 && (now - state.lastJumpTime > 350)) {
                    state.lastJumpTime = now;
                    var destSec = isEndAnchor ? actions[0].target_sec : act.target_sec;
                    Mixxx_Flip_Engine.executeJump(d, destSec, duration, act.source_sec);
                    break;
                }
            }
        }
    },

    executeJump: function(deck, targetSec, duration, sourceSec) {
        var state = Mixxx_Flip_Engine.deckState[deck];
        var group = "[Channel" + deck + "]";
        state.isExecutingFlipJump = true;
        try {
            print("[Mixxx-Flip-Engine] >>> SALTO FLIP DECK " + deck + ": " + sourceSec.toFixed(2) + "s -> " + targetSec.toFixed(2) + "s <<<");

            // 1. Intentar salto sincronizado a Hotcue idéntico si existe dentro de 80ms
            var matchedCue = 0;
            var trackSamples = engine.getValue(group, "track_samples");
            for (var c = 1; c <= 8; c++) {
                var cuePos = engine.getValue(group, "hotcue_" + c + "_position");
                if (cuePos > 0 && trackSamples > 0) {
                    var cueSec = (cuePos / trackSamples) * duration;
                    if (Math.abs(cueSec - targetSec) < 0.080) {
                        matchedCue = c;
                        break;
                    }
                }
            }

            if (matchedCue > 0) {
                // Salto cuantizado perfecto mediante el motor de hotcues de Mixxx
                engine.setValue(group, "hotcue_" + matchedCue + "_activate", 1);
                engine.beginTimer(30, function() {
                    try { engine.setValue(group, "hotcue_" + matchedCue + "_activate", 0); } catch (err) {}
                }, true);
                print("[Mixxx-Flip-Engine] Salto cuantizado ejecutado vía Hotcue " + matchedCue);
            } else {
                // Salto directo modificando playposition de alta precisión
                var targetPos = targetSec / duration;
                if (targetPos >= 0.0 && targetPos <= 1.0) {
                    engine.setValue(group, "playposition", targetPos);
                    print("[Mixxx-Flip-Engine] Salto directo ejecutado a posición normalizada: " + targetPos.toFixed(4));
                }
            }

            // 2. Disparar evento de iluminación DMX en loopMIDI Port (Nota 96) si está activo
            try {
                var flipLightOn = 1;
                try {
                    flipLightOn = engine.getValue("[Lighting]", "flip_light_reactive");
                } catch (err) {}
                if (flipLightOn > 0 && typeof midi !== "undefined" && midi.sendShortMsg) {
                    midi.sendShortMsg(0x90, 96, 127); // Note On 96: Flip Flash Burst
                }
            } catch (e) {
                // Ignorar si MIDI no está disponible en este contexto
            }
        } finally {
            state.isExecutingFlipJump = false;
        }
    }
};
