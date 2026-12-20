local C=require("nw/constants/projectile_runtime").collision
local Geometry=require("nw/geometry")
local Targeting=require("nw/targeting")
local Position=require("nw/position_spells")
local Effects=require("nw/spell_effects")
local Engraving=require("nw/engraved_impact")
local Size=require("nw/projectile_size")
local Ocean=require("nw/ocean_reel")
local Perf=require("nw/perf")
local spatial_key=require("nw/spatial_key")
local M={}
local TOOL_TARGETS={default=true}
local CELL=C.cell
local SEARCH_RADIUS=C.query_radius+CELL/math.sqrt(2)

local function ocean_scan_tags(base)
    local tags,seen={},{}
    for _,tag in ipairs(base) do
        tags[#tags+1]=tag
        seen[tag]=true
    end
    for _,tag in ipairs(Ocean.target_tags) do
        if not seen[tag] then tags[#tags+1]=tag end
    end
    return tags
end

-- Each group has its own cache key. The cache contains entity references
-- only, never a position, team, cooldown or classification from an earlier hit.
local combat=Targeting.scan_tags()
local objects=Targeting.scan_tags(nil,true)
local selected=Targeting.scan_tags({_nw_target_bypass=true})
local ocean_objects=ocean_scan_tags(objects)
local ocean_selected=ocean_scan_tags(selected)
local function scan_group(flags,force_objects)
    if force_objects=="movable" then return 3,Position.swap_tags end
    if flags and (flags.targets or flags._nw_target_bypass) then
        if force_objects=="oceanfishable" then return 5,ocean_selected end
        return 2,selected
    end
    if force_objects=="oceanfishable" then return 4,ocean_objects end
    if force_objects then return 1,objects end
    return 0,combat
end

function M.find(...) return TheSim:FindEntities(...) end
function M.candidates(cache,x,z,nx,nz,find,flags,hit_radius,force_objects,segment)
    local group,tags=scan_group(flags,force_objects)
    -- Only the fixed segment's query parameters survive a tick. Even a
    -- matching address must query the engine on the first use this frame.
    local reuse=cache and segment and segment._scan_group==group and segment._scan_radius==hit_radius
    local key,cx,cz,pad
    if reuse then
        key=segment._scan_key
    else
        if segment and segment._scan_cx then
            cx,cz=segment._scan_cx,segment._scan_cz
        else
            cx,cz=math.floor((x+nx)/2/CELL),math.floor((z+nz)/2/CELL)
        end
        local length=segment and segment._length
        if not length then
            local dx,dz=nx-x,nz-z
            length=math.sqrt(dx*dx+dz*dz)
        end
        pad=math.ceil(length/2+math.max(0,(hit_radius or C.default_hit_radius)-C.default_hit_radius))
        key=cache and spatial_key(cx,cz,pad,group)
        if cache and segment and hit_radius==segment.radius then
            segment._scan_key,segment._scan_group,segment._scan_radius=key,group,hit_radius
            segment._scan_cx,segment._scan_cz,segment._scan_pad=cx,cz,pad
        end
    end
    local list=cache and cache[key]
    if not list then
        if reuse then cx,cz,pad=segment._scan_cx,segment._scan_cz,segment._scan_pad end
        list=find((cx+.5)*CELL,0,(cz+.5)*CELL,SEARCH_RADIUS+pad,nil,Targeting.scan_exclude,tags)
        if cache then cache[key]=list end
        if Perf.sample then
            Perf.sample.queries=Perf.sample.queries+1
            Perf.sample.candidates=Perf.sample.candidates+#list
        end
    end
    return list
end

-- This box only rejects distant centres. Geometry.hit still decides every
-- contact, including zero-length sweeps and tangencies.
function M.bounds(x,z,nx,nz,radius,proximity)
    local margin=C.max_target_radius+radius
    if proximity then margin=math.max(margin,proximity.radius) end
    margin=margin+C.distance_epsilon
    local x1,x2,z1,z2=x,nx,z,nz
    if x1>x2 then x1,x2=x2,x1 end
    if z1>z2 then z1,z2=z2,z1 end
    return x1-margin,x2+margin,z1-margin,z2+margin
end

function M.before(a,b)
    return a.t<b.t or a.t==b.t and a.e.GUID<b.e.GUID
end

-- The world tick dispatches one sweep completely before collecting the next.
-- Keep records within that tick only. Independent queries and field callbacks
-- which supply their own cache still receive independent contact arrays.
function M.frame()
    return {_contacts={}}
end
function M.contact(cache,list,index,e,t,chosen,wall,ally,tx,tz,sensing)
    list=list or cache and cache._contacts or {}
    local c=list[index]
    if not c then c={};list[index]=c end
    c.e,c.t,c.selected,c.wall,c.ally=e,t,chosen,wall,ally
    c.tx,c.tz,c.proximity,c.prop,c.specific=tx,tz,sensing,nil,nil
    return list
end
function M.ordered(list,count)
    if not list then return nil end
    for i=#list,count+1,-1 do list[i]=nil end
    if count>1 then table.sort(list,M.before) end
    return list
end

-- Run both when collecting and at dispatch. Earlier contacts and timers may
-- remove a prop, change an allegiance or invalidate a tool's target.
function M.classify(owner,e,flags,parts,wall)
    local prop=not parts.swap and Targeting.selectable_prop(owner,e,flags)
    if parts.push_speed and e._nw_stored and not Targeting.egg(e) then prop=false end
    local select_target=parts.swap and Position.swap_target or Targeting.selected
    local chosen=not (wall and flags.phase_wall) and select_target(owner,e,flags)
    local specific=parts.filter and Engraving.accepts(parts.filter,e) and Targeting.accepts(owner,e,flags,TOOL_TARGETS)
    return specific,prop,chosen
end

-- A moving field may outlive every creature it crosses. Its age pauses
-- with its owner, so use the collision clock for both expiry and admission.
function M.record_field_hit(s,target)
    local due=s.age+C.field_hit_interval
    s.hit[target]=due
    s.hit_expiry=s.hit_expiry or due
end
local function expire_field_hits(s)
    local next_due
    for target,due in pairs(s.hit) do
        if s.age+C.time_epsilon>=due then s.hit[target]=nil
        elseif not next_due or due<next_due then next_due=due end
    end
    s.hit_expiry=next_due
end

function M.collect(inst,s,p,flags,parts,proximity,cache,query,x,z,nx,nz,dx,dz)
    if s.hit_expiry and s.age+C.time_epsilon>=s.hit_expiry then expire_field_hits(s) end
    if parts.skip_contacts then return end
    local filter=parts.filter
    local radius=Size.radius(p,s.age)
    local query_radius=proximity and math.max(radius,proximity.radius) or radius
    local list=query(cache,x,z,nx,nz,M.find,flags,query_radius,parts.swap and "movable" or filter)
    if #list==0 then return end
    local xmin,xmax,zmin,zmax=M.bounds(x,z,nx,nz,radius,proximity)
    -- dx/dz describe the original movement for the rebound test. Sweeps
    -- use the clipped endpoint after range, shoreline and world clipping.
    local sx,sz=nx-x,nz-z
    local length_sq=sx*sx+sz*sz
    local contacts,count=nil,0
    for _,e in ipairs(list) do
        if Perf.sample then Perf.sample.visits=Perf.sample.visits+1 end
        if e~=inst and not (s.ignore_walls and e:HasTag("wall")) and (e~=s.owner or flags.targets and flags.targets.self and not s.ignore_self) and e:IsValid()
            and (proximity or not s.hit or not s.hit[e] or s.age+C.time_epsilon>=s.hit[e] or s.beam and (e:HasTag("wall") or e._nw_break)) then
            local tx,_,tz=e.Transform:GetWorldPosition()
            if tx>=xmin and tx<=xmax and tz>=zmin and tz<=zmax then
                local sensing=proximity and Targeting.selected(s.owner,e,flags)
                local t=Geometry.sweep(x,z,sx,sz,length_sq,tx,tz,sensing and proximity.radius or math.min(C.max_target_radius,e:GetPhysicsRadius(C.target_radius))+radius)
                if t then
                    local wall=e:HasTag("wall") and e.components.health and not e.components.health:IsDead()
                    local ally=not s.placement and not parts.heal and flags.heal_ally and Effects.ally(s.owner,e,flags) and not s.group.healed[e]
                    local specific,prop,chosen=M.classify(s.owner,e,flags,parts,wall)
                    if specific or not filter and (prop or chosen or (wall and not flags.targets and not flags.phase_wall and not (s.lastwall==e and t==0 and dx*(x-tx)+dz*(z-tz)>0))
                        or not wall and ally) then
                        count=count+1
                        contacts=M.contact(cache,contacts,count,e,t,chosen,wall,ally,tx,tz,sensing)
                    end
                end
            end
        end
    end
    return M.ordered(contacts,count)
end

return M
