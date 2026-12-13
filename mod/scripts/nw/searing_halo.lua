local Size=require("nw/projectile_size")
local Colour=require("nw/constants/prefabs").projectile.halo_colour
local NATIVE_DIAMETER=6 -- world units baked by tools/build_searing_halo.py
local M={}

function M.create()
    local ring=CreateEntity()
    ring.entity:AddTransform()
    ring.entity:AddAnimState()
    ring.entity:AddNetwork()
    ring:AddTag("FX")
    ring:AddTag("NOCLICK")
    local anim=ring.AnimState
    anim:SetBank("nw_searing_halo")
    anim:SetBuild("nw_searing_halo")
    anim:SetOrientation(ANIM_ORIENTATION.OnGround)
    anim:SetLayer(LAYER_BACKGROUND)
    anim:SetSortOrder(1)
    anim:SetMultColour(unpack(Colour))
    anim:PlayAnimation("idle",true)
    ring.entity:SetPristine()
    ring.persists=false
    return ring
end

function M.attach(parent,p)
    local ring=SpawnPrefab("nw_searing_halo")
    ring.entity:SetParent(parent.entity)
    -- Keep an ordinary spark at native scale. Fields may already inherit size.
    local sx,sy,sz=parent.Transform:GetScale()
    if sx~=1 or sy~=1 or sz~=1 then ring.Transform:SetScale(1/sx,1/sy,1/sz) end
    local scale=2*Size.halo_radius(p)/NATIVE_DIAMETER
    if scale~=1 then ring.AnimState:SetScale(scale,scale) end
    parent:ListenForEvent("onremove",function() if ring:IsValid() then ring:Remove() end end)
    return ring
end

return M
