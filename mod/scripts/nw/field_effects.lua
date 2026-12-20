local Caps=require("nw/constants/limits")
local C=require("nw/constants/field_runtime")
local Copy=require("nw/util").copy
local Limits=require("nw/spell_limits")
local Components=require("nw/spell_components")
local M={}
local WATER_TARGETS={default=true}
local EMPTY={}
local SHOT_PROPERTIES={"burn_damage","burn_ticks","freeze","planar","effect_scale"}
function M.water(water,owner,p,x,z)
    if not (p.flags and p.flags.targets) then water:SpreadProtectionAtPoint(x,0,z,p.radius);return end
    local Target=require("nw/targeting")
    for _,e in ipairs(TheSim:FindEntities(x,0,z,p.radius,nil,water.ignoretags)) do
        if Target.accepts(owner,e,p.flags,WATER_TARGETS) then water:ApplyProtectionToEntity(e) end
    end
    local farm=TheWorld.components and TheWorld.components.farming_manager
    if farm and water.addwetness and Target.allows_category(p.flags,"nature") then
        farm:AddSoilMoistureAtPoint(x,0,z,water.addwetness)
    end
    if water.onspreadprotectionfn then water.onspreadprotectionfn(water.inst,x,0,z) end
end
function M.time(p,seconds) return seconds*(p.field_lifetime_mult or 1) end
function M.shot(p,id,speed,lifetime)
    local m=p.child_modifiers or EMPTY
    local shot={id=id,journal_id=p.journal_id or p.id,kind="projectile",components=Components.plain_projectile,damage=p.damage or 0,
        speed=math.max(Caps.min_speed,math.min(Limits.max_speed,speed*(m.speed_mult or 1)+(m.speed_add or 0))),
        lifetime=lifetime*(m.lifetime_mult or 1)*require("nw/projectile_size").factor(p),
        flags=Copy(p.flags or {}),spread=0,size_mult=p.size_mult,_nw_root=p._nw_root}
    for _,key in ipairs(SHOT_PROPERTIES) do shot[key]=p[key] end
    return shot
end
function M.attach(inst,caster,p,resolve)
    if inst._nw_field_effects_attached then return end
    inst._nw_field_effects_attached=true
    local f=p.flags or {}
    require("nw/dark_fog").attach(inst,caster,p)
    if f.halo then require("nw/searing_halo").attach(inst,p) end
    if f.light then require("nw/spell_effects").attach_light(inst,f.light) end
    if not (f.halo or f.twin_arc or f.side_embers) then return end
    local s={inst=inst,owner=caster,p=p,x=0,z=0,dx=1,dz=0,height=C.attached.height,travelled=0}
    inst._nw_effects=s
    local period=f.twin_arc and FRAMES or C.attached.interval
    local arc_only=f.twin_arc and not (f.halo or f.side_embers)
    local task
    task=inst:DoPeriodicTask(period,function()
        -- The cast has finished assembling by the first scheduled update.
        -- A lone field cannot acquire a partner from another cast.
        if arc_only and (not s.arc_batch or s.arc_batch.live<2) then
            task:Cancel()
            return
        end
        local asleep=inst._nw_stored and inst:IsAsleep()
        if not asleep then
            if resolve then s.owner=resolve() else s.owner=caster end
        end
        if asleep or not s.owner or not s.owner:IsValid() then
            if s.arc_batch then require("nw/twin_arc_schedule").suspend(s) end
            return
        end
        if not arc_only then
            local x,_,z=inst.Transform:GetWorldPosition();s.x,s.z=x,z
            local motion=inst._nw_motion
            if motion then s.dx,s.dz,s.travelled=motion.dx,motion.dz,motion.travelled end
        end
        require("nw/expanded_hits").step(s,GetTime())
    end,0)
end
return M
