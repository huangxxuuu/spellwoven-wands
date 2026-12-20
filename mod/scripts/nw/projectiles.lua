local C=require("nw/constants/projectile_runtime").collision
local Collision=require("nw/projectile_collision")
local Targeting=require("nw/targeting")
local Position=require("nw/position_spells")
local Policy=require("nw/target_policy")
local Perf=require("nw/perf")
local M={}
local Size=require("nw/projectile_size")
local Limits=require("nw/spell_limits")
local Bounds=require("nw/world_bounds")
local Trails=require("nw/elemental_trails")
M.candidates=Collision.candidates

local Effects=require("nw/spell_effects")
local Components=require("nw/spell_components")
local Hits=require("nw/expanded_hits")
local Engraving=require("nw/engraved_impact")
local Flight=require("nw/flight")
local AnimatedFlight=require("nw/elemental_flight")
local Stage=require("nw/flight_stage")
local Triggers=require("nw/projectile_triggers")
local Beam=require("nw/end_beam")
local Timeline=require("nw/projectile_timeline")
local Guard=require("nw/guard_ring")
local function active(inst,s)
    if not inst:IsValid() then return false end
    if not Effects.live(s.owner) then inst:Remove();return false end
    return true
end
function M.contact_fx(s,x,z,detail)
    local id=AnimatedFlight.resolve(s.p and (s.p.base or s.p.id))
    -- A terminal spore blast can strike the same breakable pod while its
    -- finish callback is still running. Publish only one visual for this shot.
    local once=Components.of(s.p).burst_on_contact
    if once and s.burst_visual_sent then return end
    if id then
        local fx=Effects.fx("nw_elemental_hit_fx",x,z)
        if fx then
            if once then s.burst_visual_sent=true end
            fx:SetImpact(id,s.height or require("nw/muzzle").default_height,Size.factor(s.p),
                math.atan2(s.dz,s.dx),detail or Stage.at(id,s.age))
        end
    end
end
local function impact(s,target,x,z,detail,healed)
    local parts=Components.of(s.p)
    -- A bouncing pod is still intact. Its shell opens only alongside the blast.
    if healed then
        -- Only the local animation is centred on the recipient. Payloads use
        -- the swept contact below, as do all contacts that did not heal.
        M.contact_fx(s,healed.tx,healed.tz,1)
    elseif not parts.burst_on_contact then M.contact_fx(s,x,z,detail) end
    if target and s.p and (parts.curse or target._nw_curses) then
        require("nw/curse").contact(s,target,x,z)
    end
    Triggers.hit(s,target,x,z)
end
-- Contact is published before the hit counter is decremented. Only a hit
-- which consumes one of several remaining passes leaves the projectile intact.
-- Walls, ally heals and expiry have their own termination paths.
local function pierce_detail(s)
    if Components.of(s.p).pierce_fx and s.hits_left and s.hits_left>1 then return 1 end
end
local function beam_candidates(cache,x,z,nx,nz,flags,radius,segment)
    return M.candidates(cache,x,z,nx,nz,Collision.find,flags,radius,nil,segment)
end
local function beam_hit(inst,s,target,x,z,kind)
    if kind=="ally" then
        if s.group and s.group.healed then s.group.healed[target]=true end
        target.components.health:DoDelta(s.p.flags.heal_ally.heal,false,"nw_heal")
        M.heal_fx(x,z)
        M.contact_fx(s,x,z)
    else
        if kind=="prop" then target._nw_break(s.owner)
        else Hits.impact(s,target,x,z) end
        impact(s,target,x,z)
    end
