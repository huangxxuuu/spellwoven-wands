local C = require("nw/util").copy(require("nw/constants/visuals/spore_ball_vfx"))

local function impact_scale(f)
    return C.rupture[f.detail] or C.rupture[f.stage] or 1
end

-- The smoke stays at the sampled gill position even on a fast or turning
-- shot. A tiny vertical puff is arrested within the first few ticks.
local function mist(f, r)
    local side = (r() - .5) * .23 * f.size
    return {
        x = -f.dz * side, z = f.dx * side,
        y = -math.min((.05 + r() * .11) * f.size, .45 * f.height),
        vy = .1 + r() * .18, angle = (r() - .5) * 28, spin = (r() - .5) * 18,
        tile = r() < .55 and 0 or 1, life = .70 + r() * .22,
    }
end

local function spores(f, r)
    local side = (r() - .5) * .44 * f.size
    local drift = (r() - .5) * .5
    return {
        x = -f.dz * side, z = f.dx * side,
        y = math.max(-.4 * f.height, (r() - .65) * .28 * f.size),
        vx = -f.dz * drift, vz = f.dx * drift,
        vy = (.45 + r() * .51) * math.sqrt(f.size),
        angle = r() * 360, spin = (r() - .5) * 82, life = .72 + r() * .43,
    }
end

local function gill(f, r)
    local side = r() < .5 and -1 or 1
    local offset = side * (.10 + r() * .13) * f.size
    local drift = side * (.15 + r() * .33)
    -- The tip can be almost at ground level. Limit the drop so the fragment
    -- fades in view even on a low cast.
    local drop = math.min(f.height, .8)
    return {
        anim = "gill", life = .56 + r() * .22, scale = .23 + r() * .09,
        x = -f.dz * offset, z = f.dx * offset, y = -.21 * drop,
        vx = -f.dz * drift, vz = f.dx * drift, vy = -.16 * drop, gravity = 2 * drop,
        angle = (r() - .5) * 75, spin = side * (55 + r() * 70),
        finish_scale = .82, fade = .44, sort_offset = -1,
    }
end

local function burst(f, r, emit)
    local k = impact_scale(f)
    -- Two frames of contraction, then the dome, then the low ring. Keep the
    -- terminal diameter at twice the normal blast radius at every stage.
    local diameter = 1.28 * k
    emit({anim = "ring", ground = true, depth = C.ring_depth, delay = 4/30,
        scale = diameter, finish_scale = 2 / diameter, life = .67, fade = .24, alpha = .91})
    for i, anim in ipairs({"mist", "wisp"}) do
        local drift = (i == 1 and -1 or 1) * .38 * k
        emit({anim = anim, scale = (.83 + .16 * i) * k, finish_scale = 1.51,
            delay = (i + 1)/30, life = .56 + .13 * i, fade = .16, alpha = .46,
            vx = drift * f.dx, vz = drift * f.dz, vy = .15, sort_offset = -2})
    end
    local count = (C.rupture[f.detail] and f.detail or f.stage) + 1
    local start = r() * 2 * math.pi
    for i = 1, count do
        local a = start + (i - 1) * 2 * math.pi / count
        local speed = (.48 + r() * .46) * k
        emit({anim = "spores", scale = .18 + r() * .12, finish_scale = .74,
            delay = (2 + i * .55)/30, life = .74 + r() * .32, fade = .38,
            vx = speed * math.cos(a), vz = speed * math.sin(a), vy = .46 + r() * .70,
            angle = r() * 360, spin = (r() - .5) * 100})
    end
end

C.tail.spawn, C.dust.spawn = mist, spores
C.details[1].spawn = gill
C.impact_scale, C.burst = impact_scale, burst

return require("nw/flight_vfx_profile").make("spore_ball", C)
