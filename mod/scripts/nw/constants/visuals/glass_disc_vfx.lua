-- Widths are world units before the replicated size multiplier. The original
-- 1.28-wide stroke had 289 px of visible ink inside the new 320 px square.
local RING = 1.28 * 320 / 289
local ADD = "shaders/vfx_particle_add.ksh"
local function edge(width, alpha)
    return {
        name = "双缘气刃", texture = "fx/pixel.tex", tile_pixels = 16, shader = ADD,
        spacing = .08, rate = 1200, lifetime = .21, age_steps = 18, sort_offset = -2,
        curve = {
            {0, width, alpha, 1, {234/255, 251/255, 1}},
            {.26, width*.98, alpha*.90, 1, {122/255, 220/255, 242/255}},
            {.67, width*.88, alpha*.54, 1, {60/255, 142/255, 194/255}},
            {.88, width*.81, alpha*.18, 1, {60/255, 142/255, 194/255}},
            {1, width*.72, 0, 1, {60/255, 142/255, 194/255}},
        },
    }
end

return {
    title = "月玻璃飞刃", head_length = 1.10, head_frames = 24, light_cutoff = true,
    pierce = true, impact_life = .18, impact_fade = .44,
    edge_radius = .38, movement_epsilon = .001,
    curve = {straight_degrees = 1.5, max_correction = .14},
    tail = edge(.129, .77),
    dust = {
        name = "月玻璃薄片与微星", cols = 4, lifetime = .28,
        spacing = .73, rate = 34, drag = .10,
        curve = {
            {0, .18, .75}, {.18, .23, .97}, {.58, .19, .72}, {1, .10, 0},
        },
    },
    extra = {
        {
            name = "刃缘反光", texture = "fx/nw_glass_disc_glint.tex", cols = 4, tile_pixels = 128,
            shader = ADD, follow = true, sort_offset = 1, radius = 1,
            interval = 2/30, rate = 15, lifetime = .125, turn_life = .078,
            -- Screen-up angles from the ink centroids in the build manifest.
            angles = {-58.042, 74.987, 171.255}, lights = {135, -45},
            spin = -145, jitter = 8,
            curve = {
                {0, RING*.98, 0}, {.18, RING, .86, 1, {.96, .99, 1}},
                {.42, RING*1.035, .64, 1, {.64, .93, 1}},
                {.75, RING*1.085, .19, 1, {.46, .84, .98}},
                {1, RING*1.12, 0, 1, {.46, .84, .98}},
            },
        },
        {
            name = "中轴冷雾", texture = "fx/pixel.tex", tile_pixels = 16, shader = ADD,
            spacing = .16, rate = 600, lifetime = .11, age_steps = 9, sort_offset = -3,
            curve = {
                {0, .23, 0}, {.26, .28, .19, 1, {.62, .89, 1}},
                {.62, .26, .10, 1, {.39, .76, .96}}, {1, .20, 0, 1, {.31, .68, .91}},
            },
        },
        edge(.119, .66),
    },
}
