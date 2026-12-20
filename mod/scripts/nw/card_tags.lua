local Def=require("nw/definitions")
local Arsenal=require("nw/arsenal")
local Identities=require("nw/card_visuals").cards
local T=require("nw/locale").t
local M={}
M.order={"melee","area","element","planar","explosive","control",
    "movement","recovery","defense","tool","music","light",
    "damage","speed","lifetime","target","mana","recharge",
    "trajectory","homing","pierce","multicast","copy","trigger"}
local labels={
    melee="近战",area="范围",element="元素",planar="位面",explosive="爆炸",control="控场",
    movement="位移",recovery="恢复",defense="防御",tool="工具",music="音乐",light="照明",
    damage="伤害",speed="速度",lifetime="寿命",target="目标",mana="法耗",recharge="充能",
    trajectory="弹道",homing="追踪",pierce="穿透",multicast="多重",copy="复制",trigger="触发",
}
local specials={}
local function group(tag,ids)
    for id in ids:gmatch("%S+") do
        specials[id]=specials[id] or {};specials[id][tag]=true
    end
end
group("area",[[searing_halo twin_arc explosion end_beam spore_ball vital_ring crystal_mine sleep_crystal
    moon_fall bog_whip detonate rain_cloud deer_decoy shock_ring vortex gunpowder giant_shot shrink_shot
    edge_lighter edge_trident edge_voidcloth_scythe edge_staff_tornado edge_chum]])
group("area","dark fire_trail water_trail lightning_trail")
group("area","freeze_field death_cross")
group("movement","flashback swapper")
group("control","swapper")
group("light","torch")
group("defense","tiny_ghost")
group("element","cursed_orb")
group("element","fire_trail water_trail lightning_trail searing_halo")
group("control","lightning_trail")
group("control","dark")
group("melee","bog_whip melee_mark")
group("recovery","vital_ring leech edge_batbat edge_yellowstaff edge_opalstaff")
group("light","light edge_nightstick edge_torch edge_queen_torch edge_yellowstaff edge_opalstaff")
group("defense","guard_ring edge_shieldofterror")
group("element",[[edge_lighter edge_torch edge_firestaff chill_touch edge_icestaff edge_opalstaff edge_yellowstaff
    chain tri_electric shock_ring storm_cloud twin_arc rain_cloud edge_trident wet_weak
    edge_dumbbell_bluegem edge_dumbbell_redgem explosion gunpowder]])
group("explosive","explosion crystal_mine sleep_crystal detonate gunpowder end_beam spore_ball")
group("control","slime knockback gust vortex deer_decoy chill_touch edge_icestaff edge_dumbbell_bluegem edge_whip")
group("movement","land_hook edge_orangestaff")
group("tool","edge_fishingrod edge_oceanfishingrod edge_trident edge_voidcloth_scythe edge_farm_hoe edge_staff_tornado explosion gunpowder")
group("trajectory",[[reverse_path return_path phase_wall homing_rotate near_homing side_embers
    edge_voidcloth_boomerang edge_shieldofterror edge_staff_lunarplant edge_staff_tornado]])
group("homing","homing near_homing homing_rotate")
group("speed","accelerate")
group("damage","wet_weak melee_mark harmless crit_rune")
group("lifetime","orbit")
group("mana","mana_reduce")
group("recharge","recharge_down wild_charge")

-- Only tag membership is cached. Runtime difficulty changes mana, and label
-- translations are resolved separately when the caller asks for options.
local by_card={}
local empty={}
local function membership(id)
    if by_card[id] then return by_card[id] end
    local d=Def.spells[id]
    if not d then return empty end
    local tags={}
    if d.kind=="melee" then tags.melee=true;tags.area=true end
    if d.kind=="multicast" then tags.multicast=true end
    if d.copies then tags.copy=true end
    if d.event or d.imprint then tags.trigger=true end
    if d.heal or d.flag=="leech" then tags.recovery=true end
    if d.burn_damage or d.freeze or d.electric then tags.element=true end
    if d.freeze or d.pillow then tags.control=true end
    if d.planar and d.planar>0 or id=="edge_staff_lunarplant" then tags.planar=true end
    if d.kind=="note" and d.radius or d.native_field then tags.area=true end
    if d.work and #d.work>0 then tags.tool=true end
    if d.speed_mult or d.speed_add then tags.speed=true end
    if d.damage_add or d.damage_mult then tags.damage=true end
    if d.lifetime_mult then tags.lifetime=true end
    if d.select_target then tags.target=true end
    if Arsenal.notes[id] or d.pitch_shift then tags.music=true end
    if Arsenal.notes[id] and Arsenal.notes[id].instrument=="kantele" then tags.recovery=true end
    if Def.trajectory[id] or d.spread_add or d.fan or d.angles or d.ballistic then tags.trajectory=true end
    if d.flag=="pierce" or d.flag=="pierce_all" or d.innate and (d.innate.pierce or d.innate.pierce_all) then tags.pierce=true end
    if d.innate and (d.innate.spiral or d.innate.returning) then tags.trajectory=true end
    if d.innate and d.innate.knockback then tags.control=true end
    if d.engraving and d.engraving:find("^dumbbell") then tags.pierce=true;tags.area=true end
    for tag in pairs(specials[d.base or id] or empty) do tags[tag]=true end
    if tags.damage and not (Identities[id] and Identities[id].primary_class=="modifier") then tags.damage=nil end
    by_card[id]=tags
    return tags
end

-- A caller may freely modify the returned set. Catalogue construction can
-- merge into its own station and class sets without exposing the cache.
function M.collect(id,destination,other)
    for tag in pairs(membership(id)) do
        destination[tag]=true
        if other then other[tag]=true end
    end
    return destination
end
function M.for_card(id)
    return M.collect(id,{})
end
-- Hover badges need only the translated labels. Keep the order used by
-- options(), but skip both the public set copy and the option records.
function M.names(id)
    local present=membership(id)
    local names={}
    for _,tag in ipairs(M.order) do
        if present[tag] then names[#names+1]=T(labels[tag]) end
    end
    return names
end
function M.matches(id,selected)
    local own=membership(id)
    for tag,enabled in pairs(selected) do
        if enabled and not own[tag] then return false end
    end
    return true
end
function M.options(present)
    local options={}
    for _,id in ipairs(M.order) do
        if present[id] then
            local label=T(labels[id])
            options[#options+1]={id=id,text=label,description=label}
        end
    end
    return options
end
return M
