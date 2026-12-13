-- Exercise actual chain projection, timing, materials and detached ownership.
local Chain=require("nw/chain_visual")
local C=require("nw/constants/visuals/chain")
local Budget=require("nw/trail_budget")
local function near(a,b) return math.abs(a-b)<1e-7 end
local chord={arc_=1,short_=.6,long_=1.2}
for _,size in ipairs({1,1.6,math.sqrt(5)}) do
    for _,length in ipairs({.003,.6,1.72,2.3,3.15,3.45,4,6,13,60}) do
        local n,prefix,ratio,base=Chain.span(length,size)
        assert(n==math.max(1,math.floor(length/(C.section*size)+.5)))
        assert(ratio>=.75 and ratio<=1.35)
        assert(near(chord[prefix]*n*ratio*base*C.chord_pixels/C.pixels_per_unit,length))
    end
end

local s={x=3,y=.75,z=-2,dx=0,dy=0,dz=6,hop=2,size=1,hit=true}
local function poses(age)
    local t={}
    Chain.frame(s,age,0,math.rad(35),function(id,kind,clip,pose,x,y,z,scale,brightness,alpha,optional)
        t[id]={kind=kind,clip=clip,pose=pose,x=x,y=y,z=z,scale=scale,alpha=alpha,optional=optional}
    end)
    return t
end
local start=poses(0)
assert(start.arc1.clip=="arc_0" and start.arc3 and not start.arc4)
assert(start.arc1.z==-1 and start.arc3.z==3 and start.net.z==4 and start.flare.z==4)
assert(start.net.pose%2~=poses(1/30).net.pose%2)
assert(start.filament.z~=poses(.08).filament.z,"released flecks should drift")
assert(poses(.15).echo1.pose%5==3 and not poses(.15).arc1)
assert(poses(.38).echo1.alpha<poses(.17).echo1.alpha and not poses(.43).echo1)
assert(poses(.69).scorch and not next(poses(.89)))
s.size=.1;assert(poses(0).net.scale==start.net.scale)
s.size=5;assert(near(poses(0).net.scale,start.net.scale*math.sqrt(5)))
s.size=1;s.hit=false
for _,age in ipairs({0,.1,.15,.21,.61}) do
    for _,p in pairs(poses(age)) do
        assert(p.kind=="arc" or p.kind=="echo" or p.kind=="seam","empty hop emitted a contact effect")
    end
end
s.hit=true;s.backfire=true
assert(poses(0).arc1.kind=="hook" and poses(0).arc1.pose%5==4)
s.dz=0;assert(not poses(0).arc1 and poses(0).net)
s.dz=6;s.backfire=false

local time,ambient,dedicated=0,1,false
local active,created,worldCallbacks=0,{},{}
local noop=function() end
TheNet={IsDedicated=function() return dedicated end}
GetTime=function() return time end
ANIM_ORIENTATION={BillBoard=1,OnGround=2}
BLENDMODE={Additive=43}
EnvelopeManager={AddVector2Envelope=noop,AddColourEnvelope=noop}
resolvefilepath=function(path) return path end
TheWorld={ismastersim=false,components={ambientlighting={GetVisualAmbientValue=function() return ambient end}}}
function TheWorld:ListenForEvent(_,fn) worldCallbacks[fn]=true end
function TheWorld:RemoveEventCallback(_,fn) worldCallbacks[fn]=nil end
function TheWorld:IsValid() return true end
function TheWorld:DoPeriodicTask(_,fn)
    self.tick=fn
    return {Cancel=function() self.tick=nil end}
