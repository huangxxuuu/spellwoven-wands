local C = require("nw/constants/visuals/heavy_vfx")
local Particles = require("nw/heavy_particles")
local Records = require("nw/particle_records")
local Glow = require("nw/projectile_glow")
local Budget = require("nw/trail_budget")
local Limits = require("nw/spell_limits")
local Emitter = require("nw/pixel_trail_emitter")({
    prefix=C.prefix, prefab=C.prefab, outer=C.ash, compact=C.ember,
    interpolation_slack=C.interpolation_slack,
})
local M = {create_emitter=Emitter.create_emitter}
local channels = {ash=Emitter.outer, ember=Emitter.compact}
local spare_limit = C.ash.particles + C.ember.particles
local layers = {"ash","chip","echo","ember"}
local reserve = {ash=1,chip=3,echo=5,ember=9}

local function bank(fx)
    fx.AnimState:SetBank(C.bank)
    fx.AnimState:SetBuild(C.bank)
    fx.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
end

local function light_at(fx,time,ambient)
    if time==nil then
        Glow.update(fx)
    else
        local state = fx._nw_projectile_glow or {}
        fx._nw_projectile_glow = state
        local x,y,z
        if not ambient or ambient<Glow.threshold then x,y,z = fx.Transform:GetWorldPosition() end
        local light = Glow.strength_at(state,x,y,z,time,ambient)
        if state.heavy_light~=light then
            fx.AnimState:SetLightOverride(light)
            state.heavy_light=light
        end
    end
    return fx._nw_projectile_glow.strength
end

-- Zero light override alone would leave an opaque silhouette.
local function mask(fx)
    local light = fx._nw_projectile_glow and fx._nw_projectile_glow.strength or 1
    if fx._heavy_light~=light then
        fx._heavy_light = light
        fx.AnimState:SetMultColour(1,1,1,light)
    end
end

-- A stage change swaps the plates without rewinding the 36-frame rotation.
function M.head(fx, level, age)
    if fx._heavy_stage~=level then
        fx._heavy_stage = level
        fx.AnimState:PlayAnimation("fly"..level,true)
        fx.AnimState:SetTime(age%C.period)
    end
    mask(fx)
end

local function pose(fx, name, age)
    if fx._heavy_pose~=name then
        fx._heavy_pose = name
        fx.AnimState:PlayAnimation(name)
        fx.AnimState:Pause()
    end
    fx.AnimState:SetTime(math.max(0,age))
end

-- Each echo keeps its birth pose. A chip has an independent tumble and projectile arc.
function M.segment(fx, kind, index, age, progress, scale, time, ambient)
    local anim = fx.AnimState
    local light = light_at(fx,time,ambient)
    if kind=="echo" then
        if fx._heavy_echo_frame~=index then
            pose(fx,"fly"..(1+math.floor(index/36)%3),index%36/30)
            fx._heavy_echo_frame = index
        end
        scale = scale*(1-.08*progress)
        anim:SetMultColour(.67,.47,.86,.46*(1-progress^1.45)*light)
        if fx._heavy_add~=light then
            anim:SetAddColour(.115*light,.05*light,.21*light,0)
            fx._heavy_add=light
        end
    elseif kind=="chip" then
        pose(fx,"rock"..index,age%C.chip.clip_time)
        anim:SetMultColour(1,1,1,math.min(1,4*(1-progress))*light)
    elseif kind=="ring" then
        pose(fx,"ring",age)
        anim:SetMultColour(1,1,1,(1-progress^1.5)*light)
    end
    if fx._heavy_scale~=scale then
        anim:SetScale(scale,scale)
        fx._heavy_scale=scale
    end
end

local function animate(s, p)
    local age = math.max(0,s.time-p.born)
    if p.kind=="echo" then
        M.segment(p.fx,p.kind,p.angle,age,math.min(1,age/p.lifetime),p.size,s.time,s.ambient)
        return
    end
    local t = math.min(age,p.landing or age)
    local y = p.y + p.vy*t - (p.gravity or 0)*t*t*.5
    p.fx.Transform:SetPosition(p.x+p.vx*t,math.max(0,y),p.z+p.vz*t)
    M.segment(p.fx,p.kind,p.angle,t,math.min(1,age/p.lifetime),p.size,s.time,s.ambient)
end

local function discard(p)
    p.expires = 0
    if p.fx and p.fx:IsValid() then p.fx:Remove() end
