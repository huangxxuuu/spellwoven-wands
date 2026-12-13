local Profile = require("nw/flight_vfx_profile")
local C = require("nw/frost_vfx")
assert(C.id == "frost" and C.pierce and not C.staged and not C.ground and not C.details)
assert(C.directions == 128 and C.head_frames == 8 and not C.core and C.head_scale == .532)

-- A pale seam, a cooler dense patch and a low-contrast wisp. No channel
-- exceeds the painted highlight, even in the brightest light bank.
local leading, cool, wisp = C.tail.colour[1][2], false, false
for _, knot in ipairs(C.tail.colour) do
    local t, rgb = knot[1], knot[2]
    assert(0 < rgb[1] and rgb[1] <= rgb[2] and rgb[2] <= rgb[3] and rgb[3] <= 1)
    if t > 0 and t < .4 and rgb[1] < .55 and rgb[4] > .5 then cool = true end
    if t > .65 and t < 1 and rgb[1] > .7 and rgb[4] < .2 then wisp = true end
end
assert(leading[1] > .7 and cool and wisp)
local peak = C.dust.curve[2]
assert(peak[2] >= .3 and peak[2] < C.dust.spacing*.6/C.head_scale and peak[4] >= 1,
    "the large diamond needs a readable rim and room between neighbours")

