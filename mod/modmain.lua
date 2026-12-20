local Bootstrap=GLOBAL.require("nw/bootstrap")
Bootstrap.configure(env,GLOBAL)

PrefabFiles = { "nw_wand", "nw_cross_fields", "nw_passives", "nw_return_anchor", "nw_wand_visual", "nw_projectile", "nw_elemental_hit_fx", "nw_end_beam_burst_fx", "nw_tool_land_fx", "nw_field_stage_fx", "nw_target_dummy", "nw_spell_punchingbag", "nw_spellcard", "nw_spellpile", "nw_workbench", "nw_disassembler", "nw_materials", "nw_dustbox", "nw_emberlamp", "nw_spell_fx", "nw_garden", "nw_expansion_fx", "nw_staff_stars", "nw_native_projectiles", "nw_gunpowder", "nw_dark_fog", "nw_elemental_trail_fx" }
Assets={Asset("ANIM","anim/nw_hold_cast.zip"),Asset("ATLAS","images/nw_guide.xml"),Asset("IMAGE","images/nw_guide.tex"),Asset("ATLAS","images/inventoryimages/nw_stations.xml"),Asset("IMAGE","images/inventoryimages/nw_stations.tex"),
    Asset("SOUNDPACKAGE","sound/nw_instruments.fev"),Asset("SOUND","sound/nw_instruments.fsb"),
    Asset("ATLAS","images/nw_hud.xml"),Asset("IMAGE","images/nw_hud.tex"),
    Asset("ATLAS","images/nw_arcane_ui.xml"),Asset("IMAGE","images/nw_arcane_ui.tex"),
    Asset("ATLAS","images/nw_keycap.xml"),Asset("IMAGE","images/nw_keycap.tex")}

Bootstrap.install(env,GLOBAL)

local development_smoke=GetModConfigData("development_smoke")
if development_smoke then
    GLOBAL.require("nw/development").install(env,GLOBAL,development_smoke)
end
