return {
    title = "蘑菇孢球", head_length = 1.28, head_frames = 18, core = "spore_core",
    impact_fade = .58, rupture = {.72, .86, 1.04},
    ring_depth = 315/139, -- Ink aspect before OnGround projection.
    -- At 3 units/s, most of the visible wake lies within two mushroom widths.
    tail = {
        name = "滞留孢雾", cols = 2, lifetime = .92, spacing = {.31, .27, .23},
        rate = 22, drag = .62,
        curve = {{0, .43, .32}, {.17, .62, .59}, {.49, .80, .37},
            {.79, .96, .15}, {1, 1.04, 0}},
    },
    dust = {
        name = "上浮孢子", cols = 1, lifetime = 1.15, spacing = {.61, .48, .39},
        rate = 12, drag = .012,
        curve = {{0, .16, .42}, {.16, .23, .97}, {.51, .22, .85},
            {.81, .19, .46}, {1, .17, 0}},
    },
    details = {
        {name = "碎菌褶与小孢芽", spacing = {0, 1.64, 1.08}, rate = 4},
    },
}
