local finite=require("nw/util").finite
local M={}
local weak_values={__mode="v"}
function M.new() return {permanent_spawned=0,instant_actions=0} end
-- The lookup is shard-local. A context lives only while a cast or one of its
-- stored payloads still references it. Save data contains no live references.
local function registry(world)
    local pool=world._nw_cast_emissions
    if not pool then
        pool=setmetatable({},weak_values)
        world._nw_cast_emissions=pool
    end
    return pool
end
function M.save(context)
    local world=TheWorld
    if not context.id then context.id=world.components.nw_identity:Next() end
    registry(world)[context.id]=context
    return {id=context.id,permanent_spawned=context.permanent_spawned,instant_actions=context.instant_actions}
end
function M.restore(data)
    if type(data)~="table" or type(data.id)~="string" or data.id==""
        or not finite(data.permanent_spawned)
        or data.permanent_spawned<0 or data.permanent_spawned~=math.floor(data.permanent_spawned) then
        return M.new()
    end
    local world=TheWorld
    world.components.nw_identity:Observe(data.id)
    local pool=registry(world)
    local context=pool[data.id] or {id=data.id,permanent_spawned=0}
    context.permanent_spawned=math.max(context.permanent_spawned,data.permanent_spawned)
    local actions=data.instant_actions
    if not finite(actions) or actions<0 or actions~=math.floor(actions) then actions=0 end
    context.instant_actions=math.max(context.instant_actions or 0,actions)
    pool[data.id]=context
    return context
end
return M
