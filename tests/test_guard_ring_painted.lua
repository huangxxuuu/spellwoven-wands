-- Real art slots, light sampling and budget, with no gameplay prefab.
local Guard=require("nw/guard_ring_vfx")
local Stages=require("nw/constants/visuals/field_stages")
local Budget=require("nw/trail_budget")
local spell=require("nw/definitions").spells.guard_ring
local runtime=require("nw/constants/field_runtime").guard
assert(spell.radius==2.5 and runtime.capacity==2 and runtime.lifetime==8)
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." ~= "..tostring(b)) end
local ambient,live=1,{}
ANIM_ORIENTATION={BillBoard=2,OnGround=1}
TheNet={IsDedicated=function() return false end}
TheWorld.components.ambientlighting={GetVisualAmbientValue=function() return ambient end}
TheCamera={heading=0,pitch=35}
TheSim={GetLightAtPoint=function(_,x,y,z) assert(y>0);return x>0 and .2 or 0 end}
math.random=function() error("guard visuals changed simulation RNG") end
local noop=function() end
function CreateEntity()
    local e={entity={AddTransform=noop,AddAnimState=noop,SetCanSleep=noop},AddTag=noop}
    live[e]=true
    function e:IsValid() return live[self] end
    function e:Remove() assert(live[self]);live[self]=nil end
    e.Transform={SetPosition=function(_,x,y,z) e.x,e.y,e.z=x,y,z end,
        SetRotation=function(_,yaw) e.yaw=yaw end}
    e.AnimState={
        SetOrientation=function(_,value) e.orientation=value end,
        SetBank=function(_,bank) assert(bank=="nw_guard_ring_layers") end,
        SetBuild=noop,SetFinalOffset=noop,Pause=noop,SetLightOverride=noop,
        SetSortOrder=function(_,order) e.sort=order end,
        SetLayer=function() error("shield art entered the terrain layer") end,
        PlayAnimation=function(_,clip) e.clip=clip end,
        SetTime=function(_,time) e.pose=time end,
        SetScale=function(_,x,y) e.w,e.h=x,y end,
        SetMultColour=function(_,r,g,b,a) assert(a>=0 and a<=1);e.alpha=a end,
    }
    return e
end
local function new(size)
    local s={started=0,changed=0,phase=Stages.phase.idle,members={},count=2,size=size,radius=2.8*size}
    Guard.init(s)
    return s,s.ink.slots
end
local function clear(s)
    Guard.clear(s)
    assert(not next(live) and not TheWorld._nw_trail_budget and s.ink.total==0)
end

-- Native directional shield poses keep world-space positions as the camera rotates.
for _,size in ipairs({.1,1,2.5,6.25}) do
    local s,slots=new(size)
    local poses={}
    for angle=0,360 do
        TheCamera.heading=angle
        Guard.draw(s,-3,.2,7,0)
        local body=slots.shield1.fx
        assert(body.orientation==ANIM_ORIENTATION.BillBoard)
        near(body.x,-3+s.radius);near(body.z,7)
        near(slots.shield2.fx.x,-3-s.radius);near(body.w,102/150*size)
        poses[slots.shield1.clip]=true
    end
    for i=0,15 do assert(poses["shield_"..i]) end
    for k=0,15 do
        local angle=2*math.pi*k/16
        Guard.draw(s,-3,.2,7,angle/2.2)
        for i=1,2 do
            local body=slots["shield"..i].fx
            near(body.x,-3+s.radius*math.cos(angle+(i-1)*math.pi))
            near(body.z,7+s.radius*math.sin(angle+(i-1)*math.pi))
        end
    end
    clear(s)
end

