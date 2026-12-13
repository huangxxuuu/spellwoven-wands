return {
    title = "冰霜弹", head_length = 1.20, head_scale = .532, head_frames = 8,
    pierce = true, impact_fade = .41,
    tail = {
        name = "下沉霜雾", cols = 4, lifetime = .34,
        spacing = .46, rate = 90,
        -- Keep a pale leading edge. Counter the warm tint of lit particles
        -- in the dense patches, then let the thinning wisps lose that tint.
        curve = {
            {0,   1.53, .68, .82, {.76, .91, 1}},
            {.12, 1.55, .64, .81, {.43, .65, 1}},
            {.30, 1.58, .52, .77, {.46, .69, 1}},
            {.47, 1.62, .37, .72, {.59, .79, 1}},
            {.74, 1.69, .15, .58, {.79, .91, 1}},
            {1,   1.74,   0, .42, {.91, .96, 1}},
        },
    },
    dust = {
        name = "菱形冰晶与霜花", cols = 4, lifetime = .42,
        spacing = .78, rate = 35,
        -- The dark rim needs several screen pixels to survive the rotation.
        -- The small white mote drawings occupy only a third of their UV tile.
        curve = {
            {0,   .265, .86, 1.12, {.89, .96, 1}},
            {.17,  .32,   1, 1.12, {.77, .91, 1}},
            {.54,  .28, .86, 1.10, {.82, .93, 1}},
            {.81,  .21, .43, 1.06, {.92, .97, 1}},
            {1,   .145,   0},
        },
    },
}
