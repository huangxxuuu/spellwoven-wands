local Profile = require("nw/flight_vfx_profile")
local C = require("nw/glass_disc_vfx")
local native = require("nw/constants/native").elemental.profiles
local function near(a, b) return math.abs(a-b) < .000001 end
assert(C.id=="glass_disc" and C.bank=="nw_glass_disc" and C.head_frames==24)
assert(C.pierce and not C.staged and not C.ground and not C.launch)
assert(C.path and C.tail.uv_cols==1 and C.dust.uv_cols==4)
assert(C.extra[1].follow and C.extra[3].spacing==C.tail.spacing)
assert(C.tail.particles >= math.ceil(C.tail.rate*(C.tail.lifetime+.2)))
assert(not native.swapper.head and native.swapper.trail==false)
local rng, seen = {}, {}
local function random() return Profile.random(rng, 871) end
local simulation_random = math.random
math.random = function() error("visuals used gameplay RNG") end
FRAMES=1/30
TheCamera={heading=0,pitch=35}
for _, size in ipairs({1, 5, 7.5}) do
    for _, speed in ipairs({0, 18, 95}) do
        local s={config=C,seed=871,scale=size,dt=FRAMES,tick=FRAMES,x=0,y=.7,z=0,
            sources={},parts={},inst={},emitter={age_phase=function(phase) return phase,.21 end}}
        for i,layer in ipairs({C.tail,C.dust,unpack(C.extra)}) do
            s.sources[i]={phase=i,layer=layer,random=random}
        end
        s.sources[2].emit=function(p,u)
            assert(u>0 and u<=1 and p.life<=C.dust.lifetime)
            seen[p.tile]=true
        end
        C.path.step(s,false,0,0,0)
        local count,last=0
        for i=1,30 do
            local dx=(i<16 and 1 or -1)*speed*FRAMES
            s.time,s.x=i*FRAMES,s.x+dx
            C.path.step(s,true,dx,0,math.abs(dx))
            C.path.emit(s,function(_,p)
                if p.edge then
                    if last then
                        assert(near(last.edge,-p.edge) and near(last.u,p.u) and near(last.lifetime,p.lifetime))
                        assert(near(last.x,p.x) and near(last.z,-p.z))
                        last=nil
                    else last=p end
                    count=count+1
                end
            end)
        end
        assert(not last and (count==0)==(speed==0))
    end
end
for i=0,3 do assert(seen[i]) end
for detail=0,2 do
    local f = {angle=-180, dx=-1, dz=0, size=1, detail=detail}
    local n = 0
    C.burst(f, random, function(p)
        assert(not p.ground and p.anim:find("^shard_") and p.finish_scale<1 and p.delay>0)
        n = n+1
    end)
    assert(n==(detail==0 and 3 or 0), "only the terminal hit shatters the blade")
    if detail==2 then
        local o = C.turn(f)
        assert(o.anim=="return_arc" and o.angle==f.angle and not o.ground)
        assert(not o.x and not o.z and o.life<C.impact_life and o.finish_scale>1)
    end
end
math.random = simulation_random

