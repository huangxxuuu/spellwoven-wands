local M={}
function M.run(player,wand)
    local inv=player.components.inventory
    local cmp=wand.components.nw_wand
    local x,y,z=player.Transform:GetWorldPosition()
    local bench=SpawnPrefab("nw_workbench");bench.Transform:SetPosition(x-2,y,z)
    local cards={}
    for i=1,inv.maxslots do
        local card=SpawnPrefab("nw_spellcard");card:SetSpell(i==1 and "heavy" or "frost")
        -- Keep slot one swappable. The other stacks must not absorb the removed card.
        if i>1 then card.components.stackable:SetStackSize(card.components.stackable.maxsize) end
        assert(inv:GiveItem(card,i) and inv:GetItemInSlot(i)==card);cards[i]=card
    end
    cmp.data.runtime.mana=37
    cmp.data.runtime.remaining_cast=3
    cmp.data.runtime.remaining_recharge=3.5
    cmp.last_time=GetTime()
    local rev=cmp.data.config_revision
    local slots=wand.components.container
    inv:Open()
    slots:Open(player)
    assert(slots:IsOpenedBy(player),"NW_EDIT: container did not open")
    inv:TakeActiveItemFromAllOfSlot(1)
    slots:SwapActiveItemWithSlot(1,player)
    assert(slots:GetItemInSlot(1)==cards[1] and cmp.data.config_revision==rev+1,
        "NW_EDIT: full bag swap must transfer the original entity once")
    inv:PutAllOfActiveItemInSlot(1)
    local returned=inv:GetItemInSlot(1)
    assert(returned.spell_id=="double" and cmp.data.cards[1].spell_id=="heavy","NW_EDIT: wrong cards")
    slots:PutAllOfActiveItemInSlot(1,player)
    assert(cmp.data.config_revision==rev+1,"NW_EDIT: replay with no active card changed the wand")
    assert(cmp.data.runtime.mana==37 and cmp.data.runtime.remaining_recharge==3.5,"NW_EDIT: state reset")
    local state=cmp.data.runtime
    slots:MoveItemFromAllOfSlot(1,player,player)
    assert(cmp.data.runtime==state and slots:GetItemInSlot(1)==cards[1],"NW_EDIT: full bag move changed source")
    inv:RemoveItem(cards[2],true);cards[2]:Remove()
    slots:MoveItemFromAllOfSlot(1,player,player)
    assert(cmp.data.cards[1]==false and inv:GetItemInSlot(2)==cards[1],"NW_EDIT: remove failed")
    inv:TakeActiveItemFromAllOfSlot(1)
    slots:PutAllOfActiveItemInSlot(4,player)
    assert(cmp.data.cards[4].spell_id=="double" and slots:GetItemInSlot(4)==returned,"NW_EDIT: install failed")
    local saved=wand:GetSaveRecord()
    local clone=SpawnSaveRecord(saved)
    local restored=clone.components.nw_wand.data
    assert(restored.runtime.mana==37 and restored.runtime.remaining_recharge==3.5,"NW_EDIT: cooldown save failed")
    assert(restored.cards[1]==false and restored.cards[4].spell_id=="double","NW_EDIT: slots save failed")
    assert(clone._nw_cards:value()==wand._nw_cards:value() and clone._nw_revision:value()==rev+3,"NW_EDIT: replica slots failed")
    local stats=require("nw/hover_data").decode(clone._nw_stats:value())
    assert(stats.mana_max==120 and stats.sanity_conversion==20,"NW_EDIT: hover stats missing")
    local row=require("nw/cards").decode(clone._nw_cards:value())
    assert(not row[1] and row[4]=="double","NW_EDIT: slot row save mismatch")
    assert(clone._nw_cooldown:value()==350,"NW_EDIT: cooldown replica failed")
    local savedcard=inv:GetItemInSlot(2):GetSaveRecord()
    assert(savedcard.data.spell_id=="heavy","NW_EDIT: prefab save callback lost spell id")
    local legacy=require("nw/util").copy(savedcard)
    legacy.data.spell_id="target_players_all"
    local converted=SpawnSaveRecord(legacy)
    assert(converted.spell_id=="target_players_other" and converted:GetCardUID()==legacy.data.card_uid)
    converted:Remove()
    local clonecard=SpawnSaveRecord(savedcard)
    assert(clonecard.spell_id=="heavy" and clonecard._spell:value()==require("nw/cards").codes.heavy)
    inv:GiveActiveItem(clonecard)
    slots:SwapActiveItemWithSlot(4,player)
    assert(cmp.data.cards[4].spell_id=="heavy" and inv:GetActiveItem()==returned,"NW_EDIT: cursor swap")
    slots:PutAllOfActiveItemInSlot(1,player)
    assert(cmp.data.cards[1].spell_id=="double" and not inv:GetActiveItem(),"NW_EDIT: cursor move")
    slots:TakeActiveItemFromAllOfSlot(1,player)
    assert(inv:GetActiveItem().spell_id=="double" and not cmp.data.cards[1],"NW_EDIT: cursor extraction")
    inv:RemoveItem(inv:GetActiveItem(),true):Remove()
    local stack=SpawnPrefab("nw_spellcard");stack:SetSpell("frost")
    stack.components.stackable:SetStackSize(39)
    local extra=SpawnPrefab("nw_spellcard");extra:SetSpell("frost")
    assert(stack.components.stackable:Put(extra)==nil and stack.components.stackable:StackSize()==40)
    local saved=SpawnSaveRecord(stack:GetSaveRecord());stack:Remove()
    local split=saved.components.stackable:Get(2)
    assert(split.spell_id=="frost" and split.components.stackable:StackSize()==2)
    local unlike=SpawnPrefab("nw_spellcard");unlike:SetSpell("arrow")
    assert(not split.components.stackable:CanStackWith(unlike))
    unlike:Remove();saved:Remove()
    inv:GiveActiveItem(split)
    slots:PutOneOfActiveItemInSlot(1,player)
    assert(inv:GetActiveItem()==split and split.components.stackable:StackSize()==1 and cmp.data.cards[1].spell_id=="frost")
    inv:RemoveItem(split,true):Remove()
    print("NW_CARD_STACK_PASS: 40, save/split identity, mismatched cards, single-slot installation")
    clone:Remove();bench:Remove()
    print("NW_EDIT_PASS: full bag swap + remove/install + replay rejection + slot/card/mana/cooldown restore + net fields")
end
return M
