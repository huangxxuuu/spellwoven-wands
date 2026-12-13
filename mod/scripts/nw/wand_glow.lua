-- All painted pieces are symbols in the wand's own animation. Only the
-- complete held wand follows swap_object. No secondary follower or FX clock.
local C=require("nw/constants/prefabs").spell_fx
local radius=require("nw/definitions").spells.torch.radius
local M={}

local opacity={
    halo_1=.37,halo_2=.26,ring_a=.14,ring_b=.09,core_gleam=.18,
    soft1=.77,soft2=.62,diamond1=.68,
}

local function paint(anim,key,alpha)
    local symbol="glow_"..key
    anim:OverrideSymbol(symbol,"nw_torch_layers",key)
    anim:SetSymbolMultColour(symbol,1,1,1,alpha)
    -- The wand supplies real light. Only the luminous art is fullbright.
    anim:SetSymbolLightOverride(symbol,1)
end

function M.decorate(anim,pose,head)
    for key,alpha in pairs(opacity) do paint(anim,key,alpha) end
    local wide=pose=="floating" or head:find("plain",1,true)
    paint(anim,"wide_halo",wide and .24 or .08)
end

function M.bind(inst,held,refresh)
    inst._nw_glow_active=net_bool(inst.GUID,"nw_wand.glow",held and "nw_visualdirty" or "nw_lookdirty")
    inst.Light:SetRadius(radius)
    inst.Light:SetIntensity(C.light_intensity)
    inst.Light:SetFalloff(C.light_falloff)
    inst.Light:SetColour(unpack(C.light_colour))
    inst.Light:Enable(false)
    if not TheWorld.ismastersim then return end

    local function sync()
        -- An equipped inventory item is in limbo. Its visible held wand
        -- owns the light instead, so there is never a second light on the player.
        local item=inst.components.inventoryitem
        local world=not inst:IsInLimbo() and not (item and item.owner)
        inst.Light:Enable(inst._nw_glow_active:value() and (held or world))
    end
    if not held then
        inst:ListenForEvent("enterlimbo",sync)
        -- ReturnToScene enables any Light, including on an empty/broken wand.
        inst:ListenForEvent("exitlimbo",sync)
    end
    function inst:SetWandGlow(active)
        if self._nw_glow_active:value()==active then return false end
        self._nw_glow_active:set(active)
        sync()
        if refresh then refresh(self) end
        return true
    end
end
return M
