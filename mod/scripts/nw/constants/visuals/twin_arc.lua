-- Pure static visual parameters for Twin Arc, reusing the approved nw_chain_arc
-- violet-white hand-drawn lightning bank and additive nw_chain_glow bloom.
local Arc=require("nw/constants/modifiers").effects.twin_arc
return {
    bank="nw_chain_arc", directions=256, pixels_per_unit=150, chord_pixels=345,
    section=345/150, frame=1/30, camera_pitch=35, ruler=2,
    bridge_mode=-1, hit_mode=-2,
    -- Pulse accents repeat while the main chord remains visible.
    bridge_period=Arc.interval, bridge_flash=.135, bridge_fade=.038, bridge_min_alpha=.75,
    echo_start=.05, echo_life=.17, echo_fade=.13,
    bridge_spark_life=.14, bridge_filament_life=.15,
    bridge_brightness=.98, bridge_scale=.86, sub_arc_scale=.74,
    max_track_distance=Arc.break_distance,
    -- Target hit feedback: wrapping shock net, soft glow and needle sparks only.
    hit_contact=.19, hit_contact_fade=.068,
    hit_flare_life=.133, hit_flare_fade=.114, hit_flare_scale=.58,
    hit_sparks_life=.165, hit_filament_life=.18, hit_fleck_life=.21,
    hit_net_scale=.80, hit_brightness=1,
    max_life=.24,
    tint={
        bolt={.89,.78,1}, sub={.80,.64,1}, echo={.70,.49,1},
    },
    autumn_tint={
        bolt={.73,.53,1}, sub={.64,.44,1}, echo={.48,.27,1},
    },
    echo_blue=.16,
    order={arc=4, sub=3, echo=2, shock=6, sparks=7, filament=5, fleck=5},
    reserve={echo=2, sub=4, sparks=4, filament=6, fleck=8},
}
