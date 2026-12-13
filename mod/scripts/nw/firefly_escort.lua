local C=require("nw/constants/field_runtime").swarm
local Light=C.light
local Motion=require("nw/constants/motion").orbit
local Flight=require("nw/flight")
local Limits=require("nw/spell_limits")
local M={}

-- Only transitions travel over the network. Each peer interpolates its own light.
-- 0 = arrive, 1 = expire in place, 2 = body has become a projectile.
local function fade(inst)
    local state=inst._nw_fade:value()
    if state==inst._nw_last_fade then return end
    inst._nw_last_fade=state
    if state==2 then
        inst.AnimState:SetMultColour(1,1,1,0)
        if not TheNet:IsDedicated() then inst.AnimState:OverrideMultColour(1,1,1,0) end
        if inst._nw_fading then return end
    end
    if inst._nw_light_task then inst._nw_light_task:Cancel() end
    local out=state~=0
    inst._nw_fading=out
    local start,initial=GetTime(),inst._nw_brightness or 0
    local duration=out and Light.fade_out or Light.fade_in
    local target=out and 0 or Light.intensity
    inst._nw_light_task=inst:DoPeriodicTask(FRAMES,function()
        local t=math.min(1,(GetTime()-start)/duration)
        local ease=t*t*(3-2*t)
        inst._nw_brightness=initial+(target-initial)*ease
        inst.Light:SetIntensity(inst._nw_brightness)
        if not TheNet:IsDedicated() and inst._nw_fade:value()~=2 then
            inst.AnimState:OverrideMultColour(1,1,1,out and 1-ease or ease)
        end
        if t>=1 then
            inst._nw_light_task:Cancel()
            inst._nw_light_task=nil
            if out and TheWorld.ismastersim then inst.Light:Enable(false) end
        end
    end)
end

function M.create()
    local inst=CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddLight()
    MakeProjectilePhysics(inst,1,.1)
    inst.Physics:ClearCollisionMask()
    inst.entity:AddNetwork()
    inst.entity:SetCanSleep(false)
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst.persists=false
    inst.Light:SetRadius(Light.radius)
    inst.Light:SetIntensity(0)
    inst.Light:SetFalloff(Light.falloff)
    inst.Light:SetColour(unpack(Light.colour))
    inst.Light:EnableClientModulation(true)
    inst.Light:Enable(true)
    inst.AnimState:SetBank("nw_fireflies")
    inst.AnimState:SetBuild("nw_fireflies")
    inst.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    inst.AnimState:PlayAnimation("fireflies_hover_dir_0",true)
    inst.AnimState:SetLightOverride(1)
    inst._nw_insect_size=net_float(inst.GUID,"nw_firefly.size")
    inst._nw_trail_userid=net_string(inst.GUID,"nw_firefly.userid","nw_trailownerdirty")
    inst._nw_fade=net_tinybyte(inst.GUID,"nw_firefly.fade","nw_fireflydirty")
    inst.entity:SetPristine()
    if not TheNet:IsDedicated() then inst.AnimState:OverrideMultColour(1,1,1,0) end
    if not TheWorld.ismastersim then inst:ListenForEvent("nw_fireflydirty",fade) end
    inst:ListenForEvent("onremove",function() inst.Light:Enable(false) end)
    fade(inst)
    if not TheNet:IsDedicated() then require("nw/insect_swarm_visual").attach(inst,"fireflies") end
    return inst
end

local function fade_out(inst)
    inst._nw_fade:set(1)
    fade(inst)
end

function M.dispatch(member,owner)
    local inst=member.inst
    if member.dim then member.dim:Cancel() end
    inst.Physics:Stop()
    inst.Physics:SetMotorVel(0,0,0)
    inst._nw_fade:set(2)
    fade(inst)
    -- The last shot removes the field immediately. Its brief afterglow must
    -- still go out if the caster disappears during the fade.
    local function extinguish() if inst:IsValid() then inst:Remove() end end
    inst:ListenForEvent("onremove",extinguish,owner)
    inst:ListenForEvent("death",extinguish,owner)
    inst:ListenForEvent("ms_becameghost",extinguish,owner)
    inst:DoTaskInTime(Light.fade_out,inst.Remove)
