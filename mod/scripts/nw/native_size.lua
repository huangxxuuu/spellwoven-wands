local C=require("nw/constants/native_effects")
local M={}
local Adapter=require("nw/native_adapter")
local simulations=setmetatable({},{__mode="k"})

local function restore(fn,env,temp,...)
    simulations[temp]=nil
    if getfenv(fn)==temp then setfenv(fn,env) end
    return Adapter.result(...)
end

local function invoke(fn,scale,radius,x,z,accept,before,...)
    if type(fn)~="function" then return false end
    if not (type(getfenv)=="function" and type(setfenv)=="function") then return false end
    local ok,env=pcall(getfenv,fn)
    if not ok or type(env)~="table" then return false end
    -- A nested invocation uses its own limits, not the enclosing disk.
    local sim=simulations[env] or env.TheSim
    if not (sim and type(sim.FindEntities)=="function") then return false end
    local proxy=setmetatable({FindEntities=function(_,px,py,pz,r,...)
        local area=r==radius and math.abs(px-x)<C.area_epsilon and math.abs(pz-z)<C.area_epsilon
        if before and not area then return {} end
        if area and scale<1 then r=r*scale end
        local found=sim:FindEntities(px,py,pz,r,...)
        if not area or not accept then return found end
        local selected={}
        for _,e in ipairs(found) do if accept(e) then selected[#selected+1]=e end end
        return selected
    end},{__index=function(_,key)
        local value=sim[key]
        if type(value)=="function" then return function(_,...) return value(sim,...) end end
        return value
    end})
    local temp=setmetatable({TheSim=proxy},{__index=env,__newindex=env})
    local installed=pcall(setfenv,fn,temp)
    if getfenv(fn)~=temp then return false end
    if not installed then setfenv(fn,env);return false end
    simulations[temp]=sim
    if before then
        local function land(...)
            before()
            fn(...)
            return true
        end
        return restore(fn,env,temp,pcall(land,...))
    end
    return restore(fn,env,temp,pcall(fn,...))
end
function M.filtered(fn,scale,radius,x,z,accept,...)
    if scale>=1 and not accept and (not getfenv or not simulations[getfenv(fn)]) then return fn(...) end
    return invoke(fn,scale,radius,x,z,accept,nil,...)
end
function M.call(fn,scale,radius,x,z,...)
    return M.filtered(fn,scale,radius,x,z,nil,...)
end

local function suppress() return false end
function M.bell(fn,inst,owner,scale,x,z)
    local selected=require("nw/native_targeting").context(inst)
    local function extra() require("nw/giant_native").bell(inst,owner,scale) end
    if type(fn)~="function" then return false end
    if not selected and scale>=1 then
        extra()
        fn(inst,owner,nil)
        return true
    end
    local limit=C.bounce.upvalue_limit
    local must=Adapter.upvalue(fn,"AOE_ATTACK_MUST_TAGS",limit)
    local exclude=Adapter.upvalue(fn,"AOE_ATTACK_NO_TAGS",limit)
    if not Adapter.source(fn,"prefabs/dumbbells.lua")
        or type(must)~="table" or must[1]~="_combat" or must[2]~="_health"
        or type(exclude)~="table" or exclude[1]~="FX" or exclude[2]~="NOCLICK"
        or exclude[3]~="DECOR" or exclude[4]~="INLIMBO"
        or type((Adapter.upvalue(fn,"CanDamage",limit)))~="function" then return false end
    -- The selected disk is resolved by giant_native. Suppress the native
    -- disk only once the original callback's environment is protected.
    return invoke(fn,scale,C.bell.radius,x,z,selected and suppress,extra,inst,owner,nil)
end
function M.trident(inst,owner,position,scale,p)
    local x,y,z=position:Get()
    for _,e in ipairs(TheSim:FindEntities(x,y,z,TUNING.TRIDENT.SPELL.RADIUS*scale,nil,{"INLIMBO","outofreach","DECOR"})) do
        if e:IsOnOcean(false) and require("nw/native_targeting").accepts(owner,e,p) then inst:DoWaterExplosionEffect(e,owner,position) end
    end
    local angle=GetRandomWithVariance(C.trident.start_angle,C.trident.angle_variance)
    local radius=TUNING.TRIDENT.SPELL.RADIUS*C.trident.radius_factor*scale
    for _=1,C.trident.spouts do
        angle=angle+C.trident.angle_step
        local dx,dz=radius*math.cos(angle*DEGREES),-radius*math.sin(angle*DEGREES)
        local ox,oz=x+dx,z+dz
        if TheWorld.Map:IsOceanTileAtPoint(ox,y,oz) and not TheWorld.Map:IsVisualGroundAtPoint(ox,y,oz) then
            local boat=TheWorld.Map:GetPlatformAtPoint(ox,oz)
            if boat and require("nw/native_targeting").accepts(owner,boat,p) then
                local bx,_,bz=boat.Transform:GetWorldPosition()
                local lx,lz=ox,oz
                if bx~=ox or bz~=oz then
                    local nx,nz=VecUtil_Normalize(bx-ox,bz-oz)
                    lx,lz=ox+C.trident.leak_offset*scale*nx,oz+C.trident.leak_offset*scale*nz
                end
                boat:PushEvent("spawnnewboatleak",{pt=Vector3(lx,y,lz),leak_size="med_leak",playsoundfx=true})
                if boat.components.boatphysics then boat.components.boatphysics:ApplyForce(dx,dz,C.trident.boat_force) end
            elseif not boat then
                local fx=SpawnPrefab("crab_king_waterspout")
                fx.Transform:SetPosition(ox,y,oz)
                require("nw/projectile_size").visual(fx,scale)
            end
        end
    end
    local ox,oy,oz=owner.Transform:GetWorldPosition()
    for _,e in ipairs(TheSim:FindEntities(ox,oy,oz,TUNING.TRIDENT_FARM_PLANT_INTERACT_RANGE*scale,{"tendable_farmplant"})) do
        if e.components.farmplanttendable and require("nw/native_targeting").accepts(owner,e,p) then e.components.farmplanttendable:TendTo(owner) end
    end
    inst.components.finiteuses:Use(TUNING.TRIDENT.USES/TUNING.TRIDENT.SPELL.USE_COUNT)
end
return M
