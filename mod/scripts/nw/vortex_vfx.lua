-- The single pull happens on activation. Spawn and pulse share the same
-- absolute clock, including a replica that first sees the pulse.
local C = require("nw/constants/visuals/vortex_vfx")
local M = {}
local rad = math.pi/180
local function clamp(t) return math.max(0,math.min(1,t)) end

local function debris(ink,r,t,heading)
    for _,p in ipairs(C.pieces) do
        if t>=p.at and t<p.stop then
            local u = (t-p.at)/(p.stop-p.at)
            -- Logarithmic spiral. Speed up the turn as it dives into the
            -- eye, keeping log(distance) linear in the unwrapped azimuth.
            local phase = u*(.41+.59*u)
            local angle = (heading+p.az+p.sweep*phase)*rad
            local d = r*p.reach*math.exp(-2.95*phase)
            local h = r*p.lift*4*u*(1-u)
            local alpha = clamp((1-u)*4)*(p.at==0 and 1 or clamp(u*7))
            ink:billboard(p.clip,p.clip,r*p.width*(1-.77*phase),d*math.cos(angle),h,
                d*math.sin(angle),alpha,p.spin*phase,C[p.kind])
        end
    end
end

local function pull(ink,r,t,heading)
    -- The rim measures the full range on the first frame. Its subsequent
    -- contraction records the direction of the instantaneous pull.
    local diameter = 2*r*(1-.45*t*(.66+.34*t))
    local yaw = -heading-180*t-56*t*t
    local pose = C.swirls[1+math.floor(t*3)]
    ink:ground("swirl",pose[1],diameter*(.76-.10*t),0,0,.95,yaw+pose[2],C.body)
    local inner = t>=.5
    ink:ground("rim",inner and "outer_ring_b" or "outer_ring_a",diameter,0,0,
        .98*clamp((1-t)*6),yaw+(inner and 11 or 0),C.rim)

    debris(ink,r,t,heading)
    local fade = clamp((1-t)*3)
    ink:ground("dust","dust_swirl",diameter*.94,0,0,.72*fade,-heading-138*t,C.dust)
    ink:ground("blade","wind_arc_single",diameter*.79*C.blade_width,0,0,.84*fade,yaw-49-37*t,C.blade)
end

local function close(ink,r,t,heading)
    local yaw = -heading-236-139*t
    ink:ground("eye","abyss_eye",r*.726*(1-t)^1.4,0,0,.96*(1-t*t),yaw,C.eye)
    if t>.24 then
        local u = (t-.24)/.76
        ink:ground("mark","collapse_pop",r*(.38-.28*u),0,0,
            clamp(u*2.6)*clamp((1-u)*1.8),yaw-32,C.pop)
    end
end

function M.draw(s,ink)
    if s.phase~="spawn" and s.phase~="pulse" and s.phase~="idle" then return end
    if s.age<0 or s.age>=s.duration then return end
    local t = s.age/s.duration
    local heading = (s.seed*137)%360
    if t<C.pull then
        pull(ink,s.radius,t/C.pull,heading)
    else
        close(ink,s.radius,(t-C.pull)/(1-C.pull),heading)
    end
end

return M
