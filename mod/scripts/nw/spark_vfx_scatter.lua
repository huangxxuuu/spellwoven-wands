-- Shared by the real card and its optional workshop registration. Velocities
-- here are in world units/second. Conversion to native ticks happens on submit.
local C = require("nw/constants/visuals/spark_vfx_trail")
local outer = C.outer
local linger = outer.lifetime - C.inner.lifetime

local function random(state)
    state.rng = state.rng * 48271 % 2147483647
    return state.rng / 2147483647
end

local function scatter(state, seed, dx, dy, dz, distance, emit, context, spacing, lifetime)
    local gap = spacing or outer.spacing
    if not state.rng then state.rng = (seed * 7919 + 104729) % 2147483646 + 1 end
    local offset = state.left or gap * random(state)

    -- Two axes in the plane perpendicular to the actual 3D segment.
    local horizontal = math.sqrt(dx * dx + dz * dz)
    local sx, sz = 1, 0
    if horizontal > .000001 then sx, sz = -dz / horizontal, dx / horizontal end
    local ux, uy, uz = -dy * sz, horizontal, dy * sx
    for _ = 1, C.max_batches do
        if offset > distance then break end
        local angle = 2 * math.pi * random(state)
        local side, up = math.cos(angle), math.sin(angle)
        local x, y, z = sx * side + ux * up, uy * up, sz * side + uz * up
        local drift = outer.drift_min + outer.drift_range * random(state)^1.93
        local radius, speed = .042 * drift, 1.07 * drift * outer.drag / FRAMES
        local long = random(state) < outer.linger_chance
        local life = long and C.inner.lifetime + linger * (.9 + .1 * random(state))
            or C.inner.lifetime * (.62 + .38 * random(state))
        if lifetime and lifetime ~= outer.lifetime then
            life = math.max(.01, lifetime * (life / outer.lifetime))
        end
        emit(context, offset / distance, life, x * radius, y * radius, z * radius,
            x * speed, y * speed, z * speed)
        offset = offset + gap * (.44 + 1.12 * random(state))
    end
    state.left = math.max(0, offset - distance)
end

return scatter
