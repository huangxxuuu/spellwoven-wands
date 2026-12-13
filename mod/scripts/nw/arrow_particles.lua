-- Offsets are world units and speeds are units per second.
local C = require("nw/constants/visuals/arrow_vfx")
local Budget = require("nw/trail_budget")
local outer = C.outer
local M = {}

local function hash(seed, index)
    local n = (seed + index * 24593) % 65521
    return ((n * n % 65521) * (n + 131)) % 65521
end

-- Only the knots choose directions. Neighbours on opposite sides of a frame
-- boundary sample the same stretch, even on turns.
local function knot(seed, index)
    local v = hash(seed, index)
    return (v % 41 - 20) / 20, (math.floor(v / 41) % 40 - 19.5) / 19.5,
        (math.floor(v / 1640) - 19.5) / 19.5
end

local function field(seed, distance)
    local i = math.floor(distance)
    local t = distance - i
    local u = t * t * (3 - 2 * t)
    local x, y, z = knot(seed, i)
    local nx, ny, nz = knot(seed, i + 1)
    return x + (nx - x) * u, y + (ny - y) * u, z + (nz - z) * u
end

-- Small groups peel off at different times. Keep some neighbours of the
-- longest-lived point to form short arcs before it becomes a lone speck.
local function retention(seed, index, settings, bend)
    local group = math.floor(index / 9)
    local key = hash(seed + 197, group)
    local slot = index % 9 - (2 + key % 5)
    local jitter = hash(seed + 3907, index) / 65521
    -- Offset neighbouring clumps as well as individual points. Near a tight
    -- turn give the shorter-lived marks an extra tick or two to hold the arc.
    local clump = (math.floor(key / 15) % 31) / 30
    local life, extra = 0, 0
    if slot == 0 then
        life = .93 + .07 * jitter
        extra = settings.linger * (.42 + .38 * clump + .20 * jitter)
    elseif math.abs(slot) <= (math.floor(key / 5) % 3) then
        life = .84 + .14 * jitter
        extra = settings.linger * (.22 + .30 * clump + .10 * jitter)
    elseif math.abs(slot) == 3 or slot % 4 == 1 then
        life = .43 + .095 * jitter
    else
        life = .52 + .30 * jitter
    end
    life = life + (1 - life) * .29 * bend
    return 1 - (1 - life) * settings.stagger, extra * settings.stagger
end

-- World units per second and the fraction of the drifting life to keep.
-- The incoming tangent is captured at birth, never read back from the head.
function M.drift(seed, distance, scale, settings, tx, ty, tz, spacing)
    local width = math.sqrt(scale)
    local t = distance / (settings.span * width) + (seed % 89) / 89
    local x, y, z = field(seed, t)
    local fx, fy, fz = field(seed + 1493, t * 2.79)
    x, y, z = (x + fx * .18) * .44, y + fy * .18, (z + fz * .18) * .44

    -- In a few places adjacent portions close along the path while separating
    -- vertically. The resulting steep turn stays connected. Both the value and
    -- slope of the pulse vanish where it rejoins the gentler motion.
    local cell = math.floor(t / 3.4)
    local key = hash(seed + 8147, cell)
    local q = (t - cell * 3.4 - 1 - 1.4 * (key % 251) / 250) / .85
    local bend = 0
    if math.abs(q) < 1 then
        bend = (1 - q*q)^2
        local pulse = 3.45 * q * bend
        local along = -pulse * (.42 + .26 * (math.floor(key / 251) % 32) / 31)
        local lift = (.43 + .15 * (math.floor(key / 8032) % 8) / 7) * (key % 2 == 0 and 1 or -1)
        x, y, z = x + tx * along, y + ty * along + pulse * lift, z + tz * along
    end
    local speed = settings.speed * width
    local index = math.floor(distance / spacing + .5)
    return x * speed, y * speed, z * speed, retention(seed, index, settings, bend)
end

