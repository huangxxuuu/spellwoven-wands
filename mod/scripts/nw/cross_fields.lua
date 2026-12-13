local Effects=require("nw/spell_effects")
local Target=require("nw/targeting")
local Field=require("nw/field_effects")
local Size=require("nw/projectile_size")
local Hits=require("nw/expanded_hits")
local Explosions=require("nw/explosions")
local M={}

local function impact(owner,p,e,x,z)
    local ex,_,ez=e.Transform:GetWorldPosition()
    local dx,dz=ex-x,ez-z
    local length=math.sqrt(dx*dx+dz*dz)
    if length>0 then dx,dz=dx/length,dz/length else dx,dz=1,0 end
    Hits.impact({owner=owner,p=p,age=0,dx=dx,dz=dz},e,ex,ez)
    Explosions.hit(owner,p,ex,ez)
end

local extinguish_targets={default=true}
local function freeze(inst,owner,p)
    local x,_,z=inst.Transform:GetWorldPosition()
    -- Include burning items without combat or health tags. An unfiltered
    -- cast extinguishes these too, but only eligible targets receive cold.
    for _,e in ipairs(TheSim:FindEntities(x,0,z,p.radius,nil,Target.scan_exclude)) do
        if not inst:IsValid() or not Effects.live(owner) then return end
        if Target.accepts(owner,e,p.flags,extinguish_targets) and e:GetDistanceSqToPoint(x,0,z)<=p.radius*p.radius then
            local b=e.components.burnable
            local lit=b and (b:IsBurning() or b:IsSmoldering())
            if p.freeze and not e._nw_break and Target.selected(owner,e,p.flags)
                and (e.components.freezable or e._nw_burn or lit) then
                impact(owner,p,e,x,z)
            elseif lit then
                if b:IsBurning() then b:Extinguish()
                elseif b:IsSmoldering() then b:SmotherSmolder() end
            end
        end
    end
end

local function crossTarget(owner,e,flags)
    if e._nw_break then return Target.selectable_prop(owner,e,flags) end
    local combat=e.components.combat
    -- Check whether this entity can be struck, not whether its allegiance
    -- permits the caster to lock on. Selectors restrict the eligible set.
    return e.components.health and combat and combat:CanBeAttacked()
        and (not flags.targets or Target.matches(owner,e,flags.targets))
end

local function strike(inst,owner,p)
    local x,_,z=inst.Transform:GetWorldPosition()
    local burst=Effects.fx("nw_death_cross_burst",x,z)
    if burst then burst:SetFootprint(p.radius,p.width) end
    -- Resolve both arms at once, before self-damage, knockback or retaliation
    -- can change the caster's life state or move another target.
    local reach=math.sqrt(p.radius*p.radius+p.width*p.width)+.00001
    local targets={}
    for _,e in ipairs(Effects.scan(x,z,reach,p.flags,true)) do
        if Target.valid(e) then
            local ex,_,ez=e.Transform:GetWorldPosition()
            local a,b=math.abs(ex-x),math.abs(ez-z)
            if math.max(a,b)<=p.radius and math.min(a,b)<=p.width and crossTarget(owner,e,p.flags) then
                targets[#targets+1]=e
            end
        end
    end
    if #targets==0 then return end
    -- Selection is complete. Keep damage modifiers without filtering these
    -- hits a second time through the ordinary hostile-projectile policy.
    local hit=setmetatable({flags=Target.flags(p,"aftermath")},{__index=p})
    for _,e in ipairs(targets) do
        if not owner:IsValid() then return end
        if Target.valid(e) then
            if e._nw_break then e._nw_break(owner)
            else impact(owner,hit,e,x,z) end
        end
    end
end

function M.launch(inst,owner,p,x,z,dx,dz,cleanup)
    inst:ListenForEvent("onremove",cleanup)
    if not Effects.live(owner) or (p.id~="death_cross" and not TheWorld.Map:IsPassableAtPoint(x,0,z,true)) then inst:Remove();return end
    inst.Transform:SetPosition(x,0,z)
    inst._nw_owner=owner
    local function expire() if inst:IsValid() then inst:Remove() end end
    for _,event in ipairs({"death","onremove","ms_becameghost"}) do inst:ListenForEvent(event,expire,owner) end
    Size.field(inst,p)
    if require("nw/field_motion").start(inst,owner,p,dx,dz)==false then return end
    if p.id=="death_cross" then
        local delay=Field.time(p,p.strike_delay)
        inst:SetFootprint(p.radius,p.width,delay)
        inst:DoTaskInTime(delay,function()
            if Effects.live(owner) then strike(inst,owner,p) end
            expire()
        end)
    else
        inst._nw_radius:set(p.radius)
        if inst._nw_motion then inst._nw_motion.pass_creatures=true end
        local duration=Field.time(p,p.duration)
        inst:SetDuration(duration)
        local completed=0
        local function through(index)
            while completed<index and inst:IsValid() and Effects.live(owner) do
                completed=completed+1
                inst._nw_pulse:set(completed)
                freeze(inst,owner,p)
            end
        end
        for i=1,p.pulses do
            inst:DoTaskInTime(duration*(i-.5)/p.pulses,function() through(i) end)
        end
        -- Strong lifetime reductions can quantize two tasks to one frame.
        inst:DoTaskInTime(duration,function() through(p.pulses);expire() end)
    end
end
return M
