local C=require("nw/constants/combat")
local Modifier=require("nw/constants/modifiers")
local Modifiers=require("nw/modifier_components")
local Audio=require("nw/constants/audio").timing
local Components=require("nw/spell_components")
local Stage=require("nw/flight_stage")
local Target=require("nw/targeting")
local Effects=require("nw/spell_effects")
local Arcs=require("nw/twin_arc_schedule")
local M={}
local Size=require("nw/projectile_size")
local Damage=require("nw/balance_damage")
local shallow=require("nw/util").shallow
local BREAKABLES={breakables=true}

function M.safe_move(e,dx,dz,distance)
    if not e.Physics or e:GetCurrentPlatform() then return end
    local x,_,z=e.Transform:GetWorldPosition()
    local nearby=Effects.scan(x,z,distance+C.safe_move.query_padding)
    for i=math.ceil(distance*C.safe_move.steps_per_unit),1,-1 do
        local d=math.min(distance,i*C.safe_move.step)
        local tx,tz=x+dx*d,z+dz*d
        if TheWorld.Map:IsAboveGroundAtPoint(tx,0,tz) and not TheWorld.Map:IsGroundTargetBlocked(Vector3(tx,0,tz))
            and Effects.clear(x,z,tx,tz,nearby,nil,true) then
            e.Physics:Teleport(tx,0,tz)
            return true
        end
    end
end

function M.electric(owner,e,x,z,damage,p,base_only,source_height,source_visual_lift,twin_arc)
    if Target.selectable_prop(owner,e,p and p.flags) then e._nw_break(owner);return end
    if not Target.selected(owner,e,p and p.flags) then return end
    local tx,_,tz=e.Transform:GetWorldPosition()
    source_height=source_height or C.electric.source_height
    local target_height=require("nw/electric_visual").target_height(e)
    local fx=Effects.fx("nw_arc_fx",x,z,source_height)
    if fx then
        Damage.tag(fx,p)
        if twin_arc and fx.SetTwinArc then
            fx:SetTwinArc(-2,tx-x,tz-z,e,target_height-source_height,p and Size.factor(p) or 1,owner and owner.userid or "")
        else
            fx:SetSpan(tx-x,tz-z,e,target_height-source_height,source_visual_lift)
        end
        local loss=Effects.electric_attack(owner,e,p or {flags={}},damage,fx,
            {range=math.sqrt((tx-x)^2+(tz-z)^2)+C.electric.range_padding,source=e.GetPosition and e:GetPosition()})
        if p and base_only then
            require("nw/journal_damage").record(owner,p,loss)
        end
        if p and not base_only and e:IsValid() then
            Effects.native_hit(owner,e,p,loss,tx-x,tz-z)
            local status=shallow(p);status.damage=0
            M.impact({owner=owner,p=status,age=0,dx=tx-x,dz=tz-z},e,tx,tz)
            require("nw/explosions").hit(owner,p,tx,tz)
        end
    end
end

local function mark(e,p)
    local params=Modifiers.params("melee_mark",p.flags.melee_mark)
    e._nw_melee_root=p._nw_root
    e._nw_melee_mark=params
    if e._nw_melee_timeout then e._nw_melee_timeout:Cancel() end
    local function clear()
        e._nw_melee_timeout=nil
        e:RemoveEventCallback("attacked",e._nw_melee_listener)
        e._nw_melee_listener=nil
        e._nw_melee_root=nil
        e._nw_melee_mark=nil
    end
    if not e._nw_melee_listener then
        e._nw_melee_listener=function(_,hit)
            local a,w=hit.attacker,hit.weapon
            if not (hit.from_doattack and a and a:HasTag("player") and (hit.damageresolved or 0)>0)
                or hit.stimuli=="electric" or (w and (w:HasTag("projectile") or
                (w.components.weapon and w.components.weapon.projectile))) then return end
            local root,bonus=e._nw_melee_root,e._nw_melee_mark.bonus
            e._nw_melee_timeout:Cancel();clear()
            if not e.components.health:IsDead() then
                Damage.delta({_nw_root=root},e,-hit.damageresolved*bonus,nil,"nw_melee_mark",nil,a)
            end
        end
        e:ListenForEvent("attacked",e._nw_melee_listener)
    end
    e._nw_melee_timeout=e:DoTaskInTime(params.duration,clear)
end

