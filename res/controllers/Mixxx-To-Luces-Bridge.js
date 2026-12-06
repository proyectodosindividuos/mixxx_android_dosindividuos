// ==============================================================================
// Mixxx-To-Luces-Bridge.js
// DMX LIGHT STUDIO | Advanced Audio-Reactive Musical Lighting Engine (V2 Full Architecture)
// ==============================================================================

var Mixxx_Luces_Bridge = {
    syncEnabled: true,
    beatCounter: 0,
    inBreakdown: false,
    lastActiveVolume: 1.0,
    laserActive: false,
    controlsBound: false,
    bindTimerId: 0,
    subBeatTimerId: 0,
    attempts: 0,
    lastBeatTime: 0,
    beatIntervalMs: 500,
    syncOffsetMs: 50,
    lookaheadTimerId: 0,
    scratchLeftActive: false,
    scratchRightActive: false,
    deckScratchState: [false, false, false, false, false],
    lastScratchMidiTs: { 1: 0, 2: 0 },
    allDecksStopped: true,
    alternateColorIndex: 0,
    lastEqMidi: { low: -1, mid: -1, high: -1 },
    lastAudioBeatTs: 0,
    lastActiveDeckVu: 0,
    lastAudioDominantDeck: null,
    offsetDelayTimers: [],

    // 11 metric divisions matching lighting_rack.xml: 0..10
    // 0: 1/32, 1: 1/16, 2: 1/8, 3: 1/4, 4: 1/2, 5: 1 beat, 6: 2, 7: 4, 8: 8, 9: 16, 10: 32
    beatDividers: [0.03125, 0.0625, 0.125, 0.25, 0.5, 1, 2, 4, 8, 16, 32],
    subBeatTimers: [],

    cueBlocked: {},
    allowBeatDivChange: true,
    isApplyingScene: false,

    savedScenes: (typeof CUSTOM_SCENES_DB !== "undefined" && CUSTOM_SCENES_DB) ? CUSTOM_SCENES_DB : {},

    rackParamKeys: [
        "band_low_active",
        "band_mid_active",
        "band_high_active",
        "color_low",
        "color_mid",
        "color_high",
        "eq_tricolor_active",
        "dimmer_eq_dominant",
        "master_dimmer",
        "pump_depth",
        "dimmer_min",
        "dimmer_max",
        "vol_dimmer_enabled",
        "beat_transient_enabled",
        "invert_duck_active",
        "rhythm_source",
        "beat_divider",
        "flash_head_color",
        "flash_heads_enabled",
        "flash_laser_red_enabled",
        "flash_laser_green_enabled",
        "motor_preset",
        "motor_speed_mode",
        "pan_speed",
        "tilt_speed",
        "tilt_mode",
        "pan_direction",
        "scratch_dvs_enabled",
        "scratch_fx_mode",
        "strobe_rate",
        "fx_reactive_enabled",
        "fx_palette",
        "fx_flash_speed",
        "fx_tilt_shake",
        "fade_close_duration"
    ],

    defaultScenes: {
        0: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 1, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.6667, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        1: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 4, "color_high": 1, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8235, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        2: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 0, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.94, "pump_depth": 0.55, "dimmer_min": 0.7451, "dimmer_max": 0.9412, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        3: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.96, "pump_depth": 0.55, "dimmer_min": 0.7255, "dimmer_max": 0.9608, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        4: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 4, "color_high": 3, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8627, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 0},
        5: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 1, "color_high": 2, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.98, "pump_depth": 0.55, "dimmer_min": 0.7843, "dimmer_max": 0.9804, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        6: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.7843, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 4, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        7: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 0, "color_high": 1, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8824, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        8: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 2, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8235, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        9: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 2, "color_high": 1, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.82, "pump_depth": 0.55, "dimmer_min": 0.6078, "dimmer_max": 0.8235, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        10: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 4, "color_high": 3, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9216, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        11: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 1, "color_high": 3, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.96, "pump_depth": 0.55, "dimmer_min": 0.7647, "dimmer_max": 0.9608, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 4, "tilt_mode": 2, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        12: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 0, "color_low": 2, "color_mid": 4, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.69, "pump_depth": 0.2, "dimmer_min": 0.4706, "dimmer_max": 0.6863, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        13: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.7059, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        14: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 1, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8431, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        15: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 4, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.902, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        16: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 3, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.96, "pump_depth": 0.55, "dimmer_min": 0.7647, "dimmer_max": 0.9608, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        17: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 0, "color_low": 2, "color_mid": 4, "color_high": 1, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.78, "pump_depth": 0.55, "dimmer_min": 0.5686, "dimmer_max": 0.7843, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        18: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 2, "color_high": 3, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.98, "pump_depth": 0.55, "dimmer_min": 0.7843, "dimmer_max": 0.9804, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        19: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 2, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.98, "pump_depth": 0.55, "dimmer_min": 0.7843, "dimmer_max": 0.9804, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        20: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 4, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8627, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        21: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 2, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.88, "pump_depth": 0.55, "dimmer_min": 0.6471, "dimmer_max": 0.8824, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        22: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 0, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.7255, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 3, "tilt_mode": 2, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        23: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 2, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.94, "pump_depth": 0.55, "dimmer_min": 0.7451, "dimmer_max": 0.9412, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        24: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 3, "color_high": 1, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8039, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        25: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8824, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 0},
        26: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8627, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        27: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8235, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        28: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9216, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        29: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 4, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.7255, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        30: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 3, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8431, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        31: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8235, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        32: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 1, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8627, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        33: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 2, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.82, "pump_depth": 0.55, "dimmer_min": 0.6275, "dimmer_max": 0.8235, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        34: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.6863, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        35: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 2, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8824, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        36: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8627, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        37: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9608, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        38: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 4, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.96, "pump_depth": 0.55, "dimmer_min": 0.7647, "dimmer_max": 0.9608, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        39: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.98, "pump_depth": 0.55, "dimmer_min": 0.7843, "dimmer_max": 0.9804, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 4, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        40: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 0, "color_high": 4, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8039, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        41: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.8, "pump_depth": 0.55, "dimmer_min": 0.5882, "dimmer_max": 0.8039, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        42: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 0, "color_high": 3, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8824, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        43: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 0, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.98, "pump_depth": 0.55, "dimmer_min": 0.7843, "dimmer_max": 0.9804, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        44: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 1, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.94, "pump_depth": 0.55, "dimmer_min": 0.7255, "dimmer_max": 0.9412, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        45: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.7059, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 2, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        46: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 3, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.98, "pump_depth": 0.8, "dimmer_min": 0.7647, "dimmer_max": 0.9804, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        47: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8235, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        48: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 0, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.9, "pump_depth": 0.55, "dimmer_min": 0.6863, "dimmer_max": 0.902, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        49: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 1, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.84, "pump_depth": 0.55, "dimmer_min": 0.6275, "dimmer_max": 0.8431, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        50: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 2, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8431, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        51: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8235, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        52: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 2, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.7059, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        53: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.94, "pump_depth": 0.55, "dimmer_min": 0.7255, "dimmer_max": 0.9412, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        54: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 2, "color_mid": 2, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.71, "pump_depth": 0.2, "dimmer_min": 0.4902, "dimmer_max": 0.7059, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        55: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 2, "color_mid": 3, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.69, "pump_depth": 0.2, "dimmer_min": 0.4706, "dimmer_max": 0.6863, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 4, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        56: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 0, "color_mid": 0, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.73, "pump_depth": 0.2, "dimmer_min": 0.5098, "dimmer_max": 0.7255, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        57: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 1, "color_mid": 1, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.69, "pump_depth": 0.2, "dimmer_min": 0.4706, "dimmer_max": 0.6863, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 4, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        58: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 4, "color_mid": 4, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.73, "pump_depth": 0.2, "dimmer_min": 0.5294, "dimmer_max": 0.7255, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        59: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 0.98, "pump_depth": 0.55, "dimmer_min": 0.7843, "dimmer_max": 0.9804, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        60: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 4, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8431, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        61: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 1, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.7255, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 3, "tilt_mode": 2, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        62: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 3, "color_high": 1, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8824, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        63: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 2, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.96, "pump_depth": 0.55, "dimmer_min": 0.7647, "dimmer_max": 0.9608, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        64: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 3, "color_mid": 4, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.59, "pump_depth": 0.2, "dimmer_min": 0.3922, "dimmer_max": 0.5882, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 4, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        65: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 4, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.71, "pump_depth": 0.2, "dimmer_min": 0.5098, "dimmer_max": 0.7059, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        66: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 4, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8235, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        67: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8627, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        68: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 0, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.902, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        69: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9412, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        70: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 1, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8824, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        71: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.902, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        72: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 4, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.84, "pump_depth": 0.55, "dimmer_min": 0.6471, "dimmer_max": 0.8431, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        73: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 0, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.73, "pump_depth": 0.55, "dimmer_min": 0.5098, "dimmer_max": 0.7255, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        74: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 0, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.78, "pump_depth": 0.55, "dimmer_min": 0.5686, "dimmer_max": 0.7843, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 2, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 2},
        75: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 2, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.76, "pump_depth": 0.55, "dimmer_min": 0.549, "dimmer_max": 0.7647, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        76: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 0, "color_high": 1, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.8431, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        77: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 0, "color_low": 0, "color_mid": 4, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.8, "pump_depth": 0.2, "dimmer_min": 0.5686, "dimmer_max": 0.8039, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        78: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 1, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.94, "pump_depth": 0.8, "dimmer_min": 0.6667, "dimmer_max": 0.9412, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 5, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        79: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.84, "pump_depth": 0.55, "dimmer_min": 0.6275, "dimmer_max": 0.8431, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 2},
        80: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.96, "pump_depth": 0.8, "dimmer_min": 0.7059, "dimmer_max": 0.9608, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        81: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 0, "color_high": 1, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.88, "pump_depth": 0.55, "dimmer_min": 0.6471, "dimmer_max": 0.8824, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        82: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 4, "color_mid": 0, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.71, "pump_depth": 0.2, "dimmer_min": 0.4902, "dimmer_max": 0.7059, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 4, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        83: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 0, "color_low": 2, "color_mid": 4, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.8, "pump_depth": 0.55, "dimmer_min": 0.6078, "dimmer_max": 0.8039, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        84: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 1, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8627, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 1},
        85: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.902, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        86: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 4, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9216, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        87: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 1, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.96, "pump_depth": 0.55, "dimmer_min": 0.7647, "dimmer_max": 0.9608, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 2, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        88: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.92, "pump_depth": 0.55, "dimmer_min": 0.7255, "dimmer_max": 0.9216, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 5, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 2},
        89: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 1, "color_mid": 2, "color_high": 1, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.8431, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        90: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.55, "dimmer_min": 0.9216, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 3, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 3, "tilt_speed": 3, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.4314, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 0, "fade_close_duration": 1},
        91: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 0, "color_low": 4, "color_mid": 1, "color_high": 0, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.84, "pump_depth": 0.2, "dimmer_min": 0.6471, "dimmer_max": 0.8431, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 1, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 1, "tilt_speed": 1, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        92: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 2, "color_mid": 2, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.29, "pump_depth": 0.2, "dimmer_min": 0.1765, "dimmer_max": 0.2941, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 4, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        93: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 0, "color_mid": 0, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.27, "pump_depth": 0.2, "dimmer_min": 0.1569, "dimmer_max": 0.2745, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 4, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        94: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 4, "color_mid": 4, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.33, "pump_depth": 0.2, "dimmer_min": 0.1961, "dimmer_max": 0.3333, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 4, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 2, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        95: {"band_low_active": 1, "band_mid_active": 0, "band_high_active": 0, "color_low": 1, "color_mid": 2, "color_high": 1, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 0.25, "pump_depth": 0.2, "dimmer_min": 0.1373, "dimmer_max": 0.2549, "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0, "rhythm_source": 1, "beat_divider": 6, "flash_head_color": 0, "flash_heads_enabled": 0, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 0, "motor_schema_v2": 1, "motor_speed_mode": 1, "pan_speed": 0, "tilt_speed": 0, "tilt_mode": 1, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 1, "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 3},
        96: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 3, "color_mid": 3, "color_high": 4, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9804, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        97: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 2, "color_mid": 2, "color_high": 3, "eq_tricolor_active": 1, "dimmer_eq_dominant": 1, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.902, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 1, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        98: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 0, "color_mid": 0, "color_high": 2, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9412, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 0, "motor_preset": 6, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 4, "tilt_speed": 4, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.6471, "fx_reactive_enabled": 1, "fx_palette": 0, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
        99: {"band_low_active": 1, "band_mid_active": 1, "band_high_active": 1, "color_low": 4, "color_mid": 4, "color_high": 3, "eq_tricolor_active": 0, "dimmer_eq_dominant": 0, "master_dimmer": 1.0, "pump_depth": 0.8, "dimmer_min": 0.9412, "dimmer_max": 1.0, "vol_dimmer_enabled": 1, "beat_transient_enabled": 1, "invert_duck_active": 0, "rhythm_source": 0, "beat_divider": 4, "flash_head_color": 5, "flash_heads_enabled": 1, "flash_laser_red_enabled": 1, "flash_laser_green_enabled": 1, "motor_preset": 7, "motor_schema_v2": 1, "motor_speed_mode": 0, "pan_speed": 5, "tilt_speed": 5, "tilt_mode": 0, "pan_direction": 0, "scratch_dvs_enabled": 1, "scratch_fx_mode": 0, "strobe_rate": 0.8431, "fx_reactive_enabled": 1, "fx_palette": 1, "fx_flash_speed": 1, "fx_tilt_shake": 1, "fade_close_duration": 0},
    },

    captureCurrentScene: function () {
        var cur = Math.round(engine.getValue("[Lighting]", "current_scene") || 0);
        var snap = {};
        for (var i = 0; i < Mixxx_Luces_Bridge.rackParamKeys.length; i++) {
            var k = Mixxx_Luces_Bridge.rackParamKeys[i];
            snap[k] = engine.getValue("[Lighting]", k);
        }
        Mixxx_Luces_Bridge.savedScenes[cur] = snap;
        Mixxx_Luces_Bridge.savedScenes[String(cur)] = snap;
        print("[Mixxx-Luces] ¡Snapshot capturado en memoria para Escena #" + (cur + 1) + "!");
    },

    applySceneToRack: function (sceneIdx) {
        if (sceneIdx === 70) {
            print("[Mixxx-Luces] 00 MODO LIBRE (SIN ESCENA) activo -> Controles EQ, Beat y Motores libres.");
            return;
        }
        var snap = Mixxx_Luces_Bridge.savedScenes[sceneIdx] || Mixxx_Luces_Bridge.savedScenes[String(sceneIdx)] || Mixxx_Luces_Bridge.defaultScenes[sceneIdx];
        if (!snap) {
            print("[Mixxx-Luces] Escena #" + (sceneIdx + 1) + " no tiene definicion.");
            return;
        }
        print("[Mixxx-Luces] Restaurando controles del Rack (carga atomica) para Escena #" + (sceneIdx + 1) + "!");
        Mixxx_Luces_Bridge.isApplyingScene = true;
        try {
            engine.setValue("[Lighting]", "manual_mode", 0);
            for (var key in snap) {
                if (snap.hasOwnProperty(key) && key !== "name" && key !== "show_master_active") {
                    engine.setValue("[Lighting]", key, snap[key]);
                }
            }
            engine.setValue("[Lighting]", "color_eq_mode", (snap.eq_tricolor_active > 0) ? 1 : 0);
        } finally {
            Mixxx_Luces_Bridge.isApplyingScene = false;
        }
        midi.sendShortMsg(0xB0, 36, 0);
        var offVal = engine.getValue("[Lighting]", "sync_offset");
        if (offVal !== null && offVal !== undefined) {
            Mixxx_Luces_Bridge.syncOffsetMs = Math.round((Math.max(0, Math.min(1.0, offVal)) - 0.5) * 400);
        }
        Mixxx_Luces_Bridge.evaluateVolumeFader();
        Mixxx_Luces_Bridge.evaluateEqTriBand();
        Mixxx_Luces_Bridge.evaluateFxStatus();
        Mixxx_Luces_Bridge.evaluateScratchStatus();
    },

    getDeckEffectiveVolume: function (deckNum) {
        var dk = "[Channel" + deckNum + "]";
        var vol = engine.getValue(dk, "volume");
        if (vol === null || vol === undefined) vol = 0.0;
        var xf = engine.getValue("[Master]", "crossfader");
        if (xf === null || xf === undefined) xf = 0.0;
        var orient = engine.getValue(dk, "orientation");
        if (orient === null || orient === undefined) {
            orient = (deckNum === 1 || deckNum === 3) ? 0 : 2;
        }
        var xfGain = 1.0;
        if (orient === 0) {
            xfGain = (xf > 0.0) ? Math.max(0.0, 1.0 - xf) : 1.0;
        } else if (orient === 2) {
            xfGain = (xf < 0.0) ? Math.max(0.0, 1.0 + xf) : 1.0;
        }
        return vol * xfGain;
    },

    getDominantPlayingDeck: function () {
        var bestDeck = null;
        var bestVol = -1.0;
        for (var d = 1; d <= 4; d++) {
            var dk = "[Channel" + d + "]";
            if (engine.getValue(dk, "play") > 0) {
                var eff = Mixxx_Luces_Bridge.getDeckEffectiveVolume(d);
                if (eff > bestVol) {
                    bestVol = eff;
                    bestDeck = dk;
                }
            }
        }
        return { deck: bestDeck, volume: bestVol };
    },

    isDeckLive: function (dk) {
        if (!(engine.getValue(dk, "track_loaded") > 0)) return false;
        var isVolDimOn = (engine.getValue("[Lighting]", "vol_dimmer_enabled") > 0);
        if (!isVolDimOn) return true;
        var deckNum = parseInt(dk.replace("[Channel", "").replace("]", ""), 10) || 1;
        var v = Mixxx_Luces_Bridge.getDeckEffectiveVolume(deckNum);
        return (v > 0.02);
    },

    init: function (id, debugging) {
        print("[Mixxx-Luces] Light Studio Matrix Inicializado en: " + id);
        Mixxx_Luces_Bridge.syncEnabled = true;
        if (typeof UniversalMidiLearn !== "undefined") {
            UniversalMidiLearn.initCoordinator();
        }

        // 1. Audio & Beat Listeners (Decks 1 a 4)
        for (var d = 1; d <= 4; d++) {
            (function (deckNum) {
                var group = "[Channel" + deckNum + "]";
                engine.makeConnection(group, "beat_active", function (val) {
                    if (val > 0 && engine.getValue(group, "play") > 0) {
                        var rSource = engine.getValue("[Lighting]", "rhythm_source");
                        if (rSource !== null && rSource !== undefined && rSource > 0) return; // Modo AUDIO usa transientes
                        var dom = Mixxx_Luces_Bridge.getDominantPlayingDeck();
                        if (dom.deck === group) {
                            Mixxx_Luces_Bridge.onBeat(group);
                        }
                    }
                });
            })(d);
        }

        // 2. Play / Stop Detectors (Decks 1 a 4: Fade-Out solo si TODOS están detenidos)
        var onPlayChange = function () {
            var anyPlaying = false;
            for (var d = 1; d <= 4; d++) {
                if (engine.getValue("[Channel" + d + "]", "play") > 0) {
                    anyPlaying = true;
                    break;
                }
            }
            if (!anyPlaying) {
                if (!Mixxx_Luces_Bridge.allDecksStopped) {
                    Mixxx_Luces_Bridge.allDecksStopped = true;
                    print("[Mixxx-Luces] Todos los Decks detenidos -> Fade-Out cinemático temporizado");
                    if (Mixxx_Luces_Bridge.lookaheadTimerId) {
                        engine.stopTimer(Mixxx_Luces_Bridge.lookaheadTimerId);
                        Mixxx_Luces_Bridge.lookaheadTimerId = 0;
                    }
                    Mixxx_Luces_Bridge.clearSubBeatTimers();
                    Mixxx_Luces_Bridge.clearOffsetDelayTimers();
                    Mixxx_Luces_Bridge.lastActiveDeckVu = 0;
                    Mixxx_Luces_Bridge.lastAudioDominantDeck = null;
                    Mixxx_Luces_Bridge.beatCounter = 0;
                    midi.sendShortMsg(0x90, 84, 127);
                }
            } else {
                Mixxx_Luces_Bridge.allDecksStopped = false;
                Mixxx_Luces_Bridge.evaluateEqTriBand();
            }
            Mixxx_Luces_Bridge.evaluateVolumeFader();
        };
        for (var d = 1; d <= 4; d++) {
            engine.makeConnection("[Channel" + d + "]", "play", onPlayChange);
        }

        // 3. Volume Fader & Crossfader Listeners (Decks 1 a 4)
        var onVol = function () {
            Mixxx_Luces_Bridge.evaluateVolumeFader();
            Mixxx_Luces_Bridge.evaluateEqTriBand();
        };
        for (var d = 1; d <= 4; d++) {
            engine.makeConnection("[Channel" + d + "]", "volume", onVol);
            engine.makeConnection("[Channel" + d + "]", "orientation", onVol);
        }
        engine.makeConnection("[Master]", "crossfader", onVol);

        // 4. Tri-Band EQ, Filter & VuMeter Listeners (Decks 1 a 4)
        var onEq = function () {
            Mixxx_Luces_Bridge.evaluateEqTriBand();
        };
        for (var d = 1; d <= 4; d++) {
            engine.makeConnection("[Channel" + d + "]", "filterLow", onEq);
            engine.makeConnection("[Channel" + d + "]", "filterMid", onEq);
            engine.makeConnection("[Channel" + d + "]", "filterHigh", onEq);
            engine.makeConnection("[Channel" + d + "]", "filterLowKill", onEq);
            engine.makeConnection("[Channel" + d + "]", "filterMidKill", onEq);
            engine.makeConnection("[Channel" + d + "]", "filterHighKill", onEq);
            engine.makeConnection("[Channel" + d + "]", "VuMeter", onEq);
            engine.makeConnection("[Channel" + d + "]", "quickeffect_super1", onEq);
        }

        // 5. Track Loaded Notification + Stems Prepare Trigger (Decks 1 a 4)
        for (var d = 1; d <= 4; d++) {
            (function (deckNum) {
                engine.makeConnection("[Channel" + deckNum + "]", "track_loaded", function (val) {
                    if (val > 0) {
                        var dur = engine.getValue("[Channel" + deckNum + "]", "duration") || 0;
                        var bpm = engine.getValue("[Channel" + deckNum + "]", "bpm") || 0;
                        if (dur > 0) {
                            print("[MIXXX_STEM_PREPARE] deck=" + deckNum + " duration=" + dur.toFixed(2) + " bpm=" + bpm.toFixed(2));
                        }
                        if (Mixxx_Luces_Bridge.syncEnabled) {
                            print("[Mixxx-Luces] Pista cargada en Deck " + deckNum + " -> Flash Platino");
                            midi.sendShortMsg(0x90, 93, 127);
                        }
                    }
                });
            })(d);
        }

        // 6. Jogwheel / Scratch DVS Listeners (Decks 1 a 4) - Estricto sin inercia
        for (var d = 1; d <= 4; d++) {
            (function (deckNum) {
                var group = "[Channel" + deckNum + "]";
                var isLeft = (deckNum === 1 || deckNum === 3);
                var platterKey = isLeft ? 1 : 2;
                var ccNum = isLeft ? 28 : 29;

                var updateTouchState = function () {
                    var scratchOn = (engine.getValue("[Lighting]", "scratch_dvs_enabled") > 0);
                    if (!scratchOn) {
                        Mixxx_Luces_Bridge.deckScratchState[deckNum] = false;
                        Mixxx_Luces_Bridge.evaluateScratchStatus();
                        return;
                    }
                    var s2 = (engine.getValue(group, "scratch2_enable") || 0) > 0;
                    var vc = (engine.getValue(group, "vinylcontrol_scratching") || 0) > 0;
                    var d_rate = engine.getValue(group, "vinylcontrol_rate");
                    var isDvsOn = (engine.getValue(group, "vinylcontrol_enabled") || 0) > 0;
                    var isPlay = (engine.getValue(group, "play") || 0) > 0;
                    var dvsReverse = isDvsOn && isPlay && (d_rate !== null && d_rate < -0.15);
                    Mixxx_Luces_Bridge.deckScratchState[deckNum] = (s2 || vc || dvsReverse);
                    Mixxx_Luces_Bridge.evaluateScratchStatus();
                };

                var sendScratchCC = function (val) {
                    if (!Mixxx_Luces_Bridge.syncEnabled) return;
                    if (!(engine.getValue("[Lighting]", "scratch_dvs_enabled") > 0)) return;
                    if (!Mixxx_Luces_Bridge.deckScratchState[deckNum]) return;
                    if (Math.abs(val) <= 0.04) return;
                    var now = new Date().getTime();
                    if (now - Mixxx_Luces_Bridge.lastScratchMidiTs[platterKey] < 20) return;
                    Mixxx_Luces_Bridge.lastScratchMidiTs[platterKey] = now;
                    var midiVal = Math.round(64 + (val * 35));
                    midiVal = Math.max(0, Math.min(127, midiVal));
                    if (midiVal !== 64) {
                        midi.sendShortMsg(0xB0, ccNum, midiVal);
                    }
                };

                // Contacto / Scratch enable nativo y DVS
                engine.makeConnection(group, "scratch2_enable", updateTouchState);
                engine.makeConnection(group, "vinylcontrol_scratching", updateTouchState);
                engine.makeConnection(group, "vinylcontrol_enabled", updateTouchState);

                // Movimiento angular de scratch en Jogwheel (delta)
                engine.makeConnection(group, "scratch2", function (val) {
                    sendScratchCC(val);
                });

                // Movimiento angular en Vinilo DVS
                engine.makeConnection(group, "vinylcontrol_rate", function (val) {
                    updateTouchState();
                    sendScratchCC(val);
                });
            })(d);
        }

        // 7. FX Units Monitoring (Units 1 a 4)
        var onFxChange = function () {
            Mixxx_Luces_Bridge.evaluateFxStatus();
        };
        for (var u = 1; u <= 4; u++) {
            var grp = "[EffectRack1_EffectUnit" + u + "]";
            engine.makeConnection(grp, "enabled", onFxChange);
        }

        // 8. Hot Cue Listeners (Decks 1..4, Cues 1..8)
        for (var d = 1; d <= 4; d++) {
            var deck = "[Channel" + d + "]";
            for (var c = 1; c <= 8; c++) {
                (function (dk, cue) {
                    engine.makeConnection(dk, "hotcue_" + cue + "_activate", function (value) {
                        if (!Mixxx_Luces_Bridge.syncEnabled) return;

                        var cueKey = dk + "_" + cue;
                        if (value > 0) {
                            if (!Mixxx_Luces_Bridge.isDeckLive(dk)) {
                                Mixxx_Luces_Bridge.cueBlocked[cueKey] = true;
                                return;
                            }
                            Mixxx_Luces_Bridge.cueBlocked[cueKey] = false;

                            // Leer selector del rack: flash_head_color (0..6)
                            // 0: CUE: PAD, 1: ROJO, 2: VERDE, 3: AZUL, 4: BLANCO, 5: PLATINO, 6: ALTERNA
                            var flashHeadColor = engine.getValue("[Lighting]", "flash_head_color");
                            if (flashHeadColor === null || flashHeadColor === undefined) flashHeadColor = 0;

                            var colorIndex;
                            if (flashHeadColor === 0) {
                                var colorInt = engine.getValue(dk, "hotcue_" + cue + "_color") || 0;
                                colorIndex = Mixxx_Luces_Bridge.getMidiColorIndex(colorInt);
                            } else if (flashHeadColor >= 1 && flashHeadColor <= 5) {
                                colorIndex = Math.round(flashHeadColor);
                            } else if (flashHeadColor === 6) {
                                Mixxx_Luces_Bridge.alternateColorIndex = (Mixxx_Luces_Bridge.alternateColorIndex % 5) + 1;
                                colorIndex = Mixxx_Luces_Bridge.alternateColorIndex;
                            } else {
                                colorIndex = 4; // Default Blanco
                            }

                            // Note On (70 + cue, colorIndex 1..5)
                            midi.sendShortMsg(0x90, 70 + cue, colorIndex);
                        } else {
                            // Release (Hold puro instantáneo) solo si el press fue emitido
                            if (Mixxx_Luces_Bridge.cueBlocked[cueKey]) {
                                Mixxx_Luces_Bridge.cueBlocked[cueKey] = false;
                                return;
                            }
                            midi.sendShortMsg(0x80, 70 + cue, 0);
                        }
                    });
                })(deck, c);
            }
        }

        // 9. Estado inicial de faders
        Mixxx_Luces_Bridge.evaluateVolumeFader();

        // 10. Polling timer: espera activamente a que el Skin termine de instanciarse
        Mixxx_Luces_Bridge.bindTimerId = engine.beginTimer(1000, Mixxx_Luces_Bridge.tryBindControls, false);
    },

    tryBindControls: function () {
        if (Mixxx_Luces_Bridge.controlsBound) return;
        try {
            Mixxx_Luces_Bridge.attempts++;

            var conn = engine.makeConnection("[Lighting]", "band_low_active", function (val) {
                midi.sendShortMsg(0x90, 101, (val > 0) ? 127 : 0);
            });

            if (!conn) {
                if (Mixxx_Luces_Bridge.attempts % 3 === 0) {
                    print("[Mixxx-Luces] Esperando instanciación del Skin... intento " + Mixxx_Luces_Bridge.attempts);
                }
                return;
            }

            if (Mixxx_Luces_Bridge.bindTimerId) {
                engine.stopTimer(Mixxx_Luces_Bridge.bindTimerId);
                Mixxx_Luces_Bridge.bindTimerId = 0;
            }
            Mixxx_Luces_Bridge.controlsBound = true;
            print("[Mixxx-Luces] ¡Skin detectado y disponible! Enlazando controles del Rack de Luces DMX...");

            // 1. Sync Toggle
            if (engine.getValue("[Skin]", "lighting_sync_enabled") === null || engine.getValue("[Skin]", "lighting_sync_enabled") === 0) {
                engine.setValue("[Skin]", "lighting_sync_enabled", 1);
            }
            Mixxx_Luces_Bridge.syncEnabled = (engine.getValue("[Skin]", "lighting_sync_enabled") > 0);
            midi.sendShortMsg(0x90, 88, Mixxx_Luces_Bridge.syncEnabled ? 127 : 0);
            midi.sendShortMsg(0x90, 82, Mixxx_Luces_Bridge.syncEnabled ? 0 : 127);

            engine.makeConnection("[Skin]", "lighting_sync_enabled", function (value) {
                Mixxx_Luces_Bridge.syncEnabled = (value !== 0);
                print("[Mixxx-Luces] Sync status: " + Mixxx_Luces_Bridge.syncEnabled);
                midi.sendShortMsg(0x90, 88, Mixxx_Luces_Bridge.syncEnabled ? 127 : 0);
                if (engine.getValue("[Lighting]", "show_master_active") !== (Mixxx_Luces_Bridge.syncEnabled ? 1 : 0)) {
                    engine.setValue("[Lighting]", "show_master_active", Mixxx_Luces_Bridge.syncEnabled ? 1 : 0);
                }
                if (!Mixxx_Luces_Bridge.syncEnabled) {
                    midi.sendShortMsg(0x90, 82, 127); // Blackout
                } else {
                    midi.sendShortMsg(0x90, 82, 0); // Blackout Off
                }
            });

            // Alternancia de pareja de Decks en modo 2-Decks (1-2 vs 3-4 para Reloop Ready)
            var updateDeckPairVisibility = function () {
                var is4 = (engine.getValue("[Skin]", "show_4decks") > 0);
                var layer34 = (engine.getValue("[Skin]", "reloop_ready_deck_layer") > 0);
                engine.setValue("[Skin]", "show_deck12", (is4 || !layer34) ? 1 : 0);
                engine.setValue("[Skin]", "show_deck34", (is4 || layer34) ? 1 : 0);
            };
            engine.makeConnection("[Skin]", "show_4decks", updateDeckPairVisibility);
            engine.makeConnection("[Skin]", "reloop_ready_deck_layer", updateDeckPairVisibility);
            updateDeckPairVisibility();

            // Visibilidad inteligente de botones DVS (ABS/REL/CONST) por deck
            var updateDvsVisibility = function () {
                var scratchActive = (engine.getValue("[Skin]", "numark_scratch_active") > 0);
                var layer34 = (engine.getValue("[Skin]", "reloop_ready_deck_layer") > 0);
                for (var dd = 1; dd <= 4; dd++) {
                    var hasVinyl = (engine.getValue("[Channel" + dd + "]", "vinylcontrol_enabled") > 0);
                    var isScratchDeck = (dd <= 2 && scratchActive && layer34);
                    engine.setValue("[Skin]", "show_dvs_deck" + dd, (hasVinyl || isScratchDeck) ? 1 : 0);
                }
            };
            engine.makeConnection("[Skin]", "numark_scratch_active", updateDvsVisibility);
            engine.makeConnection("[Skin]", "reloop_ready_deck_layer", updateDvsVisibility);
            for (var dv = 1; dv <= 4; dv++) {
                engine.makeConnection("[Channel" + dv + "]", "vinylcontrol_enabled", updateDvsVisibility);
            }
            updateDvsVisibility();

            // Sincronización del Botón Cuantizador Maestro (Protección Anti-Bucle Estricta)
            var quantizeLock = false;
            var applyMasterQuantize = function (target) {
                quantizeLock = true;
                for (var d = 1; d <= 4; d++) {
                    if (engine.getValue("[Channel" + d + "]", "quantize") !== target) {
                        engine.setValue("[Channel" + d + "]", "quantize", target);
                    }
                }
                quantizeLock = false;
            };
            engine.makeConnection("[Skin]", "master_quantize", function (val) {
                if (quantizeLock) return;
                var target = (val > 0) ? 1 : 0;
                print("[Mixxx] Cuantizador Maestro: " + (target ? "ON" : "OFF"));
                applyMasterQuantize(target);
            });
            applyMasterQuantize((engine.getValue("[Skin]", "master_quantize") > 0) ? 1 : 0);

            var onDeckQuantizeChange = function () {
                if (quantizeLock) return;
                var anyQ = false;
                for (var d = 1; d <= 4; d++) {
                    if (engine.getValue("[Channel" + d + "]", "quantize") > 0) {
                        anyQ = true;
                        break;
                    }
                }
                var targetMaster = anyQ ? 1 : 0;
                if (engine.getValue("[Skin]", "master_quantize") !== targetMaster) {
                    quantizeLock = true;
                    engine.setValue("[Skin]", "master_quantize", targetMaster);
                    quantizeLock = false;
                }
            };
            for (var d = 1; d <= 4; d++) {
                engine.makeConnection("[Channel" + d + "]", "quantize", onDeckQuantizeChange);
            }

            // Modo MIDI Learn en Caliente
            engine.makeConnection("[Skin]", "midi_learn_active", function (val) {
                var isLearn = (val > 0);
                print("[Mixxx] Botón 'MIDI' -> Modo Learn: " + (isLearn ? "¡ACTIVADO!" : "DESACTIVADO"));
            });

            // Migración única de polaridad (0=OFF / 1=ON) para perfiles existentes
            if (engine.getValue("[Lighting]", "polarity_v2_migrated") !== 1) {
                var flipKeys = [
                    "vol_dimmer_enabled",
                    "beat_transient_enabled",
                    "scratch_dvs_enabled",
                    "fx_reactive_enabled",
                    "fx_flash_speed",
                    "fx_tilt_shake"
                ];
                for (var fk = 0; fk < flipKeys.length; fk++) {
                    var oldV = engine.getValue("[Lighting]", flipKeys[fk]);
                    engine.setValue("[Lighting]", flipKeys[fk], (oldV === 0) ? 1 : 0);
                }
                engine.setValue("[Lighting]", "show_master_active", 1);
                engine.setValue("[Lighting]", "polarity_v2_migrated", 1);
                print("[Mixxx-Luces] Migración única de polaridad 0=OFF/1=ON completada.");
            }

            // ============================================================
            // PANEL 1: EQ COLOR (BANDAS REACTIVAS & TRICOLOR)
            // (band_low_active ya quedó enlazado en el sondeo inicial)
            // ============================================================
            engine.makeConnection("[Lighting]", "band_mid_active", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 102, (val > 0) ? 127 : 0);
            });
            engine.makeConnection("[Lighting]", "band_high_active", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 103, (val > 0) ? 127 : 0);
            });

            engine.makeConnection("[Lighting]", "color_low", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 63, Math.round(val));
            });
            engine.makeConnection("[Lighting]", "color_mid", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 64, Math.round(val));
            });
            engine.makeConnection("[Lighting]", "color_high", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 65, Math.round(val));
            });

            engine.makeConnection("[Lighting]", "eq_tricolor_active", function (val) {
                var isEqOn = (val > 0);
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Modo EQ: " + (isEqOn ? "ON (Mixer Físico -> Colores L, M, H)" : "OFF (Audio-Reactivo Canción)"));
                    midi.sendShortMsg(0x90, 104, isEqOn ? 127 : 0);
                    Mixxx_Luces_Bridge.evaluateEqTriBand();
                }
            });

            engine.makeConnection("[Lighting]", "dimmer_eq_dominant", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Dimmer EQ Dominante: " + (val > 0 ? "ON" : "OFF"));
                    midi.sendShortMsg(0x90, 105, (val > 0) ? 127 : 0);
                    Mixxx_Luces_Bridge.evaluateEqTriBand();
                }
            });

            // Enviar estado inicial guardado de Panel 1 al arrancar
            var curLowAct = engine.getValue("[Lighting]", "band_low_active");
            midi.sendShortMsg(0x90, 101, (curLowAct > 0) ? 127 : 0);
            var curMidAct = engine.getValue("[Lighting]", "band_mid_active");
            midi.sendShortMsg(0x90, 102, (curMidAct > 0) ? 127 : 0);
            var curHighAct = engine.getValue("[Lighting]", "band_high_active");
            midi.sendShortMsg(0x90, 103, (curHighAct > 0) ? 127 : 0);

            var curColLow = engine.getValue("[Lighting]", "color_low");
            midi.sendShortMsg(0x90, 63, Math.round((curColLow !== null && curColLow !== undefined) ? curColLow : 0));
            var curColMid = engine.getValue("[Lighting]", "color_mid");
            midi.sendShortMsg(0x90, 64, Math.round((curColMid !== null && curColMid !== undefined) ? curColMid : 0));
            var curColHigh = engine.getValue("[Lighting]", "color_high");
            midi.sendShortMsg(0x90, 65, Math.round((curColHigh !== null && curColHigh !== undefined) ? curColHigh : 0));

            var curTri = engine.getValue("[Lighting]", "eq_tricolor_active");
            midi.sendShortMsg(0x90, 104, (curTri > 0) ? 127 : 0);

            var curDimEq = engine.getValue("[Lighting]", "dimmer_eq_dominant");
            midi.sendShortMsg(0x90, 105, (curDimEq > 0) ? 127 : 0);

            // ============================================================
            // PANEL 2: DIMMER (DINÁMICA, DUCKING & KNOBS MIN/MAX)
            // ============================================================
            engine.makeConnection("[Lighting]", "master_dimmer", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    var midiVal = Math.round(Math.max(0, Math.min(1.0, val)) * 127);
                    midi.sendShortMsg(0xB0, 26, midiVal);
                }
            });
            var curDim = engine.getValue("[Lighting]", "master_dimmer");
            if (curDim === null || curDim === undefined) curDim = 1.0;
            midi.sendShortMsg(0xB0, 26, Math.round(curDim * 127));

            engine.makeConnection("[Lighting]", "pump_depth", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    var midiVal = Math.round(Math.max(0, Math.min(1.0, val)) * 127);
                    midi.sendShortMsg(0xB0, 30, midiVal);
                }
            });
            var curPump = engine.getValue("[Lighting]", "pump_depth");
            if (curPump === null || curPump === undefined) curPump = 0.5;
            midi.sendShortMsg(0xB0, 30, Math.round(curPump * 127));

            engine.makeConnection("[Lighting]", "dimmer_min", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    var midiVal = Math.round(Math.max(0, Math.min(1.0, val)) * 127);
                    midi.sendShortMsg(0xB0, 32, midiVal);
                }
            });
            var curMin = engine.getValue("[Lighting]", "dimmer_min");
            if (curMin === null || curMin === undefined) curMin = 0.25;
            midi.sendShortMsg(0xB0, 32, Math.round(curMin * 127));

            engine.makeConnection("[Lighting]", "dimmer_max", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    var midiVal = Math.round(Math.max(0, Math.min(1.0, val)) * 127);
                    midi.sendShortMsg(0xB0, 33, midiVal);
                }
            });
            var curMax = engine.getValue("[Lighting]", "dimmer_max");
            if (curMax === null || curMax === undefined) curMax = 1.0;
            midi.sendShortMsg(0xB0, 33, Math.round(curMax * 127));

            engine.makeConnection("[Lighting]", "vol_dimmer_enabled", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Vol-Dimmer: " + ((val > 0) ? "ON" : "OFF"));
                    midi.sendShortMsg(0x90, 89, (val > 0) ? 127 : 0);
                    Mixxx_Luces_Bridge.evaluateVolumeFader();
                }
            });
            var curVolDim = engine.getValue("[Lighting]", "vol_dimmer_enabled");
            midi.sendShortMsg(0x90, 89, (curVolDim > 0) ? 127 : 0);

            engine.makeConnection("[Lighting]", "beat_transient_enabled", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Beat Transient: " + ((val > 0) ? "ON" : "OFF"));
                    midi.sendShortMsg(0x90, 107, (val > 0) ? 127 : 0);
                }
            });
            var curBeatTrans = engine.getValue("[Lighting]", "beat_transient_enabled");
            midi.sendShortMsg(0x90, 107, (curBeatTrans > 0) ? 127 : 0);

            engine.makeConnection("[Lighting]", "invert_duck_active", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Invert Duck: " + (val > 0 ? "INVERSO" : "NORMAL"));
                    midi.sendShortMsg(0x90, 106, (val > 0) ? 127 : 0);
                }
            });
            var curInvDuck = engine.getValue("[Lighting]", "invert_duck_active");
            midi.sendShortMsg(0x90, 106, (curInvDuck > 0) ? 127 : 0);

            // ============================================================
            // PANEL 3: BEAT SYNC (COMPÁS, OFFSET & DESTELLOS)
            // ============================================================
            engine.makeConnection("[Lighting]", "sync_offset", function (val) {
                var clamped = Math.max(0, Math.min(1.0, val));
                Mixxx_Luces_Bridge.syncOffsetMs = Math.round((clamped - 0.5) * 400); // -200ms a +200ms
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    var midiVal = Math.round(clamped * 127);
                    midi.sendShortMsg(0xB0, 31, midiVal);
                }
            });
            var curOff = engine.getValue("[Lighting]", "sync_offset");
            if (curOff === null || curOff === undefined) curOff = 0.5;
            Mixxx_Luces_Bridge.syncOffsetMs = Math.round((Math.max(0, Math.min(1.0, curOff)) - 0.5) * 400);
            midi.sendShortMsg(0xB0, 31, Math.round(curOff * 127));

            engine.makeConnection("[Lighting]", "rhythm_source", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Rhythm Source: " + (val > 0 ? "AUDIO TRANSIENTES" : "GRID"));
                    midi.sendShortMsg(0x90, 108, Math.round(val));
                }
            });
            var curRhythm = engine.getValue("[Lighting]", "rhythm_source");
            midi.sendShortMsg(0x90, 108, Math.round((curRhythm !== null && curRhythm !== undefined) ? curRhythm : 0));

            engine.makeConnection("[Lighting]", "beat_divider_prev", function (val) {
                if (val > 0) {
                    var raw = engine.getValue("[Lighting]", "beat_divider");
                    var cur = (raw === null || raw === undefined) ? 5 : Math.round(raw);
                    var prev = (cur - 1 + 11) % 11;
                    engine.setValue("[Lighting]", "beat_divider", prev);
                    engine.setValue("[Lighting]", "beat_divider_prev", 0);
                }
            });

            engine.makeConnection("[Lighting]", "beat_divider_next", function (val) {
                if (val > 0) {
                    var raw = engine.getValue("[Lighting]", "beat_divider");
                    var cur = (raw === null || raw === undefined) ? 5 : Math.round(raw);
                    var next = (cur + 1) % 11;
                    engine.setValue("[Lighting]", "beat_divider", next);
                    engine.setValue("[Lighting]", "beat_divider_next", 0);
                }
            });

            engine.makeConnection("[Lighting]", "beat_divider", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    var rounded = Math.round(val);
                    print("[Mixxx-Luces] Beat Divider cambiado a: " + rounded);
                    midi.sendShortMsg(0x90, 67, rounded);
                }
            });
            var curBeatDiv = engine.getValue("[Lighting]", "beat_divider");
            if (curBeatDiv === null || curBeatDiv === undefined) curBeatDiv = 5;
            midi.sendShortMsg(0x90, 67, Math.round(curBeatDiv));

            engine.makeConnection("[Lighting]", "flash_head_color", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 121, Math.round(val));
            });
            var curFlashColor = engine.getValue("[Lighting]", "flash_head_color");
            midi.sendShortMsg(0x90, 121, Math.round((curFlashColor !== null && curFlashColor !== undefined) ? curFlashColor : 0));

            engine.makeConnection("[Lighting]", "flash_heads_enabled", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 109, (val > 0) ? 127 : 0);
            });
            var curFlashHeads = engine.getValue("[Lighting]", "flash_heads_enabled");
            midi.sendShortMsg(0x90, 109, (curFlashHeads > 0) ? 127 : 0);

            engine.makeConnection("[Lighting]", "flash_laser_red_enabled", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 110, (val > 0) ? 127 : 0);
            });
            var curFlashLaserR = engine.getValue("[Lighting]", "flash_laser_red_enabled");
            midi.sendShortMsg(0x90, 110, (curFlashLaserR > 0) ? 127 : 0);

            engine.makeConnection("[Lighting]", "flash_laser_green_enabled", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 111, (val > 0) ? 127 : 0);
            });
            var curFlashLaserG = engine.getValue("[Lighting]", "flash_laser_green_enabled");
            midi.sendShortMsg(0x90, 111, (curFlashLaserG > 0) ? 127 : 0);

            // ============================================================
            // PANEL 4: TRANSPORT (PAN/TILT PRESETS & SCRATCH DVS)
            // ============================================================
            engine.makeConnection("[Lighting]", "motor_preset", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Motor Preset: " + val);
                    midi.sendShortMsg(0x90, 112, Math.round(val));
                }
            });
            var curMotorPreset = engine.getValue("[Lighting]", "motor_preset");
            if (curMotorPreset === null || curMotorPreset === undefined) {
                curMotorPreset = 2;
                engine.setValue("[Lighting]", "motor_preset", curMotorPreset);
            }
            midi.sendShortMsg(0x90, 112, Math.round(curMotorPreset));

            engine.makeConnection("[Lighting]", "pan_speed", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Pan Speed: " + val);
                    midi.sendShortMsg(0x90, 114, Math.round(val));
                }
            });
            var curPanSpeed = engine.getValue("[Lighting]", "pan_speed");
            if (curPanSpeed === null || curPanSpeed === undefined) {
                curPanSpeed = 2;
                engine.setValue("[Lighting]", "pan_speed", curPanSpeed);
            }
            midi.sendShortMsg(0x90, 114, Math.round(curPanSpeed));

            engine.makeConnection("[Lighting]", "tilt_speed", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Tilt Speed: " + val);
                    midi.sendShortMsg(0x90, 113, Math.round(val));
                }
            });
            var curTiltSpeed = engine.getValue("[Lighting]", "tilt_speed");
            if (curTiltSpeed === null || curTiltSpeed === undefined) {
                curTiltSpeed = 2;
                engine.setValue("[Lighting]", "tilt_speed", curTiltSpeed);
            }
            midi.sendShortMsg(0x90, 113, Math.round(curTiltSpeed));

            engine.makeConnection("[Lighting]", "tilt_mode", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Tilt Mode: " + val);
                    midi.sendShortMsg(0x90, 126, Math.round(val));
                }
            });
            var curTiltMode = engine.getValue("[Lighting]", "tilt_mode");
            midi.sendShortMsg(0x90, 126, Math.round((curTiltMode !== null && curTiltMode !== undefined) ? curTiltMode : 0));

            engine.makeConnection("[Lighting]", "motor_speed_mode", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Modo Velocidad Motor: " + ((val > 0) ? "SEG" : "BPM"));
                    midi.sendShortMsg(0x90, 127, (val > 0) ? 127 : 0);
                }
            });
            var curSpdMode = engine.getValue("[Lighting]", "motor_speed_mode");
            midi.sendShortMsg(0x90, 127, (curSpdMode > 0) ? 127 : 0);

            var bindDirectSelector = function (prefix, count, targetKey) {
                for (var idx = 0; idx < count; idx++) {
                    (function (k) {
                        engine.makeConnection("[Lighting]", prefix + k, function (val) {
                            if (val > 0) {
                                engine.setValue("[Lighting]", targetKey, k);
                                engine.setValue("[Lighting]", prefix + k, 0);
                            }
                        });
                    })(idx);
                }
            };
            bindDirectSelector("motor_preset_", 9, "motor_preset");
            bindDirectSelector("pan_speed_", 6, "pan_speed");
            bindDirectSelector("tilt_speed_", 6, "tilt_speed");
            bindDirectSelector("tilt_mode_", 5, "tilt_mode");

            engine.makeConnection("[Lighting]", "pan_direction", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Pan Direction: " + (val > 0 ? "ATRAS" : "ADELANTE"));
                    midi.sendShortMsg(0x90, 69, Math.round(val));
                }
            });
            var curPanDir = engine.getValue("[Lighting]", "pan_direction");
            midi.sendShortMsg(0x90, 69, Math.round((curPanDir !== null && curPanDir !== undefined) ? curPanDir : 0));

            engine.makeConnection("[Lighting]", "scratch_dvs_enabled", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Scratch DVS: " + ((val > 0) ? "ON" : "OFF"));
                    midi.sendShortMsg(0x90, 91, (val > 0) ? 127 : 0);
                    Mixxx_Luces_Bridge.evaluateScratchStatus();
                }
            });
            var curScratchDvs = engine.getValue("[Lighting]", "scratch_dvs_enabled");
            midi.sendShortMsg(0x90, 91, (curScratchDvs > 0) ? 127 : 0);

            engine.makeConnection("[Lighting]", "scratch_fx_mode", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Scratch FX Mode: " + (val === 0 ? "FULL" : "SOLO TILT"));
                    midi.sendShortMsg(0x90, 123, (val === 0) ? 127 : 0);
                }
            });
            var curScratchFx = engine.getValue("[Lighting]", "scratch_fx_mode");
            if (curScratchFx === null || curScratchFx === undefined) curScratchFx = 0;
            midi.sendShortMsg(0x90, 123, (curScratchFx === 0) ? 127 : 0);

            // ============================================================
            // PANEL 5: FX LIGHT (REACTIVIDAD FX & ESTROBO)
            // ============================================================
            engine.setValue("[Lighting]", "strobe_rate", 0.0);
            midi.sendShortMsg(0x90, 83, 0); // Note 83 OFF
            midi.sendShortMsg(0xB0, 27, 0);  // CC 27 = 0

            engine.makeConnection("[Lighting]", "strobe_rate", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    if (val <= 0.005) {
                        midi.sendShortMsg(0x90, 83, 0);
                        midi.sendShortMsg(0xB0, 27, 0);
                    } else {
                        var midiVal = Math.max(1, Math.round(val * 127));
                        midi.sendShortMsg(0x90, 83, 127);
                        midi.sendShortMsg(0xB0, 27, midiVal);
                    }
                }
            });

            engine.makeConnection("[Lighting]", "fx_reactive_enabled", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] FX Reactivo: " + ((val > 0) ? "ON" : "OFF"));
                    midi.sendShortMsg(0x90, 125, (val > 0) ? 127 : 0);
                    Mixxx_Luces_Bridge.evaluateFxStatus();
                }
            });
            var curFxReact = engine.getValue("[Lighting]", "fx_reactive_enabled");
            midi.sendShortMsg(0x90, 125, (curFxReact > 0) ? 127 : 0);

            engine.makeConnection("[Lighting]", "fx_palette", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 117, Math.round(val));
            });
            var curFxPal = engine.getValue("[Lighting]", "fx_palette");
            midi.sendShortMsg(0x90, 117, Math.round((curFxPal !== null && curFxPal !== undefined) ? curFxPal : 0));

            engine.makeConnection("[Lighting]", "fx_flash_speed", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 115, (val > 0) ? 127 : 0);
            });
            var curFxFlash = engine.getValue("[Lighting]", "fx_flash_speed");
            midi.sendShortMsg(0x90, 115, (curFxFlash > 0) ? 127 : 0);

            engine.makeConnection("[Lighting]", "fx_tilt_shake", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) midi.sendShortMsg(0x90, 116, (val > 0) ? 127 : 0);
            });
            var curFxTilt = engine.getValue("[Lighting]", "fx_tilt_shake");
            midi.sendShortMsg(0x90, 116, (curFxTilt > 0) ? 127 : 0);

            // ============================================================
            // PANEL 6: ESCENAS (SNAPSHOT, GESTIÓN & FADE CIERRE)
            // ============================================================
            engine.makeConnection("[Lighting]", "current_scene", function (val) {
                var cur = Math.round(val);
                print("[Mixxx-Luces] Escena activa cambiada a: " + cur);
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    Mixxx_Luces_Bridge.isApplyingScene = true;
                    try {
                        engine.setValue("[Lighting]", "scene_free_mode", (cur === 70) ? 1 : 0);
                    } finally {
                        Mixxx_Luces_Bridge.isApplyingScene = false;
                    }
                }
                Mixxx_Luces_Bridge.applySceneToRack(cur);
                midi.sendShortMsg(0x90, 87, cur);
            });
            var curScene = Math.round(engine.getValue("[Lighting]", "current_scene") || 0);
            engine.setValue("[Lighting]", "scene_free_mode", (curScene === 70) ? 1 : 0);
            Mixxx_Luces_Bridge.applySceneToRack(curScene);
            midi.sendShortMsg(0x90, 87, curScene);

            engine.makeConnection("[Lighting]", "scene_free_mode", function (val) {
                if (Mixxx_Luces_Bridge.isApplyingScene) return;
                if (val > 0) {
                    engine.setValue("[Lighting]", "show_master_active", 1);
                    engine.setValue("[Skin]", "lighting_sync_enabled", 1);
                    engine.setValue("[Lighting]", "current_scene", 70);
                } else if (Math.round(engine.getValue("[Lighting]", "current_scene") || 0) === 70) {
                    engine.setValue("[Lighting]", "current_scene", 0);
                }
            });

            engine.makeConnection("[Lighting]", "scene_prev", function (val) {
                if (val > 0) {
                    var cur = Math.round(engine.getValue("[Lighting]", "current_scene") || 0);
                    var prev = (cur - 1 + 71) % 71;
                    engine.setValue("[Lighting]", "current_scene", prev);
                    engine.setValue("[Lighting]", "scene_prev", 0);
                }
            });

            engine.makeConnection("[Lighting]", "scene_next", function (val) {
                if (val > 0) {
                    var cur = Math.round(engine.getValue("[Lighting]", "current_scene") || 0);
                    var next = (cur + 1) % 71;
                    engine.setValue("[Lighting]", "current_scene", next);
                    engine.setValue("[Lighting]", "scene_next", 0);
                }
            });

            engine.makeConnection("[Lighting]", "scene_picker", function (val) {
                if (val > 0) {
                    midi.sendShortMsg(0x91, 2, 127);
                    engine.beginTimer(400, function () {
                        engine.setValue("[Lighting]", "scene_picker", 0);
                    }, true);
                }
            });

            engine.makeConnection("[Lighting]", "capture_scene", function (val) {
                if (val > 0) {
                    print("[Mixxx-Luces] ¡CAPTURAR ESCENA solicitado via Rack!");
                    Mixxx_Luces_Bridge.captureCurrentScene();
                    midi.sendShortMsg(0x90, 118, 127);
                    engine.beginTimer(800, function () {
                        engine.setValue("[Lighting]", "capture_scene", 0);
                    }, true);
                }
            });

            engine.makeConnection("[Lighting]", "rename_scene", function (val) {
                if (val > 0) {
                    print("[Mixxx-Luces] ¡RENOMBRAR ESCENA solicitado via Rack!");
                    midi.sendShortMsg(0x90, 124, 127);
                    engine.beginTimer(600, function () {
                        engine.setValue("[Lighting]", "rename_scene", 0);
                    }, true);
                }
            });

            engine.makeConnection("[Lighting]", "new_scene", function (val) {
                if (val > 0) {
                    var nextSlot = 100;
                    for (var k in Mixxx_Luces_Bridge.savedScenes) {
                        if (Mixxx_Luces_Bridge.savedScenes.hasOwnProperty(k)) {
                            var ki = parseInt(k, 10);
                            if (!isNaN(ki) && ki >= 100 && ki <= 119 && ki >= nextSlot) {
                                nextSlot = Math.min(69, ki + 1);
                            }
                        }
                    }
                    var emptySnap = {
                        "name": "NUEVA ESCENA " + (nextSlot + 1),
                        "band_low_active": 0, "band_mid_active": 0, "band_high_active": 0,
                        "color_low": 0, "color_mid": 0, "color_high": 0,
                        "eq_tricolor_active": 0, "dimmer_eq_dominant": 0,
                        "master_dimmer": 1.0, "pump_depth": 0.5, "dimmer_min": 0.0, "dimmer_max": 1.0,
                        "vol_dimmer_enabled": 1, "beat_transient_enabled": 0, "invert_duck_active": 0,
                        "rhythm_source": 0, "beat_divider": 2,
                        "flash_head_color": 0, "flash_heads_enabled": 0,
                        "flash_laser_red_enabled": 0, "flash_laser_green_enabled": 0,
                        "motor_preset": 8, "motor_schema_v2": 1, "motor_speed_mode": 0,
                        "pan_speed": 2, "tilt_speed": 2, "tilt_mode": 0, "pan_direction": 0,
                        "scratch_dvs_enabled": 0, "scratch_fx_mode": 0,
                        "strobe_rate": 0.0, "fx_reactive_enabled": 0, "fx_palette": 0,
                        "fx_flash_speed": 0, "fx_tilt_shake": 0, "fade_close_duration": 0
                    };
                    Mixxx_Luces_Bridge.savedScenes[nextSlot] = emptySnap;
                    Mixxx_Luces_Bridge.savedScenes[String(nextSlot)] = emptySnap;
                    engine.setValue("[Lighting]", "current_scene", nextSlot);
                    print("[Mixxx-Luces] ¡+ NUEVA ESCENA VACÍA #" + (nextSlot + 1) + " creada!");
                    midi.sendShortMsg(0x91, 1, nextSlot);
                    engine.beginTimer(600, function () {
                        engine.setValue("[Lighting]", "new_scene", 0);
                    }, true);
                }
            });

            engine.makeConnection("[Lighting]", "show_master_active", function (val) {
                var isShowOn = (val > 0);
                print("[Mixxx-Luces] Show Master: " + (isShowOn ? "ON" : "OFF (Cierre Cinemático / HotCues y Estrobo activos)"));
                midi.sendShortMsg(0x90, 119, isShowOn ? 127 : 0);
                if (engine.getValue("[Skin]", "lighting_sync_enabled") !== (isShowOn ? 1 : 0)) {
                    engine.setValue("[Skin]", "lighting_sync_enabled", isShowOn ? 1 : 0);
                }
            });
            var curShowMaster = engine.getValue("[Lighting]", "show_master_active");
            midi.sendShortMsg(0x90, 119, (curShowMaster > 0) ? 127 : 0);

            // Modo Control: 0 = AUTO (MÚSICA), 1 = MANUAL (LIBRE) -> CC 36
            engine.makeConnection("[Lighting]", "manual_mode", function (val) {
                var isManual = (val > 0);
                print("[Mixxx-Luces] Modo Control: " + (isManual ? "MANUAL (LIBRE)" : "AUTO (MÚSICA)"));
                midi.sendShortMsg(0xB0, 36, isManual ? 127 : 0);
            });
            var curManual = engine.getValue("[Lighting]", "manual_mode");
            if (curManual === null || curManual === undefined) {
                curManual = 0;
                engine.setValue("[Lighting]", "manual_mode", 0);
            }
            midi.sendShortMsg(0xB0, 36, (curManual > 0) ? 127 : 0);

            // Selector de Color: 0 = COLOR FIJO, 1 = COLOR POR EQ
            engine.makeConnection("[Lighting]", "color_eq_mode", function (val) {
                if (Mixxx_Luces_Bridge.isApplyingScene) return;
                var isEq = (val > 0);
                engine.setValue("[Lighting]", "eq_tricolor_active", isEq ? 1 : 0);
            });
            var curColorEq = engine.getValue("[Lighting]", "eq_tricolor_active");
            engine.setValue("[Lighting]", "color_eq_mode", (curColorEq > 0) ? 1 : 0);

            engine.makeConnection("[Lighting]", "fade_close_duration", function (val) {
                if (!Mixxx_Luces_Bridge.isApplyingScene) {
                    print("[Mixxx-Luces] Fade Cierre Duration: " + val);
                    midi.sendShortMsg(0x90, 120, Math.round(val));
                }
            });
            var initialFade = engine.getValue("[Lighting]", "fade_close_duration");
            midi.sendShortMsg(0x90, 120, Math.round((initialFade !== null && initialFade !== undefined) ? initialFade : 0));

            // Herramientas Globales Mixxx
            engine.makeConnection("[Skin]", "reset_all_played", function (val) {
                if (val > 0) {
                    print("[Mixxx-Luces] Reset All Played Tracks solicitado!");
                    midi.sendShortMsg(0x90, 97, 127);
                }
            });

            engine.makeConnection("[Skin]", "open_smart_crate_dialog", function (val) {
                if (val > 0) {
                    print("[Mixxx-Luces] Open Smart Crate Dialog solicitado!");
                    midi.sendShortMsg(0x90, 98, 127);
                }
            });

            // Auto-Reenfoque de Biblioteca Mixxx por Hardware (Nota 122)
            engine.makeConnection("[Library]", "MoveVertical", function (val) {
                if (val !== 0) {
                    midi.sendShortMsg(0x90, 122, 127);
                    if (engine.getValue("[Library]", "focused_widget") === 0) {
                        engine.setValue("[Library]", "focused_widget", 3);
                    }
                }
            });
            engine.makeConnection("[Library]", "MoveDown", function (val) {
                if (val > 0) {
                    midi.sendShortMsg(0x90, 122, 127);
                    if (engine.getValue("[Library]", "focused_widget") === 0) {
                        engine.setValue("[Library]", "focused_widget", 3);
                    }
                }
            });
            engine.makeConnection("[Library]", "MoveUp", function (val) {
                if (val > 0) {
                    midi.sendShortMsg(0x90, 122, 127);
                    if (engine.getValue("[Library]", "focused_widget") === 0) {
                        engine.setValue("[Library]", "focused_widget", 3);
                    }
                }
            });

            // Serato Waveform View: Auto-hide virtual mixer and FX racks when Waveforms button is toggled ON
            engine.makeConnection("[Skin]", "show_waveforms", function (val) {
                if (val > 0) {
                    engine.setValue("[Skin]", "show_mixer", 0);
                    engine.setValue("[Skin]", "show_effectrack", 0);
                }
            });

            // ============================================================
            // VIDEO ENGINE RACK LITE ([Video],* -> MIDI Canal 2: 0x91 / 0xB1)
            // ============================================================
            var videoToggles = [
                ["projector_active", 1],
                ["blackout", 2],
                ["vol_dimmer", 4],
                ["fullscreen", 7],
                ["slot_0", 40],
                ["slot_1", 41],
                ["slot_2", 42],
                ["slot_3", 43],
                ["slot_4", 44],
                ["slot_5", 45],
                ["slot_6", 46],
                ["slot_7", 47]
            ];
            for (var vt = 0; vt < videoToggles.length; vt++) {
                (function (key, noteNum) {
                    engine.makeConnection("[Video]", key, function (val) {
                        midi.sendShortMsg(0x91, noteNum, (val > 0) ? 127 : 0);
                    });
                    var initV = engine.getValue("[Video]", key);
                    midi.sendShortMsg(0x91, noteNum, (initV > 0) ? 127 : 0);
                })(videoToggles[vt][0], videoToggles[vt][1]);
            }

            engine.makeConnection("[Video]", "transition_mode", function (val) {
                midi.sendShortMsg(0x91, 3, Math.round(val));
            });
            midi.sendShortMsg(0x91, 3, Math.round(engine.getValue("[Video]", "transition_mode") || 0));

            engine.makeConnection("[Video]", "target_monitor", function (val) {
                midi.sendShortMsg(0x91, 8, Math.round(val));
            });
            midi.sendShortMsg(0x91, 8, Math.round(engine.getValue("[Video]", "target_monitor") || 0));

            engine.makeConnection("[Video]", "master_fx_step", function (val) {
                midi.sendShortMsg(0x91, 9, Math.round(val));
            });
            midi.sendShortMsg(0x91, 9, Math.round(engine.getValue("[Video]", "master_fx_step") || 0));

            engine.makeConnection("[Video]", "open_studio", function (val) {
                if (val > 0) {
                    midi.sendShortMsg(0x91, 6, 127);
                    engine.setValue("[Video]", "open_studio", 0);
                }
            });

            // 10 Bancos de Fiesta (theme_0..theme_9 -> Nota 10 con vel 0..9)
            for (var th = 0; th < 10; th++) {
                (function (tIdx) {
                    engine.makeConnection("[Video]", "theme_" + tIdx, function (val) {
                        if (val > 0) {
                            midi.sendShortMsg(0x91, 10, tIdx);
                            engine.setValue("[Video]", "theme_" + tIdx, 0);
                        }
                    });
                })(th);
            }

            // 4 Botones Rápidos Next Capa (BG=87, PAT=89, FG=88, PROPS=90)
            var nextLayers = [
                ["next_bg", 87],
                ["next_fg", 88],
                ["next_pat", 89],
                ["next_props", 90]
            ];
            for (var nl = 0; nl < nextLayers.length; nl++) {
                (function (lKey, noteN) {
                    engine.makeConnection("[Video]", lKey, function (val) {
                        if (val > 0) {
                            midi.sendShortMsg(0x91, noteN, 127);
                            engine.setValue("[Video]", lKey, 0);
                        }
                    });
                })(nextLayers[nl][0], nextLayers[nl][1]);
            }

            // Crossfader, Key Camelot y Filtro DJ opcional hacia Canal 2
            engine.makeConnection("[Master]", "crossfader", function (val) {
                var norm = Math.max(0, Math.min(1, (val + 1.0) * 0.5));
                midi.sendShortMsg(0xB1, 1, Math.round(norm * 127));
            });
            var initXf = engine.getValue("[Master]", "crossfader") || 0;
            midi.sendShortMsg(0xB1, 1, Math.round(Math.max(0, Math.min(1, (initXf + 1.0) * 0.5)) * 127));

            for (var dk = 1; dk <= 2; dk++) {
                (function (dNum) {
                    engine.makeConnection("[Channel" + dNum + "]", "key", function (val) {
                        if (val > 0) {
                            midi.sendShortMsg(0xB1, 3, Math.max(1, Math.min(24, Math.round(val))));
                        }
                    });
                    engine.makeConnection("[QuickEffectRack1_[Channel" + dNum + "]]", "super1", function (val) {
                        var normF = Math.max(0, Math.min(127, Math.round(val * 127)));
                        midi.sendShortMsg(0xB1, 4, normF);
                    });
                })(dk);
            }

            // Alternancia excluyente Beatjump <-> Editor de Grid y sincronización compacto/completo
            engine.makeConnection("[Skin]", "show_beatjump_controls", function (val) {
                var active = val ? 1 : 0;
                engine.setValue("[Skin]", "show_beatjump_controls_compact", active);
                if (active && engine.getValue("[Skin]", "show_beatgrid_controls") > 0) {
                    engine.setValue("[Skin]", "show_beatgrid_controls", 0);
                }
            });
            engine.makeConnection("[Skin]", "show_beatgrid_controls", function (val) {
                if (val > 0 && engine.getValue("[Skin]", "show_beatjump_controls") > 0) {
                    engine.setValue("[Skin]", "show_beatjump_controls", 0);
                }
            });

            // Snapshot inicial
            Mixxx_Luces_Bridge.evaluateVolumeFader();
            Mixxx_Luces_Bridge.evaluateEqTriBand();

            print("[Mixxx-Luces] ¡Todos los controles de la suite audiovisual enlazados exitosamente!");
        } catch (e) {
            print("[Mixxx-Luces Error] Error en tryBindControls: " + e);
        }
    },

    clearSubBeatTimers: function () {
        if (Mixxx_Luces_Bridge.subBeatTimers && Mixxx_Luces_Bridge.subBeatTimers.length > 0) {
            for (var i = 0; i < Mixxx_Luces_Bridge.subBeatTimers.length; i++) {
                try { engine.stopTimer(Mixxx_Luces_Bridge.subBeatTimers[i]); } catch (e) {}
            }
            Mixxx_Luces_Bridge.subBeatTimers = [];
        }
    },

    clearOffsetDelayTimers: function () {
        if (Mixxx_Luces_Bridge.offsetDelayTimers && Mixxx_Luces_Bridge.offsetDelayTimers.length > 0) {
            for (var i = 0; i < Mixxx_Luces_Bridge.offsetDelayTimers.length; i++) {
                try { engine.stopTimer(Mixxx_Luces_Bridge.offsetDelayTimers[i]); } catch (e) {}
            }
            Mixxx_Luces_Bridge.offsetDelayTimers = [];
        }
    },

    fireBeatPulse: function (deck, b) {
        if (!Mixxx_Luces_Bridge.syncEnabled) return;
        Mixxx_Luces_Bridge.clearSubBeatTimers();

        // 1. Beat Divider Metric (0..10)
        var bDivIdx = engine.getValue("[Lighting]", "beat_divider");
        if (bDivIdx === null || bDivIdx === undefined) bDivIdx = 5; // Default 5: 1 BEAT
        var bDivider = Mixxx_Luces_Bridge.beatDividers[bDivIdx] || 1;

        if (bDivider >= 1) {
            var period = Math.round(bDivider);
            if ((b - 1) % period === 0) {
                midi.sendShortMsg(0x90, 60, 127);
            }
        } else {
            // Sub-beats (1/2, 1/4, 1/8, 1/16, 1/32)
            midi.sendShortMsg(0x90, 60, 127);

            var subPulses = Math.round(1 / bDivider);
            var subInterval = Math.max(20, Math.round(Mixxx_Luces_Bridge.beatIntervalMs / subPulses));
            for (var s = 1; s < subPulses; s++) {
                (function (step) {
                    var tid = engine.beginTimer(step * subInterval, function () {
                        if (Mixxx_Luces_Bridge.syncEnabled && engine.getValue(deck, "play") > 0) {
                            midi.sendShortMsg(0x90, 60, 127);
                        }
                    }, true);
                    Mixxx_Luces_Bridge.subBeatTimers.push(tid);
                })(s);
            }
        }
    },

    onBeat: function (deck) {
        if (!Mixxx_Luces_Bridge.syncEnabled) return;

        Mixxx_Luces_Bridge.beatCounter++;
        var b = Mixxx_Luces_Bridge.beatCounter;

        // Intervalo entre beats en ms a partir del BPM exacto del deck o por delta
        var now = new Date().getTime();
        var bpm = engine.getValue(deck, "bpm");
        if (bpm && bpm > 30 && bpm < 250) {
            Mixxx_Luces_Bridge.beatIntervalMs = Math.round(60000.0 / bpm);
        } else if (Mixxx_Luces_Bridge.lastBeatTime > 0) {
            var interval = now - Mixxx_Luces_Bridge.lastBeatTime;
            if (interval > 150 && interval < 2000) {
                Mixxx_Luces_Bridge.beatIntervalMs = interval;
            }
        }
        Mixxx_Luces_Bridge.lastBeatTime = now;

        var offset = Mixxx_Luces_Bridge.syncOffsetMs;
        if (offset < -5) {
            // Retraso real (-200ms a -5ms)
            var delayNeg = Math.min(250, Math.abs(offset));
            var tid = engine.beginTimer(delayNeg, function () {
                if (Mixxx_Luces_Bridge.syncEnabled && engine.getValue(deck, "play") > 0) {
                    Mixxx_Luces_Bridge.fireBeatPulse(deck, b);
                }
            }, true);
            if (Mixxx_Luces_Bridge.offsetDelayTimers.length > 8) {
                Mixxx_Luces_Bridge.clearOffsetDelayTimers();
            }
            Mixxx_Luces_Bridge.offsetDelayTimers.push(tid);
        } else if (offset <= 5) {
            // Disparo instantáneo síncrono (centro 0ms)
            Mixxx_Luces_Bridge.fireBeatPulse(deck, b);
        } else {
            // Modo Lookahead Predictivo (+5ms a +200ms)
            if (b === 1) {
                Mixxx_Luces_Bridge.fireBeatPulse(deck, b);
            }
            if (Mixxx_Luces_Bridge.lookaheadTimerId) {
                engine.stopTimer(Mixxx_Luces_Bridge.lookaheadTimerId);
                Mixxx_Luces_Bridge.lookaheadTimerId = 0;
            }
            var delay = Math.max(10, Math.round(Mixxx_Luces_Bridge.beatIntervalMs - offset));
            var nextBeat = b + 1;
            Mixxx_Luces_Bridge.lookaheadTimerId = engine.beginTimer(delay, function () {
                Mixxx_Luces_Bridge.lookaheadTimerId = 0;
                if (Mixxx_Luces_Bridge.syncEnabled && engine.getValue(deck, "play") > 0) {
                    Mixxx_Luces_Bridge.fireBeatPulse(deck, nextBeat);
                }
            }, true);
        }
    },

    evaluateScratchStatus: function () {
        if (!Mixxx_Luces_Bridge.syncEnabled) return;
        var scratchOn = (engine.getValue("[Lighting]", "scratch_dvs_enabled") > 0);
        if (!scratchOn) {
            for (var i = 1; i <= 4; i++) Mixxx_Luces_Bridge.deckScratchState[i] = false;
            if (Mixxx_Luces_Bridge.scratchLeftActive) {
                Mixxx_Luces_Bridge.scratchLeftActive = false;
                midi.sendShortMsg(0x80, 94, 0);
            }
            if (Mixxx_Luces_Bridge.scratchRightActive) {
                Mixxx_Luces_Bridge.scratchRightActive = false;
                midi.sendShortMsg(0x80, 95, 0);
            }
            return;
        }

        // Plato Izquierdo: Decks 1 & 3
        var leftActive = (Mixxx_Luces_Bridge.deckScratchState[1] || Mixxx_Luces_Bridge.deckScratchState[3]);
        if (leftActive !== Mixxx_Luces_Bridge.scratchLeftActive) {
            Mixxx_Luces_Bridge.scratchLeftActive = leftActive;
            midi.sendShortMsg(leftActive ? 0x90 : 0x80, 94, leftActive ? 127 : 0);
            if (leftActive) {
                if (Mixxx_Luces_Bridge.lookaheadTimerId) {
                    engine.stopTimer(Mixxx_Luces_Bridge.lookaheadTimerId);
                    Mixxx_Luces_Bridge.lookaheadTimerId = 0;
                }
            }
        }

        // Plato Derecho: Decks 2 & 4
        var rightActive = (Mixxx_Luces_Bridge.deckScratchState[2] || Mixxx_Luces_Bridge.deckScratchState[4]);
        if (rightActive !== Mixxx_Luces_Bridge.scratchRightActive) {
            Mixxx_Luces_Bridge.scratchRightActive = rightActive;
            midi.sendShortMsg(rightActive ? 0x90 : 0x80, 95, rightActive ? 127 : 0);
            if (rightActive) {
                if (Mixxx_Luces_Bridge.lookaheadTimerId) {
                    engine.stopTimer(Mixxx_Luces_Bridge.lookaheadTimerId);
                    Mixxx_Luces_Bridge.lookaheadTimerId = 0;
                }
            }
        }
    },

    evaluateVolumeFader: function () {
        if (!Mixxx_Luces_Bridge.syncEnabled) return;

        var isVolDimOn = (engine.getValue("[Lighting]", "vol_dimmer_enabled") > 0);
        var dom = Mixxx_Luces_Bridge.getDominantPlayingDeck();

        if (!isVolDimOn) {
            midi.sendShortMsg(0xB0, 25, dom.deck ? 127 : 0);
            return;
        }

        var activeVol = dom.deck ? Math.max(0.0, dom.volume) : 0.0;
        Mixxx_Luces_Bridge.lastActiveVolume = activeVol;
        var midiVal = Math.round(activeVol * 127);
        midiVal = Math.max(0, Math.min(127, midiVal));
        midi.sendShortMsg(0xB0, 25, midiVal);
    },

    evaluateEqTriBand: function () {
        if (!Mixxx_Luces_Bridge.syncEnabled) return;

        var dom = Mixxx_Luces_Bridge.getDominantPlayingDeck();
        var activeDeck = dom.deck;

        // Si ningún deck está reproduciendo, energía de EQ a 0
        if (!activeDeck) {
            Mixxx_Luces_Bridge.lastActiveDeckVu = 0;
            Mixxx_Luces_Bridge.lastAudioDominantDeck = null;
            if (Mixxx_Luces_Bridge.lastEqMidi.low !== 0 || Mixxx_Luces_Bridge.lastEqMidi.mid !== 0 || Mixxx_Luces_Bridge.lastEqMidi.high !== 0) {
                Mixxx_Luces_Bridge.lastEqMidi = { low: 0, mid: 0, high: 0 };
                midi.sendShortMsg(0xB0, 24, 0);
                midi.sendShortMsg(0xB0, 34, 0);
                midi.sendShortMsg(0xB0, 35, 0);
            }
            return;
        }

        var vu = engine.getValue(activeDeck, "VuMeter");
        if (vu === undefined || vu === null) vu = 1.0;

        // Detector real de transientes de audio cuando RITMO: AUDIO está activo
        var rSource = engine.getValue("[Lighting]", "rhythm_source");
        if (rSource !== null && rSource !== undefined && rSource > 0) {
            if (Mixxx_Luces_Bridge.lastAudioDominantDeck !== activeDeck) {
                Mixxx_Luces_Bridge.lastAudioDominantDeck = activeDeck;
                Mixxx_Luces_Bridge.lastActiveDeckVu = vu;
            } else {
                var deltaVu = vu - Mixxx_Luces_Bridge.lastActiveDeckVu;
                var nowTs = new Date().getTime();
                if (deltaVu > 0.14 && vu > 0.32 && (nowTs - Mixxx_Luces_Bridge.lastAudioBeatTs >= 180)) {
                    Mixxx_Luces_Bridge.lastAudioBeatTs = nowTs;
                    Mixxx_Luces_Bridge.onBeat(activeDeck);
                }
                Mixxx_Luces_Bridge.lastActiveDeckVu = vu;
            }
        } else {
            Mixxx_Luces_Bridge.lastActiveDeckVu = vu;
        }

        var low = engine.getValue(activeDeck, "filterLow");
        var mid = engine.getValue(activeDeck, "filterMid");
        var high = engine.getValue(activeDeck, "filterHigh");
        if (low === undefined || low === null) low = 1.0;
        if (mid === undefined || mid === null) mid = 1.0;
        if (high === undefined || high === null) high = 1.0;

        if (engine.getValue(activeDeck, "filterLowKill") > 0) low = 0.0;
        if (engine.getValue(activeDeck, "filterMidKill") > 0) mid = 0.0;
        if (engine.getValue(activeDeck, "filterHighKill") > 0) high = 0.0;

        // Modulación por QuickEffect Filter si está habilitado
        var fVal = engine.getValue(activeDeck, "quickeffect_super1");
        if (fVal !== null && fVal !== undefined) {
            if (fVal < 0.48) {
                var factor = fVal / 0.5;
                high *= factor;
                mid *= (0.3 + (factor * 0.7));
            } else if (fVal > 0.52) {
                var factor = (1.0 - fVal) / 0.5;
                low *= factor;
            }
        }

        // Regla: Si la EQ está totalmente abajo -> Blackout total
        if (low < 0.08 && mid < 0.08 && high < 0.08) {
            Mixxx_Luces_Bridge.lastEqMidi = { low: 0, mid: 0, high: 0 };
            midi.sendShortMsg(0xB0, 24, 0);
            midi.sendShortMsg(0xB0, 34, 0);
            midi.sendShortMsg(0xB0, 35, 0);
            return;
        }

        var isEqMixerMode = (engine.getValue("[Lighting]", "eq_tricolor_active") > 0);

        var lowScaled = Math.min(1.0, low);
        var midScaled = Math.min(1.0, mid);
        var highScaled = Math.min(1.0, high);

        var lowEnergy, midEnergy, highEnergy;

        if (isEqMixerMode) {
            // MODO MIXER FÍSICO PURO: Los knobs del mixer gobiernan directamente (0..1)
            lowEnergy = lowScaled;
            midEnergy = midScaled;
            highEnergy = highScaled;
        } else {
            // MODO CANCIÓN AUDIO-REACTIVO: Frecuencias de la onda sonora * Knobs
            var isLowOn = (engine.getValue("[Lighting]", "band_low_active") > 0);
            var isMidOn = (engine.getValue("[Lighting]", "band_mid_active") > 0);
            var isHighOn = (engine.getValue("[Lighting]", "band_high_active") > 0);

            lowEnergy = isLowOn ? Math.max(0.0, Math.min(1.0, (0.30 * lowScaled) + (0.70 * vu * lowScaled))) : 0.0;
            midEnergy = isMidOn ? Math.max(0.0, Math.min(1.0, (0.30 * midScaled) + (0.70 * vu * midScaled))) : 0.0;
            highEnergy = isHighOn ? Math.max(0.0, Math.min(1.0, (0.30 * highScaled) + (0.70 * vu * highScaled))) : 0.0;
        }

        var midiLow = Math.round(lowEnergy * 127);
        var midiMid = Math.round(midEnergy * 127);
        var midiHigh = Math.round(highEnergy * 127);

        // Delta coalescing: enviar solo si hay cambio significativo (>= 2) o apagado (0)
        if (Math.abs(midiLow - Mixxx_Luces_Bridge.lastEqMidi.low) >= 2 || (midiLow === 0 && Mixxx_Luces_Bridge.lastEqMidi.low !== 0)) {
            Mixxx_Luces_Bridge.lastEqMidi.low = midiLow;
            midi.sendShortMsg(0xB0, 24, midiLow);
        }
        if (Math.abs(midiMid - Mixxx_Luces_Bridge.lastEqMidi.mid) >= 2 || (midiMid === 0 && Mixxx_Luces_Bridge.lastEqMidi.mid !== 0)) {
            Mixxx_Luces_Bridge.lastEqMidi.mid = midiMid;
            midi.sendShortMsg(0xB0, 34, midiMid);
        }
        if (Math.abs(midiHigh - Mixxx_Luces_Bridge.lastEqMidi.high) >= 2 || (midiHigh === 0 && Mixxx_Luces_Bridge.lastEqMidi.high !== 0)) {
            Mixxx_Luces_Bridge.lastEqMidi.high = midiHigh;
            midi.sendShortMsg(0xB0, 35, midiHigh);
        }
    },

    evaluateFxStatus: function () {
        if (!Mixxx_Luces_Bridge.syncEnabled) return;
        var fxOn = (engine.getValue("[Lighting]", "fx_reactive_enabled") > 0);
        if (!fxOn) {
            midi.sendShortMsg(0x90, 92, 0);
            return;
        }

        var anyFxActive = false;
        for (var u = 1; u <= 4; u++) {
            var grp = "[EffectRack1_EffectUnit" + u + "]";
            if (engine.getValue(grp, "enabled") > 0) {
                anyFxActive = true;
                break;
            }
        }
        midi.sendShortMsg(0x90, 92, anyFxActive ? 127 : 0);
    },

    applyPreset: function (val) {
        var showMaster = engine.getValue("[Lighting]", "show_master_active");
        if (showMaster === 0) {
            print("[Mixxx-Luces] Show Master OFF. Preset #" + val + " no aplicado.");
            return;
        }
        print("[Mixxx-Luces] Aplicando Macro-Escena #" + val);
        midi.sendShortMsg(0x90, 87, Math.round(val));
    },

    getMidiColorIndex: function (colorInt) {
        if (!colorInt || colorInt <= 0) return 4; // Default Blanco
        var r = (colorInt >> 16) & 0xFF;
        var g = (colorInt >> 8) & 0xFF;
        var b = colorInt & 0xFF;

        if (r > 190 && g > 190 && b > 190 && Math.abs(r - g) < 35 && Math.abs(g - b) < 35) {
            return 4; // Blanco (CH 10)
        }
        if (Math.abs(r - g) < 25 && Math.abs(g - b) < 25 && Math.abs(r - b) < 25) {
            return 5; // Platino (CH 11)
        }
        if (g > 140 && r > 120 && b < 100) return 2; // Amarillo -> Verde (CH 8)
        if (g >= 120 && g > r && g > b) return 2;    // Verde (CH 8)
        if (r > 160 && g >= 50 && g <= 165 && b < 100) return 1; // Naranja -> Rojo (CH 7)
        if (r > 130 && b > 90 && g < 120) return 1;  // Fucsia -> Rojo (CH 7)
        if (r >= 120 && r > g && r > b) return 1;    // Rojo (CH 7)
        if (b > 100 && r > 60 && g < 100) return 3;  // Morado -> Azul (CH 9)
        if (b > 100 && g > 100 && r < 125) return 3; // Cyan -> Azul (CH 9)
        if (b >= 110 && b > r && b > g) return 3;    // Azul (CH 9)

        if (r >= g && r >= b) return 1;
        if (g >= r && g >= b) return 2;
        return 3;
    },

    onMidiLearnPopupCmd: function (channel, control, value, status, group) {
        if (typeof UniversalMidiLearn !== "undefined" && typeof UniversalMidiLearn.onPopupAction === "function") {
            UniversalMidiLearn.onPopupAction(control, value);
        }
    },

    onScenePickerCmd: function (channel, control, value, status, group) {
        try {
            var idx = Math.max(0, Math.min(127, Math.round(value)));
            engine.setValue("[Lighting]", "current_scene", idx);
        } catch (e) {}
    },

    shutdown: function () {
        if (Mixxx_Luces_Bridge.bindTimerId) {
            engine.stopTimer(Mixxx_Luces_Bridge.bindTimerId);
            Mixxx_Luces_Bridge.bindTimerId = 0;
        }
        if (Mixxx_Luces_Bridge.lookaheadTimerId) {
            engine.stopTimer(Mixxx_Luces_Bridge.lookaheadTimerId);
            Mixxx_Luces_Bridge.lookaheadTimerId = 0;
        }
        Mixxx_Luces_Bridge.clearSubBeatTimers();
        Mixxx_Luces_Bridge.clearOffsetDelayTimers();
        midi.sendShortMsg(0x90, 82, 127); // Blackout
    }
};
