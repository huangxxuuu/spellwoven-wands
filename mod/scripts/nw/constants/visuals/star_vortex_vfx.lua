return {
    title = "旋流四星", head_length = .83, head_frames = 24, core = "core_glow",
    impact_life = .18, impact_fade = .45,
    tail = {
        -- 11 * .21 / .83 = 2.78 head widths at the card's nominal speed.
        -- Keep the same lifetime through the fast and slow arcs of the spiral.
        name = "紫银缎带", cols = 2, lifetime = .21,
        spacing = .22, rate = 38,
        curve = {
            {0, .86, .86, 1.04}, {.23, .85, .79, .98},
            {.53, .83, .62, .74, {.97, .88, 1}},
            {.80, .78, .36, .48, {.88, .74, 1}},
            {1, .74, 0, .25, {.88, .74, 1}},
        },
    },
    dust = {
        name = "微星与弧屑", cols = 4, lifetime = .255,
        spacing = .95, rate = 13, drag = .045,
        curve = {
            {0, .19, .80}, {.24, .25, .98}, {.62, .23, .83}, {1, .13, 0},
        },
    },
    details = {
        {name = "脱体旋弧", spacing = 2.65, rate = 5},
    },
}
