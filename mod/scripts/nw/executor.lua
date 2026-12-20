local Budget=require("nw/entity_limits")
local RNG=require("nw/rng")
local Effects=require("nw/spell_effects")
local Limits=require("nw/spell_limits")
local Templates=require("nw/cast_templates")
local Damage=require("nw/balance_damage")
local Placement=require("nw/cast_placement")
local Emissions=require("nw/cast_emissions")
local Arcs=require("nw/twin_arc_schedule")
local Components=require("nw/spell_components")
local Position=require("nw/position_spells")
local MAX_INSTANT=require("nw/constants/limits").instant_actions
local M={}
local function no_release() end
function M.set_projectile_limit(value) Budget.configure("projectiles",value) end
function M.stats() return Budget.stats() end
function M.owner_used(owner) return Budget.owner_used(owner) end

M.store_payload=Templates.snapshot

local function prefab(p)
    local name=Components.of(p).prefab
    if name then return name end
    if p.kind=="field" then return "nw_"..p.id end
    if p.kind=="melee" then return "nw_"..p.id.."_fx" end
    return "nw_projectile"
end

local instant={}
function instant.recall(owner,p,x,z,group,anchor)
    Position.flashback(owner,p,x,z,anchor)
    group.cleanup()
end
function instant.blast(owner,p,x,z,group)
    Effects.blast(owner,x,z,p)
    group.cleanup()
end
function instant.chain(owner,p,x,z,group,_,target,dx,dz,root)
    Effects.chain(owner,target,x,z,p,dx,dz,root,group.fire,group.cleanup)
end

local function parameters(cast,original,fraction,limited)
    local p=original
    if fraction~=1 or limited then
        cast.resolve=cast.resolve or Templates.resolver()
        p=cast.resolve(original,fraction,limited)
    end
    if not cast.root or p._nw_root==cast.root then return p end
    local rooted=cast.rooted
    if not rooted then rooted={};cast.rooted=rooted end
    local variant=rooted[p]
    if not variant then
        variant=Damage.parameters(p,cast.root)
        rooted[p]=variant
    end
    return variant
end

local launch
local function new_group(cast,p,release,h,fraction,limited,depth)
    local group={remaining=1,child=p.payload,healed=p.flags.heal_ally and {}}
    group.cleanup=function()
        if release then release() end
        group.remaining=0
        if not group.timer_queued then group.child=nil end
    end
    if p.payload then
        group.fire=function(cx,cz,ux,uz,target)
            if not Effects.live(cast.owner) then group.child=nil;return end
            if group.child then group.child=nil
            elseif p.event~="hit" or group.remaining<=0 then return end
            return launch(cast,p.payload,cx,cz,ux,uz,h,target,fraction,limited,depth+1)
        end
    end
    return group
end

-- Spawn the full batch before running any effects. Each pending entry uses
-- consecutive slots (entity, release, parameters, angle, group, lane, secondary)
-- so a burst needs one temporary array and no per-shot wrapper tables.
local stride=7
local function rollback(batch,n,first)
    local actions=0
    for i=first or 1,n,stride do
        local entity,release=batch[i],batch[i+1]
        if entity and not entity._nw_budget_evicted and (not entity.IsValid or entity:IsValid()) then
            local ok,err=pcall(entity.Remove,entity)
            if not ok then print("[NW] Failed to remove pending entity",err) end
        end
        release()
        if batch[i+2].kind=="instant" then actions=actions+1 end
    end
    return actions
end

local function prepare(cast,block,fraction,secondary,h,depth)
    local owner,emissions,rng=cast.owner,cast.emissions,cast.rng
    local batch,n=nil,0
    local actions=0
    local owner_key
    for copy=1,block.copies or 1 do
        local start=n
        local limited=secondary or (block.copy_damage~=nil and copy>1)
        for _,original in ipairs(block.projectiles) do
            local p=parameters(cast,original,fraction,limited)
            if p.suppress_support then
                for k=1,p.count or 1 do rng:next() end
            else
                local category=Budget.category(p)
                local immediate=p.kind=="instant"
                local anchor=immediate and category=="fields"
                local name=anchor and Position.anchor_prefab or not immediate and prefab(p)
                local plain=name=="nw_projectile" and p.kind=="projectile" and p.flags and not p.payload
                    and not p.event and not p.flags.heal_ally and not p.engraving and not p.ballistic
                for k=1,p.count or 1 do
                    if immediate and (emissions.instant_actions or 0)+actions>=MAX_INSTANT then
                        require("nw/limit_feedback").limited(owner);break
                    end
                    if anchor and not Position.can_recall(owner) then break end
                    if category=="permanent_fields" and Budget.permanent_fields>0
                        and emissions.permanent_spawned>=Budget.permanent_fields then
                        require("nw/limit_feedback").limited(owner);break
                    end
                    local entity,bound,err
                    local release=no_release
                    if category then
                        owner_key=owner_key or Budget.key(owner)
                        entity,release,err=Budget.spawn(owner,category,name,owner_key)
                        if err then rollback(batch,n);return nil end
                        if not entity then break end
                        if category=="permanent_fields" then emissions.permanent_spawned=emissions.permanent_spawned+1 end
                        if not anchor then
                            entity._nw_cast_emissions=emissions
                            Damage.tag(entity,p)
                        end
                        bound=entity.ListenForEvent~=nil
                    end
                    if immediate then actions=actions+1 end
                    -- Only the built-in launcher can rely solely on the bound refund.
                    -- Custom launchers and unbound entities keep their cleanup callback.
                    local group
                    if not (plain and bound and entity._nw_builtin_launch and entity.Launch==entity._nw_builtin_launch) then
                        local manual=category=="projectiles" or not bound
                        group=new_group(cast,p,manual and release,h,fraction,limited,depth)
                    end
                    local angle=((p.formation or 0)+(p.angles and p.angles[k] or 0)
                        +(rng:next()*2-1)*(p.spread or 0))*DEGREES
                    if not batch then batch={} end
                    batch[n+1],batch[n+2],batch[n+3],batch[n+4]=entity,release,p,angle
                    batch[n+5],batch[n+6],batch[n+7]=group,k,limited
                    n=n+stride
                end
            end
        end
        if n==start then break end
    end
    -- A chain can launch its child synchronously. Reserve the entire batch
    -- first, but leave no charge when preparing a later entry failed.
    if actions>0 then emissions.instant_actions=(emissions.instant_actions or 0)+actions end
    return batch,n
