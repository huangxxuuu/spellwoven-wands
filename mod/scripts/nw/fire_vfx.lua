local C = require("nw/util").copy(require("nw/constants/visuals/fire_vfx"))

-- Back and side are measured at birth against the flight tangent. Heat
-- always acts on world Y, including for shots travelling down the screen.
local function shed(f, back, side, lift, forward, drift)
    return {
        x = (-back*f.dx - side*f.dz)*f.size,
        z = (-back*f.dz + side*f.dx)*f.size,
        y = math.max(-.45*f.height, lift*f.size),
        vx = forward*f.dx - drift*f.dz,
        vz = forward*f.dz + drift*f.dx,
    }
end

local function puff(f, r)
    local side = r()*2-1
    -- Start inside the trailing tongues. Even just before the next sample,
    -- the newest puff overlaps the rear of the flame.
    local e = shed(f, .38 + .06*r(), .09*side, (r()-.5)*.15, .075*f.speed, .34*side)
    e.vy = (.46 + .42*r())*math.sqrt(f.size)
    e.angle, e.spin = f.angle + 11*side, 80*side
    e.tile, e.life = r() < .78 and 0 or 1, .16 + .06*r()
    return e
end

local function spark(f, r)
    local side = r()*2-1
    local roll = r()
    -- The centre of the wake hides small sparks. Shed them from either
    -- edge of the flame before applying the same upward drift and drag.
    local back, edge = .39 + .34*r(), r()-.5
    local e = shed(f, back, .28*side, (edge < 0 and -.10 or .10) + edge*.50,
        f.speed*(.05 + .12*r()), side*(.87 + .85*r()))
    -- The smaller dark grains generally outlast the yellow tongues.
    e.tile = roll < .22 and 0 or roll < .57 and 1 or roll < .74 and 2 or 3
    e.vy = (.78 + .98*r())*math.sqrt(f.size)
    e.angle, e.spin = f.angle + (r()-.5)*62, (r()-.5)*420
    e.life = e.tile == 3 and .32 + .08*r() or .24 + .08*r()
    return e
end

local function smoke(layer, wisp)
    -- The profile scales both the channel maximum and each sampled life.
    local lifetime = layer.lifetime
    return function(f, r)
        local k = math.sqrt(f.size)
        local side = r()*2-1
        local drift = side*(wisp and 1.32 or .65) + (r()-.5)*.50
        local e = shed(f, .42 + .22*r(), side*(wisp and .19 or .10),
            .015 + .13*r(), (r()-.5)*.52*k, drift*k)
        e.vy = (.53 + r()*(wisp and 1.04 or .71))*k
        e.angle, e.spin = 360*r(), (r()-.5)*235
        e.tile = math.floor(4*r())
        e.life = lifetime*(1-.15*r())
        return e
    end
end

local function burst(f, r, emit)
    -- A few sparks leave the two painted tongues, arc up and cool. No
    -- radial wave or persistent flame at the point of contact.
    local k = math.sqrt(f.size)
    for i, anim in ipairs({"ember_a", "ember_b", "cinder", "ember_b", "cinder"}) do
        local side = (i%2 == 0 and -1 or 1)*(.55 + .92*r())*k
        local forward = (r()-.72)*1.85*k
        local life = .30 + .095*r()
        local rise = (1.12 + .91*r())*k
        emit({
            anim = anim, delay = (i-1)*.012, life = life,
            scale = (anim == "cinder" and .105 or .17) * (.86 + .25*r()),
            finish_scale = .45, fade = .38,
            vx = forward*f.dx - side*f.dz, vz = forward*f.dz + side*f.dx,
            -- Return to the contact height just as the ember dies.
            vy = rise, gravity = 2*rise/life,
            angle = f.angle + (r()-.5)*105, spin = (r()-.5)*345,
        })
    end
end

C.tail.spawn, C.dust.spawn = puff, spark
C.extra[1].spawn = smoke(C.extra[1], false)
C.extra[2].spawn = smoke(C.extra[2], true)
C.burst = burst

return require("nw/flight_vfx_profile").make("fire", C)
