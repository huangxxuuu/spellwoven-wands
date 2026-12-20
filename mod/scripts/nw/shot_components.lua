-- Flat properties are the live values used by balance, descriptions, and
-- saved casts. Each component reads them only after the whole block is drawn.
local Bounds=require("nw/constants/limits")
local Rules=require("nw/constants/modifiers").rules
local Spread=require("nw/constants/projectiles").defaults.halfangle
local Audio=require("nw/constants/audio").timing
local Limits=require("nw/spell_limits")
local Modifiers=require("nw/modifier_components")
local ordered=require("nw/component_order")
local M={}

local function damage(n) return math.max(0,math.min(Bounds.max_damage,n)) end
local apply={}
function apply.damage(p,m)
    local divisor=p.components.share_damage_bonus and p.count or 1
    p.damage=damage((p.damage+m.damage_add/divisor)*(m.damage_mult or 1))
end
function apply.growth_damage(p,m) p.growth_damage=p.growth_damage*(m.damage_mult or 1) end
function apply.jump_damage(p,m) p.jump_damage=damage(p.jump_damage+m.damage_add) end
function apply.native_growth(p,m) p.growth_mult=m.damage_mult or 1 end
function apply.projectile(p,m,spread)
    p.speed=math.max(Bounds.min_speed,math.min(Limits.max_speed,p.speed*m.speed_mult+m.speed_add))
    local lifetime=p.lifetime*m.path_mult
    if m.flags.orbit then lifetime=math.max(Rules.orbit_min_lifetime,lifetime*Rules.orbit_lifetime_multiplier) end
    p.lifetime=math.max(Bounds.min_lifetime,lifetime*m.lifetime_mult)
    p.flight_lifetime_mult=m.lifetime_mult
    p.spread=math.max(0,(p.halfangle or Spread)*spread/Spread+m.spread_add)
end
function apply.timed(p,m) p.field_lifetime_mult=m.lifetime_mult end
function apply.field(p,m)
    p.child_modifiers={speed_mult=m.speed_mult,speed_add=m.speed_add,lifetime_mult=m.lifetime_mult}
    p.speed=math.min(Limits.max_speed,(p.speed or 0)*m.speed_mult+m.speed_add)
    p.field_drive=p.speed>0
end
function apply.fuse(p,m)
    p.fuse_mult=m.lifetime_mult
    p.native_damage_add=m.damage_add
    p.native_damage_mult=m.damage_mult or 1
end
function apply.tone(p,m)
    local tempo=m.tempo or 0
    p.beats=tempo>0 and Audio.half_beat or tempo<0 and Audio.double_beat or Audio.normal_beat
end
function apply.grants(p) Modifiers.inherit(p.flags,p.components.grants) end

local order={"damage","growth_damage","jump_damage","native_growth","projectile",
    "timed","field","fuse","tone","grants"}
local contact={"swap","heal","burst_on_contact"}
local after_hit={"slow","mark_note","consume_note"}
local function optional(order,c)
    local keys=ordered(order,c)
    if #keys>0 then return keys end
end
function M.compose(d,c)
    local keys={}
    for _,key in ipairs(order) do
        if (c[key] or d[key]) and not (key=="damage" and d.no_impact_damage) then
            keys[#keys+1]=key
        end
    end
    c.prepare=keys
    if d.heal then c.heal=true end
    c.contact=optional(contact,c)
    c.after_hit=optional(after_hit,c)
    if c.engraved or c.damage_stages or c.electric_hit or c.after_hit and not c.modified_hit_only then
        c.full_impact=true
    end
end
function M.apply(p,m,spread)
    local c=p.components
    for _,key in ipairs(c.prepare) do apply[key](p,m,spread) end
    if (c.projectile or c.field) and p.flags.harmless then
        p.damage,p.burn_damage,p.freeze,p.planar=0,nil,nil,nil
    end
end
return M
