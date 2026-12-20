local Melee=require("nw/constants/melee")
local Flight=require("nw/constants/native").engraved
local Effects=require("nw/constants/native_effects")
local Projectile=require("nw/constants/projectiles")
local Special=Projectile.engraved_special
local ordered=require("nw/component_order")
local native=Flight.native
local M={}

-- Tuning paths are resolved by the tool on the server, after world setup.
M.melee={
    lucy={tier=2,efficiency=Melee.work.lucy_efficiency},
    moonglassaxe={efficiency={"MOONGLASSAXE","EFFECTIVENESS"}},
    multitool_axe_pickaxe={tier=3,tough=true,efficiency={"MULTITOOL_AXE_PICKAXE_EFFICIENCY"}},
    pickaxe_lunarplant={tough=true,efficiency={"PICKAXE_LUNARPLANT_EFFICIENCY"}},
    shadow_battleaxe={tough=true,efficiency={"SHADOW_BATTLEAXE","LEVEL",1,"CHOPPING_EFFICIENCY"}},
    merm_tool={tier=2,efficiency={"MERM_TOOL","EFFICIENCY"}},
    merm_tool_upgraded={tier=2,efficiency={"MERM_TOOL_UPGRADED","EFFICIENCY"}},
    fumaroleaxe={credit=1},
    fumarolepickaxe={credit=1},
    nightstick={tier=3,electric="always",glow={colour=Melee.runtime.glow_colour}},
    spear_wathgrithr_lightning={tier=3,electric="wet"},
    spear_wathgrithr_lightning_charged={tier=3,electric="wet"},
    torch={glow={},native_fire=true},
    queen_torch={glow={colour=Melee.runtime.glow_colour}},
    whip={pose="whip",line=Melee.engraving.whip},
    bullkelp_root={pose="whip",line=Melee.engraving.whip},
    pocketwatch_weapon={pose="pocketwatch_atk",line=Melee.engraving.whip},
    hambat={native_damage=true},
    propsign={pose="atk_prop",knockback_only=true,knockback=Melee.engraving.propsign},
    ruins_bat={replace_attack=true,summon={prefab="shadowtentacle",chance="SHADOW_TENTACLE_RUINS_BAT_CHANCE",luck="ShadowTentacleSpawn"}},
}

M.fields={yellowstaff="stafflight",opalstaff="staffcoldlight"}

local shots={
    lighter={ballistic=true,absorb_fire=true,fire_burst=Special.fire_radius,flame="lighterfire"},
    chum={ballistic=true,skip_contacts=true,scatter_bait=true,repeat_on_pass=true,unlimited_hits=true},
    fishingrod={ignore_selection=true,filter="fishable",reel="pond"},
    oceanfishingrod={ignore_selection=true,filter="oceanfishable",reel="ocean"},
    trident={water_blast={prefab="trident",wet_radius=Effects.trident.wet_radius},repeat_on_pass=true},
    orangestaff={teleport_on_end=true,stop_on_contact=true},
    voidcloth_boomerang={
        native_flight={prefab=native.voidcloth_boomerang,independent=true,rotate=true,sound="rifts4/voidcloth_boomerang/throw_lp"},
        native_growth={damage=Projectile.engraved.voidcloth_boomerang.damage,planar=Special.boomerang_planar,
            impact="voidcloth_boomerang_impact_fx"},return_to_owner=true,
    },
    voidcloth_scythe={ignore_selection=true,filter="pickable",harvest=true,inventory_range=Effects.harvest.inventory_range,unlimited_hits=true},
    farm_hoe={ignore_selection=true,ballistic=true,skip_contacts=true,till=true,unlimited_hits=true,
        rebound={speed_mult=Flight.hoe_speed_mult,vertical=Flight.hoe_rebound_speed,height=Flight.hoe_rebound_height}},
    minifan={},
    yoth_lance={},
    shieldofterror={ignore_selection=true,orbit_shield=true,shield=Effects.shield},
    firestaff={native_flight={prefab=native.firestaff},staff_hit={staff="firestaff",projectile=native.firestaff}},
    icestaff={native_flight={prefab=native.icestaff},staff_hit={staff="icestaff",projectile=native.icestaff}},
    staff_lunarplant={
        native_flight={prefab=native.staff_lunarplant,independent=true,unwrapped=true},
        chain_bounce={staff="staff_lunarplant",projectile=native.staff_lunarplant,count="STAFF_LUNARPLANT_BOUNCES"},
    },
    staff_tornado={native_flight={prefab=native.staff_tornado,independent=true,ground=true},wander=true,skip_contacts=true},
}
for key in pairs(Melee.base_damage) do
    if key:find("^dumbbell") then
        shots[key]={bell=key,ballistic=true,unlimited_hits=true}
    end
end
M.shots=shots

-- Detached projectiles take over damage only once the controller lets go.
-- Target selection is inherited separately, including during controlled flight.
local function continuation(c,prefab,targets,detached)
    c.continuation=c.continuation or {}
    c.continuation[prefab]={targets=targets,detached=detached}
end

function M.strike(d,c)
    local profile=M.melee[d.source_weapon] or {}
    if d.pillow then
        c.knockback={strength=d.pillow,only=profile.knockback_only,radius=Melee.runtime.knockback_radius}
    end
    if profile.knockback_only then return end
    c.native_melee=d.source_weapon
    c.native_attack=not profile.replace_attack
    c.glow=profile.glow
    c.electric=d.electric
    c.native_fire=profile.native_fire
    c.summon=profile.summon
    if c.summon then continuation(c,c.summon.prefab,true) end
    if d.work and #d.work>0 then
        d.work_radius=d.work_radius or d.reach
        c.work={actions=d.work,credit=profile.credit or Melee.work.credit,efficiency=profile.efficiency or 1,tough=profile.tough}
    end
end

local on_launch={"flame","native_flight","orbit_shield","unlimited_hits","stop_on_contact","ballistic"}
local on_landing={"fire_burst","scatter_bait","water_blast","teleport_on_end","bell","return_to_owner","wander","till"}
local on_contact={"fire_burst","repeat_on_pass","filter","staff_hit","chain_bounce"}
function M.projectile(d,c)
    -- Engravings provide presets. Any projectile may also select these
    -- components directly, without referencing an item from the catalog.
    if d.engraving then
        for name,params in pairs(shots[d.engraving]) do c[name]=params end
    end
    local launch,contact,landing=ordered(on_launch,c),ordered(on_contact,c),ordered(on_landing,c)
    if not d.engraving and #launch+#contact+#landing==0 then return end
    c.engraved=true
    if c.ballistic then d.ballistic=true;c.launch_speed=d.speed end
    c.on_launch,c.on_contact,c.on_landing=launch,contact,landing
    if c.bell then continuation(c,c.bell,true) end
    if c.water_blast then continuation(c,c.water_blast.prefab,true) end
    if c.chain_bounce then
        continuation(c,c.chain_bounce.staff,true)
        continuation(c,c.chain_bounce.projectile,true)
    end
    if c.wander or c.return_to_owner then continuation(c,c.native_flight.prefab,c.wander,true) end
end

return M
