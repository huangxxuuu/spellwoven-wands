-- Drive the same position sampler, particle ages and budget used by the client.
-- Only the native drawing calls and game clock are replaced here.
FRAMES=1/30
local now,x,y,z,visible,ambient,night=0,0,1.2,0,true,1,false
local function noop() end
GetTime=function() return now end
TheCamera={heading=0,pitch=35}
TheNet={IsDedicated=function() return false end}
TheSim={GetTickTime=function() return FRAMES end,GetLightAtPoint=function(_,px) return px<0 and .08 or 0 end}
ThePlayer={userid="me",IsValid=function() return true end,
    components={playervision={HasNightVision=function() return night end}}}
TheWorld={components={ambientlighting={GetVisualAmbientValue=function() return ambient end}}}
local C=require("nw/constants/visuals/arrow_vfx")
local particles=require("nw/arrow_particles")
local budget=require("nw/trail_budget")
local emitter=require("nw/pixel_trail_emitter")(C)
local trail=require("nw/pixel_trail")(C,emitter,particles.scatter,particles.density,particles.drift)
local s,step,world_remove,stopped
EmitterManager={AddEmitter=function(_,fx,_,fn) assert(fx==s.fx);step=fn end}
emitter.start=function(state)
    s=state
    return {
        ListenForEvent=function(self,_,fn,source)
            if source==TheWorld then world_remove=fn else self.remove=fn end
        end,
        Remove=function(self) self.remove() end,
    }
end
emitter.stop=function() stopped=true end
emitter.move=function(state,scale) state.scale=scale end
emitter.add=noop
emitter.redraw=noop
emitter.refresh=function(_,p,level) p.level=level end

local shot={GUID=641,
    _size={value=function() return .1 end},
    _nw_trail_userid={value=function() return "me" end},
    _visual={Transform={GetWorldPosition=function() return x,y,z end},
        entity={IsVisible=function() return visible end}},
    ListenForEvent=function(self,event,fn) assert(event=="onremove");self.remove=fn end}
local function move(dx,dz,ticks)
    now=now+FRAMES*(ticks or 1)
    x,z=x+dx,z+dz
    step()
end
local function count() return TheWorld._nw_trail_budget and TheWorld._nw_trail_budget.count or 0 end
local function near(a,b) return math.abs(a-b)<1e-6 end

trail.attach(shot)
assert(s.scale==1 and count()==0)
move(.02,0)
move(.01,0,0)
move(.04,0)
assert(near(s.carry,.07-C.inner.spacing),"repeated timestamps must not consume movement or spacing")
local first,chip
for _,p in ipairs(s.parts) do
    if p.u then first=p else chip=p end
