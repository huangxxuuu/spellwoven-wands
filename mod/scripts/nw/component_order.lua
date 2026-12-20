-- Bind once at registration. Never derive execution order from pairs().
return function(order,params)
    local keys={}
    for _,key in ipairs(order) do
        if params[key] then keys[#keys+1]=key end
    end
    return keys
end
