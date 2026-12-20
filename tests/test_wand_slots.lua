local Slots=require("nw/wand_slots")
local Compiler=require("nw/compiler")
local Cards=require("nw/cards")
local seq=0
TheWorld={components={nw_identity={Observe=function() end,Next=function()
    seq=seq+1
    return "claimed:"..seq
end}}}
local data=require("nw/generator").starter()
data.stats.capacity=4
data.stats.shuffle=false
data.cards={{card_uid="original",source="earned",spell_id="spark"},false,
    {card_uid="third",source="gift",spell_id="heavy"},false}
data.config_revision=1
data.runtime=Compiler.initial(data.cards,data.stats,18)
data.runtime.mana=41
local inst={components={}}
local wand={data=data,updates=0}
local c={slots={}}
inst.components.nw_wand,inst.components.container=wand,c
function c:GetNumSlots() return 4 end
function c:GetItemInSlot(i) return self.slots[i] end
function c:Close() self.closed=true end
function c:RemoveItemBySlot(i)
    local before=self.slots[i]
    self.slots[i]=nil
    Slots.changed(inst)
    if self.throw_remove==i then self.throw_remove=nil;error("after detach") end
    return before
end
function c:GiveItem(item,i)
    if self.reject==i then self.reject=nil;return false end
    self.slots[i]=item
    Slots.changed(inst)
    if self.mutate==i then
        self.mutate=nil
        self.slots[1].spell_id="heavy"
        self.throw_remove=i
    end
    if self.throw==i then self.throw=nil;error("after insert") end
    return true
end
function wand:UpdateTime() self.updates=self.updates+1 end
function wand:Sync() assert(Slots.sync(inst)) end
local made,fail={},nil
function SpawnPrefab()
    if fail==#made+1 then return end
    local item={}
    function item:SetSpell(id)
        if fail==id then return false end
        self.spell_id=id
    end
    function item:GetCardUID() return self.card_uid end
    function item:Remove() assert(not self.removed);self.removed=true end
    made[#made+1]=item
    return item
end
assert(Slots.sync(inst) and #made==2)
local first,third=c.slots[1],c.slots[3]
assert(first.card_uid=="original" and third.source=="gift")
data.cards[1].spell_id="fire"
data.cards[3].spell_id="frost"
data.config_revision=2
local state=data.runtime
for _,reason in ipairs({"spawn","setup","insert","callback","mutate"}) do
    local n=#made
    c.closed=nil
    if reason=="spawn" then fail=n+2
    elseif reason=="setup" then fail="frost"
    elseif reason=="insert" then c.reject=3
    elseif reason=="mutate" then c.mutate=3
    else c.throw=3 end
    assert(not Slots.sync(inst))
    fail=nil
    assert(c.closed and not c._nw_syncing and not Slots.current(c,data))
    assert(c.slots[1]==first and c.slots[3]==third and not first.removed and not third.removed)
    for i=n+1,#made do assert(made[i].removed,"leaked staged card") end
    Slots.changed(inst)
    assert(data.config_revision==2 and data.runtime==state and wand.updates==0)
end
assert(Slots.sync(inst) and first.removed and third.removed and Slots.current(c,data))
local out=c.slots[1]
local function swap(uid)
    local item=SpawnPrefab()
    item.card_uid=uid
    item:SetSpell("arrow")
    c.slots[1]=item
    Slots.changed(inst)
    return item
end
local incoming=swap(out.card_uid)
assert(out.card_uid=="original" and incoming.card_uid~="original","outgoing identity stolen")
assert(data.config_revision==3 and data.runtime.mana==41 and wand.cool_total==data.stats.recharge)
incoming=swap("third")
assert(incoming.card_uid~="third" and c.slots[3].card_uid=="third","new first slot displaced an existing UID")
assert(data.config_revision==4 and wand.updates==2)
Slots.changed(inst)
assert(data.config_revision==4 and wand.updates==2,"identical layout reset the deck")
assert(Cards.encode(data.cards,4)==table.concat({Cards.codes.arrow,0,Cards.codes.frost,0},","))
wand.data=nil
assert(not Slots.sync(inst) and not Slots.current(c,wand.data))
print("wand slots: staged rollback, closed failure, retry, unchanged layouts and identity priority")
