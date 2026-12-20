-- One plain recipe per definition. The compiler changes numbers on the shot,
-- never the recipe. Timers, hit sets and other live state belong to the entity.
local Modifiers=require("nw/modifier_components")
local Shots=require("nw/shot_components")
local Fields=require("nw/field_components")
local Weapons=require("nw/weapon_components")
local Copy=require("nw/util").copy
local M={plain_projectile={projectile=true}}

local recipes={
    projectile=function(d,c)
        c.projectile=true
        c.accept_imprint=true
        if c.speed_growth then c.speed_growth.base=d.speed end
        Weapons.projectile(d,c)
    end,
    field=function(d,c)
        c.field,c.timed=true,true
        Fields.compose(d,c)
    end,
    melee=function(d,c)
        c.melee=true
        if d.source_weapon then Weapons.strike(d,c) end
    end,
    note=function(d,c)
        c.prefab="nw_chord_d"
    end,
}

-- The kind supplies the carrier. A card adds individual capabilities, e.g.
-- components={slow={speed_multiplier=.6,duration=2},end_blast={radius=1}}.
function M.compose(d,tone)
    local c=d.components or {}
    local recipe=recipes[d.kind]
    if recipe then recipe(d,c) end
    if tone then c.tone=tone end
    if d.innate then c.grants=d.innate end
    if d.kind=="modifier" or d.kind=="multicast" then
        Modifiers.compose(d,c)
    elseif recipe or d.kind=="instant" then
        Shots.compose(d,c)
    end
    d.components=c
    return c
end

-- Alternate catalogs can mix registered cards and raw definitions. Bind each
-- used definition once per compilation without modifying the caller's tables.
function M.catalog(definitions)
    return setmetatable({},{__index=function(cache,id)
        local d=definitions[id]
        if not d then return end
        d=Copy(d)
        d.id=d.id or id
        M.compose(d)
        cache[id]=d
        return d
    end})
end

-- Saved payloads from before composition have only an identity and their
-- frozen numerical parameters. Resolve the missing recipe without recompiling.
local empty={}
local legacy_instant={explosion={instant="blast"}}
local spells
function M.of(p)
    if not p then return empty end
    if p.components then return p.components end
    local source=p.engraving or p.source_weapon
    local id=p.id or p.base
    if not id and not source then return empty end
    if p.kind=="instant" and legacy_instant[id] then return legacy_instant[id] end
    spells=spells or require("nw/definitions").spells
    local d=spells[id] or spells[p.base] or source and spells["edge_"..source]
    return d and d.components or empty
end

return M
