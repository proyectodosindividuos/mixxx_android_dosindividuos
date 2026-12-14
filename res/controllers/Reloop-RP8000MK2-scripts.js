/**
 * Reloop RP-8000 MK2 Custom Mapping for Mixxx 2.5+
 * Dual Turntable Architecture with Dynamic Pad-based Deck Selection
 * 
 * Features:
 * - Unassigned startup: Pads 1-4 illuminate in Deck colors (Green=1, Blue=2, Orange=3, Magenta=4).
 * - Instant Deck selection by tapping Pad 1..4.
 * - On-the-fly Deck reassignment via USER mode button.
 * - Full Serato SysEx protocol for 7-Segment/OLED LCD screen (BPM & Pitch toggle).
 * - Multi-Channel support: Native Serato Channels 12..15 (Decks 1..4) + Standard Channels 1..4.
 * - Dual Note Range support: Handles both 0x01..0x08 and 0x14..0x1B pad messages.
 * - Trax Encoder for library scrolling and pushing to load track to active Deck.
 * - 6 Performance Pad Modes: Hot Cues (RGB zero-lag), Stems (Vocals, Melody, Bass, Drums mute/solo),
 *   Pitch Play (semitone key shifting), Samplers (1-8), Auto Loops / Rolls, Platter Play.
 * - Background Heartbeat / Keep-alive timer restoring display and LEDs on hardware power-cycles.
 */

var ReloopRP8000MK2 = {};

// Color lookup table (Reloop 2-bit per channel RGB + bright bit)
// velocity = (bright ? 0x40 : 0x00) | ((r & 3) << 4) | ((g & 3) << 2) | ((b & 3) << 0)
ReloopRP8000MK2.COLORS = {
    OFF: 0x00,
    RED_BRIGHT: 0x70,     // [3, 0, 0] bright
    RED_DIM: 0x10,        // [1, 0, 0] dim
    GREEN_BRIGHT: 0x4C,   // [0, 3, 0] bright
    GREEN_DIM: 0x04,      // [0, 1, 0] dim
    BLUE_BRIGHT: 0x43,    // [0, 0, 3] bright
    BLUE_DIM: 0x01,       // [0, 0, 1] dim
    ORANGE_BRIGHT: 0x78,  // [3, 2, 0] bright
    ORANGE_DIM: 0x14,     // [1, 1, 0] dim
    MAGENTA_BRIGHT: 0x73, // [3, 0, 3] bright
    MAGENTA_DIM: 0x11,    // [1, 0, 1] dim
    CYAN_BRIGHT: 0x4F,    // [0, 3, 3] bright
    CYAN_DIM: 0x05,       // [0, 1, 1] dim
    YELLOW_BRIGHT: 0x7C,  // [3, 3, 0] bright
    YELLOW_DIM: 0x14,     // [1, 1, 0] dim
    AMBER_BRIGHT: 0x78,   // [3, 2, 0] bright
    WHITE_BRIGHT: 0x7F,   // [3, 3, 3] bright
    WHITE_DIM: 0x15       // [1, 1, 1] dim
};

// Deck color scheme for Pads 1..4 in Deck Selection Mode
ReloopRP8000MK2.DECK_COLORS = {
    1: { bright: ReloopRP8000MK2.COLORS.GREEN_BRIGHT, dim: ReloopRP8000MK2.COLORS.GREEN_DIM },
    2: { bright: ReloopRP8000MK2.COLORS.BLUE_BRIGHT, dim: ReloopRP8000MK2.COLORS.BLUE_DIM },
    3: { bright: ReloopRP8000MK2.COLORS.ORANGE_BRIGHT, dim: ReloopRP8000MK2.COLORS.ORANGE_DIM },
    4: { bright: ReloopRP8000MK2.COLORS.MAGENTA_BRIGHT, dim: ReloopRP8000MK2.COLORS.MAGENTA_DIM }
};

// Channels to broadcast to (Channels 1..4, Pad Bus 6..9 and Serato Channels 12..15)
ReloopRP8000MK2.BROADCAST_CHANNELS = [0, 1, 2, 3, 5, 6, 7, 8, 11, 12, 13, 14];

// Semitone offsets for Pitch Play (Pads 1..8)
ReloopRP8000MK2.pitchSemitones = [-4, -3, -2, -1, 1, 2, 3, 4];

// Auto Loop beat sizes for Pads 1..6 (Pads 7 & 8 are 1/2 and 2X)
ReloopRP8000MK2.loopSizes = [1.0, 2.0, 4.0, 8.0, 16.0, 32.0];

// State variables per instance
ReloopRP8000MK2.activeDeck = 1;         // Auto-detected from instance id / MIDI channel
ReloopRP8000MK2.padMode = "cue";        // "cue", "pitch_play", "loop", "saved_loop", "sampler", "roll", "stems", "slicer", "platter", "user"
ReloopRP8000MK2.isShifted = false;
ReloopRP8000MK2.displayMode = "bpm";    // "bpm" or "pitch"
ReloopRP8000MK2.lastMidiChannel = 11;   // Default to Ch 12 (0x9B, 0-indexed: 11)
ReloopRP8000MK2.loopRangeFactor = 1.0;  // 0.125 .. 4.0 for Auto-Loop Shift+Pad 1/2
ReloopRP8000MK2.pitchPlayCue = 1;       // Base Hotcue 1..8 for Pitch Play (Shift+Pad selects)
ReloopRP8000MK2.connections = [];
ReloopRP8000MK2.heartbeatTimer = null;

// -----------------------------------------------------------------------------
// INITIALIZATION & SHUTDOWN
// -----------------------------------------------------------------------------

