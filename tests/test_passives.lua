local C=require("nw/compiler")
local D=require("nw/definitions").spells
local Cards=require("nw/cards")
local P=require("nw/passives")
local function data(ids,shuffle)
    local d=require("nw/generator").starter()
    d.wand_uid,d.config_revision,d.cards="wand",1,{}
    d.stats.capacity,d.stats.shuffle=#ids,shuffle or false
    for i,id in ipairs(ids) do d.cards[i]={spell_id=id,card_uid=tostring(i)} end
    d.runtime=C.initial(d.cards,d.stats,734)
    return d
end
local function same(a,b)
    if type(a)~="table" then assert(a==b,tostring(a).." vs "..tostring(b));return end
    for k,v in pairs(a) do same(v,b[k]) end
    for k in pairs(b) do assert(a[k]~=nil,k) end
end
local function compare(ids,extra,shuffle)
    local a,b=data(ids,shuffle),data(extra,shuffle)
    -- Match the real cards' UIDs as well, to compare whole plans and RNG.
    local n=0
    for _,card in ipairs(b.cards) do
        if D[card.spell_id].kind=="passive" then card.card_uid="p"..card.card_uid
        else n=n+1;card.card_uid=tostring(n) end
    end
    b.runtime=C.initial(b.cards,b.stats,734)
    for i=1,4 do
        local one,two=assert(C.compile(a)),assert(C.compile(b))
        same(one,two)
        a.runtime,b.runtime=one.next_state,two.next_state
    end
end
compare({"spark","double","arrow"},{"torch","spark","tiny_ghost","double","torch","arrow","torch"})
compare({"double","spark_hit","damage_up","spark","arrow"},
    {"torch","double","tiny_ghost","spark_hit","torch","damage_up","tiny_ghost","spark","torch","arrow","tiny_ghost"})
compare({"spark","arrow","heavy","scatter"},{"tiny_ghost","spark","arrow","torch","heavy","scatter","tiny_ghost"},true)
local duplicate=data({"tiny_ghost","spark"})
duplicate.cards[1].card_uid="2"
local plan,err=C.compile(duplicate)
assert(not plan and err=="DUPLICATE_CARD")
local distinct=data({"torch","edge_torch","tiny_ghost"})
same(Cards.decode(Cards.encode(distinct.cards,3)),{"torch","edge_torch","tiny_ghost"})
local fire=assert(C.compile(distinct))
assert(fire.projectile_count==1 and fire.blocks[1].projectiles[1].id=="edge_torch" and fire.recharged)
local recipes=require("nw/acquisition").by_name
assert(recipes.nw_inscribe_torch.station=="nw_workbench" and recipes.nw_inscribe_edge_torch.station=="nw_engraver")
assert(recipes.nw_inscribe_torch.ingredients[2][1]=="lightbulb" and recipes.nw_inscribe_edge_torch.ingredients[2][1]=="torch")
local now,dedicated=0,true
GetTime=function() return now end
TheWorld.ismastersim=true
TheNet={IsDedicated=function() return dedicated end}
local function net(n)
    return {n=n,value=function(self) return self.n end,set=function(self,v) self.n=v end}
end
package.loaded.containers={params={},MAXITEMSLOTS=12}
Vector3=function() return {} end
require("nw/wand_container").install({})
local accepts=package.loaded.containers.params.nw_wand.itemtestfn
for _,id in ipairs({"torch","edge_torch","tiny_ghost"}) do
    local item={HasTag=function(_,tag) return tag=="nw_spellcard" end,_spell=net(Cards.codes[id])}
    local container={inst={_nw_capacity=net(3)}}
    assert(accepts(container,item,3) and not accepts(container,item,4))
end

