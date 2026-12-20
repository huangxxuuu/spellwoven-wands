local Visual=require("nw/visual")
local M={}
function M.layers(code,broken)
    local atlas=Visual.atlas(code)
    local body,tail,head=Visual.icon_names(code,broken)
    return {{atlas=atlas,image=body},{atlas=atlas,image=tail},{atlas=atlas,image=head}}
end
local function layers(item)
    local code=item._nw_look:value()
    local broken=item._nw_broken:value()
    if code~=item._nw_icon_code or broken~=item._nw_icon_broken then
        item._nw_icon_layers=M.layers(code,broken)
        item._nw_icon_code,item._nw_icon_broken=code,broken
    end
    return item._nw_icon_layers
end
local function image_changed(inst)
    inst:PushEvent("imagechange")
end
function M.install(inst)
    inst.layeredinvimagefn=layers
    inst:ListenForEvent("nw_lookdirty",image_changed)
end
function M.recipe(tier)
    local layers=M.layers(Visual.recipe_code(tier),false)
    return function() return layers end
end
return M
