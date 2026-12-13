-- Run the live controller against world-space VFX calls.
-- No spell executor or target lookup is present in this fixture.
FRAMES, DEGREES = 1/30, math.pi/180
ANIM_ORIENTATION, LAYER_BACKGROUND, BLENDMODE = {BillBoard=1,OnGround=2}, 3, {Premultiplied=4}
local now, ambient, night, dedicated, id = 0, 1, false, false, 0
local tasks, updates, live, births, factories = {}, {}, {}, {}, {}
local function noop() end
local function net(v) return {v=v,value=function(self) return self.v end} end
local function active()
    local n=0
    for _ in pairs(live) do n=n+1 end
    return n
end
local function near(a,b) return math.abs(a-b)<.00001 end
function CreateEntity()
    id=id+1
    local e={GUID=id,entity={},Transform={},AnimState={},events={},x=0,y=0,z=0}
    live[e]=true
    e.entity.AddTransform,e.entity.AddAnimState,e.entity.SetCanSleep=noop,noop,noop
    e.entity.IsVisible=function() return not e.hidden end
    e.entity.AddVFXEffect=function()
        local effect=setmetatable({uv={},textures={}}, {__index=function() return noop end})
        e.VFXEffect=effect
        function effect:InitEmitters(n) assert(n>=2);self.channels=n end
        function effect:SetFollowEmitter(i,v) assert(not v or i>=2) end
        function effect:SetRenderResources(i,path) self.textures[i]=path end
        function effect:SetUVFrameSize(i,u,v) assert(v==1);self.uv[i]=u end
        function effect:SetScaleEnvelope(i,name) if i==0 then self.envelope=name end end
        function effect:SetMaxLifetime(i,time) if i==0 then self.maxlife=time end end
        function effect:AddRotatingParticleUV(i,life,x,y,z,vx,vy,vz,angle,spin,u,v)
            assert(life>0 and (i>=0 and i<self.channels) and (u==0 or u%self.uv[i]==0) and u<1 and v==0)
            assert(i~=0 or life<=self.maxlife+.000001)
            births[#births+1]={x=x+e.x,y=y+e.y,z=z+e.z,phase=i,uv=u,angle=angle,path=self.textures[i],
                bank=self,vy=vy,life=life}
        end
        function effect:AddRotatingParticle(i,life,x,y,z,vx,vy,vz,angle,spin)
            self:AddRotatingParticleUV(i,life,x,y,z,vx,vy,vz,angle,spin,0,0)
        end
        function effect:FastForward(i,dt) assert(dt>0) end
        return effect
    end
    e.Transform.SetPosition=function(_,x,y,z) e.x,e.y,e.z=x,y,z end
    e.Transform.GetWorldPosition=function() return e.x,e.y,e.z end
    e.Transform.GetRotation=function() return 0 end
    e.Transform.SetRotation=function(_,r) e.angle=r end
    e.Transform.SetScale=function(_,k) e.scale=k end
    local a=e.AnimState
    e.mask={}
    a.HideSymbol=function(_,symbol) e.mask[symbol]=true end
    a.ShowSymbol=function(_,symbol) e.mask[symbol]=nil end
    a.SetBank=function(_,v) e.bank=v end
    a.SetBuild,a.SetFinalOffset,a.SetDeltaTimeMultiplier=noop,noop,noop
    a.SetSortWorldOffset,a.SetSortOrder,a.SetSymbolMultColour=noop,noop,noop
    a.SetLightOverride=function(_,n) e.light=n end
    a.SetOrientation=function(_,v) e.orientation=v end
    a.SetLayer=function(_,v) e.layer=v end
    a.SetMultColour=function(_,r,g,b,alpha) e.r,e.g,e.b,e.alpha=r,g,b,alpha end
    a.SetScale=function(_,w,h) e.width,e.height=w,h end
    a.SetSymbolBloom=function(_,symbol) e.bloom=symbol end
    a.ClearSymbolBloom=function() e.bloom=nil end
    a.PlayAnimation=function(_,name) assert(name~="shadow");e.clip=name end
    a.Pause=noop
    a.SetTime=function(_,t) e.pose=t end
    e.AddTag=noop
    function e:Hide() self.hidden=true end
    function e:Show() self.hidden=false end
    function e:ListenForEvent(name,fn,source)
        local events=(source or self).events
        events[name]=events[name] or {}
        events[name][fn]=self
    end
    function e:RemoveEventCallback(name,fn)
        if self.events[name] then self.events[name][fn]=nil end
    end
    function e:IsValid() return live[self] end
    function e:Remove()
        if not live[self] then return end
        local list={}
        for fn,owner in pairs(self.events.onremove or {}) do list[fn]=owner end
        for fn,owner in pairs(list) do if live[owner] then fn(self) end end
        live[self],updates[self]=nil,nil
    end
    function e:DoPeriodicTask(_,fn)
        tasks[fn]=self
        return {Cancel=function() tasks[fn]=nil end}
    end
    return e
