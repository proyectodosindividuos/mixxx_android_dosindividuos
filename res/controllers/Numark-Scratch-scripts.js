// eslint-disable-next-line no-var

var NumarkScratch = {};



/*

 * USER CONFIGURABLE SETTINGS.

 * Change settings in the preferences

 */



// Defines the Beatloop Roll sizes for the 4 pads, for available values see:

// https://manual.mixxx.org/latest/en/chapters/appendix/mixxx_controls.html#control-[ChannelN]-beatlooproll_X_activate

// Default: [0.25, 0.5, 1, 2]

NumarkScratch.autoLoopSizes = [

    engine.getSetting("beatLoopRollsSize1") || 0.25,

    engine.getSetting("beatLoopRollsSize2") || 0.5,

    engine.getSetting("beatLoopRollsSize3") || 1,

    engine.getSetting("beatLoopRollsSize4") || 2,

];



// Defines how the Loop Encoder functions.

// If 'true' the Encoder scrolls the library/loads track. Shift + Encoder manages looping.

// If 'false' the Encoder manages looping. Shift + Encoder scrolls the library/loads track (Serato default).

// Default: false

NumarkScratch.invertLoopEncoderFunction = !!engine.getSetting("invertLoopEncoderFunction");



// Define whether or not to keep LEDs dimmed if they are inactive.

// 0x01 ('true' in UI) will keep them dimmed, 0x00 ('false' in UI) will turn them off. Default: 0x01 ('true')

NumarkScratch.noLight = 0x00;

NumarkScratch.dimLight = 0x01;

components.Button.prototype.off = engine.getSetting("inactiveLightsAlwaysBacklit") ? NumarkScratch.dimLight : NumarkScratch.noLight;



/*

 * CODE

 */



NumarkScratch.init = function() {

    // Initialize component containers

    NumarkScratch.deck = new components.ComponentContainer();

    for (let i = 0; i < 2; i++) {

        NumarkScratch.deck[i] = new NumarkScratch.Deck(i + 1);

    }



    NumarkScratch.xfader = new NumarkScratch.XfaderContainer();



    const createVuCallback = deckOffset => value => midi.sendShortMsg(0xB0 + deckOffset, 0x1F, value * 90);

    engine.makeConnection("[Channel1]", "vu_meter", createVuCallback(0));

    engine.makeConnection("[Channel2]", "vu_meter", createVuCallback(1));



    // Trigger is needed to initialize lights

    NumarkScratch.deck.forEachComponent(component => component.trigger());

    // Initialize Serato-style FX manager, routing, and LEDs
    NumarkScratch.initFX();



    NumarkScratch.shiftButton = new components.Button({

        midi: [0x9F, 0x32],

        input: function(channel, control, value) {

            if (this.isPress(channel, control, value)) {

                NumarkScratch.shift();

                this.send(this.on);

            } else {

                NumarkScratch.unshift();

                this.send(this.off);

            }

        },

        trigger: function() {

            this.send(this.off);

        }

    });



    NumarkScratch.shiftButton.trigger();



    // Set Numark Scratch active flag for multi-controller synchronization

    NumarkScratch.setSkinActive = function() {
        try {
            engine.setValue("[Skin]", "numark_scratch_active", 1);
        } catch (e) {}
    };
    NumarkScratch.setSkinActive();
    // One-shot timers: run once after skin loads, then stop permanently
    engine.beginTimer(1200, NumarkScratch.setSkinActive, true);
    engine.beginTimer(2500, NumarkScratch.setSkinActive, true);



    // Send Serato SysEx messages to request initial state and unlock pads

    // Delay by 10sec for Mixxx to fully initialise (to accommodate channelInput)

    engine.beginTimer(10000, function() {

        midi.sendSysexMsg([0xF0, 0x00, 0x20, 0x7F, 0x00, 0xF7], 6);

    }, true);



};



