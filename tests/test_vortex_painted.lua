local Vortex = require("nw/vortex_vfx")
local card = require("nw/definitions").spells.vortex
local runtime = require("nw/constants/field_runtime").vortex
assert(card.radius==2.5 and runtime.lifetime==.4 and runtime.max_step==1 and runtime.min_distance==.25)
math.random=function() error("vortex visuals sampled the simulation RNG") end
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." ~= "..tostring(b)) end
local function distance(p) return math.sqrt(p.x*p.x+p.z*p.z) end
local ink = {}
function ink:billboard(key,clip,w,x,y,z,alpha,angle,style)
    assert(not self.slots[key] and w>0 and alpha>=0 and alpha<=1)
    assert(style.light>=0 and style.light<=1)
    if alpha>0 and not (self.low and style.extra) then
        self.slots[key]={clip=clip,w=w,x=x,y=y,z=z,alpha=alpha,angle=angle,style=style}
    end
end
function ink:ground(key,clip,w,x,z,alpha,yaw,style)
    self:billboard(key,clip,w,x,0,z,alpha,yaw,style)
    if self.slots[key] then self.slots[key].ground=true end
end
local s={duration=runtime.lifetime,seed=761,size=1,radius=card.radius}
local function pose(age,phase,elapsed)
    s.age,s.phase,s.elapsed=age,phase or "pulse",elapsed or age
    ink.slots={}
    Vortex.draw(s,ink)
    return ink.slots
end

for _,size in ipairs({.1,1,2.5,5}) do
    s.size,s.radius=size,card.radius*size
    for _,duration in ipairs({.10,.40,.80}) do
        s.duration=duration
        local end_pull=duration*.625
        local start=pose(0,"spawn")
        local first=pose(0)
        near(first.rim.w,2*s.radius)
        near(first.rim.w,start.rim.w)
        near(distance(first.rim),0)
        assert(first.rim.clip=="outer_ring_a" and first.rim.ground)
        assert(first.swirl.clip=="swirl_1" and first.swirl.ground)
        local mid=pose(end_pull*.55)
        assert(mid.rim.clip=="outer_ring_b" and mid.rim.w<first.rim.w)
        assert(mid.swirl.clip=="swirl_2" and mid.swirl.angle<first.swirl.angle)
        assert(mid.dust.ground and mid.blade.ground)
        assert(mid.dust.style.extra and mid.blade.style.extra)
        local last=pose(end_pull*(1-1e-9))
        near(last.rim.w,2*s.radius*.55)
        assert(last.swirl.clip=="swirl_3" and last.rim.w<mid.rim.w and last.rim.angle<mid.rim.angle)
        local early=pose(end_pull)
        assert(early.eye.clip=="abyss_eye" and early.eye.ground)
        assert(not early.rim and not early.swirl and not early.boulder_1 and not early.dust)
        local closing=pose(duration*.83)
        assert(closing.mark.clip=="collapse_pop" and closing.mark.ground)
        near(distance(closing.mark),0)
        assert(closing.eye.w<early.eye.w and closing.eye.alpha<early.eye.alpha)
        local late=pose(duration*.99)
        assert(late.mark.w<closing.mark.w and late.mark.alpha<.1 and late.eye.alpha<.1)
        assert(not next(pose(duration)) and not next(pose(duration+.02)))
        assert(not next(pose(duration*.8,"end")) and not next(pose(duration*.3,"cancel")))
    end
end

-- Check independent, inward, logarithmic paths from three equal time
-- samples. Azimuth advances faster on the second interval for every cut.
s.size,s.radius,s.duration=2.5,2.3,.4
near(pose(0).rim.w,4.6)
local function turn(a,b)
    return math.atan2(a.x*b.z-a.z*b.x,a.x*b.x+a.z*b.z)
end
local a,b,c=pose(.066),pose(.096),pose(.126)
local seen=0
for key,p in pairs(a) do
    if not p.ground then
        local q,r=b[key],c[key]
        seen=seen+1
        assert(p.clip==key and p.style.extra and p.style.reserve>=2)
        assert(distance(p)<s.radius and distance(p)>distance(q) and distance(q)>distance(r))
        assert(p.w>q.w and q.w>r.w and p.y>0 and p.angle~=q.angle)
        local ab,bc=turn(p,q),turn(q,r)
        assert(ab>0 and bc>ab)
        near(math.log(distance(q)/distance(p))/ab,math.log(distance(r)/distance(q))/bc)
    end
end
assert(seen==11 and a.boulder_3 and a.pebble_4 and a.leaf_4)

-- A seek back from the last frame and a delayed pulse do not reset the pull.
pose(.39)
local seek=pose(.066,"pulse",.001)
for key,p in pairs(a) do
    local q=seek[key]
    assert(q.clip==p.clip)
    near(q.x,p.x);near(q.y,p.y);near(q.z,p.z)
    near(q.angle,p.angle);near(q.w,p.w);near(q.alpha,p.alpha)
end
s.seed=s.seed+1
local shifted=pose(.066)
assert(shifted.boulder_1.x~=a.boulder_1.x)
near(distance(shifted.boulder_1),distance(a.boulder_1))

ink.low=true
for frame=0,11 do
    local current=pose(frame/30)
    if frame<8 then
        assert(current.swirl and current.rim and not current.eye)
        assert(not current.boulder_1 and not current.dust and not current.blade)
    else
        assert(current.eye and not current.rim and not current.swirl)
        if frame>=9 then assert(current.mark) end
    end
end
