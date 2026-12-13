-- Only the local companions. The replicated field still owns the painted
-- deer and the end-stage entity still owns its turn and dissolve.
local C = require("nw/constants/visuals/deer_decoy_vfx")
local interval = require("nw/constants/field_runtime").decoy.scan_interval
local ending = require("nw/constants/visuals/field_stages").decoy_end_time
local M = {}
local rad, tau = math.pi/180, math.pi*2
local function clamp(t) return math.max(0,math.min(1,t)) end
local function ease(t) return t*(2-t) end

-- The upper and lower crescents are painted as near and far halves. Their
-- centres counterbalance each other around the flank, below the antlers.
local function flank(ink, size, angle, alpha)
    local x,z = .22*size*math.cos(angle), .22*size*math.sin(angle)
    local bob = size*.12*math.sin(angle+.6)
    ink:billboard("near","body_arc_a",2.25*size,x,.99*size+bob,z,.83*alpha,nil,C.front)
    ink:billboard("far","body_arc_b",2.09*size,-x,1.31*size-bob,-z,.69*alpha,nil,C.back)
end

local function draw_inward(ink, r, u, yaw)
    -- As in the gameplay scan, each wave starts at t=0, .5, 1 ... even
    -- when a modifier extends the lifetime. Its rim travels exactly 1 -> 1/4.
    ink:ground("wave","taunt_wave",2*r*(1-.75*u),0,0,.56*(1-u*u),yaw-37*u,C.wave)
    local heading = (TheCamera and TheCamera.heading or 0)*rad
    local pitch = math.sin((TheCamera and TheCamera.pitch or 35)*rad)
    for i,p in ipairs(C.inward) do
        local t = (u-p.delay)/p.life
        if t>=0 and t<1 then
            local wisp = p.tilt
            local a = (yaw+p.az+32*t)*rad
            local d = r*((wisp and .85 or .95)-.67*t)
            -- Project the inward radial direction onto this camera's right
            -- and up axes. The thin end already points up-right in the art.
            local turn = wisp and math.atan2(math.cos(a-heading)*pitch,-math.sin(a-heading))/rad-wisp
            local fade = clamp(.15+t*5)*clamp((1-t)*2.7)
            ink:billboard(i,p.clip,r*p.width*(1-.26*t),d*math.cos(a),
                r*(.04+p.lift*t),d*math.sin(a),fade*(wisp and .65 or .97),
                turn,wisp and C.mist or C.mote)
        end
    end
end

local function finish(s, ink)
    local u, r = s.elapsed/ending, s.radius
    if u<0 or u>=1 then return end
    local yaw = (s.seed*137)%360
    -- No active antler border or repeated taunt on the harmless end root.
    -- At 30 fps: tighten for 4 frames, sweep for 10, hold for 5, fade for 8.
    local open, full, fade_at = 4/27, 14/27, 19/27
    local rise = clamp(u/open)
    local sweep = clamp((u-open)/(full-open))
    local radius = u<open and 1-.88*ease(rise) or .12+.88*ease(sweep)
    local tail = clamp((u-fade_at)/(1-fade_at))
    local alpha = (.62+.38*rise)*(1-tail*tail*(3-2*tail))
    ink:ground("slash","end_burst_ring",2*r*radius,0,0,alpha,yaw-228*u,C.slash)
    if u<.51 then
        ink:billboard("flash","burst_flash",r*(.24+.49*ease(rise)),0,.83*s.size,0,
            (.21+.79*rise)*clamp((.51-u)/.30),-215*u,C.flash)
    end
    if u<.62 then
        flank(ink,s.size,(s.age-s.elapsed)*tau/1.5+u*tau,clamp((.62-u)/.41))
    end
    if u<open then return end
    if u<.87 then
        local t = (u-open)/(.87-open)
        ink:billboard("spray","burst_scatter",r*(.22+1.20*ease(t)),0,(.28+.19*t)*r,0,
            clamp(t*6)*clamp((1-t)*2),-70*t,C.scatter)
    end
    for _,p in ipairs(C.release) do
        if u<p.stop then
            local t = (u-open)/(p.stop-open)
            local a = (yaw+p.az+40*t)*rad
            local d = r*(.09+(p.reach-.09)*ease(t))
            local fade = clamp(t*7)*clamp((1-t)*2.6)
            ink:billboard(p.clip,p.clip,r*p.width,d*math.cos(a),r*(.14+p.lift*t),d*math.sin(a),
                fade,p.turn and p.turn*t,p.turn and C.scatter or C.strand)
        end
    end
end

function M.draw(s, ink)
    if s.phase=="end" then return finish(s,ink) end
    if s.phase~="spawn" and s.phase~="idle" and s.phase~="pulse" then return end
    local t, diameter = s.age, 2*s.radius
    if t<0 or t>=s.duration then return end
    -- Keep every tine registered to the field edge throughout the breath.
    local alpha = .90+.08*math.cos(t*tau/1.2)
    ink:ground("rim","ring_base_a",diameter,0,0,alpha,0,C.rim)
    flank(ink,s.size,t*tau/1.5,clamp(.25+t*5))
    local beat = math.floor(t/interval)
    draw_inward(ink,s.radius,t/interval-beat,(s.seed*137+beat*73)%360)
end

return M
