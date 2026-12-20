local C=require("nw/constants/native_effects")
local Components=require("nw/spell_components")
local Size=require("nw/projectile_size")
local M={}
local Target=require("nw/targeting")
local Native=require("nw/native_targeting")
local Limits=require("nw/spell_limits")
local Ocean=require("nw/ocean_reel")
local function limit_return(bolt)
    if bolt._nw_return_speed_limited then return end
    bolt._nw_return_speed_limited=true
    local function apply(inst)
        if inst:IsValid() then
            local vx,vy,vz=inst.Physics:GetMotorVel()
            Limits.set_motor_velocity(inst,vx,vy,vz)
        end
    end
    local returning=bolt.ReturnToThrower
    bolt.ReturnToThrower=function(inst,...)
        returning(inst,...);apply(inst)
    end
    local looper=bolt.components.updatelooper
    local update=looper.OnUpdate
    looper.OnUpdate=function(self,...)
        update(self,...);apply(self.inst)
    end
end
local function limit_bounce(bolt)
    local flight=bolt.components.projectile
    if flight._nw_speed_limited then return end
    flight._nw_speed_limited=true
    local set_speed=flight.SetSpeed
    flight.SetSpeed=function(self,speed)
        local scale=Limits.motor_scale(self.inst)
        return set_speed(self,math.max(-Limits.max_speed,math.min(Limits.max_speed,speed))/scale)
    end
    if flight.speed then flight:SetSpeed(flight.speed) end
end
local filters={}
M.filters=filters
function filters.fishable(e)
    return e.components.fishable and not e.components.fishable:IsFrozenOver()
end
function filters.oceanfishable(e)
    if e:HasTag("activeprojectile") or e:HasTag("FX") then return false end
    local fishable=e.components.oceanfishable
    if fishable then return not fishable:GetRod() end
    return Ocean.can_salvage(e)
end
function filters.pickable(e)
    return e.components.pickable and e.components.pickable:CanBePicked() and e:HasOneOfTags(HARVESTABLE_PLANT_TARGET_TAGS)
end
function M.accepts(filter,e) return filters[filter](e) end
local function at(name,x,z)
    local inst=SpawnPrefab(name)
    inst.Transform:SetPosition(x,0,z)
    return inst
end
local function collect_pond(rod,owner,target,x,z)
    local pond=target.components.fishable
    local fish=pond:HookFish(owner)
    if not fish then return false end
    fish=pond:RemoveFish(fish)
    if not fish then return false end

    local ox,_,oz=owner.Transform:GetWorldPosition()
    local dx,dz=ox-x,oz-z
    local distance=math.sqrt(dx*dx+dz*dz)
    if distance<C.reel.direction_epsilon then dx,dz,distance=1,0,1 end
    local radius=target:GetPhysicsRadius(C.reel.pond_radius)+fish:GetPhysicsRadius(C.reel.fish_radius)+C.reel.padding
    local landing_x,landing_z=x+dx/distance*radius,z+dz/distance*radius
    if fish.Physics then
        fish.Physics:SetActive(true)
        fish.Physics:Teleport(landing_x,0,landing_z)
    else
        fish.Transform:SetPosition(landing_x,0,landing_z)
    end

    -- During a manual reel this event advances the equipped rod's state.
    local state=owner.sg and owner.sg.currentstate
    if not state or state.name~="fishing_strain" then
        owner:PushEvent("fishingcatch",{build=fish.build})
    end

    rod.fisherman=owner
    rod.target=target
    rod.caughtfish=fish
    local stop=rod.StopFishing
    rod.StopFishing=function(self,...)
        -- This rod only collects the catch. Leave the fisher's cast alone.
        self.target=nil
        self.fisherman=nil
        return stop(self,...)
    end
    rod:Collect()
    return true
end

local function ocean_destination(_,pos,fisher_pos)
    local heading=(fisher_pos-pos):GetNormalizedAndLength()
    local landing,first_step
    for i=0,C.reel.steps do
        local point=pos+heading*(i*C.reel.step)
        if Ocean.is_landing_point(point) then
            landing=point
            first_step=first_step or i
            if (i-first_step)*C.reel.step>=C.reel.landing_padding then break end
        elseif landing then
            break
        end
    end
    return landing or pos+heading*C.reel.max_distance
end

local function launch_ocean_catch(rod,fish,pos,dest)
    -- The temporary rod has no line to clear from the original target.
    rod.target=nil
    Ocean.launch(fish,pos,dest)
    return fish
