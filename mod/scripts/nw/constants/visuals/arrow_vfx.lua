-- 箭头至羽尾约占 150 单位画布的 86%。只在常速下换算长度，变速时让轨迹自然伸缩。
local HEAD_SCALE = 1.40
local HEAD = .86 * HEAD_SCALE
-- 主线的时长上限。每小段最后一颗亮点单独延长，短线断开后仍能看到散点。
local LIFE = 11 * HEAD / require("nw/constants/projectiles").cards.arrow.speed
local PIXEL = require("nw/constants/visuals/fx_layout").pixels_per_unit / 16
local FRAME_TIME = 1 / require("nw/constants/native").elemental.frame_rate
local MAX_SPEED = require("nw/constants/limits").max_speed

local function size(t, width, height)
    return {t, {width * PIXEL, (height or width) * PIXEL}}
end

local function colour(t, r, g, b, alpha)
    return {t, {r / 255, g / 255, b / 255, alpha}}
end

local C = {
    prefix = "nw_arrow", prefab = "nw_arrow_vfx_emitter",
    texture = "fx/pixel.tex", shader = "shaders/vfx_particle_add.ksh",
    head_length = HEAD, head_scale = HEAD_SCALE,
    head_mult = {.80, .97, .76, 1}, head_add = {.012, .024, 0, 0},
    fixed_height = true, max_sample_frames = 6, movement_epsilon = .001, interpolation_slack = .1,
    curve = {straight_degrees = 1.5, max_correction = .12 * HEAD},
    -- 以旧版 arrow-tail-v2 的冰白亮芯和青蓝边缘为准，补偿白天暖色光照。
    inner = {
        name = "箭迹", sort_offset = -1, age_steps = 24,
        lifetime = LIFE, spacing = .056, velocity_scale = 0, drag = 0,
        -- 同一笔先定在经过的路径上。四帧后相邻点一起偏移，约每一段箭身换一次方向。
        drift = {delay = 4 * FRAME_TIME, speed = 2.26, span = .86, stagger = 1, linger = .24, drag = .063},
        scale = {
            -- The first samples sit behind the narrow wooden shaft. Let
            -- the stroke widen as it emerges from the two fletchings.
            size(0, .029), size(.04, .037), size(.083, .068), size(.17, .054),
            size(.34, .072), size(.67, .063), size(.88, .051), size(1, .033),
        },
        colour = {
            colour(0,   207, 249, 255, .91),
            colour(.06, 128, 228, 255, .86),
            colour(.12,  75, 204, 247, .95),
            colour(.19,  19, 151, 203, .79),
            colour(.32,  39, 192, 246, .96),
            colour(.69,   7, 131, 184, .82),
            colour(.89,   7, 113, 162, .51),
            colour(1,     5,  91, 125, 0),
        },
    },
    -- 偶尔并排的两三点顺着箭身剥落，余迹留在原地，不跟着箭头拐弯。
    outer = {
        name = "碎光", sort_offset = -2, lifetime = LIFE * .72, spacing = .205,
        velocity_scale = .018, drag = .24, turn_drift = .045,
        drift_min = .054, drift_range = .13,
        scale = {
            size(0, .087), size(.18, .075), size(.47, .060),
            size(.85, .046), size(1, .030),
        },
        colour = {
            colour(0,   207, 249, 255, 1),
            colour(.15,  75, 204, 247, .98),
            colour(.38,  39, 192, 246, .93),
            colour(.66,  19, 151, 203, .79),
            colour(.85,   7, 113, 162, .51),
            colour(1,     7, 113, 162, 0),
        },
    },
    -- 只在预算极低、点距明显超过笔宽时，沿切线落几笔逐渐变短的断线。
    compact = {
        sort_offset = -1, lifetime = 6 * FRAME_TIME, particles = 64, drag = 0,
        scale = {size(0,.32,.055), size(.31,.29,.072), size(.65,.19,.043), size(1,.045,.023)},
        colour = {colour(0,128,228,255,.96), colour(.43,39,192,246,.93),
            colour(.72,7,131,184,.69), colour(1,5,91,125,0)},
    },
    impact = {
        name = "命中弧光", sort_offset = -1, lifetime = .18, particles = 32,
        velocity_scale = 0, drag = .29, radius = .54, ink_scale = 1.7,
        scale = {
            size(0, .078, .043), size(.23, .128, .083), size(.45, .122, .079),
            size(.68, .102, .041), size(1, .021, .012),
        },
        colour = {
            colour(0,   255, 255, 196, 1),
            colour(.21, 165, 255,  99, .89),
            colour(.48,  81, 227,  60, .84),
            colour(.72,  46, 181,  50, .66),
            colour(1,    35, 156,  40, 0),
        },
    },
}

for _, layer in ipairs({C.inner, C.outer}) do
    layer.particles = math.min(512, math.ceil(MAX_SPEED * (layer.lifetime + FRAME_TIME) / layer.spacing * 1.2))
end
return C