-- Use the real component, equipment sync and ghost proxy, with a small DST mock.
local function noop() end
local entities,factories={},{}
local function entity(x)
    local e={x=x or 0,components={},GUID=#entities+1,events={},tags={},entity={},Transform={}}
    entities[e.GUID]=e
    function e:AddTag(tag) self.tags[tag]=true end
    function e:RemoveTag(tag) self.tags[tag]=nil end
    function e:HasTag(tag) return self.tags[tag] end
    function e:IsValid() return not self.removed end
    function e:ListenForEvent(key,fn,source)
        local events=(source or self).events
        events[key]=events[key] or {}
        events[key][fn]=true
    end
    function e:RemoveEventCallback(key,fn,source) (source or self).events[key][fn]=nil end
    function e:PushEvent(key,data) for fn in pairs(self.events[key] or {}) do fn(self,data) end end
    function e:Remove() if self.removed then return end;self.removed=true;self:PushEvent("onremove") end
    function e:DoTaskInTime(delay,fn) if fn==self.Remove then self.timeout=delay else fn(self) end end
    function e:GetDistanceSqToInst(other) return (self.x-other.x)^2 end
    function e:SetWandGlow(on) self._nw_glow_active:set(on) end
    e._nw_glow_active=net(false)
    function e:DoPeriodicTask(_,fn) self.task={fn=fn,Cancel=function(t) t.cancelled=true end};return self.task end
    function e:GetDistanceSqToPoint(x) return (self.x-x)^2 end
    e.entity.SetParent=function(_,parent) e.parent=parent end
    e.entity.SetCanSleep,e.entity.AddTransform,e.entity.AddNetwork,e.entity.SetPristine=noop,noop,noop,noop
    e.entity.AddAnimState=function() e.AnimState=setmetatable({},{__index=function() return noop end}) end
    e.Transform.GetWorldPosition=function() return e.x,0,0 end
    e.Transform.SetPosition=function(_,v) e.x=v end
    e.components.health={currenthealth=100,IsDead=function(h) return h.currenthealth<=0 end}
    return e
end
Class=function(ctor)
    local cls={};cls.__index=cls
    return setmetatable(cls,{__call=function(_,...) local o=setmetatable({},cls);ctor(o,...);return o end})
end
EQUIPSLOTS={HANDS="hands"}
FRAMES=1/30
CreateEntity=entity
Asset=noop
Prefab=function(name,fn) factories[name]=fn;return name end
ANIM_ORIENTATION={BillBoard=1}
MakeProjectilePhysics=function(e)
    e.Physics={ClearCollisionMask=noop,Teleport=e.Transform.SetPosition,SetMotorVel=noop}
end
net_tinybyte=function() return net(0) end
net_entity=function() return net(nil) end
net_float=function() return net(0) end
net_event=function(guid,name) return {push=function() entities[guid]:PushEvent(name) end} end
require("prefabs/nw_passives")
SpawnPrefab=function(name)
    if factories[name] then return factories[name]() end
    assert(name=="nw_flyinglight")
    local e=entity()
    e.Light={SetRadius=function(_,r) e.radius=r end}
    return e
end
local function restore(d)
    local inst=entity()
    inst._held_visual=entity()
    inst._nw_mana,inst._nw_capacity,inst._nw_ready,inst._nw_cancast,inst._nw_castreason=net(),net(),net(),net(),net()
    local w=require("components/nw_wand")(inst)
    inst.components.nw_wand=w
    w:OnLoad({wand=d})
    return inst,w
end
local mixed=data({"torch","spark","tiny_ghost","arrow"})
mixed.runtime=assert(C.compile(mixed)).next_state
assert(#mixed.runtime.deck==1 and #mixed.runtime.discard==1 and mixed.runtime.reload_delta<0)
local _,loaded=restore(mixed)
same(loaded.data.runtime,mixed.runtime)
same(loaded:OnSave().wand.cards,mixed.cards)
local inst,w=restore(data({"torch","tiny_ghost","tiny_ghost","torch"}))
local owner=entity()
owner:AddTag("player")
owner.components.inventory={GetEquippedItem=function() return inst end}
owner.components.combat={CanTarget=function(_,e) return not e.blocked end,IsAlly=function(_,e) return e.ally end}
local ok,reason=w:CanCast(owner)
assert(not ok and reason=="NO_PROJECTILES" and not inst._nw_cancast:value() and inst._nw_castreason:value()==reason)
assert(#w.data.runtime.deck==0 and w.data.runtime.remaining_recharge==0)
local before=#entities
P.equip(inst,owner)
local s=inst._nw_passives
local light=inst._held_visual._nw_glow_active
assert(#entities==before+1 and light:value())
assert(not s.ghost.persists and s.ghost.task)
assert(not w:OnSave().wand._nw_passives)
-- Equipment and the player journal may load in either order.
local Journal=require("components/nw_spelljournal")
local journal=Journal(owner)
owner.components.nw_spelljournal=journal
TheWorld.state={cycles=6,time=.25}
P.tick(inst)
assert(journal:GetSummary().used==2 and journal.casts==0)
assert(journal.cards.tiny_ghost.used_at.world_day==7.25 and not journal.cards.tiny_ghost.casts)
local saved=journal:OnSave()
saved.cards.tiny_ghost=nil
saved.cards.spark={casts=1}
saved.casts=1
journal:OnLoad(saved)
TheWorld.state.cycles=12
P.tick(inst)
assert(journal:GetSummary().used==3 and journal.casts==1)
assert(journal.cards.torch.used_at.world_day==7.25 and journal.cards.tiny_ghost.used_at.world_day==13.25)
assert(journal.times.used.world_day==13.25 and not journal.cards.torch.casts and not journal.cards.tiny_ghost.casts)
TheWorld.state.cycles=16
journal:OnLoad(journal:OnSave())
P.tick(inst)
assert(journal.times.used.world_day==13.25 and journal:GetSummary().used==3)
local ghost=s.ghost
w.data.cards[1],w.data.cards[2]=false,false
w.data.config_revision=2;w:Sync()
assert(ghost==s.ghost and light:value())
local hits,candidates=0,{}
TheSim={FindEntities=function() return candidates end}
local function enemy(x)
    local e=entity(x)
    e.components.combat={target=owner,GetAttacked=function(_,attacker,damage)
        assert(attacker==owner);hits=hits+1;e.components.health.currenthealth=e.components.health.currenthealth-damage
    end}
    candidates[#candidates+1]=e
    return e
end
local function attacked(e,amount,redirected)
    owner:PushEvent("attacked",{attacker=e,damageresolved=amount,redirected=redirected})
end
enemy(1):AddTag("player")
enemy(1):AddTag("structure")
enemy(1).components.follower={leader=owner}
enemy(1).components.health.currenthealth=0
enemy(1).ally=true
enemy(1).blocked=true
enemy(6.1)
now=2
for _,e in ipairs(candidates) do attacked(e,1) end
assert(hits==0 and not owner._nw_tiny_ghost_ready)
local far,near=enemy(6),enemy(4)
attacked(near,0);attacked(near,1,true)
assert(not owner._nw_tiny_ghost_ready)
local function retaliate(e)
    attacked(e,1)
    local bolt=entities[#entities]
    assert(bolt.Launch and bolt.task)
    now=now+.6;bolt.task.fn()
    assert(bolt.removed)
end
now=4;retaliate(near);attacked(far,1)
assert(hits==1 and journal.cards.tiny_ghost.damage==6 and near.components.health.currenthealth==94)
require("nw/base_damage").configure(1.5)
now=12;retaliate(far)
assert(hits==2 and journal.cards.tiny_ghost.damage==15 and far.components.health.currenthealth==91)
assert(require("nw/entity_limits").stats()==0 and require("nw/entity_limits").stats("fields")==0)
require("nw/wand_damage").set(inst,true)
assert(ghost.removed and not light:value())
now=20;P.tick(inst);assert(not s.ghost and not light:value() and hits==2)
require("nw/wand_damage").set(inst,false)
assert(s.ghost and light:value())
w.data.cards[3]=false;w.data.config_revision=w.data.config_revision+1;w:Sync()
assert(not s.ghost and light:value())
owner.components.health.currenthealth=0;owner:PushEvent("death")
assert(not light:value())
owner.components.health.currenthealth=100;owner:AddTag("playerghost")
P.tick(inst);assert(not light:value())
owner:RemoveTag("playerghost");P.tick(inst);assert(light:value())
P.unequip(inst);assert(not inst._nw_passives and not light:value() and not next(owner.events.death))
P.equip(inst,owner);owner:Remove();assert(not inst._nw_passives)
assert(journal.times.used.world_day==13.25 and journal.casts==1 and not journal.cards.tiny_ghost.casts)

-- Replica movement never creates a server attack, and retires with the proxy.
dedicated=false;TheWorld.ismastersim=false
TheWorld=entity()
TheWorld.ismastersim=false
local proxy=SpawnPrefab("nw_passive_ghost")
local sprite=entities[#entities]
assert(not proxy.Strike and not proxy.Orbit and sprite~=proxy and sprite.AnimState and sprite.parent==proxy.entity)
proxy:Remove()
assert(proxy.task.cancelled and sprite.removed and hits==2)
print("passives: slot and recipe identity, RNG/wrap, payloads, save, life, targets, scaling, dedicated and replica")
