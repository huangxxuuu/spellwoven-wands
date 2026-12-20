local C=require("nw/constants/acquisition").rarity
local T=require("nw/locale").t
local M = { names={T("普通"),T("精良"),T("稀有"),T("史诗")}, weights=require("nw/util").copy(C.weights), tiers={}, pool={} }
local D=require("nw/definitions")
local retired=require("nw/engraved_spells").retired
local legacy_notes=require("nw/arsenal").legacy_notes

local function add(id,tier)
    assert(D.spells[id] and not M.tiers[id],"Invalid rarity entry: "..id)
    assert(C.weights[tier],"Missing rarity: "..id)
    M.tiers[id]=tier
    M.pool[#M.pool+1]=id
end
-- Preserve the historical order of rolls for seeded wands and drops.
for tier,ids in ipairs(C.sets) do
    for id in ids:gmatch("%S+") do add(id,tier) end
end
for _,id in ipairs(D.order) do
    if not M.tiers[id] and not retired[id] and not legacy_notes[id] then
        local d=D.spells[id]
        local tier=C.tiers[id] or d.tier
        if not tier and d.base and d.event then tier=M.tiers[d.base]+1 end
        add(id,tier)
        -- Shrink was inserted beside Giant in the original drop pool.
        if id=="giant_shot" then add("shrink_shot",C.tiers.shrink_shot) end
    end
end
return M
