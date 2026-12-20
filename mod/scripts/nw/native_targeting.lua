local C=require("nw/constants/native_effects").bounce
local Target=require("nw/targeting")
local Hooks=require("nw/combat_hooks")
local Adapter=require("nw/native_adapter")
local Components=require("nw/spell_components")
local M={}
local COMBAT_TARGET={components={"health","combat"}}
local DEFAULT_TARGET={default=true}
local BOUNCE_EXCLUDE={"INLIMBO","notarget","flight","invisible","noattack","hiding"}
function M.accepts(owner,e,p,predicate)
    local flags=Target.flags(p)
    if not (flags and flags.targets) then return not predicate or predicate(owner,e) end
    return Target.accepts(owner,e,flags,DEFAULT_TARGET) and (not predicate or predicate(owner,e))
end
function M.tag(inst,owner,p)
    local continuation=Components.of(p).continuation
    local name=inst and (inst._nw_native_prefab or inst.prefab)
    local mode=continuation and continuation[name]
    if mode and mode.targets then
        local flags=Target.flags(p)
        inst._nw_native_targets=flags and flags.targets
            and {owner=owner,flags=require("nw/util").copy(flags)} or nil
    end
end
function M.context(inst) return inst and inst._nw_native_targets end
function M.permits(inst,e)
    local source=M.context(inst)
    return not source or Target.accepts(source.owner,e,Target.flags(source))
end
local function source_for(attacker,weapon,projectile)
    return weapon and weapon._nw_native_targets or projectile and projectile._nw_native_targets
        or attacker and attacker._nw_native_targets
end
local adapt_attacked=Hooks.adapter(function(attacked)
    return function(self,attacker,damage,weapon,...)
        local source=source_for(attacker,weapon)
        if source and not Target.accepts(source.owner,self.redirected_from or self.inst,Target.flags(source),COMBAT_TARGET) then return false end
        return attacked(self,attacker,damage,weapon,...)
    end
end)
local adapt_attack=Hooks.adapter(function(attack)
    return function(self,target,weapon,projectile,stimuli,...)
        local source=source_for(self.inst,weapon,projectile)
        if not source then return attack(self,target,weapon,projectile,stimuli,...) end
        target=target or self.target
        if not Target.accepts(source.owner,target,Target.flags(source),COMBAT_TARGET) then return end
        if target:HasTag("player") then
            if not target.components.combat:CanBeAttacked() then return end
            local damage,special=self:CalcDamage(target,weapon)
            local result=Adapter.pack(target.components.combat:GetAttacked(self.inst,damage,weapon,stimuli,special))
            if weapon and weapon.components.weapon and target:IsValid() then
                weapon.components.weapon:OnAttack(self.inst,target,projectile)
            end
            return unpack(result,1,result.n)
        end
        return attack(self,target,weapon,projectile,stimuli,...)
    end
end)
function M.wrap_combat(combat)
    if combat._nw_targeting_wrapped then return end
    combat._nw_targeting_wrapped=true
    Hooks.wrap_attacked(combat,adapt_attacked)
    local attack=combat.DoAttack
    if attack then combat.DoAttack=adapt_attack(attack) end
end

local adapt_hit=Hooks.adapter(function(hit)
    return function(self,target,...)
        if not M.permits(self._nw_target_source,target) then return self:Miss(target) end
        return hit(self,target,...)
    end
end)
local adapt_update=Hooks.adapter(function(update)
    return function(self,...)
        if self.target and not M.permits(self._nw_target_source,self.target) then return self:Miss(self.target) end
        return update(self,...)
    end
end)
local function protect_projectile(inst,flight,changes)
    if not flight._nw_targeting_wrapped then
        if flight.Hit then Adapter.stage(changes,flight,"Hit",flight.Hit,adapt_hit(flight.Hit)) end
        if flight.OnUpdate then Adapter.stage(changes,flight,"OnUpdate",flight.OnUpdate,adapt_update(flight.OnUpdate)) end
    end
    if not Adapter.install(changes) then return false end
    flight._nw_target_source=inst
    flight._nw_targeting_wrapped=true
    return true
end
function M.projectile(inst)
    local flight=inst.components.projectile
    return flight and protect_projectile(inst,flight,{})
end

local function preferred(e,hostile,recent,same,best)
    if hostile~=best.hostile then return hostile end
    if (recent==0)~=(best.recent==0) then return recent==0 end
    if recent~=best.recent then return recent<best.recent end
    if same~=best.same then return same end
    return e.GUID<best.entity.GUID
end
local function bounce_target(self,x,z,previous)
    local context=M.context(self)
    if not context then return end
    local choice
    for _,e in ipairs(TheSim:FindEntities(x,0,z,C.search_radius,nil,BOUNCE_EXCLUDE)) do
        if e~=previous and e.entity:IsVisible() and Target.accepts(context.owner,e,Target.flags(context)) then
            local recent=0
            if self.recenttargets then
                for i,v in ipairs(self.recenttargets) do if v==e then recent=i;break end end
            end
            local hostile,same=e:HasTag("hostile"),e.prefab==previous.prefab
            if not choice or preferred(e,hostile,recent,same,choice) then
                choice=choice or {}
                choice.entity,choice.recent,choice.hostile,choice.same=e,recent,hostile,same
            end
        end
    end
    return choice
end

function M.bounce(inst)
    if not M.context(inst) then return true end
    local flight=inst.components and inst.components.projectile
    if not flight or type(inst.DoTaskInTime)~="function" then return false end
    local hit=flight.onhit
    if inst._nw_target_bounce then return hit==inst._nw_target_bounce end
    local search=Adapter.upvalue(hit,"TryBounce",C.upvalue_limit)
    local source="prefabs/brilliance_projectile_fx.lua"
    if not Adapter.source(hit,source) or not Adapter.source(search,source)
        or Adapter.upvalue(search,"BOUNCE_RANGE",C.upvalue_limit)~=C.search_radius
        or Adapter.upvalue(search,"BOUNCE_SPEED",C.upvalue_limit)~=C.speed
        or type(flight.SetSpeed)~="function" or type(flight.SetBounced)~="function"
        or type(flight.Throw)~="function" then return false end
    local function rebound(self,x,z,attacker,previous)
        local choice=bounce_target(self,x,z,previous)
        if not choice then self:Remove();return end
        local recent=self.recenttargets or {}
        if choice.recent>0 then table.remove(recent,choice.recent) end
        recent[#recent+1]=previous;self.recenttargets=recent
        self.Physics:Teleport(x,0,z);self:Show()
        flight:SetSpeed(C.speed);flight:SetBounced(true)
        flight.overridestartpos=Vector3(x,0,z)
        flight:Throw(self.owner,choice.entity,attacker)
    end
    local function onhit(self,...)
        local schedule=self.DoTaskInTime
        if type(schedule)~="function" or Adapter.upvalue(hit,"TryBounce",C.upvalue_limit)~=search then
            self:Remove()
            return
        end
        local function redirect(entity,time,fn,...)
            return schedule(entity,time,fn==search and rebound or fn,...)
        end
        return Adapter.with_field(self,"DoTaskInTime",redirect,hit,self,...)
    end
    local changes={}
    Adapter.stage(changes,flight,"onhit",hit,onhit)
    if not protect_projectile(inst,flight,changes) then return false end
    inst._nw_target_bounce=onhit
    return true
end
return M
