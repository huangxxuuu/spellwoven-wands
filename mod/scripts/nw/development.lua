local M={}
local suites={
    loot_only="nw/smoke_loot_only",
    balance="nw/smoke_balance",
    dark_fog="nw/smoke_dark_fog",
    dustbox="nw/smoke_dustbox",
    crafting="nw/smoke_crafting_filter",
    journal="nw/smoke_spelljournal",
    wands="nw/smoke_wand_generation",
    revision="nw/smoke_revision",
    bag_bonus="nw/smoke_bag_bonus",
    scenes="nw/smoke_test_scenes",
    cleanup="nw/smoke_motion_cleanup",
    bounds="nw/smoke_world_bounds",
}

function M.install(env,G,mode)
    env.AddSimPostInit(function()
        local world=G.TheWorld
        if not world.ismastersim then return end
        local suite=suites[mode]
        if suite then
            world:DoTaskInTime(2,G.require(suite).run)
        else
            world:DoTaskInTime(2,function()
                G.require("nw/smoke_default").run(env,G)
            end)
        end
    end)
end

return M
