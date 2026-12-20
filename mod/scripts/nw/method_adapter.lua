-- One cache per hook. Only share wrappers whose sole variable dependency
-- is the method they wrap. A foreign method may close over its own entity,
-- so both the key and its adapter must be collectible under Lua 5.1.
return function(build)
    local adapters=setmetatable({},{__mode="kv"})
    return function(method)
        if type(method)~="function" then return build(method) end
        local wrapped=adapters[method]
        if not wrapped then
            wrapped=build(method)
            adapters[method]=wrapped
        end
        return wrapped
    end
end
