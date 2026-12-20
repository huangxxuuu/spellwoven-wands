local C=require("nw/constants/world_bounds")
local Limits=require("nw/spell_limits")
local Registry=require("nw/cleanup_registry")
local M={}
local MARGIN=C.margin
local wall_tiles
local function playable(map,x,z) return map:IsAboveGroundAtPoint(x,0,z,true) end

-- Only the order of geometry probes is shared. Coastlines, docks and walls
-- can change, so tile contents and the result of each probe stay live.
local offsets,offset_reach
local function nearest_first(reach)
    if reach==offset_reach then return offsets end
    local list={}
    for dx=-reach,reach do
        for dz=-reach,reach do
            list[#list+1]={dx=dx,dz=dz,distance=dx*dx+dz*dz}
        end
    end
    table.sort(list,function(a,b) return a.distance<b.distance end)
    offsets,offset_reach=list,reach
    return list
end

function M.outside(x,z)
    if not Limits.boundary_cleanup then return false end
    local map=TheWorld and TheWorld.Map
    if not map or not map.IsAboveGroundAtPoint then return false end
    if playable(map,x,z) then return false end
    if not wall_tiles then
        wall_tiles={}
        for name,id in pairs(GROUND or {}) do
            if name:sub(1,5)=="WALL_" then wall_tiles[id]=true end
        end
    end
    local tile=map:GetTileAtPoint(x,0,z)
    if wall_tiles[tile] or TheWorld.CanFlyingCrossBarriers and not TheWorld:CanFlyingCrossBarriers()
        and map:IsImpassableTileAtPoint(x,0,z) then return true end
    local scale=TILE_SCALE or C.tile_scale
    local tx,tz=map:GetTileCoordsAtPoint(x,0,z)
    local reach=math.ceil(MARGIN/scale)+1
    local w,h=map:GetSize()
    for _,offset in ipairs(nearest_first(reach)) do
        local ix,iz=tx+offset.dx,tz+offset.dz
        if ix>=0 and ix<w and iz>=0 and iz<h then
            local cx,_,cz=map:GetTileCenterPoint(ix,iz)
            local dx,dz=math.max(0,math.abs(cx-x)-scale/2),math.max(0,math.abs(cz-z)-scale/2)
            if dx*dx+dz*dz<MARGIN*MARGIN and playable(map,cx,cz) then return false end
        end
    end
    return true
end

function M.clip(x,z,nx,nz)
    if not Limits.boundary_cleanup then return end
    if M.outside(x,z) then return 0 end
    local dx,dz=nx-x,nz-z
    if dx==0 and dz==0 then return end
    local steps=math.max(1,math.ceil(math.sqrt(dx*dx+dz*dz)*C.clip_steps_per_unit))
    for i=1,steps do
        local hi=i/steps
        if M.outside(x+dx*hi,z+dz*hi) then
            local lo=(i-1)/steps
            for _=1,C.bisection_steps do
                local mid=(lo+hi)/2
                if M.outside(x+dx*mid,z+dz*mid) then hi=mid else lo=mid end
            end
            return lo
        end
    end
end

local function tick(world)
    local pool=world._nw_boundary_entities
    for inst,previous in pairs(pool.items) do
        if inst:IsValid() then
            local x,_,z=inst.Transform:GetWorldPosition()
            if x~=previous.x or z~=previous.z then
                -- Disabled watches still sample the preceding frame. Otherwise
                -- resuming could sweep across the entire disabled interval.
                if Limits.boundary_cleanup and M.clip(previous.x,previous.z,x,z) then inst:Remove()
                else previous.x,previous.z=x,z end
            end
        end
    end
end

function M.watch(inst)
    inst._nw_boundary_candidate=true
    Registry.add(TheWorld,"boundary_cleanup",inst)
    if not Limits.boundary_cleanup
        or not TheWorld.Map or not TheWorld.Map.IsAboveGroundAtPoint then return true end
    local x,_,z=inst.Transform:GetWorldPosition()
    if M.outside(x,z) then inst:Remove();return false end
    if inst._nw_boundary_watched then return true end
    inst._nw_boundary_watched=true
    local pool=TheWorld._nw_boundary_entities
    if not pool then pool={items={}};TheWorld._nw_boundary_entities=pool end
    pool.items[inst]={x=x,z=z}
    inst:ListenForEvent("onremove",function()
        pool.items[inst]=nil
        if not next(pool.items) and pool.task then pool.task:Cancel();pool.task=nil end
    end)
    if not pool.task then pool.task=TheWorld:DoPeriodicTask(FRAMES,tick) end
    return true
end
function M.refresh(world,enabled)
    Registry.refresh(world,"boundary_cleanup",enabled and M.watch or nil)
end
return M
