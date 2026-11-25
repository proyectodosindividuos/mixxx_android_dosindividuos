var ArturiaMiniLabMk3 = {};

ArturiaMiniLabMk3.init = function(_id, _debugging) {
};

ArturiaMiniLabMk3.shutdown = function() {
};

ArturiaMiniLabMk3.mainEncoder = function(_channel, _control, value, _status, _group) {
    var delta = value < 64 ? value : value - 128;
    engine.setValue("[Library]", "MoveVertical", delta);
};
