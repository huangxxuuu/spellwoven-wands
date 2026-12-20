-- Keep registration order explicit. It determines RPC identifiers, component
-- wrapper order, and which localized definitions are visible at first require.
local M={}
local T=require("nw/locale").t

function M.configure(env,G)
    require("nw/locale").install(env,G)
    require("nw/base_damage").install(env,G)
    require("nw/balance").install(env,G)
    require("nw/trail_budget").install(env,G)
    require("nw/limit_feedback").install(env,G)
    require("nw/dummy_trials").install(env)
end

local function inventory(env,G)
    env.RegisterInventoryItemAtlas("images/inventoryimages/nw_icons.xml", "nw_wand.tex")
    local Visual=require("nw/visual")
    for code=0,Visual.count-1 do
        local atlas=Visual.atlas(code)
        env.RegisterInventoryItemAtlas(atlas,Visual.icon(code)..".tex")
        env.RegisterInventoryItemAtlas(atlas,Visual.icon(code,true)..".tex")
    end
    for _,id in G.ipairs(require("nw/cards").order) do
        env.RegisterInventoryItemAtlas("images/inventoryimages/nw_icons.xml", "nw_spell_"..id..".tex")
    end
    for _,card in G.ipairs(require("nw/expansion")) do
        G.STRINGS.NAMES["NW_"..G.string.upper(card.id)]=card.name
    end
    G.STRINGS.NAMES.NW_SPORE_SENTRY=T("荚刺哨株")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_SPORE_SENTRY=T("短暂生长的哨株，会被怪物击倒。")
    G.STRINGS.NAMES.NW_SPORE_BALL_FLIGHT=T("蘑菇孢球")
    G.STRINGS.NAMES.NW_EDGE_YELLOWSTAFF=T("矮星")
    G.STRINGS.NAMES.NW_EDGE_OPALSTAFF=T("极光")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_EDGE_YELLOWSTAFF=T("法术唤出的矮星，带来光亮与温暖。")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_EDGE_OPALSTAFF=T("法术唤出的极光，散发清冷的光芒。")
    G.STRINGS.NAMES.NW_WAND = T("织法之杖")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_WAND = T("等待注入法术的实验法杖。")
end

local function components(env)
    env.AddReplicableComponent("nw_wand")
    env.AddComponentPostInit("inventory",require("nw/orbit_shield").install_inventory)
    env.AddComponentPostInit("combat",require("nw/orbit_shield").install_combat)
    require("nw/dark_fog").install(env)
    env.AddComponentPostInit("temperature",require("nw/giant_stars").temperature)
    env.AddComponentPostInit("inventoryitemtemperature",require("nw/giant_stars").item_temperature)
    env.AddComponentPostInit("sanity",require("nw/giant_stars").sanity)
end

local function stations(env,G)
    G.STRINGS.NAMES.NW_TARGET_DUMMY=T("法杖测试靶")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_TARGET_DUMMY=T("1000 生命的测试靶，不会反击。")
    G.STRINGS.NAMES.NW_SPELLCARD=T("法术卡")
    G.STRINGS.NAMES.NW_WORKBENCH=T("奥术台")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_SPELLCARD=T("靠近奥术台，点击法杖面板安装。")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_WORKBENCH=T("靠近它制作法杖、刻写和更换法术卡。")
    env.AddMinimapAtlas("images/inventoryimages/nw_stations.xml")
    G.STRINGS.NAMES.NW_ENGRAVER=T("武器刻印台")
    G.STRINGS.RECIPE_DESC.NW_ENGRAVER=T("刻写武器与工具的法术卡。")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_ENGRAVER=T("放入两件同种武器，用晶笔刻写它们的力量。")
    G.STRINGS.NAMES.NW_DISASSEMBLER=T("奥术分解炉")
    G.STRINGS.RECIPE_DESC.NW_DISASSEMBLER=T("将附近地上的法术卡和法杖分解为粉尘。")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_DISASSEMBLER=T("持续操作时分解四单位内的物品。随时走开即可停止。")
end

local function systems(env,G)
    require("nw/dustbox").install(env)
    local developer_options=require("nw/performance_settings").enabled
    require("nw/crafting").install(env)
    require("nw/rewards").install(env)
    require("nw/first_boss_reward").install(env)
    require("nw/spelljournal").install(env)
    require("nw/journal_damage").install(env)
    require("nw/balance_damage").install(env)
    G.STRINGS.NAMES.NW_SPELLPILE=T("法术牌堆")
    G.STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_SPELLPILE=T("打开可以逐张取出法术卡。")
    require("nw/cardpile").install(env)
    require("nw/wand_container").install(env)
    require("nw/wand_naming").install(env)
    require("nw/recycle").install(env)
    require("nw/guard_ring").install(env)
    require("nw/wand_damage").install(env)
    if developer_options then
        env.AddSimPostInit(function()
            if G.TheWorld.ismastersim then
                require("nw/dev_commands").install(G, G.TheWorld)
            end
        end)
    end
end

function M.install(env,G)
    require("nw/performance_settings").start(env,G)
    inventory(env,G)
    components(env)
    stations(env,G)
    systems(env,G)
    require("nw/interaction_setup").install(env,G)
end

return M