end
local function step(n)
    now=now+FRAMES*(n or 1)
    for fn,owner in pairs(tasks) do if live[owner] then fn(owner) end end
    for fx,fn in pairs(updates) do if live[fx] then fn() end end
end
TheSim={GetTickTime=function() return FRAMES end,
    GetLightAtPoint=function(_,x) return x<0 and .1 or 0 end,
    GetScreenPos=function(_,x,y,z) return x*50,y*50+z*25 end,
    FindEntities=function() error("visual renderer searched for targets") end}
TheWorld=CreateEntity()
TheWorld.ismastersim=false
TheWorld.components={ambientlighting={GetVisualAmbientValue=function() return ambient end}}
TheNet={IsDedicated=function() return dedicated end}
ThePlayer=CreateEntity()
ThePlayer.userid="mine"
ThePlayer.components={playervision={HasNightVision=function() return night end}}
TheCamera={heading=0,pitch=35,GetRightVec=function() return {x=1,z=0} end}
GetTime=function() return now end
resolvefilepath=function(path) return path end
EnvelopeManager={AddColourEnvelope=noop,AddVector2Envelope=noop}
EmitterManager={AddEmitter=function(_,fx,_,fn) updates[fx]=fn end}
Asset=function() return {} end
Prefab=function(key,fn) factories[key]=fn;return key end
SpawnPrefab=function(key)
    assert(not dedicated and factories[key],key)
    return factories[key]()