end

local function new_visual()
    local fx = CreateEntity()
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX")
    fx:AddTag("NOCLICK")
    fx.persists = false
    bank(fx)
    return fx
end

-- The shell's 108 poses live in an animation bank, not a particle texture.
-- Give each flight emitter a bounded sprite channel, independent of the
-- moving native smoke origin. Only write the world position at birth.
local function release_echo(p)
    p.expires = 0
    local fx = p.fx
    if fx:IsValid() then
        fx:Hide()
        fx._nw_projectile_glow = nil
        local pool = p.echo_pool
        pool.free[#pool.free+1] = fx
    end
    p.fx,p.echo_pool = nil,nil
end

local function emit_echo(s,p)
    local pool = s.echo_pool
    if not pool then
        pool = {free={},count=0}
        s.echo_pool = pool
    end
    local fx = table.remove(pool.free)
    if not fx then
        if pool.count>=C.echo.particles then return end
        fx = new_visual()
        -- Separate render layers keep the head in front even when the
        -- projectile doubles back or the camera looks along its path.
        fx.AnimState:SetLayer(LAYER_BACKGROUND)
        pool.count = pool.count+1
    end
    fx.Transform:SetPosition(p.x,p.y,p.z)
    p.fx,p.size,p.echo_pool = fx,s.scale,pool
    s.pieces[#s.pieces+1] = p
    animate(s,p)
    fx:Show()
    Budget.track(p,p.born,release_echo)
end

local function animate_piece(s,p)
    local fx = new_visual()
    if p.kind=="ring" then
        fx.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
        fx.AnimState:SetLayer(LAYER_BACKGROUND)
    else
        fx.AnimState:SetFinalOffset(C[p.kind].sort_offset)
    end
    if p.gravity and p.gravity>0 then
        p.landing = (p.vy+math.sqrt(p.vy*p.vy+2*p.gravity*p.y))/p.gravity
    end
    p.fx,p.size = fx,s.scale
    s.pieces[#s.pieces+1] = p
    animate(s,p)
end

-- Native particles move in units/tick. Query light at the current position
-- after drag, including after the emitter has stopped following the head.
local function brightness(s,p)
    if s.ambient>=Glow.threshold then
        p.strength,p.dark_since,p.dark_from = 1,nil,nil
        return 0
    end
    local ticks = (s.time-p.born)/s.tick
    local drag = C[p.kind].drag
    local travel = (1-(1-drag)^ticks)/drag
    local value = Glow.strength_at(p,p.x+p.vx*travel,p.y+p.vy*travel,p.z+p.vz*travel,s.time,s.ambient)
    return Emitter.levels - math.floor(value*Emitter.levels+.5)
end

local function room(s,n)
    return (not s.share or #s.parts+#s.pieces+n<=s.share) and Budget.can_emit(s.inst,n)
end

local function emit(s,kind,e)
    if not room(s,1) then return end
    local cfg = C[kind]
    local back = 1-e.u
    local life = e.lifetime or cfg.lifetime
    local age = s.burst_age or s.dt*back
    if age >= life then return end
    local p = channels[kind] and Records.take(s) or {}
    p.kind,p.angle,p.born,p.lifetime,p.expires=kind,e.angle,s.time-age,life,s.time-age+life
    p.x,p.y,p.z=s.x-s.dx*back+(e.x or 0),math.max(0,s.y+(e.y or 0)),s.z-s.dz*back+(e.z or 0)
    p.vx,p.vy,p.vz,p.gravity=e.vx or 0,e.vy or 0,e.vz or 0,cfg and cfg.gravity
    if kind=="echo" then return emit_echo(s,p) end
    if channels[kind] then
        -- Use sub-tick compensation without replaying every smoke channel for
        -- every birth. Full skipped ticks are replayed by the shared emitter.
        -- A nominal two-tick delay can be a few ulps short. A raw modulus
        -- would incorrectly put the particle one tick ahead of its neighbours.
        local late = math.max(0,age-s.tick*math.floor(age/s.tick+.000001))
        local k = (1-cfg.drag)^(late/s.tick)
        local travel = s.tick*(1-k)/cfg.drag
        p.x,p.y,p.z = p.x+p.vx*travel,p.y+p.vy*travel,p.z+p.vz*travel
        p.vx,p.vy,p.vz = p.vx*s.tick*k,p.vy*s.tick*k,p.vz*s.tick*k
        p.born,p.lifetime = p.born+late,life-late
        p.phase,p.rotation,p.spin = channels[kind],e.angle+cfg.spin*late,cfg.spin*s.tick
        if kind=="ash" then p.u_frame = math.floor(e.angle/90)*.25 end
        p.level = brightness(s,p)
        s.parts[#s.parts+1] = p
        Emitter.add(s,p)
    else
        animate_piece(s,p)
    end
    Budget.track(p,p.born,discard)
end

local function advance(s,parts)
    local n = 0
    for i=1,#parts do
        local p = parts[i]
        if p.expires <= s.time+.000001 then
            Budget.remove(p)
            if parts==s.parts and s.inst then Records.keep(s,p,spare_limit) end
        else
            n = n+1
            parts[n] = p
            if p.fx then
                animate(s,p)
            elseif s.ambient<Glow.threshold or p.strength~=1 or p.dark_since then
                local level = brightness(s,p)
                if level~=p.level then Emitter.refresh(s,p,level) end
            end
        end
    end
    for i=#parts,n+1,-1 do parts[i] = nil end
end

local function level(inst,age)
    local field = inst._nw_fx_stage
    local value = field and field:value() or 0
    return value>=1 and value<=3 and value or Particles.stage(age)
end

local function sample(s,visual,x,y,z)
    local inst = s.inst
    local visible = not visual or visual.entity:IsVisible()
    local age = s.time-s.started
    local stage = level(inst,age)
    local size = math.max(1,inst._size:value())
    if visual then M.head(visual,stage,age) end
    local dx,dz = x-s.x,z-s.z
    local d = math.sqrt(dx*dx+dz*dz)
    local valid = visible and s.visible and s.dt>0 and s.dt<=C.max_sample_frames*FRAMES+.000001
        and d<=Limits.max_speed*s.dt+C.interpolation_slack
    s.x,s.y,s.z,s.visible = x,y,z,visible
    Emitter.move(s,size)
    if not valid then s.samples={};return end
    if d<.001 then return end
    s.dx,s.dz = dx,dz
    local frame = s.frame
    if not frame then frame={seed=s.seed,reuse_events=true};s.frame=frame end
    frame.dx,frame.dz,frame.distance,frame.speed=dx/d,dz/d,d,d/s.dt
    frame.dt,frame.time,frame.size,frame.stage=s.dt,age,size,stage
    if inst and Budget.limit~=0 then
        local others = s.world._nw_elemental_flights
        local shots = s.world._nw_heavy_flights+(others and #others.shots or 0)
        s.share = math.max(1,math.floor(Budget.ceiling(inst)/shots))
    else
        s.share = nil
    end
    for i,kind in ipairs(layers) do
        -- Shed embers, then afterimages, then stones before the short smoke.
        if room(s,reserve[kind]) then
            frame.state = s.samples[i] or {}
            s.samples[i] = frame.state
            Particles.trail(kind,frame,s.spawn[kind])
        else
            s.samples[i] = nil
        end
    end
end

local function shake(s)
    if not (ThePlayer and ThePlayer.Transform and TheCamera and TheCamera.Shake) then return end
    local x,_,z = ThePlayer.Transform:GetWorldPosition()
    local cfg = C.shake
    local falloff = 1-((x-s.x)^2+(z-s.z)^2)/(cfg.radius^2)
    if falloff>0 and s.time>=(TheWorld._nw_heavy_shake_next or 0) then
        -- FollowCamera:Shake respects Profile:IsScreenShakeEnabled().
        TheWorld._nw_heavy_shake_next = s.time+cfg.cooldown
        TheCamera:Shake(CAMERASHAKE.VERTICAL,cfg.duration,cfg.speed,cfg.scale*falloff)
    end
end

local function burst(s)
    s.contact = nil
    s.burst_age = math.max(0,s.time-s.started-C.burst_delay)
    -- If PostUpdate skipped frames, catch up with the flash instead of
    -- restarting a full explosion once the networked contact is gone.
    if s.burst_age<C.ring_life then shake(s) end
    emit(s,"ring",{u=1,y=-s.y,lifetime=C.ring_life})
    local function available()
        local pool = s.world._nw_trail_budget
        return Budget.ceiling(nil)-(pool and pool.count or 0)
    end
    local left = available()
    if left<=0 then return end
    local stones = math.ceil(left*.55)
    Particles.burst("chip",s.seed,s.scale,s.spawn.chip,nil,s.stage,stones)
    Particles.burst("ash",s.seed,s.scale,s.spawn.ash,nil,s.stage,available())
    if room(s,1) then Particles.burst("ember",s.seed,s.scale,s.spawn.ember,nil,s.stage,available()) end
end

local function update(s,now)
    if s.anchor and s.inst then
        -- On a remote client the dirty message can precede the transform.
        local v = s.inst._visual
        s.x,s.y,s.z = v.Transform:GetWorldPosition()
        s.visible,s.anchor = v.entity:IsVisible(),false
        -- Discard the first light sample at the temporary map origin too.
        local glow = v._nw_projectile_glow
        if glow then glow.strength,glow.dark_since = nil,nil end
        Glow.update(v)
        mask(v)
        Emitter.move(s,math.max(1,s.inst._size:value()))
    end
    if now==s.time then return end
    s.dt,s.time,s.ambient,s.tick = now-s.time,now,Glow.ambient_floor(),TheSim:GetTickTime()
    advance(s,s.parts)
    advance(s,s.pieces)
    if s.flash then
        if s.flash:IsValid() and now-s.started<C.impact_life-.000001 then
            light_at(s.flash,now,s.ambient)
            mask(s.flash)
        else
            s.flash = nil
        end
    end
    if s.inst then
        local visual = s.inst._visual
        sample(s,visual,visual.Transform:GetWorldPosition())
    elseif s.contact and now>=s.started+C.burst_delay-.000001 then
        burst(s)
    end
    if not s.inst and not s.contact and not s.flash and #s.parts==0 and #s.pieces==0 then
        s.fx:Remove()
        return
    end
    Emitter.redraw(s,now)
end

local function start(s)
    local inst = s.inst
    s.time = GetTime()
    s.world,s.started,s.dx,s.dz = TheWorld,s.time,0,0
    s.visible,s.anchor = true,not TheWorld.ismastersim
    s.parts,s.pieces,s.samples,s.spawn = {},{},{},{}
    for _,kind in ipairs(layers) do
        local key = kind
        s.spawn[key] = function(e) emit(s,key,e) end
    end
    local fx = Emitter.start(s)
    s.fx = fx
    local function retire()
        if not s.inst then return end
        s.inst = nil
        local left = s.world._nw_heavy_flights-1
        s.world._nw_heavy_flights = left>0 and left or nil
    end
    fx:ListenForEvent("onremove",function()
        retire()
        for _,p in ipairs(s.parts) do Budget.remove(p) end
        for _,p in ipairs(s.pieces) do Budget.remove(p) end
        if s.echo_pool then
            for _,sprite in ipairs(s.echo_pool.free) do
                if sprite:IsValid() then sprite:Remove() end
            end
        end
        Emitter.stop(s)
    end)
    fx:ListenForEvent("onremove",function() fx:Remove() end,TheWorld)
    if inst then
        s.world._nw_heavy_flights = (s.world._nw_heavy_flights or 0)+1
        s.visible = inst._visual.entity:IsVisible()
        fx:ListenForEvent("onremove",retire,inst)
    end
    EmitterManager:AddEmitter(fx,nil,function() update(s,GetTime()) end)
    return s
end

function M.attach(inst)
    if TheNet:IsDedicated() or inst._nw_heavy_vfx then return end
    inst._nw_heavy_vfx = true
    local visual = inst._visual
    local scale = math.max(1,inst._size:value())
    bank(visual)
    M.head(visual,level(inst,0),0)
    local x,y,z = visual.Transform:GetWorldPosition()
    start({inst=inst,x=x,y=y,z=z,scale=scale,seed=inst.GUID})
end

function M.impact(inst,visual)
    if TheNet:IsDedicated() or inst._nw_heavy_burst then return end
    inst._nw_heavy_burst = true
    local scale = math.max(1,inst._size:value())
    bank(visual)
    visual.Transform:SetScale(scale,scale,scale)
    visual.AnimState:PlayAnimation("impact")
    Glow.update(visual)
    mask(visual)
    local x,y,z = inst.Transform:GetWorldPosition()
    local detail = inst._nw_fx_detail
    start({x=x,y=y+inst._height:value(),z=z,scale=scale,seed=inst.GUID,
        contact=true,flash=visual,stage=detail and detail:value()})
end

return M
