local C=require("nw/constants/native_effects").reel
local Limits=require("nw/spell_limits")
local M={target_tags={"oceanfishable","_inventoryitem","pickable","kelp"}}

function M.is_landing_point(point)
    local map=TheWorld.Map
    local x,y,z=point:Get()
    -- The visual shoreline can extend into water and count as passable.
    return map:IsLandTileAtPoint(x,y,z) or map:GetPlatformAtPoint(x,y,z)~=nil
end

local function can_harvest(target)
    local pickable=target.components.pickable
    local lootdropper=target.components.lootdropper
    return pickable and pickable:CanBePicked()
        and not (pickable.droppicked and lootdropper)
        and (pickable.product or pickable.use_lootdropper_for_product and lootdropper)
end

function M.can_salvage(target)
    if target:HasTag("NOCLICK") or not target:IsOnOcean(false) then return false end
    local inventory=target.components.inventoryitem
    if inventory then
        local floater=target.components.floater
        return inventory.canbepickedup and not inventory:IsHeld() and not target.entity:GetParent()
            and floater and floater:IsFloating()
    end
    return target.prefab=="bullkelp_plant" or can_harvest(target)
end

function M.launch(item,pos,dest)
    local flight=item.components.complexprojectile
    if not flight then
        item.Transform:SetPosition(dest:Get())
        return
    end

    item.Transform:SetPosition(pos:Get())
    flight:SetGravity(C.gravity)
    flight:SetLaunchOffset(Vector3(0,C.launch_height,0))
    flight:SetTargetOffset(Vector3(0,C.target_height,0))
    local speed=flight:CalculateMinimumSpeedForDistance((dest-pos):Length())
    flight:SetHorizontalSpeed(math.min(Limits.max_speed,math.max(C.min_speed,speed)))
    local onland=flight.onhitfn
    if onland then
        flight:SetOnHit(function(inst,attacker,hit)
            inst.Physics:Teleport(dest.x,0,dest.z)
            flight:SetOnHit(onland)
            onland(inst,attacker,hit)
        end)
    end
    flight:Launch(dest,item)
end

local function launch_loot(item,pos,dest)
    if not item:IsValid() or item:IsInLimbo() or item.entity:GetParent() then return end
    local inventory=item.components.inventoryitem
    if inventory and inventory:IsHeld() then return end
    if inventory then inventory:SetLanded(false,false) end

    if not item.Physics or item.components.complexprojectile or item.components.projectile then
        if item.Physics then
            item.Physics:Stop()
            item.Physics:Teleport(dest.x,0,dest.z)
        else
            item.Transform:SetPosition(dest.x,0,dest.z)
        end
        if inventory then inventory:SetLanded(true,false) end
        return true
    end

    local flight=item:AddComponent("complexprojectile")
    local function cancel(inst)
        inst:RemoveEventCallback("onpickup",cancel)
        inst:RemoveEventCallback("enterlimbo",cancel)
        if inst.components.complexprojectile==flight then
            if inst:HasTag("activeprojectile") then flight:Cancel() end
            inst:RemoveComponent("complexprojectile")
        end
    end
    item:ListenForEvent("onpickup",cancel)
    item:ListenForEvent("enterlimbo",cancel)
    flight:SetOnHit(function(inst)
        cancel(inst)
        if inventory then inventory:SetLanded(true,false) end
    end)
    M.launch(item,pos,Vector3(dest.x,0,dest.z))
    return true
end

function M.salvage(target,pos,dest)
    if not M.is_landing_point(dest) then return false end
    if target.components.inventoryitem then return launch_loot(target,pos,dest) end

    local items
    if can_harvest(target) then
        local _,loot=target.components.pickable:Pick(TheWorld)
        items=loot
    end
    items=items or {}
    if target.prefab=="bullkelp_plant" then
        -- Match the original plant's yield when it washes ashore.
        local root=SpawnPrefab("bullkelp_root")
        if root then
            if target:IsValid() then target:Remove() end
            items[#items+1]=root
        end
    end
    local launched=false
    for _,item in ipairs(items) do
        if launch_loot(item,pos,dest) then launched=true end
    end
    return launched
end

return M
