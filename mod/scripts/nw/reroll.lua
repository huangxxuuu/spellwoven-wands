-- Share one pair of wrappers per player. Pass the original return list
-- straight through, including nils or extra results from other mods.
local function save_components(player,data,...)
    data=data or {}
    for _,hook in ipairs(player._nw_reroll) do
        data[hook.key]=player.components[hook.key]:OnSave()
    end
    return data,...
end

local function save(player,...)
    local original=player._nw_reroll.save
    if original then return save_components(player,original(player,...)) end
    return save_components(player)
end

local function load_components(player,data,...)
    local hooks=player._nw_reroll
    for _,hook in ipairs(hooks) do
        player.components[hook.key]:OnLoad(data and data[hook.key])
    end
    for _,hook in ipairs(hooks) do
        if hook.after_load then hook.after_load(player) end
    end
    return ...
end

local function load(player,data,...)
    local original=player._nw_reroll.load
    if original then return load_components(player,data,original(player,data,...)) end
    return load_components(player,data)
end

return function(player,key,after_load)
    local hooks=player._nw_reroll
    if not hooks then
        hooks={save=player.SaveForReroll,load=player.LoadForReroll}
        player._nw_reroll=hooks
        player.SaveForReroll,player.LoadForReroll=save,load
    end
    for _,hook in ipairs(hooks) do if hook.key==key then return end end
    hooks[#hooks+1]={key=key,after_load=after_load}
end
