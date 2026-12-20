-- Equipment, recharge and editor polling are independent lifetimes. Keep the
-- original per-item phase when an idle item becomes active partway through it.
local PERIOD = require("nw/constants/prefabs").wand.update_period
local Phase = require("nw/periodic_phase")
local M = {}

function M.schedule(inst, period, callback)
    return Phase.start(inst, inst._nw_update_origin, period, callback)
end

local function recovering(data)
    if not data then return false end
    local r = data.runtime
    return r.mana < data.stats.mana_max or r.remaining_cast > 0 or r.remaining_recharge > 0
end

local function tick(inst)
    if inst._nw_passives then require("nw/passives").tick(inst) end
    local wand = inst.components.nw_wand
    if recovering(wand.data) then
        wand:UpdateTime()
    elseif not inst._nw_passives then
        M.refresh(inst)
    end
end

function M.refresh(inst)
    if not inst._nw_update_origin then return end
    if inst._nw_passives or recovering(inst.components.nw_wand.data) then
        if not inst._nw_update_task then
            inst._nw_update_task = M.schedule(inst, PERIOD, tick)
        end
    elseif inst._nw_update_task then
        inst._nw_update_task:Cancel()
        inst._nw_update_task = nil
    end
end

function M.bind(inst)
    inst._nw_update_origin = Phase.origin()
    inst:ListenForEvent("equipped", M.refresh)
    inst:ListenForEvent("unequipped", M.refresh)
    M.refresh(inst)
end

return M
