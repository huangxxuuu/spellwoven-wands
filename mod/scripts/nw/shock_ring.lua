local C=require("nw/constants/field_runtime").electricity
local Collision=require("nw/constants/projectile_runtime").collision
local Geometry=require("nw/geometry")
local Target=require("nw/targeting")
local Hits=require("nw/expanded_hits")
local Effects=require("nw/spell_effects")
local M={}

-- Sweep in ring-relative coordinates so either the ring or the target can
-- cross the rim in one tick. A segment wholly in the hole cannot hit it.
local function crossed(ax,az,bx,bz,inner,outer)
    if ax==bx and az==bz then return false end
    if ax*ax+az*az<inner*inner and bx*bx+bz*bz<inner*inner then return false end
    return Geometry.hit(ax,az,bx,bz,0,0,outer)~=nil
end

local function strike(owner,p,e,x,z,dx,dz)
    -- Start the arc at the closest point on the ground ring.
    local distance=math.sqrt(dx*dx+dz*dz)
    local sx,sz=x+p.radius,z
    if distance>Collision.distance_epsilon then
        sx,sz=x+dx*p.radius/distance,z+dz*p.radius/distance
    end
    Hits.electric(owner,e,sx,sz,p.damage*Effects.wet_mult(e,p.flags),p,false,0)
end

function M.start(inst,owner,p,duration)
    local radius=p.radius
    local half_width=radius*C.ring_half_width_ratio
    local reach=radius+half_width+Collision.max_target_radius
    local expires=GetTime()+duration
    local ox,_,oz=inst.Transform:GetWorldPosition()
    -- Each ring owns its contacts. Inward pulses keep their own storm timer.
    local previous={}
    local function scan()
        local now=GetTime()
        if now+Collision.time_epsilon>=expires then return end
        local x,_,z=inst.Transform:GetWorldPosition()
        local travel=math.sqrt((x-ox)^2+(z-oz)^2)
        local current={}
        for _,e in ipairs(Effects.scan((x+ox)/2,(z+oz)/2,reach+travel/2,p.flags)) do
            if Target.hittable(owner,e,p.flags) then
                local tx,_,tz=e.Transform:GetWorldPosition()
                local dx,dz=tx-x,tz-z
                local state=previous[e] or {dx=tx-ox,dz=tz-oz}
                local width=half_width+math.min(Collision.max_target_radius,e:GetPhysicsRadius(Collision.target_radius))
                local inner,outer=math.max(0,radius-width),radius+width
                local d2=dx*dx+dz*dz
                local touching=d2>=inner*inner and d2<=outer*outer
                local due=state.due
                if (not due or now+Collision.time_epsilon>=due)
                    and (touching or not due and crossed(state.dx,state.dz,dx,dz,inner,outer)) then
                    strike(owner,p,e,x,z,dx,dz)
                    if not inst:IsValid() then return end
                    due=now+C.ring_contact_interval
                end
                state.dx,state.dz,state.due=dx,dz,touching and due or nil
                current[e]=state
            end
        end
        previous,ox,oz=current,x,z
    end
    inst:DoPeriodicTask(FRAMES,scan,FRAMES)
    scan()
end

return M