end
local function finish(inst,s,x,z,natural,contact)
    if s.p and s.p.flags and s.p.flags.dark then
        require("nw/dark_fog").leave(s.owner,x,z,s.p)
    end
    if s.placement then require("nw/field_motion").stop(inst,x,z);return end
    if s.beam and not Beam.stop(inst,s,x,z,GetTime()) then return end
    local p=s.p
    local parts=Components.of(p)
    local natural_effects=p and (natural or parts.teleport_on_end)
    if natural_effects then
        if parts.engraved and not p.ballistic then Engraving.finish(s,x,z) end
        if parts.burst_on_contact then M.contact_fx(s,x,z) end
    end
    if (natural_effects or s.beam) and (parts.end_blast or parts.pull_caster) then Hits.finish(s,x,z,contact) end
    if natural_effects and p.flags.light then Effects.afterlight(s.owner,x,z,p.flags.light) end
    Triggers.finish(s,x,z)
    if not s.beam or #s.beam.segments==0 then inst:Remove()
    elseif inst:IsValid() then Beam.publish(inst,s,GetTime(),true) end
end
local function rebound(inst,s,c,ix,iz,travel)
    if not s.bounces or s.bounces<=0 then return false end
    local ux,uz=ix-c.tx,iz-c.tz
    local n=math.sqrt(ux*ux+uz*uz)
    if n<=C.wall_epsilon then return false end
    ux,uz=ux/n,uz/n
    local dot=s.dx*ux+s.dz*uz
    s.dx,s.dz=s.dx-2*dot*ux,s.dz-2*dot*uz
    s.x,s.z=ix+ux*C.rebound_offset,iz+uz*C.rebound_offset
    s.travelled=s.travelled-travel*(1-c.t)
    s.lastwall=c.e;s.bounces=s.bounces-1;s.escaped=true
    local speed=math.min(Limits.max_speed,s.motor_speed or s.speed)
    local accel_factor=s.accel_factor
    Flight.reset(s,s.dx,s.dz)
    s.accel_factor=accel_factor or s.accel_factor
    s.vx,s.vz=s.dx*speed,s.dz*speed
    inst.Physics:Teleport(s.x,0,s.z)
    inst.Transform:SetRotation(-math.atan2(s.dz,s.dx)/DEGREES)
    Limits.set_motor_velocity(inst,speed,0,0)
    return true
end
local function consume_pass(s,target,permanent)
    if s.hits_left then
        s.hit[target]=permanent and math.huge or s.age+C.hit_interval
        s.hits_left=s.hits_left-1
    end
    return not s.hits_left or s.hits_left<=0
end

local contact={}
function contact.swap(inst,s,c) Position.swap(s,c.e) end
function contact.heal(inst,s,c,ix,iz,parts)
    local health=c.e.components.health
    if not health or health:IsDead() then return end
    health:DoDelta(s.p.heal,false,"nw_heal")
    if parts.center_heal_fx then return false,c end
    M.heal_fx(c.tx,c.tz)
end
function contact.burst_on_contact(inst,s,c,ix,iz)
    impact(s,c.e,ix,iz)
    if active(inst,s) then finish(inst,s,ix,iz,true,c.e) end
    return true
end

local function hit_target(inst,s,c,ix,iz,parts,flags)
    local healed,handled
    if parts.engraved then
        handled=Engraving.hit(s,c.e,ix,iz)
        if not active(inst,s) then return true end
    end
    if parts.contact then
        for _,key in ipairs(parts.contact) do
            local finished,recipient=contact[key](inst,s,c,ix,iz,parts)
            if finished then return true end
            healed=recipient or healed
        end
    elseif not handled then
        Hits.contact(s,c.e,ix,iz,parts,flags)
    end
    impact(s,c.e,ix,iz,pierce_detail(s),healed)
    if not active(inst,s) then return true end
    if consume_pass(s,c.e,parts.ballistic or parts.harvest) then finish(inst,s,ix,iz,true);return true end
end

-- Keep the accepted distance separate from the raw motor displacement.
-- Rebounds use the former for travel accounting and the latter for escape.
local function clip(s,parts,dx,dz,length,dt,range)
    local x,z=s.x,s.z
    local fraction=math.max(0,math.min(1,dt>0 and s.remaining/dt or 1,length>0 and (range-s.travelled)/length or 1))
    if parts.wander and s.aim_distance and length>0 then
        fraction=math.min(fraction, math.max(0,s.aim_distance-s.travelled)/length)
    end
    local boundary=Bounds.clip(x,z,x+dx*fraction,z+dz*fraction)
    local shore=s.placement and require("nw/ground_fields").clip(s,x,z,x+dx*fraction,z+dz*fraction)
    if shore and (not boundary or shore<boundary) then
        fraction=fraction*shore;boundary=nil
    else shore=nil end
    if boundary then fraction=fraction*boundary end
    return fraction,boundary,shore
