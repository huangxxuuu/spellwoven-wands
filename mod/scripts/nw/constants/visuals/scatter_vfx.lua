return {
    title = "散弹", head_length = .84, head_scale = .447, head_frames = 9, core = "tip_glint",
    impact_life = .15, impact_fade = .53,
    join = {symbol="tail_root", hidden=false, body={"head_a","head_b","head_c","tip_glint"}},
    tail = {
        name = "焦棕墨痕", cols = 4, lifetime = .105, max_lifetime = .110,
        world_units = true, sort_offset = -4, spacing = .095, rate = 210,
        curve = {
            {0, .42, .92, 1.15}, {.18, .44, .98, 1.05},
            {.50, .38, .92, .72}, {.80, .30, .65, .42}, {1, .22, 0, .22},
        },
    },
    extra = {
        {
            name = "暖金亮芯", texture = "fx/nw_scatter_core.tex", cols = 4,
            world_units = true, sort_offset = -3,
            spacing = .088, rate = 220, lifetime = .064, max_lifetime = .066,
            curve = {
                {0, .34, 1, 1.05}, {.20, .36, 1, .92},
                {.55, .28, .85, .58}, {.85, .20, .35, .32}, {1, .14, 0, .18},
            },
        },
        {
            name = "边缘墨丝", texture = "fx/nw_scatter_wisp.tex", cols = 4,
            world_units = true, sort_offset = -4,
            spacing = .42, rate = 48, lifetime = .085,
            curve = {
                {0, .36, .65}, {.32, .40, .82, .90}, {.72, .31, .50, .65}, {1, .20, 0, .35},
            },
        },
    },
    dust = {
        name = "燧石碎砾与金屑", cols = 4, lifetime = .135,
        world_units = true, sort_offset = -1,
        spacing = .89, rate = 24, drag = .06,
        curve = {
            {0, .103, .84}, {.26, .125, 1}, {.62, .103, .85}, {1, .060, 0},
        },
    },
}
