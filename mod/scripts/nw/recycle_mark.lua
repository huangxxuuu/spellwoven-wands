local C=require("nw/constants/visuals/recycle_mark")
local M={}
local function refresh(item)
    if TheNet:IsDedicated() then return end
    if not item._nw_mark:value() then
        if item._nw_outline then item._nw_outline:Remove();item._nw_outline=nil end
        return
    end
    if item._nw_outline then return end
    local glow=CreateEntity()
    glow.entity:AddTransform();glow.entity:AddAnimState()
    glow:AddTag("FX");glow:AddTag("NOCLICK");glow.persists=false
    glow.entity:SetParent(item.entity)
    item._nw_draw_mark(glow,item)
    glow.Transform:SetScale(C.scale,C.scale,C.scale)
    glow.AnimState:SetFinalOffset(C.offset)
    glow.AnimState:SetLightOverride(C.light)
    glow.AnimState:SetAddColour(unpack(C.colour))
    glow.AnimState:SetBloomEffectHandle("shaders/anim.ksh")
    item._nw_outline=glow
end

local function set_mark(item,enabled)
    item._nw_mark:set(enabled)
    refresh(item)
end

function M.attach(item,draw)
    item._nw_mark=net_bool(item.GUID,"nw_recycle.mark","nw_markdirty")
    item._nw_draw_mark=draw
    item:ListenForEvent("nw_markdirty",refresh)
    item.SetNWMarked=set_mark
    if not TheWorld.ismastersim then item:DoTaskInTime(0,refresh) end
end
return M
