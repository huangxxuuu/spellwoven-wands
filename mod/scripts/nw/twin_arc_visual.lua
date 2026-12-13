-- Client-only violet-white Twin Arc renderer reusing nw_chain_arc and nw_chain_glow.
-- Bridge mode (-1) tracks both live projectiles during the active flash while
-- leaving a frozen dark-violet residual afterimage behind moving shots.
-- Hit mode (-2) wraps the struck target in shock net, soft bloom and needle sparks.
local C=require("nw/constants/visuals/twin_arc")
local Glow=require("nw/projectile_glow")
local Budget=require("nw/trail_budget")
local Electric=require("nw/electric_visual")
local Chain=require("nw/chain_visual")
local M={BRIDGE=C.bridge_mode,HIT=C.hit_mode}
local TAU=2*math.pi

local function saturate(t) return math.max(0,math.min(1,t)) end

local function fit(length,size)
    local ratio=length/(C.section*size)
    local prefix="arc_"
    if ratio<.75 then
        prefix="short_"
        ratio=ratio/.6
        if ratio<.75 then size=size*ratio/.75;ratio=.75 end
    elseif ratio>1.35 then
        prefix="long_"
        ratio=ratio/1.2
        if ratio>1.35 then size=size*ratio/1.35;ratio=1.35 end
    end
    return prefix,ratio,size
end

local function span(length,size)
    local n=math.max(1,math.floor(length/(C.section*size)+.5))
    return n,fit(length/n,size)
end

local function screen_point(sim,x,y,z,rx,rz)
    local px,py=sim:GetScreenPos(x,y,z)
    local right,up=sim:GetScreenPos(x+rx,y,z+rz)
    if not (px and py and right and up) then return end
    local dx,dy=right-px,up-py
    local ppu=math.sqrt(dx*dx+dy*dy)/C.ruler
    if ppu>.001 and ppu<math.huge then return px,py,ppu end
end

local function screen_span(x0,y0,z0,dx,dy,dz,heading)
    local sim=TheSim
    if not (sim and sim.GetScreenPos) then return end
    local rx,rz=-math.sin(heading)*C.ruler,math.cos(heading)*C.ruler
    local x,y,a=screen_point(sim,x0,y0,z0,rx,rz)
    local tx,ty,b=screen_point(sim,x0+dx,y0+dy,z0+dz,rx,rz)
    if not (a and b) then return end
    local sx,sy=tx-x,y-ty
    local pixels=math.sqrt(sx*sx+sy*sy)
    if pixels<.5 then return 0,0,1,1 end
    local distance=math.sqrt(dx*dx+dy*dy+dz*dz)
    if pixels<=(a+b)*distance+1 then return sx,sy,a,b end
end

local function project_chord(x0,y0,z0,dx,dy,dz,heading,pitch)
    local sx,sy,ppu0,ppu1=screen_span(x0,y0,z0,dx,dy,dz,heading)
    if not sx then
        sx,sy=Electric.project(dx,dy,dz,heading,pitch)
        ppu0,ppu1=1,1
    end
    local pixels=math.sqrt(sx*sx+sy*sy)
    return sx,sy,ppu0,ppu1,pixels,pixels*2/(ppu0+ppu1)
end

local function fleck(put,id,kind,seed,age,life,x,y,z,size,brightness)
    if age>=life then return end
    local t=age/life
    local angle=(seed%29)*TAU/29
    local r=(.10+.58*t*(2-t))*size
    put(id,kind,kind,seed%12,x+r*math.cos(angle),y+size*(.07+.32*t-.20*t*t),
        z+r*math.sin(angle),size*(.25-.08*t),brightness,saturate((1-t)*1.75),true)
end

