var ReloopRP8000MK2 = {};

ReloopRP8000MK2.init = function(_id, _debugging) {
};

ReloopRP8000MK2.shutdown = function() {
};

ReloopRP8000MK2.traxEncoder = function(_channel, _control, value, _status, _group) {
    var delta = value < 64 ? value : value - 128;
    engine.setValue("[Library]", "MoveVertical", delta);
};
