local C=require("nw/constants/field_runtime").ground
local Components=require("nw/spell_components")
local M={}
function M.applies(p)
    return p and Components.of(p).ground
end
function M.surface(x,z)
    local map=TheWorld.Map
    if not map or not map.IsOceanAtPoint then return "land" end
    local boat=map.GetPlatformAtPoint and map:GetPlatformAtPoint(x,z)
    if boat then return boat end
    return map:IsOceanAtPoint(x,0,z) and "ocean" or "land"
end
function M.sink(inst)
    local x,_,z=inst.Transform:GetWorldPosition()
    if M.surface(x,z)~="ocean" then return false end
    local splash=SpawnPrefab("splash_sink")
    if splash then splash.Transform:SetPosition(x,0,z) end
    inst:Remove()
    return true
end
function M.clip(s,x,z,nx,nz)
    if not M.applies(s.p) then return end
    local surface=M.surface(x,z)
    local dx,dz=nx-x,nz-z
    local length=math.sqrt(dx^2+dz^2)
    local n=math.max(1,math.ceil(length/C.sample_distance))
    for i=1,n do
        local t=i/n
        if M.surface(x+dx*t,z+dz*t)~=surface then
            local lo,hi=(i-1)/n,t
            for _=1,C.refine_steps do
                local mid=(lo+hi)/2
                if M.surface(x+dx*mid,z+dz*mid)==surface then lo=mid else hi=mid end
            end
            return math.max(0,lo-C.shore_padding/math.max(C.shore_padding,length))
        end
    end
end
return M
