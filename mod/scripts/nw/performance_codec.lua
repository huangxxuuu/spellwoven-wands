-- The client receives a complete vector of option indices. Shard updates
-- use the same ordering, with zero reserved for a key that did not change.
local Request=require("nw/constants/performance").request
local M={}

function M.index(spec,value)
    for i,v in ipairs(spec.options) do if v==value then return i end end
    return 1
end

function M.encode(specs,values,partial)
    local result={}
    for i,spec in ipairs(specs) do
        local value=values[spec.key]
        result[i]=partial and value==nil and "0" or tostring(M.index(spec,value))
    end
    return table.concat(result,",")
end

function M.decode(specs,encoded,partial)
    if type(encoded)~="string" or #encoded>Request.max_snapshot_length then return end
    local values,count={},0
    for token in encoded:gmatch("[^,]+") do
        count=count+1
        local spec,index=specs[count],tonumber(token)
        if not spec or not index or index~=math.floor(index) or index<0 or index>#spec.options then return end
        if index==0 then
            if not partial then return end
        else
            if partial and spec.key=="sync_performance" then return end
            if spec.options[index]==nil then return end
            values[spec.key]=spec.options[index]
        end
    end
    if count==#specs then return values end
end

return M
