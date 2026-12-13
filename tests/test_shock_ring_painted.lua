-- Exercise the same stage clocks at continuous and discontinuous sample times.
local Art=require("nw/shock_ring_vfx")
local card=require("nw/definitions").spells.shock_ring
local timer=require("nw/constants/field_runtime").electricity
local tail=require("nw/field_stages").duration("shock_ring","end")
assert(card.radius==2 and card.damage==10 and timer.ring_count==2 and timer.ring_advance==.15)
assert(timer.ring_lifetime==2 and tail==.3)
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." ~= "..tostring(b)) end
local function distance(p) return math.sqrt(p.x*p.x+p.z*p.z) end
math.random=function() error("discharge must never consume the simulation RNG") end

local ink={}
local function record(slot,clip,w,x,y,z,alpha,angle,style,ground)
    assert(not ink.parts[slot] and w>0 and alpha>0 and alpha<=1)
    assert(style.light>=0 and style.light<=1)
    if ink.low and style.extra then return end
    ink.parts[slot]={clip=clip,w=w,x=x,y=y,z=z,alpha=alpha,angle=angle,style=style,ground=ground}
end
function ink:billboard(slot,clip,w,x,y,z,alpha,angle,style)
    record(slot,clip,w,x,y,z,alpha,angle,style,false)
end
function ink:ground(slot,clip,w,x,z,alpha,angle,style)
    record(slot,clip,w,x,0,z,alpha,angle,style,true)
end
local s={duration=2,seed=417,size=1,radius=card.radius}
local function pose(age,phase,elapsed)
    s.age,s.phase,s.elapsed=age,phase or "spawn",elapsed or age
    ink.parts={}
    Art.draw(s,ink)
    return ink.parts
end
local function rim(p)
    assert(p.ground and not p.style.extra)
    near(p.w,2*s.radius)
    near(distance(p),0)
end

-- Activation, no double application of size, and the three-pose 15 Hz loop.
for _,size in ipairs({.1,.4,1,2.5,5}) do
    s.size,s.radius=size,card.radius*size
    for i=0,9 do
        local frame=pose(i/30)
        rim(frame.scar)
        rim(frame.arc)
        assert(frame.arc.clip=="arc_ring_"..(math.floor(i/2)%3+1))
        assert(frame.scar.clip=="etch_ring_a" and frame.scar.style.order<frame.arc.style.order)
        assert(not frame.pulse and not frame.spark_1)
    end
    rim(pose(.85,"pulse",0).pulse)
    rim(pose(2,"end",0).scar)
end

-- A stale pulse event must settle back into the ordinary live animation.
-- Conversely, even at the expected strike time a missing event stays quiet.
s.size,s.radius=1,2.3
for _,duration in ipairs({.38,2,4.5}) do
    s.duration=duration
    local previous
    for i=1,timer.ring_count do
        local at=(i-timer.ring_advance)*duration/timer.ring_lifetime
        assert(not pose(at).pulse and not pose(at,"idle",0).pulse)
        local flash=pose(at,"pulse",0)
        rim(flash.pulse)
        assert(flash.pulse.clip=="pulse_ring" and not flash.arc and flash.pulse.alpha==1)
        if previous then assert(previous~=flash.pulse.angle) end
        previous=flash.pulse.angle
        for j=1,3 do
            local branch,filament=flash["branch"..j],flash["flash"..j]
            near(distance(branch),s.radius)
            near(distance(filament),s.radius)
            assert(branch.ground and branch.style.extra)
            assert(not filament.ground and filament.style.extra)
        end
        if i==1 then
            local quiet=pose(at+.16,"pulse",.16)
            rim(quiet.arc)
            assert(not quiet.pulse and not quiet.branch1 and not quiet.flash1 and not quiet.spark_1)
        end
    end
    assert(not next(pose(duration,"pulse",.03)) and not next(pose(duration*.5,"cancel",0)))
    local off,late=pose(duration,"end",0),pose(duration+.16,"end",.16)
    rim(off.fade)
    rim(late.scar)
    assert(off.fade.clip=="arc_ring_fade" and not off.arc and not off.pulse)
    assert(late.scar.clip=="etch_ring_cool" and late.scar.alpha<off.scar.alpha and not late.fade)
    assert(not next(pose(duration+tail,"end",tail)))
end

s.duration=2
for _,heading in ipairs({0,81,180,270}) do
    TheCamera={heading=heading,pitch=35}
    local a,b=pose(.85,"pulse",0),pose(.93,"pulse",.08)
    assert(a.flash1.clip=="crackle_1" and b.flash1.clip=="crackle_2")
    assert(b.branch1.w>a.branch1.w and b.branch1.alpha<a.branch1.alpha)
    assert(b.pulse.alpha<1 and b.arc.alpha>0)
    for i=1,5 do
        local start,fly=a["spark_"..i],b["spark_"..i]
        assert(start.angle and start.style.extra and not start.ground)
        near(distance(start),s.radius)
        assert(distance(fly)>s.radius and fly.y>start.y and fly.w<start.w)
        if i<=4 then
            local star=a["mote_"..i]
            assert(star.style.extra and not star.angle)
        end
    end
    local seek=pose(.85,"pulse",0)
    for key,p in pairs(a) do
        local q=seek[key]
        assert(p.clip==q.clip and p.angle==q.angle)
        near(p.x,q.x);near(p.y,q.y);near(p.z,q.z);near(p.alpha,q.alpha)
    end
end

ink.low=true
local low=pose(.85,"pulse",0)
assert(low.scar and low.pulse and not low.branch1 and not low.flash1 and not low.spark_1 and not low.mote_1)
assert(pose(.8).arc and pose(2.26,"end",.26).scar)