end
CreateEntity=function()
    local e={entity={},valid=true,Transform={},AnimState={}}
    active=active+1;created[#created+1]=e
    function e:IsValid() return self.valid end
    function e:Remove() assert(self.valid);self.valid=false;active=active-1 end
    e.AddTag=noop
    e.entity.AddTransform=noop;e.entity.SetCanSleep=noop;e.entity.AddAnimState=noop
    e.Transform.SetPosition=function(_,x,y,z) e.x,e.y,e.z=x,y,z end
    for _,fn in ipairs({"SetBank","SetBuild","SetFinalOffset","SetScale","Pause",
        "SetLightOverride","SetBloomEffectHandle"}) do e.AnimState[fn]=noop end
    e.AnimState.PlayAnimation=function(_,clip) e.clip=clip end
    e.AnimState.SetTime=function(_,t) e.pose=math.floor(t*30) end
    e.AnimState.SetMultColour=function(_,r,g,b,a) e.red,e.green,e.blue,e.alpha=r,g,b,a end
    e.AnimState.SetAddColour=function(_,r,g,b,a) e.add={r,g,b,a} end
    e.AnimState.SetScale=function(_,x,y) assert(x==y);e.scale=x end
    e.AnimState.SetOrientation=function(_,o) e.orientation=o end
    e.entity.AddVFXEffect=function()
        local effect={}
        for _,fn in ipairs({"InitEmitters","SetMaxNumParticles","SetMaxLifetime","SetUVFrameSize",
            "SetSortOrder","SetSortOffset","SetRadius","SetFollowEmitter","SetScaleEnvelope","SetColourEnvelope"}) do
            effect[fn]=noop
        end
        effect.SetBlendMode=function(_,_,mode) assert(mode==BLENDMODE.Additive) end
        effect.EnableBloomPass=function(_,_,on) assert(on) end
        effect.SetRenderResources=function(_,_,texture,shader)
            assert(texture=="fx/nw_chain_glow.tex" and shader=="shaders/vfx_particle_add.ksh")
        end
        effect.ClearAllParticles=function() e.lit=false end
        effect.AddParticleUV=function() e.lit=true end
        e.VFXEffect=effect
        return effect
    end
    return e
end
SpawnPrefab=function(name) assert(name=="nw_chain_glow");return Chain.make_glow() end
local function value(v) return {value=function() return v end} end
local target={valid=true,x=3,Transform={},IsValid=function(self) return self.valid end}
target.Transform.GetWorldPosition=function() return target.x,0,4 end
local inst={GUID=42,_nw_trail_userid=value("me"),_chain_size=value(1),_chain_step=value(Chain.encode(2,true,false)),
    _dx=value(0),_dy=value(0),_dz=value(6),_contact=value(target),
    Transform={GetWorldPosition=function() return 3,.75,-2 end}}
local function find(clip)
    for _,e in ipairs(created) do if e.valid and e.clip==clip then return e end end
end

dedicated=true
assert(not Chain.attach(inst) and active==0 and not next(worldCallbacks))
dedicated=false
local view=Chain.view(inst)
ambient=0
Chain.draw(view,s,0)
assert(view.parts.arc1.fx.alpha==0 and not view.parts.flare.fx.lit)
ThePlayer={userid="me",IsValid=function() return true end,components={playervision={HasNightVision=function() return true end}}}
Chain.draw(view,s,0)
assert(view.parts.arc1.fx.alpha==1 and view.parts.flare.fx.lit)
assert(view.parts.scorch.fx.orientation==ANIM_ORIENTATION.OnGround)
ThePlayer=nil;time=.01;Chain.draw(view,s,.01)
time=.22;Chain.draw(view,s,.22)
assert(view.parts.scorch.fx.alpha==0 and not view.parts.flare)
Chain.clear(view)
assert(active==0 and not TheWorld._nw_trail_budget and not next(worldCallbacks))

ambient=1
-- The autumn LUT turns the sheet's neutral highlights yellow. Check that
-- the aged thread gets a distinct, darker violet while the scorch is untinted.
TheWorld.state={isday=true,isautumn=true}
Chain.draw(view,s,.11)
local arc,echo,scorch=view.parts.arc1.fx,view.parts.echo1.fx,view.parts.scorch.fx
assert(arc.blue>arc.red and arc.red>arc.green and echo.green<arc.green)
assert(echo.blue>echo.red and echo.red>echo.green and echo.add[3]>0)
assert(scorch.red==1 and scorch.green==1 and scorch.blue==1 and not scorch.add)
local warm=arc.green
TheWorld.state.isautumn=false
Chain.draw(view,s,.11)
assert(arc.green>warm)
Chain.clear(view)
ambient=0
Chain.draw(view,s,.12)
assert(view.parts.echo1.fx.alpha==0 and view.parts.echo1.fx.add[3]==0)
Chain.clear(view)
ambient=1

-- Use an off-centre pinhole camera, where interpolating world coordinates
-- directly would miss the projected midpoint. Rotate and zoom without
-- changing the actual span and measure the compiled chord in screen pixels.
local test={x=-1,y=.75,z=-4,dx=5,dy=1.3,dz=8,hop=2,size=1,hit=true}
local zoom,calls=600,0
TheCamera={heading=0,pitch=35,GetRightVec=function() error("target heading is not the current camera basis") end}
local function screen(x,y,z)
    local h,p=math.rad(TheCamera.heading),math.rad(TheCamera.pitch)
    local right,down=z*math.cos(h)-x*math.sin(h),x*math.cos(h)+z*math.sin(h)
    local k=zoom/(14-down*math.cos(p)-y*math.sin(p))
    return 640+k*right,360+k*(y*math.cos(p)-down*math.sin(p)),k
end
TheSim={GetScreenPos=function(_,x,y,z) calls=calls+1;return screen(x,y,z) end}
for _,heading in ipairs({0,35,120,255}) do
    TheCamera.heading=heading
    for _,focal in ipairs({260,800}) do
        zoom,calls=focal,0
        Chain.draw(view,test,.11)
        assert(calls==4,"projection cost must be independent of section count")
        local x,y,a=screen(test.x,test.y,test.z)
        local ex,ey,b=screen(test.x+test.dx,test.y+test.dy,test.z+test.dz)
        local dx,dy=ex-x,y-ey
        local pixels=math.sqrt(dx*dx+dy*dy)
        local n=math.max(1,math.floor(pixels*2/((a+b)*C.section)+.5))
        assert(view.parts["arc"..n] and not view.parts["arc"..(n+1)])
        for i=1,n do
            local fx=view.parts["arc"..i].fx
            local px,py,ppu=screen(fx.x,fx.y,fx.z)
            local u=(i-.5)/n
            assert(near(px,x+dx*u) and near(py,y-dy*u),"wrong perspective centre")
            local prefix,dir=fx.clip:match("^(%a+_)(%d+)$")
            local angle=tonumber(dir)*2*math.pi/C.directions
            assert(near(ppu*fx.scale*C.section*chord[prefix],pixels/n),"incorrect pixel length")
            assert((math.cos(angle)*dx+math.sin(angle)*dy)/pixels>=math.cos(math.pi/C.directions)-1e-7,
                "world up must be negative animation Y")
            if i<n then
                local seam=view.parts["seam"..i].fx
                local jx,jy=screen(seam.x,seam.y,seam.z)
                assert(near(jx,x+dx*i/n) and near(jy,y-dy*i/n))
            end
        end
    end
end
calls=0
Chain.draw(view,test,.5)
assert(calls==0,"scorch-only frame should not probe the camera")
TheSim.GetScreenPos=function() return 1,1 end
TheCamera.heading=0
Chain.draw(view,s,.02)
assert(view.parts.arc3 and view.parts.arc1.fx.clip=="arc_0","invalid ruler did not fall back")
TheSim.GetScreenPos=function(_,x,y,z) return 5+100*z,5+y end
test.dx,test.dy,test.dz=0,0,.001
Chain.draw(view,test,.02)
assert(not view.parts.arc1 and view.parts.net,"subpixel spans keep their actual contact")
Chain.clear(view)
TheCamera=nil;TheSim=nil

Budget.configure(100)
local reserve={}
for i=1,75 do reserve[i]={};Budget.track(reserve[i],time,noop) end
Chain.draw(view,s,0)
assert(view.parts.net.fx and view.parts.arc1.fx and view.parts.flare.fx and not view.parts.sparks.fx)
assert(TheWorld._nw_trail_budget.count==75)
Chain.clear(view)
for _,part in ipairs(reserve) do Budget.remove(part) end
assert(active==0 and not next(worldCallbacks))

local v=Chain.attach(inst)
v.refresh()
target.x=3.2;time=.25;v.refresh()
assert(find("shock").x==3.2 and find("scorch").x==3)
target.valid=false;v.refresh()
assert(find("shock").x==3,"lost target retains actual impact")
time=.44;v.detach()
assert(active>0 and TheWorld.tick and TheWorld._nw_trail_budget)
time=1.21;TheWorld.tick()
assert(active==0 and not TheWorld.tick and not TheWorld._nw_trail_budget and not next(worldCallbacks))
TheWorld.ismastersim=true
v=Chain.attach(inst);v.refresh();v.detach()
assert(active==0 and not next(worldCallbacks),"host cancellation leaked a view")
TheWorld.ismastersim=false
v=Chain.attach(inst);v.detach()
assert(active==0 and not next(worldCallbacks),"unpositioned replica spawned a chord")
-- Removal may reach a replica in the very same frame as the hop or after
-- the flash but before the end of contact. No access to dead netvars.
local function count(name,pose)
    local n=0
    for _,e in ipairs(created) do
        if e.valid and e.clip==name and (not pose or e.pose%5==pose) then n=n+1 end
    end
    return n
end
for _,delay in ipairs({0,.05,.16}) do
    local start=time
    v=Chain.attach(inst);v.refresh()
    time=start+delay;v.detach()
    local old=inst._nw_trail_userid
    inst._nw_trail_userid={value=function() error("read removed proxy") end}
    time=start+.22;TheWorld.tick()
    assert(count("arc_0",3)==3 and find("scorch") and not find("shock"))
    assert(TheWorld._nw_trail_budget and TheWorld._nw_trail_budget.count>=4)
    time=start+.5;TheWorld.tick()
    assert(not find("arc_0") and active==1)
    time=start+.9;TheWorld.tick()
    assert(active==0 and not TheWorld.tick and not next(worldCallbacks))
    inst._nw_trail_userid=old
end
v=Chain.attach(inst);v.refresh()
local callbacks={}
for fn in pairs(worldCallbacks) do callbacks[#callbacks+1]=fn end
for _,fn in ipairs(callbacks) do fn() end
assert(active==0 and not next(worldCallbacks) and not TheWorld._nw_trail_budget)