end

local function catch_ocean(rod,owner,target)
    rod.fisher=owner
    rod.target=target
    rod.CalcCatchDest=ocean_destination
    rod._LaunchFishProjectile=launch_ocean_catch
    rod:CatchFish()
    return true
end

local function reel(owner,target,ocean)
    local x,_,z=target.Transform:GetWorldPosition()
    local fx=at(ocean and "nw_reel_ocean_fx" or "nw_reel_pond_fx",x,z)
    fx:FacePoint(owner.Transform:GetWorldPosition())
    if ocean and not target.components.oceanfishable then
        local pos=target:GetPosition()
        return Ocean.salvage(target,pos,ocean_destination(nil,pos,owner:GetPosition()))
    end
    if not ocean and not (target.components.fishable:GetFishPercent()>0) then return false end

    local prefab=ocean and "oceanfishingrod" or "fishingrod"
    local rod=SpawnPrefab(prefab)
    if not rod then return false end
    rod.persists=false
    rod:RemoveFromScene()
    local settle=ocean and catch_ocean or collect_pond
    local ok,result=pcall(settle,rod.components[prefab],owner,target,x,z)
    if rod:IsValid() then rod:Remove() end
    if not ok then error(result,0) end
    return result
end
local function harvest(owner,e,range)
    local pt=e:GetPosition()
    local near=owner:GetDistanceSqToPoint(pt)<=range^2
    local _,items=e.components.pickable:Pick(TheWorld)
    for _,item in ipairs(items or {}) do
        item.Transform:SetPosition(pt:Get())
        local inv=owner.components.inventory
        if near and inv and item.components.inventoryitem then
            local size=item.components.stackable and item.components.stackable:StackSize() or 1
            local count=inv:CanAcceptCount(item,size)
            if count>0 then
                inv:GiveItem(count<size and item.components.stackable:Get(count) or item,nil,pt)
            end
        end
    end
end
local function cast_water(staff,owner,x,z,scale,p,flags)
    local caster=staff.components.spellcaster
    local native=staff.DoWaterExplosionEffect
    local custom=scale<1 or flags and flags.targets
    if not staff.components.inventoryitem or type(native)~="function"
        or not caster or type(caster.CastSpell)~="function" then return false end
    staff.Transform:SetPosition(x,0,z)
    require("nw/journal_damage").tag(staff,owner,p)
    staff.components.inventoryitem.owner=owner
    if custom then
        if type(caster.SetSpellFn)~="function" then return false end
        local function filtered(inst,_,position)
            require("nw/native_size").trident(inst,owner,position,scale,p)
        end
        caster:SetSpellFn(filtered)
        if caster.spell~=filtered then return false end
    end
    local pos=Vector3(x,0,z)
    local hitplayers={}
    staff.DoWaterExplosionEffect=function(self,e,caster,position)
        if not Native.accepts(owner,e,p) then return end
        if scale<1 and e:GetDistanceSqToPoint(x,0,z)>(TUNING.TRIDENT.SPELL.RADIUS*scale)^2 then return end
        if e:HasTag("player") then
            if not hitplayers[e] and not e:HasTag("playerghost") and e.components.combat then
                hitplayers[e]=true;e.components.combat:GetAttacked(caster,TUNING.TRIDENT.SPELL.DAMAGE,self)
            end
        elseif e.components.health and not e.components.combat then
            return require("nw/balance_damage").delta(p,e,-TUNING.TRIDENT.SPELL.DAMAGE*(p.base_damage_multiplier or 1),nil,self.prefab,nil,caster)
        else return native(self,e,caster,position) end
    end
    for _,e in ipairs(TheSim:FindEntities(x,0,z,TUNING.TRIDENT.SPELL.RADIUS*scale,nil,{"INLIMBO","outofreach","DECOR","FX"})) do
        if e~=staff and (e:HasTag("player") or not e:IsOnOcean(false) or not custom and e:GetDistanceSqToPoint(x,0,z)>TUNING.TRIDENT.SPELL.RADIUS^2)
            and (flags and flags.targets or e:HasTag("player") or not e.components.health or Target.allowed(owner,e)) then
            staff:DoWaterExplosionEffect(e,owner,pos)
        end
    end
    caster:CastSpell(nil,pos,owner)
    return true
