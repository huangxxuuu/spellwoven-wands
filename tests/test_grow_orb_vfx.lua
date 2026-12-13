local Projectiles = require("nw/constants/projectiles")
local Stage = require("nw/flight_stage")
local Profile = require("nw/flight_vfx_profile")
local C = require("nw/grow_orb_vfx")
local duration = Projectiles.effects.grow_orb.growth_duration
local normal = Projectiles.cards.grow_orb.speed
local rng = {}
local function random() return Profile.random(rng, 23) end

assert(C.staged and C.core == "seed" and C.tail.uv_cols == 4 and C.dust.uv_cols == 1)
assert(Stage.at(C.id, 0) == 1 and Stage.at(C.id, duration / 2 - .001) == 1)
assert(Stage.at(C.id, duration / 2) == 2 and Stage.at(C.id, duration - .001) == 2)
assert(Stage.at(C.id, duration) == 3 and Stage.at(C.id, duration + 1) == 3)
assert(C.dust.lifetime > C.tail.lifetime)
for _, layer in ipairs({C.tail, C.dust}) do
    assert(layer.colour[#layer.colour][2][4] == 0)
end
for i = 2, #C.tail.scale do
    assert(C.tail.scale[i][2][2] < C.tail.scale[i-1][2][2], "the silk should taper")
end

-- Use identical travel distances to compare densities. Exercise the real
-- distance sampler on a diagonal, including launch close to the ground.
local function count(layer, stage, speed, size)
    local f = {stage = stage, dx = -.8, dz = .6, height = .04, size = size,
        speed = speed, distance = speed / 30, angle = -138}
    local state, n = {random = random}, 0
    for tick = 1, 30 do
        f.age = (tick - 1) / 30
        Profile.sample(layer, state, f, function(o, u)
            n = n + 1
            assert(u > 0 and u <= 1 and o.life > 0 and f.height + o.y >= 0)
            if layer == C.tail then
                assert(o.tile == stage - 1 and o.life <= layer.lifetime and o.angle == nil)
                assert(o.x * f.dx + o.z * f.dz < 0, "strand should start behind the pod")
                assert(not o.vx and not o.vz and not o.spin, "old silk must stay on its path")
            elseif layer == C.dust then
                assert(o.life <= layer.lifetime and f.height + o.y + o.vy * o.life >= 0)
                assert(math.abs(o.vx * f.dx + o.vz * f.dz) < .00001,
                    "pollen should scatter across, not along, the old path")
            else
                assert(o.anim == "husk" and o.vy < 0 and o.gravity > 0 and o.finish_scale < 1)
                assert(f.height + o.y + o.vy * o.life - .5 * o.gravity * o.life^2 >= 0)
            end
        end)
    end
    assert(n <= layer.rate)
    return n
end

for _, layer in ipairs({C.tail, C.dust, C.details[1]}) do
    local previous = 0
    for stage = 1, 3 do
        local n = count(layer, stage, normal, 1)
        assert(n > previous, "denser silk, pollen and peel as the seed opens")
        previous = n
    end
    assert(count(layer, 3, 0, 1) == 0)
    assert(count(layer, 3, 95, 5) > 0)
end

local impact = 0
assert(not C.ground)
for stage = 1, 3 do
    -- A stale client flight sample must neither hide a confirmed full charge
    -- nor produce the double ripple early.
    local f = {stage = stage == 3 and 1 or 3, detail = stage, size = 1}
    assert(C.impact_scale(f) > impact)
    impact = C.impact_scale(f)
    local rings, husks, lights = 0, 0, 0
    C.burst(f, random, function(o)
        assert(o.life > .2 and o.delay >= 2/30)
        if o.ground then
            assert(o.anim == "double_ring" and o.finish_scale > 1 and o.delay >= 3/30)
            assert(math.abs(o.depth*132-346)<.001, "do not project the ring twice")
            rings = rings + 1
        elseif o.anim == "husk" then
            assert(o.vy > 0 and o.gravity > 0)
            husks = husks + 1
        else
            assert(o.anim == "pollen" and o.vy > 0)
            lights = lights + 1
        end
    end)
    assert(rings == (stage == 3 and 1 or 0) and husks == stage and lights == stage)
end
C.burst({stage = 3, detail = 0, size = 1}, random, function(o)
    assert(not o.ground, "an unconfirmed hit must not show the full-charge ring")
end)
