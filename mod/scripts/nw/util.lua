local M = {}
local function copy_table(value)
    local result = {}
    for k, v in pairs(value) do
        if type(v) == "table" then v = copy_table(v) end
        result[k] = v
    end
    return result
end
function M.copy(value)
    if type(value) ~= "table" then return value end
    return copy_table(value)
end
-- For top-level overrides on read-only templates. A caller writing into
-- nested fields must copy them too. Independent snapshots use copy above.
function M.shallow(value)
    local result = {}
    for key, field in pairs(value) do result[key] = field end
    return result
end
function M.finite(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end
return M
