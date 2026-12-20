local Recycle=require("nw/recycle")
local now=0
GetTime=function() return now end
FRAMES=1/30
math.random=function(n) return n or 0 end -- leave the scan order intact
local function ground(prefab)
    local item={prefab=prefab,components={},entity={GetParent=function() end},x=.5}
    item.Transform={GetWorldPosition=function() return item.x,0,0 end}
    function item:IsValid() return not self.removed end
    function item:HasTag(tag) return tag=="nw_unknown_card" and self.unknown end
    function item:IsNear() return true end
    function item:SetNWMarked(marked) self.marked=marked end
    function item:Remove() self.removed=true end
    return item
end
local function stack()
    local item=ground("nw_spellcard")
    item.size=6
    item.components.stackable={StackSize=function() return item.size end}
    return item
end
local function wand()
    local item=ground("nw_wand")
    item.components.nw_wand={data={tier=2,cards={
        {spell_id="spark",card_uid="first",source="found"},false,
        {spell_id="arrow",card_uid="second",source="crafted"},
    }}}
    return item
end
local broken=ground("nw_wand")
broken.components.nw_wand={invalid_save=true}
local unknown=stack()
unknown.unknown=true
local pile=ground("nw_spellpile")
pile.components.container={slots={[1]=stack(),[12]=unknown},IsOpen=function() return false end,
    NumItems=function() return 2 end}
assert(not Recycle.amount(unknown) and not Recycle.amount(pile) and not Recycle.amount(broken))
local zero=stack()
zero._spell={value=function() return 0 end}
assert(not Recycle.amount(zero))

local station={components={},Transform={GetWorldPosition=function() return 0,0,0 end},
    AnimState={PlayAnimation=function() end,PushAnimation=function() end}}
function station:SetNWActive(value) self.active=value end
function station:ListenForEvent(event,fn,item) item[event]=fn end
function station:RemoveEventCallback(event,fn,item)
    assert(item[event]==fn)
    item[event]=nil
end
function station:DoPeriodicTask(_,tick) self.tick=tick;return {Cancel=function() self.tick=nil end} end
local message
local player={sg={statemem={target=station}},components={health={IsDead=function() return false end},
    talker={Say=function(_,text) message=text end}}}
function player:IsNear() return true end
function player:IsValid() return true end
station.components.channelable={channeler=player,IsChanneling=function() return true end,
    StopChanneling=function() Recycle.stop(station) end}
local function tick(t) now=t;station.tick() end
local moved,dustfail,cardfail,spellfail,success=stack(),stack(),wand(),wand(),wand()
local inputs={unknown,pile,broken,zero,moved,dustfail,cardfail,spellfail,success}
TheSim={FindEntities=function() return inputs end}
local outputs={}
local batch=0
local cardnum
SpawnPrefab=function(prefab)
    if prefab=="carnival_sparkle_fx" then return nil end
    if prefab=="nw_dust" then
        batch=batch+1;cardnum=0
        if batch==1 then return nil end
    else
        assert(prefab=="nw_spellcard")
        cardnum=cardnum+1
        if batch==2 and cardnum==2 then return nil end
    end
    local out=ground(prefab)
    out.batch=batch
    outputs[#outputs+1]=out
    out.Transform.SetPosition=function(_,x,y,z) out.x=x;out.placed=true end
    out.components.stackable={SetStackSize=function(_,count) out.size=count end}
    function out:SetSpell(id)
        if batch==3 and cardnum==2 then error("simulated spell failure") end
        self.spell_id=id
    end
    return out
end
Recycle.start(station,player)
assert(not unknown._nw_claim and not pile._nw_claim and not broken._nw_claim and not zero._nw_claim)
tick(2);tick(3)
local run=station._nw_run
moved.x=1
tick(5)
assert(not station.active and not station.tick and not station._nw_run)
assert(run.converted==1 and run.failed==3 and run.skipped==1)
assert(message=="分解结束，已分解 1 件，跳过 1 件，另有 3 件因产物生成失败而保留原物。")
for _,item in ipairs(inputs) do
    assert(not item._nw_claim and not item.marked and (item==success)==(item.removed==true))
end
for _,item in ipairs({cardfail,spellfail}) do
    local cards=item.components.nw_wand.data.cards
    assert(cards[1].card_uid=="first" and cards[3].source=="crafted" and cards[3].card_uid=="second")
end
local live={}
for _,out in ipairs(outputs) do
    if out.batch<4 then assert(out.removed and not out.placed)
    else assert(not out.removed and out.placed);live[#live+1]=out end
end
assert(#live==3 and live[1].size==8 and live[2].card_uid=="first" and live[2].source=="found")
assert(live[3].card_uid=="second" and live[3].source=="crafted" and live[3].spell_id=="arrow")

-- A synchronous pickup inside a prefab callback invalidates the original
-- claim; the temporary dust must also disappear.
inputs={stack()}
local dust
SpawnPrefab=function()
    inputs[1].x=2
    dust=ground("nw_dust")
    dust.components.stackable={SetStackSize=function() end}
    dust.Transform.SetPosition=function() end
    return dust
end
Recycle.start(station,player)
tick(7);tick(8);tick(10)
assert(dust.removed and not inputs[1].removed and not inputs[1]._nw_claim)
assert(message=="分解结束，已分解 0 件，跳过 1 件已移走或状态变化的物品。")

-- A changed stack stays cancelled even if it returns to the queued amount.
local split,silent,unspecified,same=stack(),stack(),stack(),stack()
inputs={split,silent,unspecified,same}
local spawned=0
SpawnPrefab=function(name)
    if name=="carnival_sparkle_fx" then return end
    assert(name=="nw_dust")
    spawned=spawned+1
    local out=ground(name)
    out.components.stackable={SetStackSize=function(_,n) assert(n==6) end}
    out.Transform.SetPosition=function() end
    return out
end
Recycle.start(station,player)
tick(12)
local queued=station._nw_run
assert(split.marked and split.stacksizechange,"queued stacks must watch size changes")
split.size=5
split.stacksizechange(station,{oldstacksize=6,stacksize=5})
assert(not split.marked and not split._nw_claim and not split.stacksizechange)
split.size=6
unspecified.stacksizechange(station)
assert(not unspecified._nw_claim)
same.stacksizechange(station,{oldstacksize=6,stacksize=6})
assert(same.marked)
silent.size=7
tick(13);tick(15)
assert(queued.skipped==3 and queued.converted==1 and spawned==1 and same.removed)
for _,item in ipairs(inputs) do
    assert(not item._nw_claim and not item.stacksizechange and (item==same or not item.removed))
end
print("recycle: protected records, mixed output failures, preserved identities and mid-spawn movement")
