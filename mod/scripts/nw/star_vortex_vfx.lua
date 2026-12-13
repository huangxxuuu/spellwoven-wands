local C = require("nw/util").copy(require("nw/constants/visuals/star_vortex_vfx"))

local function phase(guid, pool)
    -- World-local launch order survives a stride of three between GUIDs.
    -- The fourth star revisits the first drawing one tick further into its
    -- turn.
    local n = pool and pool.next_vortex_pose or (guid or 0) % 3
    if pool then pool.next_vortex_pose = (n+1) % 12 end
    return 2*n + math.floor(n/3) % 2
end

local function launch(f)
    -- The four translucent flashes share a muzzle position.
    return {anim="launch_star", angle=f.angle, life=.075, scale=.58,
        finish_scale=1.32, alpha=.24, fade=.16}
end

local function ribbon(f)
    -- Pin the centre of every brush to the sampled path, including at the
    -- near-stationary cusp. Both drawings have their bright root on the left.
    local n = f.vortex_brush or 0
    f.vortex_brush = (n+1) % 4
    return {angle=f.angle+180, tile=n == 3 and 1 or 0}
end

local function dust(f, r)
    local sign = r() < .5 and -1 or 1
    local side = sign*(.15 + .12*r())*f.size
    local drift = sign*(.37 + .51*r())*math.sqrt(f.size)
    local tile = math.floor(4*r())
    return {
        x = -side*f.dz, z = side*f.dx,
        vx = -drift*f.dz, vz = drift*f.dx,
        angle = tile < 2 and sign*14 or f.angle-26,
        spin = sign*(tile < 2 and 165 or 74), tile = tile,
        life = .19 + .065*r(),
    }
end

local function arc(f, r)
    local sign = r() < .5 and -1 or 1
    local side = sign*.24*f.size
    return {
        anim = "swirl_arc", x = -side*f.dz, z = side*f.dx,
        angle = f.angle-42 + (sign < 0 and 180 or 0), spin = sign*150,
        scale = .42, finish_scale = 1.22, life = .125,
        alpha = .64, fade = .21, sort_offset = -2,
    }
end

local fragments = {"mote_large", "fleck_long"}
local function burst(f, r, emit)
    local sign = r() < .5 and -1 or 1
    for i, anim in ipairs(fragments) do
        local side = sign*(2.45 + 1.18*r())*math.sqrt(f.size)
        emit({
            anim = anim, delay = .055, life = .12, fade = .38,
            scale = i == 1 and .125 or .19, finish_scale = .48,
            vx = -side*f.dz, vz = side*f.dx, vy = .45*side,
            angle = f.angle + sign*37, spin = sign*230,
        })
        sign = -sign
    end
end

C.tail.spawn, C.dust.spawn = ribbon, dust
C.details[1].spawn = arc
C.head_phase, C.launch, C.burst = phase, launch, burst

return require("nw/flight_vfx_profile").make("star_vortex", C)
