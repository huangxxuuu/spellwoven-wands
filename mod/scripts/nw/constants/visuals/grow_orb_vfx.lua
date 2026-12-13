return {
    title = "蓄势光球", head_length = 1.31, head_frames = 15, core = "seed",
    impact_fade = .61, impact_width = {.62, .79, 1},
    -- Undo the impact ring's foreshortening before OnGround projects it.
    ring_depth = 346/132,
    -- At 11 units/s, leave about three units of gold. Closer spacing brings
    -- out the brighter central stroke as the wider UV tiles become available.
    tail = {
        name = "暖金柔丝", cols = 4, lifetime = .30, spacing = {.27, .23, .19},
        rate = 68, drag = 0,
        curve = {{0, 1.32, .59}, {.21, 1.29, .70}, {.54, 1.16, .49, .90},
            {.83, .98, .23, .74}, {1, .84, 0, .62}},
    },
    dust = {
        name = "暖金花粉", cols = 1, lifetime = .53, spacing = {1.22, .80, .51},
        rate = 27, drag = .045,
        curve = {{0, .24, .68}, {.18, .33, .98}, {.54, .30, .81}, {.81, .25, .44}, {1, .20, 0}},
    },
    details = {
        {name = "飘落荚片", spacing = {2.93, 2.12, 1.74}, rate = 7},
    },
}