end
local function wet(owner,x,z,scale,p,params)
    local flags=Target.flags(p)
    local staff=SpawnPrefab(params.prefab)
    if not staff then return false end
    local ok,result=pcall(cast_water,staff,owner,x,z,scale,p,flags)
    if staff.components.inventoryitem then staff.components.inventoryitem.owner=nil end
    if staff:IsValid() then staff:Remove() end
    if not ok then error(result,0) end
    if not result then return false end
    Size.visual(at(TheWorld.Map:IsOceanAtPoint(x,0,z)
        and "crab_king_waterspout" or "groundpound_fx",x,z),scale)
    local radius=params.wet_radius*scale
    for _,e in ipairs(TheSim:FindEntities(x,0,z,radius,nil,{"INLIMBO","FX"})) do
        if Native.accepts(owner,e,p) then DoDeltaMoistureToEntity(e,TUNING.WATERINGCAN_WATER_AMOUNT) end
    end
    local manager=TheWorld.components.farming_manager
    if manager and Target.allows_category(flags,"nature") then
        local map=TheWorld.Map
        local mx,_,mz=map:GetTileCenterPoint(x,0,z)
        local tiles=math.ceil(radius/TILE_SCALE)
        for i=-tiles,tiles do for j=-tiles,tiles do
            local cx,cz=mx+i*TILE_SCALE,mz+j*TILE_SCALE
            if cx and math.max(0,math.abs(cx-x)-TILE_SCALE/2)^2+math.max(0,math.abs(cz-z)-TILE_SCALE/2)^2<=radius^2 then
                manager:AddSoilMoistureAtPoint(cx,0,cz,TUNING.WATERINGCAN_WATER_AMOUNT)
            end
        end end
    end
end
local function burst(s,x,z,radius,hit)
    require("nw/engraved_fire").burst(s.inst,s.owner,x,z,(s.p.fire_radius or radius)*Size.factor(s.p),hit,s.p)
end
local function scatter_bait(s,x,z)
    if TheWorld.Map:IsOceanAtPoint(x,0,z) then
        at("splash_green",x,z);at("chum_aoe",x,z):SetThrower(s.owner)
    else at("sand_puff",x,z) end
end
local function teleport(owner,x,z)
    local ocean=TheWorld.Map:IsOceanAtPoint(x,0,z)
    if not ocean and not TheWorld.Map:IsPassableAtPoint(x,0,z,true) then return end
    local ox,_,oz=owner.Transform:GetWorldPosition()
    at("sand_puff",ox,oz)
    owner.Physics:Teleport(x,0,z)
    at("sand_puff",x,z)
    if ocean and not TheWorld.Map:GetPlatformAtPoint(x,z) and owner.components.drownable then
        owner:DoTaskInTime(0,function()
            if owner:IsValid() and owner.components.drownable then owner.components.drownable:CheckDrownable() end
        end)
    end
end
local function hit_bell(bell,s,x,z)
    bell.Transform:SetPosition(x,0,z)
    require("nw/journal_damage").tag(bell,s.owner,s.p)
    bell:PushEvent("onputininventory",{HasTag=function(_,tag) return tag=="mightiness_mighty" end})
    local flight=bell.components.complexprojectile
    if not flight then return false end
    flight.attacker=s.owner
    return require("nw/native_size").bell(flight.onhitfn,bell,s.owner,Size.factor(s.p),x,z)
end
local function land_bell(s,x,z,prefab)
    local bell=SpawnPrefab(prefab)
    if not bell then return false end
    local combat=s.owner and s.owner.components and s.owner.components.combat
    local range=combat and rawget(combat,"ignorehitrange")
    local ok,result=pcall(hit_bell,bell,s,x,z)
    if not ok and combat and combat.ignorehitrange==true then rawset(combat,"ignorehitrange",range) end
    if bell:IsValid() then bell:Remove() end
    if not ok then error(result,0) end
    if not result then return false end
    Size.visual(at("nw_tool_land_"..prefab,x,z),Size.factor(s.p))
end
local function return_to_owner(bolt,owner)
    limit_return(bolt)
    bolt:FacePoint(owner.Transform:GetWorldPosition())
    bolt:ReturnToThrower(owner)
end
local function wander(tornado,owner,x,z)
    tornado.Physics:Teleport(x,0,z)
    tornado.components.knownlocations:RememberLocation("target",Vector3(x,0,z))
    local locomotor=tornado.components.locomotor
    local scale=Limits.motor_scale(tornado)
    locomotor.walkspeed=math.min(Limits.max_speed,locomotor.walkspeed)/scale
    locomotor.runspeed=math.min(Limits.max_speed,locomotor.runspeed)/scale
    tornado:SetDuration(TUNING.TORNADO_LIFETIME)
    tornado.sg:GoToState("idle");tornado:RestartBrain("nw_directed")
