-- Split one swept step at timed triggers and contacts, in dispatch order.
-- A shot owns its cursor. Never keep the world's per-frame timer queue on it.
local C=require("nw/constants/projectile_runtime").collision
local Trails=require("nw/elemental_trails")
local Triggers=require("nw/projectile_triggers")
local M={}

function M.begin(s,flags,elemental,x,z,nx,nz,age,elapsed,deadline)
    local c=s._timeline
    if not c then c={};s._timeline=c end
    c.flags,c.elemental=flags,elemental
    c.x,c.z,c.dx,c.dz=x,z,nx-x,nz-z
    c.age,c.elapsed,c.deadline,c.t=age,elapsed,deadline,0
    return c
end

local function trail(c,inst,s,t)
    if t<=c.t then return end
    if c.flags.dark or c.elemental then
        local ax,az=c.x+c.dx*c.t,c.z+c.dz*c.t
        local bx,bz=c.x+c.dx*t,c.z+c.dz*t
        if c.flags.dark then require("nw/dark_fog").trail(inst,s,ax,az,bx,bz) end
        if c.elemental then Trails.trail(inst,s,ax,az,bx,bz) end
    end
    c.t=t
end

function M.advance(c,inst,s,t,timers)
    if c.deadline and c.deadline<=c.age+t*c.elapsed+C.time_epsilon then
        local f=c.elapsed>0 and math.max(0,math.min(1,(c.deadline-c.age)/c.elapsed)) or 0
        trail(c,inst,s,f)
        Triggers.timer(s,c.x+c.dx*f,c.z+c.dz*f,timers)
        c.deadline=nil;s.timer_done=true
        if not inst:IsValid() then return end
    end
    trail(c,inst,s,t)
end

return M
