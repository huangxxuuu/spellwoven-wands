FRAMES, DEGREES = 1/30, math.pi/180
local C = require("nw/tri_electric_vfx")
local Profile = require("nw/flight_vfx_profile")
local Compiler = require("nw/compiler")
local function yes() return true end
local function no() return false end
local function noop() end
local function near(a,b) return math.abs(a-b)<.000001 end

local wand = require("nw/generator").starter()
wand.stats.mana_max = 500
wand.cards = {{spell_id="tri_electric", card_uid="orbs"}}
wand.runtime = Compiler.initial(wand.cards, wand.stats, 77)
local p = assert(Compiler.compile(wand)).blocks[1].projectiles[1]
assert(p.count==3 and p.speed==13 and p.lifetime==.68 and p.damage==8)
assert(p.angles[1]==-16 and p.angles[2]==0 and p.angles[3]==16)
assert(C.head_frames==6 and C.symbol_tint.core_glow[4]==.45 and not C.ground and not C.staged)
assert(C.tail.uv_cols==4 and C.dust.uv_cols==4 and C.tail.drag==0)
assert(C.tail.lifetime>=.12 and C.tail.lifetime<=.18)
local widths = p.speed*C.tail.lifetime/C.head_length
assert(widths>=2 and widths<=2.5)

-- Both normal and client-child-interleaved GUIDs need three simultaneous poses.
local simulation_random = math.random
math.random = function() error("cosmetic sampled simulation RNG") end
for seed=0,2 do
    assert(C.head_phase(seed)==2*seed)
    for _, stride in ipairs({1, 3, 7}) do
        local pool = {}
        for volley=0,2 do
            local faces = {}
            for i=0,2 do
                local n = C.head_phase(seed+(3*volley+i)*stride,pool)
                assert(n%2==0 and n>=0 and n<C.head_frames and not faces[n])
                faces[n] = true
            end
        end
    end
end

local rng, tiles = {}, {}
local function random() return Profile.random(rng, 455) end
for _, angle in ipairs(p.angles) do
    for _, size in ipairs({1, 5, 7.5}) do
        local f = {angle=angle, dx=math.cos(angle*DEGREES), dz=math.sin(angle*DEGREES),
            size=size, speed=p.speed, distance=0}
        local flash = C.launch(f)
        assert(flash.anim=="muzzle_zap" and not flash.ground and flash.life<.08)
        assert(1-(1-flash.alpha)^p.count < .7)
        local sampler, n = {random=random}, 0
        Profile.sample(C.tail,sampler,f,function() error("stationary stroke") end)
        f.distance = p.speed*FRAMES
        for tick=1,20 do
            Profile.sample(C.tail,sampler,f,function(o,u)
                n = n+1
                assert(o.angle==angle and u>0 and u<=1 and not o.ground)
                assert(near(o.x*f.dz-o.z*f.dx,0) and o.x*f.dx+o.z*f.dz<0)
                assert(not o.vx and not o.vz and not o.vy and not o.spin)
            end)
            local spark = C.dust.spawn(f,random)
            assert(spark.life<=C.dust.lifetime and not spark.ground)
            assert(near(spark.x*f.dx+spark.z*f.dz,0))
            assert(spark.x*spark.vx+spark.z*spark.vz>0)
            tiles[spark.tile] = true
        end
        local gap = math.max(C.tail.spacing*size,p.speed/C.tail.rate)
        assert(n==math.floor(20*f.distance/gap+.000001))
        assert(gap<p.speed*C.tail.lifetime)
        local arcs = {}
        C.burst(f,random,function(o)
            assert(o.delay+o.life<=C.impact_life and not o.ground and o.finish_scale<1)
            arcs[o.anim] = o.vz*f.dx-o.vx*f.dz
        end)
        assert(arcs.spark_long*arcs.mote_fork<0)
    end
end
assert(tiles[0] and tiles[1] and tiles[2] and tiles[3])

local Painted = require("nw/flight_vfx")
assert(Painted.by_id.tri_electric==C and C.reserve_stroke)
TheNet = {IsDedicated=no}
TheWorld = {components={ambientlighting={GetVisualAmbientValue=function() return 1 end}}}
TheSim = {GetTickTime=function() return FRAMES end}
math.random = simulation_random

-- Run actual swept collision, Hits.electric and the combat call. The compact
-- painted contact and the existing target arc share one server hit and origin.
local Projectiles = require("nw/projectiles")
local targets, hits, arcs = {}, {}, {}
TheWorld.Map = {IsPassableAtPoint=yes}
TheSim.FindEntities = function() return targets end
SpawnPrefab = function(name)
    local fx = {}
    fx.Transform = {SetPosition=function(_, x, y, z) fx.x, fx.z=x, z end}
    if name=="nw_elemental_hit_fx" then
        function fx:SetImpact(id, height, size, heading, detail)
            assert(id==C.id and height==.7 and size==1 and heading==0 and detail==0)
            hits[#hits+1] = self
        end
    else
        assert(name=="nw_arc_fx", name)
        fx.components = {weapon={SetDamage=function(_, damage) fx.damage=damage end}}
        function fx:SetSpan(dx, dz, victim)
            assert(victim==targets[1] and near(self.x+dx,2) and near(self.z+dz,0))
            arcs[#arcs+1] = self
        end
    end
    return fx
end
local function target(x)
    return {GUID=100+x, IsValid=yes, IsInLimbo=no, HasTag=no, GetPhysicsRadius=function() return .5 end,
        Transform={GetWorldPosition=function() return x,0,0 end},
        components={health={currenthealth=100,IsDead=no},combat={CanTarget=yes,IsAlly=no}}}
end
local owner = target(0)
function owner.components.combat:DoAttack(victim, weapon)
    assert(weapon==arcs[#arcs] and weapon.damage==8)
    local h = victim.components.health
    h.currenthealth = h.currenthealth-weapon.damage
end
local function fly(time)
    local inst = {IsValid=yes,Physics={SetMotorVel=noop},
        Transform={GetWorldPosition=function() return 3,0,0 end,SetRotation=noop}}
    function inst:Remove() self.IsValid=no end
    inst._shot = {owner=owner, p=p, speed=p.speed, damage=p.damage, remaining=p.lifetime,
        x=0, z=0, dx=1, dz=0, age=0, time=0, travelled=0, hit={}, height=.7, group={}}
    Projectiles.step(inst,time,{})
    assert(not inst:IsValid())
end
fly(p.lifetime)
assert(#hits==0 and #arcs==0)
targets[1] = target(2)
for i=1,3 do
    fly(.25)
    assert(#hits==i and #arcs==i and near(hits[i].x,arcs[i].x) and hits[i].z==arcs[i].z)
    assert(targets[1].components.health.currenthealth==100-i*8)
end
