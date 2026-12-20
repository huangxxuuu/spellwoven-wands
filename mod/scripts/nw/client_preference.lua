-- Single local persistent string. The caller owns the value and its
-- validation, encoding and change notifications. This module owns only the
-- asynchronous read/write order. Each key gets a separate instance.
local Preference = {}
Preference.__index = Preference

function Preference.new(key, accept, read, encode, onload)
    return setmetatable({
        key=key, accept=accept, read=read, encode=encode or tostring, onload=onload,
        revision=0, loaded=false, loading=false, writing=false,
    }, Preference)
end

local function deliver(self, callback)
    if self.read then callback(self.read()) else callback() end
end

function Preference:load(callback)
    if self.loaded then
        if callback then deliver(self, callback) end
        return
    end
    if callback then
        local waiters = self.waiters or {}
        self.waiters = waiters
        waiters[#waiters+1] = callback
    end
    if self.loading then return end
    self.loading = true
    local revision = self.revision
    TheSim:GetPersistentString(self.key, function(ok, value)
        -- A late disk read must not undo an edit made after the read began.
        if ok and revision == self.revision then self.accept(value) end
        self.loaded, self.loading = true, false
        if self.onload then self.onload() end
        local waiters = self.waiters
        self.waiters = nil
        if waiters then
            for _, fn in ipairs(waiters) do deliver(self, fn) end
        end
    end, false)
end

local function flush(self)
    if self.writing or self.pending == nil then return end
    local value = self.pending
    self.writing, self.pending = true, nil
    TheSim:SetPersistentString(self.key, self.encode(value), false, function()
        self.writing = false
        flush(self)
    end)
end

function Preference:save(value)
    self.revision = self.revision + 1
    self.loaded, self.pending = true, value
    flush(self)
end

return Preference
