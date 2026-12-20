local C=require("nw/compiler")
local Casting=require("nw/constants/casting")
local M={}
local WORKBENCH={"nw_workbench"}
local EXCLUDE={"INLIMBO"}
function M.near(player)
    local x,y,z=player.Transform:GetWorldPosition()
    return #TheSim:FindEntities(x,y,z,Casting.edit_range,WORKBENCH,EXCLUDE)>0
end

-- Called once for the final native slot layout after advancing the clock.
function M.rebuild(data,previous,revision)
    local runtime=C.initial(data.cards,data.stats,previous.rng_state)
    runtime.mana=previous.mana
    runtime.remaining_cast=previous.remaining_cast
    runtime.remaining_recharge=math.max(previous.remaining_recharge,data.stats.recharge)
    data.runtime=runtime
    data.config_revision=revision+1
end

return M
