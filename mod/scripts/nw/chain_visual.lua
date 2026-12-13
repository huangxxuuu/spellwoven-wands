-- The server publishes one immutable chord per hop.
-- Clients draw it without target searches, RNG or damage callbacks.
local C=require("nw/constants/visuals/chain")
local Glow=require("nw/projectile_glow")
local Budget=require("nw/trail_budget")
local Electric=require("nw/electric_visual")
local M={}
local TAU=2*math.pi

-- Zero belongs to other nw_arc_fx users. The hit flag outlives net_entity.
function M.encode(hop,hit,backfire)
    return hop+(backfire and 8 or hit and 4 or 0)
end

local function saturate(t) return math.max(0,math.min(1,t)) end

-- Round to the nearest section. At n>=2 the stretch is always .75..1.25.
-- For a single section choose a second authored span before scaling. At very
-- close range shrink the entire object uniformly so neither tip overshoots.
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

function M.span(length,size)
    local n=math.max(1,math.floor(length/(C.section*size)+.5))
    return n,fit(length/n,size)
end

-- The camera's GetRightVec uses *target* heading during rotation. Use its
-- current heading so both ends of this ruler lie at the same camera depth.
local function screen_point(sim,x,y,z,rx,rz)
    local px,py=sim:GetScreenPos(x,y,z)
    local right,up=sim:GetScreenPos(x+rx,y,z+rz)
    if not (px and py and right and up) then return end
    local dx,dy=right-px,up-py
    local ppu=math.sqrt(dx*dx+dy*dy)/C.ruler
    if ppu>.001 and ppu<math.huge then return px,py,ppu end
end

local function screen_span(s,heading)
    local sim=TheSim
    if not (sim and sim.GetScreenPos) then return end
    local rx,rz=-math.sin(heading)*C.ruler,math.cos(heading)*C.ruler
    local x,y,a=screen_point(sim,s.x,s.y,s.z,rx,rz)
    local tx,ty,b=screen_point(sim,s.x+s.dx,s.y+s.dy,s.z+s.dz,rx,rz)
    if not (a and b) then return end
    -- Native screen Y goes up; our clockwise animation directions go down.
    local dx,dy=tx-x,y-ty
    local pixels=math.sqrt(dx*dx+dy*dy)
    if pixels<.5 then return 0,0,1,1 end
    -- Reject a projection through the camera plane before computing any
    -- allocation count. Offscreen or unavailable samples use the old basis.
    local distance=math.sqrt(s.dx*s.dx+s.dy*s.dy+s.dz*s.dz)
    if pixels<=(a+b)*distance+1 then return dx,dy,a,b end
end

local function fleck(put,id,kind,seed,age,x,y,z,size,brightness)
    local life=kind=="fleck" and C.fleck_life or C.filament_life
    if age>=life then return end
    local t=age/life
    local angle=(seed%29)*TAU/29
    local r=(.12+.72*t*(2-t))*size
    put(id,kind,kind,seed%12,x+r*math.cos(angle),y+size*(.09+.39*t-.25*t*t),
        z+r*math.sin(angle),size*(.27-.09*t),brightness,saturate((1-t)*1.75),true)
end

function M.frame(s,age,heading,pitch,put,sx,sy,ppu0,ppu1)
    if age<0 or age>=C.ground_life then return end
    local hop=s.hop
    local brightness=C.brightness[hop]
    local size=math.sqrt(math.max(1,math.min(5,s.size or 1)))
    local seed=(s.seed or 0)+hop*17
    local tx,ty,tz=s.x+s.dx,s.y+s.dy,s.z+s.dz
    local echo_end=C.echo_start+C.echo_life
    if age<echo_end then
        if not sx then
            sx,sy=Electric.project(s.dx,s.dy,s.dz,heading,pitch)
            ppu0,ppu1=1,1
        end
        local pixels=math.sqrt(sx*sx+sy*sy)
        local length=pixels*2/(ppu0+ppu1)
        if length>.001 then
            local dir=math.floor(math.atan2(sy,sx)*C.directions/TAU+.5)%C.directions
            local n,prefix,stretch,base=M.span(length,size)
            local clip,scale=prefix..dir,stretch*base
            local tick=math.floor(age/C.frame+.00001)
            local echo=.87*saturate((echo_end-age)/C.echo_fade)
                *saturate((age-C.echo_start+.012)/.032)
            for i=1,n do
                local u=(i-.5)/n
                -- Pixel density varies linearly along the projected chord.
                -- Invert perspective to place each billboard at its screen
                -- midpoint, then use that midpoint's own pixels/world unit.
                if ppu0~=ppu1 then
                    local density=ppu0+(ppu1-ppu0)*u
                    u=u*ppu1/density
                    prefix,stretch,base=fit(pixels/(n*density),size)
                    clip,scale=prefix..dir,stretch*base
                end
                local x,y,z=s.x+s.dx*u,s.y+s.dy*u,s.z+s.dz*u
                local mirror=(seed+i)%2*5
                local wet=s.backfire and i==1
                if age<C.flash then
                    local pose=wet and 4 or (tick>=3 and 2 or (seed+i+tick)%3)
                    put("arc"..i,wet and "hook" or "arc",clip,mirror+pose,x,y,z,
                        scale,brightness,saturate((C.flash-age)/.046),false)
                end
                if age>=C.echo_start then
                    put("echo"..i,"echo",clip,mirror+3,x,y,z,scale,1,echo,true)
                end
                if i<n and age<C.filament_life then
                    local v=i/n
                    v=v*ppu1/(ppu0+(ppu1-ppu0)*v)
                    local jx,jy,jz=s.x+s.dx*v,s.y+s.dy*v,s.z+s.dz*v
                    if age<C.flash then
                        put("seam"..i,"seam","glow",0,jx,jy,jz,.19*size,brightness,
                            .63*saturate((C.flash-age)/.055),true)
                    end
                    if s.hit then
                        fleck(put,"branch"..i,"filament",seed+i*5,age,jx,jy,jz,size,brightness)
                    end
                end
            end
        end
    end

    -- Empty landings never leave a scorch, an impact flare or a wrapping net.
    if not s.hit then return end
    if age<C.contact then
        local pose=(seed+math.floor(age/C.frame+.00001))%8
        put("net","shock","shock",pose,s.net_x or tx,s.net_y or ty,s.net_z or tz,
            .84*size,brightness,saturate((C.contact-age)/.068),false)
        if age<C.flare_life then
            put("flare","glow","glow",0,tx,ty,tz,.64*size,brightness,
                .86*saturate((C.flare_life-age)/.114),false)
        end
    end
    put("scorch","scorch","scorch",0,tx,C.ground_offset,tz,.86*size,1,
        .87*saturate((C.ground_life-age)/C.ground_fade),true)
    if age<C.sparks_life then
        local t=age/C.sparks_life
        put("sparks","sparks","sparks",seed%12,tx,ty+.16*t*size,tz,
            size*(.64+.82*t),brightness,saturate((1-t)*1.67),true)
    end
    fleck(put,"filament","filament",seed+3,age,tx,ty,tz,size,brightness)
    fleck(put,"fleck","fleck",seed+18,age,tx,ty,tz,size,brightness)