end

local function intercept(inst,s,flags,elemental,x,z,nx,nz)
    local intercepted,t=Guard.intercept(inst,x,z,nx,nz)
    if intercepted and t and (flags.dark or elemental) then
        local ix,iz=x+(nx-x)*t,z+(nz-z)*t
        if flags.dark then require("nw/dark_fog").trail(inst,s,x,z,ix,iz) end
        if elemental then Trails.trail(inst,s,x,z,ix,iz) end
    end
    return intercepted
end

local function advance(inst,s,now,flags,elemental,nx,nz,elapsed,travel)
    local p,x,z=s.p,s.x,s.z
    local age=s.age or 0
    local deadline=p and p.event=="timer" and not s.timer_done and (p.time or C.timer_delay)
    local cursor
    if flags.dark or elemental or deadline and deadline<=age+elapsed+C.time_epsilon then
        cursor=Timeline.begin(s,flags,elemental,x,z,nx,nz,age,elapsed,deadline)
    end
    s.time=now;s.age=age+elapsed;s.remaining=s.remaining-elapsed
    if s.fx_stages then Stage.update(inst,s) end
    s.x,s.z=nx,nz;s.travelled=s.travelled+travel
    if Perf.sample then Perf.sample.steps=Perf.sample.steps+1 end
    return cursor
end

-- A true return ends this sweep, including a rebound onto a new path.
local function beam_contact(inst,s,c,ix,iz,x,z,travel,now)
    local target=c.e
    if not target:IsValid() then return end
    if c.wall and not c.selected and target.components.health and not target.components.health:IsDead() then
        if Beam.claim(s,target,now) then impact(s,target,ix,iz) end
        if not active(inst,s) then return true end
        Beam.record(s,x,z,ix,iz,now)
        if rebound(inst,s,c,ix,iz,travel) then Beam.publish(inst,s,now)
        else finish(inst,s,ix,iz,true) end
        return true
    end
    local kind=Beam.classify(s,target)
    if not kind then return end
    Beam.hit(inst,s,target,ix,iz,s.dx,s.dz,now,beam_hit,kind)
    if not active(inst,s) then return true end
    if kind=="prop" or kind=="ally" then
        Beam.record(s,x,z,ix,iz,now)
        finish(inst,s,ix,iz,kind=="prop")
        return true
    end
end

local function field_contact(inst,s,c,ix,iz,travel,proximity)
    if c.proximity then
        s.x,s.z=ix,iz
        inst.Physics:Teleport(ix,0,iz)
        proximity.trigger(c.e)
        return true
    end
    if c.wall and not c.selected then
        if not rebound(inst,s,c,ix,iz,travel) then finish(inst,s,ix,iz,false) end
        return true
    end
    Collision.record_field_hit(s,c.e)
    if not c.wall then require("nw/explosions").hit(s.owner,s.p,ix,iz) end
    if not s.pass_creatures then
        if s.hits_left then s.hits_left=s.hits_left-1 end
        if not s.hits_left or s.hits_left<=0 then finish(inst,s,ix,iz,false);return true end
    end
end

