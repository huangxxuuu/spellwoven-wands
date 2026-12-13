-- Draw from actual event clocks. A seek, a skipped frame or a lifetime
-- modifier must not move the gameplay border or fake a terminal strike.
local Deer = require("nw/deer_decoy_vfx")
local card = require("nw/definitions").spells.deer_decoy
local timer = require("nw/constants/field_runtime").decoy
local tail = require("nw/field_stages").duration("deer_decoy","end")
assert(card.radius==3 and card.damage==10 and timer.lifetime==3 and timer.scan_interval==.5 and tail==.9)
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." ~= "..tostring(b)) end
local function distance(p) return math.sqrt(p.x*p.x+p.z*p.z) end
math.random=function() error("visuals must not draw from the simulation RNG") end

local ink={}
function ink:billboard(slot,clip,w,x,y,z,alpha,angle,style)
    assert(not self.slots[slot] and w>0 and alpha>=0 and alpha<=1)
    assert(style.light>=0 and style.light<=1)
    if self.low and style.extra then return end
    self.slots[slot]={clip=clip,w=w,x=x,y=y,z=z,alpha=alpha,angle=angle,style=style}
end
function ink:ground(slot,clip,w,x,z,alpha,angle,style)
    self:billboard(slot,clip,w,x,0,z,alpha,angle,style)
    self.slots[slot].ground=true
end
local s={duration=3,seed=173,size=1,radius=3}
local function pose(t,phase)
    s.phase,s.age=phase or "spawn",t
    s.elapsed=s.phase=="end" and t-s.duration or t
    ink.slots={}
    Deer.draw(s,ink)
    return ink.slots
end

for _,size in ipairs({.25,1,2.5,6.25}) do
    s.size,s.radius=size,card.radius*size
    local start,half=pose(0),pose(.6)
    assert(start.rim.alpha>half.rim.alpha)
    for _,frame in ipairs({start,half,pose(1.7,"idle"),pose(2.99)}) do
        for _,rim in ipairs({frame.rim}) do
            assert(rim.ground and not rim.style.extra)
            near(rim.w,s.radius*2)
            near(distance(rim),0)
        end
        assert(frame.wave.ground and not frame.wave.style.extra)
        assert(frame.near.style.order>0 and frame.far.style.order<0)
        assert(not frame.flash and not frame.slash)
    end
    near(start.near.w,2.25*size)
    near(pose(s.duration+.5,"end").slash.w,2*s.radius)
end

-- The radius arrives already resolved, independently of the deer body scale.
s.size,s.radius=1,2.4
for _,duration in ipairs({.31,3,6.3}) do
    s.duration=duration
    for i=0,math.ceil(duration/timer.scan_interval)-1 do
        local at=i*.5
        near(pose(at).wave.w,4.8)
        near(pose(at+.25).wave.w,3)
        if duration-at>=.5 then
            local last=pose(at+.5-1e-8).wave
            near(last.w,1.2)
            assert(last.alpha<.001)
        end
    end
    assert(not next(pose(duration)) and not next(pose(duration+.2)))
    assert(not next(pose(duration*.5,"cancel")))
    local contact=pose(duration,"end")
    local tight=pose(duration+2/30,"end")
    local spread=pose(duration+.5,"end")
    assert(not contact.wave and not contact.rim and contact.slash.ground)
    assert(tight.slash.w<contact.slash.w and tight.slash.w<spread.slash.w)
    near(spread.slash.w,4.8)
    for i=1,4 do
        local curl,shred=spread["curl_"..i],spread["shred_"..i]
        assert(curl.style.extra and shred.style.extra)
        local later=pose(duration+.55,"end")
        assert(distance(later["shred_"..i])>distance(shred) and later["curl_"..i].y>curl.y)
    end
    assert(spread.spray and pose(duration+.8,"end").slash.alpha<spread.slash.alpha)
    local late=pose(duration+.88,"end")
    assert(late.curl_2 and late.curl_2.alpha<.1 and not late.flash and not late.spray)
    assert(not next(pose(duration+tail+1e-8,"end")))
end

s.radius,s.duration=3,3
for _,heading in ipairs({0,92,179,257}) do
    TheCamera={heading=heading,pitch=35}
    local early,late=pose(1.10),pose(1.34)
    for i=1,8 do
        local a,b=early[i],late[i]
        assert(a.style.extra and distance(a)<s.radius)
        assert(distance(b)<distance(a) and b.y>a.y and b.w<a.w)
        if i<=3 then assert(a.angle and a.clip:find("inward_wisp")) end
    end
    assert(early.near.x~=late.near.x and early.near.z~=late.near.z)
    local seek=pose(1.10)
    for key,p in pairs(early) do
        local q=seek[key]
        assert(q.clip==p.clip and q.angle==p.angle)
        near(p.x,q.x);near(p.y,q.y);near(p.z,q.z);near(p.alpha,q.alpha)
    end
end

-- Under budget pressure only the registered rim, scan and strike are
-- essential. The original animated deer is owned by the replicated root.
ink.low=true
local active,burst=pose(.22),pose(3.21,"end")
assert(active.rim and active.wave and not active[1] and not active.near)
assert(burst.flash and burst.slash and not burst.spray and not burst.curl_2)
