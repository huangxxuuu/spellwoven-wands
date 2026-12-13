return {
    title = "萤虫伴飞", head_length = 1, head_frames = 6, core = "lantern_glow",
    hover_frames = 30, impact_life = .2, impact_fade = .49,
    join = {symbol="glow_tail_a", body={"attack_1", "lantern_glow"}},
    wisp = {
        period = .60, life = .34, width = .42,
        style = { order=-2, light=1, extra=true, reserve=3},
    },
    motes = {
        period = .58, life = .41,
        style = { order=-1, light=1, extra=true, reserve=3},
    },
    tail = {
        -- 4.32 world units at speed 16. The attached root joins the broad
        -- stroke to the lamp, then each stroke thins to the second drawing.
        name = "柠黄绿萤光带", cols = 2, lifetime = .27,
        spacing = .24, rate = 54,
        curve = {
            {0, 1.02, .74, .90}, {.23, 1, .68, .77},
            {.51, .97, .47, .49}, {.66, .94, .44, .73},
            {.83, .91, .29, .77}, {1, .86, 0, .66},
        },
    },
    dust = {
        name = "上浮萤尘与微星", cols = 4, lifetime = .355,
        spacing = .80, rate = 18, drag = .032,
        curve = {
            {0, .18, .65}, {.17, .24, .93}, {.53, .22, .82},
            {.79, .19, .53}, {1, .14, 0},
        },
    },
}
