local C=require("nw/constants/performance").trail
-- An unlimited burst must not permanently size the spare record list.
local MAX_SPARES=C.options[#C.options]
local M={limit=0,options=require("nw/util").copy(C.options),key="nw_weave_trail_limit_v1"}
local allowed={};for _,limit in ipairs(M.options) do allowed[limit]=true end
local legacy=C.legacy
local function normalize(limit) return allowed[limit] and limit or legacy[limit] end
local preference=require("nw/client_preference").new(M.key,function(value)
    local n=normalize(tonumber(value))
    if n~=nil then M.configure(n) end
end)

local function owner_userid(source)
    if not source then return "" end
    local id=source._nw_trail_userid and source._nw_trail_userid:value()
    if type(id)=="string" then return id end
    local owner=source._shot and source._shot.owner or source._nw_owner
    return owner and type(owner.userid)=="string" and owner.userid or ""
end

function M.ceiling(source)
    if M.limit==0 then return math.huge end
    local userid=ThePlayer and ThePlayer.userid
    local mine=type(userid)=="string" and userid~="" and owner_userid(source)==userid
    return mine and M.limit or math.floor(M.limit*C.other_fraction)
end

function M.can_emit(source,count)
    if M.limit==0 then return true end
    local pool=TheWorld and TheWorld._nw_trail_budget
    local needed=(pool and pool.count or 0)+(count or 1)
    -- Below the common threshold everyone fits. Only the last quarter
    -- requires reading a replicated owner, which can change between frames.
    if needed>M.limit then return false end
    if needed<=math.floor(M.limit*C.other_fraction) then return true end
    return needed<=M.ceiling(source)
end

local function close(pool)
    pool.free,pool.spares=nil,0
    if pool.world.RemoveEventCallback then pool.world:RemoveEventCallback("onremove",pool.onremove) end
    if pool.world._nw_trail_budget==pool then pool.world._nw_trail_budget=nil end
end

function M.remove(part)
    local record=part._trail_record
    if not record then return end
    local pool=record.pool
    pool.parts[part]=nil;part._trail_record=nil
    pool.count=pool.count-1
    local dispose=record.dispose
    record.dispose,record.pool,record.born=nil,nil,nil
    if pool.spares<MAX_SPARES then
        record.next=pool.free
        pool.free=record
        pool.spares=pool.spares+1
    end
    dispose(part)
    if pool.count==0 then close(pool) end
end

function M.configure(limit)
    M.limit=normalize(limit) or 0
end
function M.install(env,G)
    if not G.TheNet:IsDedicated() then
        if not preference.loaded then M.configure(env.GetModConfigData("client_trail_limit",true)) end
        M.load()
    end
end
function M.load(callback)
    preference:load(callback)
end
function M.set(value)
    if not allowed[value] then return false end
    M.configure(value)
    preference:save(value)
    return true
end
function M.clear()
    local pool=TheWorld and TheWorld._nw_trail_budget
    if pool then pool.onremove() end
end

function M.track(part,born,dispose)
    local record=part._trail_record
    if record then record.born=born;return end
    local pool=TheWorld._nw_trail_budget
    if not pool then
        pool={world=TheWorld,parts={},count=0,spares=0}
        TheWorld._nw_trail_budget=pool
        pool.onremove=function()
            -- Repeated next(parts) from the start scans past the same empty
            -- hash slots on every disposal. Deleting the current key is safe.
            while pool.count>0 do
                for p in pairs(pool.parts) do M.remove(p) end
            end
            if pool.world._nw_trail_budget==pool then close(pool) end
        end
        if TheWorld.ListenForEvent then TheWorld:ListenForEvent("onremove",pool.onremove) end
    end
    record=pool.free
    if record then
        pool.free=record.next
        pool.spares=pool.spares-1
        record.next=nil
    else record={} end
    record.pool,record.dispose,record.born=pool,dispose,born
    part._trail_record=record
    pool.parts[part]=true;pool.count=pool.count+1
end
return M
