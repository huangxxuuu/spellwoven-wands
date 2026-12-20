local C=require("nw/constants/field_runtime")
local Components=require("nw/spell_components")
local Effects=require("nw/spell_effects")
local Target=require("nw/targeting")
local Policy=require("nw/target_policy")
local Hits=require("nw/expanded_hits")
local Explosions=require("nw/explosions")
local Stages=require("nw/field_stages")
local Field=require("nw/field_effects")
local M={}

local function impact(owner,p,e,x,z,attacker,splash)
    local ex,_,ez=e.Transform:GetWorldPosition()
    local dx,dz=ex-x,ez-z
    local length=math.sqrt(dx*dx+dz*dz)
    if splash then length=math.max(C.distance_epsilon,length) end
    if length>0 then dx,dz=dx/length,dz/length else dx,dz=1,0 end
    Hits.impact({owner=owner,combat_attacker=attacker,p=p,age=0,dx=dx,dz=dz},e,ex,ez)
    if not splash then Explosions.hit(owner,p,ex,ez) end
end

local extinguish_targets={default=true}
local function extinguish(s,op,x,z)
    local owner,p=s.owner,s.p
    -- Burning items need no combat or health tag. Only selected targets get cold.
    for _,e in ipairs(TheSim:FindEntities(x,0,z,p.radius,nil,Target.scan_exclude)) do
        if not s.inst:IsValid() or not Effects.live(owner) then return end
        if Target.accepts(owner,e,p.flags,extinguish_targets) and e:GetDistanceSqToPoint(x,0,z)<=p.radius*p.radius then
            local b=e.components.burnable
            local lit=b and (b:IsBurning() or b:IsSmoldering())
            if op.cold and p.freeze and not e._nw_break and Target.selected(owner,e,p.flags)
                and (e.components.freezable or e._nw_burn or lit) then
                impact(owner,p,e,x,z)
            elseif lit then
                if b:IsBurning() then b:Extinguish() else b:SmotherSmolder() end
            end
        end
    end
end

local function cross_target(owner,e,flags)
    if e._nw_break then return Target.selectable_prop(owner,e,flags) end
    local combat=e.components.combat
    return e.components.health and combat and combat:CanBeAttacked()
        and (not flags.targets or Target.matches(owner,e,flags.targets))
end

