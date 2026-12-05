local C=require("nw/constants/prefabs").target_dummy
local Locale=require("nw/locale")
local assets={Asset("ANIM","anim/nw_objects.zip")}
local function fn()
    local inst=CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddNetwork()
    MakeObstaclePhysics(inst,C.collision_radius)
    inst.AnimState:SetBank("nw_objects");inst.AnimState:SetBuild("nw_objects");inst.AnimState:PlayAnimation("target_dummy")
    inst:AddTag("nw_test_target")
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then return inst end
    inst:AddComponent("health")
    inst.components.health:SetMaxHealth(C.health)
    inst:AddComponent("combat")
    inst.components.combat:SetDefaultDamage(C.damage)
    inst:AddComponent("inspectable")
    inst.components.inspectable.getspecialdescription=function(self,viewer)
        local text=Locale.for_player(viewer,"测试靶生命 %.2f / 1000")
        return string.format(text,self.components.health.currenthealth)
    end
    MakeSmallFreezableCharacter(inst)
    MakeSmallBurnableCharacter(inst).fastextinguish=true
    return inst
end
return Prefab("nw_target_dummy",fn,assets,{"character_fire"})
