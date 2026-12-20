local Effects=require("nw/spell_effects")
local M={}
function M.hit(s,target,x,z)
    require("nw/explosions").hit(s.owner,s.p,x,z)
    if s.p and s.p.event=="hit" and s.fire then
        local previous=s.hit_payload_fired
        s.hit_payload_fired=true
        local fired=s.fire(x,z,s.dx,s.dz,target)
        s.hit_payload_fired=previous or fired==true
    end
end
function M.timer(s,x,z,timers)
    local g=s.group
    if not s.fire or not g or not g.child then return end
    s.timer_done=true
    if not timers then s.fire(x,z,s.dx,s.dz);return end
    -- First arrival fixes the order of RNG and budget draws. A better lane
    -- can update its own group's launch point without changing that order.
    local entry=g.timer_queued
    local rank=s.timer_rank or math.huge
    if not entry then
        entry={group=g}
        g.timer_queued=entry
        timers[#timers+1]=entry
    elseif rank>=entry.rank then return end
    entry.fire,entry.x,entry.z=s.fire,x,z
    entry.dx,entry.dz,entry.rank=s.dx,s.dz,rank
end
function M.flush(timers)
    for i=1,#timers do
        local entry=timers[i]
        timers[i]=nil
        entry.group.timer_queued=nil
        entry.fire(entry.x,entry.z,entry.dx,entry.dz)
    end
end
function M.finish(s,x,z)
    if s.payload_finished then return end
    s.payload_finished=true
    if not s.p or not s.fire or not Effects.live(s.owner) then return end
    if s.p.event=="hit" then
        if not s.hit_payload_fired then s.fire(x,z,s.dx,s.dz) end
    elseif s.p.event=="timer" and not s.timer_done and not (s.group and s.group.timer_queued) then
        M.timer(s,x,z)
    end
end
return M
