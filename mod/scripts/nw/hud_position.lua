local C=require("nw/constants/ui_misc").hud_position
local M={key="nw_weave_hud_position_v1"}
local saved
local function finite(n)
    return type(n)=="number" and n==n and n~=math.huge and n~=-math.huge
end
function M.validate(value)
    if type(value)~="table" or value.version~=1 or not finite(value.x) or not finite(value.y)
        or value.x<0 or value.x>1 or value.y<0 or value.y>1 then return nil end
    return {version=1,x=value.x,y=value.y}
end
function M.clamp(x,y,width,bottom,top,sw,sh)
    local left,right=width/2+C.margin,sw-width/2-C.margin
    local low,high=-bottom+C.margin,sh-top-C.margin
    return left<=right and math.max(left,math.min(right,x)) or sw/2,
        low<=high and math.max(low,math.min(high,y)) or (sh-bottom-top)/2
end
local preference=require("nw/client_preference").new(M.key,function(str)
    if str and #str>0 then
        local valid,value=pcall(require("json").decode,str)
        if valid then saved=M.validate(value) end
    end
end,function() return M.validate(saved) end,function(value) return require("json").encode(value) end)
function M.load(callback)
    preference:load(callback)
end
function M.save(value)
    value=M.validate(value)
    if not value then return false end
    saved=value
    preference:save(value)
    return true
end
return M