local rng, seen = {}, {}
local function random() return Profile.random(rng, 211) end
local simulation_random = math.random
math.random = function() error("flight art consumed simulation RNG") end
for _, layer in ipairs({C.tail, C.dust}) do
    assert(layer.uv_cols == 4 and layer.colour[#layer.colour][2][4] == 0)
    assert(layer.shader == "shaders/vfx_particle.ksh")
    for _, size in ipairs({1, 5, 7.5}) do
        for _, speed in ipairs({0, 21, 95}) do
            local state, count = {random = random}, 0
            local f = {size = size, speed = speed, distance = speed/30, height = .03}
            for i = 1, 30 do
                local sign = i < 16 and 1 or -1
                f.dx, f.dz, f.angle = .8 * sign, -.6 * sign, i * 11
                Profile.sample(layer, state, f, function(p, u)
                    count = count + 1
                    assert(u > 0 and u <= 1 and not p.ground)
                    assert(p.tile >= 0 and p.tile < layer.uv_cols and p.tile % 1 == 0)
                    seen[layer.texture..p.tile] = true
                    assert(p.x*f.dx + p.z*f.dz < 0 and p.life <= layer.lifetime)
                    assert(p.vy < 0 and f.height + p.y + p.vy*p.life >= -1e-6)
                    if layer == C.tail then
                        assert(p.vy >= -.45 and p.vy <= -.25 and p.life >= .24*C.head_scale and p.life <= .34*C.head_scale)
                        assert(p.angle == f.angle, "wisps use the projected tangent")
                        local back = -(p.x*f.dx + p.z*f.dz) / size
                        assert(back < C.head_length/3, "start mist inside the rear facets")
                        assert(math.max(layer.spacing*size, speed/layer.rate) < layer.curve[1][2]*size)
                    else
                        assert(p.life >= .28*C.head_scale and p.life <= .42*C.head_scale)
                        assert(math.abs(p.vx*f.dx + p.vz*f.dz) < 1e-6, "ice drifts across the path")
                    end
                end)
            end
            assert((count == 0) == (speed == 0) and count <= layer.rate)
        end
    end
    for i = 0, 3 do assert(seen[layer.texture..i]) end
end

for _, detail in ipairs({0, 1}) do
    local f = {size = 5, dx = -.8, dz = .6, angle = 31, detail = detail}
    local forward, back = 0, 0
    C.burst(f, random, function(p)
        assert(not p.ground and p.anim:find("^shard_") and p.finish_scale < 1)
        assert(p.life > .2 and p.vy*p.life - .5*p.gravity*p.life^2 < 0)
        if p.vx*f.dx + p.vz*f.dz > 0 then forward = forward + 1 else back = back + 1 end
    end)
    assert(forward == 2 and back == (detail == 1 and 0 or 2))
end
math.random = simulation_random

-- Drive the real compiler, contact ordering, native cold application and
-- payload clocks. Capture only what would cross the network as a visual cue.
local P = require("nw/projectiles")
local Compiler = require("nw/compiler")
local function noop() end
local function yes() return true end
local function no() return false end
local owner = {IsValid = yes, components = {combat = {CanTarget = yes, IsAlly = no}}}
local candidates, cues, releases
DEGREES = math.pi / 180
TheWorld = {Map = {IsPassableAtPoint = yes}}
TheSim = {FindEntities = function() return candidates end}
SpawnPrefab = function(name)
    assert(name == "nw_elemental_hit_fx")
    local cue = {}
    cue.Transform = {SetPosition = function(_, x, y, z) cue.x = x end}
    cue.SetImpact = function(_, id, height, size, heading, detail)
        assert(id == "frost" and height == 1.1 and size == 1 and heading == 0)
        cue.detail = detail
    end
    cues[#cues+1] = cue
    return cue
end

local function target(x, tag)
    local e = {GUID = x*10, IsValid = yes, IsInLimbo = no, cold = 0, burning = true,
        HasTag = function(_, t) return t == tag end, GetPhysicsRadius = function() return .5 end,
        Transform = {GetWorldPosition = function() return x, 0, 0 end}}
    local h = {IsDead = no, currenthealth = 100}
    e.components = {
        health = h, combat = {GetAttacked = function(_, _, damage) h.currenthealth = h.currenthealth - damage end},
        burnable = {IsBurning = yes, Extinguish = function() e.burning = false end},
        freezable = {AddColdness = function(_, n) e.cold = e.cold+n end, SpawnShatterFX = noop},
    }
    if tag == "nw_breakable" then
        e._nw_stored = {p = {id = "payload_egg"}}
        e._nw_break = function() e.broken = true end
    end
    return e
end

local function cast(...)
    candidates, cues, releases = {}, {}, {}
    local w = require("nw/generator").starter()
    w.stats.mana_max, w.cards = 2000, {}
    for i, id in ipairs({...}) do w.cards[i] = {spell_id = id, card_uid = tostring(i)} end
    w.runtime = Compiler.initial(w.cards, w.stats, 51)
    local p = assert(Compiler.compile(w)).blocks[1].projectiles[1]
    assert(p.speed == 21 and p.damage == 8 and p.freeze == .55 and p.lifetime == .8)
    local e = {valid = true, x = 0, Physics = {SetMotorVel = noop}}
    e.Transform = {GetWorldPosition = function() return e.x, 0, 0 end, SetRotation = noop}
    function e:IsValid() return self.valid end
    function e:Remove() self.valid = false end
    e._shot = {owner = owner, p = p, damage = p.damage, speed = p.speed, remaining = p.lifetime,
        x = 0, z = 0, dx = 1, dz = 0, time = 0, age = 0, travelled = 0, hit = {}, height = 1.1,
        hits_left = p.flags.pierce_all and math.huge or p.flags.pierce.hits,
        group = {child = p.payload}, fire = function(x) releases[#releases+1] = x; return true end}
    require("nw/flight").reset(e._shot, 1, 0)
    return e
end

local function sweep(e, distance, ...)
    candidates, e.x = {...}, distance
    P.step(e, distance / 21, {})
end

for _, id in ipairs({"frost", "frost_hit", "frost_timer"}) do
    local e = cast(id, id ~= "frost" and "spark" or nil)
    assert(e._shot.hits_left == 2)
    local a, b, c = target(2), target(4), target(6)
    sweep(e, 7, c, b, a)
    assert(not e.valid and e._shot.hits_left == 0 and #cues == 2)
    assert(cues[1].detail == 1 and cues[2].detail == 0 and cues[1].x < cues[2].x)
    for _, t in ipairs({a, b}) do
        assert(t.components.health.currenthealth == 92 and t.cold == .55 and not t.burning)
    end
    assert(c.cold == 0 and c.burning and c.components.health.currenthealth == 100)
    assert(#releases == (id == "frost" and 0 or id == "frost_hit" and 2 or 1))
    if id == "frost_timer" then assert(releases[1] == cues[2].x) end
end

local e = cast("frost_timer", "spark")
sweep(e, 3, target(2))
assert(e.valid and #cues == 1 and cues[1].detail == 1 and #releases == 0)
sweep(e, 12)
assert(e.valid and #releases == 1 and math.abs(releases[1] - 10.5) < 1e-6)
sweep(e, 17)
assert(not e.valid and #cues == 1 and #releases == 1, "expiry after a pass is silent")

e = cast("pierce_all", "frost_hit", "spark")
sweep(e, 7, target(2), target(4), target(6))
assert(e.valid and #cues == 3 and #releases == 3)
for _, cue in ipairs(cues) do assert(cue.detail == 1) end
sweep(e, 17)
assert(not e.valid and #cues == 3 and #releases == 3)

e = cast("frost")
local egg = target(2, "nw_breakable")
sweep(e, 3, egg)
assert(e.valid and egg.broken and #cues == 1 and cues[1].detail == 1)
e = cast("frost")
sweep(e, 3, target(2, "wall"))
assert(not e.valid and #cues == 1 and cues[1].detail == 0, "a wall can stop the first pass")
e = cast("frost")
sweep(e, 17)
assert(not e.valid and #cues == 0)
