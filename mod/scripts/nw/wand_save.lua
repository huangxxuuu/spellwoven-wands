-- Validate before handing a detached copy to the runtime. No clock, entity
-- or network state is serialized by this module.
local C=require("nw/constants/wands")
local U=require("nw/util")
local Compiler=require("nw/compiler")
local Generator=require("nw/generator")
local Identity=require("nw/card_identity")
local Cards=require("nw/cards")
local Spells=require("nw/definitions").spells
local M={}

function M.capture(data,total)
    return data and {wand=U.copy(data),cool_total=total} or nil
end

-- Lua's length operator is ambiguous for sparse tables. Empty slots must be
-- explicit false values, otherwise a later item could disappear on re-save.
local function dense_size(list,limit)
    local count,last=0,0
    for k in pairs(list) do
        if not U.finite(k) or k<1 or k>limit or k~=math.floor(k) then return end
        count,last=count+1,math.max(last,k)
    end
    if count==last then return count end
end

local function restore(d)
    if type(d) ~= "table" or d.schema_version ~= C.schema_version or type(d.stats) ~= "table"
        or type(d.runtime) ~= "table" or type(d.cards) ~= "table" then
        return
    end
    local s, r = d.stats, d.runtime
    for _, key in ipairs({"capacity","mana_max","mana_regen","cast_delay","recharge","draw_count","spread"}) do
        if not U.finite(s[key]) then return end
    end
    if s.capacity < C.generation.bounds.capacity[1] or s.capacity > C.generation.bounds.capacity[2] or s.capacity ~= math.floor(s.capacity)
        or s.mana_max < C.generation.bounds.mana_max[1] or s.mana_max > C.generation.bounds.mana_max[2] or s.mana_regen < C.generation.bounds.mana_regen[1] or s.mana_regen > C.generation.bounds.mana_regen[2]
        or s.draw_count < C.generation.bounds.draw_count[1] or s.draw_count > C.generation.bounds.draw_count[2] or s.draw_count ~= math.floor(s.draw_count)
        or s.cast_delay < 0 or s.cast_delay > C.generation.bounds.cast_delay[2] or s.recharge < 0 or s.recharge > C.generation.bounds.recharge[2]
        or s.spread < 0 or s.spread > C.generation.bounds.spread[2] or type(s.shuffle) ~= "boolean" then return end
    if not U.finite(r.mana) or not U.finite(r.remaining_cast) or not U.finite(r.remaining_recharge)
        or not U.finite(r.reload_delta) or not U.finite(r.rng_state)
        or r.rng_state < 1 or r.rng_state > C.max_rng_state or r.rng_state ~= math.floor(r.rng_state)
        or type(r.deck) ~= "table" or type(r.discard) ~= "table" then return end
    if dense_size(d.cards,s.capacity)~=s.capacity then return end
    local data = U.copy(d)
    if data.always_cast~=nil and data.always_cast~=false then
        if type(data.always_cast)~="string" then return end
        data.always_cast=Cards.migrate_id(data.always_cast)
        local def=Spells[data.always_cast]
        if not def or def.kind~="modifier" then return end
    end
    for _, card in ipairs(data.cards) do
        if card ~= false then
            if type(card)~="table" or type(card.spell_id)~="string" then return end
            card.spell_id=Cards.migrate_id(card.spell_id)
            if not Cards.codes[card.spell_id] or not Spells[card.spell_id] then return end
        end
    end
    if not U.finite(s.sanity_conversion) or s.sanity_conversion<=0 then
        data.stats.sanity_conversion=Generator.sanity_conversion
    end
    if not U.finite(data.config_revision) or data.config_revision<1 or data.config_revision>=4294967295
        or data.config_revision~=math.floor(data.config_revision) then data.config_revision=1 end
    Identity.repair(data)
    local ids={}
    for _,card in ipairs(data.cards) do
        if card and not Compiler.is_passive(card) then ids[card.card_uid]=true end
    end
    r = data.runtime
    r.mana = math.max(0, math.min(s.mana_max, r.mana))
    r.remaining_cast = math.max(0, r.remaining_cast)
    r.remaining_recharge = math.max(0, r.remaining_recharge)
    local seen, valid = {}, true
    for _, area in ipairs({r.deck, r.discard}) do
        if not dense_size(area,s.capacity) then valid=false;break end
        for _, id in ipairs(area) do
            if not Identity.valid(id) or not ids[id] or seen[id] then valid=false;break end
            seen[id] = true
        end
    end
    for id in pairs(ids) do if not seen[id] then valid = false end end
    -- A completed draw refills an exhausted deck before saving.
    if not valid or (next(ids)~=nil and next(r.deck)==nil) then
        local restored = Compiler.initial(data.cards, s, r.rng_state)
        restored.mana = r.mana
        restored.remaining_cast = r.remaining_cast
        restored.remaining_recharge = math.max(r.remaining_recharge, s.recharge)
        data.runtime = restored
    end
    require("nw/wand_factory").upgrade(data)
    require("nw/visual").upgrade(data)
    return data
end

function M.restore(saved)
    local d=type(saved)=="table" and saved.wand or nil
    local data=restore(d)
    if not data then
        -- Quarantine keeps these IDs alive, even beyond a hole in a slot list.
        if type(d)=="table" then
            Identity.observe(d.wand_uid)
            if type(d.cards)=="table" then
                for _,card in pairs(d.cards) do
                    if type(card)=="table" then Identity.observe(card.card_uid) end
                end
            end
        end
        return
    end
    local r=data.runtime
    local remaining=math.max(r.remaining_cast,r.remaining_recharge)
    local total=U.finite(saved.cool_total) and saved.cool_total or 0
    return data,remaining>0 and math.max(remaining,total) or 0
end

return M
