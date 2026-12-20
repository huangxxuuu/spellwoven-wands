-- The wand owns the saved records. The native container owns inventory moves.
-- An in-progress projection is never an inventory edit.
local Identity=require("nw/card_identity")
local Editing=require("nw/editing")
local M={}

function M.current(c,data)
    return data and not c._nw_projection_error
        and c._nw_data==data and c._nw_revision==data.config_revision
end

local function remember(c,data)
    local items=c._nw_items or {}
    for i=1,c:GetNumSlots() do items[i]=c:GetItemInSlot(i) end
    c._nw_items=items
    c._nw_data,c._nw_revision=data,data.config_revision
    c._nw_projection_error=nil
end

local function matches(item,card)
    if not card then return not item end
    return item and item.card_uid==card.card_uid and item.spell_id==card.spell_id and item.source==card.source
end

local function project(c,data,changes)
    -- Keep the previous entities alive until every replacement is in place.
    for slot=1,c:GetNumSlots() do
        local before,card=c:GetItemInSlot(slot),data.cards[slot]
        if not matches(before,card) then
            local op={slot=slot,before=before}
            changes[#changes+1]=op
            if card then
                local item=SpawnPrefab("nw_spellcard")
                if not item then return false,"SPAWN_FAILED" end
                op.after=item
                if item:SetSpell(card.spell_id)==false or item.spell_id~=card.spell_id then
                    return false,"CARD_SETUP_FAILED"
                end
                item.card_uid,item.source=card.card_uid,card.source
            end
        end
    end
    for _,op in ipairs(changes) do
        if op.before and c:RemoveItemBySlot(op.slot)~=op.before then return false,"REMOVE_FAILED" end
        if op.after then
            c:GiveItem(op.after,op.slot,nil,false)
            if c:GetItemInSlot(op.slot)~=op.after then return false,"INSERT_FAILED" end
        end
    end
    -- An itemget callback can change a card inserted earlier in the batch.
    -- Never remember that layout as a faithful copy of the saved records.
    for _,op in ipairs(changes) do
        if c:GetItemInSlot(op.slot)~=op.after or not matches(op.after,data.cards[op.slot]) then
            return false,"CARD_CHANGED"
        end
    end
    return true
end

local function discard(item)
    if item and (not item.IsValid or item:IsValid()) then item:Remove() end
end

local function rollback(c,changes)
    for i=#changes,1,-1 do
        local op=changes[i]
        if op.after then
            if c:GetItemInSlot(op.slot)==op.after then
                -- A listener may throw after the container already detached it.
                pcall(c.RemoveItemBySlot,c,op.slot)
            end
            discard(op.after)
        end
        if op.before and not c:GetItemInSlot(op.slot) then
            -- A refusing container may also reject the rollback. Only the
            -- detached mirror is disposable. The wand records remain intact.
            pcall(c.GiveItem,c,op.before,op.slot,nil,false)
            if c:GetItemInSlot(op.slot)~=op.before then discard(op.before) end
        end
    end
end

function M.sync(inst)
    local components=inst.components
    local c=components and components.container
    local wand=components and components.nw_wand
    local data=wand and wand.data
    if not c or not data or c._nw_syncing or c._nw_transfer then return false end
    if M.current(c,data) then return true end
    local changes={}
    c._nw_syncing=true
    local ok,applied,reason=pcall(project,c,data,changes)
    if ok and applied then
        remember(c,data)
        c._nw_syncing=nil
        for _,op in ipairs(changes) do discard(op.before) end
        return true
    end
    reason=ok and reason or tostring(applied)
    local restored,err=pcall(rollback,c,changes)
    c._nw_syncing=nil
    if not restored then reason=tostring(reason).." / "..tostring(err) end
    if c._nw_projection_error~=reason then print("[NW] Wand slots unavailable",reason) end
    c._nw_projection_error=reason
    c:Close()
    return false
end

local function commit(c,wand,data)
    local original=c._nw_items
    local capacity=data.stats.capacity
    local changed=false
    for i=1,capacity do
        if c:GetItemInSlot(i)~=original[i] then changed=true;break end
    end
    if not changed then return false end
    local cards={}
    -- A card that left the wand still owns its ID. Slot order may not
    -- give an incoming copy priority over either an outgoing or a held card.
    local used=Identity.reserve(data.cards,data.wand_uid,true)
    for i=1,capacity do
        local item=c:GetItemInSlot(i)
        if item then
            local id=item:GetCardUID()
            if not id or original[used[id]]~=item then
                id=Identity.claim(used,id)
                item.card_uid=id
            end
            cards[i]={spell_id=item.spell_id,card_uid=id,source=item.source}
        else cards[i]=false end
    end
    wand:UpdateTime()
    local previous=data.runtime
    data.cards=cards
    Editing.rebuild(data,previous,data.config_revision)
    local remaining=math.max(data.runtime.remaining_cast,data.runtime.remaining_recharge)
    if remaining>math.max(previous.remaining_cast,previous.remaining_recharge) then wand.cool_total=remaining end
    remember(c,data)
    return true
end

function M.changed(inst)
    local c=inst.components.container
    local wand=inst.components.nw_wand
    if c._nw_syncing or not M.current(c,wand.data) then return end
    if c._nw_transfer then c._nw_dirty=true;return end
    c._nw_syncing=true
    local ok,changed=pcall(commit,c,wand,wand.data)
    c._nw_syncing=nil
    if not ok then error(changed,0) end
    if changed then wand:Sync() end
end

return M
