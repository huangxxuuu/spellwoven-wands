-- Exercise the compiler and executor together. The fake electric weapon records
-- base damage before DST's own modifiers; the dedicated lab compares a nightstick.
local Compiler=require("nw/compiler")
local Executor=require("nw/executor")
DEGREES=math.pi/180
Vector3=function(x,y,z) return {x=x,y=y,z=z} end
local landings,spans={},{}
local now,targets,arcs,blasts,carriers=0,{},{},{},{}
GetTime=function() return now end
local tasks={}
TheWorld={DoTaskInTime=function(_,delay,fn) tasks[#tasks+1]={at=now+delay,fn=fn} end}
local function drain()
    while #tasks>0 do local t=table.remove(tasks,1);now=t.at;t.fn() end
end
TheSim={FindEntities=function() return targets end}
local owner={GUID=99,IsValid=function() return true end,components={combat={}}}
function owner.components.combat:CanTarget() return true end
function owner.components.combat:DoAttack(e,weapon,projectile,_,_,range,origin)
    assert(weapon==projectile and range==6)
    arcs[#arcs+1]={e.GUID,weapon.damage,origin.x,origin.z}
    e.components.health.currenthealth=e.components.health.currenthealth-weapon.damage
end
local function target(x,z,y)
    local h={currenthealth=200,IsDead=function(self) return self.currenthealth<=0 end}
    local e={GUID=#targets+1,GetPhysicsRadius=function() return .5 end,components={health=h,combat={}},
        IsValid=function() return true end,IsInLimbo=function() return false end,HasTag=function() return false end,
        Transform={GetWorldPosition=function() return x,y or 0,z end},
        GetPosition=function() return Vector3(x,y or 0,z) end,
        GetDistanceSqToPoint=function(_,px,_,pz) return (px-x)^2+(pz-z)^2 end}
    function e.components.combat:GetAttacked(_,d) h.currenthealth=h.currenthealth-d end
    targets[#targets+1]=e
    return e
end
SpawnPrefab=function(name)
    local fx={}
    fx.Transform={SetPosition=function(_,x,y,z) fx.x=x;fx.y=y;fx.z=z end}
    if name=="nw_arc_fx" then
        fx.components={weapon={SetDamage=function(_,d) fx.damage=d end}}
        function fx:SetSpan(dx,dz,e,dy,lift,hop)
            spans[#spans+1]={dx,dz,e,dy,lift,self.y}
            if hop and not e then landings[#landings+1]={x=self.x+dx,z=self.z+dz} end
        end
    elseif name=="nw_ground_shock_fx" then
        error("an empty hop must not play a native electrocution")
    elseif name=="nw_blast_fx" then
        function fx:SetRadius(r) assert(r==3);blasts[#blasts+1]={self.x,self.z} end
    else
        assert(name=="nw_projectile")
        fx._shot={}
        function fx:Launch(_,p,_,_,_,_,cleanup) self.cleanup=cleanup end
        carriers[#carriers+1]=fx
    end
    return fx
end
local function cast(ids,x,z,no_drain)
    now=now+1
    local w=require("nw/generator").starter()
    w.stats.mana_max=600;w.stats.spread=0;w.cards={}
    for i,id in ipairs(ids) do w.cards[i]={card_uid=tostring(i),spell_id=id} end
    w.runtime=Compiler.initial(w.cards,w.stats,1)
    local plan=assert(Compiler.compile(w))
    assert(Executor.execute(plan,owner,x,z,1,0))
    if not no_drain then drain() end
    return plan
end
target(-1,0)
for x=6,30,6 do target(x,0) end
local plan=cast({"chain","arrow"},0,0)
assert(plan.mana_spent==24 and plan.projectile_count==1 and #carriers==0 and #arcs==4)
for i,arc in ipairs(arcs) do
    assert(arc[1]==i+1 and arc[2]==(i==1 and 19 or 12) and arc[3]==6*(i-1))
end
targets={};arcs={}
local random=math.random
math.random=function() return .5 end
landings={}
local distant=target(6.01,0);cast({"chain"},0,0)
assert(#arcs==1 and arcs[1][2]==12 and distant.components.health.currenthealth==188)
assert(#landings==3 and landings[1].x==6 and Executor.stats()==0)
targets={};arcs={};landings={};spans={}
math.random=function() return 1 end
cast({"chain"},0,0)
assert(#landings==4 and #spans==4)
for hop,span in ipairs(spans) do
    assert(math.abs(math.atan2(span[2],span[1])/DEGREES-(hop==1 and 45 or 85))<.001)
    assert(math.abs(span[1]^2+span[2]^2-36)<.001 and span[3]==nil)
end
math.random=random
targets={};local single=target(1,0);cast({"chain"},0,0)
assert(#arcs==1 and single.components.health.currenthealth==181)
targets={};arcs={};local closest=target(11,0);local hit=target(12,0)
cast({"pierce","arrow_hit","chain"},0,0)
local carrier=carriers[1]
carrier._shot.fire(11,0,1,0,hit);drain()
assert(arcs[1][1]==hit.GUID and arcs[2][1]==closest.GUID)
hit.components.health.currenthealth=0
carrier._shot.fire(11,0,1,0,hit);drain()
assert(#arcs==3 and arcs[3][1]==closest.GUID)
carrier.cleanup();assert(Executor.stats()==0)
-- Explosion is now a modifier and cannot be emitted as an instant payload.
local p=cast({"explosion","arrow"},0,0)
assert(p.projectile_count==1 and p.blocks[1].projectiles[1].flags.explosive_hit)
carriers[#carriers].cleanup()
p=cast({"arrow_timer","explosion"},0,0)
assert(#p.blocks[2].projectiles==0)
carriers[#carriers].cleanup()
assert(Executor.stats()==0)
-- Each chain hop starts at the previous contact, including elevated targets.
targets={};arcs={};spans={}
target(6,0,2);target(12,0,4);cast({"chain"},0,0)
assert(spans[1][4]==2 and spans[1][6]==.75)
assert(spans[2][4]==2 and spans[2][6]==2.75)
-- A cloud passes its real root height and its billboard lift independently.
targets={};spans={};local airborne=target(3,4,2)
GetCombatFxSize=function() return 1,"med","high" end
require("nw/expanded_hits").electric(owner,airborne,0,0,7,nil,true,0,2.2)
assert(spans[1][4]==3.75 and spans[1][5]==2.2 and spans[1][6]==0)
assert(airborne.components.health.currenthealth==193,"height correction does not change damage")
print("instant spells: lightning target priority, 3D hop heights, separate cloud lift and unchanged damage")

-- Each damage application is delayed along with its visual, with no fifth flash.
targets={};arcs={};landings={};spans={}
for x=6,30,6 do target(x,0) end
cast({"chain"},0,0,true)
assert(#arcs==1 and #spans==1 and #tasks==1)
local started=now
for i=2,4 do
    local pending=table.remove(tasks,1)
    assert(math.abs(pending.at-(started+(i-1)*.15))<1e-6)
    assert(#arcs==i-1)
    now=pending.at;pending.fn()
    assert(#arcs==i and #spans==i)
end
assert(#tasks==0 and #landings==0 and targets[5].components.health.currenthealth==200)
-- Pending hops must stop when the caster disappears, without touching targets.
targets={};arcs={};spans={}
for x=6,24,6 do target(x,0) end
cast({"chain"},0,0,true)
owner.IsValid=function() return false end
drain();assert(#arcs==1 and #tasks==0)
owner.IsValid=function() return true end
