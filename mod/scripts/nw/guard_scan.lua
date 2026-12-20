-- Fallback for native and third-party shots, including untagged projectiles
-- and FX. One task per owner, independent of any particular ring's lifetime.
local Geometry=require("nw/geometry")
local EXCLUDE={"INLIMBO","DECOR","nw_guard_field"}
local M={}

local function reaches(e,x,z,band)
    local ex,_,ez=e.Transform:GetWorldPosition()
    local dx,dz=ex-x,ez-z
    if dx*dx+dz*dz<=band.radius_sq then return true end
    if e.Physics then
        local vx,_,vz=e.Physics:GetVelocity()
        return dx*vx+dz*vz<0 and Geometry.hit(ex,ez,ex+vx*FRAMES,ez+vz*FRAMES,x,z,band.radius)
    end
end

local function scan(group,ring,x,z)
    local guard,owner=group.guard,group.owner
    local band=ring._nw_guard_band
    local changed=false
    for _,e in ipairs(TheSim:FindEntities(x,0,z,band.reach,nil,EXCLUDE)) do
        -- Predict only for carriers without their own clipped guard sweep.
        if not (e._shot and e._shot.guard_sweep) and guard.accepts(e,owner)
            and reaches(e,x,z,band) and guard.consume(ring,e) then
            changed=true
            if not ring:IsValid() or not owner:IsValid() then break end
        end
    end
    return changed
end

local function compact(group)
    local count=0
    for i=1,#group do
        local ring=group[i]
        if ring then
            count=count+1
            group[count]=ring
            ring._nw_guard_slot=count
        end
    end
    for i=count+1,#group do group[i]=nil end
    group.dirty=nil
end

local function update(group)
    local owner=group.owner
    local tick=GetTick()
    local pass=group.pass+1
    local x,z
    -- The numeric upper bound is fixed before any removal callbacks run.
    -- Newly created rings can intercept immediately, but first poll next tick.
    for i=1,#group do
        local ring=group[i]
        if ring and ring._nw_guard_born<tick and ring._nw_guard_left>0 then
            if not owner:IsValid() then
                ring:Remove()
            else
                local band=ring._nw_guard_band
                if band.miss~=pass then
                    if not x then
                        local px,_,pz=owner.Transform:GetWorldPosition()
                        x,z=px,pz
                    end
                    if scan(group,ring,x,z) then
                        -- Removing a projectile can move the owner or create
                        -- another shot. The next ring needs a fresh query.
                        pass=pass+1
                        x=nil
                    else
                        band.miss=pass
                        if band.count==group.live then break end
                    end
                end
            end
        end
    end
    group.pass=pass
    if group.dirty then compact(group) end
end

local function detach(ring)
    local group=ring._nw_guard_group
    local band=ring._nw_guard_band
    local world=group.world
    group.guards[ring]=nil
    if world._nw_guards==group.guards then
        world._nw_guard_count=world._nw_guard_count-1
        if world._nw_guard_count==0 then world._nw_guards,world._nw_guard_count=nil,nil end
    end
    group[ring._nw_guard_slot]=false
    ring._nw_guard_group,ring._nw_guard_band,ring._nw_guard_slot=nil,nil,nil
    group.dirty=true
    band.count=band.count-1
    if band.count==0 then
        local ranges=group.bands[band.radius]
        ranges[band.padding]=nil
        if not next(ranges) then group.bands[band.radius]=nil end
    end
    group.live=group.live-1
    if group.live==0 then
        group.task:Cancel()
        if group.owner._nw_guard_scan==group then group.owner._nw_guard_scan=nil end
    end
end

function M.add(ring,owner,padding,guard)
    local group=owner._nw_guard_scan
    if not group then
        local world=TheWorld
        local guards=world._nw_guards or {}
        world._nw_guards=guards
        group={owner=owner,world=world,guards=guards,guard=guard,bands={},live=0,pass=0}
        owner._nw_guard_scan=group
        group.task=world:DoPeriodicTask(FRAMES,function() update(group) end,0)
    end
    group.guards[ring]=true
    group.world._nw_guard_count=(group.world._nw_guard_count or 0)+1
    local radius=ring._nw_guard_radius
    local ranges=group.bands[radius]
    if not ranges then ranges={};group.bands[radius]=ranges end
    local band=ranges[padding]
    if not band then
        band={count=0,radius=radius,radius_sq=radius*radius,padding=padding,reach=radius+padding}
        ranges[padding]=band
    end
    band.count=band.count+1
    group.live=group.live+1
    local slot=#group+1
    group[slot]=ring
    ring._nw_guard_group,ring._nw_guard_band,ring._nw_guard_slot=group,band,slot
    ring._nw_guard_born=GetTick()
    ring:ListenForEvent("onremove",detach)
end

return M