local function draw_bridge(s,age,heading,pitch,put)
    local size=math.sqrt(math.max(.4,math.min(5,s.size or 1)))
    local arc_size=size*C.bridge_scale
    local seed=(s.seed or 0)+19
    local brightness=C.bridge_brightness
    local lx,ly,lz=s.lx or s.x,s.ly or s.y,s.lz or s.z
    local ldx,ldy,ldz=s.ldx or s.dx,s.ldy or s.dy,s.ldz or s.dz

    if age<C.bridge_flash then
        local sx,sy,ppu0,ppu1,pixels,length=project_chord(lx,ly,lz,ldx,ldy,ldz,heading,pitch)
        local alpha=saturate((C.bridge_flash-age)/C.bridge_fade)
        if length>.001 then
            local dir=math.floor(math.atan2(sy,sx)*C.directions/TAU+.5)%C.directions
            local n,prefix,stretch,base=span(length,arc_size)
            local clip,scale=prefix..dir,stretch*base
            local tick=math.floor(age/C.frame+.00001)
            for i=1,n do
                local u=(i-.5)/n
                if ppu0~=ppu1 then
                    local density=ppu0+(ppu1-ppu0)*u
                    u=u*ppu1/density
                    prefix,stretch,base=fit(pixels/(n*density),arc_size)
                    clip,scale=prefix..dir,stretch*base
                end
                local x,y,z=lx+ldx*u,ly+ldy*u,lz+ldz*u
                local mirror=(seed+i)%2*5
                local pose=(seed+i+tick)%3
                put("arc"..i,"arc",clip,mirror+pose,x,y,z,scale,brightness,alpha,false)
                -- Secondary thinner violet filament dancing opposite the primary arc.
                local alt_mirror=(1-(seed+i)%2)*5
                local alt_pose=(pose+2)%3
                put("sub"..i,"sub",clip,alt_mirror+alt_pose,x,y,z,
                    scale*C.sub_arc_scale,brightness*.92,alpha*.62,true)
            end
        end
    end

    if age<C.bridge_filament_life then
        local mx,my,mz=lx+ldx*.5,ly+ldy*.5,lz+ldz*.5
        fleck(put,"mid_fil","filament",seed+7,age,C.bridge_filament_life,mx,my,mz,arc_size,brightness)
        if age<C.bridge_spark_life then
            fleck(put,"mid_flk","fleck",seed+23,age,C.bridge_spark_life,mx,my,mz,arc_size,brightness)
        end
    end

    -- Frozen dark-violet residual afterimage trailing behind moving projectiles.
    local echo_end=C.echo_start+C.echo_life
    if age>=C.echo_start and age<echo_end then
        local sx,sy,ppu0,ppu1,pixels,length=project_chord(s.x,s.y,s.z,s.dx,s.dy,s.dz,heading,pitch)
        if length>.001 then
            local dir=math.floor(math.atan2(sy,sx)*C.directions/TAU+.5)%C.directions
            local n,prefix,stretch,base=span(length,arc_size)
            local clip,scale=prefix..dir,stretch*base
            local echo=.78*saturate((echo_end-age)/C.echo_fade)*saturate((age-C.echo_start+.01)/.028)
            for i=1,n do
                local u=(i-.5)/n
                if ppu0~=ppu1 then
                    local density=ppu0+(ppu1-ppu0)*u
                    u=u*ppu1/density
                    prefix,stretch,base=fit(pixels/(n*density),arc_size)
                    clip,scale=prefix..dir,stretch*base
                end
                local mirror=(seed+i)%2*5
                put("echo"..i,"echo",clip,mirror+3,s.x+s.dx*u,s.y+s.dy*u,s.z+s.dz*u,scale,1,echo,true)
            end
        end
    end
end

