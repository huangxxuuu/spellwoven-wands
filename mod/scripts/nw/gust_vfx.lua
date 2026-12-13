local C = require("nw/util").copy(require("nw/constants/visuals/gust_vfx"))

-- The shell, pressure fan and both particle strips use the painted colours.
-- World XZ carries the debris. Y varies only at birth, never during flight.
local function sweep(f, back, side, lift, forward, spread)
    return {
        x = (-back*f.dx - side*f.dz)*f.size,
        z = (-back*f.dz + side*f.dx)*f.size,
        y = lift*f.size,
        vx = forward*f.dx - spread*f.dz,
        vz = forward*f.dz + spread*f.dx,
    }
end

local function wind(f, r)
    -- The frame belongs to this shot. Keep two broad strokes between narrow
    -- ones, even when several samples are born on the same simulation tick.
    local n = f.gust_stroke or 0
    f.gust_stroke = (n+1)%6
    local fine = n%3 == 2
    -- Keep the two broad strokes off the centreline. The narrower brush
    -- traces the outside rim. Reversing the shot also reverses its lift.
    local edge = n%2 == 0 and 1 or -1
    local side = (r()-.5)*.052 + edge*(fine and .25 or .062)
    local lift = (r()-.5)*.044 + edge*(fine and .165 or .044)*math.cos(math.rad(f.angle))
    local e = sweep(f, .43, side, lift, .08*f.speed, side*.8)
    e.angle, e.tile = f.angle, fine and 1 or 0
    e.life = .095 + .02*r()
    return e
end

local function litter(f, r)
    local side = r() * 2 - 1
    local e = sweep(f, .52, .17*side, (r()-.5)*.41,
        f.speed*(.24 + .17*r()), side*(.75 + .65*r()))
    e.tile = r() < .34 and 0 or 1
    e.angle = f.angle + (r()-.5)*68
    e.spin = (r()-.5)*430
    e.life = .16 + .065*r()
    return e
end

-- Only detached details need manual scaling. The profile scales wind and litter.
local k = C.detail_scale
local function feather(f, r)
    local side = r() * 2 - 1
    local e = sweep(f, .57*k, .13*side*k, (r()-.5)*.3*k, f.speed*(.24 + .1*r()), 1.4*side)
    e.anim, e.life, e.scale = "down", .205 + .05*r(), (.23 + .07*r())*k
    e.finish_scale, e.fade = .82, .45
    e.angle, e.spin = f.angle + 22*side, -125*side
    return e
end

local function eddy(f, r)
    local side = r() < .5 and -1 or 1
    local e = sweep(f, .77*k, .14*side*k, (r()-.5)*.24*k, .12*f.speed, .67*side)
    e.anim, e.life, e.scale = "curl", .12 + .04*r(), (.32 + .11*r())*k
    e.alpha, e.fade, e.finish_scale = .63, .17, 1.21
    e.angle, e.spin, e.sort_offset = f.angle, side*174, -2
    return e
end

local function skim(f, r)
    -- A broken scratch at the sampled ground point, never a following shadow.
    return {
        anim = "skim", ground = true, angle = -math.deg(math.atan2(f.dz, f.dx)),
        life = .097 + .027*r(), scale = (1.24 + .34*r())*k, depth = 1.52,
        alpha = .72, fade = .24, finish_scale = 1.08,
    }
end

C.tail.spawn, C.dust.spawn = wind, litter
C.details[1].spawn = skim
C.details[2].spawn = feather
C.details[3].spawn = eddy

-- The smaller pressure fan acknowledges an intact hollow egg.
function C.impact_scale(f) return k * (f.detail == 1 and .82 or 1) end

return require("nw/flight_vfx_profile").make("gust", C)
