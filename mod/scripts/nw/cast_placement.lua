-- Resolve positions only at dispatch. A preceding spell can move the caster.
local C=require("nw/constants/casting")
local Policy=require("nw/target_policy")
local Targeting=require("nw/targeting")
local Components=require("nw/spell_components")
local M={}

local function feet(owner)
    local x,_,z=owner.Transform:GetWorldPosition()
    return x,z
end

function M.origin(cast,p,index,lane,x,z,ax,az,ux,uz)
    -- A stored payload restarts at block one but keeps its trigger position.
    local owner,aim=cast.owner,cast.aim
    local c=Components.of(p)
    local at_origin=c.origin=="anchor"
    local aims=not at_origin and p.aim_range and aim and index==1
    local self_only=not at_origin and (p.kind~="projectile" or aims)
        and Targeting.only_self(Policy.flags(p))
    if at_origin and index==1 and not cast.payload_root or p.kind~="projectile" and self_only then
        x,z=feet(owner)
    end
    if p.kind=="instant" or p.kind=="melee" then return x,z end

    local fx,fz=x,z
    if c.lane_spacing then
        local offset=(lane-((p.count or 3)+1)*.5)*c.lane_spacing*require("nw/projectile_size").factor(p)
        fx,fz=x-az*offset,z+ax*offset
    end
    if aims and not self_only then
        if c.origin=="aim_from_caster" then
            local ox,oz=feet(owner)
            local tx,tz=aim.x-ox,aim.z-oz
            local scale=math.min(1,p.aim_range/math.max(C.aim.direction_epsilon,math.sqrt(tx*tx+tz*tz)))
            fx,fz=ox+tx*scale,oz+tz*scale
        else
            local r=math.min(p.aim_range,math.sqrt((aim.x-x)^2+(aim.z-z)^2))
            fx,fz=x+ux*r,z+uz*r
        end
    end
    if index==1 and c.origin=="feet" then return feet(owner) end
    return fx,fz
end

function M.trajectory(cast,index,entity,s,p,x,z)
    local aim=cast.aim
    if p.ballistic and index==1 and aim then
        require("nw/engraved_flight").aim_ground(entity,s,math.sqrt((aim.x-x)^2+(aim.z-z)^2))
    end
    if Components.of(p).wander then
        if index~=1 or cast.payload_root then
            s.aim_distance=0
            entity.Physics:SetMotorVel(0,0,0)
            require("nw/engraved_flight").sync_native(entity,s)
        elseif aim then
            s.aim_distance=math.sqrt((aim.x-x)^2+(aim.z-z)^2)
            s.remaining=math.max(s.remaining,s.aim_distance/s.speed*(p.flight_lifetime_mult or 1))
        end
    end
end

return M
