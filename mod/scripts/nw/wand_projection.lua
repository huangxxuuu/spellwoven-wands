-- Server-owned view of one wand. Config values change on edit/load. Mana and
-- cooldown advance independently, including while the wand is in a backpack.
local C = require("nw/constants/wands")
local Status = require("nw/cast_status")
local Container = require("nw/wand_container")
local Recharge = require("nw/wand_recharge")
local Visual = require("nw/visual")
local Passives = require("nw/passives")
local M = {}

local function readiness(wand, view)
    local inst, r = wand.inst, wand.data.runtime
    if not inst._nw_cancast then return end
    local plan, err
    if r.remaining_cast <= C.cast.cooldown_epsilon and r.remaining_recharge <= C.cast.cooldown_epsilon then
        plan, err = wand:ReadyPlan()
    else
        err = "COOLDOWN"
    end
    local ready = plan ~= nil and plan.projectile_count > 0
    if ready ~= view.ready then
        inst._nw_cancast:set(ready)
        view.ready = ready
    end
    if inst._nw_castreason then
        local reason = Status.reason(plan, err)
        if reason ~= view.reason then
            inst._nw_castreason:set(reason)
            view.reason = reason
        end
    end
end

local function meters(wand, view)
    local inst, r = wand.inst, wand.data.runtime
    local mana = math.floor(r.mana)
    if mana ~= view.mana then
        inst._nw_mana:set(mana)
        view.mana = mana
    end
    local remaining = math.max(r.remaining_cast, r.remaining_recharge)
    wand.cool_total = remaining>0 and math.max(wand.cool_total or 0, remaining) or 0
    -- A new recharge with the same rounded display value still has to
    -- restart the native inventory tile's interpolation.
    Recharge.sync(wand)
    if not inst._nw_cards then return end
    local cooldown = math.min(C.network.max_cooldown, math.ceil(remaining * C.network.cooldown_units))
    local total = math.min(C.network.max_cooldown, math.ceil(wand.cool_total * C.network.cooldown_units))
    if cooldown ~= view.cooldown then
        inst._nw_cooldown:set(cooldown)
        view.cooldown = cooldown
    end
    if total ~= view.total then
        inst._nw_cooltotal:set(total)
        view.total = total
    end
end

local function appearance(inst, data)
    local look, broken = Visual.from_data(data), data.broken == true
    local light = Passives.loadout(inst,data).wand_light
    local glow_changed = inst:SetWandGlow(not broken and light~=nil,light and light.radius)
    if broken then inst:AddTag("nw_broken") else inst:RemoveTag("nw_broken") end
    if not inst._nw_look then return end
    local look_changed = not inst._nw_ready:value() or inst._nw_look:value() ~= look
        or inst._nw_broken and inst._nw_broken:value() ~= broken
    if look_changed then
        if inst._nw_broken then inst._nw_broken:set(broken) end
        inst._nw_look:set(look)
        inst.components.inventoryitem.atlasname = Visual.atlas(look)
        inst.components.inventoryitem:ChangeImageName(Visual.icon(look, broken))
        if inst._held_visual and inst._held_visual:IsValid() then inst._held_visual:SetLook(look, broken) end
    end
    if glow_changed or look_changed then Visual.apply_dropped(inst, look) end
end

function M.quarantine(wand)
    local inst=wand.inst
    inst._nw_ready:set(false)
    if inst._nw_cancast then inst._nw_cancast:set(false) end
    if inst._nw_castreason then inst._nw_castreason:set("INVALID_SAVE") end
    if inst._nw_capacity then inst._nw_capacity:set(0) end
    local container=inst.components and inst.components.container
    if container then container:Close() end
    if inst._nw_passives then Passives.sync(inst) end
end

function M.sync(wand, clock_only)
    local view = wand._projection
    if not view then view = {};wand._projection = view end
    local inst, data = wand.inst, wand.data
    readiness(wand, view)
    local changed = view.data ~= data or view.revision ~= data.config_revision
    local refresh = not clock_only or changed or view.cards ~= data.cards or view.broken ~= data.broken
        or view.capacity ~= data.stats.capacity or view.maxmana ~= data.stats.mana_max
    if refresh then
        inst._nw_capacity:set(data.stats.capacity)
        Container.sync(inst)
    end
    meters(wand, view)
    if refresh then
        if inst._nw_cards then
            if changed then
                inst._nw_cards:set(require("nw/cards").encode(data.cards, data.stats.capacity))
                inst._nw_stats:set(require("nw/hover_data").encode(data))
            end
            inst._nw_revision:set(data.config_revision or 1)
            inst._nw_maxmana:set(data.stats.mana_max)
        end
        appearance(inst, data)
        inst._nw_ready:set(true)
        view.data, view.revision, view.cards, view.broken = data, data.config_revision, data.cards, data.broken
        view.capacity, view.maxmana = data.stats.capacity, data.stats.mana_max
    end
    if inst._nw_passives then Passives.sync(inst) end
end

return M