-- Estimate the cost of sustaining this speed before the cap is reached. On
-- crowded shots, omit chips, shorten newly born marks, then leave short dashes.
-- Never evict a live mark or borrow space from another client trail.
function M.density(inst, length, dt)
    local gap = C.inner.spacing
    if Budget.limit == 0 then return gap, nil, true end
    local pool = TheWorld._nw_elemental_flights
    local flying = pool and math.max(1, #pool.shots) or 1
    local share = math.max(1, math.floor(Budget.ceiling(inst) / flying))
    local step = length * FRAMES / dt
    local batch = math.ceil(step / gap)
    local cost = batch * math.ceil(C.inner.lifetime / FRAMES)
    if share >= cost then
        return gap, nil, share >= cost + math.ceil(step * C.outer.lifetime / (FRAMES * C.outer.spacing))
            and Budget.can_emit(inst, batch * flying + 1)
    end
    batch = math.min(batch, math.max(1, math.floor(share / 3)))
    local frames = math.max(1, math.floor(share / batch))
    return math.max(gap, step / batch), (frames - .05) * FRAMES, false
end

local function random(state)
    state.rng = state.rng * 48271 % 2147483647
    return state.rng / 2147483647
end

function M.scatter(state, seed, dx, dy, dz, distance, emit, context, spacing, lifetime, scale)
    if distance <= .000001 then return end
    local launch = not state.rng and not state.skipped
    if not state.rng then
        state.rng = (seed * 7919 + 104729) % 2147483646 + 1
    end
    local width = math.sqrt(scale or 1)
    local gap, life = spacing or outer.spacing, lifetime or outer.lifetime
    local horizontal = math.sqrt(dx * dx + dz * dz)
    local sx, sz = 1, 0
    if horizontal > .000001 then sx, sz = -dz / horizontal, dx / horizontal end
    local ux, uy, uz = -dy * sz, horizontal, dy * sx

    -- A brief fan at the actual first moving sample. A later teleport or
    -- reappearing from behind the fog must not simulate a second cast.
    if launch then
        for i = 1, 7 do
            local a = i * 2.4 + random(state) * .42
            local x, y = math.cos(a), math.sin(a)
            local v = (.19 + .24 * random(state)) * width * outer.drag / FRAMES
            local along = 1.2 + 2.8 * random(state)
            emit(context, 0, math.max(.01, life * (.27 + .18 * random(state))), 0, 0, 0,
                dx * along + (sx * x + ux * y) * v, dy * along + uy * y * v,
                dz * along + (sz * x + uz * y) * v)
        end
    end

    -- Neighbouring pixels share an angle and a lifetime, making short broken
    -- strokes. Keep the cluster across frame boundaries even on slow shots.
    local offset = state.left or gap * random(state)
    local count = 0
    while offset <= distance and count < 56 do
        if not state.left or not state.remaining or state.remaining == 0 then
            state.angle = 2 * math.pi * random(state)
            state.drift = width * (outer.drift_min + outer.drift_range * random(state)^1.7)
            state.life = random(state) < .39 and (.80 + .20 * random(state)) or (.25 + .36 * random(state))
            state.remaining = random(state) < .46 and 1 or (random(state) < .68 and 2 or 3)
        end
        local a = state.angle + (random(state) - .5) * .32
        local x, y = math.cos(a), math.sin(a)
        local rx, ry, rz = sx * x + ux * y, uy * y, sz * x + uz * y
        local r = state.drift * .21
        local v = state.drift * outer.drag / FRAMES
        emit(context, offset / distance, math.max(.01, life * state.life),
            rx * r, ry * r, rz * r, rx * v, ry * v, rz * v)
        state.remaining = state.remaining - 1
        offset = offset + (state.remaining > 0 and gap * .31 or gap * (.66 + 2.3 * random(state)))
        state.left = offset
        count = count + 1
    end
    state.left = math.max(0, offset - distance)
end

-- A blunt crescent opens towards the target. Two much shorter chips escape
-- through its gap. Use the camera plane only at birth, then release each chip.
function M.burst(heading, scale, emit, context, lifetime)
    local impact = C.impact
    local camera, pitch = math.rad(TheCamera.heading), math.rad(TheCamera.pitch)
    local co, si, tilt, lift = math.cos(camera), math.sin(camera), math.sin(pitch), math.cos(pitch)
    local rel = heading - camera
    local angle = math.atan2(math.cos(rel) * tilt, math.sin(rel))
    local radius = impact.radius * scale
    local life = lifetime or impact.lifetime
    for i = 1, impact.particles do
        local a, length, duration
        if i <= 23 then
            local u = (i - 1) / 22
            a = angle + math.pi * (.38 + 1.24 * u)
            length = .96 + .032 * math.sin(i * 1.61) - .095 * math.cos(2 * math.pi * u)
            duration = .45 + .55 * math.sin(math.pi * u)^.65
        elseif i <= 29 then
            -- A short inner ridge thickens the leading edge without closing
            -- the gap over the original hand-drawn contact shards.
            local u = (i - 24) / 5
            a = angle + math.pi * (.64 + .60 * u)
            length, duration = .78 - .09 * math.sin(math.pi * u), .49 + .14 * u
        else
            a = angle + (i - 31) * .58
            length, duration = 1.44 - (i % 2) * .25, .59
        end
        local right, down = math.cos(a), math.sin(a)
        local x, y, z = -si * right + co * tilt * down, -lift * down, co * right + si * tilt * down
        local r, speed = radius * length * .26, radius * length * .94 * impact.drag / FRAMES
        local rotation = (i <= 29 and 90 or 0) - math.deg(a)
        emit(context, 1, math.max(.01, life * duration), x * r, y * r, z * r, x * speed, y * speed, z * speed, rotation)
    end
end

return M
