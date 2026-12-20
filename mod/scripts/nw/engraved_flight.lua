local Caps=require("nw/constants/limits")
local C=require("nw/constants/native").engraved
local Impact=require("nw/engraved_impact")
local Components=require("nw/spell_components")
local Trails=require("nw/elemental_trails")
local M={}
local native=C.native
local skins=C.skins
function M.visual(inst,key)
    local v=inst._visual
    if native[key] then v:Hide();return end
    require("nw/projectile_glow").attach(v)
    if require("nw/tool_flight").supports(key) then
        require("nw/tool_flight").attach(inst,key)
        return
    end
    if key=="shieldofterror" or key=="lighter" then
        v.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
        v.AnimState:SetBank("nw_spell_world");v.AnimState:SetBuild("nw_spell_world")
        v.AnimState:PlayAnimation(key=="lighter" and "lighter_spin" or key.."_standing",true)
        local scale=key=="shieldofterror" and C.shield_scale or 1
        v.Transform:SetScale(scale,scale,scale)
        return
    end
    v.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    local skin=skins[key]
    local bank=skin and skin[1] or key
    local anim=skin and skin[2] or "spin_loop"
    v.AnimState:SetBank(bank);v.AnimState:SetBuild(bank)
    if key=="oceanfishingrod" then
        v.AnimState:PlayAnimation("spin_pre",false);v.AnimState:PushAnimation("spin_loop",true)
    else v.AnimState:PlayAnimation(anim,true) end
    local scale=skin and skin[3] or 1
    v.Transform:SetScale(scale,scale,scale)
end
function M.aim_ground(inst,s,distance)
    local c=inst.components.complexprojectile
    local base=Components.of(s.p).launch_speed
    local time=math.max(C.min_flight_time,distance/base)
    c:SetGravity(C.aim_gravity)
    c.velocity.x=distance/time*s.p.speed/base
    c.velocity.y=(C.aim_vertical_factor*time*time-s.height)/time
    s.speed=c.velocity.x
    require("nw/flight").reset(s,s.dx,s.dz)
    c.velocity.x=math.sqrt(s.vx*s.vx+s.vz*s.vz)
    inst.Physics:SetMotorVel(c.velocity.x,c.velocity.y,0)
end

function M.sync_native(inst,s)
    local fx=s.native
    if not s.native_height or not fx or not fx:IsValid() then return end
    fx.Transform:SetRotation(inst.Transform:GetRotation())
    local vx,_,vz=inst.Physics:GetMotorVel()
    local scale=fx.Transform:GetScale()
    fx.Physics:SetMotorVel(vx/math.max(Caps.min_motor_scale,scale),0,vz/math.max(Caps.min_motor_scale,scale))
end
local function flame(inst,s,prefab)
    -- The flame is decorative. Its absence must not cancel the throw.
    local ok,fx=pcall(SpawnPrefab,prefab)
    if not ok then print("[NW] Failed to spawn "..prefab,fx);return end
    if not fx then return end
    inst:ListenForEvent("onremove",function() if fx:IsValid() then fx:Remove() end end)
    fx.entity:SetParent(inst.entity)
    fx.Transform:SetPosition(0,(s.p.ballistic and 0 or s.height)+C.lighter_lift*require("nw/projectile_size").factor(s.p),0)
    inst._nw_flame=fx
end
local function guide_tornado(fx,s)
    fx._nw_giant=s.p.size_mult
    fx.WINDSTAFF_CASTER=s.owner;fx.WINDSTAFF_CASTER_ISPLAYER=s.owner:HasTag("player")
    fx:StopBrain("nw_directed")
    fx.sg:GoToState("empty");fx.AnimState:PlayAnimation("tornado_loop",true)
    if fx.task then fx.task:Cancel();fx.task=nil end
