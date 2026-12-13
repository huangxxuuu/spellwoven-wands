local Profile = require("nw/flight_vfx_profile")
local C = require("nw/heal_bolt_vfx")

assert(C.id == "heal_bolt" and not C.staged and C.head_frames == 10)
assert(C.tail.uv_cols == 1 and C.dust.uv_cols == 2)
assert(C.tail.lifetime < C.dust.lifetime)
for _, layer in ipairs({C.tail, C.dust}) do
    assert(layer.shader == "shaders/vfx_particle.ksh")
    assert(layer.colour[#layer.colour][2][4] == 0)
end
assert(not C.ground, "healing flights must not project a ground shadow")
for i, knot in ipairs(C.tail.scale) do
    local colour = C.tail.colour[i][2]
    assert(knot[2][2] < .6 * knot[2][1], "mist should stay fine along the stroke")
    assert(colour[2] < colour[1] and colour[2] < colour[3] and colour[4] < .3,
        "overlapping wisps need a light pink tint")
end

local rng, seen = {}, {}
local function random() return Profile.random(rng, 317) end
local function rises(p)
    assert((p.y or 0) >= 0 and p.vy > 0 and (p.gravity or 0) == 0,
        "dew, light and scales must always rise, including on a low cast")
end

local function flight(layer, size, speed)
    local state = {random = random}
    local f = {height = .02, stage = 1, size = size, speed = speed, distance = speed/30}
    local count = 0
    -- Reversing the trajectory must not reverse the vertical motion.
    for tick = 1, 30 do
        local sign = tick <= 15 and 1 or -1
        f.age = tick / 30
        f.angle, f.dx, f.dz = -81*sign, .6*sign, -.8*sign
        Profile.sample(layer, state, f, function(e, u)
            count = count + 1
            assert(u > 0 and u <= 1 and e.life > 0)
            assert(e.x*f.dx + e.z*f.dz < 0, "emit behind the registered liquid core")
            rises(e)
            if layer == C.tail then
                assert(math.abs(e.angle - f.angle) <= 4 and e.life <= layer.lifetime)
                assert(math.max(layer.spacing*size, speed/layer.rate) < layer.curve[1][2]*size,
                    "leave enough overlap between painted wisps")
            else
                assert(math.abs(e.vx*f.dx + e.vz*f.dz) < .00001, "free particles drift sideways")
                if layer == C.dust then
                    assert(e.life <= layer.lifetime and (e.tile == 0 or e.tile == 1))
                    seen[e.tile] = true
                else
                    assert(e.anim == "scales" and e.finish_scale < 1 and e.spin)
                end
            end
        end)
    end
    assert(count <= layer.rate)
    return count
end

for _, layer in ipairs({C.tail, C.dust, C.details[1]}) do
    assert(flight(layer, 1, 0) == 0)
    assert(flight(layer, 1, 17) > 0)
    assert(flight(layer, 1, 95) > 0)
    assert(flight(layer, 5, 95) > 0)
end
assert(seen[0] and seen[1], "use both dew and fine pollen tiles")

-- The shared contact renderer only calls this burst for a confirmed heal.
local burst, airborne = {}, {}
C.burst({detail = 1, size = 1}, random, function(o) burst[#burst+1] = o end)
local ring = burst[1]
assert(ring.anim == "ring" and ring.ground and not ring.x and not ring.z)
assert(math.abs(ring.depth*94-282)<.001, "do not project the healing ring twice")
assert(not ring.vx and not ring.vz and ring.alpha < 1 and ring.finish_scale > 1)
assert(ring.life > .2 and ring.delay < .2)
for i = 2, #burst do
    local p = burst[i]
    assert(not p.ground and p.delay >= 3/30 and p.life > .2 and p.finish_scale < 1)
    rises(p)
    airborne[p.anim] = true
end
assert(airborne.dew and airborne.pollen and airborne.scales)
