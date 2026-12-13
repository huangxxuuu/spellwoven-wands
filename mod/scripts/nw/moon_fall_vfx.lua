-- Only a published end stage can open the ground or throw out debris.
local C = require("nw/constants/visuals/moon_fall_vfx")
local Stages = require("nw/constants/visuals/field_stages")
local M = {}
local rad = math.pi/180
local ca, sa = math.cos(C.angle*rad), math.sin(C.angle*rad)

local function clamp(t) return math.max(0, math.min(1, t)) end
local function ease(t) return t*(2-t) end
local function distance(t) return C.travel*(1-t)*(1+.28*t) end

local function descent(s, ink, t)
    -- Resolve the camera's actual right/up vectors, not its target heading.
    -- Both vectors are perpendicular to camera depth, so perspective and
    -- camera turns keep the rock on a 55-degree line through the target.
    local heading = (TheCamera and TheCamera.heading or 0)*rad
    local pitch = (TheCamera and TheCamera.pitch or C.pitch)*rad
    local ch, sh, sp, cp = math.cos(heading), math.sin(heading), math.sin(pitch), math.cos(pitch)
    local ax, ay, az = -sh*ca-ch*sp*sa, cp*sa, ch*ca-sh*sp*sa
    local bx, by, bz = -sh*sa+ch*sp*ca, -cp*ca, ch*sa+sh*sp*ca
    local r = s.radius
    local d, w = r*distance(t), r*C.rock_width
    local x, y, z = d*ax, d*ay, d*az
    local lit = math.floor(t*7)%2==1
    -- All four layers use the same pivot. The curved mouth and the two
    -- fissures move with their painted landmarks as the rock shimmers.
    ink:billboard("flame","entry_flame",w*(lit and 1.9 or 1.78),x,y,z,.98,C.flame_turn,C.flame)
    ink:billboard("meteor",lit and "meteor_2" or "meteor_1",w,x,y,z,1,nil,C.meteor)
    local gleam = lit and .72 or .32
    ink:billboard("upper","gleam_upper",w*.27,x,y,z,gleam,nil,C.gleam)
    ink:billboard("lower","gleam_lower",w*.098,x,y,z,gleam,nil,C.gleam)

    -- Start each crumb at the position the meteor occupied at release.
    -- It retains part of the incoming velocity, then slips off to the side.
    for i, p in ipairs(C.wake) do
        local u = (t-p.at)/p.life
        if u>=0 and u<1 then
            local along = r*(distance(p.at)-(.61+.25*p.at)*u)
            local side = r*p.side*(.64+.84*ease(u))
            local angle = p.spin and (s.seed+i*47)%90+p.spin*u or 11.25
            ink:billboard("wake"..i,p.clip,r*p.width,ax*along+bx*side,ay*along+by*side,
                az*along+bz*side,clamp((1-u)*2.2),angle,p.spin and C.crumb or C.ember)
        end
    end
end

local function impact(s, ink)
    local t, r = s.elapsed, s.radius
    if t<0 or t>=Stages.moon_end_time then return end
    local yaw = (s.seed*137)%360
    local settle = ease(clamp(t/.08))
    ink:ground("cracks","ground_cracks",r*(1.02+.72*settle),0,0,
        .94*clamp((Stages.moon_end_time-t)/.22),yaw,C.cracks)
    if t<.235 then
        local spread = ease(clamp(t/.09))
        ink:ground("wave","impact_wave",2*r*(.35+.65*spread),0,0,clamp((.235-t)/.135),yaw,C.wave)
    end
    if t<.108 then
        ink:billboard("flash","impact_flash",r*(.79+.61*ease(clamp(t/.05))),
            0,0,0,clamp((.108-t)/.075),nil,C.flash)
    end

    for i, p in ipairs(C.debris) do
        local u = t/p.life
        if u<1 then
            local a = (p.az+yaw)*rad
            local d = r*(.07+(p.reach-.07)*u)
            -- Same gravity for every shard. Launch speed sets its own
            -- height and landing time. No extra hit or secondary flash.
            local h = r*11.2*t*(p.life-t)
            local alpha = clamp((1-u)*4)*clamp(.35+t*20)
            ink:billboard("debris"..i,p.clip,r*p.width,d*math.cos(a),h,d*math.sin(a),
                alpha,p.az+p.spin*u,C.shard)
        end
    end
    local heading = (TheCamera and TheCamera.heading or 0)*rad
    for i, p in ipairs(C.plumes) do
        local u = t/p.life
        if u<1 then
            local a = (p.az+yaw)*rad
            local d = r*(.10+.52*ease(u))
            local alpha = .81*clamp(u*5)*clamp((1-u)*1.7)
            ink:billboard("dust"..i,p.clip,r*p.width*(.45+.55*ease(u)),d*math.cos(a),0,d*math.sin(a),
                alpha,nil,C.dust,math.sin(a-heading)<0)
        end
    end
end

function M.draw(s, ink)
    if s.phase=="end" then return impact(s,ink) end
    if s.phase~="warning" and s.phase~="fall" then return end
    local t = clamp(s.age/s.duration)
    local diameter = s.radius*2
    ink:ground("countdown","countdown_ring",diameter*(1-.85*t*t),0,0,.48+.52*t*t,-80*t,C.countdown)
    if s.phase=="fall" then
        local fall = math.min(s.duration,Stages.fall_time)
        descent(s,ink,clamp(1-(s.duration-s.age)/fall))
    end
end

return M
