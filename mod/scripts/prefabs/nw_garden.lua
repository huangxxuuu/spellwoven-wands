local C=require("nw/constants/prefabs").garden
local Physics=require("nw/constants/native").physics
local Components=require("nw/spell_components")
local Fields=require("nw/expanded_fields")
local Effects=require("nw/spell_effects")
local Target=require("nw/targeting")
local Stages=require("nw/field_stages")
local SANITY_TARGETS={default=true,components={"sanity"}}
local assets={Asset("ANIM","anim/nw_objects.zip"),Asset("ANIM","anim/nw_field_stages.zip")}

local function play_note(inst,owner,p,x,z,dx,dz,cleanup)
    inst:ListenForEvent("onremove",cleanup)
    if not Effects.live(owner) then inst:Remove();return end
    local function expire() if inst:IsValid() then inst:Remove() end end
    inst:ListenForEvent("death",expire,owner)
    inst:ListenForEvent("onremove",expire,owner)
    inst:ListenForEvent("ms_becameghost",expire,owner)
    inst.Transform:SetPosition(x,0,z)
    require("nw/projectile_size").field(inst,p)
    inst.AnimState:PlayAnimation("chord_note")
    local c=Components.of(p)
    Fields.sound(owner,x,z,c.tone,p.pitch,p.beats)
    local restore=c.restore_sanity
    if restore then
        local now=GetTime()
        for _,e in ipairs(Target.query(owner,x,z,p.radius,p.flags,SANITY_TARGETS)) do
            if (p.flags.targets or e:HasTag("player")) and Effects.live(e) and not e:HasTag("playerghost")
                and now+C.chord.time_epsilon>=(e._nw_chord_next or 0) then
                e._nw_chord_next=now+restore.cooldown
                e.components.sanity:DoDelta(restore.sanity)
            end
        end
    end
    inst:DoTaskInTime(C.chord.lifetime,inst.Remove)
end

local function sprout(inst)
    inst.AnimState:PlayAnimation("spore_grow")
    inst.AnimState:PushAnimation("spore_idle",true)
end
local function aim(inst,x,target)
    local tx=target.Transform:GetWorldPosition()
    inst.AnimState:SetScale(tx<x and -1 or 1,1)
    inst._nw_fire_until=GetTime()+C.spore_sentry.fire_time
    inst.AnimState:PlayAnimation("spore_fire")
    inst.AnimState:PushAnimation("spore_idle",true)
end
local function wilt(inst)
    local function finish()
        inst.AnimState:PlayAnimation("spore_wilt")
        inst:DoTaskInTime(C.spore_sentry.wilt_time,inst.Remove)
    end
    local remaining=(inst._nw_fire_until or 0)-GetTime()
    if remaining>0 then inst:DoTaskInTime(remaining,finish) else finish() end
end

local function prefab(id)
    local c=Components.of({id=id})
    local function fn()
        local inst=CreateEntity()
        inst.entity:AddTransform();inst.entity:AddAnimState()
        if c.tone then inst.entity:AddSoundEmitter()
        else MakeProjectilePhysics(inst,Physics.mass,Physics.radius) end
        inst.entity:AddNetwork()
        inst.entity:SetCanSleep(false)
        inst.AnimState:SetBank("nw_objects");inst.AnimState:SetBuild("nw_objects")
        if Stages.has(id) then Stages.setup(inst,id) end
        if c.follower_health then
            inst.AnimState:SetBank(Stages.bank);inst.AnimState:SetBuild(Stages.bank)
            inst:AddTag("nw_sentry")
        else inst:AddTag("FX");inst:AddTag("NOCLICK") end
        inst.entity:SetPristine()
        Stages.attach(inst,id)
        if not TheWorld.ismastersim then return inst end
        if c.tone then
            inst.persists=false
            inst.Launch=play_note
        else
            Fields.install(inst,c)
            if id=="spore_sentry" then inst.StartField,inst.AimField,inst.FinishField=sprout,aim,wilt end
        end
        return inst
    end
    return Prefab("nw_"..id,fn,assets,{"nw_vital_stage_fx"})
end
return prefab("spore_sentry"),prefab("vital_ring"),prefab("chord_d")
