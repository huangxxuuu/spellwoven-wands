local M={adapter=require("nw/method_adapter")}

function M.wrap_attacked(combat,adapt)
    local key=combat.GetAttacked_Internal and "GetAttacked_Internal" or "GetAttacked"
    combat[key]=adapt(combat[key])
end

-- Keep the pcall boundary at the original operation. Passing its results
-- directly preserves zero results, nil holes and nested calls without packs.
function M.restore(component,field,previous,ok,...)
    component[field]=previous
    if not ok then error((...),0) end
    return ...
end

function M.scale_special(special,factor)
    if not special then return end
    local scaled={}
    for k,v in pairs(special) do scaled[k]=type(v)=="number" and v*factor or v end
    return scaled
end

return M
