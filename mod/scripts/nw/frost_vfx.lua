local C = require("nw/util").copy(require("nw/constants/visuals/frost_vfx"))

-- The ice axis follows the projected displacement. The mist and fragments
-- use their birth tangent in XZ, with a separate world-Y settling speed.
local function falling(f, back, side, lift, along, drift, sink, life)
    return {
        x = (-f.dx * back - f.dz * side) * f.size,
        z = (-f.dz * back + f.dx * side) * f.size,
        -- A low cast still has room to settle before the last translucent frame.
        y = math.max(lift * f.size, sink * life - f.height),
        vx = f.dx * along - f.dz * drift,
        vz = f.dz * along + f.dx * drift,
        vy = -sink, life = life,
    }
end

local function mist(f, r)
    local tile = math.floor(4 * r())
    local side = (r() - .5) * .12
    -- Start inside the rear facets. The narrower wisps must still reach
    -- the notch while the next distance sample is pending.
    local p = falling(f, .35, side, (r() - .5) * .09, .025 * f.speed, side * 1.5,
        .25 + .20 * r(), .24 + .10 * r())
    p.tile, p.angle = tile, f.angle
    p.spin = (r() - .5) * 19
    return p
end

local function crystal(f, r)
    local shard = r() < .43
    local side = 2 * r() - 1
    local drift = side * (.36 + .58 * r()) * math.sqrt(f.size)
    local p = falling(f, .48, side * .29, (r() - .5) * .47, 0, drift,
        (shard and .48 or .27) + .28 * r(), .28 + .14 * r())
    p.tile = (shard and 0 or 2) + math.floor(2 * r())
    p.angle = f.angle + (r() - .5) * 138
    p.spin = (r() - .5) * (shard and 340 or 145)
    return p
end

local splinters = {"shard_mid", "shard_short", "shard_long", "shard_short"}
local function burst(f, r, emit)
    -- A passing point sheds a pair of chips into the exit half-plane.
    -- The final break also ejects fragments back towards the incoming path.
    local through = f.detail == 1
    local sign = r() < .5 and -1 or 1
    local speed = math.sqrt(f.size)
    for i = 1, through and 2 or 4 do
        local side = (i % 2 == 0 and -sign or sign) * (1.35 + 1.37 * r()) * speed
        local forward = (i <= 2 and 1 or -1) * (1.33 + 1.57 * r()) * speed
        emit({
            anim = splinters[i], scale = .125 + .082 * r(), finish_scale = .52,
            delay = (through and 1 or 2) / 30, life = .22 + .084 * r(), fade = .36,
            vx = f.dx * forward - f.dz * side, vz = f.dz * forward + f.dx * side,
            vy = (.11 + .56 * r()) * speed, gravity = 6.4 * speed,
            angle = f.angle + (r() - .5) * 124, spin = (r() - .5) * 584,
        })
    end
end

C.tail.spawn, C.dust.spawn = mist, crystal
C.burst = burst

return require("nw/flight_vfx_profile").make("frost", C)
