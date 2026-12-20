local C=require("nw/constants/field_runtime")
local Components=require("nw/spell_components")
local Effects=require("nw/spell_effects")
local Target=require("nw/targeting")
local Stored=require("nw/persistent_fields")
local Field=require("nw/field_effects")
local Area=require("nw/field_area")
local Stages=require("nw/field_stages")
local Size=require("nw/projectile_size")
local M={}

function M.can_break(inst,actor)
    if not inst._nw_break then return false end
    if inst._nw_stored then return true end
    return actor~=nil and actor==inst._nw_owner
end

local function health(inst,amount,invincible)
    inst:AddComponent("health")
    inst.components.health:SetMaxHealth(amount)
    if invincible then inst.components.health:SetInvincible(true) end
    inst:AddComponent("combat")
end

function M.attackable(inst)
    inst:AddComponent("inspectable")
    health(inst,C.attackable_health,true)
    local function struck(_,data)
        if M.can_break(inst,data and data.attacker) then inst._nw_break(data and data.attacker,true) end
    end
    inst:ListenForEvent("attacked",struck)
    inst:ListenForEvent("blocked",struck)
    inst:ListenForEvent("explosion",function(_,data)
        if inst._nw_stored and M.can_break(inst,data and data.explosive) then
            inst._nw_break(data and data.explosive,true)
        end
    end)
end

function M.install(inst,c)
    inst.persists=c.permanent or false
    if c.permanent then Stored.install(inst) end
    if c.breakable then M.attackable(inst) end
    if c.follower_health then
        inst:AddComponent("inspectable")
        health(inst,c.follower_health)
        inst.components.health.nofadeout=true
        inst:AddComponent("follower")
        inst:ListenForEvent("death",inst.Remove)
    end
    inst.Launch=M.launch
end

function M.sound(owner,x,z,note,shift,beats)
    local sound,params,duration=require("nw/arsenal").tone(note,shift,beats)
    if not sound then return false end
    local fx=Effects.fx("nw_note_sound",x,z)
    if fx then
        fx.SoundEmitter:PlaySoundWithParams(sound,params)
        fx:DoTaskInTime(duration+C.sound_tail,fx.Remove)
        return true
    end
    return false
end

local function finish(s)
    local inst=s.inst
    if not inst:IsValid() or s.closing then return end
    s.closing=true
    Stages.finish(inst)
    if inst.FinishField then inst:FinishField() else inst:Remove() end
end

local function dispatch(s,op,triggerer)
    local x,y,z=s.inst.Transform:GetWorldPosition()
    return Area.apply(s,op,x,y,z,triggerer)
end

-- Claim before executing an effect. A blast can hit this field recursively.
-- Only a reusable trigger can retry. A timed field still expires on failure.
local function consume(s,op,triggerer,attacked)
    local inst=s.inst
    if inst._nw_spent then return end
    if inst._nw_stored and not s.c.store_payload then
        s.owner=Stored.owner(inst)
        if not s.owner and (triggerer or attacked) then
            local caster=require("nw/payload_caster")
            local x,_,z=inst.Transform:GetWorldPosition()
            s.owner=caster.resolve(triggerer) or caster.neutral(x,z)
        end
        if not s.owner then return end
    end
    inst._nw_spent=true
    if dispatch(s,op,triggerer)==false and op.retry then inst._nw_spent=false;return end
    finish(s)
end

local function proximity(s,params)
    local inst,p=s.inst,s.p
    local op=params.effect or s.c.on_break
    local function trigger() consume(s,op) end
    inst._nw_proximity={radius=p.radius,trigger=trigger}
    local options={exclude=inst}
    local delay=inst._nw_stored and inst._nw_stored.arm_left or params.delay
    inst._nw_armed_at=GetTime()+delay
    inst:DoPeriodicTask(params.interval,function()
        -- Keep the original poll tick when waking. A sleeping mine needs
        -- neither a roster lookup nor an owner/target eligibility check.
        if inst:IsAsleep() then return end
        local owner=s.owner
        if inst._nw_stored then owner=Stored.owner(inst) end
        if not owner then return end
        local x,_,z=inst.Transform:GetWorldPosition()
        if Target.any(owner,x,z,p.radius,p.flags,options) then trigger() end
    end,delay)
end

local function pulse_schedule(s,params)
    local inst,p=s.inst,s.p
    local completed=0
    if params.numbered then
        inst._nw_radius:set(p.radius)
        inst:SetDuration(s.duration)
    end
    local function through(index)
        while completed<index and inst:IsValid() and Effects.live(s.owner) do
            completed=completed+1
            if params.numbered then inst._nw_pulse:set(completed) else Stages.pulse(inst) end
            dispatch(s,params.effect)
        end
    end
    local count=params.centered and p.pulses or #params.times
    for i=1,count do
        local when=params.centered and s.duration*(i-.5)/count or Field.time(p,params.times[i])
        if params.warning then
            local warning=Stages.duration(p.id,"warning")*Stages.storm_time_scale(p)
            inst:DoTaskInTime(math.max(0,when-warning),function() Stages.warning(inst) end)
        end
        inst:DoTaskInTime(when,function() through(i) end)
    end
    -- Several scaled pulses and expiry can be quantized to the same tick.
    if params.numbered then s.flush=function() through(count) end end
