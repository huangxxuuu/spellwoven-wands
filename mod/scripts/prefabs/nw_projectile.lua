local C=require("nw/constants/prefabs").projectile
local Elemental=require("nw/constants/native").elemental
local Projectiles=require("nw/projectiles")
local Flight=require("nw/flight")
local Components=require("nw/spell_components")
local assets = { Asset("ANIM","anim/nw_spell_world.zip"), Asset("ANIM", "anim/nw_objects.zip"), Asset("ANIM", "anim/nw_spark_flight.zip"), Asset("ANIM", "anim/nw_elemental_flight.zip"), Asset("ANIM", "anim/nw_end_beam.zip") }
assets[#assets+1]=Asset("ANIM","anim/nw_tool_flight.zip")
assets[#assets+1]=Asset("ANIM","anim/nw_end_beam_head.zip")
local SparkVFX=require("nw/constants/visuals/spark_vfx_trail")
local spark_vfx_assets={Asset("IMAGE",SparkVFX.texture),Asset("SHADER",SparkVFX.shader)}
local ArrowVFX=require("nw/constants/visuals/arrow_vfx")
local arrow_assets={Asset("IMAGE",ArrowVFX.texture),Asset("SHADER",ArrowVFX.shader)}
for _,bank in ipairs({"chum_pouch","oceanfishing_hook","fan_wheel","dumbbell","dumbbell_golden",
    "dumbbell_marble","dumbbell_gem","dumbbell_heat","dumbbell_redgem","dumbbell_bluegem"}) do
    assets[#assets+1]=Asset("ANIM","anim/"..bank..".zip")
end
local Cards=require("nw/cards")
local Size=require("nw/projectile_size")
local AnimatedFlight=require("nw/elemental_flight")
local VFX=require("nw/flight_vfx")
local Stage=require("nw/flight_stage")
assets[#assets+1]=Asset("ANIM","anim/nw_heavy_orb.zip")
local heavy_assets={Asset("IMAGE","fx/smoke.tex"),Asset("IMAGE","fx/pixel.tex"),
    Asset("SHADER","shaders/vfx_particle.ksh"),Asset("SHADER","shaders/vfx_particle_add.ksh")}
local Muzzle=require("nw/muzzle")
local function attach_visual(inst,id)
    local descriptor=require("nw/definitions").spells[id]
    if descriptor and descriptor.engraving then
        require("nw/engraved_flight").visual(inst,descriptor.engraving);return
    end
    if VFX.by_id[id] then
        VFX.attach(inst,id)
        return
    end
    require("nw/projectile_glow").attach(inst._visual)
    if id=="spark" then
        local anim=inst._visual.AnimState
        anim:SetOrientation(ANIM_ORIENTATION.BillBoard)
        anim:SetBank("nw_spark_flight")
        anim:SetBuild("nw_spark_flight")
        anim:PlayAnimation("head",true)
        require("nw/spark_vfx_trail").attach(inst)
        return
    end
    if id=="arrow" then
        require("nw/arrow_vfx").attach(inst)
        return
    end
    if id=="heavy" then
        require("nw/heavy_vfx").attach(inst)
        return
    end
    if AnimatedFlight.supports(id) then
        AnimatedFlight.attach(inst,id)
        return
    end
    require("nw/flight_visual").attach(inst,id)
    local scale=C.visual_scale
    inst._visual.Transform:SetScale(scale,scale,scale)
end
local function refresh(inst)
    if inst._beam_path then
        if not TheNet:IsDedicated() then require("nw/beam_visual").attach(inst) end
        return
    end
    if not inst._visual then return end
    local id=Cards.bycode[inst._spell:value()]
    if not id then return end
    -- The spell can arrive before the encoded heading on a remote client.
    if (id=="land_hook" or id=="arrow" or VFX.by_id[id]) and inst._launch_heading:value()==0 then return end
    inst._visual.Transform:SetPosition(0,inst._height:value(),0)
    if inst._visual_id~=id then
        inst._visual_id=id
        attach_visual(inst,id)
    end
    Size.visual(inst._visual,math.max(1,inst._size:value()))
end

local function remove_visual(inst)
    local visual=inst._visual
    if visual and visual:IsValid() then visual:Remove() end
end

local function stop_beam_head(self)
    for _,fx in ipairs(self._beam_head_fx) do if fx:IsValid() then fx:Remove() end end
    self._beam_head_fx={}
end
local function publish_beam(self,segments,now,ended,force)
    local Path=require("nw/beam_path")
    if not force and now<(self._beam_next_publish or 0) then return end
    self._beam_next_publish=now+Path.snapshot_interval
    self._beam_buffer=self._beam_buffer or {}
    self._beam_path:set(Path.encode(segments,now,self._beam_buffer))
    self._beam_ended:set(ended==true)
    if not TheNet:IsDedicated() then require("nw/beam_visual").refresh(self) end
end

local function launch(self,owner,descriptor,x,z,dx,dz,onremove,height)
    local beam=self._beam_path~=nil
    self._nw_trail_userid:set(owner and type(owner.userid)=="string" and owner.userid or "")
    descriptor.flags=descriptor.flags or {}
    local parts=Components.of(descriptor)
    if parts.tone then
        require("nw/expanded_fields").sound(owner,x,z,parts.tone,descriptor.pitch,descriptor.beats)
    end
    local heading=math.atan2(dz,dx)
    self._launch_heading:set(heading+Elemental.launch_heading_offset)
    local visual_id=descriptor.base or descriptor.id
    self._spell:set(Cards.codes[visual_id] or 1)
    height=height or Muzzle.default_height
    self._height:set(height)
    self._size:set(Size.factor(descriptor))
    self._shot={inst=self,owner=owner,damage=descriptor.damage,speed=descriptor.speed,
        remaining=descriptor.lifetime,travelled=0,dx=dx,dz=dz,height=height,
        ignore_self=descriptor.flags.targets and descriptor.flags.targets.self,
        x=x,z=z,time=GetTime(),age=0,p=descriptor,hit={},
        bounces=descriptor.flags.bounce and descriptor.flags.bounce.bounces,
        hits_left=descriptor.flags.pierce_all and math.huge or descriptor.flags.pierce and descriptor.flags.pierce.hits}
    if not beam and Stage.thresholds[visual_id] then
        self._shot.fx_stages=visual_id
        Stage.update(self,self._shot)
    end
    Flight.reset(self._shot,dx,dz,heading)
    if descriptor.flags.halo then
        local ring=require("nw/searing_halo").attach(self,descriptor)
        if beam then self._beam_head_fx[#self._beam_head_fx+1]=ring end
    end
    if descriptor.flags.light then
        local glow=require("nw/spell_effects").attach_light(self,descriptor.flags.light)
        if beam then self._beam_head_fx[#self._beam_head_fx+1]=glow end
    end
    self.Transform:SetPosition(x,0,z)
    if descriptor.flags.dark then require("nw/dark_fog").attach(self,owner,descriptor) end
    self.Transform:SetRotation(-heading/DEGREES)
    refresh(self)
    -- Budget.bind already registered the refund for shots with no other cleanup.
    if onremove and onremove~=self._nw_live_budget then self:ListenForEvent("onremove",onremove) end
    local speed=math.sqrt(self._shot.vx^2+self._shot.vz^2)
    self.Physics:SetMotorVel(speed,0,0)
    if parts.engraved then require("nw/engraved_flight").launch(self,self._shot);refresh(self) end
    Projectiles.add(self)
end

local function fn(beam)
    local inst=CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddNetwork()
    if MakeProjectilePhysics then
        MakeProjectilePhysics(inst)
    else
        MakeInventoryPhysics(inst)
        RemovePhysicsColliders(inst)
    end
    inst.Physics:SetFriction(C.friction)
    inst.Physics:SetRestitution(C.restitution)
    inst._nw_ground_mask=true
    inst.entity:SetCanSleep(false)
    inst:AddTag("FX")
    inst:AddTag("NOCLICK")
    inst._spell=net_ushortint(inst.GUID,"nw_projectile.spell","nw_projectiledirty")
    inst._height=net_float(inst.GUID,"nw_projectile.height","nw_projectiledirty")
    inst._size=net_float(inst.GUID,"nw_projectile.size","nw_projectiledirty")
    inst._nw_trail_userid=net_string(inst.GUID,"nw_projectile.trail_userid","nw_trailownerdirty")
    inst._launch_heading=net_float(inst.GUID,"nw_projectile.launch_heading","nw_projectiledirty")
    if not beam then inst._nw_fx_stage=net_byte(inst.GUID,"nw_projectile.fx_stage") end
    if beam then
        inst._beam_path=net_string(inst.GUID,"nw_beam.path","nw_beamdirty")
        inst._beam_ended=net_bool(inst.GUID,"nw_beam.ended","nw_beamdirty")
    end
    inst.entity:SetPristine()
    inst.persists=false
    if not beam and not TheNet:IsDedicated() then
        local visual=CreateEntity()
        visual.entity:AddTransform();visual.entity:AddAnimState()
        visual:AddTag("FX");visual:AddTag("NOCLICK");visual.persists=false
        visual.entity:SetParent(inst.entity)
        visual.AnimState:SetBank("nw_objects");visual.AnimState:SetBuild("nw_objects")
        visual.AnimState:SetOrientation(ANIM_ORIENTATION.BillBoard)
        inst._visual=visual
        inst:ListenForEvent("onremove",remove_visual)
    end
    if not TheWorld.ismastersim then
        inst:ListenForEvent("nw_projectiledirty",refresh);inst:DoTaskInTime(0,refresh)
        return inst
    end
    if beam then
        inst._beam_head_fx={}
        inst.StopBeamHead=stop_beam_head
        inst.PublishBeam=publish_beam
    end
    inst.Launch=launch
    inst._nw_builtin_launch=launch
    return inst
end
local function spark_vfx_emitter_fn()
    return require("nw/spark_vfx_trail").create_emitter()
end
local function arrow_emitter_fn()
    return require("nw/arrow_vfx").create_emitter()
end
local dependencies={"nw_swap_ripple","nw_curse_mark","nw_return_anchor","lighterfire","nw_spark_vfx_emitter",ArrowVFX.prefab,"nw_heavy_emitter"}
local flight_emitters=VFX.prefabs(assets,dependencies)
return Prefab("nw_projectile",function() return fn(false) end,assets,dependencies),
    Prefab("nw_spore_ball_flight",function() return fn(false) end,assets,{"nw_spore_ball_vfx_emitter"}),
    Prefab("nw_end_beam",function() return fn(true) end,assets),
    Prefab("nw_spark_vfx_emitter",spark_vfx_emitter_fn,spark_vfx_assets),
    Prefab(ArrowVFX.prefab,arrow_emitter_fn,arrow_assets),
    Prefab("nw_heavy_emitter",function() return require("nw/heavy_vfx").create_emitter() end,heavy_assets),
    unpack(flight_emitters)
