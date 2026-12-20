local C=require("nw/constants/ui").card_icon
local M={}
local ATLAS="images/inventoryimages/nw_icons.xml"
local NAME="nw_icons.xml"
local atlas_hash
local function matches(atlas)
    if type(atlas)=="string" then
        if atlas==ATLAS then return true end
        if atlas:sub(-#NAME)~=NAME then return false end
        return atlas:sub(-#ATLAS):gsub("\\","/")==ATLAS
    end
    if type(atlas)=="number" then
        if atlas_hash==nil then atlas_hash=hash(resolvefilepath(ATLAS)) end
        return atlas==atlas_hash
    end
    return false
end
local function normalize(image)
    if matches(image.atlas) then
        image:SetSize(C.size,C.size)
    end
end
local texture=require("nw/method_adapter")(function(old)
    return function(self,...)
        old(self,...)
        normalize(self)
    end
end)
function M.install(image)
    image.SetTexture=texture(image.SetTexture)
    normalize(image)
end
return M
