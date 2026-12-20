local Bounds=require("nw/constants/limits")
local Rules=require("nw/constants/modifiers").rules
local U=require("nw/util")
local Modifiers=require("nw/modifier_components")
local Shots=require("nw/shot_components")
local size_keys={"radius","reach","width","work_radius"}
local M={modify=Modifiers.apply}

function M.new(blocks,depth)
    local b={id=#blocks+1,depth=depth,projectiles={},delay=0,
        modifiers={damage_add=0,speed_mult=1,speed_add=0,lifetime_mult=1,spread_add=0,flags={},paths={}}}
    blocks[#blocks+1]=b
    return b
end

local function scale(p,mult)
    p.size_mult=mult
    for _,key in ipairs(size_keys) do
        if p[key] then p[key]=p[key]*mult end
    end
end

-- Finalize after all draws, so later lanes affect earlier shots. Payloads
-- get a new block with their own modifiers and never inherit the parent.
function M.finalize(blocks,stats)
    local cooldown_floor=0
    for _,b in ipairs(blocks) do
        local m=b.modifiers
        local paths=0
        for _ in pairs(m.paths) do paths=paths+1 end
        m.path_mult=1+Rules.path_lifetime_bonus*math.min(Rules.path_bonus_limit,paths)
        local pitch=m.pitch and math.max(-Bounds.max_pitch,math.min(Bounds.max_pitch,m.pitch))
        local has_flags=next(m.flags)~=nil
        local giant,shrink=m.flags.giant,m.flags.shrink
        local size=(giant or shrink) and math.max(Bounds.min_size,(giant and giant.mult or 1)*(shrink and shrink.mult or 1))
        for _,p in ipairs(b.projectiles) do
            cooldown_floor=math.max(cooldown_floor,p.cooldown or 0)
            p.flags=has_flags and U.copy(m.flags) or {}
            p.pitch,p.spread=pitch,0
            if size then scale(p,size) end
            Shots.apply(p,m,stats.spread)
        end
    end
    return cooldown_floor
end
return M
