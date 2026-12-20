-- Shared client rendering and lifetime management. Chain and Twin Arc keep
-- their own timing, poses, optional-piece budgets and endpoint rules.
local C=require("nw/constants/visuals/chain")
local Glow=require("nw/projectile_glow")
local Budget=require("nw/trail_budget")
local Sprite=require("nw/local_sprite")
local M={}

local function drop(part)
    if part.fx and part.fx:IsValid() then part.fx:Remove() end
    part.fx=nil
end

local function remove(part)
    if part._trail_record then Budget.remove(part) else drop(part) end
end

-- One additive sampler per contact. Quantised envelope names are shared
-- across shots, even when light levels change.
local manager,scales,colours
local function glow_envelopes(scale,alpha)
    if manager~=EnvelopeManager then manager,scales,colours=EnvelopeManager,{},{} end
    local w=math.floor(scale*32+.5)
    local a=math.floor(alpha*32+.5)
    if not scales[w] then
        local v=w/32
        scales[w]="nw_chain_flare_size_"..w
        manager:AddVector2Envelope(scales[w],{{0,{v,v}},{1,{v,v}}})
    end
    if not colours[a] then
        local v=a/32
        local c=C.glow_colour
        colours[a]="nw_chain_flare_colour_"..a
        manager:AddColourEnvelope(colours[a],{{0,{c[1],c[2],c[3],v}},{1,{c[1],c[2],c[3],v}}})
    end
    return scales[w],colours[a]
end
M.glow_envelopes=glow_envelopes

function M.make_glow()
    local fx=CreateEntity()
    fx.entity:AddTransform()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX");fx:AddTag("NOCLICK");fx.persists=false
    if TheNet:IsDedicated() then return fx end
    local e=fx.entity:AddVFXEffect()
    e:InitEmitters(1)
    e:SetRenderResources(0,resolvefilepath(C.glow_texture),C.glow_shader)
    e:SetMaxNumParticles(0,1)
    e:SetMaxLifetime(0,C.flare_life)
    e:SetBlendMode(0,BLENDMODE.Additive)
    e:EnableBloomPass(0,true)
    e:SetUVFrameSize(0,1,1)
    e:SetSortOrder(0,0)
    e:SetSortOffset(0,5)
    e:SetRadius(0,3)
    e:SetFollowEmitter(0,true)
    local scale,colour=glow_envelopes(1,1)
    e:SetScaleEnvelope(0,scale)
    e:SetColourEnvelope(0,colour)
    return fx
end

local function show_glow(part,scale,alpha,life)
    local e=part.fx.VFXEffect
    e:ClearAllParticles(0)
    if alpha<=0 then return end
    local size,colour=glow_envelopes(scale,alpha)
    if size~=part.size_env then e:SetScaleEnvelope(0,size);part.size_env=size end
    if colour~=part.colour_env then e:SetColourEnvelope(0,colour);part.colour_env=colour end
    e:AddParticleUV(0,life,0,0,0,0,0,0,0,0)
end

local function create(style,kind)
    if kind=="glow" then return SpawnPrefab("nw_chain_glow") end
    -- Scorch uses ground orientation in the default layer.
    local fx=Sprite.create(style.bank,style.bank,kind=="scorch",style.order[kind],false)
    if kind=="seam" then fx.AnimState:SetBloomEffectHandle("shaders/anim.ksh") end
    return fx
end

function M.clear(v)
    for id,part in pairs(v.parts) do
        remove(part)
        v.parts[id]=nil
    end
end

function M.new(source,style)
    local v={source=source,parts={},tint=style.tint}
    v.put=function(id,kind,clip,pose,x,y,z,scale,brightness,alpha,optional)
        local p=v.parts[id]
        if not p then
            p={}
            v.parts[id]=p
            local allowed=not v.detached or (v.pending_echo and kind=="echo")
            if not optional or not v.source or (allowed and Budget.can_emit(v.source,style.reserve[kind])) then
                p.fx=create(style,kind)
                if optional and v.source and p.fx then Budget.track(p,v.now,drop) end
            end
        end
        p.used=true
        if not p.fx then return end
        local light=Glow.strength_at(p,x,y,z,v.now,v.ambient)
        if kind=="glow" then
            Sprite.position(p,x,y,z)
            show_glow(p,scale,brightness*alpha*light,style.hit_flare_life or style.flare_life)
            return
        end
        local a=p.fx.AnimState
        if p.clip~=clip then
            a:PlayAnimation(clip)
            a:Pause()
            p.clip=clip;p.pose=nil
        end
        if p.pose~=pose then
            a:SetTime((pose+.1)*style.frame)
            p.pose=pose
        end
        Sprite.place(p,x,y,z,scale,scale)
        if kind=="scorch" then
            Sprite.colour(p,0,alpha*light,nil,brightness)
        else
            Sprite.colour(p,light,alpha*light,v.tint[kind] or v.tint.bolt,brightness)
            if kind=="echo" and p.echo_light~=light then
                a:SetAddColour(0,0,style.echo_blue*light,0)
                p.echo_light=light
            end
        end
    end
    return v
end

function M.begin(v,style)
    v.now=GetTime()
    v.ambient=Glow.ambient_floor()
    local state=TheWorld and TheWorld.state
    local autumn=state and state.isday and (state.isautumn or state.season=="autumn")
        and not (TheWorld.HasTag and TheWorld:HasTag("cave"))
    v.tint=autumn and style.autumn_tint or style.tint
    local camera=TheCamera
    return math.rad(camera and camera.heading or 0),math.rad(camera and camera.pitch or style.camera_pitch)
end

function M.finish_frame(v)
    local visible=false
    for id,p in pairs(v.parts) do
        if not p.used then
            remove(p)
            v.parts[id]=nil
        else
            p.used=nil
            if p.fx then visible=true end
        end
    end
    v.visible=visible
end

function M.attach(inst,style,lifetime,capture,draw,can_detach)
    if TheNet:IsDedicated() then return end
    local v=M.new(inst,style)
    local born,world=GetTime(),TheWorld
    local s={seed=inst.GUID}
    local task
    local function finish()
        if v.closed then return end
        v.closed=true
        if task then task:Cancel() end
        world:RemoveEventCallback("onremove",finish)
        M.clear(v)
    end
    world:ListenForEvent("onremove",finish)
    local function refresh()
        if v.closed then return end
        local age=GetTime()-born
        if lifetime and age>=lifetime then finish();return end
        if not v.detached then capture(s,inst,age) end
        draw(v,s,age)
        if v.detached then
            if age>=style.echo_start then v.pending_echo=nil end
            if not v.visible then finish() end
        end
    end
    local function detach()
        if v.closed or v.detached then return end
        if not world:IsValid() or not can_detach(s,world,GetTime()-born) then
            finish();return
        end
        v.detached=true
        v.pending_echo=not world.ismastersim and (not style.bridge_mode or s.mode==style.bridge_mode)
        v.source={_nw_owner={userid=s.userid}}
        refresh()
        if not v.closed then task=world:DoPeriodicTask(style.frame,refresh) end
    end
    return {refresh=refresh,detach=detach}
end

return M
