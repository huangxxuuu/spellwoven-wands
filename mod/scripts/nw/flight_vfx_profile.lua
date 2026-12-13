local PPU = require("nw/constants/visuals/fx_layout").pixels_per_unit
local MAX_SPEED = require("nw/constants/limits").max_speed
local Stage = require("nw/flight_stage")
local M = {}

-- Each knot is {progress, width in world units, opacity, Y stretch, optional RGB tint}.
-- The native particle envelope multiplies the painted colour. No world light.
function M.make(id, C)
    C.id, C.bank, C.prefab = id, "nw_"..id, "nw_"..id.."_vfx_emitter"
    C.staged = Stage.thresholds[id] ~= nil
    C.directions = 128
    local function prepare(layer, offset)
        local unit = PPU / (layer.tile_pixels or 128)
        local k = C.head_scale
        if k and not layer.world_units then
            -- Scale the painted stroke and its birth offsets, never the
            -- sampled world path. Shorter lives bound the wake at full speed.
            local spawn = layer.spawn
            local duration = math.max(k, .046 / layer.lifetime)
            unit = unit*k
            layer.spacing = layer.spacing*k
            layer.lifetime = layer.lifetime*duration
            layer.rate = layer.rate/duration
            layer.spawn = function(frame, random)
                local e = spawn(frame, random)
                if e.x then e.x = e.x*k end
                if e.y then e.y = e.y*k end
                if e.z then e.z = e.z*k end
                if e.life then e.life = e.life*duration end
                return e
            end
        end
        layer.shader = layer.shader or "shaders/vfx_particle.ksh"
        layer.particles = M.capacity(layer)
        layer.radius = layer.radius or (1 + MAX_SPEED * (layer.lifetime+.04))
        layer.uv_cols, layer.drag = layer.cols or 1, layer.drag or 0
        layer.sort_offset = layer.sort_offset or offset
        layer.colour, layer.scale = {}, {}
        for j, knot in ipairs(layer.curve) do
            local width = knot[2]*unit
            local tint = knot[5]
            layer.colour[j] = {knot[1], tint and {tint[1], tint[2], tint[3], knot[3]} or {1, 1, 1, knot[3]}}
            layer.scale[j] = {knot[1], {width, width*(knot[4] or 1)}}
        end
    end
    C.tail.texture = C.tail.texture or "fx/"..C.bank.."_tail.tex"
    C.dust.texture = "fx/"..C.bank.."_dust.tex"
    prepare(C.tail, -3)
    prepare(C.dust, -1)
    for _, layer in ipairs(C.extra or {}) do prepare(layer, -4) end
    return C
end

-- Rates count path samples. A two-edged blade deposits both cuts per sample.
function M.capacity(layer)
    return (math.ceil(layer.rate*(layer.lifetime+.2)) + 2) * (layer.paired and 2 or 1)
end

-- A local stream for cosmetics only. Never perturb simulation RNG on a host.
function M.random(state, seed)
    local rng = state.rng or (seed * 7919 + 104729) % 2147483646 + 1
    state.rng = rng * 48271 % 2147483647
    return state.rng / 2147483647
end

-- Keep the fractional distance between samples even when a stage or size changes.
-- Missed time is represented by birth age. Never invent a path for a stationary shot.
function M.sample(layer, state, frame, emit)
    if frame.distance < .000001 then return end
    local spacing = layer.spacing
    if type(spacing) == "table" then spacing = spacing[frame.stage] end
    if not spacing or spacing <= 0 then return end
    local gap = math.max(spacing * frame.size, frame.speed/(state.rate or layer.rate))
    local progress = state.progress or 0
    if state.rate and state.rate<layer.rate and not state.sampled then
        progress = math.max(progress,1-frame.distance/gap)
    end
    local count = progress + frame.distance/gap
    local n = math.floor(count+.000001)
    if n>0 then state.sampled=true end
    state.progress = math.max(0, count-n)
    for i = 1, n do
        local u = math.min(1, (i-progress)*gap/frame.distance)
        local e, twin = layer.spawn(frame, state.random)
        if e then emit(e, u, twin) end
    end
end

return M
