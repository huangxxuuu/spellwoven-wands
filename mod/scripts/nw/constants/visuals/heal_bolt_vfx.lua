return {
    title = "愈合弹", head_length = 1.28, head_frames = 10,
    impact_fade = .58, ring_depth = 282/94, -- Ink aspect before OnGround projection.
    tail = {
        name = "淡粉柔雾", cols = 1, lifetime = .192, spacing = .30,
        rate = 88, drag = .03,
        curve = {
            {0,   1.46, .18, .39, {1, .67, 1}},
            {.16, 1.55, .21, .46, {1, .67, 1}},
            {.45, 1.64, .14, .51, {1, .71, 1}},
            {.76, 1.72, .05, .36, {.97, .74, 1}},
            {1,   1.79, 0,   .25, {.97, .74, 1}},
        },
    },
    dust = {
        name = "升腾露珠与鳞粉", cols = 2, lifetime = .405, spacing = .72,
        rate = 32, drag = .008,
        curve = {
            {0, .45, .64}, {.17, .63, .96}, {.49, .61, .81},
            {.77, .53, .39}, {1, .42, 0},
        },
    },
    details = {
        {name = "米白蝶鳞", rate = 8, spacing = 2.25},
    },
}
