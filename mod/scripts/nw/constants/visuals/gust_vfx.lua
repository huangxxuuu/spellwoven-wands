local detail_scale = .70

return {
    title = "风压弹", head_length = 1.28, head_frames = 8, head_scale = .62,
    detail_scale = detail_scale,
    impact_fade = .36,
    tail = {
        name = "速度风丝", cols = 2, lifetime = .115,
        spacing = .24, rate = 100, drag = .035,
        -- The broad brush only occupies 40 of the 128 rows of its tile.
        -- Start under the sheath with a 0.74-unit fan before scaling, then narrow the wake
        -- without increasing its lifetime or brightening the overlapping ink.
        curve = {
            {0, 1.46, .70, 1.62}, {.26, 1.54, .62, 1.40},
            {.60, 1.69, .42, .86}, {.83, 1.8, .19, .52}, {1, 1.89, 0, .30},
        },
    },
    dust = {
        name = "枯草与细枝", cols = 2, lifetime = .225,
        spacing = .79, rate = 38, drag = .035,
        curve = {
            {0, .185, .98}, {.38, .207, .96},
            {.68, .193, .81}, {1, .173, 0},
        },
    },
    details = {
        {name = "贴地掠痕", ground = true, rate = 12, spacing = 1.97*detail_scale},
        {name = "鹿鸭绒羽", rate = 10, spacing = 2.27*detail_scale},
        {name = "消散卷丝", rate = 11, spacing = 2.04*detail_scale},
    },
}