ReloopRP8000MK2.init = function(id, _debugging) {
    print("Reloop RP-8000 MK2 Custom Controller initializing (" + id + ")...");

    // Send Serato RP-8000 MK2 Startup SysEx sequence
    ReloopRP8000MK2.sendStartupUnlock();

    ReloopRP8000MK2.displayMode = "bpm";

    // Assign Deck 1 to primary unit and Deck 2/3/4 to additional units (#2, #3, #4)
    var initialDeck = 1;
    if (typeof id === "string") {
        var match = id.match(/#(\d+)/);
        if (match) {
            var parsed = parseInt(match[1], 10);
            if (parsed >= 1 && parsed <= 4) {
                initialDeck = parsed;
            }
        }
    }
    ReloopRP8000MK2.selectDeck(initialDeck);

    // Start keep-alive heartbeat timer (every 1.5 seconds)
    if (ReloopRP8000MK2.heartbeatTimer) {
        engine.stopTimer(ReloopRP8000MK2.heartbeatTimer);
    }
    ReloopRP8000MK2.heartbeatTimer = engine.beginTimer(1500, ReloopRP8000MK2.heartbeat);

    print("Reloop RP-8000 MK2 ready in CUE Mode for Deck " + initialDeck + ".");
};

ReloopRP8000MK2.shutdown = function() {
    print("Reloop RP-8000 MK2 shutting down...");

    if (ReloopRP8000MK2.heartbeatTimer) {
        engine.stopTimer(ReloopRP8000MK2.heartbeatTimer);
        ReloopRP8000MK2.heartbeatTimer = null;
    }

    // Turn off all pads
    ReloopRP8000MK2.allPadsOff();

    // Disconnect active deck connections
    ReloopRP8000MK2.clearDeckConnections();

    // Send Serato shutdown SysEx sequence
    var shutdownSysex = [0xF0, 0x00, 0x20, 0x7F, 0x02, 0xF7];
    midi.sendSysexMsg(shutdownSysex, shutdownSysex.length);
};

ReloopRP8000MK2.sendStartupUnlock = function() {
    var startupSysex = [0xF0, 0x00, 0x20, 0x7F, 0x01, 0xF7];
    midi.sendSysexMsg(startupSysex, startupSysex.length);
};

ReloopRP8000MK2.heartbeat = function() {
    // Keep LCD updated with current track BPM / pitch
    if (ReloopRP8000MK2.activeDeck) {
        ReloopRP8000MK2.updateLcdDisplay();
    }
};

// -----------------------------------------------------------------------------
// HELPER: SEND PAD LED (MULTI-RANGE & MULTI-CHANNEL)
// -----------------------------------------------------------------------------


ReloopRP8000MK2.getDeckFromChannel = function(channel) {
    var ch = channel & 0x0F;
    if (ch === 11 || ch === 5 || ch === 0) return 1; // Serato Ch 12, Pad Ch 6, Ch 1
    if (ch === 12 || ch === 6 || ch === 1) return 2; // Serato Ch 13, Pad Ch 7, Ch 2
    if (ch === 13 || ch === 7 || ch === 2) return 3; // Serato Ch 14, Pad Ch 8, Ch 3
    if (ch === 14 || ch === 8 || ch === 3) return 4; // Serato Ch 15, Pad Ch 9, Ch 4
    return null;
};

ReloopRP8000MK2.sendPadLed = function(padIndex, colorValue) {
    // Only send pad note range 0x14..0x1B (decimal 20..27).
    // NEVER send notes 0x01..0x08 on Channels 1..4 because the RP-8000 MK2
    // interprets notes on Channels 1..4 as Platter Play motor pitch commands!
    var padNote = 0x14 + padIndex; // 20 to 27
    var shiftNote = 0x1C + padIndex; // 28 to 35 (SHIFT layer)
    var deck = ReloopRP8000MK2.activeDeck || 2;
    var deckOffset = deck - 1;

    var targetChannels = [
        5 + deckOffset,   // Native Pad Bus Ch 6..9 (5..8)
        11 + deckOffset   // Serato Ch 12..15 (11..14)
    ];

    if (ReloopRP8000MK2.lastMidiChannel !== undefined && targetChannels.indexOf(ReloopRP8000MK2.lastMidiChannel) === -1) {
        targetChannels.push(ReloopRP8000MK2.lastMidiChannel);
    }

    for (var i = 0; i < targetChannels.length; i++) {
        var chStatus = 0x90 + targetChannels[i];
        midi.sendShortMsg(chStatus, padNote, colorValue);
        midi.sendShortMsg(chStatus, shiftNote, colorValue);
    }
};

// -----------------------------------------------------------------------------
// DECK SELECTION & CONNECTION MANAGEMENT
// -----------------------------------------------------------------------------

ReloopRP8000MK2.paintDeckSelectPads = function() {
    // Disabled: Hardware assigns MIDI channel directly. Always show CUE pads.
    ReloopRP8000MK2.paintCuePads();
};

ReloopRP8000MK2.enterDeckSelectMode = function() {
    // Disabled: Hardware assigns MIDI channel directly. Always stay in CUE mode.
    ReloopRP8000MK2.selectDeck(ReloopRP8000MK2.activeDeck || 2);
    ReloopRP8000MK2.setPadModeInternal("cue");
};

ReloopRP8000MK2.selectDeck = function(deckNum) {
    if (deckNum < 1 || deckNum > 4) return;

    print("Reloop RP-8000 MK2 -> Assigning to Deck " + deckNum);
    ReloopRP8000MK2.clearDeckConnections();
    ReloopRP8000MK2.activeDeck = deckNum;

    // Set channel corresponding to Deck (Ch 12=Deck 1, Ch 13=Deck 2, etc.)
    ReloopRP8000MK2.lastMidiChannel = 11 + (deckNum - 1);

    var group = "[Channel" + deckNum + "]";

    // Connect Deck listeners for LCD screen and Pad feedback
    var connBpm = engine.makeConnection(group, "bpm", ReloopRP8000MK2.onBpmChange);
    var connRate = engine.makeConnection(group, "rate", ReloopRP8000MK2.onRateChange);
    var connTrack = engine.makeConnection(group, "track_loaded", function() {
        ReloopRP8000MK2.updateLcdDisplay();
        ReloopRP8000MK2.repaintPads();
    });

    ReloopRP8000MK2.connections.push(connBpm);
    ReloopRP8000MK2.connections.push(connRate);
    ReloopRP8000MK2.connections.push(connTrack);

    // Connect Hotcue listeners
    for (var h = 1; h <= 8; h++) {
        (function(cueIdx) {
            var c1 = engine.makeConnection(group, "hotcue_" + cueIdx + "_enabled", function() {
                if (ReloopRP8000MK2.padMode === "cue") ReloopRP8000MK2.paintCuePads();
            });
            var c2 = engine.makeConnection(group, "hotcue_" + cueIdx + "_color", function() {
                if (ReloopRP8000MK2.padMode === "cue") ReloopRP8000MK2.paintCuePads();
            });
            ReloopRP8000MK2.connections.push(c1);
            ReloopRP8000MK2.connections.push(c2);
        })(h);
    }

    // Connect Stems mute listeners (Mixxx 2.5 uses [ChannelN_StemM] groups)
    for (var s = 1; s <= 4; s++) {
        (function(stemIdx) {
            var stemGroup = "[Channel" + deckNum + "_Stem" + stemIdx + "]";
            var cs = engine.makeConnection(stemGroup, "mute", function() {
                if (ReloopRP8000MK2.padMode === "stems") ReloopRP8000MK2.paintStemPads();
            });
            ReloopRP8000MK2.connections.push(cs);
        })(s);
    }

    // Connect Loop listener
    var connLoop = engine.makeConnection(group, "loop_enabled", function() {
        if (ReloopRP8000MK2.padMode === "loop") ReloopRP8000MK2.paintLoopPads();
    });
    ReloopRP8000MK2.connections.push(connLoop);

    // Update LCD screen with initial BPM / Pitch
    ReloopRP8000MK2.updateLcdDisplay();

    // Default to Cue mode upon deck selection
    ReloopRP8000MK2.setPadModeInternal("cue");
};

ReloopRP8000MK2.clearDeckConnections = function() {
    for (var i = 0; i < ReloopRP8000MK2.connections.length; i++) {
        if (ReloopRP8000MK2.connections[i] && ReloopRP8000MK2.connections[i].disconnect) {
            try {
                ReloopRP8000MK2.connections[i].disconnect();
            } catch (e) {}
        }
    }
    ReloopRP8000MK2.connections = [];
};

// -----------------------------------------------------------------------------
// PERFORMANCE PADS & MODES
// -----------------------------------------------------------------------------

ReloopRP8000MK2.setPadModeInternal = function(newMode) {
    ReloopRP8000MK2.padMode = newMode;
    print("Reloop RP-8000 MK2 Pad Mode: " + newMode);
    ReloopRP8000MK2.repaintPads();
};

ReloopRP8000MK2.isDeckTrackLoaded = function() {
    if (!ReloopRP8000MK2.activeDeck) return false;
    var group = "[Channel" + ReloopRP8000MK2.activeDeck + "]";
    return engine.getValue(group, "track_loaded") > 0;
};

ReloopRP8000MK2.repaintPads = function() {
    switch (ReloopRP8000MK2.padMode) {
        case "sampler":
            ReloopRP8000MK2.paintSamplerPads();
            return;
        case "user":
            return;
    }

    if (!ReloopRP8000MK2.isDeckTrackLoaded()) {
        ReloopRP8000MK2.allPadsOff();
        return;
    }

    switch (ReloopRP8000MK2.padMode) {
        case "deck_select":
        case "cue":
            ReloopRP8000MK2.paintCuePads();
            break;
        case "stems":
            ReloopRP8000MK2.paintStemPads();
            break;
        case "pitch_play":
            ReloopRP8000MK2.paintPitchPlayPads();
            break;
        case "loop":
            ReloopRP8000MK2.paintLoopPads();
            break;
        case "saved_loop":
            ReloopRP8000MK2.paintSavedLoopPads();
            break;
        case "roll":
            ReloopRP8000MK2.paintRollPads();
            break;
        case "slicer":
            ReloopRP8000MK2.paintSlicerPads();
            break;
        case "platter":
            ReloopRP8000MK2.paintPlatterPlayPads();
            break;
        default:
            ReloopRP8000MK2.allPadsOff();
            break;
    }
};

ReloopRP8000MK2.allPadsOff = function() {
    for (var i = 0; i < 8; i++) {
        ReloopRP8000MK2.sendPadLed(i, ReloopRP8000MK2.COLORS.OFF);
    }
};

// CUE MODE (Hot Cues 1..8)
ReloopRP8000MK2.paintCuePads = function() {
    if (!ReloopRP8000MK2.activeDeck) return;
    var group = "[Channel" + ReloopRP8000MK2.activeDeck + "]";

    if (!engine.getValue(group, "track_loaded")) {
        ReloopRP8000MK2.allPadsOff();
        return;
    }

    for (var i = 1; i <= 8; i++) {
        var enabled = engine.getValue(group, "hotcue_" + i + "_enabled");
        var padIndex = i - 1;
        if (enabled) {
            var rawColor = engine.getValue(group, "hotcue_" + i + "_color");
            var val = ReloopRP8000MK2.convertMixxxColor(rawColor);
            ReloopRP8000MK2.sendPadLed(padIndex, val);
        } else {
            // Dim blue on empty pads when track is loaded for immediate feedback
            ReloopRP8000MK2.sendPadLed(padIndex, ReloopRP8000MK2.COLORS.BLUE_DIM);
        }
    }
};

// STEMS MODE (Pads 1..4: Vocals, Melody, Bass, Drums)
ReloopRP8000MK2.paintStemPads = function() {
    if (!ReloopRP8000MK2.activeDeck) return;
    var deck = ReloopRP8000MK2.activeDeck;

    var stemColors = [
        ReloopRP8000MK2.COLORS.CYAN_BRIGHT,    // Vocals (Stem 4)
        ReloopRP8000MK2.COLORS.GREEN_BRIGHT,   // Melody (Stem 3)
        ReloopRP8000MK2.COLORS.BLUE_BRIGHT,    // Bass (Stem 2)
        ReloopRP8000MK2.COLORS.YELLOW_BRIGHT   // Drums (Stem 1)
    ];
    var stemDimColors = [
        ReloopRP8000MK2.COLORS.CYAN_DIM,
        ReloopRP8000MK2.COLORS.GREEN_DIM,
        ReloopRP8000MK2.COLORS.BLUE_DIM,
        ReloopRP8000MK2.COLORS.YELLOW_DIM
    ];

    // Standard Serato Stem mapping: Pad 1: Vocal, Pad 2: Melody, Pad 3: Bass, Pad 4: Drums
    var stemMap = [4, 3, 2, 1];
    for (var i = 0; i < 4; i++) {
        var sGroup = "[Channel" + deck + "_Stem" + stemMap[i] + "]";
        var isMuted = engine.getValue(sGroup, "mute");
        var val = (!isMuted) ? stemColors[i] : stemDimColors[i];
        ReloopRP8000MK2.sendPadLed(i, val);
    }
    // Turn off pads 5..8 in stems mode
    for (var j = 4; j < 8; j++) {
        ReloopRP8000MK2.sendPadLed(j, ReloopRP8000MK2.COLORS.OFF);
    }
};

// PITCH PLAY MODE
ReloopRP8000MK2.paintPitchPlayPads = function() {
    for (var i = 0; i < 8; i++) {
        var col = (i < 4) ? ReloopRP8000MK2.COLORS.BLUE_BRIGHT : ReloopRP8000MK2.COLORS.AMBER_BRIGHT;
        ReloopRP8000MK2.sendPadLed(i, col);
    }
};

// SAMPLER MODE
ReloopRP8000MK2.paintSamplerPads = function() {
    for (var i = 1; i <= 8; i++) {
        var isLoaded = engine.getValue("[Sampler" + i + "]", "track_loaded");
        var isPlaying = engine.getValue("[Sampler" + i + "]", "play");
        var col = ReloopRP8000MK2.COLORS.OFF;
        if (isPlaying) {
            col = ReloopRP8000MK2.COLORS.GREEN_BRIGHT;
        } else if (isLoaded) {
            col = ReloopRP8000MK2.COLORS.MAGENTA_DIM;
        }
        ReloopRP8000MK2.sendPadLed(i - 1, col);
    }
};

// AUTO LOOP MODE
ReloopRP8000MK2.paintLoopPads = function() {
    if (!ReloopRP8000MK2.activeDeck) return;
    var group = "[Channel" + ReloopRP8000MK2.activeDeck + "]";
    var isLoopActive = engine.getValue(group, "loop_enabled");
    var currentSize = engine.getValue(group, "beatloop_size");
    var factor = ReloopRP8000MK2.loopRangeFactor || 1.0;

    for (var i = 0; i < 6; i++) {
        var size = ReloopRP8000MK2.loopSizes[i] * factor;
        var matches = isLoopActive && (Math.abs(currentSize - size) < 0.01);
        var col = matches ? ReloopRP8000MK2.COLORS.CYAN_BRIGHT : ReloopRP8000MK2.COLORS.CYAN_DIM;
        ReloopRP8000MK2.sendPadLed(i, col);
    }
    // Pad 7: 1/2 Loop (Dim Blue)
    ReloopRP8000MK2.sendPadLed(6, ReloopRP8000MK2.COLORS.BLUE_DIM);
    // Pad 8: 2X Loop (Dim Blue)
    ReloopRP8000MK2.sendPadLed(7, ReloopRP8000MK2.COLORS.BLUE_DIM);
};

// SAVED LOOP MODE (Manual §10.1 Capa 2 de LOOP)
ReloopRP8000MK2.paintSavedLoopPads = function() {
    if (!ReloopRP8000MK2.activeDeck) return;
    var group = "[Channel" + ReloopRP8000MK2.activeDeck + "]";
    for (var i = 1; i <= 8; i++) {
        var enabled = engine.getValue(group, "hotcue_" + i + "_enabled");
        var col = enabled ? ReloopRP8000MK2.COLORS.GREEN_BRIGHT : ReloopRP8000MK2.COLORS.GREEN_DIM;
        ReloopRP8000MK2.sendPadLed(i - 1, col);
    }
};

// LOOP ROLL MODE (Manual §10.1 Capa 2 de SAMPLER)
ReloopRP8000MK2.paintRollPads = function() {
    for (var i = 0; i < 8; i++) {
        ReloopRP8000MK2.sendPadLed(i, ReloopRP8000MK2.COLORS.ORANGE_DIM);
    }
};

// SLICER MODE (Manual §10.1 Capa 3)
ReloopRP8000MK2.paintSlicerPads = function() {
    for (var i = 0; i < 8; i++) {
        ReloopRP8000MK2.sendPadLed(i, ReloopRP8000MK2.COLORS.RED_DIM);
    }
};

// PLATTER PLAY MODE
ReloopRP8000MK2.paintPlatterPlayPads = function() {
    for (var i = 0; i < 8; i++) {
        ReloopRP8000MK2.sendPadLed(i, ReloopRP8000MK2.COLORS.RED_BRIGHT);
    }
};

// -----------------------------------------------------------------------------
// PAD INPUT HANDLER (ACCORDING TO USER PAD PRESS)
// -----------------------------------------------------------------------------

ReloopRP8000MK2.padInput = function(channel, control, value, status, _group) {
    var isPress = (value > 0) && ((status & 0xF0) === 0x90);
    
    // Normalize padIndex (0 to 7):
    // RP-8000 MK2 pads ONLY send 0x14..0x1B (20..27) and Shifted 0x1C..0x23 (28..35).
    // Notes 0x00..0x0F are Mode buttons and must NEVER be treated as pads.
    var padIndex = -1;
    var isPadShifted = ReloopRP8000MK2.isShifted;
    if (control >= 0x14 && control <= 0x1B) {
        padIndex = control - 0x14;
    } else if (control >= 0x1C && control <= 0x23) {
        padIndex = control - 0x1C;
        isPadShifted = true;
    }
    if (padIndex < 0 || padIndex > 7) return;

    ReloopRP8000MK2.lastMidiChannel = channel & 0x0F;
    print("Reloop RP-8000 MK2 -> Pad " + (padIndex + 1) + " " + (isPress ? "PRESSED" : "RELEASED") + " (Mode: " + ReloopRP8000MK2.padMode + ", ActiveDeck: " + ReloopRP8000MK2.activeDeck + ", Ch: " + (channel & 0x0F) + ", Note: 0x" + control.toString(16) + ")");

    // MODO USER: Exclusivamente mapeable via UniversalMidiLearn (ctrlId = 4)
    if (ReloopRP8000MK2.padMode === "user" && typeof UniversalMidiLearn !== "undefined" && UniversalMidiLearn.handleHardwareMidi) {
        if (UniversalMidiLearn.handleHardwareMidi(4, channel, control, value, status)) {
            return;
        }
    }

    // Auto-detect deck from channel
    var incomingDeck = ReloopRP8000MK2.getDeckFromChannel(channel);
    if (incomingDeck && ReloopRP8000MK2.activeDeck !== incomingDeck) {
        ReloopRP8000MK2.selectDeck(incomingDeck);
    }
    if (!ReloopRP8000MK2.activeDeck) {
        ReloopRP8000MK2.activeDeck = 2;
    }

    var group = "[Channel" + ReloopRP8000MK2.activeDeck + "]";

    // Deck-dependent modes stay off and ignore presses when no track is loaded
    if (ReloopRP8000MK2.padMode !== "sampler" &&
        ReloopRP8000MK2.padMode !== "user" &&
        !engine.getValue(group, "track_loaded")) {
        ReloopRP8000MK2.allPadsOff();
        return;
    }

    // 2. HOT CUES MODE
    if (ReloopRP8000MK2.padMode === "cue") {
        var cueNum = padIndex + 1;
        if (isPadShifted) {
            if (isPress) {
                print("Reloop RP-8000 MK2 Shift + Pad " + cueNum + " -> Clearing Hotcue " + cueNum);
                engine.setValue(group, "hotcue_" + cueNum + "_clear", 1);
            }
        } else {
            engine.setValue(group, "hotcue_" + cueNum + "_activate", isPress ? 1 : 0);
        }
    }
    // 3. STEMS MODE
    else if (ReloopRP8000MK2.padMode === "stems") {
        if (isPress && padIndex < 4) {
            // Serato Pad Order: Pad 1: Vocal (Stem 4), Pad 2: Melody (Stem 3), Pad 3: Bass (Stem 2), Pad 4: Drums (Stem 1)
            var stemMap = [4, 3, 2, 1];
            var stemId = stemMap[padIndex];
            var sGroup = "[Channel" + ReloopRP8000MK2.activeDeck + "_Stem" + stemId + "]";
            var isMuted = engine.getValue(sGroup, "mute");
            engine.setValue(sGroup, "mute", isMuted ? 0 : 1);
            ReloopRP8000MK2.paintStemPads();
        }
    }
    // 4. PITCH PLAY MODE (Manual §10.1: Shift+Pad defines Cue, Pad plays semitone)
    else if (ReloopRP8000MK2.padMode === "pitch_play") {
        if (isPadShifted) {
            if (isPress) {
                ReloopRP8000MK2.pitchPlayCue = padIndex + 1;
                ReloopRP8000MK2.sendPadLed(padIndex, ReloopRP8000MK2.COLORS.WHITE_BRIGHT);
            }
        } else if (isPress) {
            var semitone = ReloopRP8000MK2.pitchSemitones[padIndex];
            var baseCue = ReloopRP8000MK2.pitchPlayCue || 1;
            engine.setValue(group, "pitch_adjust", semitone);
            if (engine.getValue(group, "hotcue_" + baseCue + "_enabled")) {
                engine.setValue(group, "hotcue_" + baseCue + "_gotoandplay", 1);
            } else {
                engine.setValue(group, "cue_gotoandplay", 1);
            }
        }
    }
    // 5. SAMPLER MODE (Manual §10.1: Shift+Pad stops active sample)
    else if (ReloopRP8000MK2.padMode === "sampler") {
        var samplerNum = padIndex + 1;
        var sGroup = "[Sampler" + samplerNum + "]";
        if (isPadShifted) {
            if (isPress) {
                engine.setValue(sGroup, "play", 0);
            }
        } else {
            engine.setValue(sGroup, "cue_gotoandplay", isPress ? 1 : 0);
        }
        ReloopRP8000MK2.paintSamplerPads();
    }
    // 6. AUTO LOOP MODE (Manual §10.1: Shift+Pad 1/2 shifts loop range)
    else if (ReloopRP8000MK2.padMode === "loop") {
        if (isPress) {
            if (isPadShifted && (padIndex === 0 || padIndex === 1)) {
                var factor = ReloopRP8000MK2.loopRangeFactor || 1.0;
                ReloopRP8000MK2.loopRangeFactor = (padIndex === 0)
                    ? Math.max(0.125, factor / 2.0)
                    : Math.min(4.0, factor * 2.0);
                ReloopRP8000MK2.paintLoopPads();
                return;
            }
            if (padIndex < 6) {
                var size = ReloopRP8000MK2.loopSizes[padIndex] * (ReloopRP8000MK2.loopRangeFactor || 1.0);
                var isLoopActive = engine.getValue(group, "loop_enabled");
                var currentSize = engine.getValue(group, "beatloop_size");
                if (isLoopActive && Math.abs(currentSize - size) < 0.01) {
                    engine.setValue(group, "reloop_toggle", 1);
                } else {
                    engine.setValue(group, "beatloop_" + size + "_activate", 1);
                }
            } else if (padIndex === 6) {
                engine.setValue(group, "loop_halve", 1);
            } else if (padIndex === 7) {
                engine.setValue(group, "loop_double", 1);
            }
            ReloopRP8000MK2.paintLoopPads();
        }
    }
    // 6b. SAVED LOOP MODE (Manual §10.1 Capa 2)
    else if (ReloopRP8000MK2.padMode === "saved_loop") {
        if (isPress) {
            var slot = padIndex + 1;
            var hasSlot = engine.getValue(group, "hotcue_" + slot + "_enabled");
            if (isPadShifted) {
                engine.setValue(group, "hotcue_" + slot + "_gotoandplay", 1);
                if (!engine.getValue(group, "loop_enabled")) {
                    engine.setValue(group, "reloop_toggle", 1);
                }
            } else if (hasSlot) {
                engine.setValue(group, "hotcue_" + slot + "_activate", 1);
                engine.setValue(group, "reloop_toggle", 1);
            } else {
                engine.setValue(group, "hotcue_" + slot + "_set", 1);
            }
            ReloopRP8000MK2.paintSavedLoopPads();
        }
    }
    // 6c. LOOP ROLL MODE (Manual §10.1 Capa 2)
    else if (ReloopRP8000MK2.padMode === "roll") {
        var rollSizes = [0.0625, 0.125, 0.25, 0.5, 1, 2, 4, 8];
        var rollSize = rollSizes[padIndex];
        engine.setValue(group, "beatlooproll_" + rollSize + "_activate", isPress ? 1 : 0);
        ReloopRP8000MK2.sendPadLed(padIndex, isPress ? ReloopRP8000MK2.COLORS.ORANGE_BRIGHT : ReloopRP8000MK2.COLORS.ORANGE_DIM);
    }
    // 6d. SLICER MODE (Manual §10.1 Capa 3)
    else if (ReloopRP8000MK2.padMode === "slicer") {
        if (isPress) {
            var jumpBeats = padIndex - 3;
            if (jumpBeats !== 0) {
                engine.setValue(group, "beatjump", jumpBeats);
            }
            ReloopRP8000MK2.sendPadLed(padIndex, ReloopRP8000MK2.COLORS.RED_BRIGHT);
        } else {
            ReloopRP8000MK2.sendPadLed(padIndex, ReloopRP8000MK2.COLORS.RED_DIM);
        }
    }
    // 7. PLATTER PLAY MODE
    else if (ReloopRP8000MK2.padMode === "platter") {
        if (isPress) {
            var platterSemitone = padIndex - 4;
            engine.setValue(group, "pitch_adjust", platterSemitone);
        } else {
            engine.setValue(group, "pitch_adjust", 0);
        }
    }
};

// -----------------------------------------------------------------------------
// MODE BUTTONS (CUE, SAMPLER, STEMS, USER/DECK SELECT, ETC.)
// -----------------------------------------------------------------------------

ReloopRP8000MK2.modeButtonInput = function(channel, control, value, status, _group) {
    var ch = channel & 0x0F;
    // Standard Channels 1..4 (0..3) carry turntable transport buttons (Play/Reverse), not pad modes
    if (ch < 4) {
        return;
    }

    var isPress = (value > 0) && ((status & 0xF0) === 0x90);
    if (!isPress) return;

    var incomingDeck = ReloopRP8000MK2.getDeckFromChannel(channel);
    if (incomingDeck && ReloopRP8000MK2.activeDeck !== incomingDeck) {
        ReloopRP8000MK2.selectDeck(incomingDeck);
    }
    ReloopRP8000MK2.lastMidiChannel = channel & 0x0F;

    // RP-8000 MK2 real Mode notes (verified from Traktor TSI & Manual §10.1):
    // 0x00: CUE / SAVED LOOP (Layer 1 / Layer 2)
    // 0x0D: USER1 (Shift + CUE)
    // 0x0B: SAMPLER | 0x09: PITCH PLAY | 0x0F: USER2 (Shift + SMPL)
    // 0x05: LOOP    | 0x08: ROLL       | 0x0A: SLICER (Shift + LOOP)
    var cur = ReloopRP8000MK2.padMode;
    switch (control) {
        case 0x00:
            if (ReloopRP8000MK2.isShifted) {
                ReloopRP8000MK2.setPadModeInternal("user");
            } else {
                ReloopRP8000MK2.setPadModeInternal(cur === "cue" ? "saved_loop" : "cue");
            }
            break;
        case 0x0D:
            ReloopRP8000MK2.setPadModeInternal("user");
            break;
        case 0x0B:
            if (ReloopRP8000MK2.isShifted) {
                ReloopRP8000MK2.setPadModeInternal("user");
            } else {
                ReloopRP8000MK2.setPadModeInternal(cur === "sampler" ? "pitch_play" : "sampler");
            }
            break;
        case 0x09:
            ReloopRP8000MK2.setPadModeInternal("pitch_play");
            break;
        case 0x0F:
            ReloopRP8000MK2.setPadModeInternal("user");
            break;
        case 0x05:
            if (ReloopRP8000MK2.isShifted) {
                ReloopRP8000MK2.setPadModeInternal("slicer");
            } else {
                ReloopRP8000MK2.setPadModeInternal(cur === "loop" ? "roll" : "loop");
            }
            break;
        case 0x08:
            ReloopRP8000MK2.setPadModeInternal("roll");
            break;
        case 0x0A:
            if (cur === "slicer" && ReloopRP8000MK2.activeDeck) {
                engine.setValue("[Channel" + ReloopRP8000MK2.activeDeck + "]", "beatloop_4_activate", 1);
            }
            ReloopRP8000MK2.setPadModeInternal("slicer");
            break;
        case 0x01:
            ReloopRP8000MK2.setPadModeInternal(cur === "cue" ? "saved_loop" : "cue");
            break;
        case 0x02:
            ReloopRP8000MK2.setPadModeInternal(cur === "loop" ? "roll" : "loop");
            break;
        case 0x03:
            ReloopRP8000MK2.setPadModeInternal(cur === "sampler" ? "pitch_play" : "sampler");
            break;
        case 0x04:
        case 0x06:
            ReloopRP8000MK2.setPadModeInternal(cur === "stems" ? "slicer" : "stems");
            break;
        case 0x07:
            ReloopRP8000MK2.setPadModeInternal("platter");
            break;
        default:
            ReloopRP8000MK2.setPadModeInternal("cue");
            break;
    }
};

// -----------------------------------------------------------------------------
// TRAX ENCODER (BROWSE & LOAD)
// -----------------------------------------------------------------------------

ReloopRP8000MK2.traxRotate = function(channel, control, value, status, group) {
    var incomingDeck = ReloopRP8000MK2.getDeckFromChannel(channel);
    if (incomingDeck && ReloopRP8000MK2.activeDeck !== incomingDeck) {
        ReloopRP8000MK2.selectDeck(incomingDeck);
    }
    ReloopRP8000MK2.lastMidiChannel = channel & 0x0F;

    // Calculate step:
    // Handles 2's complement (1 = +1, 127 = -1), binary offset (65 = +1, 63 = -1), and delta
    var step = 0;
    if (value === 1 || value === 65) {
        step = 1;
    } else if (value === 127 || value === 63) {
        step = -1;
    } else if (value > 64) {
        step = value - 128;
    } else if (value > 0) {
        step = value;
    }

    if (step === 0) return;

    var focus = engine.getValue("[Library]", "focused_widget");

    // CC 0x01 (Shift+TRAX) scrolls faster (4x); Shift alone switches to Crates/Sidebar
    if (control === 0x01) {
        engine.setValue("[Library]", "MoveVertical", step * 4);
    } else if (ReloopRP8000MK2.isShifted) {
        if (focus !== 2) {
            engine.setValue("[Library]", "focused_widget", 2); // 2 = Sidebar (Crates)
        }
        engine.setValue("[Library]", "MoveVertical", step);
    } else {
        if (focus !== 3) {
            engine.setValue("[Library]", "focused_widget", 3); // 3 = Tracks Table
        }
        engine.setValue("[Library]", "MoveVertical", step);
    }
};

ReloopRP8000MK2.traxPush = function(channel, control, value, status, group) {
    var isPress = (value > 0) && ((status & 0xF0) === 0x90);
    if (!isPress) return;

    var incomingDeck = ReloopRP8000MK2.getDeckFromChannel(channel);
    if (!incomingDeck && (channel & 0x0F) === 15) {
        if (control === 0x07) incomingDeck = 2;
        else if (control === 0x02) incomingDeck = 1;
    }
    var deck = incomingDeck || ReloopRP8000MK2.activeDeck || 1;
    if (incomingDeck && ReloopRP8000MK2.activeDeck !== incomingDeck) {
        ReloopRP8000MK2.selectDeck(incomingDeck);
    }
    ReloopRP8000MK2.lastMidiChannel = channel & 0x0F;

    var focus = engine.getValue("[Library]", "focused_widget");

    // Note 0x03 / 0x0C (Back) or Shift + Push: go back one layer / toggle Sidebar <-> Tracks
    if (control === 0x03 || control === 0x0C || ReloopRP8000MK2.isShifted) {
        if (focus === 3) {
            engine.setValue("[Library]", "focused_widget", 2);
        } else {
            engine.setValue("[Library]", "CollapseSidebarItem", 1);
            engine.setValue("[Library]", "focused_widget", 3);
        }
        return;
    }

    if (focus === 2) {
        // Inside Crates/Folders Tree: Enter crate/folder and focus Tracks table
        engine.setValue("[Library]", "ActivateSidebarItem", 1);
        engine.setValue("[Library]", "GoToSelectedItem", 1);
        engine.setValue("[Library]", "focused_widget", 3);
    } else {
        // Inside Tracks Table (or default): Load selected track into this turntable's Deck
        print("Reloop RP-8000 MK2 Trax Push -> Loading track into Deck " + deck);
        engine.setValue("[Channel" + deck + "]", "LoadSelectedTrack", 1);
    }
};

// -----------------------------------------------------------------------------
// SHIFT & PITCH RANGE BUTTONS
// -----------------------------------------------------------------------------

ReloopRP8000MK2.shiftInput = function(channel, _control, value, status, _group) {
    ReloopRP8000MK2.lastMidiChannel = channel & 0x0F;
    ReloopRP8000MK2.isShifted = (value > 0) && ((status & 0xF0) === 0x90);
    print("Reloop RP-8000 MK2 Shift state: " + ReloopRP8000MK2.isShifted);
    ReloopRP8000MK2.repaintPads();
};

ReloopRP8000MK2.pitchRangeInput = function(channel, _control, value, status, _group) {
    var isPress = (value > 0) && ((status & 0xF0) === 0x90);
    if (!isPress) return;

    ReloopRP8000MK2.lastMidiChannel = channel & 0x0F;

    if (ReloopRP8000MK2.isShifted) {
        // Shift + Pitch Range: Toggle LCD Display between BPM and Pitch %
        ReloopRP8000MK2.displayMode = (ReloopRP8000MK2.displayMode === "bpm") ? "pitch" : "bpm";
        print("Reloop RP-8000 MK2 Display Mode: " + ReloopRP8000MK2.displayMode);
        ReloopRP8000MK2.updateLcdDisplay();
    } else {
        // Cycle pitch range on active Deck
        if (ReloopRP8000MK2.activeDeck) {
            var group = "[Channel" + ReloopRP8000MK2.activeDeck + "]";
            var currentRange = engine.getValue(group, "rateRange");
            var nextRange = (currentRange === 0.08) ? 0.16 : ((currentRange === 0.16) ? 0.50 : 0.08);
            engine.setValue(group, "rateRange", nextRange);
        }
    }
};

// -----------------------------------------------------------------------------
// SERATO LCD SYSEX PROTOCOL (BPM & PITCH)
// -----------------------------------------------------------------------------

ReloopRP8000MK2.onBpmChange = function(value) {
    if (ReloopRP8000MK2.displayMode === "bpm") {
        ReloopRP8000MK2.updateBpmDisplay(value);
    }
};

ReloopRP8000MK2.onRateChange = function(value) {
    if (ReloopRP8000MK2.displayMode === "pitch") {
        ReloopRP8000MK2.updatePitchDisplay(value);
    }
};

ReloopRP8000MK2.updateLcdDisplay = function() {
    if (!ReloopRP8000MK2.activeDeck) {
        ReloopRP8000MK2.sendBpmRaw(0);
        return;
    }
    var group = "[Channel" + ReloopRP8000MK2.activeDeck + "]";
    if (ReloopRP8000MK2.displayMode === "bpm") {
        var bpm = engine.getValue(group, "bpm");
        ReloopRP8000MK2.updateBpmDisplay(bpm);
    } else {
        var rate = engine.getValue(group, "rate");
        ReloopRP8000MK2.updatePitchDisplay(rate);
    }
};

ReloopRP8000MK2.updateBpmDisplay = function(bpm) {
    if (bpm <= 0) {
        ReloopRP8000MK2.sendBpmRaw(0);
        return;
    }
    var v = Math.round(100 * bpm);
    ReloopRP8000MK2.sendBpmRaw(v);
};

ReloopRP8000MK2.lastLcdVal = -1;
ReloopRP8000MK2.lastLcdTime = 0;

ReloopRP8000MK2.sendBpmRaw = function(v) {
    var now = Date.now();
    // Throttle SysEx: Only send if value changed or periodic refresh, max 3 times/sec
    if (v === ReloopRP8000MK2.lastLcdVal && (now - ReloopRP8000MK2.lastLcdTime < 1500)) {
        return;
    }
    if (v !== 0 && (now - ReloopRP8000MK2.lastLcdTime < 350)) {
        return;
    }
    ReloopRP8000MK2.lastLcdVal = v;
    ReloopRP8000MK2.lastLcdTime = now;

    var b1 = (v >> 12) & 0x0F;
    var b2 = (v >> 8) & 0x0F;
    var b3 = (v >> 4) & 0x0F;
    var b4 = v & 0x0F;

    var bpmSysex = [
        0xF0, 0x00, 0x20, 0x7F, 0x11, 0x00, 0x00,
        b1, b2, b3, b4, 0xF7
    ];
    midi.sendSysexMsg(bpmSysex, bpmSysex.length);
};

ReloopRP8000MK2.updatePitchDisplay = function(rate) {
    var group = "[Channel" + (ReloopRP8000MK2.activeDeck || 1) + "]";
    var range = engine.getValue(group, "rateRange") || 0.08;
    var pitchPercent = Math.abs(rate * range * 100);

    var v = Math.round(10 * pitchPercent); // 1 decimal place
    var now = Date.now();
    if (v === ReloopRP8000MK2.lastLcdVal && (now - ReloopRP8000MK2.lastLcdTime < 1500)) {
        return;
    }
    if (now - ReloopRP8000MK2.lastLcdTime < 350) {
        return;
    }
    ReloopRP8000MK2.lastLcdVal = v;
    ReloopRP8000MK2.lastLcdTime = now;

    var b1 = (v >> 12) & 0x0F;
    var b2 = (v >> 8) & 0x0F;
    var b3 = (v >> 4) & 0x0F;
    var b4 = v & 0x0F;

    var pitchSysex = [
        0xF0, 0x00, 0x20, 0x7F, 0x12, 0x00, 0x00,
        b1, b2, b3, b4, 0xF7
    ];
    midi.sendSysexMsg(pitchSysex, pitchSysex.length);
};

// -----------------------------------------------------------------------------
// UTILITY: MIXXX COLOR TO RELOOP RGB VELOCITY
// -----------------------------------------------------------------------------

ReloopRP8000MK2.convertMixxxColor = function(colorInt) {
    if (colorInt === 0 || colorInt === undefined) {
        return ReloopRP8000MK2.COLORS.WHITE_BRIGHT;
    }
    // Extract RGB from 0xRRGGBB
    var r = (colorInt >> 16) & 0xFF;
    var g = (colorInt >> 8) & 0xFF;
    var b = colorInt & 0xFF;

    // Scale 0..255 to 0..3
    var r2 = Math.min(3, Math.floor((r + 32) / 64));
    var g2 = Math.min(3, Math.floor((g + 32) / 64));
    var b2 = Math.min(3, Math.floor((b + 32) / 64));

    if (r2 === 0 && g2 === 0 && b2 === 0) {
        r2 = 1; g2 = 1; b2 = 1; // Minimum visibility
    }

    return (1 << 6) | (r2 << 4) | (g2 << 2) | b2;
};
