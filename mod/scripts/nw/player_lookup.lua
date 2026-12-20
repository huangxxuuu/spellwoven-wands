-- The live roster is authoritative, including during migration. An index is
-- a hint only. Never remember absence or hold a departed entity alive.
local slots=setmetatable({},{__mode="k"})
local by_userid=setmetatable({},{__mode="v"})
local M={}

function M.contains(player)
    local roster=AllPlayers
    if not roster then return false end
    local slot=slots[player]
    if slot and roster[slot]==player then return true end
    for i,other in ipairs(roster) do
        if other==player then slots[player]=i;return true end
    end
    slots[player]=nil
    return false
end

function M.find(userid)
    local roster=AllPlayers
    if not userid or not roster then return end
    local player=by_userid[userid]
    local slot=player and slots[player]
    if slot and roster[slot]==player and player.userid==userid then return player end
    for i,other in ipairs(roster) do
        if other.userid==userid then
            slots[other],by_userid[userid]=i,other
            return other
        end
    end
    by_userid[userid]=nil
end

return M
