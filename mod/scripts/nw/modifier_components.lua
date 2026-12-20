-- Operations are selected at definition time. Only the operations present
-- on the drawn card run, in a fixed order, inside its own block.
local Modifier=require("nw/constants/modifiers")
local Rules=Modifier.rules
local Util=require("nw/util")
local ordered=require("nw/component_order")
local M={}

local function add(b,key,value)
    local m=b.modifiers
    m[key]=(m[key] or 0)+value
end
local function multiply(b,key,value)
    local m=b.modifiers
    m[key]=(m[key] or 1)*value
end

local function guidance(value,old)
    value.turn_rate=math.max(old.turn_rate,value.turn_rate)
    value.acceleration=old.acceleration+value.acceleration
    value.damping=old.damping+value.damping
end
local function wave(value,old)
    value.amplitude=math.min(Rules.amplitude_stack_limit*value.amplitude,old.amplitude+value.amplitude)
end
local stack={
    sine=wave,spiral=wave,homing=guidance,homing_short=guidance,
    homing_rotate=function(v,old) v.turn_rate=math.max(old.turn_rate,v.turn_rate) end,
}
local accumulate={
    giant=function(v,old) v.mult=(old and old.mult or 0)+v.step end,
    shrink=function(v,old) v.mult=(old and old.mult or 1)*v.factor end,
    wet_weak=function(v,old) v.mult=(old and old.mult or 1)*v.factor end,
    chill_touch=function(v,old) v.cold=(old and old.cold or 0)+v.increment end,
}
local function grant(flags,key,value)
    local old=flags[key]
    local combine=accumulate[key] or old and stack[key]
    if combine then combine(value,old) end
    flags[key]=value
end

-- Older stored casts used a plain flag for these effects.
function M.params(key,flag)
    return type(flag)=="table" and flag.params or Modifier.effects[key]
end
function M.effect_damage(flag,params)
    return type(flag)=="table" and flag.effect_damage or params.damage
end

-- Only gameplay parameters enter the cast and its saved payload. Read their
-- current values at draw time so balance changes apply to future casts.
local properties={"hits","bounces","frequency","amplitude","damping","acceleration","turn_rate",
    "radius","distance","duration","duration_min","fraction","heal","explosion_damage","explosive_work",
    "step","factor","speed_factor","increment","effect_damage","params"}
local function flag(b,_,name,d)
    local value={}
    for _,key in ipairs(d.components.properties) do value[key]=d[key] end
    if d.rule then
        for key,rule in pairs(d.rule) do value[key]=Rules[rule] end
    end
    grant(b.modifiers.flags,name,value)
end

local operations={
    damage_add=add,spread_add=add,speed_add=add,tempo=add,
    damage_mult=multiply,lifetime_mult=multiply,speed_mult=multiply,
    pitch_shift=function(b,_,n) local m=b.modifiers;m.pitch=(m.pitch or 0)+n end,
    trajectory=function(b,_,key) b.modifiers.paths[key]=true end,
    imprint=function(b,_,event) b.imprint=b.imprint or event end,
    select_target=function(b,_,category)
        local f=b.modifiers.flags
        f.targets=f.targets or {}
        f.targets[category]=true
    end,
    copies=function(b,_,n,d,limit)
        b.copies=math.min(limit+1,(b.copies or 1)*n)
        if d.copy_damage then b.copy_damage=(b.copy_damage or 1)*d.copy_damage end
    end,
    flag=flag,
}
local order={"select_target","copies","trajectory","imprint","damage_add","damage_mult",
    "spread_add","speed_mult","speed_add","lifetime_mult","pitch_shift","tempo","flag"}

function M.compose(d,c)
    c.modify=ordered(order,d)
    c.draw=d.draws
    if d.flag then c.properties=ordered(properties,d) end
end
function M.apply(b,d,limit)
    local c=d.components
    for _,key in ipairs(c.modify) do operations[key](b,key,d[key],d,limit) end
    if c.grants then
        for key,params in pairs(c.grants) do grant(b.modifiers.flags,key,Util.shallow(params)) end
    end
end

-- An applied modifier takes precedence over the same innate capability.
function M.inherit(flags,grants)
    for key,params in pairs(grants) do
        if not flags[key] then grant(flags,key,Util.shallow(params)) end
    end
end
return M
