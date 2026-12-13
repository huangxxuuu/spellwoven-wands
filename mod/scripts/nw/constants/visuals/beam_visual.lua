return {
    frame=1/30,
    bank="nw_end_beam",
    material_slices=4,
    material_frames=16,
    subdivisions=16,
    native_length=2,
    native_width=64/150,
    beam_width_scale=2,
    star_scale=3,
    head_bank="nw_end_beam_head",
    head_width=64/150,
    head_period=12/30,
    head_rate=1,
    directions=128,
    head_connector_length=2.5,
    start_taper_radius=12,
    connector_native_length=80/150,
    connector_reserve=.003,
    join_eps=.0015,
    join_overlap=.003,
    -- The furthest painted point is on the asymmetric trailing side.
    head_sort_pixels=144,
    head_pixels=64,
    animation_fps=30,
    head_offset=5,
    beam_offset=3,
    connector_offset=4,
    overlap_fraction=.04,
    join_length_limit=.45,
    camera_pitch=35,
    burst={
        -- Each ring clip is registered to one world unit at its painted
        -- circular line. These are times only; the radius comes from combat.
        contract=1/30,expand=4/30,release=6/30,life=15/30,
        peak_end=8/30,shard_start=1/30,shard_end=14/30,
        -- Azimuth, reach, size, lift, early fade (all distances in radii).
        shards={
            {2.49,1.06,.38,.25,.04}, {1.20,.88,.19,.39,.09},
            {0,1.12,.29,.18,.06}, {5.43,.90,.17,.18,.10},
            {4.06,1.16,.35,.28,0},
        },
    },
}
