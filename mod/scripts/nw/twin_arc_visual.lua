-- Client-only violet-white Twin Arc renderer reusing nw_chain_arc and nw_chain_glow.
-- Bridge mode (-1) tracks both live endpoints for the life of the network
-- proxy. Each pulse leaves a short, frozen dark-violet afterimage.
-- Hit mode (-2) wraps the struck target in shock net, soft bloom and needle sparks.
local C=require("nw/constants/visuals/twin_arc")
local View=require("nw/arc_view")
local Chord=require("nw/arc_geometry")
local M={BRIDGE=C.bridge_mode,HIT=C.hit_mode}
local TAU=2*math.pi

local function saturate(t) return math.max(0,math.min(1,t)) end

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
    local seed=(s.seed or 0)+19+s.pulse
    local brightness=C.bridge_brightness
    local lx,ly,lz=s.lx,s.ly,s.lz
    local ldx,ldy,ldz=s.ldx,s.ldy,s.ldz
    local sx,sy,ppu0,ppu1,pixels,length=Chord.project(C,lx,ly,lz,ldx,ldy,ldz,heading,pitch)
    if length>.001 then
        local alpha=C.bridge_min_alpha+(1-C.bridge_min_alpha)*saturate((C.bridge_flash-age)/C.bridge_fade)
        local dir=math.floor(math.atan2(sy,sx)*C.directions/TAU+.5)%C.directions
        local n,prefix,stretch,base=Chord.span(C,length,arc_size)
        local clip,scale=prefix..dir,stretch*base
        local tick=math.floor(age/C.frame+.00001)
        for i=1,n do
            local u=(i-.5)/n
            if ppu0~=ppu1 then
                local density=ppu0+(ppu1-ppu0)*u
                u=u*ppu1/density
                prefix,stretch,base=Chord.fit(C,pixels/(n*density),arc_size)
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

    if age<C.bridge_filament_life then
        local mx,my,mz=lx+ldx*.5,ly+ldy*.5,lz+ldz*.5
        fleck(put,"mid_fil","filament",seed+7,age,C.bridge_filament_life,mx,my,mz,arc_size,brightness)
        if age<C.bridge_spark_life then
            fleck(put,"mid_flk","fleck",seed+23,age,C.bridge_spark_life,mx,my,mz,arc_size,brightness)
        end
    end

    -- Frozen dark-violet residual afterimage trailing behind moving projectiles.
    local echo_end=math.min(C.bridge_period,C.echo_start+C.echo_life)
    if age>=C.echo_start and age<echo_end then
        if lx~=s.x or ly~=s.y or lz~=s.z or ldx~=s.dx or ldy~=s.dy or ldz~=s.dz then
            sx,sy,ppu0,ppu1,pixels,length=Chord.project(C,s.x,s.y,s.z,s.dx,s.dy,s.dz,heading,pitch)
        end
        if length>.001 then
            local dir=math.floor(math.atan2(sy,sx)*C.directions/TAU+.5)%C.directions
            local n,prefix,stretch,base=Chord.span(C,length,arc_size)
            local clip,scale=prefix..dir,stretch*base
            local echo=.78*saturate((echo_end-age)/C.echo_fade)*saturate((age-C.echo_start+.01)/.028)
            for i=1,n do
                local u=(i-.5)/n
                if ppu0~=ppu1 then
                    local density=ppu0+(ppu1-ppu0)*u
                    u=u*ppu1/density
                    prefix,stretch,base=Chord.fit(C,pixels/(n*density),arc_size)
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

local function entity_height(ent,y,fallback)
    if ent._height and ent._height.value then
        -- The projectile visual has a local lift. Ballistic shots explicitly
        -- set that lift to zero and move the transform itself through the air.
        return y+ent._height:value()
    end
    return y>0 and y or fallback
end

local function capture_bridge(s,inst,age)
    local src=inst._twin_source:value()
    local dst=inst._contact:value()
    -- Proxies and endpoint references can arrive in separate updates. Never
    -- draw a stale chord while waiting, or permanently close a late replica.
    if not (src and src:IsValid() and dst and dst:IsValid()) then return false end
    local ax,ay,az=src.Transform:GetWorldPosition()
    local bx,by,bz=dst.Transform:GetWorldPosition()
    local dx,dz=bx-ax,bz-az
    if dx*dx+dz*dz>C.max_track_distance*C.max_track_distance then return false end
    local lift=inst._lift:value()
    ay=entity_height(src,ay,lift)
    by=entity_height(dst,by,lift+inst._dy:value())
    s.lx,s.ly,s.lz=ax,ay,az
    s.ldx,s.ldy,s.ldz=dx,by-ay,dz

    s.started=s.started or age
    local elapsed=age-s.started
    local pulse=math.floor(elapsed/C.bridge_period+.00001)
    if pulse~=s.pulse then
        s.pulse=pulse
        s.x,s.y,s.z=ax,ay,az
        s.dx,s.dy,s.dz=dx,by-ay,dz
    end
    s.pulse_age=math.max(0,elapsed-pulse*C.bridge_period)
    return true
end

local function capture(s,inst,age)
    s.mode=inst._chain_step:value()
    s.size=inst._chain_size:value()
    if s.mode==C.bridge_mode then
        if not capture_bridge(s,inst,age) then
            s.started,s.pulse=nil,nil
        end
        return
    end
    s.userid=inst._nw_trail_userid:value()
    if not s.captured then
        s.x,s.y,s.z=inst.Transform:GetWorldPosition()
        s.dx,s.dy,s.dz=inst._dx:value(),inst._dy:value(),inst._dz:value()
        s.captured=true
    end
    if s.mode==C.hit_mode and age<C.hit_contact then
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

local function draw(v,s,age)
    local heading,pitch=View.begin(v,C)
    if s.mode==C.bridge_mode and s.pulse then
        -- A sustained bridge reuses its sprites across pulses. Give accents
        -- skipped under the trail limit another chance when capacity frees up.
        if v.pulse~=s.pulse then
            v.pulse=s.pulse
            for id,part in pairs(v.parts) do
                if not part.fx then v.parts[id]=nil end
            end
        end
        draw_bridge(s,s.pulse_age,heading,pitch,v.put)
    elseif s.mode==C.hit_mode then
        draw_hit(s,age,v.put)
    end
    View.finish_frame(v)
end

local function can_detach(s) return s.mode==C.hit_mode and s.captured end

function M.attach(inst)
    local lifetime=inst._chain_step:value()==C.hit_mode and C.max_life or nil
    return View.attach(inst,C,lifetime,capture,draw,can_detach)
end

return M
