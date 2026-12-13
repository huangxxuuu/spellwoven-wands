-- The combat descriptor and actual replicated burst prefab, with local graphics
-- represented by small, observable entities.
local now,dedicated,night,dark=0,false,false,math.huge
local entities,roots,sounds={},{},{}
local function noop() end
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." ~= "..tostring(b)) end
local function events(e)
    e.listeners={}
    function e:ListenForEvent(event,fn)
        self.listeners[event]=self.listeners[event] or {}
        self.listeners[event][fn]=true
    end
    function e:RemoveEventCallback(event,fn)
        local list=self.listeners[event]
        if list then list[fn]=nil;if not next(list) then self.listeners[event]=nil end end
    end
    function e:emit(event)
        local copy={}
        for fn in pairs(self.listeners[event] or {}) do copy[#copy+1]=fn end
        for _,fn in ipairs(copy) do fn(self) end
    end
    return e
end
local function net()
    return {v=0,value=function(self) return self.v end,set=function(self,x) self.v=x end}
end
net_float=net;net_string=net
TheWorld=events({ismastersim=true})
ThePlayer={userid="caster",IsValid=function() return true end,
    components={playervision={HasNightVision=function() return night end}}}
TheNet={IsDedicated=function() return dedicated end}
TheCamera={heading=-90,pitch=35}
TheSim={GetLightAtPoint=function(_,x,y,z) return x>=dark and 0 or .05 end}
GetTime=function() return now end
ANIM_ORIENTATION={OnGround=1,BillBoard=2}
LAYER_BACKGROUND=12
Asset=noop
Prefab=function(name,fn) assert(name=="nw_end_beam_burst_fx");return fn end
local make=require("prefabs/nw_end_beam_burst_fx")
local Budget=require("nw/trail_budget")
local Burst=require("nw/beam_burst")
local Hits=require("nw/expanded_hits")
local Effects=require("nw/spell_effects")
local last_radius
Effects.scan=function(x,z,radius)
    near(x,7);near(z,11);last_radius=radius
    return {}
end
local function task(delay,fn)
    return {delay=delay,fn=fn,Cancel=function(self) self.cancelled=true end}
end
CreateEntity=function()
    local e=events({GUID=#entities+1,valid=true,entity={},Transform={},tasks={},AddTag=noop})
    entities[#entities+1]=e
    e.entity.AddTransform=noop;e.entity.SetCanSleep=noop;e.entity.SetPristine=noop
    e.entity.AddNetwork=function() e.networked=true end
    e.entity.AddSoundEmitter=function()
        e.SoundEmitter={PlaySound=function(_,name,_,volume)
            assert(name=="dontstarve/common/blackpowder_explo" and volume==.35)
            sounds[#sounds+1]=e
        end}
    end
    e.entity.AddAnimState=function()
        assert(not dedicated)
        e.AnimState={
            SetBank=function(_,v) e.bank=v end,SetBuild=function(_,v) e.build=v end,
            SetOrientation=function(_,v) e.facing=v end,SetLayer=function(_,v) e.layer=v end,
            SetFinalOffset=function(_,v) e.order=v end,SetSortOrder=noop,SetLightOverride=function(_,v) e.light=v end,
            SetScale=function(_,x,y) near(x,y);e.scale=x end,
            SetMultColour=function(_,r,g,b,a) e.alpha=a end,
            PlayAnimation=function(_,clip) e.clip=clip end}
    end
    e.Transform.SetPosition=function(_,x,y,z) e.x,e.y,e.z=x,y,z end
    e.Transform.GetWorldPosition=function() return e.x or 0,e.y or 0,e.z or 0 end
    function e:DoTaskInTime(delay,fn)
        local t=task(delay,fn);self.tasks[#self.tasks+1]=t;return t
    end
    function e:DoPeriodicTask(dt,fn)
        assert(dt==1/30 and not self.tick);self.tick=task(dt,fn);return self.tick
    end
    function e:IsValid() return self.valid end
    function e:Remove()
        assert(self.valid,"no double removal")
        self.valid=false;self:emit("onremove")
        for _,t in ipairs(self.tasks) do t:Cancel() end
    end
    return e
end
SpawnPrefab=function(name)
    assert(name=="nw_end_beam_burst_fx","a terminal beam must not spawn a shared fire cluster")
    local root=make();roots[#roots+1]=root
    assert(root.networked and not root.AnimState)
    return root
end
local function art()
    local map,count={},0
    for _,fx in ipairs(entities) do
        if fx.valid and fx.clip then
            assert(not fx.networked and not fx.SoundEmitter and not fx.persists)
            assert(fx.bank=="nw_end_beam_head" and fx.build==fx.bank)
            assert(not map[fx.clip],"no duplicated layer "..fx.clip)
            map[fx.clip]=fx;count=count+1
        end
    end
    return map,count
end
local function none()
    local _,count=art()
    assert(count==0 and not TheWorld._nw_trail_budget)
end
local function tick(root,t)
    now=t
    if root.tick and not root.tick.cancelled then root.tick.fn(root) end
end
local function flush(root)
    for _,t in ipairs(root.tasks) do
        if t.delay==0 and not t.cancelled then t.fn(root);t:Cancel() end
    end
end
local saved_random=math.random
math.random=function() error("client art must not advance simulation RNG") end
Hits.finish({owner=ThePlayer,p={id="end_beam",flags={}}},7,11)
assert(#roots==0,"no end_damage, no terminal FX")
for _,factor in ipairs({.1,1,2.5,5}) do
    now=0
    local n=#roots
    local radius=1.5*factor
    Hits.finish({owner=ThePlayer,height=2.1,p={id="end_beam",flags={},end_damage=25,size_mult=factor}},7,11)
    local root=roots[n+1]
    assert(root and #sounds==n+1 and sounds[n+1]==root and root._nw_trail_userid:value()=="caster")
    near(root._radius:value(),radius);near(last_radius,radius)
    local initial,count=art()
    assert(count==1 and initial.blast_peak.facing==ANIM_ORIENTATION.BillBoard)
    near(initial.blast_peak.y,2.1)
    near(initial.blast_peak.x,7);near(initial.blast_peak.z,11);near(initial.blast_peak.scale,.36*radius)
    root:SetRadius(999)
    tick(root,1/30)
    near(initial.blast_peak.scale,1.2*radius)
    local peak,total=art()
    assert(total==6 and #sounds==n+1 and TheWorld._nw_trail_budget.count==5)
    for i=1,5 do
        near(peak["shard_"..i].y,2.1)
        assert(peak["shard_"..i].order<peak.blast_peak.order,"the first fragments cannot cut across the white core")
    end
    local oldx=peak.shard_3.x
    tick(root,4/30)
    near(peak.blast_peak.scale,1.2*radius*(1-.42*3/7));assert(peak.shard_3.x>oldx)
    tick(root,6/30)
    local fade=art()
    assert(fade.blast_peak==peak.blast_peak and not fade.blast_ring)
    near(fade.blast_peak.scale,1.2*radius*(1-.42*5/7))
    tick(root,.40)
    assert(not peak.blast_peak.valid and peak.shard_5.alpha>0 and peak.shard_5.alpha<1)
    tick(root,.5);none()
    assert(root.tick.cancelled)
    root:emit("nw_beam_burst_dirty");flush(root);none()
    root:Remove();assert(not next(root.listeners) and not next(TheWorld.listeners))
end
-- Deferred first draw waits for the replica's actual Transform; repeated
-- packets cannot respawn a ring, make local audio, or retain a world task.
TheWorld.ismastersim=false
local replica=make()
replica._radius:set(1.5);replica:emit("nw_beam_burst_dirty")
replica._height:set(.74);replica:emit("nw_beam_burst_dirty")
none();replica.Transform:SetPosition(7,0,11);now=10;flush(replica)
local first=art()
near(first.blast_peak.x,7);near(first.blast_peak.z,11)
near(first.blast_peak.y,.74)
replica:emit("nw_beam_burst_dirty");flush(replica)
tick(replica,10.04)
local visible,n=art()
assert(n==6 and visible.blast_peak==first.blast_peak and #sounds==4)
dark=7.01
tick(replica,10.05);tick(replica,10.26)
near(visible.shard_3.alpha,0);assert(visible.shard_1.alpha>0)
night=true;tick(replica,10.27);assert(visible.shard_3.alpha>0 and visible.shard_3.light==1)
night=false;dark=math.huge
TheWorld:emit("onremove")
assert(replica.tick.cancelled and not next(replica.listeners) and not next(TheWorld.listeners))
none();replica:Remove()
local early=make()
early:Remove();flush(early);none()
local late=make()
flush(late);none()
late._radius:set(3);late:emit("nw_beam_burst_dirty");flush(late)
tick(late,10.32);late:Remove();none()
assert(late.tick.cancelled and not next(TheWorld.listeners))
-- A full budget drops only detached ornaments. Scrubbing both ways must
-- preserve the calibrated core and never schedule gameplay work.
Budget.configure(100)
local occupied={}
for i=1,100 do occupied[i]={};Budget.track(occupied[i],now,noop) end
local state={}
Burst.draw(state,7,11,1.5,.12)
assert(select(2,art())==1 and TheWorld._nw_trail_budget.count==100)
for _,part in ipairs(occupied) do Budget.remove(part) end
Burst.draw(state,7,11,1.5,.15)
assert(select(2,art())==1,"no late fragments when budget becomes available")
Burst.draw(state,7,11,1.5,-1)
Burst.draw(state,7,11,1.5,.43)
Burst.draw(state,7,11,1.5,.15)
assert(select(2,art())==6 and state.peak.fx.clip=="blast_peak")
near(state.peak.fx.scale,1.5*1.2*(1-.42*.5))
Burst.clear(state);Burst.clear(state);none()
Budget.configure(0)
TheWorld.ismastersim=true;dedicated=true
local before=#entities
Hits.finish({owner=ThePlayer,p={id="alias",base="end_beam",end_damage=25,size_mult=5,flags={}}},7,11)
assert(#entities==before+1 and #sounds==5 and not roots[5].tick and not next(TheWorld.listeners))
near(roots[5]._radius:value(),7.5)
Burst.draw(state,7,11,7.5,.1);none()
roots[5]:Remove()
math.random=saved_random
print("end beam burst: true endpoint, measured radii, five budgeted fragments, light, seek, host, replica, teardown and dedicated")
