local C=require("nw/constants/projectile_runtime")
local Projectile=require("nw/constants/projectiles")
local Path=require("nw/beam_path")
local Geometry=require("nw/geometry")
local Size=require("nw/projectile_size")
local Targeting=require("nw/targeting")
local Effects=require("nw/spell_effects")
local M={}

function M.is(p) return p and (p.base or p.id)=="end_beam" end

function M.start(inst,s)
    if not s.beam then s.beam={segments={},next_hit={},next_id=0,ended=false} end
    return s.beam
end

function M.publish(inst,s,now,force)
    if inst.PublishBeam then inst:PublishBeam(s.beam.segments,now,s.beam.ended,force) end
end

function M.record(s,x1,z1,x2,z2,now)
    local beam=s.beam
    if beam.ended or (x2-x1)^2+(z2-z1)^2<C.beam.min_segment_length_squared then return end
    beam.next_id=beam.next_id+1
    local segment={id=beam.next_id,x1=x1,z1=z1,x2=x2,z2=z2,born=now,radius=Size.radius(s.p,s.age)}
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
    local flags=s.p.flags or {}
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
    s.beam.ended=true;s.beam.ended_at=now
    s.beam.next_burst=now+Projectile.effects.end_beam.end_interval
    s.x,s.z=x,z
    if inst.StopBeamHead then inst:StopBeamHead() end
    if s.arc_batch then
        s.arc_batch[s.arc_index]=nil
        s.arc_batch=nil
    end
    inst.Physics:Stop()
    inst.Physics:SetMotorVel(0,0,0)
    inst.Physics:Teleport(x,0,z)
    return true
end

function M.step(inst,s,now,cache,query,hit)
    if not Effects.live(s.owner) then inst:Remove();return false end
    local beam=s.beam
    for index=#beam.segments,1,-1 do
        if now-beam.segments[index].born>=Path.lifetime-C.collision.time_epsilon then table.remove(beam.segments,index) end
    end
    for target,deadline in pairs(beam.next_hit) do
        if deadline<=now or not target:IsValid() then
            beam.next_hit[target]=nil
            if s.hit then s.hit[target]=nil end
        end
    end
    local seen={}
    for _,segment in ipairs(beam.segments) do
        local radius=segment.radius*Path.width(now-segment.born)
        local contacts={}
        for _,target in ipairs(query(cache,segment.x1,segment.z1,segment.x2,segment.z2,s.p.flags,radius)) do
            if target~=inst and not seen[target] and (beam.next_hit[target] or -math.huge)<=now+C.collision.time_epsilon then
                local kind=M.classify(s,target)
                if kind then
                    local tx,_,tz=target.Transform:GetWorldPosition()
                    local t=Geometry.hit(segment.x1,segment.z1,segment.x2,segment.z2,tx,tz,
                        math.min(C.collision.max_target_radius,target:GetPhysicsRadius(C.collision.target_radius))+radius)
                    if t then contacts[#contacts+1]={target=target,t=t,kind=kind};seen[target]=true end
                end
            end
        end
        table.sort(contacts,function(a,b) return a.t<b.t or a.t==b.t and a.target.GUID<b.target.GUID end)
        local dx,dz=segment.x2-segment.x1,segment.z2-segment.z1
        local length=math.sqrt(dx*dx+dz*dz)
        for _,contact in ipairs(contacts) do
            local target=contact.target
            local kind=M.classify(s,target)
            if kind then
                M.hit(inst,s,target,segment.x1+dx*contact.t,segment.z1+dz*contact.t,
                    dx/length,dz/length,now,hit,kind)
            end
            if not inst:IsValid() then return false end
            if not Effects.live(s.owner) then inst:Remove();return false end
        end
    end
    if beam.ended and #beam.segments==0 then inst:Remove();return false end
    if beam.ended and #beam.segments>0 and s.p and s.p.end_damage
        and beam.next_burst and now+C.collision.time_epsilon>=beam.next_burst then
        beam.next_burst=beam.next_burst+Projectile.effects.end_beam.end_interval
        require("nw/expanded_hits").end_burst(s,s.x,s.z)
        if not inst:IsValid() then return false end
        if not Effects.live(s.owner) then inst:Remove();return false end
    end
    return true
end

return M
