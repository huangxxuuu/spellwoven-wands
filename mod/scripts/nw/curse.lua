-- Each caster can leave one short-lived mark per target. The marker owns
-- its expiry and listeners, including when either participant disappears.
local Target=require("nw/targeting")
local Effects=require("nw/spell_effects")
local Components=require("nw/spell_components")
local M={}

function M.contact(s,e,x,z)
    local p,owner=s.p,s.owner
    if not e:IsValid() or not e.components.health or e.components.health:IsDead()
        or not p or p.heal or not p.damage or p.damage<=0 or p.flags.harmless
        or not Effects.live(owner) or not Target.selected(owner,e,p.flags) then return end
    local marks=e._nw_curses
    local previous=marks and marks[owner]
    if Components.of(p).curse then
        if p.secondary then return end
        if previous and previous:IsValid() then previous:Remove() end
        local mark=SpawnPrefab("nw_curse_mark")
        if not mark then return end
        marks=e._nw_curses or {}
        e._nw_curses=marks
        marks[owner]=mark
        mark:AttachMark(e)
        mark._nw_bonus=p.echo_damage*(p.effect_scale or 1)
        mark._nw_source=p.journal_id or p.id
        local function clear() mark:Remove() end
        mark:ListenForEvent("death",clear,e)
        mark:ListenForEvent("death",clear,owner)
        mark:ListenForEvent("onremove",clear,owner)
        mark:ListenForEvent("onremove",function()
            if marks[owner]==mark then marks[owner]=nil end
            if not next(marks) and e._nw_curses==marks then e._nw_curses=nil end
        end)
        mark:DoTaskInTime(p.mark_duration,clear)
    elseif previous and previous:IsValid() then
        local bonus,source=previous._nw_bonus,previous._nw_source
        previous:Remove()
        Target.damage(owner,e,bonus,p.flags,{id=source,_nw_root=p._nw_root})
        Effects.fx("nw_curse_echo",x,z,1.1)
    end
end
return M
