local C=require("nw/constants/prefabs").expansion_fx
local Physics=require("nw/constants/native").physics
local fields=require("nw/expanded_fields")
local Components=require("nw/spell_components")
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
    local c=Components.of({id=id})
    local persistent=c.permanent or false
    local insects=c.insects
    local function fn()
        local inst=CreateEntity()
        inst.entity:AddTransform();inst.entity:AddAnimState();inst.entity:AddNetwork()
        if insects then
            inst._nw_insect_size=net_float(inst.GUID,"nw_insect_swarm.size","nw_insect_swarmdirty")
            inst._nw_trail_userid=net_string(inst.GUID,"nw_insect_swarm.trail_userid","nw_trailownerdirty")
            inst._nw_insect_count=net_tinybyte(inst.GUID,"nw_insect_swarm.count","nw_insect_swarmdirty")
        end
        if not c.attach_owner then MakeProjectilePhysics(inst,Physics.mass,Physics.radius);inst._nw_ground_mask=true end
        inst.entity:SetCanSleep(persistent)
        if c.guard then inst:AddTag("nw_guard_field") end
        if persistent then inst:AddTag("nw_spell_placement") end
        if c.breakable then inst:AddTag("nw_breakable")
        elseif c.decoy_health then inst:AddTag("nw_decoy");inst:AddTag("NOCLICK")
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
        fields.install(inst,c)
        return inst
    end
    local dependencies={"nw_field_stage_fx","nw_guard_stage_fx",
        "nw_moon_fall_stage_fx","nw_shock_ring_stage_fx","nw_deer_decoy_stage_fx"}
    if c.escort then dependencies[#dependencies+1]="nw_firefly_escort" end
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
    if card.kind=="field" then out[#out+1]=make(card) end
end
return unpack(out)