function M.consume_melee(e)
    if not e._nw_melee_timeout then return 1 end
    e._nw_melee_timeout:Cancel();e._nw_melee_timeout=nil
    e:RemoveEventCallback("attacked",e._nw_melee_listener);e._nw_melee_listener=nil
    local mult=e._nw_melee_mark.multiplier
    e._nw_melee_root,e._nw_melee_mark=nil,nil
    return mult
end

local after_hit={}
function after_hit.slow(s,e,x,z,params)
    if s.p.secondary or not e.components.locomotor or e:HasTag("epic") then return end
    local locomotor=e.components.locomotor
    locomotor:SetExternalSpeedMultiplier(e,"nw_slime",params.speed_multiplier)
    if e._nw_slime then e._nw_slime:Cancel() end
    e._nw_slime=e:DoTaskInTime(params.duration,function()
        locomotor:RemoveExternalSpeedMultiplier(e,"nw_slime");e._nw_slime=nil
    end)
end
function after_hit.mark_note(s,e,x,z,duration)
    if s.p.secondary then return end
    e._nw_note_until=GetTime()+duration
    local fx=Effects.fx("nw_note_mark",x,z,Audio.mark_height)
    if fx then fx.entity:SetParent(e.entity);fx.Transform:SetPosition(0,Audio.mark_parent_height,0) end
end
function after_hit.consume_note(s,e,x,z,echo_damage)
    if (e._nw_note_until or 0)<=GetTime() then return end
    e._nw_note_until=nil
    local p=s.p
    Target.damage(s.owner,e,(p.echo_damage or echo_damage)*(p.effect_scale or 1),p.flags,p)
end

function M.impact(s,e,ix,iz)
    local p,f=s.p,s.p.flags
    local c=Components.of(p)
    local hit={damage=p.damage,flags=f,freeze=p.freeze,burn_damage=p.burn_damage,burn_ticks=p.burn_ticks,journal_id=p.journal_id or p.id,_nw_root=p._nw_root}
    hit.combat_attacker,hit.components=s.combat_attacker,c
    if c.damage_stages then hit.damage=Stage.damage(c.damage_stages,p,s.age,hit.damage) end
    local growth=c.native_growth
    local boomerang=growth and s.native
    if boomerang and not f.harmless then
        hit.damage=hit.damage+(boomerang.components.weapon.damage-growth.damage)*(p.base_damage_multiplier or 1)*p.growth_mult*(p.effect_scale or 1)
    end
    local rune=f.crit and Modifiers.params("crit",f.crit)
    local crit=rune and math.random()<rune.chance and rune.multiplier or 1
    hit.damage=hit.damage*crit
    if not f.harmless and f.chill_touch then hit.freeze=(hit.freeze or 0)+(f.chill_touch.cold or Modifier.rules.chill_increment) end
    if boomerang and e.components.health and e.components.combat then
        local factor=boomerang.components.damagetypebonus:GetBonus(e)*Effects.wet_mult(e,f)
        local planar=boomerang.components.planardamage:GetBaseDamage()*(p.planar or 0)/growth.planar
        local health=e.components.health
        local before=health.currenthealth
        Damage.attack(p,s.owner,e,hit.damage*factor,boomerang,nil,{planar=planar*factor*crit})
        Effects.native_hit(s.owner,e,p,math.max(0,before-math.max(0,health.currenthealth)),s.dx,s.dz)
        Effects.fx(growth.impact,ix,iz)
        if hit.freeze and e:IsValid() then Effects.direct(s.owner,e,{damage=0,freeze=hit.freeze,flags=f},s.dx,s.dz) end
    elseif c.electric_hit then
        if hit.damage>0 then M.electric(s.owner,e,ix,iz,hit.damage*Effects.wet_mult(e,f),p,true) end
        if hit.freeze then Effects.direct(s.owner,e,{damage=0,freeze=hit.freeze,flags=f},s.dx,s.dz) end
    elseif hit.damage>0 or hit.freeze then Effects.direct(s.owner,e,hit,s.dx,s.dz) end
    if not e:IsValid() or e.components.health and e.components.health:IsDead() then return end
    if f.melee_mark and e.components.health then mark(e,p) end
    if c.after_hit then
        for _,key in ipairs(c.after_hit) do after_hit[key](s,e,ix,iz,c[key]) end
    end
end

-- The common straight shot needs neither a transient hit table nor status work.
function M.contact(s,e,x,z,c,flags)
    local p=s.p
    if p and (c.full_impact and (p.components or p.kind) or flags.wet_weak or flags.crit or flags.chill_touch or flags.melee_mark) then
        M.impact(s,e,x,z)
    elseif p and (p.burn_damage or p.freeze or flags.leech or flags.knockback) then
        Effects.direct(s.owner,e,p,s.dx,s.dz)
    else
        Target.damage(s.owner,e,s.damage,flags,p)
    end