local function draw_hit(s,age,put)
    local size=math.sqrt(math.max(.4,math.min(5,s.size or 1)))
    local seed=(s.seed or 0)+31
    local brightness=C.hit_brightness
    local tx,ty,tz=s.x+s.dx,s.y+s.dy,s.z+s.dz
    if age<C.hit_contact then
        local pose=(seed+math.floor(age/C.frame+.00001))%8
        put("net","shock","shock",pose,s.net_x or tx,s.net_y or ty,s.net_z or tz,
            C.hit_net_scale*size,brightness,saturate((C.hit_contact-age)/C.hit_contact_fade),false)
        if age<C.hit_flare_life then
            put("flare","glow","glow",0,s.net_x or tx,s.net_y or ty,s.net_z or tz,
                C.hit_flare_scale*size,brightness,.84*saturate((C.hit_flare_life-age)/C.hit_flare_fade),false)
        end
    end
    if age<C.hit_sparks_life then
        local t=age/C.hit_sparks_life
        put("sparks","sparks","sparks",seed%12,tx,ty+.14*t*size,tz,
            size*(.58+.72*t),brightness,saturate((1-t)*1.67),true)
    end
    fleck(put,"filament","filament",seed+5,age,C.hit_filament_life,tx,ty,tz,size,brightness)
    fleck(put,"fleck","fleck",seed+19,age,C.hit_fleck_life,tx,ty,tz,size,brightness)
end

local function drop(part)
    if part.fx and part.fx:IsValid() then part.fx:Remove() end
    part.fx=nil
end

local function remove(part)
    if part._trail_record then Budget.remove(part) else drop(part) end
end

local function create(kind)
    if kind=="glow" then return SpawnPrefab("nw_chain_glow") end
    local fx=CreateEntity()
    fx.entity:AddTransform()
    fx.entity:AddAnimState()
    fx.entity:SetCanSleep(false)
    fx:AddTag("FX");fx:AddTag("NOCLICK");fx.persists=false
    local a=fx.AnimState
    a:SetBank(C.bank);a:SetBuild(C.bank)
    a:SetOrientation(ANIM_ORIENTATION.BillBoard)
    a:SetFinalOffset(C.order[kind])
    return fx
end

local function show_glow(fx,scale,alpha)
    -- Reuse Chain's additive glow emitter envelopes via Chain.view/show_glow parity.
    local e=fx.VFXEffect
    e:ClearAllParticles(0)
    if alpha<=0 then return end
    local size_env,colour_env=Chain.glow_envelopes(scale,alpha)
    e:SetScaleEnvelope(0,size_env)
    e:SetColourEnvelope(0,colour_env)
    e:AddParticleUV(0,C.hit_flare_life,0,0,0,0,0,0,0,0)
end

local function make_view(source)
    local v={source=source,parts={},tint=C.tint}
    v.put=function(id,kind,clip,pose,x,y,z,scale,brightness,alpha,optional)
        local p=v.parts[id]
        if not p then
            p={}
            v.parts[id]=p
            local allowed=not v.detached or (v.pending_echo and kind=="echo")
            if not optional or not v.source or (allowed and Budget.can_emit(v.source,C.reserve[kind])) then
                p.fx=create(kind)
                if optional and v.source and p.fx then Budget.track(p,v.now,drop) end
            end
        end
        p.used=true
        if not p.fx then return end
        local fx=p.fx
        fx.Transform:SetPosition(x,y,z)
        local light=Glow.strength_at(p,x,y,z,v.now,v.ambient)
        if kind=="glow" then
            show_glow(fx,scale,brightness*alpha*light)
            return
        end
        local a=fx.AnimState
        if p.clip~=clip then
            a:PlayAnimation(clip)
            a:Pause()
            p.clip=clip;p.pose=nil
        end
        if p.pose~=pose then
            a:SetTime((pose+.1)*C.frame)
            p.pose=pose
        end
        a:SetScale(scale,scale)
        a:SetLightOverride(light)
        local tint=v.tint[kind] or v.tint.bolt
        a:SetMultColour(brightness*tint[1],brightness*tint[2],brightness*tint[3],alpha*light)
        if kind=="echo" then a:SetAddColour(0,0,C.echo_blue*light,0) end
    end
    return v
end

local function clear(v)
    for id,part in pairs(v.parts) do
        remove(part)
        v.parts[id]=nil
    end
end

