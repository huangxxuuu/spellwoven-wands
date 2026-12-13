FRAMES, DEGREES = 1/30, math.pi/180
local C = require("nw/bee_swarm_vfx")
local Profile = require("nw/flight_vfx_profile")
local Compiler = require("nw/compiler")
local function yes() return true end
local function no() return false end
local function noop() end
local function near(a,b) return math.abs(a-b)<.000001 end

assert(require("nw/flight_vfx").by_id.bee_swarm==C and C.reserve_stroke)
assert(C.head_frames==3 and C.hover_frames==2 and not C.ground and not C.core)
assert(C.tail.uv_cols==2 and C.dust.uv_cols==4 and C.tail.drag==0)
local simulation_random = math.random
math.random = function() error("bee visuals consumed simulation RNG") end

-- The 32 poses of the wing arc are mirrored in screen space. Check the
-- resulting heading against the full upright body, including both verticals.
local function draw(part, age, size)
    local result, ink = {}, {}
    function ink:billboard(slot, clip, w, x, y, z, alpha, angle, style, mirror)
        assert(style.extra and style.reserve>=3 and style.order<0 and style.light<=1)
        assert(alpha>=0 and alpha<=1 and w>0)
        if slot=="wings" then
            assert(clip=="wing_blur")
            assert(x==0 and y==0 and z==0 and mirror==(part.direction>32 and part.direction<96))
            local pose = math.floor(-angle*32/360+.5)%32
            local projected = mirror and 64-4*pose or 4*pose
            assert(math.abs((projected-part.direction+64)%128-64)<=2)
        else
            assert(slot=="pollen" and clip=="pollen_large")
            assert(w<.07*size and y<0 and y>-part.y)
            local dx, dz = math.cos(part.heading), math.sin(part.heading)
            assert(near(x*dz-z*dx,0) and x*dx+z*dz<-.23*size)
        end
        result[slot] = {w,x,y,z,alpha,angle,mirror}
    end
    C.hover_detail(part, ink, age, size)
    return result
end

local seen = {}
for tick=0,127 do
    local pollen = 0
    for i=1,3 do
        local part = {index=i, y=.85, direction=tick, heading=tick*math.pi/64,
            orbit_phase=(i-1)*2*math.pi/3, playback=.9+.05*i, phase=(i-1)*2*FRAMES/3}
        local t = tick*FRAMES
        local a = draw(part,t,1)
        local b = draw(part,t,5)
        assert(near(a.wings[1]*5,b.wings[1]) and near(a.wings[5],b.wings[5]))
        assert(draw(part,t+.5*FRAMES/part.playback,.4).wings[1]<.4)
        local rewind = draw(part,t,1)
        for slot, values in pairs(a) do
            for key, value in pairs(values) do assert(value==rewind[slot][key]) end
        end
        if a.pollen then
            assert(near(a.pollen[1]*5,b.pollen[1]))
            seen[i] = (seen[i] or 0)+1
            pollen = pollen+1
        end
    end
    assert(pollen<=1, "sparse pollen must not pulse in unison")
end
for i=1,3 do assert(seen[i]>12 and seen[i]<27) end
local part = {direction=0, y=.9, heading=0, orbit_phase=0, playback=1, phase=0}
local up, down = draw(part,FRAMES*.5,1), draw(part,FRAMES*1.5,1)
assert(down.wings[5]>2*up.wings[5] and down.wings[1]>up.wings[1])

local rng, tiles = {}, {}
local function random() return Profile.random(rng, 113) end
for _, angle in ipairs({0, 45, 90, 180, 276}) do
    for _, size in ipairs({1, 2.5, 5}) do
        local f = {angle=-angle, dx=math.cos(angle*DEGREES), dz=math.sin(angle*DEGREES),
            size=size, speed=16, distance=0, height=.85}
        local swoop = C.launch(f)
        assert(not swoop.ground and swoop.anim=="launch_swoop" and swoop.angle==-angle and swoop.life<.1)
        local state, n = {random=random}, 0
        Profile.sample(C.tail,state,f,function() error("stationary trail") end)
        f.distance = f.speed*FRAMES
        for tick=1,12 do
            Profile.sample(C.tail,state,f,function(o,u)
                assert(u>0 and u<=1 and not o.ground and o.angle==-angle)
                assert(near(o.x*f.dz-o.z*f.dx,0) and near(o.x*f.dx+o.z*f.dz,-.49*size))
                assert(not o.vx and not o.vz and not o.spin)
                n = n+1
            end)
            local grain = C.dust.spawn(f, random)
            assert(grain.life<=C.dust.lifetime and f.height+grain.y>0 and not grain.ground)
            assert(near(grain.x*f.dx+grain.z*f.dz,-.34*size))
            assert((grain.x*f.dz-grain.z*f.dx)*(grain.vx*f.dz-grain.vz*f.dx)>0)
            assert((grain.tile<2)==(grain.vy<0))
            tiles[grain.tile] = true
        end
        local gap = math.max(C.tail.spacing*size,f.speed/C.tail.rate)
        assert(n==math.floor(12*f.distance/gap+.000001) and gap<C.tail.curve[1][2]*size)
        local side = {}
        C.burst(f,random,function(o)
            assert(o.delay+o.life<=C.impact_life and not o.ground and o.finish_scale<1)
            side[o.anim] = o.vz*f.dx-o.vx*f.dz
        end)
        assert(side.pollen_large*side.pollen_small<0)
    end
