local C=require("nw/constants/combat")
local Projectile=require("nw/constants/projectiles")
local Modifier=require("nw/constants/modifiers")
local Audio=require("nw/constants/audio").timing
local Target=require("nw/targeting")
local Effects=require("nw/spell_effects")
local Geometry=require("nw/geometry")
local M={}
local Size=require("nw/projectile_size")
local Damage=require("nw/balance_damage")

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
            local status=require("nw/util").copy(p);status.damage=0
            M.impact({owner=owner,p=status,age=0,dx=tx-x,dz=tz-z},e,tx,tz)
            require("nw/explosions").hit(owner,p,tx,tz)
        end
    end
end

local function mark(e,p)
    e._nw_melee_root=p and p._nw_root
    if e._nw_melee_timeout then e._nw_melee_timeout:Cancel() end
    local function clear()
        e._nw_melee_timeout=nil
        e:RemoveEventCallback("attacked",e._nw_melee_listener)
        e._nw_melee_listener=nil
        e._nw_melee_root=nil
    end
    if not e._nw_melee_listener then
        e._nw_melee_listener=function(_,hit)
            local a,w=hit.attacker,hit.weapon
            if not (hit.from_doattack and a and a:HasTag("player") and (hit.damageresolved or 0)>0)
                or hit.stimuli=="electric" or (w and (w:HasTag("projectile") or
                (w.components.weapon and w.components.weapon.projectile))) then return end
            local root=e._nw_melee_root
            e._nw_melee_timeout:Cancel();clear()
            if not e.components.health:IsDead() then
                Damage.delta({_nw_root=root},e,-hit.damageresolved*Modifier.effects.melee_mark.bonus,nil,"nw_melee_mark",nil,a)
            end
        end
        e:ListenForEvent("attacked",e._nw_melee_listener)
    end
    e._nw_melee_timeout=e:DoTaskInTime(Modifier.effects.melee_mark.duration,clear)
end

function M.consume_melee(e)
    if not e._nw_melee_timeout then return 1 end
    e._nw_melee_timeout:Cancel();e._nw_melee_timeout=nil
    e:RemoveEventCallback("attacked",e._nw_melee_listener);e._nw_melee_listener=nil
    e._nw_melee_root=nil
    return Modifier.effects.melee_mark.multiplier
end

function M.impact(s,e,ix,iz)
    local p,f=s.p,s.p.flags
    local hit={damage=p.damage,flags=f,freeze=p.freeze,burn_damage=p.burn_damage,burn_ticks=p.burn_ticks,journal_id=p.journal_id or p.id,_nw_root=p._nw_root}
    hit.combat_attacker=s.combat_attacker
    if p.id=="grow_orb" and not f.harmless then
        local Stage=require("nw/flight_stage")
        -- Preserve the stored base and total growth of older payloads.
        local growth=p.growth_damage or hit.damage*14/12
        hit.damage=Stage.stage_damage(hit.damage,growth,Stage.at(p.id,s.age))
    end
    local boomerang=p.engraving=="voidcloth_boomerang" and s.native
    if boomerang and not f.harmless then
        hit.damage=hit.damage+(boomerang.components.weapon.damage-Projectile.engraved.voidcloth_boomerang.damage)*(p.base_damage_multiplier or 1)*p.growth_mult*(p.effect_scale or 1)
    end
    local crit=f.crit and math.random()<Modifier.effects.crit.chance and Modifier.effects.crit.multiplier or 1
    hit.damage=hit.damage*crit
    if not f.harmless and f.chill_touch then hit.freeze=(hit.freeze or 0)+(f.chill_touch.cold or Modifier.rules.chill_increment) end
    if boomerang and e.components.health and e.components.combat then
        local factor=boomerang.components.damagetypebonus:GetBonus(e)*Effects.wet_mult(e,f)
        local planar=boomerang.components.planardamage:GetBaseDamage()*(p.planar or 0)/Projectile.engraved_special.boomerang_planar
        local health=e.components.health
        local before=health.currenthealth
        Damage.attack(p,s.owner,e,hit.damage*factor,boomerang,nil,{planar=planar*factor*crit})
        Effects.native_hit(s.owner,e,p,math.max(0,before-math.max(0,health.currenthealth)),s.dx,s.dz)
        Effects.fx("voidcloth_boomerang_impact_fx",ix,iz)
        if hit.freeze and e:IsValid() then Effects.direct(s.owner,e,{damage=0,freeze=hit.freeze,flags=f},s.dx,s.dz) end
    elseif p.id=="tri_electric" then
        if hit.damage>0 then M.electric(s.owner,e,ix,iz,hit.damage*Effects.wet_mult(e,f),p,true) end
        if hit.freeze then Effects.direct(s.owner,e,{damage=0,freeze=hit.freeze,flags=f},s.dx,s.dz) end
    elseif hit.damage>0 or hit.freeze then Effects.direct(s.owner,e,hit,s.dx,s.dz) end
    if not e:IsValid() or e.components.health and e.components.health:IsDead() then return end
    if f.melee_mark and e.components.health then mark(e,p) end
    if p.id=="slime" and not p.secondary and e.components.locomotor and not e:HasTag("epic") then
        local locomotor=e.components.locomotor
        locomotor:SetExternalSpeedMultiplier(e,"nw_slime",Projectile.effects.slime.speed_multiplier)
        if e._nw_slime then e._nw_slime:Cancel() end
        e._nw_slime=e:DoTaskInTime(Projectile.effects.slime.duration,function()
            locomotor:RemoveExternalSpeedMultiplier(e,"nw_slime");e._nw_slime=nil
        end)
    elseif require("nw/arsenal").notes[p.id] and p.id~="note_c" and not p.secondary then
        e._nw_note_until=GetTime()+Audio.mark_duration
        local fx=Effects.fx("nw_note_mark",ix,iz,Audio.mark_height)
        if fx then fx.entity:SetParent(e.entity);fx.Transform:SetPosition(0,Audio.mark_parent_height,0) end
    elseif p.id=="note_c" and (e._nw_note_until or 0)>GetTime() then
        e._nw_note_until=nil
        Target.damage(s.owner,e,(p.echo_damage or Projectile.cards.note_c.echo_damage)*(p.effect_scale or 1),p.flags,p)
    end
