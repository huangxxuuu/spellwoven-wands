local C=require("nw/constants/prefabs").wand_visual
local Visual = require("nw/visual")
local assets = {Asset("ANIM", "anim/nw_parts.zip"),Asset("ANIM","anim/nw_torch_layers.zip")}
local function refresh(inst)
    if inst._local_visual and inst._local_visual:IsValid() then
        Visual.apply(inst._local_visual,inst._look:value(),"held",inst._broken:value(),inst._nw_glow_active:value())
    end
end
local function attach(inst)
    local parent = inst.entity:GetParent()
    if not parent then return false end
    local child = CreateEntity()
    child.entity:AddTransform()
    child.entity:AddAnimState()
    child.entity:AddFollower()
    child:AddTag("FX")
    child.persists = false
    child.entity:SetParent(parent.entity)
    child.Follower:FollowSymbol(parent.GUID, "swap_object", 0, 0, 0, true)
    child.AnimState:SetFinalOffset(C.final_offset)
    inst._local_visual = child
    refresh(inst)
    return true
end
local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddLight()
    inst.entity:AddNetwork()
    inst:AddTag("FX")
    inst._look = net_ushortint(inst.GUID, "nw_visual.look", "nw_visualdirty")
    inst._broken = net_bool(inst.GUID,"nw_visual.broken","nw_visualdirty")
    require("nw/wand_glow").bind(inst,true,refresh)
    inst.entity:SetPristine()
    inst.persists = false
    if TheWorld.ismastersim then
        function inst:SetLook(look,broken)
            self._look:set(look)
            self._broken:set(broken)
            refresh(self)
        end
    end
    if not TheNet:IsDedicated() then
        inst:ListenForEvent("nw_visualdirty", refresh)
        inst._attach_task = inst:DoPeriodicTask(C.attach_period, function()
            if attach(inst) then inst._attach_task:Cancel(); inst._attach_task = nil end
        end, 0)
        inst:ListenForEvent("onremove", function()
            if inst._local_visual and inst._local_visual:IsValid() then inst._local_visual:Remove() end
            inst._local_visual=nil
        end)
    end
    return inst
end
return Prefab("nw_wand_visual", fn, assets)
