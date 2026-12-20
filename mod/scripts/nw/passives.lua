local D=require("nw/definitions").spells
local Target=require("nw/targeting")
local M={}

-- Held effects and dropped light read the same slots. A second copy of a
-- passive supplies the same ability, never a second listener or follower.
function M.loadout(inst,data)
    local cached=inst._nw_passive_slots
    if cached and cached.cards==data.cards and cached.revision==data.config_revision then return cached end
    local slots={cards=data.cards,revision=data.config_revision}
    for _,card in pairs(data.cards) do
        local d=card and D[card.spell_id]
        if d and d.kind=="passive" then
            for key in pairs(d.components) do slots[key]=d end
        end
    end
    inst._nw_passive_slots=slots
    return slots
end

-- The spirit belongs to the equipped item. No stored entity,
-- projectile, field, or independent attack task survives an equipment change.
local function drop(s,key)
    local fx=s[key]
    s[key]=nil
    if fx and fx:IsValid() then fx:Remove() end
end

local function stop(s)
    local held=s.wand._held_visual
    if held and held:IsValid() then held:SetWandGlow(false) end
    drop(s,"ghost")
end

local function active(inst,s)
    local owner=s.owner
    if not owner:IsValid() or s.world~=TheWorld or not Target.valid(owner) then return false end
    local c=owner.components
    return c.health and c.inventory and c.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)==inst
end

function M.sync(inst)
    local s=inst._nw_passives
    if not s then return end
    local data=inst.components.nw_wand.data
    if not data or data.broken or not active(inst,s) then stop(s);return end
    local slots=M.loadout(inst,data)
    if slots.companion~=s.companion then
        drop(s,"ghost")
        s.companion=slots.companion
    end
    s.retaliate=slots.retaliate
    local light=slots.wand_light
    if inst._held_visual and inst._held_visual:IsValid() then
        inst._held_visual:SetWandGlow(light~=nil,light and light.radius)
    end
    if s.companion and (not s.ghost or not s.ghost:IsValid()) then
        s.ghost=SpawnPrefab(s.companion.components.companion)
        s.ghost:Orbit(s.owner)
    end
    -- Inventory can equip before the journal loads. Recheck the live
    -- journal on sync so its restored first-use times take precedence.
    local journal=s.owner.components.nw_spelljournal
    if journal then
        if light then journal:RecordPassive(light.id) end
        if s.ghost then journal:RecordPassive(s.companion.id) end
    end
end

local function attacker(owner,e)
    if not Target.allowed(owner,e) or Target.object(e) then return false end
    local follower=e.components.follower
    return not (follower and follower.leader)
end

local function retaliate(inst,s,data)
    -- Combat may also send "attacked" for a redirected hit. Only a hit
    -- resolved against this wearer qualifies, regardless of current aggro.
    if not data or data.redirected or (data.damageresolved or 0)<=0
        or not inst:IsValid() or inst._nw_passives~=s then return end
    -- Equip can precede assignment of the hands slot by Inventory.
    M.sync(inst)
    local owner,e,d,ghost=s.owner,data.attacker,s.retaliate,s.ghost
    if not ghost or not d then return end
    local now,key=GetTime(),d.components.retaliate.cooldown
    if now<(owner[key] or 0) or not attacker(owner,e) or owner:GetDistanceSqToInst(e)>d.radius*d.radius then return end
    -- Share this transient cooldown across wand swaps on the same player.
    owner[key]=now+d.interval
    ghost:Strike(e,function()
        local wand=inst:IsValid() and inst.components.nw_wand
        return wand and wand.data and not wand.data.broken and inst._nw_passives==s
            and s.ghost==ghost and ghost:IsValid() and active(inst,s) and attacker(owner,e)
    end,function()
        return Target.damage(owner,e,d.damage,{},d)
    end)
end

function M.tick(inst)
    local s=inst._nw_passives
    if not s then return end
    if s.world~=TheWorld or not s.owner:IsValid() then M.unequip(inst);return end
    M.sync(inst)
end

function M.unequip(inst)
    local s=inst._nw_passives
    if not s then return end
    inst._nw_passives=nil
    inst:RemoveEventCallback("attacked",s.onattacked,s.owner)
    inst:RemoveEventCallback("onremove",s.detach,s.owner)
    inst:RemoveEventCallback("death",s.stop,s.owner)
    inst:RemoveEventCallback("ms_becameghost",s.stop,s.owner)
    stop(s)
end

function M.equip(inst,owner)
    if not TheWorld.ismastersim then return end
    M.unequip(inst)
    local s={wand=inst,owner=owner,world=TheWorld}
    inst._nw_passives=s
    s.detach=function() M.unequip(inst) end
    s.stop=function() stop(s) end
    s.onattacked=function(_,data) retaliate(inst,s,data) end
    inst:ListenForEvent("attacked",s.onattacked,owner)
    inst:ListenForEvent("onremove",s.detach,owner)
    inst:ListenForEvent("death",s.stop,owner)
    inst:ListenForEvent("ms_becameghost",s.stop,owner)
    M.sync(inst)
end

return M