-- Run the real compiler, steering and swept collision path. Record only the
-- cues published by the server. A delayed simulation step turns at its actual
-- endpoint rather than at a predicted position at the nominal return delay.
local Projectiles = require("nw/projectiles")
local Compiler = require("nw/compiler")
local function noop() end
local function yes() return true end
local function no() return false end
local candidates, cues
DEGREES = math.pi / 180
TheWorld = {Map={IsPassableAtPoint=yes}}
TheSim = {FindEntities=function() return candidates end}
SpawnPrefab = function(name)
    assert(name=="nw_elemental_hit_fx")
    local fx = {}
    fx.Transform = {SetPosition=function(_, x, y, z) fx.x, fx.z = x, z end}
    fx.SetImpact = function(_, id, height, size, heading, detail)
        assert(id=="glass_disc" and height==.7 and size==1)
        fx.detail, fx.heading = detail, heading
    end
    cues[#cues+1] = fx
    return fx
end
local function target(x, wall)
    local e = {GUID=x*10, IsValid=yes, IsInLimbo=no, GetPhysicsRadius=function() return .5 end,
        HasTag=function(_, tag) return wall and tag=="wall" or false end,
        Transform={GetWorldPosition=function() return x, 0, 0 end}}
    local health = {IsDead=no, currenthealth=100}
    e.components = {health=health, combat={CanTarget=yes, IsAlly=no,
        GetAttacked=function(_, _, damage) health.currenthealth=health.currenthealth-damage end}}
    return e
end
local owner = target(0)
local function cast(all)
    cues = {}
    local wand = require("nw/generator").starter()
    wand.stats.mana_max, wand.cards = 2000, {}
    if all then wand.cards[1] = {spell_id="pierce_all", card_uid="passes"} end
    wand.cards[#wand.cards+1] = {spell_id="glass_disc", card_uid="blade"}
    wand.runtime = Compiler.initial(wand.cards, wand.stats, 71)
    local shots = assert(Compiler.compile(wand)).blocks[1].projectiles
    local p = shots[1]
    assert(#shots==1 and p.speed==18 and p.damage==27 and p.lifetime==1.05)
    assert(p.flags.returning and (all and p.flags.pierce_all or p.flags.pierce.hits==2))
    local inst = {valid=true, x=0, Physics={SetMotorVel=noop}}
    inst.Transform = {GetWorldPosition=function() return inst.x, 0, 0 end, SetRotation=noop}
    function inst:IsValid() return self.valid end
    function inst:Remove() self.valid=false end
    inst._shot = {owner=owner, p=p, damage=p.damage, speed=p.speed, remaining=p.lifetime,
        x=0, z=0, dx=1, dz=0, time=0, age=0, travelled=0, hit={}, height=.7, group={},
        hits_left=all and math.huge or p.flags.pierce.hits}
    require("nw/flight").reset(inst._shot, 1, 0)
    return inst
end
local function step(inst, time, x, ...)
    inst.x, candidates = x, {...}
    Projectiles.step(inst, time, {})
end

local inst, a, b = cast(), target(2), target(5.7)
step(inst, 1/6, 3, owner, a)
assert(inst.valid and inst._shot.hits_left==1 and #cues==1 and cues[1].detail==1)
assert(near(cues[1].heading, 0) and a.components.health.currenthealth==73)
step(inst, .39, 7.02)
assert(not inst._shot.reversed and #cues==1)
step(inst, .46, 8.28)
assert(inst.valid and inst._shot.reversed and inst._shot.hits_left==1)
assert(#cues==2 and cues[2].detail==2 and near(cues[2].x, 8.28) and near(cues[2].z, 0))
assert(near(math.cos(cues[2].heading), -1))
step(inst, .65, 4.86, b)
assert(not inst.valid and #cues==3 and cues[3].detail==0 and near(math.cos(cues[3].heading), -1))
assert(b.components.health.currenthealth==73 and owner.components.health.currenthealth==100)

inst = cast()
step(inst, .3, 5.4, target(4), target(2))
assert(not inst.valid and #cues==2 and cues[1].detail==1 and cues[2].detail==0)
assert(cues[1].x<cues[2].x and not inst._shot.reversed)
inst = cast()
step(inst, .2, 3.6, target(2,true))
assert(not inst.valid and #cues==1 and cues[1].detail==0)
inst = cast()
step(inst, .4, 7.2)
step(inst, .8, 0, owner)
step(inst, 1.06, -4.68)
assert(not inst.valid and #cues==1 and cues[1].detail==2, "a missed return cannot shatter")
assert(owner.components.health.currenthealth==100)
inst = cast(true)
step(inst, .37, 6.66, target(2), target(4), target(6))
assert(inst.valid and #cues==3)
for _, cue in ipairs(cues) do assert(cue.detail==1) end