local function entity_height(ent,fallback)
    if ent._height and ent._height.value then
        local h=ent._height:value()
        if h and h>0 then return h end
    end
    local _,y=ent.Transform:GetWorldPosition()
    return y>0 and y or fallback
end

function M.attach(inst)
    if TheNet:IsDedicated() then return end
    local v=make_view(inst)
    local born,world=GetTime(),TheWorld
    local s={seed=inst.GUID}
    local task
    local function finish()
        if v.closed then return end
        v.closed=true
        if task then task:Cancel() end
        world:RemoveEventCallback("onremove",finish)
        clear(v)
    end
    world:ListenForEvent("onremove",finish)
    local function refresh()
        if v.closed then return end
        local age=GetTime()-born
        if age>=C.max_life then finish();return end
        if not v.detached then
            s.mode=inst._chain_step:value()
            s.size=inst._chain_size:value()
            s.userid=inst._nw_trail_userid:value()
            if not s.captured then
                s.x,s.y,s.z=inst.Transform:GetWorldPosition()
                s.dx,s.dy,s.dz=inst._dx:value(),inst._dy:value(),inst._dz:value()
                s.lx,s.ly,s.lz=s.x,s.y,s.z
                s.ldx,s.ldy,s.ldz=s.dx,s.dy,s.dz
                s.captured=true
            end
            if s.mode==C.bridge_mode and age<C.bridge_flash then
                local src=inst._twin_source and inst._twin_source:value()
                local dst=inst._contact:value()
                if src and src:IsValid() and dst and dst:IsValid() then
                    local ax,_,az=src.Transform:GetWorldPosition()
                    local bx,_,bz=dst.Transform:GetWorldPosition()
                    local dx,dz=bx-ax,bz-az
                    if dx*dx+dz*dz<=C.max_track_distance*C.max_track_distance then
                        local ay=entity_height(src,s.y)
                        local by=entity_height(dst,s.y+s.dy)
                        s.lx,s.ly,s.lz=ax,ay,az
                        s.ldx,s.ldy,s.ldz=dx,by-ay,dz
                    end
                end
            elseif s.mode==C.hit_mode and age<C.hit_contact then
                local target=inst._contact:value()
                if target and target:IsValid() then
                    local x,y,z=target.Transform:GetWorldPosition()
                    s.net_lift=s.net_lift or s.y+s.dy-y
                    s.net_x,s.net_y,s.net_z=x,y+s.net_lift,z
                else
                    s.net_x,s.net_y,s.net_z=nil,nil,nil
                end
            end
        end
        v.now=GetTime()
        v.ambient=Glow.ambient_floor()
        local state=TheWorld and TheWorld.state
        local autumn=state and state.isday and (state.isautumn or state.season=="autumn")
            and not (TheWorld.HasTag and TheWorld:HasTag("cave"))
        v.tint=autumn and C.autumn_tint or C.tint
        local camera=TheCamera
        local heading=math.rad(camera and camera.heading or 0)
        local pitch=math.rad(camera and camera.pitch or C.camera_pitch)
        if s.mode==C.bridge_mode then
            draw_bridge(s,age,heading,pitch,v.put)
        elseif s.mode==C.hit_mode then
            draw_hit(s,age,v.put)
        end
        for id,p in pairs(v.parts) do
            if not p.used then remove(p);v.parts[id]=nil else p.used=nil end
        end
        if v.detached then
            if age>=C.echo_start then v.pending_echo=nil end
            for _,p in pairs(v.parts) do if p.fx then return end end
            finish()
        end
    end
    local function detach()
        if v.closed or v.detached then return end
        if not s.captured or not world:IsValid() then
            finish();return
        end
        v.detached=true
        v.pending_echo=s.mode==C.bridge_mode and not world.ismastersim
        v.source={_nw_owner={userid=s.userid}}
        refresh()
        if not v.closed then task=world:DoPeriodicTask(C.frame,refresh) end
    end
    return {refresh=refresh,detach=detach}
end

return M
