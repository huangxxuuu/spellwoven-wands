-- One directed link per initiator. Only the initiator updates its bridge
-- and applies damage. An endpoint may also receive one independent link.
local C=require("nw/constants/combat")
local Default=require("nw/constants/modifiers").effects.twin_arc
local Modifiers=require("nw/modifier_components")
local Target=require("nw/targeting")
local Effects=require("nw/spell_effects")
local Geometry=require("nw/geometry")
local Size=require("nw/projectile_size")
local Partners=require("nw/twin_arc_partners")
local BREAKABLES={breakables=true}
local eps=1e-4
local M={}

local function hide(link)
    local fx=link.fx
    link.fx=nil
    if fx and fx:IsValid() then fx:Remove() end
end

local function disconnect(link)
    link.source.arc_out=nil
    link.target.arc_in=nil
    hide(link)
end

local function follow(link,x,z)
    local inst=link.target.inst
    if inst:IsValid() then
        local tx,ty,tz=inst.Transform:GetWorldPosition()
        local dx,dz=tx-x,tz-z
        if dx*dx+dz*dz<=link.limit_sq then return dx,dz,ty end
    end
    disconnect(link)
end

local function spend(batch)
    batch.unspent=(batch.unspent or batch.count)-1
    if batch.unspent==0 then batch.cells=nil end
end

function M.retire(s)
    local batch=s.arc_batch
    if not batch then return end
    s.arc_batch,s.arc_budget=nil,nil
    batch[s.arc_index]=nil
    batch.live=(batch.live or batch.count)-1
    if not s.arc_sent_to then spend(batch) end
    Partners.remove(batch,s)
    if s.arc_out then disconnect(s.arc_out) end
    if s.arc_in then disconnect(s.arc_in) end
end

function M.add(batch,s,budget)
    if not s.inst:IsValid() then return batch end
    batch=batch or {count=0,live=0,unspent=0}
    batch.count=batch.count+1
    batch.live=batch.live+1
    batch.unspent=batch.unspent+1
    batch[batch.count]=s
    s.arc_index,s.arc_batch,s.arc_budget=batch.count,batch,budget
    budget.count=budget.count+1
    s.inst:ListenForEvent("onremove",function() M.retire(s) end)
    return batch
end

-- A stored field may sleep or temporarily lose its caster. Keep the
-- connection slots, but don't leave a live proxy or deal damage meanwhile.
function M.suspend(s)
    -- A moving receiver can leave a sleeping field and return before it
    -- wakes. Crossing the break distance still ends the connection.
    local link=s.arc_out
    if link and not link.target.arc_suspended then
        local x,_,z=s.inst.Transform:GetWorldPosition()
        follow(link,x,z)
    end
    if s.arc_suspended then return end
    s.arc_suspended=true
    Partners.remove(s.arc_batch,s)
    if s.arc_out then hide(s.arc_out) end
    if s.arc_in then hide(s.arc_in) end
end

local function show(link,x,z,dx,dz,ty)
    local s,other=link.source,link.target
    local fx=Effects.fx("nw_arc_fx",x,z,s.height)
    if not fx then return end
    link.fx=fx
    if fx.SetTwinArc then
        local ph=other.height or (ty>0 and ty or s.height)
        fx:SetTwinArc(-1,dx,dz,other.inst,ph-s.height,Size.factor(s.p),s.owner.userid or "",s.inst)
    else
        fx:SetSpan(dx,dz)
    end
end

local function scan(link,s,now,x,z,dx,dz,electric)
    local arc,f=s.arc_params,s.p.flags
    link.scan=now+arc.scan_interval
    local length_sq=dx*dx+dz*dz
    local hits=link.hits
    -- Long-lived fields only retain targets through their cooldown.
    if hits and now+eps>=link.prune then
        for e,due in pairs(hits) do
            if due<=now+eps then hits[e]=nil end
        end
        link.prune=now+arc.interval
    end
    for _,e in ipairs(Effects.scan(x+dx/2,z+dz/2,arc.scan_radius,f)) do
        if (not hits or not hits[e] or hits[e]<=now+eps) and Target.accepts(s.owner,e,f,BREAKABLES) then
            local tx,_,tz=e.Transform:GetWorldPosition()
            if Geometry.sweep(x,z,dx,dz,length_sq,tx,tz,e:GetPhysicsRadius(C.collision_radius)+arc.hit_padding) then
                if not hits then
                    hits={}
                    link.hits,link.prune=hits,now+arc.interval
                end
                hits[e]=now+arc.interval
                local damage=Modifiers.effect_damage(f.twin_arc,arc)
                electric(s.owner,e,x,z,damage*(s.p.effect_scale or 1)*Effects.wet_mult(e,f),s.p,true,s.height,nil,true)
                if s.arc_out~=link or not s.owner:IsValid() then return end
            end
        end
    end
end

local function connect(batch,s,x,z)
    local b,tick=s.arc_budget,GetTick()
    if b.tick~=tick then
        b.tick=tick
        b.left=math.max(b.count-1,3)
    end
    if b.left<=0 then return end
    local other,dx,dz,ty,index=Partners.find(batch,s,x,z,s.arc_params.max_distance)
    if not other then return end
    b.left=b.left-1
    local limit=s.arc_params.break_distance or Default.break_distance
    local link={source=s,target=other,limit_sq=limit*limit}
    s.arc_sent_to,s.arc_out,other.arc_in=index,link,link
    Partners.remove(batch,other)
    spend(batch)
    return link,dx,dz,ty
end

function M.step(s,now,electric)
    local batch=s.arc_batch
    if (batch.live or batch.count)<2 then return end
    local link=s.arc_out
    -- A two-endpoint cast has no alternative to the forbidden reverse link.
    local seek=not s.arc_sent_to and not (batch.count==2 and batch.unspent==1)
    local idle=not link and not seek and (not batch.cells or s.arc_in)
    if idle and not s.arc_suspended then return end
    if not s.inst:IsValid() then M.retire(s);return end
    if not (s.owner and s.owner:IsValid()) or s.inst._nw_stored and s.inst:IsAsleep() then
        M.suspend(s)
        return
    end
    s.arc_suspended=nil
    if idle then return end
    local x,_,z=s.inst.Transform:GetWorldPosition()
    Partners.track(batch,s,x,z)
    if not link and not seek then return end
    local dx,dz,ty
    if link then
        dx,dz,ty=follow(link,x,z)
        if not dx then return end
        local other=link.target
        if other.arc_suspended or other.inst._nw_stored and other.inst:IsAsleep() then
            hide(link)
            return
        end
    else
        s.arc_params=s.arc_params or Modifiers.params("twin_arc",s.p.flags.twin_arc)
        link,dx,dz,ty=connect(batch,s,x,z)
        if not link then return end
    end
    if not link.fx then show(link,x,z,dx,dz,ty) end
    if not link.scan or link.scan<=now+eps then scan(link,s,now,x,z,dx,dz,electric) end
end

return M
