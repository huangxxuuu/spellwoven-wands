local C=require("nw/constants/performance").permanent_motion
local Limits=require("nw/spell_limits")
local Registry=require("nw/cleanup_registry")
local M={timeout=C.timeout_minutes*C.seconds_per_minute,max_elapsed=C.max_elapsed_minutes*C.seconds_per_minute,threshold=C.threshold}

local function advance(state,now)
    if state.absent<M.max_elapsed then
        state.absent=math.min(M.max_elapsed,state.absent+math.max(0,now-state.updated_at))
    end
    state.updated_at=now
end

local function activity(state,active,now)
    advance(state,now)
    if active or state.active then state.absent=0 end
    state.active=active
end

local function observe(inst,state,now)
    local probe=state.probe
    if probe:IsValid() and not probe.sleepstatepending then
        activity(state,not probe:IsAsleep(),now)
    else
        advance(state,now)
    end
end

function M.sync(inst,x,z)
    local state=inst._nw_cleanup_state
    if not state then return end
    if x==nil or z==nil then
        local px,_,pz=inst.Transform:GetWorldPosition()
        x,z=px,pz
    end
    if state.x~=x or state.z~=z then
        state.x,state.z=x,z
        state.probe.Transform:SetPosition(x,0,z)
    end
end

local function tick(world)
    local pool=world._nw_permanent_motion_cleanup
    local now=GetTime()
    local collect=Limits.permanent_motion_cleanup and pool.count>M.threshold
    local expired
    for inst,state in pairs(pool.items) do
        if inst:IsValid() then
            observe(inst,state,now)
            if not Limits.permanent_motion_cleanup then state.absent=0 end
            if collect and state.active==false and not state.probe.sleepstatepending
                and state.absent>=M.timeout then
                expired=expired or {}
                expired[#expired+1]=inst
            end
        end
    end
    if expired then
        for _,inst in ipairs(expired) do if inst:IsValid() then inst:Remove() end end
    end
end

function M.unwatch(inst)
    local state=inst._nw_cleanup_state
    if state and state.release then state.release() end
end

function M.track(inst)
    if not inst._nw_stored or not inst._nw_motion then return false end
    Registry.add(TheWorld,"permanent_motion_cleanup",inst)
    return true
end

function M.watch(inst)
    if not M.track(inst) or not Limits.permanent_motion_cleanup or inst._nw_cleanup_state then return end
    local pool=TheWorld._nw_permanent_motion_cleanup
    if not pool then pool={items={},count=0};TheWorld._nw_permanent_motion_cleanup=pool end
    local absent=tonumber(inst._nw_stored.cleanup_absent) or 0
    if absent~=absent then absent=0 end
    local now=GetTime()
    local state={absent=math.max(0,math.min(M.max_elapsed,absent)),updated_at=now}
    local probe=CreateEntity()
    probe.entity:AddTransform()
    probe.entity:SetCanSleep(true)
    probe.persists=false
    state.probe=probe
    inst._nw_cleanup_state=state
    M.sync(inst)
    probe:ListenForEvent("entitywake",function() activity(state,true,GetTime()) end)
    probe:ListenForEvent("entitysleep",function() activity(state,false,GetTime()) end)
    pool.items[inst]=state;pool.count=pool.count+1
    state.release=function()
        if inst._nw_cleanup_state~=state then return end
        pool.items[inst]=nil;pool.count=pool.count-1
        inst._nw_cleanup_state=nil
        if inst.RemoveEventCallback then inst:RemoveEventCallback("onremove",state.release) end
        if probe:IsValid() then probe:Remove() end
        if pool.count==0 and pool.task then pool.task:Cancel();pool.task=nil end
    end
    inst:ListenForEvent("onremove",state.release)
    if not pool.task then pool.task=TheWorld:DoPeriodicTask(C.interval,tick) end
end

local function disable(inst)
    if not inst._nw_cleanup_state then return end
    if inst._nw_stored then inst._nw_stored.cleanup_absent=0 end
    M.unwatch(inst)
end

function M.refresh(world,enabled)
    Registry.refresh(world,"permanent_motion_cleanup",enabled and M.watch or disable)
end

function M.elapsed(inst)
    local state=inst._nw_cleanup_state
    if not Limits.permanent_motion_cleanup or not state then return end
    local now=GetTime()
    observe(inst,state,now)
    return state.absent
end
return M
