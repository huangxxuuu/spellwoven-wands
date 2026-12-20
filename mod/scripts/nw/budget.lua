local M = {}
local function charge(ledger, owner, count, loading)
    local used = ledger.owners[owner] or 0
    if not loading and (used + count > ledger.per_player or ledger.used + count > ledger.per_shard) then
        return false
    end
    ledger.used, ledger.owners[owner] = ledger.used + count, used + count
    return true
end
local function refund(ledger, owner, count)
    ledger.used = ledger.used - count
    local left = ledger.owners[owner] - count
    ledger.owners[owner] = left ~= 0 and left or nil
end

-- Live spawns go straight to active. The release callback itself is the
-- single-use token, including on spawn failure or repeated onremove events.
local function acquire(self, owner, loading)
    if type(owner) ~= "string" or not charge(self, owner, 1, loading) then return end
    return function()
        if not owner then return end
        refund(self, owner, 1)
        owner = nil
    end
end

function M.new(per_player, per_shard)
    assert(per_player > 0 and per_shard >= per_player)
    local b = { used = 0, owners = {}, tokens = {}, next_id = 1, per_player = per_player, per_shard = per_shard }
    b.acquire = acquire
    function b:reserve(owner, count)
        if type(owner) ~= "string" or type(count) ~= "number" or count < 0
            or count ~= math.floor(count) or count == math.huge then return nil, "INVALID_BUDGET" end
        if not charge(self, owner, count) then return nil, "PROJECTILE_LIMIT" end
        local id = self.next_id
        self.next_id = id + 1
        self.tokens[id] = { owner = owner, pending = count, active = 0 }
        return id
    end
    function b:activate(id, count)
        local t = self.tokens[id]
        if not t or type(count) ~= "number" or count < 0 or count ~= math.floor(count)
            or count > t.pending then return false end
        t.pending, t.active = t.pending - count, t.active + count
        return true
    end
    function b:release(id, count, pending)
        local t = self.tokens[id]
        local key = pending and "pending" or "active"
        if not t or type(count) ~= "number" or count < 0 or count ~= math.floor(count)
            or count > t[key] then return false end
        t[key] = t[key] - count
        refund(self, t.owner, count)
        if t.pending + t.active == 0 then self.tokens[id] = nil end
        return true
    end
    function b:cancel(id)
        local t = self.tokens[id]
        if not t then return end
        local n = t.pending + t.active
        refund(self, t.owner, n)
        self.tokens[id] = nil
    end
    return b
end
return M
