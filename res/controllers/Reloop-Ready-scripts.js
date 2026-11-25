var ReloopReady = {};

ReloopReady.shiftState = false;

ReloopReady.init = function(_id, _debugging) {
    ReloopReady.shiftState = false;
};

ReloopReady.shutdown = function() {
};

ReloopReady.shiftButton = function(_channel, _control, value, _status, _group) {
    ReloopReady.shiftState = value > 0;
};

ReloopReady.wheelTouch = function(_channel, _control, value, _status, group) {
    var deckNumber = script.deckFromGroup(group);
    if (value > 0) {
        engine.scratchEnable(deckNumber, 128, 33 + 1 / 3, 1.0 / 8, (1.0 / 8) / 32);
    } else {
        engine.scratchDisable(deckNumber);
    }
};

ReloopReady.wheelTurn = function(_channel, _control, value, _status, group) {
    var deckNumber = script.deckFromGroup(group);
    var newValue = value < 64 ? value : value - 128;
    if (engine.isScratching(deckNumber)) {
        engine.scratchTick(deckNumber, newValue);
    } else {
        engine.setValue(group, "jog", newValue);
    }
};

ReloopReady.browseEncoder = function(_channel, _control, value, _status, _group) {
    var delta = value < 64 ? value : value - 128;
    engine.setValue("[Library]", "MoveVertical", delta);
};
