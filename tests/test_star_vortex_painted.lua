local C = require("nw/star_vortex_vfx")
local Profile = require("nw/flight_vfx_profile")
local Compiler = require("nw/compiler")
local Flight = require("nw/flight")
local function near(a, b) return math.abs(a-b) < 1e-6 end
local function noop() end
DEGREES = math.pi/180

local wand = require("nw/generator").starter()
wand.stats.mana_max = 500
wand.cards = {{spell_id="star_vortex", card_uid="stars"}}
wand.runtime = Compiler.initial(wand.cards, wand.stats, 31)
local p = assert(Compiler.compile(wand)).blocks[1].projectiles[1]
assert(p.count==4 and p.damage==11 and p.speed==11 and p.lifetime==1.25)
assert(p.flags.spiral.frequency==1.3 and p.flags.spiral.amplitude==.9)
assert(C.bank=="nw_star_vortex" and C.head_frames==24 and C.core=="core_glow")
assert(not C.ground and not C.staged and not C.join)
assert(C.tail.uv_cols==2 and C.dust.uv_cols==4 and C.tail.drag==0)
local length = p.speed*C.tail.lifetime/C.head_length
assert(length>=2.5 and length<=3)

-- Local children often use the intervening GUIDs. The four stars should
-- still show four different angles, covering all three ink drawings.
for seed=0,2 do
    local pool = {}
    for volley=1,4 do
        local angles, art = {}, {}
        for i=1,4 do
            local guid = seed + 12*volley + 3*i
            local n = C.head_phase(guid, pool)
            assert(C.head_phase(guid)==seed*2)
            assert(n>=0 and n<24 and not angles[n%6])
            angles[n%6], art[math.floor(n/2)%3] = true, true
        end
        assert(art[0] and art[1] and art[2])
    end
end

local rng = {}
local function random() return Profile.random(rng, 7921) end
local sim_random = math.random
math.random = function() error("visuals consumed simulation RNG") end
local stub = {Transform={SetRotation=noop}, Physics={SetMotorVel=noop}}
local seen, min_speed, max_speed = {}, math.huge, 0
for i, angle in ipairs(p.angles) do
    assert(angle==(i-1)*90)
    for _, size in ipairs({1, 5, 7.5}) do
        local s = {p=p, speed=p.speed, age=0}
        Flight.reset(s, math.cos(DEGREES*angle), math.sin(DEGREES*angle))
        local f = {size=size, height=.7, angle=-angle, distance=0}
        local flash = C.launch(f)
        assert(flash.anim=="launch_star" and not flash.ground and flash.life<.1)
        assert(1-(1-flash.alpha)^4 < .7)
        local sampler = {random=random}
        Profile.sample(C.tail, sampler, f, function() error("stationary ribbon") end)
        local samples, expected = 0, 0
        for tick=1,37 do
            s.age = tick/30
            Flight.steer(stub, s, 1/30)
            f.speed, f.distance = s.motor_speed, s.motor_speed/30
            f.dx, f.dz, f.angle = s.dx, s.dz, s.motor_angle
            min_speed, max_speed = math.min(min_speed,f.speed), math.max(max_speed,f.speed)
            local gap = math.max(C.tail.spacing*size, f.speed/C.tail.rate)
            expected = expected + f.distance/gap
            Profile.sample(C.tail, sampler, f, function(o, u)
                samples = samples+1
                assert(u>0 and u<=1 and not o.ground)
                assert(not o.x and not o.z and not o.vx and not o.vz and not o.spin)
                assert(near(o.angle-f.angle,180) and (o.tile==0 or o.tile==1))
                assert(gap < .5*C.tail.curve[1][2]*size)
                seen["ribbon"..o.tile] = true
            end)
            assert(samples==math.floor(expected+1e-6))
            local o = C.dust.spawn(f, random)
            assert(not o.ground and o.life<=C.dust.lifetime)
            assert(near(o.x*f.dx+o.z*f.dz,0) and near(o.vx*f.dx+o.vz*f.dz,0))
            assert(o.vx*o.x+o.vz*o.z>0)
            seen[o.tile] = true
            local arc = C.details[1].spawn(f, random)
            assert(arc.anim=="swirl_arc" and not arc.ground and arc.life<C.tail.lifetime)
        end
    end
end
assert(min_speed<1 and max_speed>13, "exercise the cusp and the long outward arc")
assert(seen.ribbon0 and seen.ribbon1 and seen[0] and seen[1] and seen[2] and seen[3])
local pieces = {}
C.burst({angle=0, size=1, dx=1, dz=0}, random, function(o)
    assert(o.delay+o.life<=C.impact_life and not o.ground and o.finish_scale<1)
    pieces[o.anim] = o.vz
end)
assert(pieces.mote_large*pieces.fleck_long<0)
math.random = sim_random

-- Feed the server a swept contact and an unopposed expiry. Only the
-- collision should issue a client cue, at the first touch of the radii.
local Projectiles = require("nw/projectiles")
local function yes() return true end
local function no() return false end
local targets, cues = {}, {}
TheWorld = {Map={IsPassableAtPoint=yes}}
TheSim = {FindEntities=function() return targets end}
SpawnPrefab = function(name)
    assert(name=="nw_elemental_hit_fx")
    local fx = {}
    fx.Transform = {SetPosition=function(_, x, y, z) fx.x,fx.z=x,z end}
    fx.SetImpact = function(_, id, height, scale, heading, detail)
        assert(id==C.id and height==.7 and scale==1 and heading==0 and detail==0)
        cues[#cues+1] = fx
    end
    return fx
end
local function target(x)
    local h = {IsDead=no, currenthealth=100}
    return {GUID=100+x, IsValid=yes, IsInLimbo=no, HasTag=no, GetPhysicsRadius=function() return .5 end,
        Transform={GetWorldPosition=function() return x,0,0 end},
        components={health=h, combat={CanTarget=yes, IsAlly=no,
            GetAttacked=function(_, _, damage) h.currenthealth=h.currenthealth-damage end}}}
end
local function fly(time)
    local inst = {valid=true, Physics={SetMotorVel=noop},
        Transform={GetWorldPosition=function() return 3,0,0 end, SetRotation=noop}}
    function inst:IsValid() return self.valid end
    function inst:Remove() self.valid=false end
    inst._shot = {p=p, owner=target(0), speed=p.speed, damage=p.damage, remaining=p.lifetime,
        x=0, z=0, dx=1, dz=0, age=0, time=0, travelled=0, hit={}, height=.7, group={}}
    Projectiles.step(inst, time, {})
    assert(not inst.valid)
end
fly(p.lifetime)
assert(#cues==0)
targets[1] = target(2)
fly(.28)
assert(#cues==1 and near(cues[1].x, 2-.5-require("nw/projectile_size").radius(p, .28)))
assert(cues[1].z==0 and targets[1].components.health.currenthealth==89)