end
assert(tiles[0] and tiles[1] and tiles[2] and tiles[3])
for i, tile in ipairs({0,0,1,1}) do assert(C.tail.tile_at((i-1)*FRAMES/C.tail.lifetime)==tile) end
math.random = simulation_random

-- Execute the real field schedule and feed the resulting child spell into
-- swept collision. A missed search and an expired shot must stay silent.
local wand = require("nw/generator").starter()
wand.stats.mana_max = 500
wand.cards = {{spell_id=C.id, card_uid="bees"}}
wand.runtime = Compiler.initial(wand.cards, wand.stats, 77)
local field = assert(Compiler.compile(wand)).blocks[1].projectiles[1]
assert(field.radius==4 and field.damage==10)
local function actor(x)
    local h = {currenthealth=100,IsDead=no}
    return {GUID=100+x, IsValid=yes, IsInLimbo=no, HasTag=no, GetPhysicsRadius=function() return .5 end,
        GetDistanceSqToPoint=function(_,u) return (x-u)^2 end,
        Transform={GetWorldPosition=function() return x,0,0 end},
        components={health=h,combat={CanTarget=yes,IsAlly=no,
            GetAttacked=function(_,_,amount) h.currenthealth=h.currenthealth-amount end}}}
end
local owner, victim, outside = actor(0), actor(2), actor(5)
local targets, shots, contacts, now = {}, {}, {}, 0
GetTime = function() return now end
TheWorld = {Map={IsPassableAtPoint=yes}}
TheSim = {FindEntities=function() return targets end}
package.loaded["nw/executor"] = {execute=function(plan, caster, x, z, dx, dz, height)
    assert(caster==owner and x==0 and z==0 and dx==1 and dz==0 and height==.85)
    local p = plan.blocks[1].projectiles[1]
    assert(plan.projectile_count==1 and p.id==C.id and p.speed==16 and p.lifetime==.42 and p.damage==10)
    shots[#shots+1] = p
end}
SpawnPrefab = function(name)
    assert(name=="nw_elemental_hit_fx", "unexpected item or effect: "..name)
    local fx = {}
    fx.Transform = {SetPosition=function(_,x,y,z) fx.x,fx.z=x,z end}
    function fx:SetImpact(id, height, size, heading, detail)
        assert(id==C.id and height==.85 and size==1 and heading==0 and detail==0)
        contacts[#contacts+1] = self
    end
    return fx
end
local function run(candidates)
    local anchor = {Transform=owner.Transform, IsValid=yes}
    function anchor:DoTaskInTime(delay, fn) assert(delay==10); self.expire=fn end
    function anchor:DoPeriodicTask(period,fn,start)
        assert(near(period,FRAMES) and near(start,.35))
        self.scan=fn
        return {Cancel=function() self.cancelled=true end}
    end
    function anchor:Remove() self.removed=true end
    targets = candidates
    require("nw/expanded_fields").actions.bee_swarm(anchor,owner,field,0,0)
    local start=now
    for _,delay in ipairs({.35,.9,1.45}) do
        now=start+delay
        anchor.scan()
    end
    if not anchor.cancelled then now=start+10;anchor.expire(anchor) end
    assert(anchor.removed)
end
run({outside})
assert(#shots==0)
run({victim})
assert(#shots==3)
local function dive(p, time)
    local inst = {IsValid=yes,Physics={SetMotorVel=noop},
        Transform={GetWorldPosition=function() return 3,0,0 end, SetRotation=noop}}
    function inst:Remove() self.IsValid=no end
    inst._shot = {owner=owner,p=p,speed=p.speed,damage=p.damage,remaining=p.lifetime,
        x=0,z=0,dx=1,dz=0,age=0,time=0,travelled=0,hit={},height=.85,group={}}
    require("nw/projectiles").step(inst,time,{})
    assert(not inst:IsValid())
end
targets = {}
dive(shots[1],.42)
assert(#contacts==0)
targets = {victim}
for i, p in ipairs(shots) do
    dive(p,.2)
    assert(#contacts==i and near(contacts[i].x,2-.5-require("nw/projectile_size").radius(p)))
    assert(victim.components.health.currenthealth==100-10*i)
end