end
assert(first and near(first.x,C.inner.spacing) and first.level==0 and chip)
local px,pz=chip.x,chip.z
move(.65,0)
local before=#s.parts
move(.62,.24)
assert(s.curve and #s.parts>before and chip.x==px and chip.z==pz,"turns must leave scattered points behind")
assert(count()==#s.parts)
local function no_bridge(dx,ticks)
    local old=now
    move(dx,0,ticks)
    for _,p in ipairs(s.parts) do assert(p.frame<=old,"invalid segment drew particles") end
end
no_bridge(40)
visible=false
no_bridge(.3)
visible=true
no_bridge(.3)
no_bridge(.8,7)
assert(s.carry==0)
move(.5,0)
for _,p in ipairs(s.parts) do
    if p.frame==now then assert(p.x>=x-.5-1e-6,"old and new paths were bridged") end
end
shot.remove()
assert(count()>0 and not stopped,"despawning a shot erased living particles")
move(0,0,24)
assert(stopped and not TheWorld._nw_trail_budget)

-- No cast fan on becoming visible halfway along an unobserved flight.
local function fan(skipped)
    local n=0
    particles.scatter({skipped=skipped},shot.GUID,1,0,0,.1,function(_,u)
        if u==0 then n=n+1 end
    end)
    return n
end
assert(fan(false)>0 and fan(true)==0)

-- Follow an entire stationary stroke into the drifting channel, including
-- two adjacent points that were originally deposited on opposite ticks.
x,y,z,stopped=0,1.2,0,false
trail.attach(shot)
local marks,launched={},now
for i=1,4 do
    move(25*FRAMES,0)
    for _,p in ipairs(s.parts) do
        if p.frame==now and p.u then
            assert(p.vx==0 and p.vy==0 and p.vz==0 and near(p.y,y))
            marks[#marks+1]={p=p,at=p.distance,record=p._trail_record,expires=p.expires,phase=p.phase}
        end
    end
end
assert(#marks>50 and s.parts[1].distance and near(marks[1].at,C.inner.spacing))
shot.remove()
local edge=marks[1].p
move(0,0)
assert(edge.phase==marks[1].phase+emitter.drift_offset and not edge.u and not edge.distance)
assert(marks[#marks].p.distance,"youngest points must still be straight")
move(0,0,4)
local lo,hi,turns,previous=0,0,0
for _,m in ipairs(marks) do
    local p=m.p
    assert(p.phase==m.phase+emitter.drift_offset and m.record==p._trail_record and near(p.expires,m.expires))
    local vx,vy,vz=particles.drift(shot.GUID,m.at,1,C.inner.drift,1,0,0,C.inner.spacing)
    local drag=C.inner.drift.drag
    local k=FRAMES*(1-drag)^((p.frame-launched-m.at/25)/FRAMES)
    assert(near(p.vx,vx*k) and near(p.vy,vy*k) and near(p.vz,vz*k))
    local age=now-launched-m.at/25-C.inner.drift.delay
    local function travel(dt) return (1-(1-drag)^(dt/FRAMES))/drag end
    assert(near(p.y+p.vy*travel(now-p.born),1.2+travel(age)*FRAMES*vy),"lost sub-frame drift at a tick boundary")
    lo,hi=math.min(lo,vy),math.max(hi,vy)
    if previous then
        assert(math.abs(vy-previous)<.65,"neighbouring points scattered independently")
        if previous*vy<0 then turns=turns+1 end
    end
    previous=vy
end
assert(lo<0 and hi>0 and turns>0,"the whole line moved as a rigid object")
-- A surviving dot and at least two holes occur locally, even among
-- neighbours born in the same tick. No replacement particles are spawned.
local function survivors(age)
    local n=0
    for i=1,14 do if marks[i].expires>marks[i].p.frame+age then n=n+1 end end
    return n
end
assert(survivors(.2)==14 and survivors(.34)<14 and survivors(.34)>3)
assert(survivors(.63)>0 and survivors(.63)<=3 and survivors(.78)==0)
assert(count()==#s.parts)
move(0,0,24)
assert(stopped and count()==0)

-- Project a horizontal trail at the same age in profile. The variation in
-- speed should be enough to turn part of a stroke nearly upright, without
-- opening a gap in the middle of the turn or throwing out single outliers.
local settings = C.inner.drift
local travel = FRAMES * (1 - (1 - settings.drag)^6) / settings.drag
local lastx,lasty,run,longest,fast,slow = nil,nil,0,0,0,math.huge
for i=1,220 do
    local distance = i * C.inner.spacing
    local vx,vy,vz = particles.drift(shot.GUID,distance,1,settings,1,0,0,C.inner.spacing)
    local speed = math.sqrt(vx*vx + vy*vy + vz*vz)
    fast,slow = math.max(fast,speed),math.min(slow,speed)
    local px,py = distance + vx * travel, vy * travel
    if lastx then
        local dx,dy = px-lastx,py-lasty
        assert(dx*dx + dy*dy < (C.inner.spacing * 3)^2,"drifting neighbours disconnected")
        run = math.abs(dx) < .25*math.abs(dy) and run+1 or 0
        longest = math.max(longest,run)
    end
    lastx,lasty = px,py
end
assert(longest>=2 and fast>3*slow,"missing steep turns or local velocity differences")

-- Individual samples of a single shot can straddle the edge of a light.
x,z,ambient,stopped=-.5,0,0,false
trail.attach(shot)
move(1,0)
local dark,bright=0,0
for _,p in ipairs(s.parts) do
    if p.u then
        if p.x<0 then assert(p.level==0);bright=bright+1
        else assert(p.level==emitter.levels);dark=dark+1 end
    end
end
assert(bright>0 and dark>0)
night=true
move(0,0)
for _,p in ipairs(s.parts) do assert(p.level==0) end
night=false
move(0,0)
move(0,0,3)
local fading=0
for _,p in ipairs(s.parts) do
    if p.phase>=emitter.drift_offset and p.phase<emitter.outer and p.x>.2 then
        assert(p.level>0 and p.level<emitter.levels)
        fading=fading+1
    end
end
assert(fading>0)
move(0,0,3)
for _,p in ipairs(s.parts) do
    if p.phase>=emitter.drift_offset and p.phase<emitter.outer and p.x>.2 then assert(p.level==emitter.levels) end
end
world_remove()
assert(stopped and not TheWorld._nw_trail_budget)

-- Under load the arrow should keep drawing its leading line within its share.
budget.configure(100)
TheWorld._nw_elemental_flights={shots={1,2,3,4,5,6,7,8,9}}
assert(budget.ceiling(shot)==100 and budget.ceiling(nil)==75)
ambient,stopped=1,false
trail.attach(shot)
for i=1,24 do
    move(25*FRAMES,0)
    assert(count()<=11 and count()>0)
    assert(s.parts[#s.parts].frame==now)
    for _,p in ipairs(s.parts) do
        assert(p.u and p.phase==emitter.compact and near(p.rotation,-90),"low budget must leave aligned strokes")
    end
end
world_remove()
assert(stopped and count()==0)
TheNet.IsDedicated=function() return true end
require("nw/arrow_vfx").attach({})
assert(count()==0)