end

local function start_batch(batch,n,cast,index,px,pz,ax,az,h,hit_target,fraction)
    local blocks,owner,rng,emissions=cast.blocks,cast.owner,cast.rng,cast.emissions
    local arc_shots,arc_fields,arc_budget
    for i=1,n,stride do
        batch.pending=i
        local entity,p,angle=batch[i],batch[i+2],batch[i+3]
        local group,k,limited=batch[i+4],batch[i+5],batch[i+6]
        local cleanup=group and group.cleanup or batch[i+1]
        if entity and entity._nw_budget_evicted then cleanup()
        elseif entity and p.kind=="instant" and (not entity:IsValid() or not Position.can_recall(owner)) then
            if entity:IsValid() then entity:Remove() end
            cleanup()
        else
            local co,si=1,0
            if angle~=0 then co,si=math.cos(angle),math.sin(angle) end
            local ux,uz=ax*co-az*si,ax*si+az*co
            local px,pz=Placement.origin(cast,p,index,k,px,pz,ax,az,ux,uz)
            local c=Components.of(p)
            if p.kind=="instant" then
                -- Blasts and chains can hit or fire a child before returning.
                -- A recall only becomes live once its anchor is set up.
                if not entity then batch.committed=true;batch.pending=i+stride end
                instant[c.instant](owner,p,px,pz,group,entity,hit_target,ux,uz,index==1 and not cast.payload_root)
            elseif p.kind=="melee" then
                require("nw/melee").launch(entity,owner,p,px,pz,ux,uz,cleanup)
            else
                local payload=c.store_payload and M.store_payload(blocks,p.payload,fraction,limited,rng:fork().state) or nil
                entity:Launch(owner,p,px,pz,ux,uz,cleanup,h,group and group.fire,payload)
                if owner._nw_neutral and entity:IsValid() then require("nw/payload_caster").retain(owner,entity) end
                local effects=entity._nw_effects
                local s=entity._shot
                if p.flags.twin_arc and (s or effects) then
                    arc_budget=arc_budget or {count=0}
                    if effects then arc_fields=Arcs.add(arc_fields,effects,arc_budget) end
                    if s then arc_shots=Arcs.add(arc_shots,s,arc_budget) end
                end
                if s then
                    s._nw_cast_emissions=emissions
                    if p.ballistic or c.wander then
                        Placement.trajectory(cast,index,entity,s,p,px,pz)
                    end
                    if group then
                        s.fire=group.fire;s.group=group
                        s.timer_rank=k==2 and 0 or k
                    end
                    s.fan_angle=((p.formation or 0)+(p.angles and p.angles[k] or 0))*DEGREES
                end
            end
            batch.committed=true
        end
    end
end

launch=function(cast,index,px,pz,ax,az,h,hit_target,scale,secondary,depth)
    local block=cast.blocks[index]
    if #block.projectiles==0 then return true end
    if Limits.depth>0 and depth>Limits.depth then
        require("nw/limit_feedback").limited(cast.owner);return true
    end
    local fraction=(scale or 1)*(block.copy_damage or 1)
    local batch,n=prepare(cast,block,fraction,secondary,h,depth)
    if not n then return false end
    if n==0 then return true end
    -- One guard per batch. A synchronous child has its own cursor but
    -- shares the parent's counter, so refund just the unstarted suffix.
    local ok,err=pcall(start_batch,batch,n,cast,index,px,pz,ax,az,h,hit_target,fraction)
    if ok then return true end
    local current=batch[batch.pending]
    local committed=batch.committed or current and current._nw_field_fired
    local unused=rollback(batch,n,batch.pending)
    if unused>0 then cast.emissions.instant_actions=cast.emissions.instant_actions-unused end
    print("[NW] Spell launch interrupted",err)
    return committed==true
end

function M.execute(plan,owner,x,z,dx,dz,height,aim,inherited_root,emissions)
    if plan.projectile_count==0 then return true end
    local blocks=plan.blocks
    local valid,invalid=Templates.validate(blocks)
    if not valid then return false,invalid end
    local root=Damage.root(inherited_root)
    local draw_rng=RNG.new(plan.next_state.rng_state)
    -- Delayed triggers keep this cast's RNG, blocks and emission budget alive.
    -- They do not retain the wand's prior runtime, draw trace or next state.
    local cast={blocks=blocks,owner=owner,aim=aim,payload_root=plan.payload_root,
        root=root,emissions=emissions or Emissions.new(),rng=draw_rng:fork()}
    if not launch(cast,1,x,z,dx,dz,height,nil,plan.payload_scale,plan.payload_secondary,blocks[1].depth or 0) then
        return false,"SPAWN_FAILED"
    end
    plan.next_state.rng_state=draw_rng.state
    return true
end
return M
