local C=require("nw/constants/visuals/insect_swarm_visual")
local Flight=require("nw/elemental_flight")
local Glow=require("nw/projectile_glow")
local Layers=require("nw/painted_layers")
local M={}
local FRAME=C.frame
local profiles=C.profiles

local function visible(inst)
    repeat
        if not inst.entity:IsVisible() then return false end
        inst=inst.entity:GetParent()
    until not inst
    return true
end

local function remove(s)
    if s.closed then return end
    s.closed=true
    for _,part in ipairs(s.members) do
        if part.ink then part.ink:clear() end
        if part.fx and part.fx:IsValid() then part.fx:Remove() end
    end
    s.inst:RemoveEventCallback("onremove",s.onremove)
    if s.inst._nw_insect_swarm==s then s.inst._nw_insect_swarm=nil end
    local pool=s.pool
    for index=#pool.fields,1,-1 do
        if pool.fields[index]==s then
            pool.fields[index]=pool.fields[#pool.fields]
            pool.fields[#pool.fields]=nil
            break
        end
    end
    if #pool.fields==0 then
        pool.task:Cancel()
        pool.world:RemoveEventCallback("onremove",pool.onremove)
        if pool.world._nw_insect_swarms==pool then pool.world._nw_insect_swarms=nil end
    end
end

local function member_offset(profile,part,age,scale)
    local spread=1
    if profile.spread_time and age<profile.spread_time then
        local t=math.max(0,age/profile.spread_time)
        spread=.15+.85*(1-(1-t)*(1-t))
    end
    local pulse=profile.pulse_amp and profile.pulse_amp*math.sin(age*part.pulse_rate+part.orbit_phase) or 0
    local angle=part.orbit_phase+age*part.omega+pulse
    local radial=profile.radial_amp and profile.radial_amp*math.sin(age*part.radial_rate+part.orbit_phase*1.7) or 0
    local radius=(part.radius+radial)*spread*scale
    return math.cos(angle)*radius,math.sin(angle)*radius*profile.depth
end

-- The networked escort carries its own upright animation. Only the wisps
-- and motes are local sprites, sampled from the interpolated flight path.
local function draw_escort(s,now,x,y,z,scale,shown,ambient)
    local inst,part=s.inst,s.members[1]
    if not shown or inst._nw_fade:value()==2 then
        part.ink:clear()
        return
    end
    local dx,dz=x-(part.x or x),z-(part.z or z)
    if dx*dx+dz*dz>.00001 then
        local dir=Flight.motion_direction(nil,x,y,z,dx,0,dz,C.directions)
        local side=math.cos(dir*2*math.pi/C.directions)
        if math.abs(side)>.16 then part.sign=side<0 and -1 or 1 end
        part.dx,part.dz=dx,dz
    end
    part.x,part.y,part.z=x,y,z
    inst.AnimState:SetScale((part.sign or 1)*scale,scale)
    part.ink:begin(x,y,z,now,ambient)
    s.style.hover_detail(part,part.ink,now-s.started,scale)
    part.ink:finish()
end

local function draw(s,now,x,y,z,scale,shown,ambient)
    if s.id=="fireflies" then return draw_escort(s,now,x,y,z,scale,shown,ambient) end
    local profile=profiles[s.id]
    local height=y+profile.height
    local age=now-s.started
    local active=s.inst._nw_insect_count and s.inst._nw_insect_count:value() or #s.members
    local root_scale=math.sqrt(scale)
    for _,part in ipairs(s.members) do
        local alive=shown and part.index<=active
        if alive~=part.visible then
            part.visible=alive
            if alive then part.fx:Show() else part.fx:Hide() end
            if part.fx.DynamicShadow then part.fx.DynamicShadow:Enable(alive) end
        end
        if alive then
            local ox,oz=member_offset(profile,part,age,scale)
            local px,pz=x+ox,z+oz
            local py=height+(part.layer_height or 0)*root_scale+profile.bob*root_scale*math.sin(age*part.bob_rate+part.orbit_phase)
            if py<0 then py=0 end
            local dx,dz=part.x and px-part.x or 0,part.z and pz-part.z or 0
            if dx*dx+dz*dz<.00000001 then
                local bx,bz=member_offset(profile,part,age-FRAME,scale)
                dx,dz=ox-bx,oz-bz
            end
            part.x,part.y,part.z=px,py,pz
            part.heading=math.atan2(dz,dx)
            part.fx.Transform:SetPosition(px,py,pz)
            if scale~=part.scale then
                part.scale=scale
                part.fx.Transform:SetScale(scale,scale,scale)
                if part.fx.DynamicShadow and profile.shadow then
                    part.fx.DynamicShadow:SetSize(profile.shadow[1]*scale,profile.shadow[2]*scale)
                end
            end
            local anim=part.fx.AnimState
            part.fx.Transform:SetRotation(-math.deg(part.heading))
            local strength=Glow.strength_at(part,px,py,pz,now,ambient)
            anim:SetLightOverride(strength)
            anim:SetMultColour(1,1,1,strength)
        end
    end
    s.scale=scale
end

local function tick(world)
    local pool=world._nw_insect_swarms
    if not pool then return end
    local now,ambient=GetTime(),Glow.ambient_floor()
    for index=#pool.fields,1,-1 do
        local s=pool.fields[index]
        local inst=s.inst
        if inst:IsValid() then
            local x,y,z=inst.Transform:GetWorldPosition()
            local size=inst._nw_insect_size:value()
            if size>0 then draw(s,now,x,y,z,size,visible(inst),ambient) end
        else remove(s) end
    end
end

function M.detach(inst)
    if inst._nw_insect_swarm then remove(inst._nw_insect_swarm) end
end

local function make(id,guid,now,inst)
    local style=require("nw/flight_vfx").by_id[id]
    local profile=profiles[id]
    if id=="fireflies" then
        return {inst=inst,id=id,started=now,style=style,
            members={{ink=Layers.new(style.bank,inst),phase=guid%17/17}}}
    end
    local frames=profile.native_frames
    local s={inst=inst,id=id,started=now,period=frames*FRAME,members={}}
    local seed=guid%C.seed_modulus*C.seed_step
    local group_sign=profile.same_direction and (guid%2==0 and 1 or -1) or nil
    local radius_step=profile.radius_step~=nil and profile.radius_step or C.radius_step
    local speed_step=profile.speed_step~=nil and profile.speed_step or C.speed_step
    local base_playback=profile.playback or C.playback
    local playback_step=profile.playback_step~=nil and profile.playback_step or C.playback_step
    for index=1,profile.count do
        local fx=CreateEntity()
        fx.entity:AddTransform();fx.entity:AddAnimState();fx.entity:SetCanSleep(false)
        fx:AddTag("FX");fx:AddTag("NOCLICK");fx.persists=false
        local playback=base_playback+(index-1)*playback_step
        local phase=((guid/frames+(index-1)/profile.count)%1)*s.period
        fx.Transform:SetFourFaced()
        if profile.shadow then
            fx.entity:AddDynamicShadow()
            fx.DynamicShadow:SetSize(profile.shadow[1],profile.shadow[2])
            fx.DynamicShadow:Enable(false)
        end
        fx.AnimState:SetBank(profile.native_bank)
        fx.AnimState:SetBuild(profile.native_build)
        fx.AnimState:PlayAnimation(profile.native_anim,true)
        fx.AnimState:SetDeltaTimeMultiplier(playback)
        fx.AnimState:SetTime(phase)
        fx:Hide()
        local sign=group_sign or (index%2==0 and -1 or 1)
        s.members[index]={index=index,fx=fx,visible=false,
            radius=profile.radius+(index-1)*radius_step,orbit_phase=seed+(index-1)*2*math.pi/profile.count,
            omega=(profile.speed+index*speed_step)*sign,bob_rate=C.bob_rate+index*C.bob_rate_step,
            pulse_rate=(profile.pulse_rate or 0)+(index-1)*(profile.pulse_step or 0),
            radial_rate=(profile.radial_rate or 0)+(index-1)*(profile.radial_step or 0),
            layer_height=profile.layer_heights and profile.layer_heights[index] or 0,
            phase=phase,playback=playback}
    end
    return s
end

function M.attach(inst,id)
    if TheNet:IsDedicated() or (id~="fireflies" and not profiles[id]) then return end
    local previous=inst._nw_insect_swarm
    if previous and previous.id==id then return previous end
    if previous then remove(previous) end
    local pool=TheWorld._nw_insect_swarms
    if not pool then
        pool={world=TheWorld,fields={}}
        TheWorld._nw_insect_swarms=pool
        pool.task=TheWorld:DoPeriodicTask(FRAME,tick)
        pool.onremove=function()
            for index=#pool.fields,1,-1 do remove(pool.fields[index]) end
        end
        TheWorld:ListenForEvent("onremove",pool.onremove)
    end
    local s=make(id,inst.GUID or 0,GetTime(),inst)
    s.pool=pool
    s.onremove=function() remove(s) end
    inst._nw_insect_swarm=s
    pool.fields[#pool.fields+1]=s
    inst:ListenForEvent("onremove",s.onremove)
    return s
end

return M
