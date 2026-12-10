local Visual = require("nw/elemental_trail_visual")
local assets = { Asset("ANIM", "anim/" .. Visual.bank .. ".zip") }
local DIRTY = "nw_elemental_trail_dirty"

local function set_trail(inst, dx, dz, mask, lifetime, owner)
    inst._nw_elemental_trail_dx:set(dx)
    inst._nw_elemental_trail_dz:set(dz)
    inst._nw_elemental_trail_time:set(lifetime)
    inst._nw_trail_userid:set(owner and owner.userid or "")
    inst._nw_elemental_trail_mask:set(mask)
    if not TheNet:IsDedicated() then Visual.attach(inst) end
    inst:DoTaskInTime(lifetime, inst.Remove)
end

local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddNetwork()
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst.persists = false

    inst._nw_elemental_trail_dx = net_float(inst.GUID, "nw_elemental_trail.dx")
    inst._nw_elemental_trail_dz = net_float(inst.GUID, "nw_elemental_trail.dz")
    inst._nw_elemental_trail_time = net_float(inst.GUID, "nw_elemental_trail.lifetime")
    inst._nw_trail_userid = net_string(inst.GUID, "nw_elemental_trail.userid")
    inst._nw_elemental_trail_mask = net_smallbyte(inst.GUID, "nw_elemental_trail.mask", DIRTY)
    inst.entity:SetPristine()

    if TheWorld.ismastersim then
        inst.SetTrail = set_trail
    else
        inst:ListenForEvent(DIRTY, Visual.attach)
        inst:DoTaskInTime(0, Visual.attach)
    end
    return inst
end

return Prefab("nw_elemental_trail_fx", fn, assets)