NumarkScratch.shutdown = function() {

    engine.setValue("[Skin]", "numark_scratch_active", 0);

    // Turn off FX LEDs
    if (NumarkScratch.fxDefinitions) {
        for (var i = 0; i < NumarkScratch.fxDefinitions.length; i++) {
            var fx = NumarkScratch.fxDefinitions[i];
            midi.sendShortMsg(fx.status, fx.control, 0x00);
        }
    }

    midi.sendSysexMsg([0xF0, 0x00, 0x20, 0x7F, 0x04, 0xF7]);

};



NumarkScratch.shift = function() {

    NumarkScratch.isShifted = true;

    NumarkScratch.deck.shift();

};



NumarkScratch.unshift = function() {

    NumarkScratch.isShifted = false;

    NumarkScratch.deck.unshift();

};



/*
 * NUMARK SCRATCH FX MANAGER & PADDLE ROUTING (Serato-style)
 */

NumarkScratch.selectedFX = 0;
NumarkScratch.isShifted = false;

// 6 Official Mixxx visible effects corresponding to Numark Scratch faceplate
NumarkScratch.fxDefinitions = [
    { name: "Echo", status: 0x98, control: 0x00, effectIndex: 14, meta: 0.65 },
    { name: "Delay", status: 0x98, control: 0x01, effectIndex: 14, meta: 0.40 },
    { name: "Flanger", status: 0x98, control: 0x02, effectIndex: 8, meta: 0.65 },
    { name: "Reverb", status: 0x99, control: 0x03, effectIndex: 3, meta: 0.65 },
    { name: "VEcho", status: 0x99, control: 0x04, effectIndex: 14, meta: 0.85 },
    { name: "Phaser", status: 0x99, control: 0x05, effectIndex: 11, meta: 0.65 }
];

NumarkScratch.updateFXLeds = function() {
    var dimVal = engine.getSetting("inactiveLightsAlwaysBacklit") ? NumarkScratch.dimLight : NumarkScratch.noLight;
    for (var i = 0; i < NumarkScratch.fxDefinitions.length; i++) {
        var fx = NumarkScratch.fxDefinitions[i];
        var val = (i === NumarkScratch.selectedFX) ? 0x7F : dimVal;
        midi.sendShortMsg(fx.status, fx.control, val);
    }
};

NumarkScratch.selectEffect = function(fxIndex) {
    if (fxIndex < 0 || fxIndex >= NumarkScratch.fxDefinitions.length) {
        return;
    }
    NumarkScratch.selectedFX = fxIndex;
    var fx = NumarkScratch.fxDefinitions[fxIndex];

    for (var u = 1; u <= 2; u++) {
        var slotGroup = "[EffectRack1_EffectUnit" + u + "_Effect1]";

        // Cargar efecto en Slot 1 de ambos bancos
        engine.setValue(slotGroup, "loaded_effect", fx.effectIndex);
        engine.setValue(slotGroup, "enabled", 1);
        if (fx.meta !== undefined) {
            engine.setParameter(slotGroup, "meta", fx.meta);
        }
    }

    NumarkScratch.updateFXLeds();
};

NumarkScratch.initFX = function() {
    // Inicializar ruteo: Unit 1 para canal izquierdo (CH 1 y 3), Unit 2 para canal derecho (CH 2 y 4)
    engine.setValue("[EffectRack1_EffectUnit1]", "group_[Channel1]_enable", 0);
    engine.setValue("[EffectRack1_EffectUnit1]", "group_[Channel2]_enable", 0);
    engine.setValue("[EffectRack1_EffectUnit1]", "group_[Channel3]_enable", 0);
    engine.setValue("[EffectRack1_EffectUnit1]", "group_[Channel4]_enable", 0);

    engine.setValue("[EffectRack1_EffectUnit2]", "group_[Channel1]_enable", 0);
    engine.setValue("[EffectRack1_EffectUnit2]", "group_[Channel2]_enable", 0);
    engine.setValue("[EffectRack1_EffectUnit2]", "group_[Channel3]_enable", 0);
    engine.setValue("[EffectRack1_EffectUnit2]", "group_[Channel4]_enable", 0);

    // Inicializar mix, super1 y meta en valores musicales listos para actuar
    for (var u = 1; u <= 2; u++) {
        var uGroup = "[EffectRack1_EffectUnit" + u + "]";
        var sGroup = uGroup + "_Effect1";
        engine.setParameter(uGroup, "mix", 0.65);
        engine.setParameter(uGroup, "super1", 0.65);
        engine.setParameter(sGroup, "meta", 0.65);
        engine.setValue(sGroup, "enabled", 1);
    }

    // Seleccionar Echo por defecto
    NumarkScratch.selectEffect(0);
};

