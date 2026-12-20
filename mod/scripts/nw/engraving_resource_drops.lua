local M = {}
local adapter=require("nw/method_adapter")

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

-- Share wrappers only within one source and one installation. Keep a foreign
-- component's original method, and bind its owner explicitly if it lacks the
-- usual component.inst link.
local function method_hook(name,wrap)
    local shared=adapter(wrap)
    return function(inst,component)
        local original=component[name]
        if component.inst==inst then component[name]=shared(original)
        else component[name]=wrap(original,inst) end
    end
end

local function barnacle_hook(pay)
    local harvest=method_hook("Harvest",function(original,owner)
        return function(self,picker)
            local inst=owner or self.inst
            local success,reason=original(self,picker)
            if success then pay(inst,"waterplant",collector_position(picker)) end
            return success,reason
        end
    end)
    local shave=method_hook("Shave",function(original,owner)
        return function(self,shaver,tool)
            local inst=owner or self.inst
            local success,reason=original(self,shaver,tool)
            if success then pay(inst,"waterplant",collector_position(shaver)) end
            return success,reason
        end
    end)
    return function(inst)
        harvest(inst,inst.components.harvestable)
        shave(inst,inst.components.shaveable)
    end
end

local function mine_hook(source,use_worker_position,pay)
    local work=method_hook("WorkedBy_Internal",function(original,owner)
        return function(self,worker,amount)
            local inst=owner or self.inst
            -- Ordinary rocks are removed when their last hit finishes.
            local origin=self:CanBeWorked() and
                ((use_worker_position and collector_position(worker)) or inst:GetPosition())
            original(self,worker,amount)
            if origin and self.workleft<=0 then pay(inst,source,origin) end
        end
    end)
    return function(inst) work(inst,inst.components.workable) end
end

local function picked_listener(source,pay)
    return function(plant,data)
        if data and data.picker then
            local point=source=="bullkelp_plant" and collector_position(data.picker) or nil
            pay(plant,source,point)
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
        local picked=picked_listener(source,pay)
        server_prefab(prefab, function(inst)
            inst:ListenForEvent("picked",picked)
        end)
    end

    for prefab, source in pairs(mines) do
        local use_worker_position = prefab:find("^grotto_moonglass_") ~= nil
        server_prefab(prefab,mine_hook(source,use_worker_position,pay))
    end

    server_prefab("waterplant",barnacle_hook(pay))
    server_prefab("moonbase", function(inst) hook_moonbase(inst, pay) end)
end

return M
