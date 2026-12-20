local now=0;GetTime=function() return now end
Class=function(ctor) local c={};c.__index=c;return setmetatable(c,{__call=function(_,...) local o=setmetatable({},c);ctor(o,...);return o end}) end
EQUIPSLOTS={HANDS="hands"}
local function net() return {set=function(self,v) self.v=v end,value=function(self) return self.v end} end
local C=require("nw/compiler");local compile=C.compile;local calls=0
C.compile=function(...) calls=calls+1;return compile(...) end
for _,d in pairs(require("nw/definitions").spells) do assert(d.mana==math.floor(d.mana),"fractional mana requires finer readiness cache key") end
local W=require("components/nw_wand")
local inst={SetWandGlow=function() return false end,_nw_capacity=net(),_nw_mana=net(),_nw_ready=net(),_nw_cancast=net()}
inst.AddTag=function() end;inst.RemoveTag=function() end
local w=W(inst);w:InitializePrototype()
local player={IsValid=function() return true end,components={health={IsDead=function() return false end},inventory={GetEquippedItem=function() return inst end}}}
calls=0;for i=1,1000 do assert(w:CanCast(player)) end;assert(calls==0)
w.data.runtime.mana=4.9;assert(not w:CanCast(player));assert(calls==1 and not inst._nw_cancast:value())
w.data.runtime.mana=4.99;assert(not w:CanCast(player));assert(calls==1)
w.data.runtime.mana=5;assert(w:CanCast(player));assert(calls==2 and inst._nw_cancast:value())
for m=6,119 do w.data.runtime.mana=m;assert(w:CanCast(player)) end
assert(calls==2,"affordable shots recompiled on each mana point during regeneration")
w.data.runtime.remaining_cast=1;assert(not w:CanCast(player) and not inst._nw_cancast:value())
w.data.runtime.remaining_cast=0;assert(w:CanCast(player));assert(calls==2)
w:SetTestLoadout("double");assert(w:CanCast(player));local n=calls
w.data.config_revision=w.data.config_revision+1;assert(w:CanCast(player));assert(calls==n+1)
local saved=w:OnSave();w:OnLoad(saved);assert(w:CanCast(player));assert(calls==n+2)
local oldplan=assert(w:ReadyPlan())
local Limits=require("nw/spell_limits");Limits.depth=1
local before=calls
assert(w:ReadyPlan()==oldplan and calls==before,"runtime emission limits must not invalidate the spell draw")
assert(w:CanCast(player,oldplan),"emission limits must not reject an already prepared cast")
Limits.depth=0
-- Point picking can query a recovered clock without advancing server state,
-- publishing a ready bit, repairing IDs or leaking a mutable cached plan.
TheWorld.ismastersim=true
player.HasTag=function() return false end
player.Transform={GetWorldPosition=function() return 0,0,0 end}
inst.components={nw_wand=w}
local action=require("nw/cast_action")
local point={x=1,z=0}
w:SetTestLoadout("spark")
local runtime=w.data.runtime
runtime.mana=0;runtime.remaining_cast=.2
w:Sync()
now=1
local before=calls
for i=1,1000 do
    local ok,_,accepted=action.available(inst,player,point)
    assert(ok and not accepted)
end
assert(calls<=before+1)
local preview=assert(w:PreviewCast())
assert(preview.next_state.mana==w.data.stats.mana_regen-5)
assert(w.last_time==0 and runtime.mana==0 and runtime.remaining_cast==.2)
assert(not inst._nw_cancast:value() and inst._nw_mana:value()==0)
preview.next_state.deck[1]="bad"
preview.blocks[1].projectiles[1].components.projectile=false
local act={doer=player,invobject=inst,GetActionPoint=function() return point end}
action.prepare(act)
assert(act._nw_plan and act._nw_plan._source_runtime==runtime)
assert(act._nw_plan.next_state.deck[1]~="bad" and act._nw_plan.blocks[1].projectiles[1].components.projectile)
assert(w.last_time==now and runtime.mana==w.data.stats.mana_regen and runtime.remaining_cast==0)
assert(inst._nw_cancast:value())
-- Duplicate identity repair belongs to a write boundary.
local original=w.data.cards[1].card_uid
w.data.cards[2]={spell_id="arrow",card_uid=original}
w.data.config_revision=w.data.config_revision+1
assert(not action.available(inst,player,point) and not w:PreviewCast() and not w:ReadyPlan())
assert(w.data.cards[2].card_uid==original and w.data.runtime==runtime)
w:UpdateTime()
assert(w.data.cards[2].card_uid~=original and w.data.runtime~=runtime)
assert(not w:CanCast(player,act._nw_plan))

-- A full-mana reload can have a cheap actual cost. Its cached plan and
-- wind-up must still be invalid below the recovery boundary.
w.data.cards={}
for i,id in ipairs({"spark","repeat_3","pierce_all","spark"}) do
    w.data.cards[i]={card_uid=tostring(i),spell_id=id}
end
w.data.stats.mana_max=80
w.data.runtime=C.initial(w.data.cards,w.data.stats,17)
w.data.runtime=assert(C.compile(w.data)).next_state
runtime=w.data.runtime
runtime.remaining_cast=0;runtime.mana=79.9
assert(not w:CanCast(player))
runtime.mana=80
local ok,_,recovered=w:CanCast(player)
assert(ok and recovered.mana_required==5 and recovered.ready_min_mana==80)
before=calls
for i=1,1000 do assert(w:CanCast(player)) end
assert(calls==before)
runtime.mana=79.9
assert(not w:CanCast(player,recovered) and not w:CanCast(player))
print("readiness cache: draw remains valid across runtime emission-limit changes")
