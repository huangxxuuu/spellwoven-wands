local Geometry=require("nw/geometry")
local adapt=require("nw/method_adapter")
local Scan=require("nw/guard_scan")
local M={}
local function tagged(e)
    if e.HasAnyTag then return e:HasAnyTag("projectile","activeprojectile") end
    return e:HasTag("projectile") or e:HasTag("activeprojectile")
end
local function source(e,p)
    local owner=e._shot and e._shot.owner or p and (p.owner or p.attacker)
        or e.owner or e.attacker or e._nw_owner
    if owner and owner.components.inventoryitem then owner=owner.components.inventoryitem.owner or owner end
    return owner
end
function M.accepts(e,owner)
    if not e:IsValid() or e==owner or e._nw_intercepted then return false end
    if e._nw_controller and e._nw_controller:IsValid() then return false end
    -- Some shots only have a component or _shot, with neither public tag.
    local c=e.components
    local p=c.projectile or c.complexprojectile
    if not (p or e._shot or tagged(e)) then return false end
    local actor=source(e,p)
    if not e._shot and p and not actor and not tagged(e) then return false end
    if p and p.IsThrown and not p:IsThrown() then return false end
    if actor==owner then return false end
    if actor and actor.components.follower and actor.components.follower.leader==owner then return false end
    return true
end
function M.consume(ring,e)
    if not ring:IsValid() or ring._nw_guard_left<=0 or e._nw_intercepted then return false end
    ring._nw_guard_left=ring._nw_guard_left-1
    e._nw_intercepted=true
    e:Remove()
    if not ring:IsValid() then return true end
    require("nw/field_stages").guard(ring,ring._nw_guard_left)
    if ring._nw_guard_left==0 and ring:IsValid() then ring:Remove() end
    return true
end
function M.intercept(e,x,z,nx,nz,target)
    local guards=TheWorld._nw_guards
    if not guards then return false end
    local dx,dz=nx-x,nz-z
    local length_sq=dx*dx+dz*dz
    local total=target and target._nw_guard_scan and target._nw_guard_scan.live or TheWorld._nw_guard_count
    -- Until the first interception there are no removal or hit callbacks.
    -- Consecutive rings at the same centre can share a miss on this sweep.
    local previous,ox,oz,missed
    for ring in pairs(guards) do
        local owner=ring._nw_guard_owner
        local radius=ring._nw_guard_radius
        if owner and ring._nw_guard_left>0 and (not target or target==owner)
            and (owner~=previous or ox and radius~=missed) and ring:IsValid() then
            if owner~=previous then
                previous,ox=owner,nil
                if owner:IsValid() and M.accepts(e,owner) then
                    local px,_,pz=owner.Transform:GetWorldPosition()
                    ox,oz=px,pz
                end
            end
            if ox then
                local contact=Geometry.sweep(x,z,dx,dz,length_sq,ox,oz,radius)
                if contact then return M.consume(ring,e),contact end
                missed=radius
            end
            -- All remaining rings would repeat this exact sweep.
            local band=ring._nw_guard_band
            if band and band.count==total then return false end
        end
    end
    return false
end
function M.start(inst,owner,p,guard)
    inst._nw_guard_owner=owner;inst._nw_guard_radius=p.radius
    inst._nw_guard_left=guard.capacity
    Scan.add(inst,owner,guard.padding,M)
end
local guard_hit=adapt(function(hit)
    return function(self,target,...)
        -- A targeted Hit can only be stopped by a ring on that target.
        -- Untargeted impacts retain the world-space check.
        if TheWorld._nw_guards and (not target or target._nw_guard_scan) then
            local x,_,z=self.inst.Transform:GetWorldPosition()
            if M.intercept(self.inst,x,z,x,z,target) then return end
        end
        return hit(self,target,...)
    end
end)
local function install_guard(c)
    if c.Hit then c.Hit=guard_hit(c.Hit) end
end
function M.install(env)
    env.AddComponentPostInit("projectile",install_guard)
    env.AddComponentPostInit("complexprojectile",install_guard)
end
return M