end

local function reset(s,ox,oz)
    s.orbit_vx,s.orbit_vz=0,0
    s.inst.Physics:Teleport(ox+s.radius*math.cos(s.angle),s.height,oz+s.radius*math.sin(s.angle))
    s.inst.Physics:SetMotorVel(0,0,0)
end

local function advance(s,ox,oz,ux,uz,dt,age)
    local inst=s.inst
    local x,y,z=inst.Transform:GetWorldPosition()
    local qx,qz=s.radius*math.cos(s.angle),s.radius*math.sin(s.angle)
    local turn=C.escort_speed*dt
    s.angle=(s.angle+turn)%(2*math.pi)
    local nx,nz=s.radius*math.cos(s.angle),s.radius*math.sin(s.angle)
    local k=-4*math.sin(turn*.5)^2/(dt*dt)
    local vx,vz=Flight.orbit_velocity(s,dt,x,z,ox+nx,oz+nz,
        ux+(nx-qx)/dt,uz+(nz-qz)/dt,k*qx,k*qz)
    vx,vz=Limits.limit_velocity(vx,vz)
    s.orbit_vx,s.orbit_vz=vx,vz
    local vy=0
    if s.radius>0 then
        local bob=C.escort_bob_rate*age+s.phase
        vy=C.escort_bob*C.escort_bob_rate*math.cos(bob)+(s.height+C.escort_bob*math.sin(bob)-y)*6
    end
    inst.Transform:SetRotation(-math.atan2(vz,vx)/DEGREES)
    Limits.set_motor_velocity(inst,math.sqrt(vx*vx+vz*vz),vy,0)
end

function M.start(field,owner,duration)
    local anchor=field._nw_motion and field or owner
    local ox,_,oz=anchor.Transform:GetWorldPosition()
    local members={}
    -- Keep attached field modifiers centred while the visible pair tracks
    -- the caster directly. A moving field already has its own motor.
    local first=1
    if anchor==owner then
        field.Physics:ClearCollisionMask()
        members[0]={inst=field,radius=0,angle=0,height=0}
        reset(members[0],ox,oz)
        first=0
    end
    field:ListenForEvent("onremove",function()
        for i=1,#members do
            local inst=members[i].inst
            if inst:IsValid() then inst:Remove() end
        end
    end)
    for i=1,C.escort_count do
        local inst=SpawnPrefab("nw_firefly_escort")
        if not inst then field:Remove();return end
        inst._nw_insect_size:set(field._nw_insect_size:value())
        inst._nw_trail_userid:set(owner.userid or "")
        local phase=(i-1)*2*math.pi/C.escort_count
        local s={inst=inst,radius=C.escort_radius,phase=phase,angle=field.GUID%31*2*math.pi/31+phase,
            height=C.escort_height+(i-(C.escort_count+1)/2)*C.escort_height_step}
        members[i]=s
        reset(s,ox,oz)
        inst.AnimState:SetTime((i-1)/C.escort_count)
        s.dim=inst:DoTaskInTime(math.max(0,duration-Light.fade_out),function()
            s.dim=nil
            fade_out(inst)
        end)
    end
    local start=GetTime()
    local last=start
    field:DoPeriodicTask(FRAMES,function()
        if not anchor:IsValid() then field:Remove();return end
        local now=GetTime()
        local elapsed=now-last
        if elapsed<=0 then return end
        last=now
        local x,_,z=anchor.Transform:GetWorldPosition()
        local dx,dz=x-ox,z-oz
        ox,oz=x,z
        local jump=dx*dx+dz*dz>Motion.owner_jump_squared
        for i=first,#members do
            local s=members[i]
            if not s.inst:IsValid() then field:Remove();return end
            if jump then reset(s,x,z)
            else advance(s,x,z,dx/elapsed,dz/elapsed,math.min(elapsed,.25),now-start) end
        end
    end)
    return members
end

return M
