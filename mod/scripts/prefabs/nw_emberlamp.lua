local C=require("nw/constants/prefabs").emberlamp
require("prefabutil")

local storage = require("nw/arcane_storage")
local assets = {
    Asset("ANIM", "anim/nw_emberlamp.zip"),
    Asset("ANIM", "anim/ui_chest_1x1.zip"),
    Asset("ATLAS", storage.atlas),
    Asset("IMAGE", "images/inventoryimages/nw_arcane_storage.tex"),
}
local prefabs = { "nw_dust", "collapse_small" }
local BURN_PERIOD = C.burn_period

local function ScaleLamp(inst)
    inst.AnimState:SetScale(storage.LAMP_SCALE, storage.LAMP_SCALE)
end

local function Play(inst, animation, loop)
    if inst._nw_animation ~= animation then
        inst._nw_animation = animation
        inst.AnimState:PlayAnimation(animation, loop or false)
    end
end

local function ShowIdle(inst)
    inst._nw_transition = nil
    Play(inst, (inst._nw_lit and "burn_" or "off_")..inst._nw_fuelstate, inst._nw_lit)
end

local function UpdateLight(inst)
    if inst._nw_lit and inst._nw_fuelstate ~= "empty" then
        inst._nw_lastlitstate = inst._nw_fuelstate
    end
    inst.Light:SetRadius(inst._nw_fuelstate == "full"
        and storage.LIGHT.full_radius or storage.LIGHT.half_radius)
    inst.Light:Enable(inst._nw_lit)
end

local function StopBurnTask(inst)
    if inst._nw_burntask then
        inst._nw_burntask:Cancel()
        inst._nw_burntask = nil
    end
end

local function IsSmartMode(inst)
    return inst._nw_smartmode:value()
end

local function StopSmartTask(inst)
    if inst._nw_smarttask then
        inst._nw_smarttask:Cancel()
        inst._nw_smarttask = nil
    end
end

local function UpdateSmartLight(inst)
    local shouldlight = false
    if TheWorld.state[inst._nw_nightstate] and inst._nw_fuelstate ~= "empty" then
        local x, y, z = inst.Transform:GetWorldPosition()
        local range = inst._nw_lit and C.smart_off_distance or C.smart_on_distance
        shouldlight = IsAnyPlayerInRange(x, y, z, range)
    end
    local machine = inst.components.machine
    if shouldlight and not inst._nw_lit then
        machine:TurnOn()
    elseif not shouldlight and inst._nw_lit then
        machine:TurnOff()
    end
end

local function ScheduleSmartLight(inst)
    if inst:IsSmartMode() and TheWorld.state[inst._nw_nightstate] and inst._nw_fuelstate ~= "empty" then
        if not inst._nw_smarttask then
            inst._nw_smarttask = inst:DoPeriodicTask(C.smart_check_period, UpdateSmartLight)
        end
    else
        StopSmartTask(inst)
    end
end

local function OnNightChanged(inst)
    ScheduleSmartLight(inst)
    UpdateSmartLight(inst)
end

local function SetSmartMode(inst, smart)
    if inst._nw_removing or smart == inst:IsSmartMode() then return false end
    inst._nw_smartmode:set(smart)
    local machine = inst.components.machine
    machine.enabled = not smart
    if smart then
        inst:WatchWorldState(inst._nw_nightstate, OnNightChanged)
        OnNightChanged(inst)
    else
        inst:StopWatchingWorldState(inst._nw_nightstate, OnNightChanged)
        StopSmartTask(inst)
        machine:StopCooldown()
    end
    inst:PushEvent("nw_emberlamp_mode_dirty")
    return true
end

local function ToggleSmartMode(inst)
    return SetSmartMode(inst, not inst:IsSmartMode())
end

local function RefreshFuel(inst, state, count)
    if inst._nw_removing then return end
    inst._nw_fuelstate = state
    if count == 0 then
        inst:AddTag("fueldepleted")
        if inst._nw_lit then
            inst.components.machine:TurnOff()
        end
    else
        inst:RemoveTag("fueldepleted")
    end
    UpdateLight(inst)
    if not inst._nw_transition then ShowIdle(inst) end
    ScheduleSmartLight(inst)
end