end
local function launch_native(inst,s,params,wander)
    local fx=SpawnPrefab(params.unwrapped and params.prefab or "nw_native_"..params.prefab)
    if not fx then error("Missing native projectile "..params.prefab) end
    s.native=fx;fx._nw_controller=inst
    inst:ListenForEvent("onremove",function() if s.native and s.native:IsValid() then s.native:Remove() end end)
    if params.unwrapped then
        fx.AnimState:SetLightOverride(0)
        fx.AnimState:ClearBloomEffectHandle()
        fx.AnimState:ClearSymbolBloom("light_bar")
        fx.AnimState:ClearSymbolBloom("glow")
    end
    require("nw/balance_damage").tag(fx,s.p)
    require("nw/projectile_size").native(fx,s.p)
    fx.AnimState:SetOrientation(params.rotate and ANIM_ORIENTATION.Default or ANIM_ORIENTATION.BillBoard)
    fx.entity:SetCanSleep(false)
    if params.independent then
        s.native_height=params.ground and 0 or s.height
        fx.Physics:Teleport(s.x,s.native_height,s.z)
        M.sync_native(inst,s)
    else
        fx.entity:SetParent(inst.entity)
        fx.Transform:SetPosition(0,s.height,0)
    end
    if not params.unwrapped then require("nw/projectile_glow").native(fx) end
    if params.sound then fx.SoundEmitter:PlaySound(params.sound,"loop") end
    if wander then guide_tornado(fx,s) end
end
local function rebound(inst,s,c,x,z,params)
    s.speed=math.sqrt(s.vx*s.vx+s.vz*s.vz)*params.speed_mult;s.motor_speed=nil
    s.vx,s.vz=s.vx*params.speed_mult,s.vz*params.speed_mult
    c.velocity.x=s.speed;c.velocity.y=params.vertical;c.velocity.z=0
    inst.Physics:Teleport(x,params.height,z)
    inst.Physics:SetMotorVel(c.velocity.x,c.velocity.y,0)
    inst:StartUpdatingComponent(c)
end
local function ballistic(inst,s,retry)
    inst._height:set(0)
    inst.Physics:Teleport(s.x,s.height,s.z)
    local c=inst:AddComponent("complexprojectile")
    c:SetGravity(C.ballistic_gravity);c.velocity.x=s.speed;c.velocity.y=s.speed*C.ballistic_vertical_mult
    c:SetOnHit(function()
        local x,_,z=inst.Transform:GetWorldPosition()
        local boundary=require("nw/world_bounds").clip(s.x,s.z,x,z)
        if boundary then
            if Trails.enabled(s.p.flags) then Trails.trail(inst,s,s.x,s.z,s.x+(x-s.x)*boundary,s.z+(z-s.z)*boundary) end
            inst:Remove();return
        end
        inst.Physics:Teleport(x,0,z)
        local success=Impact.finish(s,x,z)
        if retry and not success and s.remaining>0 then
            rebound(inst,s,c,x,z,retry)
        else
            if Trails.enabled(s.p.flags) then Trails.trail(inst,s,s.x,s.z,x,z) end
            require("nw/projectile_triggers").finish(s,x,z)
            inst:Remove()
        end
    end)
    inst:StartUpdatingComponent(c)
    inst.Physics:SetRestitution(0)
    M.aim_ground(inst,s,C.aim_distance)
end
local launch={flame=flame}
function launch.native_flight(inst,s,params,c) launch_native(inst,s,params,c.wander) end
function launch.orbit_shield(inst,s,enabled,c) require("nw/orbit_shield").add(inst,s,c.shield) end
function launch.unlimited_hits(inst,s) s.hits_left=math.huge end
function launch.stop_on_contact(inst,s) s.hits_left=nil;s.bounces=0 end
function launch.ballistic(inst,s,enabled,c) ballistic(inst,s,c.rebound) end

function M.launch(inst,s)
    local c=Components.of(s.p)
    s.inst=inst
    for _,key in ipairs(c.on_launch) do launch[key](inst,s,c[key],c) end
end
return M