end

function M.end_burst(s,x,z)
    local p=s.p
    if not p or not p.end_damage then return end
    local beam=(p.base or p.id)=="end_beam"
    Effects.blast(s.owner,x,z,{damage=p.end_damage,radius=Projectile.effects.end_beam.end_radius*Size.factor(p),
        flags=p.flags,quiet_burst=beam,beam_burst=beam,beam_height=beam and s.height or nil,
        journal_id=p.journal_id or p.id,_nw_root=p._nw_root})
end

function M.finish(s,x,z)
    local p=s.p
    if p.end_damage then M.end_burst(s,x,z) end
    if p.id=="land_hook" then
        local ox,_,oz=s.owner.Transform:GetWorldPosition()
        local dx,dz=x-ox,z-oz
        local l=math.sqrt(dx*dx+dz*dz)
        if l>Projectile.effects.land_hook.min_distance then M.safe_move(s.owner,dx/l,dz/l,math.min(Projectile.effects.land_hook.max_distance,l-Projectile.effects.land_hook.stop_margin)) end
    end
end

local function side_shot(s,angle)
    local co,si=math.cos(angle),math.sin(angle)
    local modifier=s.p.flags.side_embers
    local damage=type(modifier)=="table" and modifier.effect_damage or Modifier.cards.side_embers.effect_damage
    local p={id="fire",journal_id=s.p.journal_id or s.p.id,kind="projectile",speed=Modifier.effects.side_embers.speed,lifetime=Modifier.effects.side_embers.lifetime,damage=damage*(s.p.effect_scale or 1),spread=0,flags={targets=s.p.flags.targets},size_mult=s.p.size_mult}
    return require("nw/executor").execute({next_state={rng_state=1},root_block=1,
        projectile_count=1,blocks={{projectiles={p}}}},s.owner,s.x,s.z,s.dx*co-s.dz*si,s.dx*si+s.dz*co,s.height,nil,s.p._nw_root,s._nw_cast_emissions)
end
local arc=Modifier.effects.twin_arc
local flash=require("nw/constants/visuals/twin_arc").bridge_flash
local eps=1e-4

local function arc_span(s,other)
    if not (s and other and s.inst:IsValid() and other.inst:IsValid()
        and s.owner and s.owner:IsValid()) then return end
    if s.inst._nw_stored and s.inst:IsAsleep() then return end
    local x,_,z=s.inst.Transform:GetWorldPosition()
    local tx,py,tz=other.inst.Transform:GetWorldPosition()
    local dx,dz=tx-x,tz-z
    if dx*dx+dz*dz<=arc.max_distance^2 then
        return x,z,dx,dz,other.height or (py>0 and py or s.height)
    end
end

