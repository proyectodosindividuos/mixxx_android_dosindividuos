// ==============================================================================
// Mixxx-Universal-MidiLearn.js
// Motor Universal MIDI Learn Multi-Controlador para Mixxx 2.5 (SeratoPro)
// ==============================================================================

if (typeof CustomMidiMappings === "undefined") {
    var CustomMidiMappings = {};
}

var UniversalMidiLearn = {
    isCoordinator: false,
    controllerId: 0,
    controllerName: "Unknown",
    attachedControllerObj: null,
    suppressTargetSelectUntil: 0,
    isNeutralizing: false,
    boundCoordinator: false,
    boundSkin: false,
    pollTimerId: 0,
    learnActive: false,
    lastSyncSeq: 0,
    learnDebounce: {},
    captureConnections: [],
    captureBaseline: {},
    activeLedConnections: {},
    lastAckAt: 0,
    lastLearnedKeyByTarget: {},
    captureReadyAt: 0,
    expectedStepState: 0,
    expectedTargetId: 0,
    isRestoringUi: false,

    setUiState: function (step, target) {
        UniversalMidiLearn.isRestoringUi = true;
        try {
            if (typeof step === "number") {
                UniversalMidiLearn.expectedStepState = step;
                engine.setValue("[MidiLearn]", "step_state", step);
            }
            if (typeof target === "number") {
                UniversalMidiLearn.expectedTargetId = target;
                engine.setValue("[MidiLearn]", "target_id", target);
            }
        } catch (e) {}
        UniversalMidiLearn.isRestoringUi = false;
    },

    CONTROLLER_NAMES: {
        1: "Launchpad Mini MK3",
        2: "Reloop Ready",
        3: "Numark Scratch",
        4: "Reloop RP8000 MK2",
        5: "Generic Universal"
    },

    CATALOG: {},
    CATALOG_IDS: [],

    // Constantes para empaquetado de 44 bits en double IEEE-754 (sin >> ni <<)
    P_TARGET: 1,
    P_MODE: 65536,           // 2^16 (mode 0..3)
    P_CONTROL: 262144,       // 2^18 (control 0..127)
    P_STATUS: 33554432,      // 2^25 (normStatus 0..255)
    P_CTRLID: 8589934592,    // 2^33 (ctrlId 0..127)
    P_OP: 1099511627776,     // 2^40 (op 0..7)

    encodeSyncPayload: function (op, ctrlId, normStatus, control, mode, targetId) {
        return (
            (op & 0x07) * UniversalMidiLearn.P_OP +
            (ctrlId & 0x7F) * UniversalMidiLearn.P_CTRLID +
            (normStatus & 0xFF) * UniversalMidiLearn.P_STATUS +
            (control & 0x7F) * UniversalMidiLearn.P_CONTROL +
            (mode & 0x03) * UniversalMidiLearn.P_MODE +
            (targetId & 0x3FFF)
        );
    },

    decodeSyncPayload: function (payload) {
        var v = Math.round(payload || 0);
        if (v <= 0) return null;
        var op = Math.floor(v / UniversalMidiLearn.P_OP) % 8;
        var ctrlId = Math.floor(v / UniversalMidiLearn.P_CTRLID) % 128;
        var normStatus = Math.floor(v / UniversalMidiLearn.P_STATUS) % 256;
        var control = Math.floor(v / UniversalMidiLearn.P_CONTROL) % 128;
        var mode = Math.floor(v / UniversalMidiLearn.P_MODE) % 4;
        var targetId = v % 65536;
        return {
            op: op,
            ctrlId: ctrlId,
            normStatus: normStatus,
            control: control,
            mode: mode,
            targetId: targetId
        };
    },

    resolveControllerId: function (explicitId, ctrlName) {
        if (explicitId && explicitId > 0 && explicitId < 127) return explicitId;
        var name = String(ctrlName || "Generic");
        if (name.indexOf("Launchpad") !== -1) return 1;
        if (name.indexOf("Ready") !== -1) return 2;
        if (name.indexOf("Scratch") !== -1) return 3;
        if (name.indexOf("RP8000") !== -1 || name.indexOf("RP-8000") !== -1) return 4;
        var h = 0;
        for (var i = 0; i < name.length; i++) {
            h = (h * 31 + name.charCodeAt(i)) % 120;
        }
        return 6 + h;
    },

    buildCatalog: function () {
        UniversalMidiLearn.CATALOG = {};
        UniversalMidiLearn.CATALOG_IDS = [];
        if (typeof UniversalControlCatalog !== "undefined" && UniversalControlCatalog) {
            for (var k in UniversalControlCatalog) {
                var item = UniversalControlCatalog[k];
                if (item && item.id) {
                    var idNum = parseInt(item.id, 10);
                    UniversalMidiLearn.CATALOG[idNum] = item;
                    UniversalMidiLearn.CATALOG_IDS.push(idNum);
                }
            }
            UniversalMidiLearn.CATALOG_IDS.sort(function (a, b) { return a - b; });
        }
        UniversalMidiLearn.normalizeMappings();
    },

    normalizeMappings: function () {
        if (typeof CustomMidiMappings === "undefined" || !CustomMidiMappings) return;
        for (var key in CustomMidiMappings) {
            var val = CustomMidiMappings[key];
            if (typeof val === "number") {
                var parts = key.split("_");
                var cid = parseInt(parts[0], 10) || 1;
                var st = parseInt(parts[1], 10) || 144;
                var num = parseInt(parts[2], 10) || 0;
                var item = UniversalMidiLearn.CATALOG[val];
                CustomMidiMappings[key] = {
                    group: item ? item.group : "[Channel1]",
                    name: item ? item.name : "play",
                    mode: item ? (item.defaultMode || 0) : 0,
                    ctrlId: cid,
                    ctrlName: UniversalMidiLearn.CONTROLLER_NAMES[cid] || ("MIDI #" + cid),
                    ch: (st & 0x0F) + 1,
                    num: num,
                    isCC: ((st & 0xF0) === 0xB0),
                    targetId: val
                };
            }
        }
    },

    normalizeStatus: function (status) {
        var op = status & 0xF0;
        var ch = status & 0x0F;
        if (op === 0x80) op = 0x90;
        return op | ch;
    },

    makeKey: function (ctrlId, status, control) {
        var normStatus = UniversalMidiLearn.normalizeStatus(status);
        return ctrlId + "_" + normStatus + "_" + control;
    },

    getSlotsForTarget: function (targetId) {
        var slots = [];
        if (!targetId || targetId <= 0) return slots;
        for (var key in CustomMidiMappings) {
            var m = CustomMidiMappings[key];
            if (m && m.targetId === targetId) {
                slots.push({ key: key, entry: m });
            }
        }
        slots.sort(function (a, b) {
            return a.key < b.key ? -1 : (a.key > b.key ? 1 : 0);
        });
        return slots;
    },

    refreshSlotUI: function () {
        try {
            var targetId = Math.round(engine.getValue("[MidiLearn]", "target_id") || 0);
            var slots = UniversalMidiLearn.getSlotsForTarget(targetId);
            var count = slots.length;
            engine.setValue("[MidiLearn]", "assigned_count", count);

            if (count === 0) {
                engine.setValue("[MidiLearn]", "selected_slot", 0);
                engine.setValue("[MidiLearn]", "assigned_ctrl_id", 0);
                var item = UniversalMidiLearn.CATALOG[targetId];
                engine.setValue("[MidiLearn]", "assigned_mode", item ? (item.defaultMode || 0) : 0);
                return null;
            }

            var sel = Math.round(engine.getValue("[MidiLearn]", "selected_slot") || 0);
            if (sel < 0 || sel >= count) sel = 0;
            engine.setValue("[MidiLearn]", "selected_slot", sel);

            var active = slots[sel];
            var cid = active.entry.ctrlId || 5;
            engine.setValue("[MidiLearn]", "assigned_ctrl_id", cid <= 5 ? cid : 6);
            engine.setValue("[MidiLearn]", "assigned_mode", active.entry.mode || 0);
            return active;
        } catch (e) {
            return null;
        }
    },

    publishSyncEvent: function (op, ctrlId, normStatus, control, mode, targetId) {
        try {
            var payload = UniversalMidiLearn.encodeSyncPayload(op, ctrlId, normStatus, control, mode, targetId);
            var nextSeq = Math.round(engine.getValue("[MidiLearn]", "sync_seq") || 0) + 1;
            var slotIdx = nextSeq % 4;
            engine.setValue("[MidiLearn]", "sync_msg_" + slotIdx, payload);
            engine.setValue("[MidiLearn]", "last_midi_msg", payload);
            engine.setValue("[MidiLearn]", "sync_seq", nextSeq);
        } catch (e) {}
    },

    sendBridgeSysex: function (bytes) {
        try {
            if (typeof midi !== "undefined" && typeof midi.sendSysexMsg === "function") {
                midi.sendSysexMsg(bytes, bytes.length);
            }
        } catch (e) {}
    },

    disconnectCaptureListeners: function () {
        for (var i = 0; i < UniversalMidiLearn.captureConnections.length; i++) {
            try {
                if (UniversalMidiLearn.captureConnections[i]) {
                    UniversalMidiLearn.captureConnections[i].disconnect();
                }
            } catch (e) {}
        }
        UniversalMidiLearn.captureConnections = [];
        UniversalMidiLearn.captureBaseline = {};
    },

    connectCaptureListeners: function () {
        UniversalMidiLearn.disconnectCaptureListeners();
        UniversalMidiLearn.captureReadyAt = new Date().getTime() + 1000;
        var ids = UniversalMidiLearn.CATALOG_IDS;
        for (var i = 0; i < ids.length; i++) {
            (function (item) {
                if (!item || item.safeClick === false) return;
                if (item.name.indexOf("band_") === 0 || item.name.indexOf("dimmer_") === 0 ||
                    item.name === "color_low" || item.name === "color_mid" || item.name === "color_high") {
                    return;
                }
                try {
                    var bKey = item.group + "," + item.name;
                    UniversalMidiLearn.captureBaseline[bKey] = engine.getValue(item.group, item.name);
                    var conn = engine.makeConnection(item.group, item.name, function (val) {
                        if (!UniversalMidiLearn.learnActive) return;
                        if (UniversalMidiLearn.isNeutralizing) return;
                        var now = new Date().getTime();
                        if (now < UniversalMidiLearn.captureReadyAt) {
                            UniversalMidiLearn.captureBaseline[bKey] = val;
                            return;
                        }
                        if (now < UniversalMidiLearn.suppressTargetSelectUntil) return;

                        var prevVal = UniversalMidiLearn.captureBaseline[bKey];
                        if (prevVal === val) return;

                        UniversalMidiLearn.suppressTargetSelectUntil = now + 350;
                        UniversalMidiLearn.isNeutralizing = true;
                        try {
                            if (typeof prevVal === "number") {
                                engine.setValue(item.group, item.name, prevVal);
                                UniversalMidiLearn.captureBaseline[bKey] = prevVal;
                            }
                        } catch (e) {}
                        UniversalMidiLearn.isNeutralizing = false;

                        try {
                            UniversalMidiLearn.setUiState(1, item.id);
                            engine.setValue("[MidiLearn]", "selected_slot", 0);
                            UniversalMidiLearn.refreshSlotUI();
                            UniversalMidiLearn.refreshMappedHighlights();
                            if (UniversalMidiLearn.getSlotsForTarget(item.id).length > 0) {
                                UniversalMidiLearn.openPopupForTarget(item.id);
                            }
                        } catch (e) {}
                        print("[Universal-MidiLearn] Objetivo capturado: #" + item.id + " - " + item.label);
                    });
                    if (conn) UniversalMidiLearn.captureConnections.push(conn);
                } catch (e) {}
            })(UniversalMidiLearn.CATALOG[ids[i]]);
        }
        print("[Universal-MidiLearn] Captura en pantalla activa (" + UniversalMidiLearn.captureConnections.length + " controles).");
    },

    // Llamado desde Mixxx-To-Luces-Bridge.js (único con acceso a loopMIDI Port)
    initCoordinator: function () {
        UniversalMidiLearn.buildCatalog();
        UniversalMidiLearn.isCoordinator = true;

        var tryBind = function () {
            if (UniversalMidiLearn.boundCoordinator) return;
            try {
                var testConn = engine.makeConnection("[MidiLearn]", "step_state", function (v) {
                    if (UniversalMidiLearn.isRestoringUi) return;
                    if (Math.round(v || 0) !== UniversalMidiLearn.expectedStepState) {
                        UniversalMidiLearn.setUiState(UniversalMidiLearn.expectedStepState, undefined);
                    }
                });
                if (!testConn) return;

                engine.makeConnection("[MidiLearn]", "target_id", function (v) {
                    if (UniversalMidiLearn.isRestoringUi) return;
                    if (Math.round(v || 0) !== UniversalMidiLearn.expectedTargetId) {
                        UniversalMidiLearn.setUiState(undefined, UniversalMidiLearn.expectedTargetId);
                    }
                });

                UniversalMidiLearn.boundCoordinator = true;
                UniversalMidiLearn.boundSkin = true;
                if (UniversalMidiLearn.pollTimerId) {
                    engine.stopTimer(UniversalMidiLearn.pollTimerId);
                    UniversalMidiLearn.pollTimerId = 0;
                }

                // Activar/Desactivar captura bajo demanda al entrar/salir de MIDI Learn
                engine.makeConnection("[Skin]", "midi_learn_active", function (val) {
                    var active = (val > 0);
                    UniversalMidiLearn.learnActive = active;
                    if (active) {
                        UniversalMidiLearn.setUiState(0, 0);
                        engine.setValue("[MidiLearn]", "assigned_ctrl_id", 0);
                        engine.setValue("[MidiLearn]", "assigned_count", 0);
                        UniversalMidiLearn.connectCaptureListeners();
                        UniversalMidiLearn.refreshMappedHighlights();
                    } else {
                        UniversalMidiLearn.disconnectCaptureListeners();
                        UniversalMidiLearn.setUiState(0, 0);
                        UniversalMidiLearn.refreshMappedHighlights();
                        UniversalMidiLearn.sendBridgeSysex([0xF0, 0x7D, 0x06, 0xF7]);
                    }
                });
                var curLearn = (engine.getValue("[Skin]", "midi_learn_active") > 0);
                UniversalMidiLearn.learnActive = curLearn;
                if (curLearn) {
                    UniversalMidiLearn.connectCaptureListeners();
                    UniversalMidiLearn.refreshSlotUI();
                    UniversalMidiLearn.setUiState(0, 0);
                    UniversalMidiLearn.refreshMappedHighlights();
                }

                // Interceptores seguros (WidgetStack Page 1) para HotCues, Play y Cue
                var findTargetId = function (grp, nm) {
                    var ids = UniversalMidiLearn.CATALOG_IDS;
                    for (var ii = 0; ii < ids.length; ii++) {
                        var it = UniversalMidiLearn.CATALOG[ids[ii]];
                        if (it && it.group === grp && it.name === nm) return it.id;
                    }
                    return 0;
                };
                var bindPick = function (grp, nm, pickKey) {
                    var tid = findTargetId(grp, nm);
                    if (!tid) return;
                    engine.makeConnection("[MidiLearn]", pickKey, function (v) {
                        if (v <= 0) return;
                        engine.setValue("[MidiLearn]", pickKey, 0);
                        if (!UniversalMidiLearn.learnActive) return;
                        UniversalMidiLearn.setUiState(1, tid);
                        engine.setValue("[MidiLearn]", "selected_slot", 0);
                        UniversalMidiLearn.refreshSlotUI();
                        UniversalMidiLearn.refreshMappedHighlights();
                        if (UniversalMidiLearn.getSlotsForTarget(tid).length > 0) {
                            UniversalMidiLearn.openPopupForTarget(tid);
                        }
                    });
                };
                for (var dk = 1; dk <= 4; dk++) {
                    var gStr = "[Channel" + dk + "]";
                    bindPick(gStr, "play", "pick_" + gStr + "_play");
                    bindPick(gStr, "cue_default", "pick_" + gStr + "_cue_default");
                    for (var hc = 1; hc <= 8; hc++) {
                        bindPick(gStr, "hotcue_" + hc + "_activate", "pick_" + gStr + "_hotcue_" + hc);
                    }
                }

                // Navegacion segura de objetivo (< / >)
                var stepTarget = function (delta) {
                    var ids = UniversalMidiLearn.CATALOG_IDS;
                    if (!ids.length) return;
                    var cur = Math.round(engine.getValue("[MidiLearn]", "target_id") || 0);
                    var idx = ids.indexOf(cur);
                    if (idx === -1) {
                        var playIdx = ids.indexOf(29);
                        idx = (delta > 0 && playIdx !== -1) ? playIdx : ((delta > 0) ? 0 : (ids.length - 1));
                    } else {
                        idx = (idx + delta + ids.length) % ids.length;
                    }
                    UniversalMidiLearn.setUiState(1, ids[idx]);
                    engine.setValue("[MidiLearn]", "selected_slot", 0);
                    UniversalMidiLearn.refreshSlotUI();
                };
                engine.makeConnection("[MidiLearn]", "target_prev", function (v) { if (v > 0) stepTarget(-1); });
                engine.makeConnection("[MidiLearn]", "target_next", function (v) { if (v > 0) stepTarget(1); });

                // Navegacion de slots multi-controlador
                var stepSlot = function (delta) {
                    var cnt = Math.round(engine.getValue("[MidiLearn]", "assigned_count") || 0);
                    if (cnt <= 1) return;
                    var cur = Math.round(engine.getValue("[MidiLearn]", "selected_slot") || 0);
                    engine.setValue("[MidiLearn]", "selected_slot", (cur + delta + cnt) % cnt);
                    UniversalMidiLearn.refreshSlotUI();
                };
                engine.makeConnection("[MidiLearn]", "slot_prev", function (v) { if (v > 0) stepSlot(-1); });
                engine.makeConnection("[MidiLearn]", "slot_next", function (v) { if (v > 0) stepSlot(1); });

                // Cambio de modo (SysEx 0x05) — 0:Toggle, 1:Hold, 2:Abs, 3:Rel, 4:Trigger
                engine.makeConnection("[MidiLearn]", "assigned_mode", function (v) {
                    if (!UniversalMidiLearn.learnActive) return;
                    var mode = Math.round(v || 0) & 0x07;
                    var targetId = Math.round(engine.getValue("[MidiLearn]", "target_id") || 0);
                    var slots = UniversalMidiLearn.getSlotsForTarget(targetId);
                    if (!slots.length) return;

                    var selSlot = Math.round(engine.getValue("[MidiLearn]", "selected_slot") || 0);
                    var slot = (selSlot >= 0 && selSlot < slots.length) ? slots[selSlot] : slots[slots.length - 1];
                    var prefKey = UniversalMidiLearn.lastLearnedKeyByTarget[targetId];
                    if (selSlot < 0 || selSlot >= slots.length) {
                        for (var si = 0; si < slots.length; si++) {
                            if (slots[si].key === prefKey) {
                                slot = slots[si];
                                break;
                            }
                        }
                    }
                    if (!slot || slot.entry.mode === mode) return;
                    slot.entry.mode = mode;

                    var parts = slot.key.split("_");
                    var cId = parseInt(parts[0], 10);
                    var st = parseInt(parts[1], 10);
                    var num = parseInt(parts[2], 10);
                    UniversalMidiLearn.publishSyncEvent(5, cId, st, num, mode, targetId);
                    UniversalMidiLearn.sendBridgeSysex([
                        0xF0, 0x7D, 0x05,
                        cId & 0x7F, (st >> 4) & 0x0F, st & 0x0F, num & 0x7F, mode & 0x07,
                        0xF7
                    ]);
                });

                // Escuchar ring buffer para persistir en Python Bridge cuando un controlador aprende un mapeo
                engine.makeConnection("[MidiLearn]", "sync_seq", function (seqVal) {
                    var seq = Math.round(seqVal || 0);
                    if (seq <= 0 || seq === UniversalMidiLearn.lastSyncSeq) return;
                    var start = Math.max(UniversalMidiLearn.lastSyncSeq + 1, seq - 3);
                    for (var s = start; s <= seq; s++) {
                        var payload = engine.getValue("[MidiLearn]", "sync_msg_" + (s % 4));
                        var msg = UniversalMidiLearn.decodeSyncPayload(payload);
                        if (!msg) continue;
                        if (msg.op === 1 && msg.targetId > 0) {
                            var item = UniversalMidiLearn.CATALOG[msg.targetId];
                            if (!item) continue;
                            var key = msg.ctrlId + "_" + msg.normStatus + "_" + msg.control;
                            CustomMidiMappings[key] = {
                                group: item.group,
                                name: item.name,
                                mode: msg.mode,
                                ctrlId: msg.ctrlId,
                                ctrlName: UniversalMidiLearn.CONTROLLER_NAMES[msg.ctrlId] || ("MIDI #" + msg.ctrlId),
                                ch: (msg.normStatus & 0x0F) + 1,
                                num: msg.control,
                                isCC: ((msg.normStatus & 0xF0) === 0xB0),
                                targetId: msg.targetId
                            };
                            UniversalMidiLearn.setUiState(2, undefined);
                            UniversalMidiLearn.refreshSlotUI();
                            UniversalMidiLearn.sendBridgeSysex([
                                0xF0, 0x7D, 0x01,
                                msg.ctrlId & 0x7F,
                                (msg.normStatus >> 4) & 0x0F,
                                msg.normStatus & 0x0F,
                                msg.control & 0x7F,
                                msg.mode & 0x03,
                                (msg.targetId >> 7) & 0x7F,
                                msg.targetId & 0x7F,
                                0xF7
                            ]);
                        }
                    }
                    UniversalMidiLearn.lastSyncSeq = seq;
                });

                // Borrar solo el slot seleccionado (SysEx 0x04)
                engine.makeConnection("[MidiLearn]", "clear_slot", function (val) {
                    if (val <= 0) return;
                    var targetId = Math.round(engine.getValue("[MidiLearn]", "target_id") || 0);
                    var slots = UniversalMidiLearn.getSlotsForTarget(targetId);
                    var sel = Math.round(engine.getValue("[MidiLearn]", "selected_slot") || 0);
                    if (!slots.length || !slots[sel]) return;
                    var slot = slots[sel];
                    delete CustomMidiMappings[slot.key];

                    var parts = slot.key.split("_");
                    var cId = parseInt(parts[0], 10);
                    var st = parseInt(parts[1], 10);
                    var num = parseInt(parts[2], 10);
                    UniversalMidiLearn.publishSyncEvent(4, cId, st, num, 0, targetId);
                    UniversalMidiLearn.sendBridgeSysex([
                        0xF0, 0x7D, 0x04,
                        cId & 0x7F, (st >> 4) & 0x0F, st & 0x0F, num & 0x7F,
                        0xF7
                    ]);
                    UniversalMidiLearn.setUiState(3, undefined);
                    UniversalMidiLearn.refreshSlotUI();
                });

                // Borrar todos los slots de una función (SysEx 0x02)
                engine.makeConnection("[MidiLearn]", "clear_selected", function (val) {
                    if (val <= 0) return;
                    var targetId = Math.round(engine.getValue("[MidiLearn]", "target_id") || 0);
                    if (targetId <= 0) return;
                    for (var k in CustomMidiMappings) {
                        if (CustomMidiMappings[k] && CustomMidiMappings[k].targetId === targetId) {
                            delete CustomMidiMappings[k];
                        }
                    }
                    UniversalMidiLearn.publishSyncEvent(2, 0, 0, 0, 0, targetId);
                    UniversalMidiLearn.sendBridgeSysex([
                        0xF0, 0x7D, 0x02,
                        (targetId >> 7) & 0x7F, targetId & 0x7F,
                        0xF7
                    ]);
                    UniversalMidiLearn.setUiState(3, undefined);
                    UniversalMidiLearn.refreshSlotUI();
                });

                // Restaurar todos los mapeos (SysEx 0x03)
                engine.makeConnection("[MidiLearn]", "reset_all", function (val) {
                    if (val <= 0) return;
                    for (var k in CustomMidiMappings) delete CustomMidiMappings[k];
                    UniversalMidiLearn.publishSyncEvent(3, 0, 0, 0, 0, 0);
                    UniversalMidiLearn.sendBridgeSysex([0xF0, 0x7D, 0x03, 0xF7]);
                    UniversalMidiLearn.setUiState(3, 0);
                    UniversalMidiLearn.refreshSlotUI();
                    UniversalMidiLearn.refreshMappedHighlights();
                });

                // Exportar / Importar Copia de Seguridad (SysEx 0x07 / 0x08)
                engine.makeConnection("[MidiLearn]", "export_backup", function (val) {
                    if (val <= 0) return;
                    UniversalMidiLearn.sendBridgeSysex([0xF0, 0x7D, 0x07, 0xF7]);
                });
                engine.makeConnection("[MidiLearn]", "import_backup", function (val) {
                    if (val <= 0) return;
                    UniversalMidiLearn.sendBridgeSysex([0xF0, 0x7D, 0x08, 0xF7]);
                });

                print("[Universal-MidiLearn] Coordinador v2 activo (" + UniversalMidiLearn.CATALOG_IDS.length + " controles).");
            } catch (e) {
                print("[Universal-MidiLearn Error] " + e);
            }
        };

        UniversalMidiLearn.pollTimerId = engine.beginTimer(1200, tryBind, false);
        tryBind();
    },

    isMixxxMidiCall: function (args) {
        if (!args || args.length !== 5) return false;
        return (
            typeof args[0] === "number" &&
            typeof args[1] === "number" &&
            typeof args[2] === "number" &&
            typeof args[3] === "number" &&
            args[3] >= 0x80 && args[3] <= 0xEF &&
            typeof args[4] === "string"
        );
    },

    isKeyClaimedByCustom: function (ctrlId, normStatus, control) {
        var key = ctrlId + "_" + normStatus + "_" + control;
        return !!CustomMidiMappings[key];
    },

    syncLedConnections: function () {
        var needed = {};
        var myId = UniversalMidiLearn.controllerId;
        for (var k in CustomMidiMappings) {
            var m = CustomMidiMappings[k];
            if (!m || m.ctrlId !== myId) continue;
            var gk = m.group + "," + m.name;
            if (!needed[gk]) needed[gk] = [];
            needed[gk].push(m);
        }

        // Desconectar listeners LED obsoletos
        for (var existingKey in UniversalMidiLearn.activeLedConnections) {
            if (!needed[existingKey]) {
                try {
                    UniversalMidiLearn.activeLedConnections[existingKey].disconnect();
                } catch (e) {}
                delete UniversalMidiLearn.activeLedConnections[existingKey];
            }
        }

        // Conectar nuevos listeners LED
        for (var gk2 in needed) {
            if (UniversalMidiLearn.activeLedConnections[gk2]) continue;
            (function (groupNameKey, mappingsList) {
                var grp = mappingsList[0].group;
                var nm = mappingsList[0].name;
                try {
                    var conn = engine.makeConnection(grp, nm, function (val) {
                        var ctrlObj = UniversalMidiLearn.attachedControllerObj;
                        for (var i = 0; i < mappingsList.length; i++) {
                            var entry = mappingsList[i];
                            if (entry.isCC && entry.mode >= 2) continue;
                            var st = (entry.isCC ? 0xB0 : 0x90) | ((entry.ch - 1) & 0x0F);
                            var vel = (val > 0) ? 127 : 0;
                            if (ctrlObj && typeof ctrlObj.sendLed === "function") {
                                ctrlObj.sendLed(st, entry.num, vel);
                            } else if (typeof midi !== "undefined" && typeof midi.sendShortMsg === "function") {
                                if (UniversalMidiLearn.controllerId === 1) continue; // Launchpad protegido por LP PROG
                                midi._origSendShortMsg
                                    ? midi._origSendShortMsg.call(midi, st, entry.num, vel)
                                    : midi.sendShortMsg(st, entry.num, vel);
                            }
                        }
                    });
                    if (conn) {
                        UniversalMidiLearn.activeLedConnections[groupNameKey] = conn;
                        conn.trigger();
                    }
                } catch (e) {}
            })(gk2, needed[gk2]);
        }
    },

    attachToController: function (ctrlObj, explicitCtrlId, ctrlName) {
        UniversalMidiLearn.buildCatalog();
        var ctrlId = UniversalMidiLearn.resolveControllerId(explicitCtrlId, ctrlName);
        UniversalMidiLearn.controllerId = ctrlId;
        UniversalMidiLearn.controllerName = ctrlName;
        UniversalMidiLearn.attachedControllerObj = ctrlObj;

        // Nota: en Mixxx 2.5 QJSEngine, midi.sendShortMsg es propiedad read-only de C++;
        // no sobrescribir midi.sendShortMsg directamente.

        var bindSync = function () {
            try {
                var conn = engine.makeConnection("[MidiLearn]", "sync_seq", function (seqVal) {
                    var seq = Math.round(seqVal || 0);
                    if (seq <= 0 || seq === UniversalMidiLearn.lastSyncSeq) return;
                    var start = Math.max(UniversalMidiLearn.lastSyncSeq + 1, seq - 3);
                    for (var s = start; s <= seq; s++) {
                        var payload = engine.getValue("[MidiLearn]", "sync_msg_" + (s % 4));
                        var msg = UniversalMidiLearn.decodeSyncPayload(payload);
                        if (!msg) continue;

                        if (msg.op === 3) {
                            for (var k in CustomMidiMappings) delete CustomMidiMappings[k];
                        } else if (msg.op === 2) {
                            for (var k2 in CustomMidiMappings) {
                                if (CustomMidiMappings[k2] && CustomMidiMappings[k2].targetId === msg.targetId) {
                                    delete CustomMidiMappings[k2];
                                }
                            }
                        } else if (msg.op === 4) {
                            delete CustomMidiMappings[msg.ctrlId + "_" + msg.normStatus + "_" + msg.control];
                        } else if (msg.op === 5) {
                            var mk5 = msg.ctrlId + "_" + msg.normStatus + "_" + msg.control;
                            if (CustomMidiMappings[mk5]) CustomMidiMappings[mk5].mode = msg.mode;
                        } else if (msg.op === 1 && msg.targetId > 0) {
                            var item = UniversalMidiLearn.CATALOG[msg.targetId];
                            if (item) {
                                var mk1 = msg.ctrlId + "_" + msg.normStatus + "_" + msg.control;
                                CustomMidiMappings[mk1] = {
                                    group: item.group,
                                    name: item.name,
                                    mode: msg.mode,
                                    ctrlId: msg.ctrlId,
                                    ctrlName: UniversalMidiLearn.CONTROLLER_NAMES[msg.ctrlId] || ("MIDI #" + msg.ctrlId),
                                    ch: (msg.normStatus & 0x0F) + 1,
                                    num: msg.control,
                                    isCC: ((msg.normStatus & 0xF0) === 0xB0),
                                    targetId: msg.targetId
                                };
                            }
                        }
                    }
                    UniversalMidiLearn.lastSyncSeq = seq;
                    UniversalMidiLearn.syncLedConnections();
                    if (ctrlObj && typeof ctrlObj.refreshAllLeds === "function") {
                        try { ctrlObj.refreshAllLeds(); } catch (e) {}
                    }
                });
                if (!conn) return false;

                engine.makeConnection("[Skin]", "midi_learn_active", function (val) {
                    UniversalMidiLearn.learnActive = (val > 0);
                });
                UniversalMidiLearn.learnActive = (engine.getValue("[Skin]", "midi_learn_active") > 0);
                UniversalMidiLearn.boundSkin = true;
                UniversalMidiLearn.syncLedConnections();
                return true;
            } catch (e) {
                return false;
            }
        };

        var syncTimer = engine.beginTimer(1200, function () {
            if (bindSync()) engine.stopTimer(syncTimer);
        }, false);
        bindSync();

        var skipMethods = {
            init: true, shutdown: true, allLedsOff: true, refreshOutputs: true,
            refreshDeckLeds: true, initDeckListeners: true, setDeckLayer: true,
            bindScratchListener: true, previewPlayChanged: true, bindAllLedFeedback: true,
            bindSingleLedFeedback: true, bindCustomLedFeedback: true, refreshAllLeds: true,
            setupScreenTargetInterceptors: true, setLearnMode: true, enableProgrammerMode: true,
            sendLed: true, onMappingLearned: true, updateBpmDisplay: true, onBpmChange: true,
            initFX: true, applyFxRouting: true, updateFxLeds: true, setSkinActive: true,
            sendPadMidi: true, setPadLed: true
        };

        for (var prop in ctrlObj) {
            if (!prop || /^[A-Z]/.test(prop) || skipMethods[prop]) continue;
            var fn = ctrlObj[prop];
            if (typeof fn === "function" && !fn._midiLearnWrapped) {
                if (fn.prototype && Object.keys(fn.prototype).length > 0) continue;
                (function (fnName, origFn) {
                    var wrapped = function (channel, control, value, status, group) {
                        if (UniversalMidiLearn.isMixxxMidiCall(arguments)) {
                            if (UniversalMidiLearn.handleHardwareMidi(ctrlId, channel, control, value, status, group)) {
                                return;
                            }
                        }
                        return origFn.apply(this, arguments);
                    };
                    wrapped.prototype = origFn.prototype;
                    wrapped._midiLearnWrapped = true;
                    ctrlObj[fnName] = wrapped;
                })(prop, fn);
            }
        }

        if (typeof components !== "undefined") {
            var wrapComp = function (proto) {
                if (!proto || !proto.input || proto.input._midiLearnWrapped) return;
                var origIn = proto.input;
                var w = function (channel, control, value, status, group) {
                    if (UniversalMidiLearn.isMixxxMidiCall(arguments)) {
                        if (UniversalMidiLearn.handleHardwareMidi(ctrlId, channel, control, value, status, group)) {
                            return;
                        }
                    }
                    return origIn.apply(this, arguments);
                };
                w._midiLearnWrapped = true;
                proto.input = w;
            };
            wrapComp(components.Button && components.Button.prototype);
            wrapComp(components.Pot && components.Pot.prototype);
        }

        print("[Universal-MidiLearn] Activo en: " + ctrlName + " (ctrlId=" + ctrlId + ")");
    },

    handleHardwareMidi: function (ctrlId, channel, control, value, status, group) {
        var resolvedId = UniversalMidiLearn.resolveControllerId(ctrlId, UniversalMidiLearn.controllerName);
        var op = status & 0xF0;
        var normStatus = UniversalMidiLearn.normalizeStatus(status);
        var isNotePress = (op === 0x90 && value > 0);
        var isNoteRelease = (op === 0x80 || (op === 0x90 && value === 0));
        var isCC = (op === 0xB0);

        var isLearningNow = UniversalMidiLearn.learnActive;
        if (!isLearningNow) {
            try {
                isLearningNow = (engine.getValue("[Skin]", "midi_learn_active") > 0);
                UniversalMidiLearn.learnActive = isLearningNow;
            } catch (e) {}
        }

        if (isLearningNow) {
            // Filtrar solo Note Off; aceptar Note On y CC (incluyendo value === 0)
            if (isNoteRelease) return true;

            var key = resolvedId + "_" + normStatus + "_" + control;
            var targetId = 0;
            try {
                targetId = Math.round(engine.getValue("[MidiLearn]", "target_id") || 0);
            } catch (e) {}

            // Si aun no elegiste funcion en pantalla y pulsas un pad ya mapeado, mostrarlo en la barra e iluminarlo en el skin
            if (targetId <= 0) {
                var existing = CustomMidiMappings[key];
                if (existing && existing.targetId > 0) {
                    try {
                        engine.setValue("[MidiLearn]", "target_id", existing.targetId);
                        engine.setValue("[MidiLearn]", "assigned_mode", existing.mode || 0);
                        engine.setValue("[MidiLearn]", "step_state", 1);
                        UniversalMidiLearn.flashSkinControl(existing.group, existing.name);
                    } catch (e) {}
                }
                return true;
            }

            var now = new Date().getTime();
            if (isCC && UniversalMidiLearn.learnDebounce[key] && now - UniversalMidiLearn.learnDebounce[key] < 250) {
                return true;
            }
            UniversalMidiLearn.learnDebounce[key] = now;

            var item = UniversalMidiLearn.CATALOG[targetId];
            var defMode = UniversalMidiLearn.detectAutoMode(item, value, isCC);
            try {
                engine.setValue("[MidiLearn]", "assigned_mode", defMode);
            } catch (e) {}
            UniversalMidiLearn.lastLearnedKeyByTarget[targetId] = key;

            CustomMidiMappings[key] = {
                group: item ? item.group : "[Channel1]",
                name: item ? item.name : "play",
                mode: defMode,
                ctrlId: resolvedId,
                ctrlName: UniversalMidiLearn.CONTROLLER_NAMES[resolvedId] || UniversalMidiLearn.controllerName,
                ch: (normStatus & 0x0F) + 1,
                num: control,
                isCC: isCC,
                targetId: targetId
            };

            UniversalMidiLearn.publishSyncEvent(1, resolvedId, normStatus, control, defMode, targetId);
            UniversalMidiLearn.syncLedConnections();
            try {
                UniversalMidiLearn.setUiState(2, targetId);
                UniversalMidiLearn.refreshSlotUI();
                UniversalMidiLearn.refreshMappedHighlights();
            } catch (e) {}

            if (UniversalMidiLearn.attachedControllerObj && typeof UniversalMidiLearn.attachedControllerObj.onMappingLearned === "function") {
                try {
                    UniversalMidiLearn.attachedControllerObj.onMappingLearned(normStatus, control, targetId);
                } catch (e) {}
            }
            return true;
        }

        var mapKey = resolvedId + "_" + normStatus + "_" + control;
        var entry = CustomMidiMappings[mapKey];
        if (!entry) return false;

        var effPress = isNotePress;
        var effRelease = isNoteRelease;
        if (isCC && (entry.mode === 0 || entry.mode === 1)) {
            if (!UniversalMidiLearn._ccPrevHigh) UniversalMidiLearn._ccPrevHigh = {};
            var wasHigh = !!UniversalMidiLearn._ccPrevHigh[mapKey];
            var isHigh = (value >= 64);
            UniversalMidiLearn._ccPrevHigh[mapKey] = isHigh;
            effPress = (!wasHigh && isHigh);
            effRelease = (wasHigh && !isHigh);
        }

        UniversalMidiLearn.executeMappedControl(entry, value, effPress, effRelease);
        return true;
    },

    flashSkinControl: function (grp, nm) {
        try {
            var indName = nm;
            if (nm === "play") indName = "play_indicator";
            else if (nm === "cue_default") indName = "cue_indicator";
            var prev = engine.getValue(grp, indName);
            UniversalMidiLearn.isNeutralizing = true;
            engine.setValue(grp, indName, prev > 0 ? 0 : 1);
            UniversalMidiLearn.isNeutralizing = false;
            engine.beginTimer(200, function () {
                try {
                    UniversalMidiLearn.isNeutralizing = true;
                    engine.setValue(grp, indName, prev);
                    UniversalMidiLearn.isNeutralizing = false;
                } catch (e) {}
            }, true);
        } catch (e) {
            UniversalMidiLearn.isNeutralizing = false;
        }
    },

    flashMidiActivity: function () {
        try {
            engine.setValue("[MidiLearn]", "midi_activity", 1);
            if (UniversalMidiLearn._actTimer) {
                engine.stopTimer(UniversalMidiLearn._actTimer);
            }
            UniversalMidiLearn._actTimer = engine.beginTimer(140, function () {
                UniversalMidiLearn._actTimer = 0;
                try { engine.setValue("[MidiLearn]", "midi_activity", 0); } catch (e) {}
            }, true);
        } catch (e) {}
    },

    detectAutoMode: function (item, value, isCC) {
        if (!item) return isCC ? 2 : 0;
        var t = (item.type || "").toLowerCase();
        var nm = (item.name || "").toLowerCase();
        if (t === "knob" || t === "fader" || t === "slider" || t === "encoder" || t === "pot" || t === "rotary" || t === "abs" || t === "rel") {
            if (item.defaultMode === 3) return 3;
            if (isCC && (value === 1 || value === 2 || value === 63 || value === 65 || value === 127)) return 3;
            return 2;
        }
        if (nm.indexOf("hotcue_") === 0 && nm.indexOf("_activate") !== -1) return 1;
        if (nm === "cue_default") return 1;
        if (t === "hold" || t === "momentary") return 1;
        if (t === "trigger" || t === "cycle") return 4;
        return (typeof item.defaultMode === "number") ? item.defaultMode : 0;
    },

    executeMappedControl: function (entry, value, isPress, isRelease) {
        var item = entry.targetId ? UniversalMidiLearn.CATALOG[entry.targetId] : null;
        var grp = entry.group || (item ? item.group : "");
        var nm = entry.name || (item ? item.name : "");
        if (!grp || !nm) return;

        if (isPress || entry.isCC) {
            UniversalMidiLearn.flashMidiActivity();
            if (isPress && (nm === "play" || nm === "cue_default")) {
                try {
                    if (engine.getValue(grp, "track_loaded") <= 0) {
                        UniversalMidiLearn.flashSkinControl(grp, nm);
                    }
                } catch (e) {}
            }
        }

        var mode = (typeof entry.mode === "number") ? entry.mode : (item ? (item.defaultMode || 0) : 0);
        var cType = item ? item.type : "toggle";

        try {
            if (mode === 4) {
                // Trigger (disparo único / cycle)
                if (cType === "cycle") {
                    if (isPress) {
                        var curValT = Math.round(engine.getValue(grp, nm) || 0);
                        var nextValT = (curValT + 1) % (item.maxVal || 4);
                        engine.setValue(grp, nm, nextValT);
                    }
                } else if (isPress) {
                    engine.setValue(grp, nm, 1);
                    engine.beginTimer(120, function () { engine.setValue(grp, nm, 0); }, true);
                }
            } else if (mode === 2) {
                // Absoluto
                var normVal = Math.max(0.0, Math.min(1.0, value / 127.0));
                engine.setParameter(grp, nm, normVal);
            } else if (mode === 3) {
                // Relativo (complemento a 2; val === 64 o 0 es sin cambio)
                if (value === 0 || value === 64) return;
                var delta = (value < 64) ? value : -(128 - value);
                var curP = engine.getParameter(grp, nm);
                var nextP = Math.max(0.0, Math.min(1.0, curP + (delta * 0.015)));
                engine.setParameter(grp, nm, nextP);
            } else if (cType === "cycle" && mode === 0) {
                if (isPress) {
                    var curVal = Math.round(engine.getValue(grp, nm) || 0);
                    var nextVal = (curVal + 1) % (item.maxVal || 4);
                    engine.setValue(grp, nm, nextVal);
                }
            } else if (cType === "trigger" && mode === 0) {
                if (isPress) {
                    engine.setValue(grp, nm, 1);
                    engine.beginTimer(120, function () { engine.setValue(grp, nm, 0); }, true);
                }
            } else if (mode === 1) {
                // Momentary
                if (isPress) engine.setValue(grp, nm, 1);
                else if (isRelease) engine.setValue(grp, nm, 0);
            } else {
                // Toggle (mode === 0)
                if (isPress) {
                    var cur = engine.getValue(grp, nm);
                    engine.setValue(grp, nm, (cur > 0) ? 0 : 1);
                }
            }
        } catch (e) {}
    },

    refreshMappedHighlights: function () {
        var active = UniversalMidiLearn.learnActive;
        var waitingId = (active && UniversalMidiLearn.expectedStepState === 1) ? UniversalMidiLearn.expectedTargetId : 0;
        var mappedByTarget = {};
        if (active) {
            for (var k in CustomMidiMappings) {
                var m = CustomMidiMappings[k];
                if (m && m.targetId > 0) mappedByTarget[m.targetId] = true;
            }
        }
        var ids = UniversalMidiLearn.CATALOG_IDS;
        for (var i = 0; i < ids.length; i++) {
            var it = UniversalMidiLearn.CATALOG[ids[i]];
            if (!it) continue;
            var hlKey = null;
            if (it.name === "play" || it.name === "cue_default") {
                hlKey = "hl_" + it.group + "_" + it.name;
            } else if (it.name.indexOf("hotcue_") === 0 && it.name.indexOf("_activate") !== -1) {
                var numStr = it.name.replace("hotcue_", "").replace("_activate", "");
                hlKey = "hl_" + it.group + "_hotcue_" + numStr;
            }
            if (hlKey) {
                var val = 0;
                if (active) {
                    if (it.id === waitingId) val = 2;
                    else if (mappedByTarget[it.id]) val = 1;
                }
                try { engine.setValue("[MidiLearn]", hlKey, val); } catch (e) {}
            }
        }
    },

    openPopupForTarget: function (targetId) {
        if (!targetId || targetId <= 0) return;
        UniversalMidiLearn.sendBridgeSysex([
            0xF0, 0x7D, 0x09,
            (targetId >> 7) & 0x7F,
            targetId & 0x7F,
            0xF7
        ]);
    },

    onPopupAction: function (control, value) {
        try {
            if (control === 100) {
                engine.setValue("[MidiLearn]", "selected_slot", Math.round(value));
                UniversalMidiLearn.refreshSlotUI();
            } else if (control === 101) {
                engine.setValue("[MidiLearn]", "assigned_mode", Math.round(value) & 0x07);
                UniversalMidiLearn.refreshSlotUI();
            } else if (control === 102) {
                if (value === 1) {
                    UniversalMidiLearn.setUiState(1, UniversalMidiLearn.expectedTargetId);
                    UniversalMidiLearn.refreshMappedHighlights();
                } else if (value === 2) {
                    engine.setValue("[MidiLearn]", "clear_slot", 1);
                    UniversalMidiLearn.refreshMappedHighlights();
                } else if (value === 3) {
                    engine.setValue("[MidiLearn]", "clear_selected", 1);
                    UniversalMidiLearn.refreshMappedHighlights();
                }
            }
        } catch (e) {}
    }
};
