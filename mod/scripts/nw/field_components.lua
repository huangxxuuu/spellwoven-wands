local ordered=require("nw/component_order")
local M={}

-- Install the break callback before the sensor, and finish any synchronous
-- effects before scheduling future ticks.
local startup={"pass_creatures","track","follower_health","decoy_health","water","footprint","fall",
    "on_break","proximity","on_spawn","pulses","scan","guard","seek","melee"}
local area={"release","pulse","burst","blast","detonate","water","extinguish","splash"}
local targets={"impact","heal","taunt","pull","wet","electric"}
local function bind(op)
    op.area=ordered(area,op)
    if op.targets or op.shape then op.per_target=ordered(targets,op) end
end

function M.compose(d,c)
    if d.breakable then c.breakable=true end
    if d.native_field then
        c.native_field=d.native_field
        c.ignore_walls,c.infinite_pierce=true,true
    end
    if c.crystal then
        c.origin="feet"
        c.ground,c.permanent=true,true
        c.burst_fx="nw_crystal_burst_fx"
        c.on_break={blast=true}
    end
    if c.field_shot then c.field_shot.id=c.field_shot.id or d.id end
    local pulses=c.pulses
    if pulses and pulses.count then
        pulses.times={}
        for i=1,pulses.count do pulses.times[i]=i*pulses.interval-(pulses.advance or 0) end
    end
    if c.on_break then bind(c.on_break) end
    if c.on_spawn then bind(c.on_spawn) end
    if c.on_expire then bind(c.on_expire) end
    if pulses then bind(pulses.effect) end
    if c.scan then bind(c.scan.effect) end
    if c.proximity and c.proximity.effect then bind(c.proximity.effect) end
    c.startup=ordered(startup,c)
end
return M
