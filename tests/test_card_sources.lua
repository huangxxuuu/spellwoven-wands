local S=require("nw/sources")
local R=require("nw/card_rarity")
local Catalog=require("nw/natural_loot")
local Engraving=require("nw/constants/acquisition").engraving_drops
local function never() error("an ineligible victory rolled the fallback") end
local function weight(id) return R.weights[R.tiers[id]] end
assert(#R.pool==198)
local seen={}
local n=0
for _,id in ipairs(R.pool) do
    assert(not seen[id] and R.tiers[id]);seen[id]=true
    if id~="edge_propsign" then
        n=n+1
        assert(S.finish_card(201,nil,false,1,function(size)
            if size then assert(size==197);return n end
            return .00009999
        end)==id)
    end
end
for _,card in ipairs(require("nw/additional_spells")) do
    assert(seen[card.id] and not seen[card.art_id] and R.tiers[card.id]==card.tier,card.id)
end
assert(not seen.trigger_hit and not seen.trigger_timer and not seen.weak_homing)
assert(not S.finish_card(200,nil,false,1,never))
assert(not S.finish_card(10000,nil,true,1,never))
assert(not S.finish_card(10000,nil,false,0,never))
assert(S.finish_card(10000,"arrow",false,1,never)=="arrow")
assert(not S.finish_card(300,nil,false,1,function() return .0001 end))

-- Exact fallback boundaries for each configured drop multiplier. Difficulty
-- changes only this last-chance roll, never the ordinary species/material odds.
local B=require("nw/balance")
for _,mode in ipairs({"fun","balanced","balanced_loot"}) do
    B.configure(mode)
    for _,mult in ipairs({.5,1,2,3,5,10}) do
        local chance=(mode=="balanced_loot" and .0005 or .0001)*mult
        assert(S.finish_card(201,nil,false,mult,function(size)
            return size and 1 or chance-1e-10
        end))
        assert(not S.finish_card(201,nil,false,mult,function() return chance end))
    end
    assert(not S.finish_card(200,nil,false,10,never))
    assert(not S.finish_card(10000,nil,true,10,never))
    assert(not S.finish_card(10000,nil,false,0,never))
    assert(S.finish_card(10000,"arrow",false,10,never)=="arrow")
end
B.configure("fun")

local function draws(values)
    local i=0
    return function()
        i=i+1
        return assert(values[i], "unexpected roll "..i)
    end
end
local function roll(name, values, mult)
    local rule=S.by_prefab[name] or {}
    local pool=S.material_pool(Catalog[name],rule.group)
    return S.roll(name,rule,pool,mult or 1,1,draws(values)).card
end
local normal=roll("hound",{1,.004})
local pool_before=table.concat(S.material_pool(Catalog.hound),",")
B.configure("balanced_loot")
assert(roll("hound",{1,.004})==normal)
assert(table.concat(S.material_pool(Catalog.hound),",")==pool_before,"crafting bans must preserve material loot pools")
B.configure("fun")
assert(roll("bee",{0,0})=="spore_sentry" and roll("bee",{0,.999})=="spore_sentry")
-- The old feather pool still supplies wands. Loose cards also include Weather Pain.
local feather_pool=S.material_pool(Catalog.mossling)
assert(#feather_pool==2 and feather_pool[1]=="gust" and feather_pool[2]=="trident_cast")
local feather_total=weight("edge_staff_tornado")+weight("gust")+weight("trident_cast")
local tornado_split=weight("edge_staff_tornado")/feather_total
local feather_split=(weight("edge_staff_tornado")+weight("gust"))/feather_total
assert(roll("mossling",{0,0})=="edge_staff_tornado")
assert(roll("mossling",{0,tornado_split+.00001})=="gust" and roll("mossling",{0,feather_split-.00001})=="gust")
assert(roll("mossling",{0,feather_split+.00001})=="trident_cast" and roll("mossling",{0,.999})=="trident_cast")
assert(roll("crabking",{.99,.02999})=="repeat_4")
assert(roll("walrus",{.07799,0})=="speed_up" and roll("walrus",{.07799,.999})=="speed_up" and not roll("walrus",{.07801}))
assert(roll("pigman",{.00499})=="edge_propsign" and roll("pigman",{.00501,0})=="edge_hambat")
assert(not roll("pigman",{.02001}))
local function contains(pool,id)
    for _,item in ipairs(pool) do if item==id then return true end end
end
local rules=require("nw/acquisition")
for name,entries in pairs(S.signature) do
    assert(Catalog[name],name)
    local rule=S.by_prefab[name] or {}
    local lower=0
    for _,entry in ipairs(entries) do
        assert(R.tiers[entry.id],entry.id)
        if entry.id=="edge_yoth_lance" then
            assert(name=="knight" and entry.rate==.01)
        else
            assert(not rules.by_name["nw_inscribe_"..entry.id],entry.id)
        end
        local midpoint=lower+.5*entry.rate
        local draws={midpoint}
        if (rule.group and rule.group~="D") or rule.dustchance then table.insert(draws,1,.99) end
        assert(roll(name,draws)==entry.id,name.."/"..entry.id)
        lower=lower+entry.rate
    end
    assert(math.abs(lower-entries.total)<1e-10)
end
for _,ids in pairs(rules.by_material) do
    for _,id in ipairs(ids) do
        assert(not require("nw/arsenal").notes[id] and not id:match("^target_"),id)
    end
end
assert(roll("moose",{.99,.2999,0,.9}) and not roll("moose",{.99,.3001}))
assert(roll("minotaur",{.99,.12001})=="twin_arc" and roll("minotaur",{.99,.24001})=="end_beam")
assert(not rules.by_name.nw_inscribe_edge_propsign)
for _,id in ipairs(S.material_pool({nightmarefuel=true,bluegem=true,livinglog=true})) do
    assert(not require("nw/arsenal").weapons[id] and id~="thrust" and id~="slash" and id~="whirl",id)
end
for name,id in pairs({tentacle="edge_tentaclespike",twins="edge_shieldofterror",bat="edge_batbat",lightninggoat="edge_nightstick"}) do
    assert(contains(S.material_pool(Catalog[name]),id))
end
-- The fishing rod shares the same 2% dense-species budget as the silk cards.
local silk_pool=S.material_pool(Catalog.spider)
assert(#silk_pool==2 and silk_pool[1]=="slime" and silk_pool[2]=="speed_down")
local silk_total=weight("edge_fishingrod")+weight("slime")+weight("speed_down")
local slime_split=(weight("edge_fishingrod")+weight("slime"))/silk_total
assert(roll("spider",{0,.0199,0})=="edge_fishingrod" and roll("spider",{0,.0199,slime_split-.00001})=="slime")
assert(roll("spider",{0,.0199,slime_split+.00001})=="speed_down" and not roll("spider",{0,.0201}))
assert(roll("bearger",{.99,.01999})=="pierce_all")
assert(roll("beequeen",{.99,.02999})=="repeat_3")
assert(roll("shrouden",{.15999})=="repeat_3")
assert(not roll("shrouden",{.6601}))
-- 0.65 total x2 caps at 100%. The signature retains its share of that 100%.
assert(roll("shrouden",{.16/.65-.00001},2)=="repeat_3")
assert(roll("shrouden",{.16/.65+.00001,0},2)~="repeat_3")

local function exercise_pool(pool,choose)
    local total=0
    for _,id in ipairs(pool) do total=total+weight(id) end
    local lower=0
    for _,id in ipairs(pool) do
        local midpoint=(lower+weight(id)*.5)/total
        assert(choose(midpoint)==id,id)
        lower=lower+weight(id)
    end
end

local reached={}
local resource_chances={harvest=.01,mine=.03,event=.30}
for _,mode in ipairs({"fun","balanced","balanced_loot"}) do
    B.configure(mode)
    for name,row in pairs(Engraving.resources) do
        for _,mult in ipairs({.5,1,2}) do
            local chance=resource_chances[row.kind]*mult
            assert(not S.roll_engraving_resource(name,mult,draws({chance})),name)
            exercise_pool(row.cards,function(midpoint)
                return S.roll_engraving_resource(name,mult,draws({chance-1e-9,midpoint}))
            end)
        end
        assert(not S.roll_engraving_resource(name,0,never),name)
        for _,id in ipairs(row.cards) do reached[id]=true end
    end
end
assert(not S.roll_engraving_resource("unmapped_resource",1,never))

local function creature_engraving(name, source, midpoint)
    local rule=S.by_prefab[name] or {}
    local sig=S.signature[name]
    local values={(sig and sig.total or 0)+1e-9,midpoint}
    if rule.dustchance or (rule.group and rule.group~="D") then table.insert(values,1,.99) end
    return S.roll(name,rule,{},1,1,draws(values),source).card
end
local native_names={rocky_acid="rocky",lightninggoat_charged="lightninggoat"}
for _,row in ipairs(Engraving.creatures) do
    local sorted={}
    for _,id in ipairs(row.cards) do sorted[#sorted+1]=id;reached[id]=true end
    table.sort(sorted)
    for source in row.prefabs:gmatch("%S+") do
        local name=native_names[source] or source
        assert(Catalog[name],name)
        exercise_pool(sorted,function(midpoint) return creature_engraving(name,source,midpoint) end)
    end
end
assert(creature_engraving("lightninggoat","lightninggoat",0)=="edge_spear_wathgrithr_lightning")
assert(creature_engraving("lightninggoat","lightninggoat_charged",0)=="edge_spear_wathgrithr_lightning_charged")
assert(not creature_engraving("rocky","rocky",0) and creature_engraving("rocky","rocky_acid",0)=="edge_nightstick")
assert(roll("knight",{.99,.00999})=="edge_yoth_lance")
assert(roll("knight",{.99,.01,0})~="edge_yoth_lance")
B.configure("fun")

local engraving_count=0
for _,recipe in ipairs(rules.recipes) do
    if recipe.station=="nw_engraver" then
        assert(reached[recipe.card],"missing engraving drop "..recipe.card)
        reached[recipe.card]=nil
        engraving_count=engraving_count+1
    end
end
assert(engraving_count==62 and not next(reached),"engraving drop coverage")

local function loadout(n,rolls)
    local i=0
    return S.wand_cards(S.by_prefab.dragonfly,n,function()
        i=i+1;return assert(rolls[i])
    end)
end
local two=loadout(2,{0,0})
assert(two[1]=="heal_ally" and two[2]=="heavy" and #two==2)
for i,id in ipairs({"imprint_hit","imprint_timer","heal_ally"}) do
    local three=loadout(3,{0,.119,i})
    assert(three[1]==id and three[2]=="heavy" and three[3]==(i<3 and "spark" or nil))
end
local normal=loadout(3,{0,.121,.14,.99,.29})
assert(normal[1]=="heavy_hit" and normal[2]=="spark_timer")
print("card sources: held budgets, "..n.." fallback cards and "..engraving_count.." engraving cards with live drop pools")
