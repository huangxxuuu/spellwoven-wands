local Field=require("nw/field_effects")
local Effects=require("nw/spell_effects")
local Target=require("nw/targeting")
local C=require("nw/constants/field_runtime")
local M={}

local function nearest(s,x,z)
    local p,owner=s.p,s.owner
    if not s.c.seek.clear then return Target.nearest(owner,x,z,p.radius,p.flags) end
    local list=Effects.scan(x,z,p.radius,p.flags)
    local best,dist=nil,p.radius*p.radius
    for _,e in ipairs(list) do
        if Target.selected(owner,e,p.flags) then
            local tx,_,tz=e.Transform:GetWorldPosition()
            local d=(tx-x)^2+(tz-z)^2
            if d<=dist and (d<dist or not best or e.GUID<best.GUID) and Effects.clear(x,z,tx,tz,list) then
                best,dist=e,d
            end
        end
    end
    return best
end

-- Target acquisition is centred on the field or its caster. Only the muzzle
-- moves to the nearest remaining member of an escort.
local function muzzle(s,tx,tz)
    local index,best,sx,sy,sz
    for i,member in ipairs(s.members) do
        if not member.inst:IsValid() then s.inst:Remove();return end
        local x,y,z=member.inst.Transform:GetWorldPosition()
        local distance=(tx-x)^2+(tz-z)^2
        if not best or distance<best then
            index,best=i,distance
            sx,sy,sz=x,y,z
        end
    end
    return sx,sy,sz,index
end

local function fire(s,e)
    local inst,owner,p=s.inst,s.owner,s.p
    local seek,params=s.c.seek,s.c.field_shot
    if seek.windup and not Target.selected(owner,e,p.flags) then return end
    local tx,_,tz=e.Transform:GetWorldPosition()
    local x,y,z,index
    if s.members then
        x,y,z,index=muzzle(s,tx,tz)
        if not index then return end
        local budget=require("nw/entity_limits")
        if budget.projectiles>0 and budget.stats()>=budget.projectiles then
            require("nw/limit_feedback").limited(owner)
            return
        end
    else
        x,y,z=inst.Transform:GetWorldPosition()
        y=params.height
    end
    local dx,dz=tx-x,tz-z
    local length=math.sqrt(dx*dx+dz*dz)
    if seek.windup and (length>p.radius or seek.clear and not Effects.clear(x,z,tx,tz,Effects.scan(x,z,p.radius,p.flags))) then return end
    if length<C.distance_epsilon then dx,dz=1,0 else dx,dz=dx/length,dz/length end
    local shot=Field.shot(p,params.id,params.speed,params.lifetime)
    local plan=require("nw/cast_templates").single(shot)
    local fired=require("nw/executor").execute(plan,owner,x,z,dx,dz,y,nil,p._nw_root,inst._nw_cast_emissions)
    if not inst:IsValid() or not fired and not seek.spend_on_failure then return end
    if index then require("nw/firefly_escort").dispatch(table.remove(s.members,index),owner) end
    if seek.provoke then
        local combat=e.components.combat
        if not e:HasTag("player") and combat and not combat.target and combat:CanTarget(inst) then
            combat:SuggestTarget(inst)
        end
    end
    s.remaining=s.remaining-1
    if inst._nw_insect_count then inst._nw_insect_count:set(s.remaining) end
    if s.remaining==0 then s.finish() end
end

function M.start(s)
    local inst,c=s.inst,s.c
    local seek=c.seek
    local delay,interval=seek.delay,seek.interval
    if seek.scaled then delay,interval=Field.time(s.p,delay),Field.time(s.p,interval) end
    s.remaining=c.charges
    if c.escort then
        s.members=require("nw/firefly_escort").start(inst,s.owner,s.duration,c.charges)
        if not s.members then return end
    end
    if inst._nw_insect_count then inst._nw_insect_count:set(s.remaining) end
    if inst.StartField then inst:StartField() end
    local deadline=GetTime()+s.duration
    local next_ready=GetTime()+delay
    local center=c.escort and not inst._nw_motion and s.owner or inst
    local function seek_target()
        local now=GetTime()
        if s.closing or now<next_ready-1e-6 or now>=deadline then return end
        local x,_,z=center.Transform:GetWorldPosition()
        local e=nearest(s,x,z)
        if not e then
            if seek.windup then inst:DoTaskInTime(seek.scan_interval,seek_target) end
            return
        end
        if inst.AimField then inst:AimField(x,e) end
        if seek.windup then
            inst:DoTaskInTime(seek.windup,function()
                if s.closing or GetTime()>=deadline then return end
                fire(s,e)
                if inst:IsValid() and not s.closing then inst:DoTaskInTime(interval,seek_target) end
            end)
        else
            next_ready=now+interval
            fire(s,e)
        end
    end
    if seek.windup then inst:DoTaskInTime(delay,seek_target)
    else inst:DoPeriodicTask(seek.scan_interval or FRAMES,seek_target,delay) end
end
return M