local function dispatch_contact(inst,s,c,ix,iz,parts,flags,travel,proximity)
    local target=c.e
    if not target:IsValid() or target.components.health and target.components.health:IsDead() then return end
    local filter=parts.filter
    c.specific,c.prop,c.selected=Collision.classify(s.owner,target,flags,parts,c.wall)
    local admitted=c.specific or not filter and (c.prop or c.selected
        or c.wall and not flags.targets and not flags.phase_wall or c.ally and Effects.ally(s.owner,target,flags))
    if not admitted then return end
    if s.placement then
        return field_contact(inst,s,c,ix,iz,travel,proximity)
    elseif parts.push_speed and c.prop and Targeting.egg(target) then
        local speed=s.motor_speed or s.speed
        require("nw/field_motion").push_egg(target,s.owner,s.dx,s.dz,speed*parts.push_speed)
        impact(s,target,ix,iz,1)
        if active(inst,s) then finish(inst,s,ix,iz,true) end
        return true
    elseif parts.engraved and (c.specific or c.wall or c.prop or c.selected)
        and (not c.wall or c.selected or parts.stop_on_contact or parts.ballistic or filter or not s.bounces or s.bounces<=0) then
        return hit_target(inst,s,c,ix,iz,parts,flags)
    elseif c.prop and not parts.heal then
        target._nw_break(s.owner)
        if not active(inst,s) then return true end
        impact(s,target,ix,iz,pierce_detail(s))
        if not active(inst,s) then return true end
        if consume_pass(s,target) then finish(inst,s,ix,iz,true);return true end
    elseif c.wall and not c.selected then
        impact(s,target,ix,iz)
        if not active(inst,s) then return true end
        if not rebound(inst,s,c,ix,iz,travel) then finish(inst,s,ix,iz,true) end
        return true
    elseif c.ally and Effects.ally(s.owner,target,flags) then
        s.group.healed[target]=true
        target.components.health:DoDelta(flags.heal_ally.heal,false,"nw_heal")
        M.heal_fx(c.tx,c.tz)
        M.contact_fx(s,ix,iz)
        finish(inst,s,ix,iz,false)
        return true
    elseif c.prop or c.selected then
        return hit_target(inst,s,c,ix,iz,parts,flags)
    end
end

local function continue_flight(inst,s,parts,nx,nz,dt,range)
    local p=s.p
    if parts.wander and s.aim_distance and s.travelled+C.distance_epsilon>=s.aim_distance then finish(inst,s,nx,nz,true);return end
    if p and p.ballistic then
        if s.remaining<=C.time_epsilon or s.travelled>=range-C.time_epsilon then finish(inst,s,nx,nz,false)
        else Flight.steer(inst,s,dt) end
        return
    end
    if s.remaining<=C.time_epsilon or s.travelled>=range-C.time_epsilon then finish(inst,s,nx,nz,true)
    elseif p then
        local reversed=s.reversed
        if not Flight.steer(inst,s,dt) then finish(inst,s,nx,nz,parts.engraved)
        elseif not reversed and s.reversed and parts.reverse_fx then
            -- Replicate the actual turning point. No damage, hit trigger or
            -- payload is dispatched for this cosmetic marker.
            M.contact_fx(s,nx,nz,2)
        end
    end
end

