local C = require("nw/util").copy(require("nw/constants/visuals/grow_orb_vfx"))

local function impact_stage(f)
    -- The replicated contact can arrive before the last flight-stage update.
    local stage = f.detail or f.stage
    return C.impact_width[stage] and stage or 1
end

local function silk(f, r)
    -- Lay the painted strands just aft of the centre. Their screen angle
    -- comes from the sampled tangent, with no further pull after a turn.
    local back = .16 * f.size
    return {
        tile = f.stage - 1, x = -f.dx * back, z = -f.dz * back,
        y = math.max(-.25 * f.height, (r() - .5) * .045 * f.size),
        life = .26 + .04 * r(),
    }
end

local function pollen(f, r)
    -- Scatter in the cross-section of the pod. Each tile has three lights.
    local a = 2 * math.pi * r()
    local side, lift = math.cos(a), math.sin(a)
    local offset = (.06 + .16 * r()) * f.size
    local drift = (.26 + .43 * r()) * math.sqrt(f.size)
    return {
        x = -f.dz * side * offset, z = f.dx * side * offset,
        y = math.max(-.36 * f.height, lift * offset),
        vx = -f.dz * side * drift, vz = f.dx * side * drift,
        vy = math.max(-.55 * f.height, .08 + lift * drift),
        angle = r() * 360, spin = (r() - .5) * 120, life = .35 + r() * .18,
    }
end

local function husk(f, r)
    local sign = r() < .5 and -1 or 1
    local side = sign * (.08 + .16 * r()) * f.size
    local drift = sign * (.24 + .38 * r())
    local drop = math.min(f.height, .85)
    return {
        anim = "husk", scale = .19 + .09 * r(), finish_scale = .76,
        x = -f.dz * side, z = f.dx * side, y = -.10 * drop,
        vx = -f.dz * drift, vz = f.dx * drift, vy = -.10 * drop, gravity = 2.1 * drop,
        angle = r() * 180, spin = sign * (85 + r() * 105), life = .47 + r() * .11, fade = .44,
    }
end

local function burst(f, r, emit)
    local stage = impact_stage(f)
    if stage == 3 then
        -- Both loops are painted in one cell. Start them at peak bloom.
        emit({anim = "double_ring", ground = true, depth = C.ring_depth, delay = 3/30,
            scale = .94, finish_scale = 2.22, life = .39, fade = .19, alpha = .92})
    end
    local start = r() * 2 * math.pi
    local speed = C.impact_width[stage] * f.size
    for i = 1, stage do
        local a = start + (i - 1) * 2 * math.pi / stage
        local v = speed * (1.36 + .48 * r())
        emit({anim = "husk", scale = .19 + .11 * r(), finish_scale = .78,
            delay = 2/30, life = .37 + .10 * r(), fade = .46,
            vx = v * math.cos(a), vz = v * math.sin(a), vy = .85 + .54 * r(), gravity = 3.4,
            angle = r() * 360, spin = (r() - .5) * 470})
        a = a + math.pi / stage
        v = speed * (.94 + .61 * r())
        emit({anim = "pollen", scale = .23 + .12 * r(), finish_scale = .68,
            delay = (3 + r())/30, life = .43 + .16 * r(), fade = .33,
            vx = v * math.cos(a), vz = v * math.sin(a), vy = .18 + .55 * r(),
            angle = r() * 360, spin = (r() - .5) * 132})
    end
end

C.tail.spawn, C.dust.spawn = silk, pollen
C.details[1].spawn = husk
C.burst = burst

function C.impact_scale(f) return C.impact_width[impact_stage(f)] end

return require("nw/flight_vfx_profile").make("grow_orb", C)
