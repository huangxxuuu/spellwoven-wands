local Effects=require("nw/spell_effects")
local Field=require("nw/field_effects")
local Target=require("nw/targeting")
local M={}

-- A mobile creature need not have health, combat, or hostility. Native
-- locomotors add their tag on the server, including on players and fliers.
M.swap_tags={"locomotor","wall"}
function M.swap_target(owner,e,flags)
    if e==owner or not e:IsValid() or not e.Transform or not e.components.locomotor
        or e:IsInLimbo() or e:HasTag("FX")
        or e.components.health and e.components.health:IsDead() and not e:HasTag("playerghost") then
        return false
    end
    return not (flags and flags.targets) or Target.matches(owner,e,flags.targets)
end

local function check_water(e)
    if e.components.drownable then e.components.drownable:CheckDrownable() end
end

-- Never redirect the destination or trace a path between the endpoints.
-- Let the game evaluate water and platforms after the physics move.
local function move(e,x,z)
    if e.Physics then e.Physics:Teleport(x,0,z)
    else e.Transform:SetPosition(x,0,z) end
    if e.components.drownable then e:DoTaskInTime(0,check_water) end
end

function M.swap(s,e)
    local owner=s.owner
    if s.swapped or s.p.secondary or not owner:HasTag("player") or not Effects.live(owner)
        or not M.swap_target(owner,e,s.p.flags) then return end
    local x,_,z=owner.Transform:GetWorldPosition()
    local tx,_,tz=e.Transform:GetWorldPosition()
    s.swapped=true
    move(owner,tx,tz)
    move(e,x,z)
    Effects.fx("nw_swap_ripple",x,z)
    Effects.fx("nw_swap_ripple",tx,tz)
end

M.anchor_prefab="nw_return_anchor"
function M.can_recall(owner)
    return owner and owner:IsValid() and owner:HasTag("player")
end
function M.flashback(owner,p,x,z,anchor)
    if not M.can_recall(owner) then
        if anchor and anchor:IsValid() then anchor:Remove() end
        return
    end
    local world=TheWorld
    -- Each anchor owns its coordinates, timer and departure listeners.
    -- Recasting never replaces or reschedules another pending return.
    anchor=anchor or require("nw/entity_limits").spawn(owner,"fields",M.anchor_prefab)
    if not anchor or not anchor:IsValid() then return end
    anchor.Transform:SetPosition(x,0,z)
    local function cancel() anchor:Remove() end
    for _,event in ipairs({"onremove","ms_playerdespawnanddelete","ms_playerdespawnandmigrate"}) do
        anchor:ListenForEvent(event,cancel,owner)
    end
    local delay=math.max(require("nw/constants/limits").min_lifetime,Field.time(p,p.return_delay))
    anchor:SetDuration(delay)
    anchor:DoTaskInTime(delay,function()
        if TheWorld==world and owner:IsValid() then
            local ox,_,oz=owner.Transform:GetWorldPosition()
            move(owner,x,z)
            Effects.fx("nw_recall_flash",ox,oz)
            Effects.fx("nw_recall_flash",x,z)
        end
        cancel()
    end)
end
return M
