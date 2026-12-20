local M={}
function M.valid(id) return type(id)=="string" and id~="" end
function M.observe(id)
    local identity=TheWorld.components.nw_identity
    if identity.Observe then identity:Observe(id) end
end
-- Reserve the first occurrence of every valid ID before repairing a saved
-- layout. An early missing ID must not take one belonging to a later slot.
function M.reserve(cards,wand_uid,already_observed)
    local used={}
    if M.valid(wand_uid) then
        used[wand_uid]=true
        if not already_observed then M.observe(wand_uid) end
    end
    for slot,card in ipairs(cards) do
        local id=card and card.card_uid
        if M.valid(id) and not used[id] then
            used[id]=slot
            if not already_observed then M.observe(id) end
        end
    end
    return used
end

function M.claim(used,id,already_observed)
    if M.valid(id) and not used[id] then
        if not already_observed then M.observe(id) end
    else
        repeat id=require("nw/wand_factory").uid() until not used[id]
    end
    used[id]=true
    return id
end

function M.unique(cards,id,already_observed)
    return M.claim(M.reserve(cards),id,already_observed)
end

function M.repair(data)
    local used=M.reserve(data.cards,data.wand_uid)
    local changed=false
    for slot,card in ipairs(data.cards) do
        if card and used[card.card_uid]~=slot then
            card.card_uid=M.claim(used,nil)
            changed=true
        end
    end
    if changed then
        local old=data.runtime
        local state=require("nw/compiler").initial(data.cards,data.stats,old.rng_state)
        state.mana=old.mana
        state.remaining_cast=old.remaining_cast
        state.remaining_recharge=old.remaining_recharge
        state.reload_delta=old.reload_delta
        data.runtime=state
        data.config_revision=(data.config_revision or 0)+1
    end
    return changed
end
return M
