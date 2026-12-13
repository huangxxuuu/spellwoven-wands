-- Execute the real field prefabs, compiler, executor, selection and native
-- damage dispatch. Replace engine tasks, rendering and physical motion only.
local now,dedicated=0,true
local made,tasks,targets,spawned={},{},{},{}
local function noop() end
FRAMES=1/30;DEGREES=math.pi/180
ANIM_ORIENTATION={OnGround=1,BillBoard=2}
GetTime=function() return now end
TheNet={IsDedicated=function() return dedicated end}
TheSim={FindEntities=function() return targets end}
local function net()
    local n=0
    return {set=function(_,v) n=v end,value=function() return n end}
end
net_float=net;net_tinybyte=net
CreateEntity=function()
    local e={GUID=#made+1,x=0,y=0,z=0,size=1,components={},tags={},events={}}
    made[#made+1]=e
    e.entity=setmetatable({IsVisible=function() return true end,AddNetwork=function() e.network=true end},{__index=function() return noop end})
    e.Transform={
        GetWorldPosition=function() return e.x,e.y,e.z end,
        SetPosition=function(_,x,y,z) e.x,e.y,e.z=x,y,z end,
        GetScale=function() return e.size,e.size,e.size end,
        SetScale=function(_,scale) e.size=scale end,
        SetRotation=function(_,a) e.angle=a end}
    e.AnimState=setmetatable({
        PlayAnimation=function(_,clip) e.clip=clip end,
        SetScale=function(_,w,h) e.w,e.h=w,h end,
        GetCurrentAnimationTime=function() return e.time or 0 end,
        GetCurrentAnimationLength=function() return .4 end,
    },{__index=function() return noop end})
    function e:Show() self.shown=true end
    function e:Hide() self.shown=false end
    function e:IsValid() return not self.removed end
    function e:HasTag(tag) return self.tags[tag] end
    function e:AddTag(tag) self.tags[tag]=true end
    function e:GetDistanceSqToPoint(x,y,z) return (x-self.x)^2+(z-self.z)^2 end
    function e:GetPhysicsRadius() return .1 end
    e.SetPhysicsRadiusOverride=noop
    e.RemoveEventCallback=noop
    function e:ListenForEvent(event,fn,source)
        local list=(source or self).events
        list[event]=list[event] or {}
        table.insert(list[event],{self,fn})
    end
    function e:PushEvent(event)
        for _,listener in ipairs(self.events[event] or {}) do
            if listener[1]:IsValid() then listener[2](self) end
        end
    end
    function e:Remove()
        assert(not self.removed)
        self:PushEvent("onremove");self.removed=true
    end
    function e:DoTaskInTime(delay,fn)
        local task={at=now+delay,e=self,fn=fn,Cancel=function(t) t.cancelled=true end}
        tasks[#tasks+1]=task
        return task
    end
    function e:DoPeriodicTask(period,fn,delay)
        local task=self:DoTaskInTime(delay or period,fn);task.period=period;return task
    end
    return e
end
TheWorld=CreateEntity();TheWorld.ismastersim=true
TheWorld.Map={IsPassableAtPoint=function() return true end}
local function advance(delta)
    local until_time=now+delta
    while true do
        local next_task
        for _,task in ipairs(tasks) do
            if not task.cancelled and task.e:IsValid() and task.at<=until_time+1e-7
                and (not next_task or task.at<next_task.at) then next_task=task end
        end
        if not next_task then break end
        now=next_task.at
        if next_task.period then next_task.at=now+next_task.period else next_task.cancelled=true end
        next_task.fn(next_task.e)
    end
    now=until_time
end
Asset=noop;MakeProjectilePhysics=noop
Prefab=function(name,fn) return {name=name,fn=fn} end
package.loaded["nw/field_motion"]={start=function(inst,_,p,dx,dz)
    if p.speed>0 then inst._nw_motion={dx=dx,dz=dz} end
end}
local prefabs={}
for _,entry in ipairs({dofile("mod/scripts/prefabs/nw_cross_fields.lua")}) do prefabs[entry.name]=entry.fn end
SpawnPrefab=function(name)
    local e=assert(prefabs[name],name)()
    spawned[name]=e;return e
end
local Compiler=require("nw/compiler")
local Executor=require("nw/executor")
local Limits=require("nw/entity_limits")
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." ~= "..tostring(b)) end
local function actor(x,z)
    local e=CreateEntity()
    e.x=x;e.z=z;e:AddTag("hostile")
    local h={currenthealth=500,IsDead=function() return false end}
    e.components.health=h
    e.components.combat={CanBeAttacked=function() return true end,CanTarget=function() return true end,GetAttacked=function(_,source,n)
        e.attacker=source;h.currenthealth=h.currenthealth-n;e.hits=(e.hits or 0)+1
    end}
    e.components.freezable={AddColdness=function(_,n) e.cold=(e.cold or 0)+n end,SpawnShatterFX=noop}
    return e
end
local owner=actor(8,0);owner:AddTag("player")
local recorded=0
owner.components.nw_spelljournal={RecordDamage=function(_,id,n)
    assert(id=="death_cross");recorded=recorded+n
end}
local function cast(...)
    local ids={...}
    local w=require("nw/generator").starter()
    w.stats.mana_max=800;w.cards={}
    for i,id in ipairs(ids) do w.cards[i]={spell_id=id,card_uid=tostring(i)} end
    w.runtime=Compiler.initial(w.cards,w.stats,1)
    local plan=assert(Compiler.compile(w))
    assert(Executor.execute(plan,owner,0,0,1,0,1.4,{x=12,z=0}))
    local e=assert(spawned["nw_"..ids[#ids]])
    assert(e.x==8 and Limits.owner_used(owner,"fields")==1)
    return e
end
local centre,tip,side,off,corner=actor(8,0),actor(11.5,.5),actor(8.5,-3.5),actor(8.51,.51),actor(11.51,0)
targets={centre,tip,side,off,corner,owner}
local before=#made
local cross=cast("death_cross")
assert(#made==before+1 and cross.network,"dedicated server must skip local rendering")
advance(1.09);assert(not centre.hits and not spawned.nw_death_cross_burst)
advance(.01)
for _,e in ipairs({centre,tip,side}) do
    assert(e.hits==1 and e.attacker==owner);near(e.components.health.currenthealth,448)
end
assert(not off.hits and not corner.hits and owner.hits==1 and recorded==208)
assert(not cross:IsValid() and Limits.stats("fields")==0 and spawned.nw_death_cross_burst:IsValid())
advance(.33);assert(not spawned.nw_death_cross_burst:IsValid())
local moved=actor(16,.5)
targets={moved,centre}
cross=cast("speed_up","short_life","giant_shot","death_cross")
assert(cross._nw_motion);near(cross._nw_radius:value(),5.25);near(cross._nw_width:value(),.75)
cross.Transform:SetPosition(13,0,0)
advance(.54);assert(not moved.hits)
advance(.01);assert(moved.hits==1 and centre.hits==2)
local function fire(x)
    local e=CreateEntity();e.x=x;e:AddTag("structure");e.burning=true
    e.components.burnable={IsBurning=function() return e.burning end,IsSmoldering=function() return e.smolder end,
        Extinguish=function() e.burning=false end,SmotherSmolder=function() e.smolder=false end}
    return e
end
local nearfire,farfire=fire(11),fire(11.01)
targets={centre,nearfire,farfire,owner}
local ice=cast("freeze_field")
advance(.49);assert(not centre.cold and nearfire.burning)
advance(.01);near(centre.cold,.45);assert(not nearfire.burning and farfire.burning)
nearfire.smolder=true
advance(1);near(centre.cold,.9);assert(not nearfire.smolder)
advance(1);near(centre.cold,1.35);assert(not owner.cold and ice._nw_pulse:value()==3)
advance(.5);assert(not ice:IsValid() and Limits.stats("fields")==0)
nearfire.burning=true
ice=cast("target_hostile","speed_up","freeze_field")
assert(ice._nw_motion.pass_creatures)
advance(.5);near(centre.cold,1.8);assert(nearfire.burning)
owner:PushEvent("ms_becameghost");advance(3);near(centre.cold,1.8);assert(Limits.stats("fields")==0)
cross=cast("death_cross");local previous=spawned.nw_death_cross_burst
cross:Remove();advance(2);assert(previous==spawned.nw_death_cross_burst and Limits.stats("fields")==0)

-- Client sees the same two axes after fields arrive in separate updates.
dedicated=false;TheWorld.ismastersim=false
before=#made
local replica=SpawnPrefab("nw_death_cross")
assert(not replica.Launch)
replica._nw_radius:set(7);advance(.04);assert(#made==before+1)
replica._nw_width:set(1);advance(.04)
local a,b=made[before+2],made[before+3]
assert(a:IsValid() and b:IsValid() and a.angle==0 and b.angle==90 and not a.network and not b.network)
near(a.w,14);near(b.h,2*.29)
replica:Remove();assert(not a:IsValid() and not b:IsValid() and not TheWorld._nw_trail_budget)
print("cross fields: compiler, executor, timing, filter, scale, attribution, union, removal and client cleanup")