NumarkScratch.fxButtonInput = function(channel, control, value, status, _group) {
    // Solo disparar en Note On (value > 0)
    var isNoteOn = ((status & 0xF0) === 0x90) && (value > 0);
    if (!isNoteOn) {
        return;
    }

    var fxIndex = -1;
    if (channel === 0x08) { // Channel 9 (status 0x98)
        if (control === 0x00) fxIndex = 0;      // Echo
        else if (control === 0x01) fxIndex = 1; // Delay
        else if (control === 0x02) fxIndex = 2; // Flanger
    } else if (channel === 0x09) { // Channel 10 (status 0x99)
        if (control === 0x03) fxIndex = 3;      // Reverb
        else if (control === 0x04) fxIndex = 4; // V.Echo
        else if (control === 0x05) fxIndex = 5; // Phaser
    }

    if (fxIndex !== -1) {
        NumarkScratch.selectEffect(fxIndex);
    }
};

NumarkScratch.paddleDeck1 = function(_channel, _control, value, _status, _group) {
    var active = (value > 0);
    var u1 = "[EffectRack1_EffectUnit1]";
    // Activa EffectUnit1 para los decks del lado izquierdo (Deck 1 y Deck 3) y el master enable de la unidad
    engine.setValue(u1, "enabled", active ? 1 : 0);
    engine.setValue(u1, "group_[Channel1]_enable", active ? 1 : 0);
    engine.setValue(u1, "group_[Channel3]_enable", active ? 1 : 0);
    engine.setValue(u1 + "_Effect1", "enabled", active ? 1 : 0);
};

NumarkScratch.paddleDeck2 = function(_channel, _control, value, _status, _group) {
    var active = (value > 0);
    var u2 = "[EffectRack1_EffectUnit2]";
    // Activa EffectUnit2 para los decks del lado derecho (Deck 2 y Deck 4) y el master enable de la unidad
    engine.setValue(u2, "enabled", active ? 1 : 0);
    engine.setValue(u2, "group_[Channel2]_enable", active ? 1 : 0);
    engine.setValue(u2, "group_[Channel4]_enable", active ? 1 : 0);
    engine.setValue(u2 + "_Effect1", "enabled", active ? 1 : 0);
};

NumarkScratch.fxDryWetInput = function(channel, _control, value, _status, group) {
    var normalized = value / 127.0;
    var units = [];
    if (group && group.indexOf("EffectRack1_EffectUnit") !== -1) {
        units.push(group);
    } else if (channel === 0x08) {
        units.push("[EffectRack1_EffectUnit1]");
    } else if (channel === 0x09) {
        units.push("[EffectRack1_EffectUnit2]");
    } else {
        units.push("[EffectRack1_EffectUnit1]", "[EffectRack1_EffectUnit2]");
    }

    for (var i = 0; i < units.length; i++) {
        var uGroup = units[i];
        var sGroup = uGroup + "_Effect1";

        if (NumarkScratch.isShifted) {
            // Shift + Perilla: Control fino de tiempo de delay / velocidad de LFO
            engine.setParameter(sGroup, "parameter1", normalized);
        } else {
            // Perilla FX de Numark Scratch: Dry/Wet Mix y SuperKnob (sin pisar preset fx.meta)
            engine.setParameter(uGroup, "mix", normalized);
            engine.setParameter(uGroup, "super1", normalized);
        }
    }
};