end
local function detach(s,x,z,resume_native)
    local fx=s.native
    if not fx or not fx:IsValid() then return end
    s.native=nil
    fx._nw_controller=nil
    require("nw/journal_damage").tag(fx,s.owner,s.p)
    resume_native(fx,s.owner,x,z)
    require("nw/world_bounds").watch(fx)
end
local landing={fire_burst=burst,scatter_bait=scatter_bait,bell=land_bell}
function landing.water_blast(s,x,z,params) return wet(s.owner,x,z,Size.factor(s.p),s.p,params) end
function landing.teleport_on_end(s,x,z) teleport(s.owner,x,z) end
function landing.return_to_owner(s,x,z) detach(s,x,z,return_to_owner) end
function landing.wander(s,x,z) detach(s,x,z,wander) end
function landing.till(s,x,z)
    local tiller=s.inst.components.farmtiller or s.inst:AddComponent("farmtiller")
    return tiller:Till(Vector3(x,0,z),s.owner)
end

function M.finish(s,x,z)
    local c=Components.of(s.p)
    local result
    for _,key in ipairs(c.on_landing) do result=landing[key](s,x,z,c[key]) end
    return result
end

local function launch_bounce(bolt,s,e,x,z,params)
    require("nw/journal_damage").tag(bolt,s.owner,s.p)
    local cp=bolt.components.projectile
    if not cp or type(cp.Hit)~="function" or type(cp.SetSpeed)~="function"
        or not Native.bounce(bolt) then return false end
    Size.native(bolt,s.p)
    bolt.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
    bolt.Physics:Teleport(x,0,z)
    bolt.entity:SetCanSleep(false)
    local staff
    bolt:ListenForEvent("onremove",function()
        if not staff then return end
        if staff.components.inventoryitem then staff.components.inventoryitem.owner=nil end
        if staff:IsValid() then staff:Remove() end
    end)
    staff=SpawnPrefab(params.staff)
    if not staff then return false end
    if not staff.components.inventoryitem then return false end
    staff.Transform:SetPosition(x,0,z)
    require("nw/journal_damage").tag(staff,s.owner,s.p)
    staff:RemoveFromScene()
    staff.components.inventoryitem.owner=s.owner
    bolt.owner=staff;bolt.initial_hostile=e:HasTag("hostile");bolt.bounces=TUNING[params.count]
    limit_bounce(bolt)
    cp.owner=staff
    cp:Hit(e)
    if bolt:IsValid() then require("nw/world_bounds").watch(bolt) end
    return true
end
local function bounce(s,e,x,z,params)
    local last=not s.hits_left or s.hits_left<=1
    local bolt=last and s.native or SpawnPrefab(params.projectile)
    if not bolt then return false end
    if last then s.native=nil end
    bolt._nw_controller=nil
    local ok,result=pcall(launch_bounce,bolt,s,e,x,z,params)
    if (not ok or not result) and bolt:IsValid() then bolt:Remove() end
    if not ok then error(result,0) end
    return result
end
local function staff_hit(s,e,x,z,params)
    local staff=at(params.staff,x,z)
    staff.components.weapon.onattack(staff,s.owner,e,true)
    local projectile=at(params.projectile,x,z)
    projectile.components.projectile.onhit(projectile,s.owner,e)
    staff:Remove()
end

local contact={}
function contact.fire_burst(s,e,x,z,radius) burst(s,x,z,radius,e) end
function contact.repeat_on_pass(s,e,x,z)
    if s.hits_left and s.hits_left>1 then M.finish(s,x,z);return true end
end
function contact.filter(s,e,x,z,filter,c)
    if not Native.accepts(s.owner,e,s.p,function(_,target) return M.accepts(filter,target) end) then return true end
    if c.harvest then harvest(s.owner,e,c.inventory_range)
    elseif c.reel then reel(s.owner,e,c.reel=="ocean") end
    return true
end
function contact.staff_hit(s,e,x,z,params) staff_hit(s,e,x,z,params);return true end
function contact.chain_bounce(s,e,x,z,params) bounce(s,e,x,z,params);return true end

function M.hit(s,e,x,z)
    local c=Components.of(s.p)
    local handled=s.p.no_impact_damage
    for _,key in ipairs(c.on_contact) do handled=contact[key](s,e,x,z,c[key],c) or handled end
    return handled
end
return M
