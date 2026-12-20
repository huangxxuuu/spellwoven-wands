local Hooks=require("nw/combat_hooks")
local Components=require("nw/spell_components")
local M={}
function M.tag(inst,p)
    if not inst or not p then return end
    local continuation=Components.of(p).continuation
    local mode=continuation and continuation[inst._nw_native_prefab or inst.prefab]
    if mode and not (mode.detached and inst._nw_controller) then
        inst._nw_native_base_multiplier=p.base_damage_multiplier or 1
    end
end
local adapt_attacked=Hooks.adapter(function(attacked)
    return function(self,attacker,damage,weapon,stimuli,spdamage,...)
        local rate=weapon and weapon._nw_native_base_multiplier or attacker and attacker._nw_native_base_multiplier
        if not rate then return attacked(self,attacker,damage,weapon,stimuli,spdamage,...) end
        local from=self.redirected_from
        local forwarded=from and from.components and from.components.combat
            and from.components.combat._nw_native_base_forward
        if forwarded and forwarded.pending and forwarded.attacker==attacker and forwarded.weapon==weapon then
            forwarded.pending=false
        else
            damage=damage and damage*rate
            if spdamage then spdamage=Hooks.scale_special(spdamage,rate) end
        end
        local previous=self._nw_native_base_forward
        self._nw_native_base_forward={attacker=attacker,weapon=weapon,pending=true}
        return Hooks.restore(self,"_nw_native_base_forward",previous,
            pcall(attacked,self,attacker,damage,weapon,stimuli,spdamage,...))
    end
end)
function M.wrap_combat(combat)
    if combat._nw_native_base_wrapped then return end
    combat._nw_native_base_wrapped=true
    Hooks.wrap_attacked(combat,adapt_attacked)
end
return M
