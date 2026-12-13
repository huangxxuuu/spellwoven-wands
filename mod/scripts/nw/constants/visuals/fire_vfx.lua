return {
    title = "火焰弹", head_length = 1.30, head_scale = .511, head_frames = 6, core = "core_glow",
    impact_fade = .52,
    -- Speed 12 gives about two head lengths of contracting fire, with
    -- drifting cinders and faint curls visible for up to another .20 s.
    tail = {
        name = "脱体火泡", cols = 2, lifetime = .22,
        spacing = .33, rate = 42, drag = .06,
        curve = {
            {0, .94, .98}, {.23, .82, .94}, {.56, .55, .73},
            {.80, .34, .39}, {1, .15, 0},
        },
    },
    dust = {
        name = "热浮火星与炭屑", cols = 4, lifetime = .40,
        spacing = .32, rate = 50, drag = .16,
        curve = {
            {0, .265, .98}, {.26, .25, 1}, {.61, .215, .94},
            {.84, .174, .61}, {1, .125, 0},
        },
    },
    -- Dense soot and loose wisps share the four smoke cells, but have
    -- independent size and opacity envelopes on the native emitter.
    extra = {
        {
            name = "热浮黑烟与散烟", texture = "fx/smoke.tex", cols = 4, tile_pixels = 64,
            spacing = .49, rate = 29, lifetime = .43, drag = .035,
            curve = {
                {0, .24, 0, 1, {.10,.075,.065}}, {.13, .39, .18, 1, {.10,.08,.07}},
                {.30, .57, .70, 1, {.115,.10,.10}}, {.57, .75, .49, 1, {.15,.14,.14}},
                {.81, .91, .20, 1, {.20,.19,.19}}, {1, 1.03, 0, 1, {.25,.24,.24}},
            },
        },
        {
            name = "边缘散烟", texture = "fx/smoke.tex", cols = 4, tile_pixels = 64,
            spacing = .68, rate = 21, lifetime = .39, drag = .045,
            curve = {
                {0, .12, 0, 1, {.12,.10,.09}}, {.23, .29, .43, 1.16, {.14,.12,.11}},
                {.57, .48, .29, 1.18, {.18,.17,.16}}, {1, .73, 0, 1.1, {.26,.25,.24}},
            },
        },
    },
}
