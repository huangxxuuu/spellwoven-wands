return {
    title = "蜂群突袭", head_length = .98, head_frames = 3, hover_frames = 2,
    head_bank = "nw_bee_dive", head_build = "bee_build",
    impact_life = .15, impact_fade = .48,
    hover = {
        wing = { order=-1, light=.85, extra=true, reserve=3},
        pollen = { order=-2, light=1, extra=true, reserve=4},
        pollen_period = .92, pollen_life = .16,
    },
    tail = {
        -- At speed 16 the three or four live marks span about two bee lengths.
        name = "金白破风丝", cols = 2, lifetime = .114, spacing = .28, rate = 30,
        curve = {
            {0, 1.05, .75, .63}, {.29, 1.03, .89, .67},
            {.57, .97, .81, .85}, {.81, .86, .49, .77}, {1, .71, 0, .65},
        },
    },
    dust = {
        name = "花粉与风屑", cols = 4, lifetime = .17, spacing = 1.12, rate = 15, drag = .055,
        curve = {
            {0, .24, .72}, {.16, .26, 1}, {.57, .22, .83}, {1, .14, 0},
        },
    },
}
