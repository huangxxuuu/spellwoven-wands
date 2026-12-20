-- One owner world and one task per family of client visuals. The family
-- chooses its cadence, update order, and which tails outlive their source.
local M={}

function M.start(world,key,pool,period,tick,delay)
    pool.world,pool.key=world,key
    world[key]=pool
    pool.task=world:DoPeriodicTask(period,tick,delay)
    if pool.onremove then world:ListenForEvent("onremove",pool.onremove) end
    return pool
end

function M.stop(pool)
    if pool.closed then return end
    pool.closed=true
    pool.task:Cancel()
    local world=pool.world
    if pool.onremove then world:RemoveEventCallback("onremove",pool.onremove) end
    if world[pool.key]==pool then world[pool.key]=nil end
end

-- Indexed families remove from both a reverse tick and entity callbacks.
-- Keep their swap-with-last order and make a second removal a no-op.
function M.add(pool,list,state)
    state.pool,state.index=pool,#list+1
    list[state.index]=state
end

function M.remove(pool,list,state)
    local index=state.index
    if not index or list[index]~=state then return end
    local last=list[#list]
    list[index],last.index=last,index
    list[#list]=nil
    state.index=nil
    if #list==0 then M.stop(pool) end
end

return M
