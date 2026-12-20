RemovePhysicsColliders=function(e) e.no_terrain_collision=true end
-- Validate both prefab branches: a local elevated child, no gravity correction
-- writes, caster identity on both peers, dirty updates and explicit child cleanup.
Asset=function() end;Prefab=function(_,fn) return fn end
local dedicated=false
TheNet={IsDedicated=function() return dedicated end};TheWorld={ismastersim=false,DoPeriodicTask=function(_,_,fn) return {tick=fn,Cancel=function() end} end}
local function eventable(e)
    e.events=e.events or {};e.callbacks={}
    function e:ListenForEvent(name,fn,source)
        if source and self~=source then return source:ListenForEvent(name,fn) end
        self.callbacks[name]=self.callbacks[name] or {};self.callbacks[name][fn]=true
        self.events[name]=function(...)
            local callbacks={};for callback in pairs(self.callbacks[name]) do callbacks[#callbacks+1]=callback end
            for _,callback in ipairs(callbacks) do callback(...) end
        end
    end
    function e:RemoveEventCallback(name,fn)
        if self.callbacks[name] then self.callbacks[name][fn]=nil end
    end
    return e
end
eventable(TheWorld)
FRAMES=1/30
TheSim={GetTickTime=function() return FRAMES end}
GetTime=function() return 0 end
local id=0
CreateEntity=function()
    id=id+1
    local e=eventable({GUID=id,events={},valid=true,scale=1,entity={},Transform={},AnimState={}})
    for _,name in ipairs({"AddTransform","AddAnimState","AddNetwork","SetCanSleep","SetPristine"}) do e.entity[name]=function() end end
    e.entity.SetParent=function(_,p) e.parent=p end
    e.entity.IsVisible=function() return not e.hidden end
    e.Transform.SetPosition=function(_,x,y,z) e.x=x;e.y=y;e.z=z end
    e.Transform.GetWorldPosition=function() return e.x or 0,e.y or 0,e.z or 0 end
    e.Transform.SetScale=function(_,x) e.scale=x end
    e.Transform.GetScale=function() local s=e.scale or 1;return s,s,s end
    e.Transform.SetRotation=function(_,r) e.rotation=r end
    e.Transform.SetFourFaced=function() e.fourfaced=true end
    for _,name in ipairs({"SetBank","SetBuild","PlayAnimation","SetLightOverride","SetOrientation",
        "SetSymbolBloom","ClearSymbolBloom","SetSymbolLightOverride","HideSymbol","ShowSymbol"}) do e.AnimState[name]=function() end end
    e.AnimState.SetScale=function() end
    e.AnimState.SetBank=function(_,bank) e.bank=bank end
    e.AnimState.SetMultColour=function(_,...) e.mult={...} end
    e.AnimState.SetAddColour=function(_,...) e.add={...} end
    e.AnimState.PlayAnimation=function(_,name,loop) e.anim=name;e.loop=loop end
    e.AnimState.PushAnimation=function(_,name,loop) e.queued=name end
    e.AnimState.SetDeltaTimeMultiplier=function(_,rate) e.playback=rate end
    e.AnimState.OverrideSymbol=function(_,_,_,symbol) e.symbol=symbol end
    e.AnimState.SetOrientation=function(_,orientation) e.orientation=orientation end
    e.AnimState.SetBankAndPlayAnimation=function(_,bank,animation) e.anim=animation end
    e.AnimState.SetFrame=function() end;e.AnimState.Pause=function() end
    e.AnimState.SetTime=function(_,time) e.animtime=time end
    function e:Hide() self.hidden=true end
    function e:AddTag() end
    function e:DoPeriodicTask(_,fn) self.facestep=fn end
    e.Transform.GetRotation=function() return e.rotation or 0 end
    function e:DoTaskInTime(_,fn) fn(self) end
    function e:IsValid() return self.valid end
    function e:Remove() self.valid=false;if self.events.onremove then self.events.onremove(self) end end
    return e
end
MakeInventoryPhysics=function(e) e.Physics={SetMotorVel=function(_,s) e.speed=s end,ClearCollisionMask=function() end,
    GetVelocity=function() return e.speed or 0,0,0 end,
    SetFriction=function(_,v) e.friction=v end,SetRestitution=function(_,v) e.restitution=v end} end
local function net() return {v=0,set=function(self,v) self.v=v end,value=function(self) return self.v end} end
net_byte=net;net_float=net;net_string=net;net_ushortint=net
ANIM_ORIENTATION={OnGround=1,BillBoard=2,Default=3};TheCamera={heading=0,pitch=35};DEGREES=math.pi/180
local Arrow=require("nw/constants/visuals/arrow_vfx")
local painted=require("nw/flight_vfx")
local emitters={[Arrow.prefab]=true,nw_heavy_emitter=true}
for _,C in ipairs(painted.list) do emitters[C.prefab]=true end
local arrow_emitters,arrow_post=0,nil
SpawnPrefab=function(name)
    assert(emitters[name],name)
    local fx=CreateEntity()
    fx.prefab=name
    return fx
end
EmitterManager={AddEmitter=function(_,fx,_,update)
    assert((emitters[fx.prefab] or fx.AnimState) and type(update)=="function")
    if fx.prefab~=Arrow.prefab then return end
    arrow_emitters=arrow_emitters+1
    arrow_post=update
end}
local make=require("prefabs/nw_projectile")
local client=make();local v=client._visual
assert(client.friction==0 and client.restitution==0,"projectiles must not friction-brake or bounce on the ground")
assert(v and v.parent==client.entity and not client.Launch)
client._height:set(1.75);client._spell:set(require("nw/cards").codes.heavy)
client.events.nw_projectiledirty(client)
assert(v.y==1.75 and v.scale==1 and v.bank=="nw_heavy_orb" and v.orientation==ANIM_ORIENTATION.BillBoard)
assert(v.anim=="fly1" and v.loop and not v.DynamicShadow)
client._size:set(2.5);client.events.nw_projectiledirty(client)
assert(v.scale==2.5 and v.y==1.75,"giant must not raise flight height")
client.events.nw_projectiledirty(client);assert(v.scale==2.5,"dirty events must not multiply repeatedly")
client._size:set(1);client.events.nw_projectiledirty(client);assert(v.scale==1)
client:Remove();assert(not v:IsValid())
local attached=0
package.loaded["nw/spark_vfx_trail"]={attach=function() attached=attached+1 end}
local remote=make()
assert(not remote._visual.anim)
remote._spell:set(require("nw/cards").codes.spark)
remote._height:set(1.4)
remote.events.nw_projectiledirty(remote)
remote.events.nw_projectiledirty(remote)
assert(remote._visual.anim=="head" and remote._visual.loop and attached==1)
local added=0;package.loaded['nw/projectiles'].add=function() added=added+1 end
TheWorld.ismastersim=true;DEGREES=math.pi/180
for _,headless in ipairs({false,true}) do
    dedicated=headless
    local p=make();assert((p._visual==nil)==headless)
    p:Launch({userid="KU_caster"}, {id="arrow",damage=28,speed=20,lifetime=.8},4,5,1,0,function() end,1.6)
    assert(p._nw_trail_userid:value()=="KU_caster","caster identity must replicate on host and dedicated server")
    assert(p.y==0 and p.x==4 and p.z==5 and p.speed==20 and p._height:value()==1.6)
    if not headless then
        assert(p._visual.y==1.6 and p._visual.scale==Arrow.head_scale)
        assert(p._nw_arrow_vfx and p._nw_elemental_flight.animated_tail==false)
    end
    local default=make()
    default:Launch({}, {id="arrow",damage=28,speed=20,lifetime=.8},4,5,1,0,function() end)
    assert(default._nw_trail_userid:value()=="","neutral casters must not inherit player priority")
    assert(default._height:value()==require("nw/muzzle").default_height and default._shot.height==1.2)
    assert(default.y==0,"flight height must not lift the physical collision plane")
    if not headless then assert(default._visual.y==1.2) end
    for _,id in ipairs({"spark","spark_hit","spark_timer"}) do
        local fx=make()
        fx:Launch({}, {id=id,base="spark",damage=18,speed=17.5,lifetime=.8},4,5,1,0,function() end,1.6)
        if not headless then assert(fx._visual.anim=="head" and fx._visual.y==1.6) end
    end
end
assert(added==10 and attached==4 and arrow_emitters==2)
dedicated=false
for _,heading in ipairs({0,math.pi/2,-math.pi/2,math.pi}) do
    local hook=make()
    hook:Launch({}, {id="land_hook",damage=0,speed=20,lifetime=1},4,5,
        math.cos(heading),math.sin(heading),function() end,1.6)
    assert(math.abs(hook._launch_heading:value()-4-heading)<.00001)
    assert(hook._visual.anim=="land_hook_dir_"..require("nw/elemental_flight").direction(heading,"land_hook"))
    hook:Remove()
end
-- Spore pods now follow the ordinary projectile lifetime and burst on expiry.
local _,make_spore=assert(loadfile("mod/scripts/prefabs/nw_projectile.lua"))()
local spore=make_spore()
spore:Launch({}, {id="spore_ball",damage=15,speed=3,lifetime=3,flags={}},4,5,1,0,function() end,1.6)
assert(spore._shot.p.id=="spore_ball" and not spore._nw_break)
spore:Remove()
-- Every visible remote projectile takes its real spell-specific refresh path.
-- The lance uses a camera-facing cutout; the hoe has its own upright directions.
dedicated=false;TheWorld.ismastersim=false
-- Spell and initial heading can arrive separately, before transform rotation.
-- No wrong-facing arrow or hook may be displayed during that replication window.
local Flight=require("nw/elemental_flight")
local arrow=make()
local sim,clock=TheSim,GetTime
local time,pan=0,0
GetTime=function() return time end
TheSim={GetTickTime=function() return FRAMES end,
    GetScreenPos=function(_,x,y,z)
        -- The same Z ray projects vertically at the temporary world origin
        -- and diagonally at the actual launch point.
        if x>1 and z<0 then return pan+40*x+20*z,30*y-20*z end
        return pan+40*x,20*z+30*y
    end}
arrow._spell:set(require("nw/cards").codes.arrow)
arrow.events.nw_projectiledirty(arrow)
assert(not arrow._visual.anim and arrow_emitters==2,"wait for launch direction before showing arrow")
arrow._launch_heading:set(4+math.pi/2)
arrow.events.nw_projectiledirty(arrow)
local head=arrow._visual
assert(head.bank=="nw_elemental_flight" and head.anim=="arrow_dir_"..Flight.direction(math.pi/2,"arrow") and head.loop)
assert(arrow._nw_elemental_flight.animated_tail==false and head.scale==Arrow.head_scale)
for i=1,4 do assert(head.mult[i]==Arrow.head_mult[i] and head.add[i]==Arrow.head_add[i]) end
-- The world tick may still see the old parent angle while the visual child
-- has moved. Use the actual PostUpdate segment, projected in one camera frame.
do
    -- As on a dedicated client, the transform arrives after the netvars
    -- but before PostUpdate on the very same simulation tick.
    arrow.Transform:SetPosition(2,0,0)
    head.Transform.GetWorldPosition=function() return arrow.x+head.x,head.y,arrow.z+head.z end
    arrow_post()
    assert(head.anim=="arrow_dir_16","project at the muzzle before the first movement")
    time=FRAMES
    arrow._height:set(1.35)
    arrow.events.nw_projectiledirty(arrow)
    arrow_post()
    assert(head.anim=="arrow_dir_16","a height correction is not a change in heading")
    assert(not TheWorld._nw_trail_budget,"no particles before real flight")
    time=2*FRAMES
    arrow._height:set(1.4)
    arrow.events.nw_projectiledirty(arrow)
    head.Transform:SetPosition(.2,1.4,.4)
    arrow_post()
    assert(head.anim=="arrow_dir_112","projected up/right should be -45 degrees")
    assert(TheWorld._nw_trail_budget and TheWorld._nw_trail_budget.count>0,"keep the first real segment")
    arrow.Transform:SetRotation(180)
    TheWorld._nw_elemental_flights.task.tick(TheWorld)
    assert(head.anim=="arrow_dir_112","world scheduler overwrote the sampled heading")
    time,pan=3*FRAMES,250
    head.Transform:SetPosition(.2,1.4,.1)
    arrow_post()
    assert(head.anim=="arrow_dir_32","camera pan must not affect travel direction")
    time=4*FRAMES
    head.Transform:SetPosition(90,1.4,.1)
    arrow_post()
    assert(head.anim=="arrow_dir_32","a teleport must not become a turn")
    time=2
    arrow_post()
    TheSim,GetTime=sim,clock
end
arrow._size:set(2.5)
arrow.events.nw_projectiledirty(arrow)
arrow.events.nw_projectiledirty(arrow)
assert(head.scale==2.5*Arrow.head_scale and head.y==1.4 and arrow_emitters==3)
arrow:Remove()
assert(not head:IsValid())
for _,heading in ipairs({0,math.pi/2,-math.pi/2,math.pi}) do
    local hook=make()
    hook._spell:set(require("nw/cards").codes.land_hook)
    hook.events.nw_projectiledirty(hook)
    assert(not hook._visual.anim,"wait for launch direction before showing hook")
    hook._launch_heading:set(heading+4)
    hook.events.nw_projectiledirty(hook)
    assert(hook.Transform:GetRotation()==0)
    assert(hook._visual.anim=="land_hook_dir_"..Flight.direction(heading,"land_hook"))
    hook:Remove()
end
for id,spell in pairs(require("nw/definitions").spells) do
    if spell.kind=="projectile" or spell.kind=="trigger" then
        local shot=make()
        shot._spell:set(require("nw/cards").codes[spell.base or id])
        shot._launch_heading:set(4)
        shot._height:set(1.4);shot.events.nw_projectiledirty(shot)
        local art=shot._visual
        if require("nw/tool_flight").supports(spell.engraving) then
            local tool=require("nw/tool_flight").resolve(spell.engraving)
            assert(art.bank=="nw_tool_flight" and art.anim:find("^"..tool.."_dir_"))
        end
        if spell.engraving=="lighter" then assert(art.anim=="lighter_spin" and art.loop) end
        local base=spell.base or id
        if require("nw/elemental_flight").supports(base) then
            local visual_id=require("nw/elemental_flight").resolve(base)
            -- Each painted flight owns its bank.
            local style=painted.by_id[base]
            local bank=style and (style.head_bank or style.bank) or base=="heavy" and "nw_heavy_orb" or "nw_elemental_flight"
            local prefix=base=="heavy" and "fly1" or visual_id..(style and style.staged and "_1" or "").."_dir_"
            assert(art.bank==bank and art.anim:find("^"..prefix) and art.loop,base.." must use its animated flight bank")
            if style or base=="heavy" then assert(not art.DynamicShadow and not shot.DynamicShadow) end
            assert(shot._spell:value()==require("nw/cards").codes[base],"visual aliases must preserve the replicated card identity")
        end
        assert(art.y==1.4,id)
        assert(art.orientation~=ANIM_ORIENTATION.OnGround,id)
        assert(art.hidden or art.orientation==ANIM_ORIENTATION.BillBoard or art.fourfaced,id)
        if spell.engraving=="voidcloth_scythe" then assert(art.anim=="scythe_spin") end
        if id=="land_hook" then
            assert(require("nw/elemental_flight").direction_count(id)==64 and art.anim:find("^land_hook_dir_"))
        end
        shot:Remove()
    end
end
-- The native beam has its own prefab/wire schema and never attaches the old
-- sprite trail. Its original executor reservation survives visual publication.
net_string=net;net_bool=net
local _,_,make_beam=assert(loadfile("mod/scripts/prefabs/nw_projectile.lua"))()
local attached_beams,refreshed_beams=0,0
local previous_beam_visual=package.loaded["nw/beam_visual"]
package.loaded["nw/beam_visual"]={attach=function() attached_beams=attached_beams+1 end,
    refresh=function() refreshed_beams=refreshed_beams+1 end}
local beam_client=make_beam()
assert(beam_client._beam_path and beam_client._beam_ended and not beam_client._visual and not beam_client.Launch)
assert(attached_beams==1)
dedicated=true;TheWorld.ismastersim=true
local beam=make_beam();local released=0
beam:Launch({}, {id="end_beam",damage=12,speed=26,lifetime=.75,flags={pierce_all={}}},
    1,2,1,0,function() released=released+1 end,1.4)
assert(not beam._visual and beam._shot.hits_left==math.huge and attached_beams==1)
local segments={{id=1,x1=1,z1=2,x2=2,z2=2,born=0,radius=.12}}
beam:PublishBeam(segments,.1,false)
local snapshot=beam._beam_path:value()
assert(require("nw/beam_path").decode(snapshot).segments[1].age==.1)
beam:PublishBeam(segments,.15,false)
assert(beam._beam_path:value()==snapshot,"normal publications must respect the snapshot interval")
beam:PublishBeam(segments,.16,true,true)
assert(beam._beam_ended:value()==true and beam._beam_path:value()~=snapshot)
assert(beam:IsValid() and released==0 and refreshed_beams==0,"ending the front must retain the carrier reservation")
beam:Remove();assert(released==1)
package.loaded["nw/beam_visual"]=previous_beam_visual
print("projectile visuals: elevated local sprites, native beam schema, publication throttle and reservation cleanup")