end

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

local function show_glow(fx,scale,alpha)
    local e=fx.VFXEffect
    e:ClearAllParticles(0)
    if alpha<=0 then return end
    local size,colour=glow_envelopes(scale,alpha)
    e:SetScaleEnvelope(0,size)
    e:SetColourEnvelope(0,colour)
    e:AddParticleUV(0,C.flare_life,0,0,0,0,0,0,0,0)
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
    a:SetOrientation(kind=="scorch" and ANIM_ORIENTATION.OnGround or ANIM_ORIENTATION.BillBoard)
    a:SetFinalOffset(C.order[kind])
    if kind=="seam" then a:SetBloomEffectHandle("shaders/anim.ksh") end
    return fx
end

function M.clear(view)
    for id,part in pairs(view.parts) do
        remove(part)
        view.parts[id]=nil
    end
end

function M.view(source)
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
        a:SetLightOverride(kind=="scorch" and 0 or light)
        if kind=="scorch" then
            a:SetMultColour(brightness,brightness,brightness,alpha*light)
        else
            local tint=v.tint[kind] or v.tint.bolt
            a:SetMultColour(brightness*tint[1],brightness*tint[2],brightness*tint[3],alpha*light)
            if kind=="echo" then a:SetAddColour(0,0,C.echo_blue*light,0) end
        end
    end
    return v
end

function M.draw(v,s,age)
    if TheNet and TheNet:IsDedicated() then return end
    local camera=TheCamera
    local heading=math.rad(camera and camera.heading or 0)
    local pitch=math.rad(camera and camera.pitch or C.camera_pitch)
    v.now=GetTime()
    v.ambient=Glow.ambient_floor()
    local state=TheWorld and TheWorld.state
    local autumn=state and state.isday and (state.isautumn or state.season=="autumn")
        and not (TheWorld.HasTag and TheWorld:HasTag("cave"))
    v.tint=autumn and C.autumn_tint or C.tint
    local sx,sy,ppu0,ppu1
    if age>=0 and age<C.echo_start+C.echo_life then
        sx,sy,ppu0,ppu1=screen_span(s,heading)
    end
    M.frame(s,age,heading,pitch,v.put,sx,sy,ppu0,ppu1)
    for id,p in pairs(v.parts) do
        if not p.used then remove(p);v.parts[id]=nil else p.used=nil end
    end
end

function M.attach(inst)
    if TheNet:IsDedicated() then return end
    local v=M.view(inst)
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
        if age>=C.ground_life then finish();return end
        if not v.detached then
            local code=inst._chain_step:value()
            s.hop=(code-1)%4+1
            s.hit=code>4;s.backfire=code>8
            s.size=inst._chain_size:value()
            s.userid=inst._nw_trail_userid:value()
            s.x,s.y,s.z=inst.Transform:GetWorldPosition()
            s.dx,s.dy,s.dz=inst._dx:value(),inst._dy:value(),inst._dz:value()
            local target=inst._contact:value()
            if s.hit and age<C.contact and target and target:IsValid() then
                local x,y,z=target.Transform:GetWorldPosition()
                s.net_lift=s.net_lift or s.y+s.dy-y
                s.net_x,s.net_y,s.net_z=x,y+s.net_lift,z
            else
                s.net_x,s.net_y,s.net_z=nil,nil,nil
            end
        end
        M.draw(v,s,age)
        if v.detached then
            if age>=C.echo_start then v.pending_echo=nil end
            for _,p in pairs(v.parts) do if p.fx then return end end
            finish()
        end
    end
    local function detach()
        if v.closed or v.detached then return end
        -- The .22 s proxy can already be near expiry when replicated. Once
        -- the hop was shown, finish its local flash and transition to the
        -- residual thread even if removal arrives before the second frame.
        if not s.hop or not world:IsValid() or (world.ismastersim and GetTime()-born<C.contact) then
            finish();return
        end
        v.detached=true
        v.pending_echo=not world.ismastersim
        v.source={_nw_owner={userid=s.userid}}
        refresh()
        if not v.closed then task=world:DoPeriodicTask(C.frame,refresh) end
    end
    return {refresh=refresh,detach=detach}
end

return M
