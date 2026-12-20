-- Station/class membership is determined by the full recipe catalogue.
-- Native search results, widget focus and player selections never enter it.
local Crafting=require("nw/crafting")
local T=require("nw/locale").t
local M={}
local class_order={"all","basic","modifier","control"}
local class_names={all="全部配方",basic="基础法术",modifier="法术修饰",control="施法控制"}
local by_station

local function build()
    local cards=require("nw/card_visuals").cards
    local tags=require("nw/card_tags")
    local stations={}
    for _,row in ipairs(require("nw/acquisition").menu_entries) do
        local identity=row.card and cards[row.card]
        if identity then
            local groups=stations[row.station]
            if not groups then
                groups={all={}}
                stations[row.station]=groups
            end
            local class=identity.primary_class
            groups[class]=groups[class] or {}
            tags.collect(row.card,groups[class],groups.all)
        end
    end
    return stations
end

local function groups_for(station)
    -- Every indexed row produces a card. Apply the live policy here so the
    -- same index survives a client receiving the server's difficulty setting.
    if not station or not Crafting.card_recipes_enabled() then return end
    by_station=by_station or build()
    return by_station[station]
end

local function options(groups)
    local result={}
    for _,id in ipairs(class_order) do
        if id=="all" or groups and groups[id] then
            result[#result+1]={data=id,text=T(class_names[id])}
        end
    end
    return result
end

function M.all_classes()
    return options(class_names)
end
function M.class_options(station)
    return options(groups_for(station))
end
function M.known_class(id)
    return class_names[id]~=nil
end
function M.has_class(station,id)
    if id=="all" then return true end
    local groups=groups_for(station)
    return class_names[id]~=nil and groups~=nil and groups[id]~=nil
end
function M.has_tag(station,choice,id)
    local groups=groups_for(station)
    local present=groups and groups[choice]
    return present and present[id] or false
end
function M.tags(station,choice)
    local groups=groups_for(station)
    local present=groups and groups[choice]
    if not present then return {} end
    return require("nw/card_tags").options(present)
end

-- Preserve the native list's order, duplicates and exact recipe objects.
-- The optional detail lookup saves a second scan when the grid refreshes.
function M.select(recipes,station,choice,selected,detail)
    local tagged=selected and next(selected)~=nil
    if not station or choice=="all" and not tagged then return recipes,true end
    local rows=require("nw/acquisition").by_name
    local cards=require("nw/card_visuals").cards
    local tags=tagged and require("nw/card_tags")
    local result,found={},false
    for _,data in ipairs(recipes) do
        local row=rows[data.recipe.name]
        local identity=row and row.station==station and row.card and cards[row.card]
        if identity and (choice=="all" or identity.primary_class==choice)
            and (not tagged or tags.matches(row.card,selected)) then
            result[#result+1]=data
            if data==detail then found=true end
        end
    end
    return result,found
end

function M.filter(recipes,station,choice,selected)
    local result=M.select(recipes,station,choice,selected)
    return result
end
return M
