local U=require("nw/util")
local clock=0
GetTime=function() return clock end
Class=function(constructor)
    local cls={};cls.__index=cls
    return setmetatable(cls,{__call=function(_, ...)
        local obj=setmetatable({},cls);constructor(obj,...);return obj
    end})
end
local function net()
    return { current=0, set=function(self,v) self.current=v end, value=function(self) return self.current end }
end
local function entity()
    return {AddTag=function() end,RemoveTag=function() end,SetWandGlow=function() return false end,_nw_capacity=net(),_nw_mana=net(),_nw_ready=net()}
end
local Component=require("components/nw_wand")
local a=Component(entity());a:InitializePrototype()
assert(a.data.stats.capacity==4 and a.inst._nw_ready.current)
a.data.runtime.mana=5
a.data.runtime.remaining_cast=2
clock=1
local saved=a:OnSave()
assert(saved.wand.runtime.mana==23 and saved.wand.runtime.remaining_cast==1)
assert(saved.wand.stats.sanity_conversion==20)
saved.wand.appearance={appearance_schema=1,head_id="plain_1_1"}
saved.wand.stats.sanity_conversion=nil -- a wand saved by 0.8.4
clock=100
local b=Component(entity());b:OnLoad(saved)
assert(b.data.runtime.mana==23) -- no offline regeneration
assert(b.data.stats.sanity_conversion==20 and b.data.stats.mana_regen==18)
local paint=b.data.appearance.roll;assert(paint>=0 and paint<18 and b.data.appearance.appearance_schema==3)
local again=Component(entity());again:OnLoad(b:OnSave());assert(again.data.appearance.roll==paint)
saved.wand.runtime.mana=0
assert(b.data.runtime.mana==23) -- owns a deep copy
local corrupt=b:OnSave()
corrupt.wand.stats.sanity_conversion=30
corrupt.wand.runtime.deck={"prototype:1","prototype:1"}
b:OnLoad(corrupt)
assert(#b.data.runtime.deck==1)
assert(b.data.stats.sanity_conversion==30)
assert(b.data.runtime.remaining_recharge>=b.data.stats.recharge)
-- A finished cast refills the draw pile before saving. A complete discard
-- pile must not strand an otherwise playable wand.
local spent=U.copy(saved)
local r=spent.wand.runtime
r.deck,r.discard={},r.deck
r.mana,r.remaining_cast,r.remaining_recharge=51,1.25,2
spent.cool_total=4
local repaired=Component(entity())
repaired:OnLoad(spent)
local ready=repaired.data.runtime
assert(ready.deck[1]==spent.wand.cards[1].card_uid and #ready.discard==0,"all-discard save must reload")
assert(ready.mana==51 and ready.remaining_cast==1.25 and ready.remaining_recharge==2 and repaired.cool_total==4)
assert(require("nw/compiler").compile(repaired.data).projectile_count==1)
for _,id in ipairs({"torch",false}) do
    local empty=U.copy(saved)
    if id then empty.wand.cards[1].spell_id=id else empty.wand.cards[1]=false end
    empty.wand.runtime.deck={}
    repaired:OnLoad(empty)
    assert(#repaired.data.runtime.deck==0 and repaired.data.runtime.remaining_recharge==0)
end
local invalid=U.copy(corrupt);invalid.wand.stats.mana_max=0/0
local c=Component(entity());c:OnLoad(invalid);assert(c.data==nil)
invalid=U.copy(corrupt);invalid.wand.cards[1]=true
c:OnLoad(invalid);assert(c.data==nil)
local old_target=U.copy(saved)
old_target.wand.cards[1].spell_id="target_players_all"
local migrated=Component(entity());migrated:OnLoad(old_target)
assert(migrated.data.cards[1].spell_id=="target_players_other")
assert(migrated.data.cards[1].card_uid==old_target.wand.cards[1].card_uid)
assert(migrated:OnSave().wand.cards[1].spell_id=="target_players_other")
local snapshot=U.copy(b.data)
assert(b:PreviewCast())
assert(b.data.runtime.mana==snapshot.runtime.mana) -- preview does not spend
for _,extreme in ipairs({{24,320,0,0},{24,320,.04,.05},{24,320,.08,.10},{1200,2,2.4,6}}) do
    local fixture=U.copy(saved)
    local s=fixture.wand.stats
    s.draw_count=6
    s.mana_max,s.mana_regen,s.cast_delay,s.recharge=unpack(extreme)
    local restored=Component(entity())
    restored:OnLoad(fixture)
    assert(restored.data.stats.draw_count==6 and restored.data.stats.recharge==s.recharge)
    assert(restored.data.stats.mana_regen==s.mana_regen and restored.inst._nw_ready.current)
    local roundtrip=Component(entity());roundtrip:OnLoad(restored:OnSave())
    assert(roundtrip.data.stats.cast_delay==s.cast_delay and roundtrip.data.stats.recharge==s.recharge)
end
for _,key in ipairs({"cast_delay","recharge"}) do
    local negative=U.copy(saved);negative.wand.stats[key]=-.01
    local rejected=Component(entity());rejected:OnLoad(negative)
    assert(rejected.data==nil,"negative base timing must not load")
end
print("component: save/load, offline time, invalid input, deck repair, preview isolation")

-- Broken state survives saving without losing cards or rolled stats.
a.data.broken=true
local broken=a:OnSave()
local loaded=Component(entity());loaded:OnLoad(broken)
assert(loaded.data.broken and loaded.data.cards[1].spell_id=="spark")
assert(not loaded:ReadyPlan() and not loaded:PreviewCast())
loaded.data.broken=false
assert(loaded:ReadyPlan())
-- A duplicate in an existing save must not reject the wand and roll a starter.
local duplicate=U.copy(saved)
duplicate.wand.cards[2]=U.copy(duplicate.wand.cards[1]);duplicate.wand.cards[2].spell_id="orbit"
duplicate.wand.runtime=require("nw/compiler").initial(duplicate.wand.cards,duplicate.wand.stats,9)
duplicate.wand.runtime.mana=100;duplicate.wand.runtime.remaining_recharge=.7
local recovered=Component(entity());recovered:OnLoad(duplicate)
assert(recovered.data and recovered.data.cards[1].spell_id=="spark" and recovered.data.cards[2].spell_id=="orbit")
assert(recovered.data.cards[1].card_uid~=recovered.data.cards[2].card_uid)
assert(recovered.data.runtime.mana==100 and recovered.data.runtime.remaining_recharge==.7)
assert(require("nw/compiler").compile(recovered.data))
for _,bad in ipairs({false,"",42}) do
    local legacy=U.copy(saved)
    legacy.wand.cards[1].card_uid=bad or nil
    local c=Component(entity());c:OnLoad(legacy)
    assert(c.data and c.data.cards[1].spell_id=="spark","missing card ID must not reset the wand")
    assert(type(c.data.cards[1].card_uid)=="string" and c.data.cards[1].card_uid~="")
    assert(c.data.runtime.mana==legacy.wand.runtime.mana)
    assert(c.data.stats.mana_max==legacy.wand.stats.mana_max and require("nw/compiler").compile(c.data))
end

-- The remaining wait and the original duration must both survive migration.
local cycle=a:OnSave()
cycle.wand.runtime.remaining_cast=3
cycle.wand.runtime.remaining_recharge=1
cycle.cool_total=10
local restored=Component(entity())
restored:OnLoad(cycle)
assert(restored.cool_total==10 and restored:OnSave().cool_total==10)
clock=clock+1
restored:UpdateTime()
assert(restored.cool_total==10 and restored.data.runtime.remaining_cast==2)
for _,total in ipairs({false,-2,0/0,math.huge,1}) do
    cycle.cool_total=total or nil
    restored:OnLoad(cycle)
    assert(restored.cool_total==3,"legacy or malformed total must fall back to the remaining wait")
end
clock=clock+3
restored:UpdateTime()
assert(restored.cool_total==0)

local legacy=U.copy(saved)
legacy.wand.wand_uid=nil
legacy.wand.source="before_migration"
legacy.wand.always_cast="weak_homing"
legacy.wand.cards[1].source="collected"
local original=legacy.wand.cards[1].card_uid
restored:OnLoad(legacy)
assert(restored.data.wand_uid and restored.data.source=="before_migration")
assert(restored.data.always_cast=="homing_rotate")
assert(restored.data.cards[1].source=="collected" and restored.data.cards[1].card_uid==original)
assert(restored.data.runtime.deck[1]==original)

-- Unknown cards, sparse slots and invalid innate casts must never be
-- projected as a starter wand. Saving must return a fresh, untouched copy.
local missing=Component(entity())
missing:OnLoad(nil)
missing:InitializeNew(0,"starter")
assert(missing.invalid_save and not missing.data and type(missing:OnSave())=="table")
for _,break_record in ipairs({
    function(d) d.cards[1].spell_id="future_spell" end,
    function(d) d.cards[2]=nil;d.cards[4]=U.copy(d.cards[1]) end,
    function(d) d.cards[8]=U.copy(d.cards[1]) end,
    function(d) d.always_cast="spark" end,
    function(d) d.always_cast="unknown" end,
    function(d) d.schema_version=999 end,
}) do
    local record=U.copy(saved)
    record.future={version=7}
    local d=record.wand
    break_record(d)
    local inst=entity()
    inst._nw_cancast,inst._nw_castreason=net(),net()
    local w=Component(inst)
    w:OnLoad(record)
    assert(not w.data and w.invalid_save and not inst._nw_ready:value())
    assert(not inst._nw_cancast:value() and inst._nw_castreason:value()=="INVALID_SAVE")
    assert(not w:CanCast() and not w:PreviewCast() and not w:ReadyPlan())
    w:InitializeNew(0,"starter")
    w:InitializePrototype()
    assert(not w:SetTestLoadout("spark") and not w.data)
    local copy=w:OnSave()
    assert(copy.wand.always_cast==d.always_cast and copy.wand.schema_version==d.schema_version)
    assert(copy.wand.cards[1].spell_id==d.cards[1].spell_id and copy.wand.cards[2]==d.cards[2])
    assert(not d.cards[8] or copy.wand.cards[8].card_uid==d.cards[8].card_uid)
    copy.future.version=0;record.future.version=1
    assert(w:OnSave().future.version==7)
    w:OnLoad(saved)
    assert(w.data and not w.invalid_save and inst._nw_ready:value())
end
