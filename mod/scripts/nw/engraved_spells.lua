local Weapons=require("nw/weapon_components")
local NativeEffects=require("nw/constants/native_effects")
local P=require("nw/spell_parameter_text")
local Projectile=require("nw/constants/projectiles")
local Shots=Projectile.engraved
local Special=Projectile.engraved_special
local Costs=require("nw/constants/engraved_costs")
local Fields=require("nw/constants/fields")
local T=require("nw/locale").t
local M={retired={}}
for source in ([[oar oar_driftwood oar_monkey malbatross_beak cane compass witchbroom golden_farm_hoe
    fumarole_farm_hoe pitchfork goldenpitchfork wateringcan premiumwateringcan merm_tool merm_tool_upgraded
    bugnet thulecitebugnet wortox_nabbag brush saddlehorn gestalt_cage queen_torch king_cane cutless
    rabbitkingspear houndstooth_blowpipe wathgrithr_shield lucy carnivalgame_golfclub yoth_knightstick vault_compass]]):gmatch("%S+") do
    M.retired["edge_"..source]=true
end

local descriptions={
    fishingrod=T("沿飞行方向投出钓竿。命中可垂钓水源后收线，渔获落在朝向施法者的池塘边。"),
    orangestaff=T("橙色魔弹消失时将施法者移至落点。不能穿透，海上落点可能导致落水。"),
    voidcloth_boomerang=T("投出原版阴郁回旋镖。去程随飞行逐渐变大，物理与位面伤害同时增长，命中或飞至尽头后飞回。"),
    voidcloth_scythe=P.format("发射快速自转的无伤镰刀，连续采收沿途宽 {radius} 单位内的植物，不因采收而消失。同一株只采收一次；{range} 单位以内优先收入背包，装不下的留在地上。",{radius=Special.scythe_hit_radius,range=NativeEffects.harvest.inventory_range}),
    farm_hoe=T("锄头朝前，沿抛物线投向施法点。成功翻出土堆后消失；落点不能翻土时向前弹跳，寿命耗尽后消失。"),
    firestaff=T("朝施放方向发射原版火魔杖弹，命中时引燃。"),
    icestaff=T("朝施放方向发射原版冰魔杖弹，命中时灭火、施加寒冷。"),
    staff_tornado=T("龙卷风先朝瞄准点前进，随后在附近游荡并破坏。触发释放时直接在触发点附近游荡并破坏。"),
}
local bell_description=P.format("斜抛哑铃，沿途贯穿目标，落地时再攻击半径 {radius} 内的目标。",{radius=NativeEffects.bell.radius})
local field_names={stafflight=T("矮星"),staffcoldlight=T("极光")}
local bell_extra={
    dumbbell_bluegem=P.format(" 落地时额外施加 {cold} 点寒冷。",{cold=NativeEffects.bell.coldness}),
    dumbbell_redgem=T(" 落地时向周围撒出火焰。"),
}
local overrides={
    chum={delay=Special.chum_delay},
    voidcloth_scythe={hit_radius=Special.scythe_hit_radius},
    voidcloth_boomerang={planar=Special.boomerang_planar},
    yoth_lance={innate={pierce={hits=Special.lance_hits}}},
}
M.extra={{"voidcloth_boomerang",T("阴郁回旋镖")},
    {"firestaff",T("火魔杖")},{"icestaff",T("冰魔杖")},{"staff_lunarplant",T("亮茄魔杖")},{"staff_tornado",T("天气风向标")},
    {"yellowstaff",T("唤星法杖")},{"opalstaff",T("唤月法杖")}}
function M.configure(c,key)
    local cost=Costs[key]
    if cost then
        c.mana,c.delay,c.recharge=cost.mana,cost.delay or c.delay,cost.recharge
    end
    local field=Weapons.fields[key]
    if field then
        c.kind,c.native_field,c.cooldown="field",field,Fields.native_cooldown[key]
        c.delay,c.damage,c.no_impact_damage=0,0,true
        c.effect=T("在释放点生成原版")..field_names[field]..T("，寿命、照明、温度和理智效果与原版相同。固有无限穿透。基础静止，可用加速、减速、追踪和目标选择改变移动；环境附带效果不受目标选择限制。整次施法冷却至少 ")..c.cooldown..T(" 秒，作为触发载荷时同样生效。")
        return
    end
    local recipe=Weapons.shots[key]
    if recipe then
        local shot=recipe.bell and Special.dumbbell or Shots[key]
        c.kind,c.speed,c.lifetime,c.damage="projectile",shot.speed,shot.lifetime,shot.damage or c.native_base_damage
        c.effect=recipe.bell and bell_description..(bell_extra[key] or "") or descriptions[key] or P.effect(c.id,shot)
        c.engraving,c.ballistic,c.fire_radius=key,recipe.ballistic,recipe.fire_burst
        c.arc,c.width,c.work_radius,c.reach,c.work,c.windup,c.duration=nil,nil,nil,nil,nil,nil,nil
        c.halfangle,c.planar=0,nil
        c.no_impact_damage=c.damage==0
        for name,value in pairs(overrides[key] or {}) do c[name]=value end
        return
    end
    local profile=Weapons.melee[key] or {}
    if profile.line then
        c.pose,c.reach,c.width,c.arc=profile.pose,profile.line.reach,profile.line.width,nil
        c.work_radius=c.reach
        c.effect=key=="whip" and P.effect(c.id,c) or
            P.format(key=="pocketwatch_weapon" and "挥动警钟，攻击距离 {reach} 单位。" or "挥出鞭击，攻击距离 {reach} 单位。",{reach=c.reach})
    elseif profile.knockback_only then
        c.pose,c.damage,c.no_impact_damage,c.pillow,c.arc=profile.pose,0,true,profile.knockback.pillow,profile.knockback.arc
        c.effect=T("挥动道具招牌击飞附近目标，不造成伤害。")
    elseif profile.native_damage then c.damage=c.native_base_damage;c.effect=T("以满新鲜度火腿棒的攻击力挥击。")
    elseif key=="nightsword" then c.effect=P.format("挥出暗夜剑。每次施法耗费 {mana} 法力，持杖期间没有暗夜剑的持续理智损耗。",{mana=c.mana})
    elseif key=="batbat" or key=="ruins_bat" then c.effect=P.effect(c.id,c)
    elseif key=="moonglassaxe" then c.effect=c.effect..T(" 对暗影阵营造成额外伤害。") end
end
return M
