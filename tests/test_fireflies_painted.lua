FRAMES, DEGREES = 1/30, math.pi/180
local C = require("nw/fireflies_vfx")
local Profile = require("nw/flight_vfx_profile")
local Compiler = require("nw/compiler")
local function yes() return true end
local function no() return false end
local function noop() end
local function near(a,b) return math.abs(a-b)<.000001 end
assert(require("nw/flight_vfx").by_id.fireflies==C and C.reserve_stroke)
assert(C.bank=="nw_fireflies" and C.core=="lantern_glow" and C.join.symbol=="glow_tail_a")
assert(C.head_frames==6 and C.hover_frames==30 and C.directions==128)
assert(C.tail.uv_cols==2 and C.dust.uv_cols==4 and not C.staged and not C.ground)

-- Run the real field scheduler and target filter. Capture only executor output.
local wand = require("nw/generator").starter()
wand.stats.mana_max = 500
wand.cards = {{spell_id=C.id, card_uid="escort"}}
wand.runtime = Compiler.initial(wand.cards, wand.stats, 421)
local field = assert(Compiler.compile(wand)).blocks[1].projectiles[1]
assert(field.kind=="field" and field.radius==3 and field.damage==9)
local owner = {entity={}, IsValid=yes, components={combat={CanTarget=yes, IsAlly=no}}}
local target = {IsValid=yes, HasTag=no, components={health={IsDead=no},combat={}},
    Transform={GetWorldPosition=function() return 2,0,0 end}}
function target:GetDistanceSqToPoint(x,y,z) return (2-x)^2+z*z end
local now, candidates, shots = 0, {}, {}
GetTime = function() return now end
TheSim = {FindEntities=function() return candidates end}
TheSim.GetScreenPos=function(_,x,y,z) return x,y+z end
local Fields = require("nw/expanded_fields")
owner.Transform={GetWorldPosition=function() return 0,0,0 end}
local escort=package.loaded["nw/firefly_escort"]
package.loaded["nw/firefly_escort"]={
    start=function(_,who,duration)
        assert(who==owner and duration==15)
        local function lamp(x)
            return {inst={IsValid=yes, Transform={GetWorldPosition=function() return x,1,0 end}}}
        end
        return {lamp(-1),lamp(1)}
    end,
    dispatch=function(member,who) assert(who==owner and member.inst:IsValid()) end
}
local executor = package.loaded["nw/executor"]
package.loaded["nw/executor"] = {execute=function(plan, who, x,z,dx,dz,h)
    assert(who==owner and x==(#shots==0 and 1 or -1) and z==0 and dx==1 and dz==0 and h==1)
    assert(plan.projectile_count==1)
    shots[#shots+1] = plan.blocks[1].projectiles[1]
    return true
end}
for _, available in ipairs({0,1,2}) do
    local inst = {IsValid=yes,Remove=noop}
    function inst:DoPeriodicTask(dt,fn,start)
        assert(dt==.1 and start==.35)
        self.scan=fn
        return {Cancel=noop}
    end
    function inst:DoTaskInTime(t,fn) assert(t==15);self.expire=fn end
    Fields.actions.fireflies(inst, owner, field, 0, 0)
    shots = {}
    for i=1,2 do
        now, candidates = now+1, i<=available and {target} or {}
        inst.scan(inst)
    end
    assert(#shots==available)
end
package.loaded["nw/executor"] = executor
package.loaded["nw/firefly_escort"] = escort
for _, p in ipairs(shots) do
    assert(p.id=="fireflies" and p.kind=="projectile" and p.speed==16 and p.lifetime==.42 and p.damage==9)
end

local original_random = math.random
math.random = function() error("visuals consumed simulation RNG") end
-- The arc stays on the ellipse where it was left. Dust rises from there,
-- independently of the wing clock and without consuming another particle.
local function marks(part, t, size)
    part.x=part.dx*t
    local ink = {}
    function ink:billboard(slot, clip, width, x,y,z, alpha, angle, style, mirror)
        assert(style.extra and style.reserve==3 and style.order<0 and style.light<=1)
        assert(alpha>=0 and alpha<=1 and width>0)
        self[slot] = {clip=clip, width=width, x=part.x+x, y=part.y+y, z=part.z+z,
            angle=angle, mirror=mirror, alpha=alpha}
    end
    C.hover_detail(part, ink, t, size)
    return ink
end
for _, size in ipairs({.4,1,2.5,7.5}) do
    for _, side in ipairs({-1,1}) do
        local phase = {dx=-side,dz=0,phase=0,y=1.1,z=0}
        local a,b = marks(phase,.11,size), marks(phase,.27,size)
        assert(a.wisp.clip=="orbit_wisp" and a.wisp.mirror==(side==1) and near(a.wisp.angle%360,0))
        for _, key in ipairs({"x","y","z"}) do assert(near(a.wisp[key],b.wisp[key])) end
        assert(a[1].clip=="mote_warm" and a[1].y<b[1].y and a[1].width>b[1].width)
        assert(near(b[1].y-a[1].y, .295*.16/.41*math.sqrt(size)))
        local c = marks(phase,.46,size)
        assert(not c.wisp and not c[1] and c[2].clip=="mote_tiny")
    end
end

local rng, tiles = {}, {}
local function random() return Profile.random(rng, 27) end
assert(C.tail.lifetime>=.24 and C.tail.lifetime<=.32 and C.tail.drag==0)
assert(C.tail.tile_at(0)==0 and C.tail.tile_at(.5)==0 and C.tail.tile_at(.8)==1)
for _, size in ipairs({1,2.5,7.5}) do
    for _, angle in ipairs({0,57,180,286}) do
        local f = {size=size, speed=shots[1].speed, angle=angle, distance=0,
            dx=math.cos(angle*DEGREES), dz=math.sin(angle*DEGREES)}
        local flash = C.launch(f)
        assert(flash.anim=="flutter_glow" and flash.life<=.1 and not flash.ground)
        local sampler, n = {random=random}, 0
        Profile.sample(C.tail,sampler,f,function() error("stationary trail") end)
        f.distance = f.speed*FRAMES
        for j=1,12 do
            Profile.sample(C.tail,sampler,f,function(o,u)
                n = n+1
                assert(u>0 and u<=1 and o.angle==angle and not o.ground)
                assert(near(o.x,-.68*f.dx*size) and near(o.z,-.68*f.dz*size) and near(o.y,-.155*size))
                assert(not o.vx and not o.vy and not o.vz)
            end)
            local dust = C.dust.spawn(f,random)
            assert(dust.vy>0 and dust.life<=C.dust.lifetime and not dust.ground)
            assert(near(dust.vx*f.dx+dust.vz*f.dz,0))
            tiles[dust.tile] = true
        end
        local gap = math.max(C.tail.spacing*size,f.speed/C.tail.rate)
        assert(gap<=16/54*size and math.floor(12*f.distance/gap+.000001)==n)
        local burst = {}
        C.burst(f,random,function(o)
            assert(o.delay+o.life<=C.impact_life and o.vy>0 and not o.ground)
            burst[o.anim] = o.vz*f.dx-o.vx*f.dz
        end)
        assert(burst.mote_warm*burst.mote_tiny<0)
    end
end
assert(tiles[0] and tiles[1] and tiles[2] and tiles[3])
math.random = original_random
