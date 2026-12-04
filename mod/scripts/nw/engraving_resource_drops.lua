local M = {}

local pickables = {
    sapling = "sapling", sapling_moon = "sapling",
    grass = "grass", depleted_grass = "grass",
    flower = "flower", bullkelp_plant = "bullkelp_plant",
}

local mines = {
    rock1 = "rock1", rock2 = "rock2",
    rock_flintless = "rock_flintless", rock_flintless_med = "rock_flintless",
    rock_flintless_low = "rock_flintless",
    marbleshrub = "marbleshrub", marbleshrub_short = "marbleshrub",
    marbleshrub_normal = "marbleshrub", marbleshrub_tall = "marbleshrub",
    moonglass_rock = "rock_moon_glass", grotto_moonglass_1 = "rock_moon_glass",
    grotto_moonglass_3 = "rock_moon_glass", grotto_moonglass_4 = "rock_moon_glass",
}

local function collector_position(collector)
    return collector and collector ~= TheWorld and collector:IsValid() and collector:GetPosition() or nil
end

local function hook_barnacles(inst, pay)
    local harvestable = inst.components.harvestable
    local harvest = harvestable.Harvest
    function harvestable:Harvest(picker)
        local success, reason = harvest(self, picker)
        if success then pay(inst, "waterplant", collector_position(picker)) end
        return success, reason
    end

    local shaveable = inst.components.shaveable
    local shave = shaveable.Shave
    function shaveable:Shave(shaver, tool)
        local success, reason = shave(self, shaver, tool)
        if success then pay(inst, "waterplant", collector_position(shaver)) end
        return success, reason
    end
end

local function hook_mine(inst, source, use_worker_position, pay)
    local workable = inst.components.workable
    local work = workable.WorkedBy_Internal
    function workable:WorkedBy_Internal(worker, amount)
        local origin = self:CanBeWorked() and
            ((use_worker_position and collector_position(worker)) or inst:GetPosition())
        work(self, worker, amount)
        if origin and self.workleft <= 0 then
            -- Ordinary rocks are removed when their last hit finishes.
            pay(inst, source, origin)
        end
    end
end

local function hook_moonbase(inst, pay)
    local pickable = inst.components.pickable
    local push_event = inst.PushEvent
    local function staff_name()
        return inst._staffinst and inst._staffinst.prefab or pickable.product
    end
    function inst:PushEvent(event, data)
        local upgrading = event == "timerdone" and data and data.name == "mooncharge"
            and staff_name() == "yellowstaff"
        push_event(self, event, data)
        -- The native event finishes both the normal and skinned staff conversions.
        if upgrading and staff_name() == "opalstaff" then
            pay(self, "moonbase")
        end
    end
end

function M.install(env, pay)
    local function server_prefab(prefab, fn)
        env.AddPrefabPostInit(prefab, function(inst)
            if TheWorld.ismastersim then fn(inst) end
        end)
    end

    for prefab, source in pairs(pickables) do
        server_prefab(prefab, function(inst)
            inst:ListenForEvent("picked", function(plant, data)
                if data and data.picker then
                    local point = source == "bullkelp_plant" and collector_position(data.picker) or nil
                    pay(plant, source, point)
                end
            end)
        end)
    end

    for prefab, source in pairs(mines) do
        local use_worker_position = prefab:find("^grotto_moonglass_") ~= nil
        server_prefab(prefab, function(inst) hook_mine(inst, source, use_worker_position, pay) end)
    end

    server_prefab("waterplant", function(inst) hook_barnacles(inst, pay) end)
    server_prefab("moonbase", function(inst) hook_moonbase(inst, pay) end)
end

return M
