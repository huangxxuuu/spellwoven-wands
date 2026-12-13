-- One clock for the live braid, another for the last actual discharge.
-- A pulse stays published after the flash. Never infer a hit from age.
local C = require("nw/constants/visuals/shock_ring_vfx")
local ending = require("nw/constants/visuals/field_stages").end_time
local M = {}
local rad = math.pi/180
local function clamp(t) return math.max(0,math.min(1,t)) end

local function discharge(ink,r,t,az)
    for i,p in ipairs(C.branches) do
        local u=t/p.life
        if u<1 then
            local a=(az+p.az)*rad
            -- Keep the root planted on the rim while the fork grows inward.
            local width=r*p.width*(.60+.40*clamp(3*u))
            ink:ground("branch"..i,p.clip,width,r*math.cos(a),r*math.sin(a),
                clamp((1-u)*1.8),p.turn-az-p.az,C.bolt)
        end
    end
    for i,p in ipairs(C.flashes) do
        local u=t/p.life
        if u<1 then
            local a=(az+p.az)*rad
            local clip=(math.floor(t*C.fps)+i)%2==1 and "crackle_1" or "crackle_2"
            ink:billboard("flash"..i,clip,r*p.width,r*math.cos(a),r*(.018+.055*u),
                r*math.sin(a),clamp((1-u)*2),nil,C.crackle,i==2)
        end
    end
    local heading=(TheCamera and TheCamera.heading or 0)*rad
    local pitch=(TheCamera and TheCamera.pitch or 35)*rad
    local cp,sp=math.cos(pitch),math.sin(pitch)
    for _,p in ipairs(C.sparks) do
        local u=t/p.life
        if u<1 then
            local a=(az+p.az)*rad
            local progress=u*(2-u)
            local d=r*(1+p.reach*progress)
            local turn
            if p.tilt then
                local dx=p.reach*math.sin(a-heading)
                local dy=p.lift*cp-p.reach*math.cos(a-heading)*sp
                turn=math.atan2(dy,dx)/rad-p.tilt
            end
            ink:billboard(p.clip,p.clip,r*p.width*(1-.32*u),d*math.cos(a),
                r*(.012+p.lift*progress),d*math.sin(a),clamp((1-u)*1.9),
                turn,p.tilt and C.spark or C.mote)
        end
    end
end

function M.draw(s,ink)
    local r,t=s.radius,s.elapsed
    local az=(s.seed*137)%360
    if s.phase=="end" then
        if t<0 or t>=ending then return end
        ink:ground("scar","etch_ring_cool",2*r,0,0,.96*(1-t/ending),-az,C.cool)
        if t<C.fade_time then
            ink:ground("fade","arc_ring_fade",2*r,0,0,.92*(1-t/C.fade_time),-az,C.fade)
        end
        return
    end
    if s.phase~="spawn" and s.phase~="idle" and s.phase~="pulse" then return end
    if s.age<0 or s.age>=s.duration then return end
    ink:ground("scar","etch_ring_a",2*r,0,0,.97,-az,C.etch)
    local pulse=s.phase=="pulse" and t>=0 and t<C.spray_time
    local flash=pulse and clamp((C.flash_time-t)*C.fps) or 0
    if flash<1 then
        local clip=C.arcs[math.floor(s.age*C.fps)%#C.arcs+1]
        ink:ground("arc",clip,2*r,0,0,.95*(1-flash),-az,C.arc)
    end
    if pulse then
        -- A second strike lights a different set of forks. The event time
        -- stays fixed through the flash.
        local direction=az+146*(s.age-t)/s.duration
        if flash>0 then
            ink:ground("pulse","pulse_ring",2*r,0,0,flash,-direction,C.pulse)
        end
        discharge(ink,r,t,direction)
    end
end

return M