-- Do not illuminate a shield on the dark side of the orbit from its partner.
ambient=0
local s,slots=new(1)
Guard.draw(s,0,0,0,0)
near(slots.shield1.fx.alpha,1);near(slots.shield2.fx.alpha,0)
assert(not slots.thread1 and not slots.thread2)
ThePlayer={IsValid=function() return true end,HasTag=function(_,tag) return tag=="canseeindark" end}
Guard.draw(s,0,0,0,0)
near(slots.shield2.strength,1)
assert(slots.shield2.fx.alpha>.8 and slots.shield1.fx.alpha>.8)
ThePlayer=nil;ambient=1
clear(s)

local function net(v) return {value=function() return v end} end
local function ending(phase,at)
    local s,slots=new(1)
    s.phase,s.count,s.changed,s.started=phase,1,10,10-at
    s.inst={_nw_stage_age=net(at),_nw_guard_first_loss=net(1.4),
        _nw_guard_first_x=net(13),_nw_guard_first_y=net(.3),_nw_guard_first_z=net(-4)}
    Guard.refresh(s,true)
    return s,slots
end
for _,phase in ipairs({Stages.phase.shatter,Stages.phase.finish}) do
    local s,slots=ending(phase,.55)
    Guard.draw(s,29,0,11,10)
    assert(slots.wave2.clip=="parry_wave_2" and slots.wood2_4 and not slots.spark2_4)
    near(slots.shield2.fx.x,13-2.8*math.cos(.4*2.2));near(slots.shield2.fx.z,-4-2.8*math.sin(.4*2.2))
    near(slots.wave2.fx.x,slots.shield2.fx.x);near(slots.wave2.fx.y,slots.shield2.fx.y)
    if phase==Stages.phase.shatter then
        assert(slots.wave1.clip=="parry_wave_1" and slots.spark1_5)
    else
        assert(not slots.wave1 and not slots.wood1_1 and slots.shield1.clip:match("^shield_"))
    end
    local alpha=slots.shield1.fx.alpha
    Guard.draw(s,29,0,11,10.16)
    assert(not slots.shield2 and not slots.wood2_1 and slots.shield1.fx.alpha<alpha)
    Guard.draw(s,29,0,11,10.31)
    assert(s.ink.total==0)
    clear(s)
end
for _,phase in ipairs({Stages.phase.idle,Stages.phase.finish,Stages.phase.shatter}) do
    local s,slots=ending(phase,phase==Stages.phase.idle and .6 or .69999998)
    Guard.draw(s,0,0,0,10)
    assert(slots.shield1 and not slots.shield2 and not slots.wave2 and not slots.wood2_1)
    clear(s)
end

-- With no headroom only optional embellishments disappear. Retain both the
-- moving interceptor's short arc and the actual contact on the other side.
Budget.configure(100)
for i=1,75 do Budget.track({},0,noop) end
local s,slots=ending(Stages.phase.pulse,.4)
Guard.draw(s,17,0,18,10.02)
assert(slots.shield1 and slots.glow1 and slots.wave2 and slots.shield2)
near(slots.shield1.fx.w,102/150)
assert(not slots.arc1 and not slots.mote1_1 and not slots.wood2_1 and not slots.spark2_1)
assert(TheWorld._nw_trail_budget.count==75)
Budget.clear();Budget.configure(0)
Guard.draw(s,18,0,19,10.04)
assert(slots.wood2_4 and slots.spark2_5)
local x,y,z=slots.shield2.fx.x,slots.shield2.fx.y,slots.shield2.fx.z
local wood=slots.wood2_1.fx
local wx,wy,pose=wood.x,wood.y,wood.pose
Guard.draw(s,22,0,31,10.10)
near(x,slots.shield2.fx.x);near(y,slots.shield2.fx.y);near(z,slots.shield2.fx.z)
assert(wood.x~=wx and wood.y>wy and wood.pose~=pose and slots.wave2.clip=="parry_wave_2")
clear(s)
Guard.draw(s,24,0,31,10.34)
assert(slots.shield1 and not slots.shield2 and not slots.wave2 and not slots.glow1)
clear(s)
