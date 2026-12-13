-- No game entities needed. Use the real phase clock and per-layer sampler.
local Stage = require("nw/flight_stage")
local Profile = require("nw/flight_vfx_profile")
local C = require("nw/spore_ball_vfx")
assert(C.staged and C.core == "spore_core")
assert(C.tail.uv_cols == 2 and C.dust.uv_cols == 1)
assert(C.tail.drag > .5 and C.dust.drag < .05)
assert(C.tail.lifetime < C.dust.lifetime)
for _, layer in ipairs({C.tail, C.dust}) do
    assert(layer.colour[#layer.colour][2][4] == 0, "particle should fade out")
end
for i = 2, #C.tail.scale do
    assert(C.tail.scale[i][2][1] > C.tail.scale[i-1][2][1], "mist expands as it clears")
end

local rng, tiles = {}, {}
local function random() return Profile.random(rng, 75) end
local function sample(layer, stage, size, speed)
    local f = {stage = stage, dx = .6, dz = -.8, angle = 141, height = .05,
        size = size, speed = speed, distance = speed / 30}
    local state, count = {random = random}, 0
    for n = 1, 30 do
        f.age = stage - 1 + (n - 1) / 30
        Profile.sample(layer, state, f, function(p, u)
            count = count + 1
            assert(u > 0 and u <= 1 and p.life > 0 and p.y >= -f.height)
            if layer == C.tail then
                assert(p.life <= layer.lifetime and (p.tile == 0 or p.tile == 1))
                tiles[p.tile] = true
                assert((p.vx or 0) == 0 and (p.vz or 0) == 0 and math.abs(p.angle) < 20,
                    "a turn must not pull previously deposited mist along the heading")
            elseif layer == C.dust then
                assert(p.life <= layer.lifetime and p.vy > 0)
                assert(math.abs(p.vx * f.dx + p.vz * f.dz) < .00001,
                    "floating spores have lateral drift only")
            else
                assert(stage >= 2 and p.anim == "gill" and p.vy < 0 and p.gravity > 0)
                assert(f.height + p.y + p.vy * p.life - .5 * p.gravity * p.life^2 >= 0,
                    "the fragments should finish fading before entering the ground")
            end
        end)
    end
    assert(count <= layer.rate)
    return count
end

local impact, mist, dust, gills = 0, 0, 0, 0
assert(not C.ground, "spores must not project a ground shadow")
for stage = 1, 3 do
    assert(Stage.at(C.id, stage - 1) == stage and Stage.at(C.id, stage - .001) == stage)
    local m = sample(C.tail, stage, 1, 3)
    local d = sample(C.dust, stage, 1, 3)
    local g = sample(C.details[1], stage, 1, 3)
    assert(m > mist and d > dust and (stage == 1 and g == 0 or stage > 1 and g > gills))
    mist, dust, gills = m, d, g

    -- The confirmed event carries its own stage even if the last client
    -- flight sample still showed the small mushroom.
    local f = {detail = stage, stage = 1, size = 1, dx = 1, dz = 0, height = 1.2}
    local plume, n = {}, 0
    assert(C.impact_scale(f) > impact)
    impact = C.impact_scale(f)
    C.burst(f, random, function(p) plume[#plume+1] = p end)
    local ring = plume[1]
    assert(ring.anim == "ring" and ring.ground and ring.delay >= 4/30 and ring.life > .2)
    assert(math.abs(ring.depth*139-315)<.001, "spores must expand evenly across the ground")
    assert(math.abs(ring.scale * ring.finish_scale - 2) < .00001)
    for i = 2, #plume do
        local p = plume[i]
        assert(not p.ground and p.delay >= 2/30 and p.life > .2 and p.vy > 0)
        if p.anim == "spores" then
            n = n + 1
        else
            assert((p.anim == "mist" or p.anim == "wisp") and p.finish_scale > 1)
        end
    end
    assert(n == stage + 1 and #plume == 3 + n)
end
assert(tiles[0] and tiles[1])
for _, layer in ipairs({C.tail, C.dust, C.details[1]}) do
    assert(sample(layer, 3, 1, 0) == 0)
    assert(sample(layer, 3, 5, 95) > 0)
end
