.pragma library

// Shared Camelot Wheel (1A-12A / 1B-12B) & Pitch Range (±8% / ±16% / ±50%) helpers
// Used by Reloop, DI Platinum, and Classic Decks.

// Official 12-sector Camelot harmonic wheel colors (index 1..12)
var CAMELOT_COLORS = [
    "#38BDF8", // 0: fallback
    "#FF5964", // 1A/1B  - Coral Red
    "#FF7A45", // 2A/2B  - Tangerine
    "#FFA928", // 3A/3B  - Amber Orange
    "#EAB308", // 4A/4B  - Gold Yellow
    "#84CC16", // 5A/5B  - Lime Green
    "#22C55E", // 6A/6B  - Emerald Green
    "#10B981", // 7A/7B  - Mint Teal
    "#06B6D4", // 8A/8B  - Cyan
    "#3898EC", // 9A/9B  - Sky Blue
    "#6366F1", // 10A/10B - Indigo
    "#A855F7", // 11A/11B - Violet
    "#EC4899"  // 12A/12B - Magenta Pink
];

var TRAD_TO_CAMELOT = {
    "c": "8B", "b#": "8B",
    "db": "3B", "c#": "3B",
    "d": "10B",
    "eb": "5B", "d#": "5B",
    "e": "12B", "fb": "12B",
    "f": "7B", "e#": "7B",
    "gb": "2B", "f#": "2B", "f#/gb": "2B",
    "g": "9B",
    "ab": "4B", "g#": "4B",
    "a": "11B",
    "bb": "6B", "a#": "6B",
    "b": "1B", "cb": "1B",
    "cm": "5A", "b#m": "5A",
    "c#m": "12A", "dbm": "12A",
    "dm": "7A",
    "ebm": "2A", "d#m": "2A", "d#m/ebm": "2A",
    "em": "9A", "fbm": "9A",
    "fm": "4A", "e#m": "4A",
    "f#m": "11A", "gbm": "11A",
    "gm": "6A",
    "g#m": "1A", "abm": "1A",
    "am": "8A",
    "bbm": "3A", "a#m": "3A",
    "bm": "10A", "cbm": "10A"
};

function openKeyToCamelot(num, letter) {
    var cam = ((num + 6) % 12) + 1;
    return cam + (letter === "m" ? "A" : "B");
}

function normalizeToCamelot(raw) {
    if (!raw) return "--";
    var s = String(raw).trim();
    if (s.length === 0 || s === "--" || s === "INVALID" || s === "0") return "--";

    // Already Camelot (e.g. "8A", "12B", "08a")
    var mCam = /^0?(1[0-2]|[1-9])\s*([abAB])$/.exec(s);
    if (mCam) {
        return parseInt(mCam[1], 10) + mCam[2].toUpperCase();
    }

    // OpenKey (e.g. "1d", "10m")
    var mOk = /^0?(1[0-2]|[1-9])\s*([dmDM])$/.exec(s);
    if (mOk) {
        return openKeyToCamelot(parseInt(mOk[1], 10), mOk[2].toLowerCase());
    }

    // Traditional / ID3v2 (handle Unicode sharp/flat)
    var clean = s.replace(/♯/g, "#").replace(/♭/g, "b").replace(/\s+/g, "").toLowerCase();
    if (TRAD_TO_CAMELOT[clean]) {
        return TRAD_TO_CAMELOT[clean];
    }
    return s;
}

// Convert Mixxx visual_key (1..24) or fallback track keyText to Camelot (1A..12B)
// Note: KeyUtils::KeyNotation::Lancelot === 3
function toCamelot(visualKey, fallbackKeyText, keyUtils) {
    var vk = Number(visualKey);
    if (keyUtils && vk > 0 && keyUtils.keyIsValid(vk)) {
        var str = keyUtils.keyToString(vk, 3);
        if (str && str.length > 0) {
            return normalizeToCamelot(str);
        }
    }
    return normalizeToCamelot(fallbackKeyText);
}

// Harmonic color for a Camelot string like "8A" or "11B"
function camelotColor(camelotStr) {
    if (!camelotStr) return "#38BDF8";
    var m = /^(1[0-2]|[1-9])[ABab]$/.exec(String(camelotStr).trim());
    if (!m) return "#38BDF8";
    var num = parseInt(m[1], 10);
    return (num >= 1 && num <= 12) ? CAMELOT_COLORS[num] : "#38BDF8";
}

// Strict 3-step controller pitch range cycle: ±8% -> ±16% -> ±50% -> ±8%
function nextPitchRange(currentRange) {
    var v = Number(currentRange);
    if (v < 0.12) return 0.16;
    if (v < 0.30) return 0.50;
    return 0.08;
}

// Visual color cue by pitch range intensity: ±8% cyan/blue, ±16% amber, ±50% coral/red
function pitchRangeColor(currentRange) {
    var v = Number(currentRange);
    if (v >= 0.30) return "#EF4444"; // ±50%
    if (v >= 0.12) return "#F59E0B"; // ±16%
    return "#18C8FF";                // ±8%
}

function pitchRangeText(currentRange) {
    var pct = Math.round(Number(currentRange) * 100);
    if (pct <= 0) pct = 8;
    return "±" + pct + "%";
}
