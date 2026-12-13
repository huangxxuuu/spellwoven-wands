local M={order={"spark","arrow","heavy","scatter","double","triple","speed_up","speed_down","damage_up","precision",
    "fire","frost","sine","spiral","homing","bounce","pierce","explosion","chain","knockback","leech","light"}}
local Info=require("nw/spell_info")
M.names=Info.names;M.short=Info.short;M.playable=Info.playable
local migrated={
    spark_vfx="spark",
    trigger_hit="spark_hit",
    trigger_timer="spark_timer",
    weak_homing="homing_rotate",
    target_players_all="target_players_other",
}
local retired_codes={
    [23]="spark_hit",
    [24]="spark_timer",
    [25]="homing_rotate",
    [193]="target_players_other",
    [229]="spark",
}
M.codes={}
M.bycode={}
for code,id in pairs(retired_codes) do M.bycode[code]=id end
function M.migrate_id(id)
    return migrated[id] or id
end
local next_code=0
local function assign(id)
    repeat next_code=next_code+1 until not retired_codes[next_code]
    M.codes[id]=next_code;M.bycode[next_code]=id
end
for _,id in ipairs(M.order) do assign(id) end
for _,id in ipairs(require("nw/definitions").order) do
    if not M.codes[id] then
        M.order[#M.order+1]=id
        assign(id)
    end
end
function M.encode(cards,capacity)
    local result={}
    for i=1,capacity do result[i]=tostring(cards[i] and M.codes[cards[i].spell_id] or 0) end
    return table.concat(result,",")
end
function M.decode(s)
    local result={}
    for value in string.gmatch(s,"[^,]+") do result[#result+1]=M.bycode[tonumber(value)] or false end
    return result
end
return M
