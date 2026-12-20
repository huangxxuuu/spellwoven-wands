local M={}
local shallow=require("nw/util").shallow
local Components=require("nw/spell_components")
local empty={}
local ignored=setmetatable({},{__mode="k"})
local aftermath=setmetatable({},{__mode="k"})
function M.exempt(p)
    return Components.of(p).ignore_selection==true
end
function M.flags(p,stage)
    local flags=p and p.flags or empty
    local followup=stage=="aftermath"
    if not followup and (not flags.targets or not M.exempt(p)) then return flags end
    if followup and flags._nw_target_bypass then return flags end
    local cache=followup and aftermath or ignored
    local view=cache[flags]
    if not view then
        view={}
        for k,v in pairs(flags) do if k~="targets" then view[k]=v end end
        if followup then view._nw_target_bypass=true end
        cache[flags]=view
    end
    return view
end
function M.infinite_pierce(p)
    return Components.of(p).infinite_pierce==true
end
-- Blasts and the decoy's last pulse can reach players by default. Apply
-- this exception only to that recipient, never to the shared spell flags.
function M.player_splash(p)
    local hit=shallow(p)
    hit.flags=shallow(p.flags)
    hit.flags.targets={self=true,players_other=true}
    return hit
end
return M