function M.step(inst,now,cache,timers)
    local s=inst._shot or inst._nw_motion
    if s and s.placement then
        if not require("nw/field_motion").prepare(inst,s,now) then return end
    elseif not s or not Effects.live(s.owner) then inst:Remove();return end
    local p=s.p
    local parts=Components.of(p)
    local flags=Policy.flags(p)
    if parts.beam then
        Beam.start(inst,s)
        if s.beam.ended then
            if Beam.step(inst,s,now,cache,beam_candidates,beam_hit) then Beam.publish(inst,s,now) end
            return
        end
    end
    if parts.orbit_shield then
        require("nw/orbit_shield").update(inst,s,now,timers)
        if s.arc_batch and active(inst,s) then require("nw/twin_arc_schedule").step(s,now,Hits.electric) end
        return
    end
    local x,z=s.x,s.z
    local nx,ny,nz=inst.Transform:GetWorldPosition()
    if not s.placement and not (p and p.ballistic) then Flight.ground(inst,nx,ny,nz) end
    local dx,dz=nx-x,nz-z
    local length=math.sqrt(dx*dx+dz*dz)
    local dt=math.max(0,now-s.time)
    local range=Limits.range>0 and Limits.range or math.huge
    local fraction,boundary,shore=clip(s,parts,dx,dz,length,dt,range)
    if boundary==0 then inst:Remove();return end
    nx,nz=x+dx*fraction,z+dz*fraction
    local elemental=Trails.enabled(flags)
    if not s.placement and intercept(inst,s,flags,elemental,x,z,nx,nz) then return end
    if s.beam and boundary then
        if elemental then Trails.trail(inst,s,x,z,nx,nz) end
        inst:Remove();return
    end

    local travel=length*fraction
    local cursor=advance(inst,s,now,flags,elemental,nx,nz,dt*fraction,travel)
    if not s.placement and (flags.side_embers or flags.halo or s.arc_batch) then
        Hits.step(s,now)
        if flags.twin_arc and not active(inst,s) then return end
    end
    if s.ignore_self then
        local ox,_,oz=s.owner.Transform:GetWorldPosition()
        local radius=s.owner:GetPhysicsRadius(C.target_radius)+Size.radius(p,s.age)
        if (x-ox)^2+(z-oz)^2>radius^2 then s.ignore_self=false end
    end
    if s.beam and not Beam.step(inst,s,now,cache,beam_candidates,beam_hit) then return end
    local proximity=s.placement and inst._nw_proximity
    local contacts=Collision.collect(inst,s,p,flags,parts,proximity,cache,M.candidates,x,z,nx,nz,dx,dz)
    if parts.absorb_fire then
        local t=contacts and not s.hits_left and contacts[1].t or 1
        require("nw/engraved_fire").absorb(s.owner,x,z,x+(nx-x)*t,z+(nz-z)*t,(p.fire_radius or C.fire_radius)*Size.factor(p),p)
    end

    -- Timers and trails advance to each contact before its eligibility is
    -- checked again. A callback may remove the carrier or another target.
    if contacts then
        for _,c in ipairs(contacts) do
            local ix,iz=x+(nx-x)*c.t,z+(nz-z)*c.t
            if cursor then Timeline.advance(cursor,inst,s,c.t,timers) end
            if not active(inst,s) then return end
            if s.beam then
                if beam_contact(inst,s,c,ix,iz,x,z,travel,now) then return end
            elseif dispatch_contact(inst,s,c,ix,iz,parts,flags,travel,proximity) then return end
        end
    end
    if cursor then Timeline.advance(cursor,inst,s,1,timers) end
    if not active(inst,s) then return end
    if s.beam then
        Beam.record(s,x,z,nx,nz,now)
        if s.remaining<=C.time_epsilon or s.travelled>=range-C.time_epsilon then finish(inst,s,nx,nz,true)
        elseif not Flight.steer(inst,s,dt) then finish(inst,s,nx,nz,false)
        else Beam.publish(inst,s,now) end
    elseif shore then require("nw/field_motion").stop(inst,nx,nz)
    elseif boundary then inst:Remove()
    else continue_flight(inst,s,parts,nx,nz,dt,range) end
end
function M.heal_fx(x,z) Effects.fx("nw_heal_fx",x,z) end
local function tick(world)
    local pool=world._nw_projectiles
    local cache,timers=Collision.frame(),{};local now=GetTime()
    for i=#pool.items,1,-1 do
        local inst=pool.items[i]
        if inst:IsValid() then
            M.step(inst,now,cache,timers)
            if inst:IsValid() and inst._shot.native then require("nw/engraved_flight").sync_native(inst,inst._shot) end
        end
        if not inst:IsValid() then
            pool.items[i]=pool.items[#pool.items];pool.items[#pool.items]=nil
        end
    end
    Triggers.flush(timers)
    if #pool.items==0 then pool.task:Cancel();pool.task=nil end
end
function M.add(inst)
    -- Orbit shields use their own update path and still need guard polling.
    local s=inst._shot
    if s and not s.placement and not Components.of(s.p).orbit_shield then
        s.guard_sweep=true
    end
    local pool=TheWorld._nw_projectiles
    if not pool then pool={items={}};TheWorld._nw_projectiles=pool end
    pool.items[#pool.items+1]=inst
    if not pool.task then pool.task=TheWorld:DoPeriodicTask(FRAMES,tick) end
end
return M