local function BurnElapsed(inst, dt, settledebt)
    if (not inst._nw_lit and not settledebt) or dt < 0 or inst._nw_removing then return end
    local container = inst.components.container
    local count = storage.Count(container)
    if count == 0 then
        inst._nw_burnprogress = inst._nw_burnprogress + dt
        inst._nw_storage_refresh()
        return
    end

    local elapsed = inst._nw_burnprogress + dt
    local spent = math.min(count, math.floor(elapsed / storage.DUST_SECONDS))
    inst._nw_burnprogress = spent == count and not settledebt
        and 0 or elapsed - spent * storage.DUST_SECONDS
    if spent > 0 then
        local item = container:GetItemInSlot(1)
        if spent < count then
            item.components.stackable:SetStackSize(count - spent)
        else
            if item.components.stackable then item.components.stackable:SetStackSize(1) end
            container:ConsumeByName("nw_dust", 1)
        end
        inst._nw_storage_refresh()
    end
end

local function SettleClock(inst)
    if inst._nw_settling then return end
    local now = GetTime()
    local previous = inst._nw_lastburntime
    inst._nw_lastburntime = inst._nw_lit and now or nil
    if inst._nw_lit and previous then
        inst._nw_settling = true
        BurnElapsed(inst, math.max(0, now - previous))
        inst._nw_settling = nil
    end
end

local function StartBurnTask(inst)
    if inst._nw_burntask == nil then
        inst._nw_burntask = inst:DoPeriodicTask(BURN_PERIOD, SettleClock)
    end
end

local function TurnOn(inst)
    if inst._nw_lit or storage.Count(inst.components.container) == 0 then return end
    inst._nw_storage_refresh()
    inst._nw_lit = true
    inst._nw_lastburntime = GetTime()
    inst._nw_transition = "ignite"
    Play(inst, "ignite_"..inst._nw_fuelstate)
    UpdateLight(inst)
    StartBurnTask(inst)
    if not POPULATING and not inst:IsAsleep() then
        inst.SoundEmitter:PlaySound("dontstarve/wilson/lantern_on")
    end
end

local function TurnOff(inst)
    local waslit = inst._nw_lit
    inst._nw_lit = false
    inst._nw_lastburntime = nil
    StopBurnTask(inst)
    UpdateLight(inst)
    if waslit then
        local state = inst._nw_lastlitstate or "half"
        inst._nw_transition = "extinguish"
        Play(inst, "extinguish_"..state)
        if not POPULATING and not inst:IsAsleep() then
            inst.SoundEmitter:PlaySound("dontstarve/wilson/lantern_off")
        end
    else
        ShowIdle(inst)
    end
end

local function OnLongUpdate(inst, dt)
    SettleClock(inst)
    if not inst:IsSmartMode() then
        BurnElapsed(inst, math.max(0, dt))
    end
    inst._nw_lastburntime = inst._nw_lit and GetTime() or nil
    ShowIdle(inst)
    if inst:IsSmartMode() then UpdateSmartLight(inst) end
end

local function OnWake(inst)
    SettleClock(inst)
    inst._nw_storage_refresh()
    ShowIdle(inst)
    if inst:IsSmartMode() then UpdateSmartLight(inst) end
end

local function OnSave(inst, data)
    SettleClock(inst)
    data.nw_burnprogress = inst._nw_burnprogress
    data.nw_lit = inst._nw_lit
    data.nw_smartmode = inst:IsSmartMode()
    data.machine = { ison = inst._nw_lit }
end

local function OnLoad(inst, data)
    StopBurnTask(inst)
    local progress = data and tonumber(data.nw_burnprogress) or 0
    inst._nw_burnprogress = math.max(0, progress or 0)
    local restore = data and data.nw_lit
    local smart = data ~= nil and data.nw_smartmode == true
    if restore == nil then restore = inst._nw_restore_on end
    inst._nw_restore_on = nil
    inst._nw_lit = false
    inst._nw_storage_refresh()
    inst._nw_lit = not smart and restore == true and storage.Count(inst.components.container) > 0
    inst.components.machine.ison = inst._nw_lit
    inst._nw_lastburntime = inst._nw_lit and GetTime() or nil
    UpdateLight(inst)
    ShowIdle(inst)
    if inst._nw_lit then StartBurnTask(inst) end
    SetSmartMode(inst, smart)
end

