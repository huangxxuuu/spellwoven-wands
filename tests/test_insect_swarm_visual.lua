-- Exercise the actual local field scheduler, including replicated size,
-- moving/rotating parents, independent members and both removal paths.
local now,created,removed,started,cancelled=0,0,0,0,0
local ambient,night=1,false
local dedicated=false
local noop=function() end
GetTime=function() return now end
TheCamera={heading=0,pitch=35}
TheNet={IsDedicated=function() return dedicated end}
ANIM_ORIENTATION={BillBoard=2}
local function events(e)
    e.events={}
    function e:ListenForEvent(name,fn)
        self.events[name]=self.events[name] or {}
        self.events[name][fn]=true
    end
    function e:RemoveEventCallback(name,fn)
        if self.events[name] then
            self.events[name][fn]=nil
            if not next(self.events[name]) then self.events[name]=nil end
        end
    end
    function e:PushEvent(name)
        local list={}
        for fn in pairs(self.events[name] or {}) do list[#list+1]=fn end
        for _,fn in ipairs(list) do fn() end
    end
    return e
end
TheWorld=events({components={ambientlighting={GetVisualAmbientValue=function() return ambient end}}})
ThePlayer={IsValid=function() return true end,components={playervision={HasNightVision=function() return night end}}}
TheSim={GetLightAtPoint=function() return 0 end}
function TheWorld:DoPeriodicTask(period,fn)
    assert(period==1/30 and not self.tick,"all fields share one task")
    started=started+1;self.tick=fn
    return {Cancel=function() cancelled=cancelled+1;self.tick=nil end}
end
CreateEntity=function()
    created=created+1
    local e={valid=true,visible=true,entity={},Transform={},AnimState={}}
    for _,name in ipairs({"AddTransform","AddAnimState","SetCanSleep"}) do e.entity[name]=noop end
    e.entity.SetParent=function() error("members must not inherit parent transform") end
    e.Transform.SetFourFaced=noop
    e.Transform.SetRotation=function(_,a) e.rotation=a end
    e.entity.AddDynamicShadow=function() e.DynamicShadow={SetSize=noop,Enable=noop} end
    e.Transform.SetPosition=function(_,x,y,z) e.x,e.y,e.z=x,y,z end
    e.Transform.SetScale=function(_,x,y,z) assert(x==y and y==z);e.scale=x end
    for _,name in ipairs({"SetBuild","SetOrientation","SetLightOverride","Pause","SetFinalOffset","SetScale","SetSymbolMultColour"}) do
        e.AnimState[name]=noop
    end
    e.AnimState.SetBank=function(_,bank) e.bank=bank end
    e.AnimState.SetMultColour=function(_,r,g,b,alpha) e.alpha=alpha end
    e.AnimState.PlayAnimation=function(_,name,loop) assert(loop);e.anim=name end
    e.AnimState.SetDeltaTimeMultiplier=function(_,speed) e.speed=speed end
    e.AnimState.SetTime=function(_,age) assert(age>=0 and age<2);e.age=age end
    function e:AddTag() end
    function e:Hide() self.visible=false end
    function e:Show() self.visible=true end
    function e:IsValid() return self.valid end
    function e:Remove() assert(self.valid);self.valid=false;removed=removed+1 end
    return e
end
local function anchor(guid,y)
    local e=events({GUID=guid,x=4,y=y or 0,z=7,valid=true,visible=true,size=1,rotation=0})
    e.entity={IsVisible=function() return e.visible end,GetParent=function() return e.parent end}
    e.Transform={GetWorldPosition=function() return e.x,e.y,e.z end,
        GetScale=function() error("use the replicated field size, not parent scale") end,
        GetRotation=function() error("parent rotation must not rotate the group") end}
    e._nw_fade={value=function() return 0 end}
    e.AnimState={SetScale=function(_,v) e.scale=v end}
    e._nw_insect_size={value=function() return e.size end}
    function e:IsValid() return self.valid end
    function e:Remove() self.valid=false;self:PushEvent("onremove") end
    return e
end
local function advance()
    now=now+1/30
    if TheWorld.tick then TheWorld.tick(TheWorld) end
end
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." ~= "..tostring(b)) end
local Swarm=require("nw/insect_swarm_visual")
local Flight=require("nw/elemental_flight")
local Budget=require("nw/trail_budget")
local bee,fly=anchor(12),anchor(13,1)
local bees,flies=Swarm.attach(bee,"bee_swarm"),Swarm.attach(fly,"fireflies")
assert(#bees.members==3 and #flies.members==1 and created==3 and started==1)
assert(Swarm.attach(bee,"bee_swarm")==bees and created==3,"repeat attach must not duplicate")
for _,part in ipairs(bees.members) do assert(not part.fx.visible) end
advance()
local before={}
for index,part in ipairs(bees.members) do
    assert(part.fx.visible and part.fx.anim=="walk_loop" and part.y>=0 and part.y<.33)
    assert(part.fx.bank=="bee" and part.fx.alpha==1)
    before[index]={x=part.x,z=part.z}
end
near(flies.members[1].y,1)
assert(bees.members[1].phase~=bees.members[2].phase and bees.members[2].phase~=bees.members[3].phase)
assert(bees.members[1].playback~=bees.members[2].playback,"wing clocks must be independent")
for _=1,8 do advance() end
local a,b=bees.members[1],bees.members[2]
assert(math.abs((a.x-before[1].x)-(b.x-before[2].x))>.001
    or math.abs((a.z-before[1].z)-(b.z-before[2].z))>.001,"members must not translate as one painted group")
local positions={}
for index,part in ipairs(bees.members) do positions[index]={x=part.x,z=part.z} end
bee.rotation=180
TheWorld.tick(TheWorld)
for index,part in ipairs(bees.members) do near(part.x,positions[index].x);near(part.z,positions[index].z) end
bee.x=bee.x+3;bee.z=bee.z-2
TheWorld.tick(TheWorld)
for index,part in ipairs(bees.members) do
    near(part.x,positions[index].x+3);near(part.z,positions[index].z-2)
    near(part.fx.rotation,-math.deg(math.atan2(-2,3)))
    positions[index]={x=part.x-bee.x,z=part.z-bee.z}
end
bee.size=2.5
TheWorld.tick(TheWorld)
for index,part in ipairs(bees.members) do
    near(part.x-bee.x,positions[index].x*2.5);near(part.z-bee.z,positions[index].z*2.5)
    near(part.fx.scale,2.5)
end
bee.size=.4
TheWorld.tick(TheWorld)
for index,part in ipairs(bees.members) do
    near(part.x-bee.x,positions[index].x*.4);near(part.z-bee.z,positions[index].z*.4)
    near(part.fx.scale,.4)
end
fly.y=.9;fly.z=fly.z+.1
advance()
near(flies.members[1].y,.9)
near(math.abs(fly.scale),1)
fly.parent=anchor(20);fly.parent.visible=false;advance()
assert(flies.members[1].ink.total==0)
fly.parent.visible=true;advance()
bee.visible=false;advance()
for _,part in ipairs(bees.members) do assert(not part.fx.visible) end
bee.visible=true;advance()
for _,part in ipairs(bees.members) do assert(part.fx.visible) end
ambient=0
for i=1,9 do advance() end
assert(a.fx.alpha==0)
night=true;advance()
assert(a.fx.alpha==1)
local decor=0
for i=1,45 do
    fly.z=fly.z+.03;advance()
    decor=decor+flies.members[1].ink.total
end
assert(decor>0)
Budget.clear()
Budget.configure(100)
bee:Remove()
assert(not a.fx.valid and not a.ink and not bee._nw_insect_swarm and TheWorld.tick and #TheWorld._nw_insect_swarms.fields==1)
advance()
TheWorld:PushEvent("onremove")
assert(removed==created and not fly._nw_insect_swarm and not TheWorld.tick and not TheWorld._nw_insect_swarms)
assert(not TheWorld._nw_trail_budget)
assert(not fly.events.onremove and not TheWorld.events.onremove and started==cancelled)
dedicated=true
assert(not Swarm.attach(anchor(15),"bee_swarm") and created==removed and started==1)
print("insect fields: independent members, one scheduler, replicated size, upright world placement, visibility and removal cleanup")