local function scan_arc(pair,s,now,x,z,dx,dz)
    pair.scan=now+arc.scan_interval
    local f=s.p.flags
    for _,e in ipairs(Effects.scan(x+dx/2,z+dz/2,arc.scan_radius,f)) do
        if not pair.hits[e] and Target.accepts(s.owner,e,f,{breakables=true}) then
            local tx,_,tz=e.Transform:GetWorldPosition()
            if Geometry.hit(x,z,x+dx,z+dz,tx,tz,e:GetPhysicsRadius(C.collision_radius)+arc.hit_padding) then
                pair.hits[e]=true
                local damage=type(f.twin_arc)=="table" and f.twin_arc.effect_damage or Modifier.cards.twin_arc.effect_damage
                M.electric(s.owner,e,x,z,damage*(s.p.effect_scale or 1)*Effects.wet_mult(e,f),s.p,true,s.height,nil,true)
            end
        end
    end
end

local function emit_arc(b,pair,now)
    pair.pending=nil
    local s,other=pair.batch[pair.a],pair.batch[pair.b]
    local x,z,dx,dz,ph=arc_span(s,other)
    if not x then return end
    b.left=b.left-1
    pair.due=now+arc.interval
    pair.expires=now+flash
    pair.hits={}
    local fx=Effects.fx("nw_arc_fx",x,z,s.height)
    if fx then
        if fx.SetTwinArc then
            fx:SetTwinArc(-1,dx,dz,other.inst,ph-s.height,Size.factor(s.p),s.owner.userid or "",s.inst)
        else
            fx:SetSpan(dx,dz)
        end
    end
    scan_arc(pair,s,now,x,z,dx,dz)
end

local function step_arcs(s,now)
    local batch,b=s.arc_batch,s.arc_budget
    local tick=GetTick()
    -- Drain older requests first. Each pair can hold only one pending pulse.
    if b.tick~=tick then
        b.tick=tick
        b.left=math.max(b.count-1,3)
        while b.first<=b.last and b.left>0 do
            local pair=b[b.first]
            b[b.first]=nil
            b.first=b.first+1
            emit_arc(b,pair,now)
        end
        if b.first>b.last then b.first,b.last=1,0 end
    end
    if s.arc_index==batch.count then return end
    s.arc_pairs=s.arc_pairs or {}
    for i=s.arc_index+1,batch.count do
        local pair=s.arc_pairs[i]
        local other=batch[i]
        if not other or not other.inst:IsValid() then
            s.arc_pairs[i]=nil
        elseif not pair or (not pair.pending and pair.due<=now+eps) then
            if not pair then
                pair={batch=batch,a=s.arc_index,b=i,due=0}
                s.arc_pairs[i]=pair
            end
            if b.left>0 then
                emit_arc(b,pair,now)
            elseif arc_span(s,other) then
                pair.pending=true
                b.last=b.last+1
                b[b.last]=pair
            end
        elseif pair.hits then
            if now>=pair.expires then
                pair.hits=nil
            elseif pair.scan<=now+eps then
                local x,z,dx,dz=arc_span(s,other)
                if x then scan_arc(pair,s,now,x,z,dx,dz) end
            end
        end
    end
end

local function halo_damage(s,e,amount,now)
    local health=e.components and e.components.health
    local before=health and health.currenthealth
    Target.damage(s.owner,e,amount,s.p.flags,s.p,"fire")
    -- A successful target selection can still mean a blocked hit or a broken prop.
    if not before or not health.currenthealth or health.currenthealth>=before or not e:IsValid() then return end
    if (e._nw_halo_spark_next or 0)>now then return end
    e._nw_halo_spark_next=now+Modifier.effects.halo.interval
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
    while f.side_embers and s.travelled>=Modifier.effects.side_embers.distance_interval*(1+(s.side_count or 0)) do
        s.side_count=(s.side_count or 0)+1
        side_shot(s,math.pi/2);side_shot(s,-math.pi/2)
    end
    if f.halo and (s.fx_next or 0)<=now then
        s.fx_next=now+Modifier.effects.effect_interval
        if not s.halo_hits then s.halo_hits={} end
        local radius=Size.halo_radius(s.p)
        for _,e in ipairs(Target.query(s.owner,s.x,s.z,radius,f,{breakables=true})) do
            if (s.halo_hits[e] or 0)<=now then
                local damage=type(f.halo)=="table" and f.halo.effect_damage or Modifier.cards.searing_halo.effect_damage
                s.halo_hits[e]=now+Modifier.effects.halo.interval
                halo_damage(s,e,damage*(s.p.effect_scale or 1),now)
            end
        end
    end
    if s.arc_batch then step_arcs(s,now) end
end
return M
