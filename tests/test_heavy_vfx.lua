-- Exercise real heavy flight, native emitter setup, lighting, and retirement.
-- Stub only the engine entities, post-update callbacks and render commands.
FRAMES=1/30
local now,ambient,night,dedicated=0,0,false,false
local ticks,updates,entities={}, {}, {}
local shakes,visits=0,0
local function noop() end
local function near(a,b) return math.abs(a-b)<.00001 end
local function net(v) return {v=v,value=function(self) return self.v end} end
local function fire(e,name)
    local callbacks={}
    for fn,owner in pairs(e.events[name] or {}) do callbacks[fn]=owner end
    for fn,owner in pairs(callbacks) do if owner.valid then fn(e) end end
end
function CreateEntity()
    local e={GUID=#entities+1,entity={},Transform={},AnimState={},events={},valid=true,x=0,y=0,z=0}
    entities[e.GUID]=e
    e.entity.AddTransform,e.entity.AddAnimState,e.entity.SetCanSleep=noop,noop,noop
    e.entity.IsVisible=function() return not e.hidden end
    e.entity.AddVFXEffect=function()
        local effect=setmetatable({}, {__index=function() return noop end})
        e.VFXEffect=effect
        effect.InitEmitters=function(_,n) assert(n==2) end
        effect.SetFollowEmitter=function(_,_,follow) assert(not follow) end
        effect.SetBlendMode=function(_,_,mode) assert(mode==BLENDMODE.Premultiplied) end
        effect.SetUVFrameSize=function(_,i,u,v) assert(u==(i==0 and .25 or 1) and v==1) end
        effect.AddRotatingParticleUV=function(_,i,life,x,y,z,vx,vy,vz,a,spin,u,v)
            assert(i==0 and life>0 and u>=0 and u<=.75 and u%.25==0 and v==0)
            visits=visits+1
        end
        effect.AddRotatingParticle=function(_,i,life) assert(i==1 and life>0) end
        return effect
    end
    e.Transform.SetPosition=function(_,x,y,z) e.x,e.y,e.z=x,y,z end
    e.Transform.GetWorldPosition=function() return e.x,e.y,e.z end
    e.Transform.SetScale=function(_,x) e.scale=x end
    local a=e.AnimState
    a.SetBank=function(_,v) e.bank=v end
    a.SetBuild,a.SetLightOverride,a.SetFinalOffset,a.SetAddColour,a.SetScale=noop,noop,noop,noop,noop
    a.SetOrientation=function(_,v) e.orientation=v end
    a.SetLayer=function(_,v) e.layer=v end
    a.SetMultColour=function(_,r,g,b,alpha) e.alpha=alpha end
    a.PlayAnimation=function(_,name,loop) e.clip,e.loop=name,loop end
    a.Pause=function() e.paused=true end
    a.SetTime=function(_,t) e.pose=t end
    e.AddTag=noop
    function e:Show() self.hidden=false end
    function e:Hide() self.hidden=true end
    function e:ListenForEvent(name,fn,source)
        local events=(source or self).events
        events[name]=events[name] or {}
        events[name][fn]=self
    end
    function e:RemoveEventCallback(name,fn)
        if self.events[name] then self.events[name][fn]=nil end
    end
    function e:IsValid() return self.valid end
    function e:Remove()
        if not self.valid then return end
        fire(self,"onremove")
        self.valid=false
        if updates[self] then updates[self]=nil end
    end
    function e:DoPeriodicTask(_,fn)
        ticks[fn]=self
        return {Cancel=function() ticks[fn]=nil end}
    end
    return e
end

TheSim={GetTickTime=function() return FRAMES end,GetLightAtPoint=function(_,x) return x<0 and .1 or 0 end}
TheWorld=CreateEntity()
TheWorld.ismastersim=false
TheWorld.components={ambientlighting={GetVisualAmbientValue=function() return ambient end}}
TheNet={IsDedicated=function() return dedicated end}
ThePlayer=CreateEntity()
ThePlayer.userid="me"
ThePlayer.components={playervision={HasNightVision=function() return night end}}
CAMERASHAKE={VERTICAL=1}
TheCamera={Shake=function(_,mode,duration,speed,scale)
    assert(mode==1 and duration>0 and scale>0)
    shakes=shakes+1
end}
ANIM_ORIENTATION={BillBoard=1,OnGround=2}
LAYER_BACKGROUND=3
BLENDMODE={Premultiplied=4}
GetTime=function() return now end
resolvefilepath=function(path) return path end
EnvelopeManager={AddColourEnvelope=noop,AddVector2Envelope=noop}
EmitterManager={AddEmitter=function(_,fx,_,fn) updates[fx]=fn end}
local Heavy=require("nw/heavy_vfx")
local Glow=require("nw/projectile_glow")
local Budget=require("nw/trail_budget")
local P=require("nw/heavy_particles")
local C=require("nw/constants/visuals/heavy_vfx")
function SpawnPrefab(name)
    assert(name==C.prefab and not dedicated)
    return Heavy.create_emitter()
end
local function step(frames)
    now=now+FRAMES*(frames or 1)
    for fn,owner in pairs(ticks) do fn(owner) end
    -- A post-update can remove its emitter and several sibling render nodes.
    -- Traverse a stable callback list while the entity registry is changing.
    local batch={}
    for fx,fn in pairs(updates) do batch[fx]=fn end
    for fx,fn in pairs(batch) do if fx.valid then fn() end end
end
local function parts() return TheWorld._nw_trail_budget and TheWorld._nw_trail_budget.parts or {} end
local function count(kind)
    local n=0
    for p in pairs(parts()) do if not kind or p.kind==kind then n=n+1 end end
    return n
end
local function shot(x,z,size,stage)
    local e,v=CreateEntity(),CreateEntity()
    e._visual,e._size,e._nw_fx_stage,e._nw_trail_userid=v,net(size),net(stage),net("me")
    v.Transform:SetPosition(x,1.2,z)
    Glow.attach(v)
    e:ListenForEvent("onremove",function() v:Remove() end)
    Heavy.attach(e)
    Heavy.attach(e)
    return e,v
end
local function drained()
    assert(not next(updates),"orphan emitter, remaining pieces "..count())
    assert(not next(ticks),"orphan glow tick")
    assert(not TheWorld._nw_heavy_flights,"orphan heavy flight")
    assert(not TheWorld._nw_trail_budget and not TheWorld._nw_projectile_glows)
    for _,e in ipairs(entities) do
        if e.VFXEffect or e.bank==C.bank then assert(not e.valid,"leaked local FX") end
    end
end

-- A dirty event may arrive at a lit placeholder before the first real, dark
-- position. A later phase must preserve the local rotation and head height.
assert(P.stage(.249)==1 and P.stage(.25)==2 and P.stage(.6)==3)
local ball,head=shot(-1,0,.1,2)
assert(head.clip=="fly2" and head.loop and not head.DynamicShadow)
head.x=20
step(0)
assert(head.alpha==0 and count()==0)
night=true
ball._nw_fx_stage.v=3
ball._size.v=2.5
step()
assert(head.alpha==1 and head.clip=="fly3" and near(head.pose,FRAMES))
assert(not head.DynamicShadow and near(head.y,1.2))
head.x=21
step(0)
assert(count()==0)
head.x=22
step(3)
assert(count("ash")>0 and visits>0)
for p in pairs(parts()) do assert(p.x>=20 and p.x<=22) end
local n=count()
head.x=110
step()
head.hidden=true;head.x=111;step()
head.hidden=false;head.x=112;step()
assert(count()<=n)
for p in pairs(parts()) do assert(p.x<=22) end
night=false
for i=1,9 do head.x=head.x+1;step() end
assert(head.alpha==0)
for p in pairs(parts()) do
    if p.fx then assert(p.fx.alpha==0) else assert(p.level==6) end
end
night=true;step()
for p in pairs(parts()) do
    if p.fx then assert(p.fx.alpha>0) else assert(p.level==0) end
end
ball:Remove()
assert(count()>0 and not TheWorld._nw_heavy_flights and shakes==0)
step(20)
drained()

-- A real contact has its own clock. The flash, pieces and shake occur once,
-- and the detached fragments can finish after the six-frame contact is gone.
TheWorld.ismastersim=true
ambient,night=1,false
local function contact(stage)
    local e,v=CreateEntity(),CreateEntity()
    e._size,e._height,e._nw_fx_detail=net(.1),net(1.2),net(stage)
    e.Transform:SetPosition(3,0,4)
    v.Transform:SetPosition(3,1.2,4)
    e:ListenForEvent("onremove",function() v:Remove() end)
    Heavy.impact(e,v);Heavy.impact(e,v)
    assert(v.clip=="impact" and v.scale==1)
    return e
end
local hit=contact(3)
step()
assert(count()==0 and shakes==0)
step()
assert(shakes==1 and count("chip")==11 and count("ash")==10 and count("ember")==18 and count("ring")==1)
for p in pairs(parts()) do
    if p.kind=="ring" then
        assert(p.fx.orientation==ANIM_ORIENTATION.OnGround and p.fx.layer==LAYER_BACKGROUND)
        assert(p.fx.x==3 and p.fx.y==0 and p.fx.z==4)
    end
end
step(4)
hit:Remove()
assert(count("chip")>0)
step(10)
local landed=0
for p in pairs(parts()) do
    if p.kind=="chip" and p.landing<14*FRAMES then
        assert(near(p.fx.y,0) and near(p.fx.x,p.x+p.vx*p.landing))
        landed=landed+1
    end
end
assert(landed>0)
step(6)
drained()
hit=contact(1)
step(4)
assert(count("chip")==8 and count("ash")==7 and count("ember")==13)
for p in pairs(parts()) do assert(near(now-p.born,2*FRAMES)) end
hit:Remove();step(20);drained()
local late=contact(2)
step(20)
assert(shakes==2 and count()==0,"a missed render window restarted an expired burst")
late:Remove();drained()

-- Nine simultaneous shots under the lowest budget all retain a smoke trail.
Budget.configure(100)
local balls={}
for i=1,9 do balls[i]=shot(5,i*4,1,3) end
for i=1,24 do
    for _,e in ipairs(balls) do e._visual.x=e._visual.x+8*FRAMES end
    step()
    assert(count()<=99)
end
local seen={}
for p in pairs(parts()) do
    if p.kind=="ash" then seen[math.floor(p.z/4+.5)]=true end
end
for i,ball in ipairs(balls) do assert(seen[i]);ball:Remove() end
step(20);drained()
local dummy={}
for i=1,69 do dummy[i]={};Budget.track(dummy[i],now,noop) end
local light=contact(3)
step(2)
assert(count()==75 and count("ring")==1 and count("chip")==3 and count("ash")==2 and count("ember")==0)
light:Remove()
for _,p in ipairs(dummy) do Budget.remove(p) end
step(20);drained()

-- World shutdown may remove the emitter before the projectile.
local last,v=shot(5,0,1,1)
v.x=6;step()
assert(count()>0)
fire(TheWorld,"onremove")
last:Remove()
drained()
dedicated=true
Heavy.attach({});Heavy.impact({},{})
drained()
