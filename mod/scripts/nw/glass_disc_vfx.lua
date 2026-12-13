local C = require("nw/util").copy(require("nw/constants/visuals/glass_disc_vfx"))

-- The opening in the C faces the actual return heading. Stay at the
-- recorded turn point as the disc leaves, without a contact flash.
local function turn(f)
    return {anim="return_arc", angle=f.angle, life=.14, scale=1.02,
        finish_scale=1.48, alpha=.87, fade=.20, sort_offset=-2}
end

local shards = {"shard_long", "shard_mid", "shard_short"}
local function burst(f, r, emit)
    if f.detail ~= 0 then return end
    local k = math.sqrt(f.size)
    local sign = r() < .5 and -1 or 1
    for i, anim in ipairs(shards) do
        local along = (i == 3 and -1 or 1) * (1.34 + r()) * k
        local side = (i == 2 and -sign or sign) * (1.43 + 1.38*r()) * k
        emit({
            anim = anim, delay = .06, life = .15 + .065*r(), fade = .35,
            scale = .25 - i*.032, finish_scale = .45,
            vx = along*f.dx - side*f.dz, vz = along*f.dz + side*f.dx,
            vy = (.45 + .66*r())*k, gravity = 11*k,
            angle = f.angle + (r()-.5)*104, spin = (r()-.5)*615,
        })
    end
end

C.path = require("nw/glass_disc_path")
C.turn, C.burst = turn, burst

return require("nw/flight_vfx_profile").make("glass_disc", C)
