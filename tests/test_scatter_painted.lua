local C = require("nw/scatter_vfx")
local Profile = require("nw/flight_vfx_profile")
local card = require("nw/constants/projectiles").cards.scatter
local function near(a, b) return math.abs(a-b) < 1e-6 end

assert(C.id == "scatter" and C.directions == 128 and C.core == "tip_glint")
assert(not C.ground and not C.staged and C.head_frames == 9)
assert(C.tail.uv_cols == 4 and C.dust.uv_cols == 4)
assert(card.count == 3 and card.speed == 19 and card.lifetime == .54 and card.damage == 12)
assert(card.angles[1] == -14 and card.angles[2] == 0 and card.angles[3] == 14)

-- A projectile, visual and emitter may consume three GUIDs for every shot.
-- A stateless sample between launches must not advance the live rotation.
local pool = {}
for volley = 1, 3 do
    local seen = {}
    for lane = 1, 3 do
        local guid = 100 + 9*volley + 3*lane
        local n = C.head_phase(guid, pool)
        assert(C.head_phase(100) == 3)
        assert(n >= 0 and n < C.head_frames and n%3 == 0 and not seen[n])
        seen[n] = true
    end
end

local state, tiles = {}, {}
local function random() return Profile.random(state, 732) end
local simulation_random = math.random
math.random = function() error("scatter visuals consumed simulation RNG") end
local dash, wisp = unpack(C.extra)
local broad = 0
for _, size in ipairs({1, 5, 7.5}) do
    for i = 0, 127 do
        local theta = 2*math.pi*i/128
        local f = {size=size, height=.26, speed=card.speed, angle=-360*i/128,
            dx=math.cos(theta), dz=math.sin(theta)}
        local flash = C.launch(f)
        assert(not flash.ground and flash.anim == "muzzle_flash" and flash.angle == f.angle)
        assert(flash.life > 1/30 and flash.life <= .06 and 1-(1-flash.alpha)^3 < .72)
        local line, dot, mark = C.tail.spawn(f, random), C.dust.spawn(f, random), dash.spawn(f, random)
        if line.tile == 0 then broad = broad + 1 end
        assert(not line.ground and not dot.ground and not mark.ground and not dash.ground)
        assert(line.angle == f.angle and mark.angle == f.angle)
        local back = -(line.x*f.dx + line.z*f.dz)/size
        assert(C.join.symbol == "tail_root" and near(line.x*f.dz, line.z*f.dx))
        assert(near(back,.27) and back<C.head_length/2)
        assert(not line.vx and not line.vz and not line.spin and line.life <= C.tail.max_lifetime)
        local length = line.life*card.speed/C.head_length
        assert(length >= 2.1 and length <= 2.5)
        assert(near(mark.x*f.dx + mark.z*f.dz, -.24*size) and mark.tile<4)
        assert(near(mark.x*f.dz, mark.z*f.dx) and mark.life<line.life)
        local edge=wisp.spawn(f,random)
        assert(near(edge.x*f.dx+edge.z*f.dz,-.34*size) and edge.angle~=f.angle)
        assert(near(edge.vx*f.dx+edge.vz*f.dz,.03*card.speed))
        assert(dot.life >= .09 and dot.life <= C.dust.lifetime and dot.y + f.height > 0)
        local along = dot.vx*f.dx + dot.vz*f.dz
        assert(along > 0 and along < .14*card.speed and math.abs(dot.vz*f.dx-dot.vx*f.dz) < .8)
        tiles["line"..line.tile], tiles["dot"..dot.tile] = true, true
    end
end
for i=0,3 do assert(tiles["line"..i] and tiles["dot"..i]) end
assert(broad>.3*3*128 and broad<.55*3*128)
local unit = require("nw/constants/visuals/fx_layout").pixels_per_unit/128
local scales = C.tail.scale
local root = scales[1][2][2]
local width = scales[1][2][1]/unit
assert(near(width,.42) and width >= 2*card.speed/C.tail.rate)
assert(scales[2][2][2] >= .75*root and C.tail.colour[2][2][4]>.9)
assert(scales[3][1] <= .5 and scales[3][2][2] < .63*root)
for i=2,#scales do
    assert(scales[i][2][2] < scales[i-1][2][2])
    if scales[i][1] >= .70 then assert(scales[i][2][2] < .40*root) end
end

for _, speed in ipairs({0, card.speed, 95}) do
    local f = {dx=1, dz=0, speed=speed, distance=speed/30, size=1, angle=0}
    local source, count, last = {random=random}, 0, nil
    for n = 1, 30 do
        Profile.sample(C.tail, source, f, function(line, u)
            local x = (n-1+u)*f.distance + line.x
            if last then assert(near(x-last, math.max(C.tail.spacing, speed/C.tail.rate))) end
            last, count = x, count+1
        end)
    end
    assert((count == 0) == (speed == 0) and count <= C.tail.rate)
    assert(math.ceil(count*C.tail.max_lifetime)<=C.tail.particles)
end

local sides = {}
assert(C.impact_life >= .12 and C.impact_life <= .15)
C.burst({size=1, dx=0, dz=1, angle=90}, random, function(e)
    assert(not e.ground and e.delay + e.life <= C.impact_life)
    assert(e.vz > 0 and math.sqrt(e.vx^2+e.vz^2)*e.life < C.head_length)
    sides[e.anim] = e.vx
end)
assert(sides.grit_a*sides.fleck_a < 0)
math.random = simulation_random
print("Scatter: staggered volleys, two-wedge strokes, broken ends, gravel and short contacts")
