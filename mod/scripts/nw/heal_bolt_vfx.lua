local C = require("nw/util").copy(require("nw/constants/visuals/heal_bolt_vfx"))

-- The broad end of this wisp forms a row of lobes when regularly repeated.
-- Overlap finer strokes and let their centres drift in a shallow wave.
local function mist(f, r)
    local wave = math.sin(f.age * 23)
    local back = (.79 + (r() - .5) * .17) * f.size
    local side = (.054 * wave + (r() - .5) * .11) * f.size
    local carry = f.speed * (.035 + .048 * r())
    return {
        x = -f.dx * back - f.dz * side, z = -f.dz * back + f.dx * side,
        y = (.027 * (1 + wave) + r() * .057) * f.size,
        vx = f.dx * carry, vz = f.dz * carry, vy = .30 + r() * .58,
        angle = f.angle + 1.5 * wave + (r() - .5) * 5, spin = (r() - .5) * 46,
        life = .141 + r() * .051,
    }
end

-- Leave the flight plane immediately. Only the small lateral drift depends
-- on the initial heading, so even a shot aimed down-screen sheds rising dew.
local function lift(f, r, back, spread)
    local side = r() * 2 - 1
    local offset = spread * side
    local drift = side * (.24 + r() * .43)
    return {
        x = (-f.dx * back - f.dz * offset) * f.size,
        z = (-f.dz * back + f.dx * offset) * f.size,
        y = r() * .09 * f.size,
        vx = -f.dz * drift, vz = f.dx * drift,
        vy = (.87 + r() * .75) * math.sqrt(f.size),
    }
end

local function dust(f, r)
    local dew = r() < .22
    local e = lift(f, r, .53, dew and .11 or .24)
    e.tile = dew and 0 or 1
    e.angle = dew and (r() - .5) * 65 or r() * 360
    e.spin = (r() - .5) * (dew and 58 or 135)
    e.life = .29 + r() * .115
    return e
end

local function scales(f, r)
    local e = lift(f, r, .41, .19)
    e.anim, e.scale, e.life = "scales", .16 + r() * .08, .34 + r() * .12
    e.finish_scale, e.fade, e.alpha = .63, .29, .91
    e.angle, e.spin = r() * 180, (r() - .5) * 340
    return e
end

local function burst(f, r, emit)
    -- The contact renderer supplies the confirmed recipient's position.
    -- Reserve the single, soft footprint before the detached embellishments.
    emit({anim = "ring", ground = true, depth = C.ring_depth, delay = 2/30,
        scale = .91, finish_scale = 1.80, life = .59, fade = .24, alpha = .76})
    -- The opening drawing gives way to the rising cluster at frame three.
    -- Continue its upward drift in two wisps that separate about the target.
    local start = r() * 2 * math.pi
    for i, anim in ipairs({"pollen", "dew", "pollen", "scales"}) do
        local a = start + (i - 1) * math.pi / 2
        local spread = (.54 + r() * .38) * math.sqrt(f.size)
        emit({anim = anim, delay = (i + 2) / 30,
            scale = anim == "pollen" and .56 or .215, finish_scale = .69,
            life = .45 + r() * .18, fade = .29, alpha = .91,
            vx = spread * math.cos(a), vz = spread * math.sin(a),
            vy = (1.04 + r() * .72) * math.sqrt(f.size),
            angle = r() * 180, spin = (r() - .5) * 148})
    end
end

C.tail.spawn, C.dust.spawn = mist, dust
C.details[1].spawn = scales
C.burst = burst

return require("nw/flight_vfx_profile").make("heal_bolt", C)
