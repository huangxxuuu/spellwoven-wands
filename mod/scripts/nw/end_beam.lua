local C=require("nw/constants/projectile_runtime")
local Components=require("nw/spell_components")
local Path=require("nw/beam_path")
local Geometry=require("nw/geometry")
local Collision=require("nw/projectile_collision")
local Size=require("nw/projectile_size")
local Targeting=require("nw/targeting")
local Effects=require("nw/spell_effects")
local M={}
local EMPTY_FLAGS={}
-- Keep the fixed sweep in the array part of the existing segment. The named
-- endpoints and radius are still the source for network path snapshots.
local DX,DZ,LENGTH_SQ,XMIN,XMAX,ZMIN,ZMAX=1,2,3,4,5,6,7

function M.is(p) return Components.of(p).beam end

function M.start(inst,s)
    if not s.beam then s.beam={segments={},next_hit={},next_id=0,ended=false} end
    return s.beam
end

function M.publish(inst,s,now,force)
    if inst.PublishBeam then inst:PublishBeam(s.beam.segments,now,s.beam.ended,force) end
end

function M.record(s,x1,z1,x2,z2,now)
    local beam=s.beam
    if beam.ended then return end
    local dx,dz=x2-x1,z2-z1
    if dx^2+dz^2<C.beam.min_segment_length_squared then return end
    beam.next_id=beam.next_id+1
    local length_sq=dx*dx+dz*dz
    local radius=Size.radius(s.p,s.age)
    local xmin,xmax,zmin,zmax=Collision.bounds(x1,z1,x2,z2,radius)
    local segment={
        dx,dz,length_sq,xmin,xmax,zmin,zmax,
        id=beam.next_id,x1=x1,z1=z1,x2=x2,z2=z2,born=now,radius=radius,
        _length=math.sqrt(length_sq),
    }
    beam.segments[#beam.segments+1]=segment
    return segment
end

function M.claim(s,target,now)
    if (s.beam.next_hit[target] or -math.huge)>now+C.collision.time_epsilon then return false end
    s.beam.next_hit[target]=now+Path.interval
    s.hit=s.hit or {}
    s.hit[target]=(s.age or 0)+Path.interval
    return true
end

function M.classify(s,target)
    if not target:IsValid() or target:IsInLimbo() or target==s.owner and s.ignore_self then return end
    local flags=s.p.flags or EMPTY_FLAGS
    if target:HasTag("wall") and flags.phase_wall then return end
    if Targeting.selectable_prop(s.owner,target,flags) then return "prop" end
    if flags.heal_ally and Effects.ally(s.owner,target,flags)
        and not (s.group and s.group.healed and s.group.healed[target]) then return "ally" end
    if Targeting.selected(s.owner,target,flags) then return "target" end
end

function M.hit(inst,s,target,x,z,dx,dz,now,callback,kind)
    kind=kind or M.classify(s,target)
    if not kind or not M.claim(s,target,now) then return false end
    local olddx,olddz=s.dx,s.dz
    s.dx,s.dz=dx,dz
    callback(inst,s,target,x,z,kind)
    s.dx,s.dz=olddx,olddz
    return true
end

function M.stop(inst,s,x,z,now)
    if s.beam.ended then return false end
    s.beam.ended=true
    local blast=Components.of(s.p).end_blast
    if blast and blast.interval then
        s.beam.burst_interval=blast.interval
        s.beam.next_burst=now+blast.interval
    end
    s.x,s.z=x,z
    if inst.StopBeamHead then inst:StopBeamHead() end
    if s.arc_batch then require("nw/twin_arc_schedule").retire(s) end
    inst.Physics:Stop()
    inst.Physics:SetMotorVel(0,0,0)
    inst.Physics:Teleport(x,0,z)
    return true
end

local function expire(beam,s,now)
    local segments=beam.segments
    local count=#segments
    local keep=0
    for index=1,count do
        local segment=segments[index]
        if now-segment.born<Path.lifetime-C.collision.time_epsilon then
            keep=keep+1
            if keep~=index then segments[keep]=segment end
        end
    end
    for index=count,keep+1,-1 do segments[index]=nil end
    for target,deadline in pairs(beam.next_hit) do
        if deadline<=now or not target:IsValid() then
            beam.next_hit[target]=nil
            if s.hit then s.hit[target]=nil end
        end
    end
end

-- Adjacent segments often walk the same query in the same order. Reuse
-- positions only through uninterrupted geometry work on a single beam.
-- A classification or hit can call game code and move any entity.
local function begin_samples(cache)
    if not cache or not cache._contacts then return end
    local samples=cache._beam_samples
    if not samples then
        samples={epoch=0}
        cache._beam_samples=samples
    end
    samples.epoch=samples.epoch+1
    return samples
end

local function position(samples,index,target)
    local row=samples and samples[index]
    if row and row.epoch==samples.epoch and row.target==target then return row.x,row.z end
    local x,_,z=target.Transform:GetWorldPosition()
    if samples then
        if not row then row={};samples[index]=row end
        row.epoch,row.target,row.x,row.z=samples.epoch,target,x,z
    end
    return x,z
end

-- Geometry rejects most candidates in the shared grid cells. Check allegiance
-- for actual contacts, then again at dispatch after any earlier hit callbacks.
local function collect(inst,s,segment,now,cache,query,seen,samples)
    local x,z,nx,nz=segment.x1,segment.z1,segment.x2,segment.z2
    local radius=segment.radius*Path.width(now-segment.born)
    local list=query(cache,x,z,nx,nz,s.p.flags,radius,segment)
    if #list==0 then return nil,seen end
    local dx,dz=segment[DX] or nx-x,segment[DZ] or nz-z
    local length_sq=segment[LENGTH_SQ] or dx*dx+dz*dz
    local xmin,xmax,zmin,zmax
    if radius==segment.radius and segment[XMIN] then
        xmin,xmax,zmin,zmax=segment[XMIN],segment[XMAX],segment[ZMIN],segment[ZMAX]
    else
        xmin,xmax,zmin,zmax=Collision.bounds(x,z,nx,nz,radius)
    end
    local next_hit=s.beam.next_hit
    local ready=now+C.collision.time_epsilon
    local contacts,count=nil,0
    for index,target in ipairs(list) do
        if target~=inst and not (seen and seen[target]) and (next_hit[target] or -math.huge)<=ready
            and target:IsValid() and not target:IsInLimbo() and not (target==s.owner and s.ignore_self) then
            local tx,tz=position(samples,index,target)
            if tx>=xmin and tx<=xmax and tz>=zmin and tz<=zmax then
                local t=Geometry.sweep(x,z,dx,dz,length_sq,tx,tz,
                    math.min(C.collision.max_target_radius,target:GetPhysicsRadius(C.collision.target_radius))+radius)
                if t and samples then samples.epoch=samples.epoch+1 end
                if t and M.classify(s,target) then
                    count=count+1
                    contacts=Collision.contact(cache,contacts,count,target,t)
                    seen=seen or {}
                    seen[target]=true
                end
            end
        end
    end
    return Collision.ordered(contacts,count),seen
end

function M.step(inst,s,now,cache,query,hit)
    if not Effects.live(s.owner) then inst:Remove();return false end
    local beam=s.beam
    expire(beam,s,now)
    local samples=#beam.segments>1 and begin_samples(cache)
    local seen,contacts
    for _,segment in ipairs(beam.segments) do
        contacts,seen=collect(inst,s,segment,now,cache,query,seen,samples)
        if contacts then
            if samples then samples.epoch=samples.epoch+1 end
            local dx,dz=segment[DX] or segment.x2-segment.x1,segment[DZ] or segment.z2-segment.z1
            local length=segment._length or math.sqrt(dx*dx+dz*dz)
            for _,contact in ipairs(contacts) do
                local target=contact.e
                local kind=M.classify(s,target)
                if kind then
                    M.hit(inst,s,target,segment.x1+dx*contact.t,segment.z1+dz*contact.t,
                        dx/length,dz/length,now,hit,kind)
                end
                if not inst:IsValid() then return false end
                if not Effects.live(s.owner) then inst:Remove();return false end
            end
        end
    end
    if beam.ended and #beam.segments==0 then inst:Remove();return false end
    if #beam.segments>0 and beam.next_burst and now+C.collision.time_epsilon>=beam.next_burst then
        beam.next_burst=beam.next_burst+beam.burst_interval
        require("nw/expanded_hits").end_burst(s,s.x,s.z)
        if not inst:IsValid() then return false end
        if not Effects.live(s.owner) then inst:Remove();return false end
    end
    return true
end

return M
