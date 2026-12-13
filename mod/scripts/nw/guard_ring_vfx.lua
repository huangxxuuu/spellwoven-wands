-- The two orbiting members share the field wall clock. A loss carries a
-- second clock and a fixed centre so a moving caster cannot drag the burst.
local Layers = require("nw/painted_layers")
local Stages = require("nw/constants/visuals/field_stages")
local C = require("nw/constants/visuals/guard_ring_vfx")
local M = {}
local rad = math.pi/180
local TAU = 2*math.pi
local function clamp(x) return math.min(1,math.max(0,x)) end
local function smooth(x)
    x=clamp(x)
    return x*x*(3-2*x)
end

function M.init(s)
    s.ink=Layers.new("nw_guard_ring_layers",s.inst)
    for i=1,2 do
        s.members[i]={index=i,kind="guard",visible=false,
            face={order=2,light=.62},glow={order=4}}
    end
end

function M.clear(s)
    s.ink:clear()
    for _,part in ipairs(s.members) do part.visible=false end
end

function M.refresh(s,first)
    local inst=s.inst
    s.at=inst._nw_stage_age:value()
    -- An idle snapshot may have been published long before this join. A
    -- pulse or a fresh end entity does have a meaningful event timestamp.
    if s.count<2 and not s.loss and not (first and s.phase==Stages.phase.idle) then
        local at=inst._nw_guard_first_loss:value()-1
        if at>=0 then
            s.loss={age=at,time=s.changed-math.max(0,s.at-at),
                x=inst._nw_guard_first_x:value(),y=inst._nw_guard_first_y:value(),
                z=inst._nw_guard_first_z:value()}
        end
    end
end

local function pose(rel)
    return "shield_"..(math.floor(rel/TAU*C.angles+.5)%C.angles)
end

local function shield(s,part,angle,heading,age,x,y,z,alpha,pulse)
    local ink,i=s.ink,part.index
    local rel=angle-heading
    local width=part.scale
    local body=ink:billboard("shield"..i,pose(rel),width,x,y,z,alpha,nil,part.face)
    if pulse and pulse>=0 and pulse<Stages.pulse_time then
        local flash=.93*(1-smooth((pulse/Stages.pulse_time-.16)/.84))
        local narrow=.42+.58*math.abs(math.cos(rel))
        part.glow.depth=1/narrow
        ink:billboard("glow"..i,"shield_glow",width*narrow*1.16,x,y,z,alpha*flash,nil,part.glow)
    end
    return body
end

local function shatter(s,part,angle,heading,x,y,z,t)
    local ink,i,size=s.ink,part.index,s.size*C.shatter_scale
    local u=t/Stages.end_time
    local flare=(1.38+1.12*smooth(t/.052))*(1-.45*u)
    local body=ink:billboard("shield"..i,"shatter_burst",size*flare,x,y,z,
        (1-u)^2,nil,C.flash)
    if t<.22 then
        local wave=t<.081 and "parry_wave_1" or "parry_wave_2"
        ink:billboard("wave"..i,wave,size*(1.72+1.18*smooth(t/.22)),x,y,z,
            1-smooth((t-.078)/.142),nil,C.wave,math.sin(angle-heading)<0)
    end
    for j,p in ipairs(C.debris) do
        local f=t/p.life
        if f<1 then
            local a=angle+p.az*rad
            local d=size*p.reach*f
            local lift=size*t*(p.lift-C.gravity*t)
            ink:billboard("wood"..i.."_"..j,"wood_"..j,size*p.width,
                x+d*math.cos(a),y+lift,z+d*math.sin(a),
                clamp(4*(1-f)),p.spin*f,C.wood)
        end
    end
    local pitch=(TheCamera and TheCamera.pitch or 35)*rad
    local cp,sp=math.cos(pitch),math.sin(pitch)
    for j,p in ipairs(C.rays) do
        local f=t/p.life
        if f<1 then
            local a=angle+p.az*rad
            local d=size*f*(2-f)
            local sx=p.reach*math.sin(a-heading)
            local sy=p.rise*cp-p.reach*math.cos(a-heading)*sp
            ink:billboard("spark"..i.."_"..j,"spark_"..j,size*p.width*(1-.5*f),
                x+d*p.reach*math.cos(a),y+d*p.rise,z+d*p.reach*math.sin(a),
                1-smooth(f),math.atan2(sy,sx)/rad-p.angle,C.sparks)
        end
    end
    return body
end

local function member(s,part,now,heading)
    local ink,i=s.ink,part.index
    local age,opacity=now-s.started,1
    local dx,dy,dz=0,0,0
    part.visible=false
    part.ending=nil
    if i>s.count then
        local loss=s.loss
        if not loss then return end
        age,part.ending=loss.age,loss.time
        dx,dy,dz=loss.x-ink.x,loss.y-ink.y,loss.z-ink.z
    elseif s.phase==Stages.phase.shatter then
        age,part.ending=s.at,s.changed
    elseif s.phase==Stages.phase.finish then
        local dt=now-s.changed
        local u=dt/Stages.end_time
        if u>=1 then return end
        age=s.at+dt*(1-.5*u)
        opacity=1-smooth(u)
    elseif s.phase==Stages.phase.spawn then
        opacity=.58+.42*smooth(age/Stages.spawn_time)
    end
    local elapsed=part.ending and math.max(0,now-part.ending)
    -- The two replicated ages are separate floats. Rounding at the exact
    -- cutoff must not allocate a fresh, effectively transparent burst.
    if elapsed and elapsed>=Stages.end_time-.000001 then return end
    local angle=age*C.speed+(i-1)*math.pi
    local x,z=dx+s.radius*math.cos(angle),dz+s.radius*math.sin(angle)
    local y=dy+s.size*(C.height+C.bob*math.sin(age*C.bob_rate+i))
    part.x,part.y,part.z=ink.x+x,ink.y+y,ink.z+z
    part.scale=C.width*s.size
    local body
    if elapsed then
        body=shatter(s,part,angle,heading,x,y,z,elapsed)
    else
        local pulse=s.phase==Stages.phase.pulse and s.loss and now-s.loss.time
        body=shield(s,part,angle,heading,age,x,y,z,opacity,pulse)
    end
    if body then part.fx,part.animation,part.visible=body.fx,body.clip,true end
end

function M.draw(s,x,y,z,now)
    local heading=(TheCamera and TheCamera.heading or 0)*rad
    s.ink:begin(x,y,z,now)
    for _,part in ipairs(s.members) do member(s,part,now,heading) end
    s.ink:finish()
end

return M
