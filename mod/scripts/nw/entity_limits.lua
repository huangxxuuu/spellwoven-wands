local C=require("nw/constants/performance")
local Ledger=require("nw/budget")
local Components=require("nw/spell_components")
local M={projectiles=0,fields=0,permanent_fields=0}
local ledgers={projectiles=Ledger.new(math.huge,math.huge),fields=Ledger.new(math.huge,math.huge),
    permanent_fields=Ledger.new(math.huge,math.huge)}
local records,permanent_queue={},{}
function M.category(p)
    -- An instant recall leaves a timed anchor. This also recognizes stored
    -- payloads compiled before anchors participated in live accounting.
    if p.kind=="instant" then
        if Components.of(p).instant=="recall" then return "fields" end
        return nil
    end
    if p.kind~="field" and p.kind~="note" then return "projectiles" end
    return Components.of(p).permanent and "permanent_fields" or "fields"
end
function M.spawn(owner,kind,name,owner_key)
    local release=M.acquire(owner,kind,nil,owner_key)
    if not release then return end
    -- A prefab constructor can throw as well as return nil. Report both to
    -- the executor so it can roll back the rest of the prepared batch.
    local ok,entity=pcall(SpawnPrefab,name)
    if not ok or not entity then
        release()
        if not ok then print("[NW] Failed to spawn "..name..": "..tostring(entity)) end
        return nil,nil,"SPAWN_FAILED"
    end
    M.bind(entity,release)
    return entity,release
end
local function unlink(record)
    local queue=record.queue
    if not queue then return end
    if record.prev then record.prev.next=record.next else queue.head=record.next end
    if record.next then record.next.prev=record.prev else queue.tail=record.prev end
    record.queue,record.prev,record.next=nil,nil,nil
end
local allowed={};for _,value in ipairs(C.live_options) do allowed[value]=true end
function M.configure(kind,value)
    if value==true then value=C.legacy_live_limit elseif value==false then value=0 end
    value=allowed[value] and value or 0
    local cap=value>0 and value or math.huge
    M[kind]=value
    ledgers[kind].per_player=kind=="fields" and cap or math.huge
    ledgers[kind].per_shard=kind=="fields" and math.huge or cap
end
function M.key(owner)
    if type(owner)=="string" then return owner end
    return owner and type(owner.userid)=="string" and owner.userid~="" and owner.userid
        or tostring(owner and owner.GUID or "neutral")
end
function M.acquire(owner,kind,loading,owner_key)
    local ledger=ledgers[kind]
    local key=owner_key or M.key(owner)
    if kind=="permanent_fields" and not loading then
        local shard_cap=ledger.per_shard
        while ledger.used>=shard_cap do
            local oldest=permanent_queue.head
            if not oldest then return end
            oldest.inst._nw_budget_evicted=true
            oldest.inst:Remove()
            oldest.release()
            require("nw/limit_feedback").limited(owner)
        end
    end
    local refund=ledger:acquire(key,loading)
    if not refund then require("nw/limit_feedback").limited(owner);return end
    if kind~="permanent_fields" then return refund end
    -- Only permanent entities need an ordering record and removal from a
    -- queue. Projectiles and timed fields retain just the refund callback.
    local record={}
    local function release()
        if not record then return end
        unlink(record)
        records[record.release]=nil
        record=nil
        refund()
    end
    record.release=release;records[release]=record
    return release
end
function M.bind(inst,release,order)
    inst._nw_live_budget=release
    local record=records[release]
    if record and not record.queue then
        local world=TheWorld
        if type(order)~="number" or order~=order or order==math.huge or order<0 then order=nil end
        world._nw_placement_order=math.max(world._nw_placement_order or 0,order or 0)
        if not order then world._nw_placement_order=world._nw_placement_order+1;order=world._nw_placement_order end
        record.inst,record.order=inst,order;inst._nw_permanent_order=order
        local queue=permanent_queue
        local previous=queue.tail
        if queue.head and order<queue.head.order then
            previous=nil
        else
            while previous and previous.order>order do previous=previous.prev end
        end
        local following
        if previous then following=previous.next else following=queue.head end
        record.queue,record.prev,record.next=queue,previous,following
        if previous then previous.next=record else queue.head=record end
        if following then following.prev=record else queue.tail=record end
    end
    if inst.ListenForEvent then inst:ListenForEvent("onremove",release) end
end
function M.restore_field(inst,owner,kind,order)
    if inst._nw_live_budget then return end
    M.bind(inst,M.acquire(owner,kind or "fields",true),order)
end
function M.stats(kind) return ledgers[kind or "projectiles"].used end
function M.owner_used(owner,kind) return ledgers[kind or "projectiles"].owners[M.key(owner)] or 0 end
return M