NumarkScratch.XfaderContainer = function() {

    this.crossfader = new components.Pot({

        midi: [0xBF, 0x08],

        group: "[Master]",

        inKey: "crossfader",

    });



    this.setCurve = function(channel, control, value, _status, _group) {

        switch (value) {

        case 0x00: // Additive/Linear

            engine.setValue("[Mixer Profile]", "xFaderMode", 0);

            engine.setValue("[Mixer Profile]", "xFaderCalibration", 0.4);

            engine.setValue("[Mixer Profile]", "xFaderCurve", 0.9);

            break;

        case 0x7F:  // Picnic Bench/Fast Cut

            engine.setValue("[Mixer Profile]", "xFaderMode", 0);

            engine.setValue("[Mixer Profile]", "xFaderCalibration", 1);

            engine.setValue("[Mixer Profile]", "xFaderCurve", 999.6);

            break;

        }

    };



    this.xFaderReverse = new components.Button({

        group: "[Mixer Profile]",

        inKey: "xFaderReverse"

    });

};



NumarkScratch.XfaderContainer.prototype = new components.ComponentContainer();



NumarkScratch.setChannelInput = function(channel, control, value, _status, _group) {

    const number = (control === 0x57) ? 1 : 2;

    const channelgroup = `[Channel${number}]`;



    switch (value) {

    case 0x00:  // PC and turn on vinyl control

        engine.setValue(channelgroup, "passthrough", 0);

        engine.setValue(channelgroup, "vinylcontrol_enabled", 1);

        break;

    case 0x02:  // PHONO/LINE and turn off vinyl control

        engine.setValue(channelgroup, "passthrough", 1);

        engine.setValue(channelgroup, "vinylcontrol_enabled", 0);

        break;

    }

};



NumarkScratch.Deck = function(number) {

    components.Deck.call(this, number);



    const channel = number;



    this.pflButton = new components.Button({

        midi: [0x90 + channel, 0x1B],

        key: "pfl",

        output: function(value) {

            const note = (value === 0x00 ? 0x80 : 0x90) + channel;

            midi.sendShortMsg(note, 0x1B, this.outValueScale(value));

        }

    });



    this.volume = new components.Pot({

        inKey: "volume"

    });



    this.treble = new components.Pot({

        group: `[EqualizerRack1_${this.currentDeck}_Effect1]`,

        inKey: "parameter3"

    });



    this.mid = new components.Pot({

        group: `[EqualizerRack1_${this.currentDeck}_Effect1]`,

        inKey: "parameter2"

    });



    this.bass = new components.Pot({

        group: `[EqualizerRack1_${this.currentDeck}_Effect1]`,

        inKey: "parameter1"

    });



    this.filter = new components.Pot({

        group: `[QuickEffectRack1_${this.currentDeck}]`,

        inKey: "super1"

    });



    this.gain = new components.Pot({

        inKey: "pregain"

    });



    const encoderInvert = function(key) {

        return NumarkScratch.invertLoopEncoderFunction ? (key === "unshift" ? "shift" : "unshift") : key;

    };



    this.loopPlus = new components.Encoder({

        midi: [0x93 + channel, 0x35],

        [encoderInvert("unshift")]: function() {

            this.group = `[Channel${ channel}]`;

            this.inKey = "loop_double";

        },

        [encoderInvert("shift")]: function() {
            if (engine.getValue("[Library]", "focused_widget") === 0) {
                engine.setValue("[Library]", "focused_widget", 3);
            }
            this.group = "[Library]";
            this.inKey = "MoveDown";
        }

    });



    this.loopMinus = new components.Encoder({

        midi: [0x93 + channel, 0x34],

        [encoderInvert("unshift")]: function() {

            this.group = `[Channel${ channel}]`;

            this.inKey = "loop_halve";

        },

        [encoderInvert("shift")]: function() {
            if (engine.getValue("[Library]", "focused_widget") === 0) {
                engine.setValue("[Library]", "focused_widget", 3);
            }
            this.group = "[Library]";
            this.inKey = "MoveUp";
        }

    });



    this.loopButton = new components.Button({

        midi: [0x93 + channel, 0x3F],

        [encoderInvert("unshift")]: function() {

            this.group = `[Channel${ channel}]`;

            this.inKey = "beatloop_activate";

        },

        [encoderInvert("shift")]: function() {

            this.group = `[Channel${ channel}]`;

            this.inKey = "LoadSelectedTrack";

        }

    });



    this.padSection = new NumarkScratch.PadSection(number);



    this.reconnectComponents(function(component) {

        if (component.group === undefined) {

            component.group = this.currentDeck;

        }

    });

};



