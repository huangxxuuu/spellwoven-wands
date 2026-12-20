local Copy=require("nw/util").copy
local groups={
    projectile=require("nw/constants/projectiles").cards,
    field=require("nw/constants/fields").cards,
    modifier=require("nw/constants/modifiers").cards,
    multicast=require("nw/constants/multicast").cards,
    melee=require("nw/constants/melee").cards,
    instant=require("nw/constants/instant").cards,
    note=require("nw/constants/audio").cards,
}
local M={}
function M.get(kind,id)
    local template=assert(groups[kind] and groups[kind][id],"Unknown card parameters: "..tostring(id))
    local d=Copy(template)
    -- Visuals, descriptions and simulation read the same authored clocks.
    local c=d.components
    if c and c.damage_stages then
        c.damage_stages.times=template.components.damage_stages.times
        if c.speed_growth then c.speed_growth.stages=c.damage_stages.times end
    end
    if c and c.pulses then c.pulses.times=template.components.pulses.times end
    d.id,d.kind=id,kind
    return d
end
return M
