local profile = require("nw/flight_vfx_profile")
local gust = require("nw/gust_vfx")

local function near(a, b) return math.abs(a-b) < 1e-6 end
assert(gust.id == "gust" and not gust.staged and gust.head_frames == 8)
assert(not gust.ground and not gust.core and not gust.burst,
    "gust must not cast a continuous shadow or shed impact sparks")
assert(gust.impact_scale({detail=0}) == gust.detail_scale and gust.impact_scale({detail=1}) > 0
    and gust.impact_scale({detail=1}) < gust.detail_scale, "an egg gets a smaller push fan")
assert(gust.dust.lifetime > gust.tail.lifetime)
for _, layer in ipairs({gust.tail, gust.dust}) do
    assert(layer.uv_cols == 2 and layer.shader == "shaders/vfx_particle.ksh")
    assert(layer.colour[#layer.colour][2][4] == 0)
end
local sizes = gust.tail.scale
assert(sizes[1][2][1] < sizes[#sizes][2][1] and sizes[1][2][2] > sizes[#sizes][2][2],
    "the wind must stretch lengthwise while thinning")

local seed = {}
local function random() return profile.random(seed, 97) end
local seen, ground_layer = {}
local function check_sweep(f, e)
    assert((e.vy or 0) == 0 and (e.gravity or 0) == 0, "horizontal sweep only")
    assert(e.x*f.dx + e.z*f.dz < 0, "flight pieces belong behind the quill")
    local along = e.vx*f.dx + e.vz*f.dz
    assert(along > 0 and along < f.speed, "debris must follow the birth tangent and lag the head")
end

-- Visible ink covers 210 / 333 of the blade's length, but only 40 / 128
-- of a broad wind tile. Compare the visible fan, not two transparent quads.
local curve = gust.tail.curve
local blade_height = gust.head_length*210/333
local function thickness(knot) return knot[2]*knot[4]*40/128 end
local root = thickness(curve[1])
assert(root >= .80*blade_height and root <= blade_height)
for i = 2, #curve do
    assert(thickness(curve[i]) < thickness(curve[i-1]))
    assert(curve[i][3] < curve[i-1][3])
end
assert(thickness(curve[#curve]) < root*.3 and gust.tail.lifetime <= .12)

-- Each simulated shot carries its own brush sequence across ticks. A run of
-- unlucky RNG draws must not leave the tip connected by a single hairline.
for _, size in ipairs({1, 2.5, 5}) do
    local f = {dx=1, dz=0, angle=0, size=size, speed=24, distance=.8, stage=1}
    local track = {random=function() return .1 end}
    local last_wide, edge, fine_count = nil, 0, 0
    local wide_side
    for step = 1, 18 do
        profile.sample(gust.tail, track, f, function(e, u)
            local at = (step-1+u)*f.distance
            seen["tail"..e.tile] = true
            assert(-e.x < .5*gust.head_length*size, "the stroke must begin inside the sheath")
            if e.tile == 0 then
                if wide_side then
                    assert(wide_side*e.z < 0, "wide strokes must frame both sides of the quill")
                    wide_side = nil
                else
                    wide_side = e.z
                end
                assert(not last_wide or at-last_wide <= .5*size+1e-6,
                    "a gap opened between broad strokes")
                last_wide = at
            else
                assert(last_wide and (edge == 0 or edge*e.z < 0), "fine strokes must alternate sides")
                edge, fine_count = e.z, fine_count+1
            end
        end)
        if step*f.distance>=gust.tail.spacing*size then
            assert(last_wide and step*f.distance-last_wide <= .5*size+1e-6)
        end
    end
    assert(fine_count >= 2)
end

-- Cover world yaw versus screen angle, sharp reversals, and a giant projectile.
for i = 1, 32 do
    local heading = i * math.pi * .75
    local f = {dx=math.cos(heading), dz=math.sin(heading), angle=17-i*9,
        size=i%2 == 0 and 5 or 1, speed=i%3 == 0 and 95 or 24, stage=1}
    for _, key in ipairs({"tail", "dust"}) do
        local layer = gust[key]
        local e = layer.spawn(f, random)
        check_sweep(f, e)
        assert(e.life > 0 and e.life <= layer.lifetime)
        assert(e.tile == 0 or e.tile == 1)
        seen[key..e.tile] = true
        if key == "tail" then assert(e.angle == f.angle) end
    end
    for _, layer in ipairs(gust.details) do
        local e = layer.spawn(f, random)
        seen[e.anim] = true
        assert(layer.ground == e.ground, "layer metadata must match the rendered ground layer")
        if e.ground then
            ground_layer = layer
            assert(e.anim == "skim" and e.life <= .13 and e.life < 2/layer.rate)
            local yaw = math.rad(-e.angle)
            assert(near(math.cos(yaw), f.dx) and near(math.sin(yaw), f.dz))
            assert(not e.vx and not e.vz, "the mark must stay on the sampled patch of ground")
        else
            check_sweep(f, e)
            if e.anim == "down" then assert(e.life > gust.tail.lifetime) end
        end
    end
end
for _, key in ipairs({"tail0", "tail1", "dust0", "dust1", "down", "curl", "skim"}) do
    assert(seen[key], "unused gust piece "..key)
end

-- A full base flight leaves separated marks, including across a fractional tick.
local track, marks = {random=random}, {}
local f = {dx=1, dz=0, angle=0, size=1, speed=24, stage=1}
local function segment(x, length)
    f.distance = length
    profile.sample(ground_layer, track, f, function(e, u)
        assert(e.anim == "skim")
        marks[#marks+1] = x + length*u
    end)
end
for i = 0, 9 do segment(i*.8, .8);segment((i+1)*.8, 0) end
segment(8, .4)
-- At speed 24 the 12/s emission cap places one mark every two world units.
assert(#marks == 4)
for i, x in ipairs(marks) do assert(near(x, i*2)) end
