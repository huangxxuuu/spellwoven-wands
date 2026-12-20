local Default=require("nw/constants/native_effects").shield
local Trigger=require("nw/constants/modifiers").trigger
local M={}
local Limits=require("nw/spell_limits")
local Trails=require("nw/elemental_trails")
local Hooks=require("nw/combat_hooks")
local Bounds=require("nw/world_bounds")
local Triggers=require("nw/projectile_triggers")
local function position(owner,inst,index,count,initial,params)
    local x,_,z=owner.Transform:GetWorldPosition()
    local dt=FRAMES
    local angle=(GetTime()+(initial and 0 or dt))*params.angular_speed + (index-1)*2*math.pi/count
    local tx,tz=x+params.radius*math.cos(angle),z+params.radius*math.sin(angle)
    if initial then inst.Physics:Teleport(tx,0,tz);return end
    local sx,_,sz=inst.Transform:GetWorldPosition()
    local dx,dz=tx-sx,tz-sz
    local distance_squared=dx*dx+dz*dz
    if distance_squared>params.teleport_distance^2 then
        inst.Physics:TeleportRespectingInterpolation(tx,0,tz)
        inst.Physics:Stop()
        return true
    else
        inst.Transform:SetRotation(-math.atan2(dz,dx)/DEGREES)
        Limits.set_motor_velocity(inst,math.sqrt(distance_squared)/dt,0,0)
    end
end
-- The dense list determines both orbit spacing and incoming damage order.
-- A shield keeps its own hint, and checks identity after removals or reorders.
local function index_of(list,inst,s)
    local index=s.shield_index
    if index and list[index]==inst then return index end
    for i,shield in ipairs(list) do
        if shield==inst then s.shield_index=i;return i end
    end
end
function M.add(inst,s,params)
    params=params or Default
    local owner=s.owner
    local list=owner._nw_shields or {}
    owner._nw_shields=list
    list[#list+1]=inst;s.shield=params;s.armor=params.armor;s.shield_index=#list
    inst.Physics:Stop()
    position(owner,inst,#list,#list,true,params)
    local x,_,z=inst.Transform:GetWorldPosition()
    s.x,s.z=x,z
    inst:ListenForEvent("onremove",function()
        local index=index_of(list,inst,s)
        if index then
            table.remove(list,index)
            for i=index,#list do
                local shot=list[i]._shot
                if shot then shot.shield_index=i end
            end
        end
        if #list==0 then owner._nw_shields=nil end
    end)
end
function M.update(inst,s,now,timers)
    local params=s.shield or Default
    local list=s.owner._nw_shields
    local index=index_of(list,inst,s)
    local teleported=index and position(s.owner,inst,index,#list,false,params)
    local elapsed=math.max(0,math.min(now-s.time,s.remaining))
    s.age=(s.age or 0)+elapsed;s.remaining=s.remaining-elapsed;s.time=now
    local x,_,z=inst.Transform:GetWorldPosition()
    if Bounds.outside(x,z) then inst:Remove();return end
    if s.p.flags and s.p.flags.dark then
        require("nw/dark_fog").trail(inst,s,s.x or x,s.z or z,x,z)
    end
    if not teleported and Trails.enabled(s.p.flags) then Trails.trail(inst,s,s.x or x,s.z or z,x,z) end
    s.x,s.z=x,z
    if s.p.event=="timer" and not s.timer_done and s.age+params.time_epsilon>=(s.p.time or Trigger.time) then Triggers.timer(s,x,z,timers) end
    if s.remaining<=params.time_epsilon then Triggers.finish(s,x,z);inst:Remove() end
end
local adapt_damage=Hooks.adapter(function(original)
    return function(self,damage,attacker,weapon,special,...)
        local list=self.inst._nw_shields
        local combat=list and attacker and attacker.components.combat
        if combat then
            local area=combat._nw_attack_area
            local center=area and area.pos or combat.temppos or attacker:GetPosition()
            local radius=area and area.radius or combat:GetHitRange()
            local arc=not area and combat.hitarc
            local remaining=damage or 0
            local total=remaining+require("components/spdamageutil").CalcTotalDamage(special)
            for i=#list,1,-1 do
                local shield=list[i]
                if total<=0 then break end
                local sx,_,sz=shield.Transform:GetWorldPosition()
                local angle=arc and math.atan2(center.z-sz,sx-center.x)*RADIANS
                if self.inst:GetDistanceSqToPoint(center)<=(radius+self.inst:GetPhysicsRadius(0))^2
                    and shield:GetDistanceSqToPoint(center)<=radius*radius
                    and (not arc or 2*DiffAngle(attacker.Transform:GetRotation(),angle)<=arc) then
                    local taken=math.min(total,shield._shot.armor)
                    local fraction=(total-taken)/total
                    remaining=remaining*fraction
                    if special then
                        local reduced={}
                        for k,n in pairs(special) do reduced[k]=n*fraction end
                        special=reduced
                    end
                    total=total-taken
                    shield._shot.armor=shield._shot.armor-taken
                    local fx=SpawnPrefab("round_puff_fx_sm");fx.Transform:SetPosition(shield.Transform:GetWorldPosition())
                    if shield._shot.armor<=0 then
                        Triggers.finish(shield._shot,sx,sz)
                        shield:Remove()
                    end
                end
            end
            damage=remaining
        end
        return original(self,damage,attacker,weapon,special,...)
    end
end)
local adapt_attack=Hooks.adapter(function(attack)
    return function(self,target,weapon,projectile,...)
        local flight=projectile and projectile.components.projectile
        if not flight then return attack(self,target,weapon,projectile,...) end
        local prior=self._nw_attack_area
        self._nw_attack_area={pos=projectile:GetPosition(),radius=flight.hitdist}
        local result=attack(self,target,weapon,projectile,...)
        self._nw_attack_area=prior
        return result
    end
end)
local adapt_area=Hooks.adapter(function(original)
    return function(self,target,range,...)
        local old=self._nw_attack_area
        self._nw_attack_area={pos=target:GetPosition(),radius=range}
        local n=original(self,target,range,...)
        self._nw_attack_area=old
        return n
    end
end)
function M.install_inventory(inv)
    inv.ApplyDamage=adapt_damage(inv.ApplyDamage)
end
function M.install_combat(combat)
    combat.DoAttack=adapt_attack(combat.DoAttack)
    combat.DoAreaAttack=adapt_area(combat.DoAreaAttack)
end
return M