end

function M.end_burst(s,x,z,contact)
    local p=s.p
    local c=Components.of(p)
    local blast=c.end_blast
    local damage=s.damage
    if blast.damage_field then damage=p[blast.damage_field] end
    if not damage then return end
    if c.damage_stages then damage=Stage.damage(c.damage_stages,p,s.age,damage) end
    Effects.blast(s.owner,x,z,{damage=damage,radius=blast.radius*Size.factor(p),flags=p.flags,
        burst_fx=blast.fx,quiet_burst=c.beam,beam_burst=c.beam,beam_height=s.height,
        journal_id=p.journal_id or p.id,_nw_root=p._nw_root},blast.include_contact and contact or nil)
end

function M.finish(s,x,z,contact)
    local c=Components.of(s.p)
    if c.end_blast then M.end_burst(s,x,z,contact) end
    local pull=c.pull_caster
    if pull then
        local ox,_,oz=s.owner.Transform:GetWorldPosition()
        local dx,dz=x-ox,z-oz
        local l=math.sqrt(dx*dx+dz*dz)
        if l>pull.min_distance then M.safe_move(s.owner,dx/l,dz/l,math.min(pull.max_distance,l-pull.stop_margin)) end
    end
end

local single=require("nw/cast_templates").single
local SIDE_COS,SIDE_SIN=math.cos(math.pi/2),math.sin(math.pi/2)
local function side_shot(s,si,params)
    local co=SIDE_COS
    local damage=Modifiers.effect_damage(s.p.flags.side_embers,params)
    local p={id=params.id,journal_id=s.p.journal_id or s.p.id,kind="projectile",components=Components.plain_projectile,
        speed=params.speed,lifetime=params.lifetime,damage=damage*(s.p.effect_scale or 1),
        spread=0,flags={targets=s.p.flags.targets},size_mult=s.p.size_mult}
    return require("nw/executor").execute(single(p),s.owner,s.x,s.z,
        s.dx*co-s.dz*si,s.dx*si+s.dz*co,s.height,nil,s.p._nw_root,s._nw_cast_emissions)
end

local function halo_damage(s,e,amount,now,interval)
    local health=e.components and e.components.health
    local before=health and health.currenthealth
    Target.damage(s.owner,e,amount,s.p.flags,s.p,"fire")
    -- A successful target selection can still mean a blocked hit or a broken prop.
    if not before or not health.currenthealth or health.currenthealth>=before or not e:IsValid() then return end
    if (e._nw_halo_spark_next or 0)>now then return end
    e._nw_halo_spark_next=now+interval
    local x,_,z=e.Transform:GetWorldPosition()
    local fx=Effects.fx("nw_field_stage_fx",x,z,require("nw/electric_visual").target_height(e))
    if not fx then return end
    local a=fx.AnimState
    a:SetBank("nw_scatter");a:SetBuild("nw_scatter")
    a:PlayAnimation("spark_dots",true)
    a:SetScale(.42,.42)
    a:SetMultColour(1,1,.9,.62)
    a:SetFinalOffset(1)
    fx:DoTaskInTime(.16,fx.Remove)
end

function M.step(s,now)
    local f=s.p.flags
    local side=f.side_embers and Modifiers.params("side_embers",f.side_embers)
    while side and s.travelled>=side.distance_interval*(1+(s.side_count or 0)) do
        s.side_count=(s.side_count or 0)+1
        side_shot(s,SIDE_SIN,side);side_shot(s,-SIDE_SIN,side)
    end
    if f.halo and (s.fx_next or 0)<=now then
        s.fx_next=now+Modifier.effects.effect_interval
        if not s.halo_hits then s.halo_hits={} end
        local halo=Modifiers.params("halo",f.halo)
        local radius=Size.halo_radius(s.p)
        local damage=Modifiers.effect_damage(f.halo,halo)*(s.p.effect_scale or 1)
        for _,e in ipairs(Target.query(s.owner,s.x,s.z,radius,f,BREAKABLES)) do
            if (s.halo_hits[e] or 0)<=now then
                s.halo_hits[e]=now+halo.interval
                halo_damage(s,e,damage,now,halo.interval)
            end
        end
    end
    if s.arc_batch then Arcs.step(s,now,M.electric) end
end
return M
