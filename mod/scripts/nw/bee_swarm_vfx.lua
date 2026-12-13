local C = require("nw/util").copy(require("nw/constants/visuals/bee_swarm_vfx"))
local hover = C.hover

local function hover_detail(part, ink, age, scale)
    -- The wing clip pivots at the same body landmark as the two hover poses.
    -- Its horizontal mirror is applied AFTER rotation by the billboard.
    local degrees = 360*part.direction/C.directions
    local left = degrees>90 and degrees<270
    local angle = left and degrees-180 or -degrees
    local cycle = (age*part.playback+part.phase)*30/C.hover_frames
    local down = .5-.5*math.sin(2*math.pi*cycle)
    ink:billboard("wings", "wing_blur", (.76+.065*down)*scale, 0, 0, 0,
        .15+.26*down, angle, hover.wing, left)

    -- Stagger a single falling grain by orbit, with no state to rewind on seek.
    local t = (age+part.orbit_phase/(2*math.pi)*hover.pollen_period)%hover.pollen_period/hover.pollen_life
    if t < 1 then
        local back = (.24+.15*t)*scale
        local dy = math.max(-.45*part.y, -(.045+.13*t*t)*scale)
        ink:billboard("pollen", "pollen_large", (.064-.026*t)*scale,
            -back*math.cos(part.heading), dy, -back*math.sin(part.heading),
            .88*math.sin(math.pi*t), nil, hover.pollen)
    end
end

local function launch(f)
    return {anim="launch_swoop", angle=f.angle, life=.084,
        scale=.72, finish_scale=1.28, alpha=.79, fade=.28}
end

local function streak(f)
    local back = .49*f.size
    return {x=-back*f.dx, z=-back*f.dz, angle=f.angle}
end

local function fray(t)
    -- Split the broad stroke into pale dashes at its original world position.
    return t < .41 and 0 or 1
end

local function dust(f, r)
    local tile = math.floor(4*r())
    local pollen = tile < 2
    local sign = r() < .5 and -1 or 1
    local side = sign*(.08+.085*r())
    local drift = sign*(.45+.53*r())*math.sqrt(f.size)
    local carry = f.speed*(pollen and .022 or .106)
    return {
        x = (-.34*f.dx-side*f.dz)*f.size, z = (-.34*f.dz+side*f.dx)*f.size,
        y = math.max(-.35*f.height, (r()-.5)*.21*f.size),
        vx = carry*f.dx-drift*f.dz, vz = carry*f.dz+drift*f.dx,
        vy = (pollen and -.47 or .16)*math.sqrt(f.size),
        angle = f.angle+sign*8*r(), spin = sign*(pollen and 165 or 28),
        tile = tile, life = (pollen and .14 or .09)+.03*r(),
    }
end

local grains = {"pollen_large", "pollen_small"}
local function burst(f, r, emit)
    local sign = r() < .5 and -1 or 1
    local k = math.sqrt(f.size)
    for i, anim in ipairs(grains) do
        local side = sign*(2.4+1.3*r())*k
        local push = (1.3+1.1*r())*k
        emit({
            anim = anim, delay = .04, life = .105, fade = .32,
            scale = i == 1 and .093 or .061, finish_scale = .42,
            vx = push*f.dx-side*f.dz, vz = push*f.dz+side*f.dx,
            vy = (i == 1 and 1.9 or -.7)*k, gravity = 13*k,
        })
        sign = -sign
    end
end

C.tail.spawn, C.tail.tile_at, C.dust.spawn = streak, fray, dust
C.hover_detail, C.launch, C.burst = hover_detail, launch, burst

return require("nw/flight_vfx_profile").make("bee_swarm", C)
