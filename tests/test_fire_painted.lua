-- Inspect each fire layer with the game's distance sampler and cosmetic RNG.
local Fire = require("nw/fire_vfx")
local Profile = require("nw/flight_vfx_profile")
local speed = require("nw/constants/projectiles").cards.fire.speed

local function stream()
    local state = {}
    return function() return Profile.random(state, 1469) end
end

local function near(a, b) return math.abs(a-b) < .00001 end

assert(Fire.core == "core_glow" and Fire.head_frames == 6 and not Fire.ground)
assert(Fire.tail.uv_cols == 2 and Fire.dust.uv_cols == 4)
assert(Fire.dust.drag > Fire.tail.drag and (1-Fire.dust.drag)^9 < .3)
local width = math.huge
for _, key in ipairs(Fire.tail.scale) do
    assert(key[2][1] < width)
    width = key[2][1]
end
-- The smallest red cinder occupies 21 of its tile's 128 pixels. Keep it
-- at least two pixels across through midlife in the 60 px/unit game view.
local cinder = Fire.dust.curve[3]
assert(cinder[1] >= .6 and cinder[2]*21/128*60 >= 2 and cinder[3] >= .9)

local smoke, wisp = unpack(Fire.extra)
local k = Fire.head_scale
local function sample(layer, ticks)
    local state, out = {random=stream()}, {}
    local f = {dx=1, dz=0, angle=0, distance=speed*ticks/30, speed=speed, size=1, height=1}
    for i=1,30/ticks do
        Profile.sample(layer, state, f, function(e, u)
            out[#out+1] = {x=(i-1+u)*f.distance+e.x, life=e.life, variant=e.anim or e.tile}
        end)
    end
    return out
end

-- Replaying an identical one-second path in larger chunks must preserve
-- the fire/soot seam, individual UV choices and staggered extinction.
for _, layer in ipairs({Fire.tail, Fire.dust, smoke, wisp}) do
    local a, b = sample(layer, 1), sample(layer, 5)
    assert(#a > 0 and #a == #b)
    for i, e in ipairs(a) do
        assert(near(e.x,b[i].x) and e.variant == b[i].variant and e.life == b[i].life)
    end
end

local r, seen = stream(), {}
assert(smoke.colour[3][2][4] > wisp.colour[2][2][4])
for _, size in ipairs({1, 2.5, 7.5}) do
    for i=1,128 do
        local angle = i*math.pi/64
        local f = {size=size, height=.3, dx=math.cos(angle), dz=math.sin(angle),
            angle=-i*360/128, speed=speed}
        local puff, spark, soot, haze = Fire.tail.spawn(f,r), Fire.dust.spawn(f,r), smoke.spawn(f,r), wisp.spawn(f,r)
        for _, e in ipairs({puff,spark,soot,haze}) do
            assert(e.vy > 0 and not e.ground and f.height + e.y > 0)
            assert(e.x*f.dx + e.z*f.dz < 0)
        end
        assert(.16*k <= puff.life and puff.life <= Fire.tail.lifetime)
        -- One spacing later, overlap the shortest rear silhouette (189
        -- source pixels) even if only the central half of the puff reads.
        local back = -(puff.x*f.dx+puff.z*f.dz)/size
        assert(back+Fire.tail.spacing < 189*Fire.head_length/345 + Fire.tail.curve[2][2]/4)
        assert(.24*k <= spark.life and spark.life <= Fire.dust.lifetime)
        if size == 1 then assert(math.abs(spark.y) >= .10*k) end
        for j, layer in ipairs(Fire.extra) do
            local e = j==1 and soot or haze
            assert(layer.texture=="fx/smoke.tex" and layer.uv_cols==4)
            assert(e.life>puff.life and e.life<=layer.lifetime)
            assert(layer.curve[1][3]==0 and layer.curve[#layer.curve][3]==0)
            assert(layer.curve[1][2]<layer.curve[#layer.curve][2])
            assert(math.abs(e.vx*f.dx+e.vz*f.dz)<=.26*math.sqrt(size))
            seen["smoke"..j..e.tile] = true
        end
        seen["puff"..puff.tile], seen["spark"..spark.tile] = true, true
        if spark.life > .37*k then seen.late = true end
    end
end
assert(seen.puff0 and seen.puff1)
for i=0,3 do assert(seen["smoke1"..i] and seen["smoke2"..i]) end
assert(seen.spark0 and seen.spark1 and seen.spark2 and seen.spark3 and seen.late)

local count, last = 0, 0
Fire.burst({size=1, dx=0, dz=-1, angle=-90}, r, function(e)
    count = count+1
    last = math.max(last,e.life+e.delay)
    assert(not e.ground and (e.anim=="ember_a" or e.anim=="ember_b" or e.anim=="cinder"))
    assert(e.vy>0 and near(e.vy*e.life-.5*e.gravity*e.life^2,0))
    assert(math.sqrt(e.vx^2+e.vz^2)*e.life < Fire.head_length)
    assert(e.finish_scale < 1)
end)
assert(count>1 and count<=6 and last>.35 and last<.45)
print("Fire: detached heat, coal drag, delayed smoke and compact cooling sparks")