NumarkScratch.Deck.prototype = new components.Deck();



// Pad modes control codes

NumarkScratch.PadModeControls = {

    HOTCUE: 0x00,

    SAMPLER: 0x07,

    ROLL: 0x0B,

};



NumarkScratch.PadSection = function(deckNumber) {

    components.ComponentContainer.call(this);



    this.modes = {};

    this.modes[NumarkScratch.PadModeControls.HOTCUE] = new NumarkScratch.ModeHotcue(deckNumber);

    this.modes[NumarkScratch.PadModeControls.SAMPLER] = new NumarkScratch.ModeSampler(deckNumber);

    this.modes[NumarkScratch.PadModeControls.ROLL] = new NumarkScratch.ModeRoll(deckNumber);



    this.modeButtonPress = function(channel, control, _value) {

        this.setMode(channel, control);

    };



    this.padPress = function(channel, control, value, status, group) {

        const i = (control - 0x14) % 8;

        this.currentMode.pads[i].input(channel, control, value, status, group);

    };



    this.setMode = function(_channel, control) {

        const newMode = this.modes[control];

        this.currentMode.forEachComponent(function(component) {

            component.disconnect();

        });



        newMode.forEachComponent(function(component) {

            component.connect();

            component.trigger();

        });



        this.currentMode = newMode;

    };



    this.currentMode = this.modes[NumarkScratch.PadModeControls.HOTCUE];

};

NumarkScratch.PadSection.prototype = Object.create(components.ComponentContainer.prototype);



NumarkScratch.ModeHotcue = function(deckNumber) {

    components.ComponentContainer.call(this);



    this.control = NumarkScratch.PadModeControls.HOTCUE;



    this.pads = new components.ComponentContainer();

    for (let i = 0; i < 4; i++) {

        this.pads[i] = new components.HotcueButton({

            group: `[Channel${deckNumber}]`,

            midi: [0x93 + deckNumber, 0x14 + i],

            number: i + 1,

            shiftControl: true,

            sendShifted: true,

            shiftOffset: 0x08,

            outConnect: false

        });

    }

};

NumarkScratch.ModeHotcue.prototype = Object.create(components.ComponentContainer.prototype);



NumarkScratch.ModeRoll = function(deckNumber) {

    components.ComponentContainer.call(this);



    this.control = NumarkScratch.PadModeControls.ROLL;



    this.pads = new components.ComponentContainer();

    for (let i = 0; i < 4; i++) {

        this.pads[i] = new components.Button({

            group: `[Channel${deckNumber}]`,

            midi: [0x93 + deckNumber, 0x14 + i],

            size: NumarkScratch.autoLoopSizes[i],

            shiftControl: true,

            sendShifted: true,

            shiftOffset: 0x08,

            inKey: `beatlooproll_${NumarkScratch.autoLoopSizes[i]}_activate`,

            outKey: `beatloop_${NumarkScratch.autoLoopSizes[i]}_enabled`,

            outConnect: false

        });

    }

};

NumarkScratch.ModeRoll.prototype = Object.create(components.ComponentContainer.prototype);



NumarkScratch.ModeSampler = function(deckNumber) {

    components.ComponentContainer.call(this);



    this.control = NumarkScratch.PadModeControls.SAMPLER;



    this.pads = new components.ComponentContainer();

    for (let i = 0; i < 4; i++) {

        this.pads[i] = new components.SamplerButton({

            midi: [0x93 + deckNumber, 0x14 + i],

            number: i + 1,

            shiftControl: true,

            sendShifted: true,

            shiftOffset: 0x08,

            outConnect: false

        });

    }

};

NumarkScratch.ModeSampler.prototype = Object.create(components.ComponentContainer.prototype);

