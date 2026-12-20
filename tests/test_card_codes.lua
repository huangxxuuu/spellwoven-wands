local Cards=require("nw/cards")
local registry=require("nw/card_codes")
-- Fingerprint of every decode slot in 2afa99df, including the five aliases.
local fingerprint=0
for code=1,236 do
    local id=assert(Cards.bycode[code])
    local s=code.."="..id..";"
    for i=1,#s do fingerprint=(fingerprint*131+s:byte(i))%2147483647 end
    if not registry.retired[code] then assert(Cards.codes[id]==code) end
end
assert(fingerprint==296408913,"a legacy card number changed")
local old=Cards.decode("23,24,25,193,229,0")
assert(old[1]=="spark_hit" and old[2]=="spark_timer" and old[3]=="homing_rotate")
assert(old[4]=="target_players_other" and old[5]=="spark" and old[6]==false)
local D=require("nw/definitions")
local Info=require("nw/spell_info")
local Rarity=require("nw/card_rarity")
assert(Info.playable==D.playable)
local Locale=require("nw/locale")
assert(Info.names.pierce=="穿透" and Locale.translate(Info.names.pierce,"en")=="Piercing")
assert(Info.names.whirl=="旋斧攻击" and Locale.translate(Info.names.whirl,"en")=="Spinning Axe Attack")
for _,id in ipairs(D.order) do
    assert(Info.playable[id] and Info.names[id] and Info.short[id] and Info.effects[id],id)
end
-- Preserve the original order and tiers when deriving the pool from recipes.
local roll_hash=0
for i=1,198 do
    local id=Rarity.pool[i]
    local entry=id.."="..Rarity.tiers[id]..";"
    for k=1,#entry do roll_hash=(roll_hash*131+entry:byte(k))%2147483647 end
end
assert(roll_hash==1984393121,"seeded pool order or tiers changed")
D.spells.added={}
table.insert(D.order,1,"added")
local function with_code(code)
    registry.active.added=code
    package.loaded["nw/cards"]=nil
    return require("nw/cards")
end
for _,code in ipairs({0,1,23,65536,7.25}) do
    assert(not pcall(with_code,code),"accepted an invalid or occupied code")
end
assert(not pcall(with_code,nil),"forgotten registration must not renumber the existing cards")
for _,code in ipairs({256,65535}) do
    local extended=with_code(code)
    assert(extended.codes.spark==1 and extended.codes.tiny_ghost==236)
    assert(extended.decode(extended.encode({{spell_id="added"}},1))[1]=="added")
end
print("card codes: all 236 legacy slots, aliases, insertion order, rejection and 16-bit IDs")
