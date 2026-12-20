-- Resume an on-demand task on the periodic grid of its original creation
-- tick. Delays are expressed in simulation time, independent of wall time.
local M={}

function M.origin()
    return GetTick and GetTick() or 0
end

function M.start(inst,origin,period,callback)
    local delay
    if origin and GetTick then
        local step=GetTickTime and GetTickTime() or FRAMES
        if step and step>0 then
            local ticks=math.max(1,math.ceil(period/step-.0001))
            delay=(ticks-(GetTick()-origin)%ticks)*step
        end
    end
    return inst:DoPeriodicTask(period,callback,delay)
end

return M
