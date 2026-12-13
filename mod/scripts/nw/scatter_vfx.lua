local C = require("nw/util").copy(require("nw/constants/visuals/scatter_vfx"))

-- Local visual children can make consecutive GUIDs differ by three. Rotate
-- in launch order within the client flight pool.
local function phase(guid, pool)
    local facet = pool and pool.next_scatter_facet or (guid or 0) % 3
    if pool then pool.next_scatter_facet = (facet + 1) % 3 end
    return facet * 3
end

local function launch(f)
    -- The three fans originate at the same point. Keep the overlap translucent.
    return {anim = "muzzle_flash", angle = f.angle, life = .06,
        scale = .83, finish_scale = 1.18, alpha = .34, fade = .12}
end

local function stroke(f, back, tile, life)
    back = back * f.size
    return {x = -back*f.dx, z = -back*f.dz, angle = f.angle, tile = tile, life = life}
end

local function ink(f, r)
    local t = r()
    local tile = t < .42 and 0 or t < .72 and 2 or t < .90 and 3 or 1
    return stroke(f, .27, tile, .096 + .014*r())
end

local function core(f, r)
    local t = r()
    local tile = t < .45 and 0 or t < .80 and 1 or t < .94 and 2 or 3
    return stroke(f, .24, tile, .056 + .010*r())
end

local function wisp(f, r)
    local sign = r() < .5 and -1 or 1
    local side = sign * (.06 + .04*r()) * f.size
    local back, carry = .34*f.size, .03*f.speed
    return {
        x = -back*f.dx - side*f.dz, z = -back*f.dz + side*f.dx,
        vx = carry*f.dx, vz = carry*f.dz,
        angle = f.angle + sign*(3 + 3*r()), tile = math.floor(4*r()),
    }
end

local function flecks(f, r)
    local side = 2*r() - 1
    local carry = (.06 + .07*r()) * f.speed
    local drift = side * (.35 + .42*r())
    local tile = math.floor(4*r())
    return {
        x = (-.46*f.dx - .11*side*f.dz)*f.size,
        z = (-.46*f.dz + .11*side*f.dx)*f.size,
        y = math.max(-.45*f.height, (r()-.5)*.24*f.size),
        vx = carry*f.dx - drift*f.dz, vz = carry*f.dz + drift*f.dx,
        angle = f.angle + 31*side, spin = side*(tile < 2 and 460 or 118),
        tile = tile, life = .095 + .04*r(),
    }
end

local function burst(f, r, emit)
    -- Only one chip and one gold spark supplement the painted impact.
    local k = math.sqrt(f.size)
    local side = (r() < .5 and -1 or 1) * (2.8 + 1.35*r()) * k
    for i, anim in ipairs({"grit_a", "fleck_a"}) do
        local push = (1.45 + 1.25*r()) * k
        emit({
            anim = anim, delay = .033, life = .094 + .022*r(),
            scale = i == 1 and .11 or .15, finish_scale = .42, fade = .38,
            vx = push*f.dx - side*f.dz, vz = push*f.dz + side*f.dx,
            vy = (i == 1 and .9 or 1.7)*k, gravity = 17*k,
            angle = f.angle + (r()-.5)*95, spin = 137*side,
        })
        side = -side
    end
end

C.tail.spawn, C.dust.spawn = ink, flecks
C.extra[1].spawn, C.extra[2].spawn = core, wisp
C.head_phase, C.launch = phase, launch
C.burst = burst

return require("nw/flight_vfx_profile").make("scatter", C)
