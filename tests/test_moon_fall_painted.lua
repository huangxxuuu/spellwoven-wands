-- Sample the renderer directly, including discontinuous time samples and a
-- late stage packet. Drawing an expired warning must never fake an impact.
local Moon = require("nw/moon_fall_vfx")
local Stages = require("nw/field_stages")
local spell = require("nw/definitions").spells.moon_fall
local delay = require("nw/constants/field_runtime").moon_fall.delay
assert(spell.radius==2 and spell.damage==56 and spell.no_structures and delay==.8)
assert(Stages.fall_time==.24 and Stages.duration("moon_fall","end")==.5)

local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." ~= "..tostring(b)) end
local ink = {}
function ink:billboard(id,clip,width,x,y,z,alpha,angle,style,mirror)
    assert(not self.parts[id] and width>0 and alpha>=0 and alpha<=1)
    self.parts[id]={clip=clip,w=width,x=x,y=y,z=z,alpha=alpha,angle=angle,style=style,mirror=mirror}
end
function ink:ground(id,clip,width,x,z,alpha,angle,style)
    self:billboard(id,clip,width,x,0,z,alpha,angle,style)
    self.parts[id].ground=true
end

math.random=function() error("simulation RNG used by moon fall") end
local s={seed=413,duration=delay,radius=spell.radius,size=1}
local function pose(phase,age)
    s.phase,s.age=phase,age
    s.elapsed=phase=="end" and age-s.duration
        or phase=="fall" and age-math.max(0,s.duration-Stages.fall_time) or age
    ink.parts={}
    Moon.draw(s,ink)
    return ink.parts
end

for _,size in ipairs({.25,1,2.5,6.25}) do
    s.size,s.radius=size,spell.radius*size
    local start,mid,late=pose("warning",0),pose("warning",.4),pose("fall",.8)
    for _,frame in ipairs({start,mid,late}) do
        assert(not frame.target and not frame.countdown.style.extra)
        assert(frame.countdown.ground and not frame.wave)
    end
    near(start.countdown.w,(2*s.radius))
    near(late.countdown.w,.15*(2*s.radius))
    assert(start.countdown.w-mid.countdown.w < mid.countdown.w-late.countdown.w)
    assert(start.countdown.alpha<mid.countdown.alpha and mid.countdown.alpha<late.countdown.alpha)
    assert(not start.meteor and not mid.meteor and late.meteor)
    near(late.meteor.x,0);near(late.meteor.y,0);near(late.meteor.z,0)
    local burst=pose("end",.9)
    near(burst.wave.w,2*s.radius)
    assert(burst.wave.ground and burst.cracks.ground and not burst.target and not burst.meteor)
end
s.size,s.radius=1,2
assert(not pose("warning",1.5).meteor and not pose("fall",1.6).flash)
assert(not next(pose("cancel",.8)))

for _,duration in ipairs({.12,.8,2.4}) do
    s.duration=duration
    local start=math.max(0,duration-.24)
    for _,heading in ipairs({0,45,134,225,316}) do
        for _,pitch in ipairs({25,35,55}) do
            TheCamera={heading=heading,pitch=pitch}
            local h,p=math.rad(heading),math.rad(pitch)
            local last,forms,crumbs,sparks=math.huge,{},false,false
            for i=0,7 do
                local frame=pose("fall",start+(duration-start)*i/8)
                local b=frame.meteor
                forms[b.clip]=true
                assert(not b.style.extra and b.style.order>frame.flame.style.order)
                near(b.x,frame.flame.x);near(b.y,frame.flame.y);near(b.z,frame.flame.z)
                near(frame.flame.angle,33.75)
                near(frame.upper.w,.27*b.w);near(frame.lower.w,.098*b.w)
                local x=b.z*math.cos(h)-b.x*math.sin(h)
                local depth=b.x*math.cos(h)+b.z*math.sin(h)
                local y=b.y*math.cos(p)-depth*math.sin(p)
                near(math.deg(math.atan2(y,x)),55)
                near(depth*math.cos(p)+b.y*math.sin(p),0)
                assert(x>0 and x<last and not frame.wave)
                last=x
                for _,piece in pairs(frame) do
                    if piece.clip:match("^chip_") or piece.clip:match("^spark_") then
                        assert(piece.style.extra and not piece.ground)
                        crumbs=crumbs or piece.clip:match("^chip_")
                        sparks=sparks or piece.clip:match("^spark_")
                    end
                end
            end
            assert(forms.meteor_1 and forms.meteor_2 and crumbs and sparks)
        end
    end
end

s.duration=delay
local hit=pose("end",.8)
assert(not hit.flash.style.extra)
assert(not hit.wave.style.extra)
local up,peak,down=pose("end",.85),pose("end",.98),pose("end",1.08)
local seen={}
for i=1,8 do
    local key="debris"..i
    local a,b,c=up[key],peak[key],down[key]
    assert(a.style.extra and not seen[a.clip])
    assert(a.y<b.y and b.y>c.y and c.y>=0 and a.angle~=b.angle)
    assert(a.x*a.x+a.z*a.z < b.x*b.x+b.z*b.z)
    assert(c.x*c.x+c.z*c.z < s.radius*s.radius)
    seen[a.clip]=true
end
for i=1,3 do
    local a,b=up["dust"..i],peak["dust"..i]
    assert(a.style.extra and a.y==0 and a.w<b.w)
end
assert(not peak.flash and not down.wave)
local last=pose("end",1.26)
assert(last.cracks and last.cracks.alpha<down.cracks.alpha and not last.debris1 and not last.dust1)
assert(not next(pose("end",1.30)))
local seek=pose("end",.98)
for id,piece in pairs(peak) do
    local other=seek[id]
    assert(other.clip==piece.clip and other.angle==piece.angle)
    near(other.x,piece.x);near(other.y,piece.y);near(other.z,piece.z)
end
