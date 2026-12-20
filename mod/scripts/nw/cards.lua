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
function M.migrate_id(id)
    return migrated[id] or id
end

-- A zero code can reach the replica before the unknown-card tag.
function M.is_unknown(card)
    return card:HasTag("nw_unknown_card") or card._spell~=nil and card._spell:value()==0
end

local registered=require("nw/card_codes")
local definitions=require("nw/definitions")
local stride=require("nw/constants/protocol").card_stride
M.codes=registered.active
M.bycode={}
local function bind(code,id)
    assert(type(code)=="number" and code>0 and code<stride and code==math.floor(code),
        "Card code out of range: "..tostring(id))
    assert(not M.bycode[code],"Duplicate card code: "..code)
    assert(definitions.spells[id] and M.codes[id],"Unknown card code target: "..id)
    M.bycode[code]=id
end
for code,id in pairs(registered.retired) do bind(code,id) end
for id,code in pairs(M.codes) do bind(code,id) end
local listed={}
for _,id in ipairs(M.order) do listed[id]=true end
for _,id in ipairs(definitions.order) do
    assert(M.codes[id],"Missing permanent card code: "..id)
    if not listed[id] then M.order[#M.order+1]=id end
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
