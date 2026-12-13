-- 火花弹的默认参数。以常速换算一次寿命，变速时保留实际走过的轨迹。
local HEAD = 46 / 64
local LIFE = 3.5 * HEAD / require("nw/constants/projectiles").cards.spark.speed
local PIXEL = 150 * HEAD / 16 -- fx/pixel.tex 是 16 × 16 的白方块
local ALPHA = .86
local FRAME_TIME = 1 / require("nw/constants/native").elemental.frame_rate
local MAX_SPEED = require("nw/constants/limits").max_speed

local function capacity(life, gap)
    return math.min(512, math.ceil(MAX_SPEED * (life + FRAME_TIME) / gap * 1.2))
end

local function size(t, x, y)
    return {t, {x * PIXEL, (y or x) * PIXEL}}
end

local function colour(t, r, g, b, a)
    return {t, {r / 255, g / 255, b / 255, a}}
end

local config = {
    prefix = "nw_spark", prefab = "nw_spark_vfx_emitter",
    texture = "fx/pixel.tex",
    shader = "shaders/vfx_particle_add.ksh",
    head_tint = {174 / 255, 100 / 255, 174 / 255, 1 - .86},
    max_sample_frames = 6,
    max_batches = 64,
    movement_epsilon = .001,
    interpolation_slack = .1,
    -- 仅修正内焰的帧间接缝。修正量随两侧实际步长缩小，最大不超过弹头宽度的 16%。
    curve = {straight_degrees = 1.5, max_correction = .16 * HEAD},
    inner = {
        name = "内焰", sort_offset = -1,
        lifetime = LIFE, spacing = .05, age_steps = 12,
        velocity_scale = 0, drag = 0,
        scale = {
            size(0,   .116, .105),
            size(.30, .111, .101),
            size(.54, .107, .095),
            size(.72, .096, .086),
            size(.87, .092, .080),
            size(1,   .092, .072),
        },
        -- 尾端保持浅紫和连贯的宽度，只用透明度渐隐。
        colour = {
            colour(0,    253, 243, 251, .98),
            colour(.275, 253, 243, 251, .98),
            colour(.405, 216, 161, 254, .97),
            colour(.54,  183,  86, 255, .97),
            colour(.715, 198, 128, 255, .97),
            colour(.80,  204, 144, 255, .77),
            colour(.92,  204, 144, 255, .19),
            colour(1,    204, 144, 255, 0),
        },
    },
    outer = {
        name = "外焰", sort_offset = -2,
        lifetime = LIFE + .12, spacing = .088 * HEAD,
        velocity_scale = .032, drag = .30,
        -- 弯外额外漂移的上限（按默认阻力计算），实际偏移随转角和寿命减小。
        turn_drift = .16 * HEAD,
        linger_chance = .30, drift_min = .078 * HEAD, drift_range = .43 * HEAD,
        scale = {
            size(0,   .056),
            size(.32, .051),
            size(.72, .043),
            size(1,   .032),
        },
        colour = {
            colour(0,   231, 159, 253, ALPHA * .80),
            colour(.18, 224, 153, 255, ALPHA),
            colour(.52, 202, 119, 248, ALPHA * .84),
            colour(.78, 193, 131, 239, ALPHA * .75),
            colour(.90, 187, 122, 235, ALPHA * .49),
            colour(1,   187, 122, 235, 0),
        },
    },
}

for _, layer in ipairs({config.inner, config.outer}) do
    layer.particles = capacity(layer.lifetime, layer.spacing)
end
return config