local function cross(owner,p,x,z)
    -- Complete both arms before self-damage, knockback or retaliation changes
    -- who can be hit. The intersection belongs to the same snapshot.
    local reach=math.sqrt(p.radius*p.radius+p.width*p.width)+.00001
    local targets={}
    for _,e in ipairs(Effects.scan(x,z,reach,p.flags,true)) do
        if Target.valid(e) then
            local ex,_,ez=e.Transform:GetWorldPosition()
            local a,b=math.abs(ex-x),math.abs(ez-z)
            if math.max(a,b)<=p.radius and math.min(a,b)<=p.width and cross_target(owner,e,p.flags) then
                targets[#targets+1]=e
            end
        end
    end
    return targets
end

local function splash(s,op,x,z)
    local owner,p=s.owner,s.p
    for _,e in ipairs(Effects.scan(x,z,p.radius,p.flags)) do
        local player=e:HasTag("player") and not e:HasTag("playerghost")
        if not e._nw_break and Target.object(e)~="building"
            and (player and not p.flags.targets or Target.selected(owner,e,p.flags))
            and e:GetDistanceSqToPoint(x,0,z)<=p.radius*p.radius then
            local hit=player and not p.flags.targets and Policy.player_splash(p) or p
            -- Retaliation and pack alerts should target the disappearing decoy.
            local attacker=op.retaliate and not player and not p.secondary and not e:HasTag("epic") and s.inst or nil
            impact(owner,hit,e,x,z,attacker,true)
        end
    end
end

local exclude_limbo={"INLIMBO"}
local function detonate(owner,p,x,z)
    local list=TheSim:FindEntities(x,0,z,p.radius,nil,exclude_limbo)
    for i=#list,1,-1 do
        local v=list[i]
        local stored=v._nw_stored
        if v:IsValid() and v._nw_break and stored and Components.of(stored.p).crystal
            and v:GetDistanceSqToPoint(x,0,z)<=p.radius^2 then v._nw_break(owner) end
    end
end

local function sort_targets(list,x,z)
    if #list<2 then return end
    local distance={}
    for _,e in ipairs(list) do distance[e]=e:GetDistanceSqToPoint(x,0,z) end
    table.sort(list,function(a,b)
        local da,db=distance[a],distance[b]
        return da<db or da==db and a.GUID<b.GUID
    end)
end

local function wet(e,duration)
    if e.components.moisture or e.components.inventoryitem or e:HasAnyTag("moistureimmunity","rainimmunity")
        or Target.object(e)=="building" or not e._nw_dry_task and e:HasTag("wet") then return end
    if e._nw_dry_task then e._nw_dry_task:Cancel() else e:AddTag("wet") end
    e._nw_dry_task=e:DoTaskInTime(duration,function()
        e:RemoveTag("wet");e._nw_dry_task=nil
    end)
    return true
end

local target={}
function target.pull(s,p,e,x,z,params)
    s.pulled=s.pulled or {}
    if s.pulled[e] then return end
    local ex,_,ez=e.Transform:GetWorldPosition()
    local dx,dz=x-ex,z-ez
    local length=math.sqrt(dx*dx+dz*dz)
    local distance=math.min(params.step,length-params.stop)
    if distance>0 and Hits.safe_move(e,dx/length,dz/length,distance) then
        s.pulled[e]=true
        return true
    end
end

function target.impact(s,p,e,x,z)
    if not s.owner:IsValid() or not Target.valid(e) then return end
    if e._nw_break then e._nw_break(s.owner) else impact(s.owner,p,e,x,z) end
    return true
end
function target.heal(s,p,e,x,z,params)
    local h=e.components.health
    if not h:IsDead() and h.currenthealth<h:GetMaxWithPenalty()
        and (e==s.owner or Effects.ally(s.owner,e,p.flags)) then
        h:DoDelta(params.amount,false,params.cause)
        return true
    end
end
function target.taunt(s,p,e)
    if p.secondary or e:HasTag("epic") then return end
    e.components.combat:SetTarget(s.inst)
    return true
end
function target.wet(s,p,e,x,z,duration) return wet(e,duration) end
function target.electric(s,p,e,x,z,params,y)
    local now=GetTime()
    if now<(e._nw_storm_next or 0) then return end
    e._nw_storm_next=now+params.interval
    Hits.electric(s.owner,e,x,z,p.damage*Effects.wet_mult(e,p.flags),p,false,
        params.airborne and y or nil,params.airborne and Stages.storm_lift(p) or nil)
    return true
end

local function apply_targets(s,op,x,y,z)
    local owner,p=s.owner,s.p
    local list
    if op.shape=="cross" then
        list=cross(owner,p,x,z)
        p=setmetatable({flags=Target.flags(p,"aftermath")},{__index=p})
    else
        list=Target.query(owner,x,z,p.radius,p.flags,op.targets)
    end
    if op.sorted then sort_targets(list,x,z) end
    local left=op.limit
    for _,e in ipairs(list) do
        local applied
        for _,key in ipairs(op.per_target) do
            applied=target[key](s,p,e,x,z,op[key],y) or applied
        end
        if applied and left then
            left=left-1
            if left==0 then return end
        end
    end
end

local area={extinguish=extinguish,splash=splash}
function area.release(s,op,x,z,triggerer)
    local aim=s.inst._nw_motion or s
    if s.fire then return s.fire(x,z,aim.dx,aim.dz,triggerer) end
end
function area.pulse(s) Stages.pulse(s.inst) end
function area.burst(s,op,x,z)
    local burst=Effects.fx(op.burst,x,z)
    if burst then burst:SetFootprint(s.p.radius,s.p.width) end
end
function area.blast(s,op,x,z) Effects.blast(s.owner,x,z,s.p) end
function area.detonate(s,op,x,z) detonate(s.owner,s.p,x,z) end
function area.water(s,op,x,z) Field.water(s.inst.components.wateryprotection,s.owner,s.p,x,z) end

function M.apply(s,op,x,y,z,triggerer)
    for _,key in ipairs(op.area) do
        if area[key](s,op,x,z,triggerer)==false then return false end
    end
    if op.per_target then apply_targets(s,op,x,y,z) end
end
return M
