-- The game stores numbers as doubles. tostring can switch to exponential
-- notation well before a sequence stops incrementing exactly.
local MAX_SEQUENCE = 9007199254740991
local function safe(value)
    return type(value)=="number" and value>=0 and value<=MAX_SEQUENCE and value==math.floor(value)
end
-- Lua 5.1's default number serializer can round a large integer. Preserve
-- the numeric format of ordinary world saves, using decimal text only when
-- the value would otherwise be lossy.
local function saved_integer(value)
    if value>=1e14 then return string.format("%.0f",value) end
    return value
end
local function read_integer(value)
    if type(value)=="string" and #value<=16 and value:match("^%d+$") then return tonumber(value) end
    return value
end
local Identity = Class(function(self, inst)
    self.sequence, self.generation = 0, 0
end)
function Identity:Next()
    if self.sequence==MAX_SEQUENCE then
        self.generation,self.sequence=self.generation+1,0
    end
    self.sequence = self.sequence + 1
    local shard=tostring(TheShard:GetShardId())
    if self.generation>0 then shard=shard.."/"..string.format("%.0f",self.generation) end
    return table.concat({"nw",TheNet:GetSessionIdentifier(),shard,string.format("%.0f",self.sequence)},":")
end
local function advance(self,generation,sequence)
    if not safe(sequence) or not safe(generation) or generation>=MAX_SEQUENCE then return end
    if generation>self.generation then
        self.generation,self.sequence=generation,sequence
    elseif generation==self.generation then
        self.sequence=math.max(self.sequence,sequence)
    end
end
function Identity:Observe(id)
    if type(id)~="string" then return end
    local session,shard,sequence=id:match("^nw:([^:]+):([^:]+):(%d+)$")
    if not sequence or #sequence>16 or session~=TheNet:GetSessionIdentifier() then return end
    local base,generation=shard:match("^([^/]+)/(%d+)$")
    if (base or shard)~=tostring(TheShard:GetShardId()) then return end
    advance(self,tonumber(generation or "0"),tonumber(sequence))
end
function Identity:OnSave()
    return {sequence=saved_integer(self.sequence),generation=self.generation>0 and saved_integer(self.generation) or nil}
end
function Identity:OnLoad(data)
    if type(data)=="table" then advance(self,read_integer(data.generation or 0),read_integer(data.sequence)) end
end
return Identity
