local C=require("nw/constants/melee").runtime
local Combat=require("nw/constants/combat")
local Effects=require("nw/spell_effects")
local Target=require("nw/targeting")
local G=require("nw/geometry")
local Perf=require("nw/perf")
local shallow=require("nw/util").shallow
local Components=require("nw/spell_components")
local M={}
local function sector(x,z,r,reach,a,b)
    local angle=math.atan2(z,x)
    while angle<a do angle=angle+2*math.pi end
    if angle<=b and x*x+z*z<=(reach+r)^2 then return true end
    return G.hit(0,0,reach*math.cos(a),reach*math.sin(a),x,z,r)
        or G.hit(0,0,reach*math.cos(b),reach*math.sin(b),x,z,r)
end
function M.contains(p,x,z,r,lo,hi)
    if p.width then
        return G.hit(p.reach*lo,0,p.reach*hi,0,x,z,r+p.width/2)~=nil
    end
    local arc=(p.arc or 360)*math.pi/180
    return sector(x,z,r,p.reach,arc*(lo-.5),arc*(hi-.5)) and true or false
end
local function prepare_native(inst,prefab,x,z)
    if not prefab or inst._nw_native_checked then return end
    inst._nw_native_checked=true
    local native=SpawnPrefab(prefab)
    if native then
        native.persists=false
        native:RemoveFromScene()
        native.Transform:SetPosition(x,0,z)
        if native.components.weapon then inst._nw_native=native end
        inst:ListenForEvent("onremove",function() if native:IsValid() then native:Remove() end end)
    end
end
local function knockback(inst,e,p,params)
    if e.sg and e.sg:HasState("knockback") and not e:HasTag("epic") then
        e:PushEvent("knockback",{knocker=inst,radius=params.only and p.reach+C.range_padding or params.radius,strengthmult=params.strength})
    end
end
local function summon(owner,e,p,params)
    if TryLuckRoll(owner,TUNING[params.chance],LuckFormulas[params.luck]) then
        local ally=SpawnPrefab(params.prefab)
        require("nw/journal_damage").tag(ally,owner,p)
        ally.owner=owner;ally.Transform:SetPosition(e.Transform:GetWorldPosition())
        ally.components.combat:SetTarget(e)
    end
end
local function strike(inst,owner,e,p,x,z,kx,kz,bonus,c)
    if c.knockback and c.knockback.only then return knockback(inst,e,p,c.knockback) end
    if bonus then
        p=shallow(p)
        p.damage=p.damage*bonus
    end
    prepare_native(inst,c.native_melee,x,z)
    local native=inst._nw_native
    local typed=native and native.components.damagetypebonus
    local dynamic=native and type(native.components.weapon.damage)=="function"
    if typed or dynamic then
        local factor=typed and typed:GetBonus(e) or 1
        if dynamic and p.native_base_damage and p.native_base_damage>0 then
            factor=factor*native.components.weapon.damage(native,owner,e)/p.native_base_damage
        end
        if factor~=1 then
            if not bonus then p=shallow(p) end
            p.damage=p.damage*factor
            if p.planar then p.planar=p.planar*factor end
        end
    end
    if (c.electric or p.planar) and e.components.health and e.components.combat then
        local weapon=inst.components.weapon or inst:AddComponent("weapon")
        weapon:SetDamage(p.damage*Effects.wet_mult(e,p.flags))
        local element
        if c.electric=="always" then weapon:SetElectric();element="electric"
        elseif c.electric=="wet" then
            weapon:SetElectric(1,TUNING.SPEAR_WATHGRITHR_LIGHTNING_WET_DAMAGE_MULT)
            weapon.stimuli=nil
            element=e:GetWetMultiplier()>0 and "electric" or nil
        end
        if p.planar then
            local power=inst.components.planardamage or inst:AddComponent("planardamage")
            power:SetBaseDamage(p.planar)
        end
        local health=e.components.health
        local before=health.currenthealth
        owner.components.combat:DoAttack(e,inst,nil,element,nil,p.reach+C.range_padding,Vector3(x,0,z))
        Effects.native_hit(owner,e,p,math.max(0,before-math.max(0,health.currenthealth)),kx,kz)
    else
        Effects.direct(owner,e,p,kx,kz)
    end
    if not e:IsValid() then return end
    if c.summon then summon(owner,e,p,c.summon) end
    if c.native_attack and native and (e.components.health or c.native_fire) then
        if not (c.native_fire and Effects.evaporate(e,p.damage*Effects.wet_mult(e,p.flags))) then
            native.components.weapon:OnAttack(owner,e)
        end
    end
    if c.knockback and e:IsValid() then knockback(inst,e,p,c.knockback) end
end
function M.launch(inst,owner,p,x,z,dx,dz,onremove)
    local c=Components.of(p)
    require("nw/balance_damage").tag(inst,p)
    require("nw/projectile_size").visual(inst,require("nw/projectile_size").factor(p))
    if Perf.sample then Perf.sample.melee=Perf.sample.melee+1 end
    inst.Transform:SetPosition(x,0,z);inst.Transform:SetRotation(-math.atan2(dz,dx)/DEGREES)
    inst:ListenForEvent("onremove",onremove)
    if c.glow then Effects.attach_light(inst,c.glow,C.glow_height) end
    local start,previous,seen=GetTime(),0,{}
    local worked=false
    inst:DoPeriodicTask(C.step_frames*FRAMES,function()
        if not Effects.live(owner) then inst:Remove();return end
        if inst._nw_motion then
            local px,_,pz=inst.Transform:GetWorldPosition()
            x,z=px,pz
            dx,dz=inst._nw_motion.dx,inst._nw_motion.dz
        end
        local age=GetTime()-start
        local progress=math.min(1,math.max(0,age-(p.strike_delay or 0))/p.windup)
        if not worked and progress>=1 then
            worked=true
            if c.work then require("nw/weapon_work").strike(inst,owner,p,x,z,dx,dz,c.work) end
        end
        if progress>previous then
            local nearby=Effects.scan(x,z,p.reach+C.query_padding,p.flags)
            for _,e in ipairs(nearby) do
                local prop=Target.selectable_prop(owner,e,p.flags)
                if not seen[e] and (prop or Target.selected(owner,e,p.flags)) then
                    local tx,_,tz=e.Transform:GetWorldPosition()
                    local rx,rz=tx-x,tz-z
                    if M.contains(p,rx*dx+rz*dz,rz*dx-rx*dz,e:GetPhysicsRadius(Combat.collision_radius)+C.hit_padding,previous,progress)
                        and Effects.clear(x,z,tx,tz,nearby,e) then
                        seen[e]=true
                        local kx,kz=dx,dz
                        if not p.width then
                            local distance=math.sqrt(rx*rx+rz*rz)
                            if distance>Combat.direction_epsilon then kx,kz=-rz/distance,rx/distance end
                        end
                        local bonus=e._nw_melee_timeout and require("nw/expanded_hits").consume_melee(e)
                        if prop then e._nw_break(owner)
                        else strike(inst,owner,e,p,x,z,kx,kz,bonus,c) end
                        require("nw/explosions").hit(owner,p,tx,tz)
                    end
                end
            end
            previous=progress
        end
        if age>=p.duration then inst:Remove() end
    end,0)
end
return M
