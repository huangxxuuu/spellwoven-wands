local Executor=require("nw/executor")
local Emissions=require("nw/cast_emissions")
local Budget=require("nw/entity_limits")
local Effects=require("nw/spell_effects")
local Compiler=require("nw/compiler")
local max=require("nw/constants/limits").instant_actions
DEGREES=math.pi/180
local created,events={},{}
local owner={userid="return",valid=true,components={},Transform={}}
function owner:IsValid() return self.valid end
function owner:HasTag(tag) return tag=="player" end
function owner.Transform:GetWorldPosition() assert(owner.valid);return 10,0,20 end
function owner.Transform:SetPosition(x,_,z) owner.x,owner.z=x,z end
local limited=0
require("nw/limit_feedback").limited=function() limited=limited+1 end
local fail,throw
function SpawnPrefab(name)
    if name==throw then error("constructor failed") end
    if name==fail or name=="nw_recall_flash" then return end
    local e={name=name,valid=true,callbacks={},Transform={}}
    created[#created+1]=e
    function e.Transform:SetPosition(x,_,z) e.x,e.z=x,z end
    function e:IsValid() return self.valid end
    function e:ListenForEvent(event,fn,source)
        if source then
            events[event]=events[event] or {}
            table.insert(events[event],{self,fn})
        else
            assert(event=="onremove")
            table.insert(self.callbacks,fn)
        end
    end
    function e:Remove()
        assert(self.valid,"duplicate cleanup")
        self.valid=false
        for _,fn in ipairs(self.callbacks) do fn(self) end
    end
    function e:DoTaskInTime(_,fn) self.finish=fn end
    function e:SetDuration(t)
        if throw=="duration" then error("anchor setup failed") end
        self.duration=t
    end
    function e:Launch(caster,p,x,z)
        if throw=="launch" then
            self:ListenForEvent("onremove",function() error("removal callback failed") end)
            error("launch failed")
        elseif throw=="removed" then
            self:Remove()
            error("already removed")
        elseif throw=="detonate" then
            require("nw/expanded_fields").actions.detonate(self,caster,p,x,z)
        end
        self.launched=true
    end
    return e
end
local function run(plan,ctx)
    return Executor.execute(plan,owner,7,8,1,0,0,nil,nil,ctx)
end
local function plan(shots,copies)
    return {projectile_count=1,next_state={rng_state=3},blocks={{projectiles=shots,copies=copies}}}
end
local w=require("nw/generator").starter()
w.stats.capacity,w.stats.mana_max=12,500
w.cards={}
for i=1,12 do w.cards[i]={card_uid=tostring(i),spell_id=i==12 and "flashback" or "repeat_4"} end
w.runtime=Compiler.initial(w.cards,w.stats,42)
local huge=assert(Compiler.compile(w))
assert(huge.projectile_count==4194304)
Budget.configure("fields",25)
local ctx=Emissions.new()
assert(run(huge,ctx))
assert(#created==25 and ctx.instant_actions==25 and Budget.stats("fields")==25)
assert(limited>0 and Budget.stats()==0 and created[1].x==10 and created[1].duration==3)
assert(run(huge,ctx) and #created==25 and ctx.instant_actions==25,"full cap is a successful empty batch")
created[1].finish()
assert(owner.x==10 and owner.z==20 and Budget.stats("fields")==24)
for _,pair in ipairs(events.ms_playerdespawnandmigrate) do
    if pair[1].valid then pair[2]() end
end
assert(Budget.stats("fields")==0)
local recall={id="flashback",kind="instant",components={instant="recall",origin="anchor",timed=true},
    return_delay=3,flags={}}
local egg=plan({recall})
egg.payload_root=true
assert(run(egg,ctx))
local anchor=created[#created]
assert(anchor.x==7 and anchor.z==8,"stored payload origin")
anchor:Remove()

local shot={kind="projectile",id="spark",flags={}}
local before=ctx.instant_actions
for _,mode in ipairs({"nil","error"}) do
    fail=mode=="nil" and "nw_projectile" or nil
    throw=mode=="error" and "nw_projectile" or nil
    local ok,why=run(plan({recall,shot}),ctx)
    assert(not ok and why=="SPAWN_FAILED" and ctx.instant_actions==before)
    assert(not created[#created].valid and Budget.stats("fields")==0 and Budget.stats()==0)
end
throw=nil
fail="nw_return_anchor"
assert(not run(plan({shot,recall}),ctx))
assert(not created[#created].valid and Budget.stats("fields")==0 and Budget.stats()==0)
fail=nil
-- Unstarted anchors have neither a timer nor a player departure listener.
for _,mode in ipairs({"launch","removed","duration"}) do
    throw=mode
    local first=#created+1
    local ok,why=run(plan(mode=="duration" and {recall,shot,recall} or {shot,recall}),ctx)
    assert(not ok and why=="SPAWN_FAILED" and ctx.instant_actions==before)
    for i=first,#created do assert(not created[i].valid and not created[i].finish) end
    assert(Budget.stats("fields")==0 and Budget.stats()==0)
end
-- A field may fail before its synchronous effect starts, or during it.
local command=plan({{id="detonate",kind="field",flags={}},recall})
throw="launch"
assert(not run(command,ctx),"failed field setup cannot spend the cast")
local area=require("nw/field_area")
local apply,calls=area.apply,0
area.apply=function() calls=calls+1;error("interrupted while detonating") end
throw="detonate"
assert(run(command,ctx) and calls==1,"a dispatched detonation cannot be retried for free")
assert(Budget.stats("fields")==0 and ctx.instant_actions==before)
area.apply=apply
throw=nil
local blast={id="explosion",kind="instant",flags={}}
local blasts=0
Effects.blast=function() blasts=blasts+1 end
Budget.configure("fields",0)
ctx=Emissions.new()
assert(run(plan({blast},1e12),ctx) and blasts==max and ctx.instant_actions==max)
assert(run(plan({blast,shot}),ctx))
assert(blasts==max and created[#created].launched,"other categories can still launch")
created[#created]:Remove()

-- The first chain hop may immediately launch another block. Both parents
-- already own their slots, so the child cannot overdraw the shared budget.
local chain={id="chain",kind="instant",event="hit",payload=2,flags={}}
local root=plan({chain,blast})
root.blocks[2]={projectiles={blast}}
ctx.instant_actions=max-2
Effects.chain=function(_,_,_,_,_,_,_,_,fire,finish)
    assert(ctx.instant_actions==max)
    assert(fire(0,0,1,0))
    finish()
end
assert(run(root,ctx) and blasts==max+1 and ctx.instant_actions==max)
-- An interrupted chain cannot undo its first hop or the nested blast.
-- Release only the unstarted anchor reservation from the parent batch.
local interrupted=plan({chain,recall})
interrupted.blocks[2]={projectiles={blast}}
ctx=Emissions.new()
Effects.chain=function(_,_,_,_,_,_,_,_,fire)
    assert(fire(0,0,1,0))
    error("interrupted after first hop")
end
assert(run(interrupted,ctx) and ctx.instant_actions==2 and blasts==max+2)
assert(not created[#created].valid and Budget.stats("fields")==0)
Effects.blast=function() owner.valid=false end
assert(run(plan({blast,recall}),Emissions.new()))
assert(not created[#created].valid and Budget.stats("fields")==0)
print("instant emissions: compact repeats, per-player anchors, sync reentry, origin, migration and rollback")
