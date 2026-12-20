local M = {}
local function next_value(self)
    self.state = (self.state * 16807) % 2147483647
    return (self.state - 1) / 2147483646
end
local function integer(self,n)
    assert(n >= 1 and n == math.floor(n), "invalid random range")
    return math.floor(self:next() * n) + 1
end
local function fork(self)
    self:next()
    return M.new(2147483647-self.state)
end
local function shuffle(self,list)
    for i = #list, 2, -1 do
        local j = self:int(i)
        list[i], list[j] = list[j], list[i]
    end
end
function M.new(seed)
    assert(type(seed) == "number" and seed >= 1 and seed <= 2147483646 and seed == math.floor(seed), "invalid seed")
    return {state=seed, next=next_value, int=integer, fork=fork, shuffle=shuffle}
end
return M
