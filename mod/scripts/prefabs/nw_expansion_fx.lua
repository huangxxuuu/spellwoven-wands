local C=require("nw/constants/prefabs").expansion_fx
local Physics=require("nw/constants/native").physics
local fields=require("nw/expanded_fields")
local Effects=require("nw/spell_effects")
local Stored=require("nw/persistent_fields")
local Stages=require("nw/field_stages")
local assets={Asset("ANIM","anim/nw_spell_world.zip"),Asset("ANIM","anim/tentacle_arm.zip"),Asset("ANIM","anim/tentacle_arm_build.zip"),Asset("ANIM","anim/nw_objects.zip"),Asset("ANIM","anim/nw_elemental_flight.zip"),Asset("ANIM","anim/nw_field_stages.zip"),Asset("ANIM","anim/meteor_shadow.zip")}
for _,id in ipairs({"deer_decoy","moon_fall","guard_ring","shock_ring","vortex"}) do
    assets[#assets+1]=Asset("ANIM","anim/nw_"..id.."_layers.zip")
end
assets[#assets+1]=Asset("ANIM","anim/nw_bee_swarm.zip")
assets[#assets+1]=Asset("ANIM","anim/bee.zip")
assets[#assets+1]=Asset("ANIM","anim/bee_build.zip")
assets[#assets+1]=Asset("ANIM","anim/nw_fireflies.zip")
local function make(card)
    local id=card.id
    local persistent=Stored.is(id)
    local insects=id=="bee_swarm" or id=="fireflies"
    local function fn()
        local inst=CreateEntity()
        inst.entity:AddTransform();inst.entity:AddAnimState();inst.entity:AddNetwork()
        if insects then
            inst._nw_insect_size=net_float(inst.GUID,"nw_insect_swarm.size","nw_insect_swarmdirty")
            inst._nw_trail_userid=net_string(inst.GUID,"nw_insect_swarm.trail_userid","nw_trailownerdirty")
            inst._nw_insect_count=net_tinybyte(inst.GUID,"nw_insect_swarm.count","nw_insect_swarmdirty")
        end
        if id~="guard_ring" then MakeProjectilePhysics(inst,Physics.mass,Physics.radius);inst._nw_ground_mask=true end
        inst.entity:SetCanSleep(persistent)
        if persistent then inst:AddTag("nw_spell_placement") end
        if card.breakable then inst:AddTag("nw_breakable")
        elseif id=="deer_decoy" then inst:AddTag("nw_decoy");inst:AddTag("NOCLICK")
        else if not persistent then inst:AddTag("FX") end;inst:AddTag("NOCLICK") end
        inst.AnimState:SetBank("nw_objects");inst.AnimState:SetBuild("nw_objects")
        if id=="bog_whip" then
            inst.AnimState:SetBank("tentacle_arm");inst.AnimState:SetBuild("tentacle_arm_build")
            inst.AnimState:SetScale(C.whip_scale,C.whip_scale)
            inst.AnimState:PlayAnimation("atk_pre")
            inst.AnimState:PushAnimation("atk_loop",false)
            inst.AnimState:PushAnimation("atk_pst",false)
            inst.AnimState:SetDeltaTimeMultiplier(C.whip_playback)
        elseif Stages.has(id) then Stages.setup(inst,id)
        else inst.AnimState:PlayAnimation("field_"..id,true) end
        if insects then inst.AnimState:SetMultColour(1,1,1,0) end

        if id=="rain_cloud" then
            inst.entity:AddDynamicShadow();inst.DynamicShadow:SetSize(unpack(C.rain_shadow))
            if not TheNet:IsDedicated() then
                local wet=CreateEntity();wet.entity:AddTransform();wet.entity:AddAnimState()
                wet:AddTag("FX");wet:AddTag("NOCLICK");wet.persists=false;wet.entity:SetParent(inst.entity)
                wet.AnimState:SetBank("nw_spell_world");wet.AnimState:SetBuild("nw_spell_world")
                wet.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround);wet.AnimState:SetFinalOffset(C.wet_patch_offset)
                wet.AnimState:PlayAnimation("wet_patch",true)
                inst:ListenForEvent("onremove",function() if wet:IsValid() then wet:Remove() end end)
            end
        end
        inst.entity:SetPristine()
        if id=="bee_swarm" then require("nw/insect_swarm_visual").attach(inst,id) end
        Stages.attach(inst,id)
        if not TheWorld.ismastersim then return inst end
        inst.persists=persistent
        if persistent then Stored.install(inst) end
        if card.breakable then fields.attackable(inst) end
        function inst:Launch(owner,p,x,z,dx,dz,cleanup,height,fire,payload)
            if persistent then cleanup() else self:ListenForEvent("onremove",cleanup) end
            self.Transform:SetPosition(x,0,z)
            if persistent and require("nw/ground_fields").sink(self) then return end
            if not Effects.live(owner) or not TheWorld.Map:IsPassableAtPoint(x,0,z,true) then self:Remove();return end
            require("nw/projectile_size").field(self,p)
            if insects then
                self._nw_insect_size:set(require("nw/projectile_size").factor(p))
                self._nw_trail_userid:set(owner.userid or "")
            end
            if persistent then Stored.launch(self,owner,p,dx,dz,height,payload);return end
            self._nw_owner=owner
            local function expire() if self:IsValid() then self:Remove() end end
            self:ListenForEvent("death",expire,owner)
            self:ListenForEvent("onremove",expire,owner)
            self:ListenForEvent("ms_becameghost",expire,owner)
            self.Transform:SetPosition(x,0,z)
            if id~="guard_ring" and require("nw/field_motion").start(self,owner,p,dx,dz)==false then return end
            Stages.start(self,id,p)
            fields.actions[id](self,owner,p,x,z,dx,dz,fire)
        end
        return inst
    end
    local dependencies={"nw_field_stage_fx","nw_guard_stage_fx",
        "nw_moon_fall_stage_fx","nw_shock_ring_stage_fx","nw_deer_decoy_stage_fx"}
    if id=="fireflies" then dependencies[#dependencies+1]="nw_firefly_escort" end
    return Prefab("nw_"..id,fn,assets,dependencies)
end
local function cue(id)
    return Prefab(id,function()
        local e=CreateEntity()
        e.entity:AddTransform()
        if id=="nw_note_sound" then e.entity:AddSoundEmitter() else
            e.entity:AddAnimState()
            e.AnimState:SetBank("nw_objects");e.AnimState:SetBuild("nw_objects")
            e.AnimState:PlayAnimation("chord_note",true)
        end
        e.entity:AddNetwork();e:AddTag("FX");e:AddTag("NOCLICK");e.entity:SetPristine()
        if TheWorld.ismastersim then
            e.persists=false
            e:DoTaskInTime(id=="nw_note_sound" and C.note_sound_lifetime or C.note_mark_lifetime,e.Remove)
        end
        return e
    end,assets)
end
local function boundary()
    local e=CreateEntity()
    e.entity:AddTransform();e.entity:AddAnimState();e.entity:AddNetwork()
    e.AnimState:SetBank("nw_objects");e.AnimState:SetBuild("nw_objects")
    e.AnimState:SetOrientation(ANIM_ORIENTATION.OnGround)
    e.AnimState:PlayAnimation("field_boundary",true)
    e.AnimState:SetMultColour(unpack(C.boundary_colour))
    e:AddTag("FX");e:AddTag("NOCLICK");e.entity:SetPristine();e.persists=false
    return e
end
local out={Prefab("nw_field_boundary",boundary,assets),cue("nw_note_mark"),cue("nw_note_sound")}
out[#out+1]=Prefab("nw_searing_halo",require("nw/searing_halo").create,{Asset("ANIM","anim/nw_searing_halo.zip")})
out[#out+1]=Prefab("nw_firefly_escort",require("nw/firefly_escort").create,{Asset("ANIM","anim/nw_fireflies.zip")})
for _,card in ipairs(require("nw/expansion")) do
    if card.kind=="field" then assert(fields.actions[card.id],card.id);out[#out+1]=make(card) end
end
return unpack(out)