end
local VFX=require("nw/flight_vfx")
local Budget=require("nw/trail_budget")
local assets,deps={},{}
assert(#VFX.prefabs(assets,deps)==#VFX.list and #assets==#VFX.list+2 and #deps==#VFX.list)
local function launch(C,scale)
    local e=CreateEntity()
    e._visual=CreateEntity()
    e._nw_trail_userid=net("mine")
    e._nw_fx_stage,e._size,e._launch_heading=net(1),net(scale or 1),net(4)
    VFX.attach(e,C.id)
    return e,e._visual
end
local function finish(e)
    e._visual:Remove()
    e:Remove()
end
local function clean()
    assert(not TheWorld._nw_trail_budget and not TheWorld._nw_flight_ornaments)
    assert(not TheWorld._nw_elemental_flights and not next(updates) and not next(tasks))
    assert(active()==2,"stranded effect entity")
end
for _,C in ipairs(VFX.list) do
    local e,v=launch(C,.1)
    local started=active()
    VFX.attach(e,C.id)
    assert(active()==started and v.bank==(C.head_bank or C.bank))
    births={}
    v.Transform:SetPosition(180,1.25,100)
    step(0)
    assert((#births==0 or C.path) and e._nw_elemental_flight.direction==0)
    if C.id=="scatter" then
        assert(v.mask.tail_root, "no trailing stroke before displacement")
        local flashes=TheWorld._nw_flight_ornaments.items
        assert(#flashes==1 and flashes[1].fx.clip=="muzzle_flash" and flashes[1].fx.x==180)
        step(0);assert(#flashes==1,"no duplicate flash on a repeated post-update")
    end
    v.y=1.75
    step()
    assert(#births==0 or C.path)
    for n=1,10 do v.x=v.x+.58;step() end
    local primary=false
    for _,p in ipairs(births) do if p.path==C.tail.texture then primary=true end end
    assert(primary,C.id)
    if C.id=="scatter" then assert(not v.mask.tail_root) end
    if C.id=="fire" then
        local smoke=false
        for _,o in ipairs(births) do
            if o.path=="fx/smoke.tex" then
                assert(o.vy>0 and o.phase>=2)
                smoke=true
            end
        end
        assert(smoke,"hot puffs must be followed by non-emissive smoke")
    end
    for _,p in ipairs(births) do assert(p.x>179 and p.x<187) end
    if C.staged then
        for stage=2,3 do
            e._nw_fx_stage.v=stage;step()
            assert(v.clip==C.id.."_"..stage.."_dir_0" and v.bloom==C.core)
        end
    end
    v.z=v.z+.58;step()
    assert(e._nw_elemental_flight.direction==96)
    local n=#births
    local seen={}
    for p in pairs(TheWorld._nw_trail_budget.parts) do seen[p]=true end
    v.x=33;step()
    if C.id=="scatter" then assert(v.mask.tail_root, "teleports do not draw a join") end
    v.hidden=true;v.x=34;step()
    v.hidden=false;v.x=35;step()
    v.x=36;step(7)
    assert(e._nw_elemental_flight.direction==96)
    if C.tail.tile_at or C.path then
        -- Relighting or changing the UV of a previously deposited stroke
        -- replays its native channel, without emitting at the teleport.
        for i=n+1,#births do assert(C.path and births[i].phase==2 or births[i].x>179 and births[i].x<187) end
        for p in pairs(TheWorld._nw_trail_budget and TheWorld._nw_trail_budget.parts or {}) do assert(seen[p] or C.path and p.layer.follow) end
    else assert(#births==n) end
    n=#births
    e._size.v=2.5
    v.x=37.5;step()
    v.x=39;step()
    assert(#births>n and e._nw_elemental_flight.direction==0,C.id)
    ambient=0;step();step(3)
    assert(near(v.alpha,.5) or C.light_cutoff and v.alpha==0)
    step(3);assert(v.alpha==0 and not v.bloom)
    night=true;step();assert(v.alpha==1 and v.bloom==C.core)
    night,ambient=false,1
    finish(e)
    step(50)
    clean()
end
-- On a crowded client each trail gets a chance to draw a primary stroke.
TheWorld.ismastersim=true
Budget.configure(100)
local shots={}
for i=1,40 do shots[i]=launch(VFX.by_id.gust) end
births={}
for _,e in ipairs(shots) do e._visual.x=2.5 end
step()
assert(#births==80 and TheWorld._nw_trail_budget.count==80)
for _,p in ipairs(births) do assert(p.phase==0) end
for _,e in ipairs(shots) do finish(e) end
step(50)
clean()
-- The glass disc reserves two reflection slots and emits both edges together.
shots={}
for i=1,12 do shots[i]=launch(VFX.by_id.glass_disc) end
births={}
for _,e in ipairs(shots) do e._visual.x=2.5 end
step()
local edges={}
for _,p in ipairs(births) do
    if p.path=="fx/pixel.tex" then
        local n=edges[p.bank] or 0
        edges[p.bank]=n+1
    end
end
local banks=0
for _,n in pairs(edges) do assert(n>0 and n%2==0);banks=banks+1 end
assert(banks==12 and TheWorld._nw_trail_budget.count<=100)
for _,e in ipairs(shots) do finish(e) end
step(50)
clean()
-- Three sets of four stars: use the real spiral motor rather than a
-- constant step. Check that each head receives a stroke even through a
-- speed change, and no part is manufactured for stationary coordinates.
local function crowded_star()
    local Flight=require("nw/flight")
    local card=require("nw/definitions").spells.star_vortex
    local motor={Transform={SetRotation=noop},Physics={SetMotorVel=noop}}
    local samples, shot={},{}
    for i=1,12 do
        local angle=math.rad(card.angles[(i-1)%4+1])
        local e=launch(VFX.by_id.star_vortex)
        local s={p={id=card.id,flags=card.innate},x=0,z=0,age=0,speed=card.speed,
            dx=math.cos(angle),dz=math.sin(angle),entity=e}
        Flight.reset(s,s.dx,s.dz)
        shot[i]=s
    end
    local frames=math.floor(card.lifetime/FRAMES)
    for i=1,frames do
        births={}
        for _,s in ipairs(shot) do
            s.age=s.age+FRAMES
            local speed=s.motor_speed or math.sqrt(s.vx*s.vx+s.vz*s.vz)
            s.x,s.z=s.x+s.dx*speed*FRAMES,s.z+s.dz*speed*FRAMES
            s.entity._visual.Transform:SetPosition(s.x,1.2,s.z)
            assert(Flight.steer(motor,s,FRAMES))
        end
        step()
        for _,p in ipairs(births) do
            if p.phase==0 then
                local h=samples[p.bank] or {first=i,count=0}
                assert(i-(h.last or i)<=5,"a crowded spiral lost more than 0.16 s of its ribbon")
                h.last,h.count=i,h.count+1
                samples[p.bank]=h
            end
        end
        assert(TheWorld._nw_trail_budget.count<=100)
    end
    local n=0
    for _,h in pairs(samples) do
        assert(h.first<=2 and h.last>=frames-4 and h.count>20)
        n=n+1
    end
    assert(n==12,"the low-budget client must retain all twelve independent ribbons")
    for _,s in ipairs(shot) do finish(s.entity) end
    step(50)
    clean()
end
crowded_star()
-- Twelve high-voltage orbs each retain an independent, animated main
-- stroke when the client can afford one hundred simultaneous marks.
local function crowded_orbs()
    local shots,seen={},{}
    for i=1,12 do
        shots[i]=launch(VFX.by_id.tri_electric)
        local f=shots[i]._nw_elemental_flight
        seen[f.phase]=true
    end
    local n=0
    for _ in pairs(seen) do n=n+1 end
    assert(n==3,"the three phases should not lock together")
    local tiles={}
    for frame=1,20 do
        births={}
        for _,e in ipairs(shots) do e._visual.x=e._visual.x+13*FRAMES end
        step()
        local latest={}
        for _,p in ipairs(births) do
            if p.phase==0 then
                tiles[p.uv]=true
                latest[p.bank]=math.max(p.x,latest[p.bank] or -math.huge)
            end
        end
        local count=0
        for _,x in pairs(latest) do
            count=count+1
            assert(x>=frame*13*FRAMES-.62,"missing current orb stroke")
        end
        assert(count==12 and TheWorld._nw_trail_budget.count<=100)
    end
    for i=0,3 do assert(tiles[i/4],"unseen electric fade tile") end
    for _,e in ipairs(shots) do finish(e) end
    step(50);clean()
end
crowded_orbs()
-- Nine simultaneous short wedges, including first-tick light strokes, must
-- share the low budget without dropping any head or stranding late dashes.
shots={}
for i=1,9 do shots[i]=launch(VFX.by_id.scatter) end
assert(#TheWorld._nw_flight_ornaments.items==9)
for n=1,15 do
    births={}
    for i,e in ipairs(shots) do
        e._visual.x=e._visual.x+19*FRAMES
        assert(e._visual.clip=="scatter_dir_0")
    end
    step()
    local strokes={}
    for _,p in ipairs(births) do if p.phase==0 then strokes[p.bank]=true end end
    local count=0
    for _ in pairs(strokes) do count=count+1 end
    assert(count==9 and TheWorld._nw_trail_budget.count<=100)
    for _,o in ipairs(TheWorld._nw_flight_ornaments and TheWorld._nw_flight_ornaments.items or {}) do
        assert(not o.options.ground and (n<2 or o.options.anim~="muzzle_flash"))
    end
end
for _,e in ipairs(shots) do finish(e) end
assert(TheWorld._nw_trail_budget.count>0,"old points must fade after early removal")
step(6)
clean()
Budget.configure(0)
for _,C in ipairs(VFX.list) do
    local e,v=launch(C,.1)
    births={}
    for _=1,math.ceil(30/C.tail.rate) do v.x=v.x+2;step() end
    assert(births[1],C.id.." produced no primary stroke")
    local first=births[1].bank
    local original=first.envelope
    assert(original:match("_1$"))
    for _,scale in ipairs({5,7.5}) do
        e._size.v=scale
        births={}
        for j=1,3 do v.x=v.x+2;step() end
        assert(first.envelope==original,"a scale update changed older particles")
        local found
        for _,p in ipairs(births) do
            if p.bank~=first and p.bank.envelope:match("_"..scale.."$") then found=true end
        end
        assert(found,C.id.." did not pick up the replicated giant scale")
    end
    finish(e);step(50);clean()
end
-- No delayed healing ring without the confirmed recipient bit. Dirty events
-- preserve the original deferred pool, even after the proxy disappears.
local function impact(detail)
    local inst,art=CreateEntity(),CreateEntity()
    inst._size,inst._height,inst._heading,inst._nw_fx_detail=net(1),net(1.2),net(.5),net(detail)
    inst.Transform:SetPosition(42,0,17)
    for i=1,3 do VFX.impact(inst,art,VFX.by_id.heal_bolt,now,0) end
    assert(art.clip:find("heal_bolt_hit_dir_"))
    inst:Remove();art:Remove()
end
impact(0)
clean()
impact(1)
assert(TheWorld._nw_trail_budget.count==5)
step(3)
local ring=TheWorld._nw_flight_ornaments.items[1].fx
assert(ring.clip=="ring" and ring.layer==LAYER_BACKGROUND and ring.y==0 and ring.x==42 and ring.z==17)
step(50)
clean()
dedicated=true
local d=launch(VFX.list[1]);assert(not d._nw_elemental_flight)
finish(d)
dedicated=false
clean()

-- Shared world cleanup includes delayed, not yet instantiated pieces.
impact(1)
local e=launch(VFX.by_id.grow_orb)
e._visual.x=1;step()
TheWorld:Remove()
assert(not TheWorld._nw_trail_budget and not TheWorld._nw_flight_ornaments and not next(updates))
finish(e)
assert(active()==1)
print("Painted flights: remote anchors, angle/size/stage, light, load, healing and unload")