end

local function scan(s,params)
    if params.suppress_secondary and s.p.secondary then return end
    local x,y,z
    if params.stationary then x,y,z=s.inst.Transform:GetWorldPosition() end
    local function tick()
        if params.stationary then Area.apply(s,params.effect,x,y,z)
        else dispatch(s,params.effect) end
    end
    if params.immediate then
        s.inst._nw_field_fired=true
        tick()
    end
    s.inst:DoPeriodicTask(params.interval,tick,params.immediate and params.interval or 0)
end

local start={proximity=proximity,pulses=pulse_schedule,scan=scan}
function start.pass_creatures(s)
    local motion=s.inst._nw_motion
    if motion then motion.pass_creatures=true end
end
function start.track(s,key) require("nw/spell_limits").track(s.inst,s.owner,key) end
function start.follower_health(s)
    local follower=s.inst.components.follower
    follower:SetLeader(s.owner)
    follower:StopLeashing()
end
function start.decoy_health(s,amount) health(s.inst,amount,true) end
function start.water(s,wetness)
    s.inst:AddComponent("wateryprotection")
    s.inst.components.wateryprotection.addwetness=wetness
end
function start.footprint(s) s.inst:SetFootprint(s.p.radius,s.p.width,s.duration) end
function start.fall(s)
    s.inst:DoTaskInTime(math.max(0,s.duration-Stages.fall_time),function() Stages.fall(s.inst) end)
end
function start.on_break(s,op)
    s.inst._nw_break=function(actor,attacked) consume(s,op,actor,attacked) end
end
function start.on_spawn(s,op)
    -- From here a synchronous effect may already have changed the world,
    -- even if a callback then interrupts this launch.
    s.inst._nw_field_fired=true
    Area.apply(s,op,s.x,0,s.z)
    -- A synchronous detonation may remove its caster and the field.
    return s.inst:IsValid()
end
function start.guard(s,params) require("nw/guard_ring").start(s.inst,s.owner,s.p,params) end
function start.seek(s) require("nw/field_shots").start(s) end
function start.melee(s)
    require("nw/melee").launch(s.inst,s.owner,s.p,s.x,s.z,s.dx,s.dz,function() end)
end

-- Fresh placements and restored ones use the same event wiring. Only the
-- persistent owner lookup and payload executor differ between these paths.
local function activate(c,inst,owner,p,x,z,dx,dz,fire)
    local s={inst=inst,owner=owner,p=p,c=c,x=x,z=z,dx=dx,dz=dz,fire=fire}
    s.finish=function() finish(s) end
    local duration=c.duration_key and p[c.duration_key] or c.field_duration
    s.duration=c.fixed_duration or duration and Field.time(p,duration)
    for _,key in ipairs(c.startup) do
        if start[key](s,c[key])==false then return end
    end
    if s.duration and inst:IsValid() then
        inst:DoTaskInTime(s.duration,function()
            if s.flush then s.flush() end
            if c.on_expire then consume(s,c.on_expire) else finish(s) end
        end)
    end
    if c.rim then require("nw/shock_ring").start(inst,owner,p,s.duration,c.rim) end
end

function M.start(inst,owner,p,dx,dz,fire,loading)
    Stages.start(inst,p.id,p,loading)
    local x,_,z=inst.Transform:GetWorldPosition()
    activate(Components.of(p),inst,owner,p,x,z,dx,dz,fire)
end

-- Direct callers supply the placement point and manage their own visuals.
M.actions={}
for id,d in pairs(require("nw/definitions").spells) do
    local c=d.components
    if c.field then M.actions[id]=function(...) return activate(c,...) end end
end

function M.launch(inst,owner,p,x,z,dx,dz,cleanup,height,fire,payload)
    local c=Components.of(p)
    if c.permanent then cleanup() else inst:ListenForEvent("onremove",cleanup) end
    inst.Transform:SetPosition(x,0,z)
    if c.ground and require("nw/ground_fields").sink(inst) then return end
    if not Effects.live(owner) or not c.allow_water and not TheWorld.Map:IsPassableAtPoint(x,0,z,true) then
        inst:Remove();return
    end
    if c.permanent then Stored.launch(inst,owner,p,dx,dz,height,payload);return end
    Size.field(inst,p)
    if c.insects then
        inst._nw_insect_size:set(Size.factor(p))
        inst._nw_trail_userid:set(owner.userid or "")
    end
    inst._nw_owner=owner
    local function expire() if inst:IsValid() then inst:Remove() end end
    inst:ListenForEvent("death",expire,owner)
    inst:ListenForEvent("onremove",expire,owner)
    inst:ListenForEvent("ms_becameghost",expire,owner)
    if c.attach_owner then
        inst.entity:SetParent(owner.entity)
        inst.Transform:SetPosition(0,0,0)
        Field.attach(inst,owner,p)
    elseif require("nw/field_motion").start(inst,owner,p,dx,dz)==false then return end
    M.start(inst,owner,p,dx,dz,fire)
end
return M