local function OnHammered(inst)
    SettleClock(inst)
    inst._nw_removing = true
    StopBurnTask(inst)
    StopSmartTask(inst)
    inst.components.container:Close()
    inst.components.container:DropEverything()
    inst.components.lootdropper:DropLoot()
    local fx = SpawnPrefab("collapse_small")
    if fx then
        fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
        fx:SetMaterial("stone")
    end
    inst:Remove()
end

local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddLight()
    inst.entity:AddMiniMapEntity()
    inst.MiniMapEntity:SetIcon("nw_emberlamp.tex")
    inst.entity:AddNetwork()

    MakeObstaclePhysics(inst, storage.LAMP_COLLISION_RADIUS)
    inst.AnimState:SetBank("nw_emberlamp")
    inst.AnimState:SetBuild("nw_emberlamp")
    inst.AnimState:PlayAnimation("off_empty")
    ScaleLamp(inst)
    inst:AddTag("structure")
    inst:AddTag("light")
    inst:AddTag("wildfireprotected")
    inst:AddTag("fueldepleted")
    inst.Light:SetIntensity(storage.LIGHT.intensity)
    inst.Light:SetFalloff(storage.LIGHT.falloff)
    inst.Light:SetColour(unpack(storage.LIGHT.colour))
    inst.Light:SetRadius(storage.LIGHT.half_radius)
    inst.Light:Enable(false)
    inst._nw_smartmode = net_bool(inst.GUID, "nw_emberlamp.smartmode", "nw_emberlamp_mode_dirty")
    inst.IsSmartMode = IsSmartMode
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then return inst end

    inst._nw_fuelstate = "empty"
    inst._nw_lit = false
    inst._nw_burnprogress = 0
    inst._nw_animation = "off_empty"
    inst._nw_nightstate = TheWorld:HasTag("cave") and "iscavenight" or "isnight"
    inst.ToggleSmartMode = ToggleSmartMode
    inst:AddComponent("inspectable")
    inst:AddComponent("container")
    local container = inst.components.container
    container:WidgetSetup("nw_emberlamp")
    container:EnableInfiniteStackSize(true)
    local savecontainer = container.OnSave
    container.OnSave = function(self, ...)
        SettleClock(self.inst)
        return savecontainer(self, ...)
    end

    inst:AddComponent("machine")
    local machine = inst.components.machine
    machine.turnonfn = TurnOn
    machine.turnofffn = TurnOff
    machine.cooldowntime = C.machine_cooldown
    machine:SetGroundOnlyMachine(true)
    local machineturnon, machineturnoff = machine.TurnOn, machine.TurnOff
    machine.TurnOn = function(self, target, ...)
        if target == inst and inst:IsSmartMode() then return false end
        if inst._nw_removing or self:IsOn() or storage.Count(container) == 0 then return false end
        BurnElapsed(inst, 0, true)
        if storage.Count(container) == 0 then return false end
        machineturnon(self, target, ...)
        return true
    end
    machine.TurnOff = function(self, target, ...)
        if target == inst and inst:IsSmartMode() then return false end
        SettleClock(inst)
        if not inst._nw_lit and not self:IsOn() then return false end
        machineturnoff(self, target, ...)
        return true
    end
    machine.OnLoad = function(self, data)
        inst._nw_restore_on = data and data.ison == true
    end

    inst:AddComponent("lootdropper")
    inst:AddComponent("workable")
    inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
    inst.components.workable:SetWorkLeft(C.hammer_work)
    inst.components.workable:SetOnFinishCallback(OnHammered)
    inst:ListenForEvent("animover", function()
        if inst._nw_transition then ShowIdle(inst) end
    end)
    inst:ListenForEvent("onremove", StopBurnTask)
    inst:ListenForEvent("onremove", StopSmartTask)
    inst.OnSave = OnSave
    inst.OnLoad = OnLoad
    inst.OnLongUpdate = OnLongUpdate
    inst.OnEntitySleep = SettleClock
    inst.OnEntityWake = OnWake
    storage.Watch(inst, RefreshFuel)
    return inst
end

return Prefab("nw_emberlamp", fn, assets, prefabs),
    MakePlacer("nw_emberlamp_placer", "nw_emberlamp", "nw_emberlamp", "off_empty",
        nil, nil, nil, nil, nil, nil, ScaleLamp)
