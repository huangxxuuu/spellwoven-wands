local C = require("nw/util").copy(require("nw/constants/visuals/tri_electric_vfx"))

local function phase(guid, pool)
    -- Local FX between shots can make the GUID stride a multiple of three.
    -- Seed the first orb from its GUID, then cycle in client launch order.
    local i = pool and pool.next_electric_pose or (guid or 0) % 3
    if pool then pool.next_electric_pose = (i+1) % 3 end
    return 2*i
end

local function launch(f)
    return {anim="muzzle_zap", angle=f.angle, life=.066, scale=.64,
        finish_scale=1.3, alpha=.22, fade=.14, light=.65, tint={.84, .68, 1}}
end

local function stroke(f)
    -- The right end sits under the orb. Leave each segment in world space.
    local back = .17*f.size
    return {x=-back*f.dx, z=-back*f.dz, angle=f.angle}
end

local function discharge(t)
    if t < .33 then return 0 end
    if t < .59 then return 1 end
    if t < .80 then return 2 end
    return 3
end

local function spark(f, r)
    local sign = r() < .5 and -1 or 1
    local side = sign*(.17 + .085*r())*f.size
    local drift = sign*(.65 + .67*r())*math.sqrt(f.size)
    return {
        x = -side*f.dz, z = side*f.dx,
        vx = -drift*f.dz, vz = drift*f.dx,
        angle = f.angle + sign*(12 + 19*r()), spin = sign*104,
        tile = math.floor(4*r()), life = .105 + .04*r(),
    }
end

local fragments = {"spark_long", "mote_fork"}
local function burst(f, r, emit)
    local sign = r() < .5 and -1 or 1
    for _, anim in ipairs(fragments) do
        local side = sign*(2.6 + 1.1*r())*math.sqrt(f.size)
        emit({
            anim = anim, life = .105, delay = .045, fade = .28,
            scale = .155, finish_scale = .56, angle = f.angle + sign*32,
            vx = -side*f.dz, vz = side*f.dx, vy = .47*side,
            alpha = .78, light = .68, tint = {.82, .64, 1},
        })
        sign = -sign
    end
end

C.tail.spawn, C.tail.tile_at, C.dust.spawn = stroke, discharge, spark
C.head_phase, C.launch, C.burst = phase, launch, burst

return require("nw/flight_vfx_profile").make("tri_electric", C)
