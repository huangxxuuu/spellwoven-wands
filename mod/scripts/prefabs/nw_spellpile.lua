local C=require("nw/constants/prefabs").spellpile
local T=require("nw/locale").t
local Pile=require("nw/cardpile")
local stride=Pile.stride
local Ground=require("nw/ground_card")
local Mark=require("nw/recycle_mark")
local assets=Ground.assets()
local function show(inst)
    local surface=inst._surface:value()
    local code,count=surface%stride,math.floor(surface/stride)
    local layout=inst._layers:value()
    local separated=inst._separated:value()
    Ground.show(inst,code,count,layout,separated)
    if inst._nw_outline then Ground.show(inst._nw_outline,code,count,layout,separated) end
end

local function update(inst)
    inst._update=nil
    local box=inst.components.container
    box._nw_return=nil
    local count=box:NumItems()
    if count<=1 then
        box:Close()
        box:DropEverything()
        inst:Remove()
        return
    end
    local code,layout=Ground.surface(box,count)
    if code then
        inst._layers:set(layout)
        inst._surface:set(count*stride+code)
        inst.components.named:SetName(string.format(T("法术牌堆（%d/%d）"),count,box:GetNumSlots()))
        show(inst)
    end
end
local function schedule(inst,data)
    inst.components.container._nw_return=data and data.prev_item and data
    if not inst._update then inst._update=inst:DoTaskInTime(0,update) end
end

local function display_name(inst)
    return string.format(T("法术牌堆（%d/%d）"),math.floor(inst._surface:value()/stride),Pile.capacity)
end
local function draw_mark(glow,item)
    local surface=item._surface:value()
    Ground.show(glow,surface%stride,math.floor(surface/stride),item._layers:value(),item._separated:value())
end
local function on_save(inst,data)
    data.separated=inst._separated:value()
end
local function on_preload(inst)
    inst.components.container._nw_loading=true
end
local function on_load(inst,data)
    inst.components.container._nw_loading=nil
    if data and data.separated~=nil then inst._separated:set(data.separated==true) end
    schedule(inst)
end

local function fn()
    local inst=CreateEntity()
    inst.entity:AddTransform();inst.entity:AddAnimState();inst.entity:AddNetwork()
    inst:AddTag("nw_spellpile");inst:AddTag("chest");inst:AddTag("fireimmune")
    inst._surface=net_uint(inst.GUID,"nw_pile.surface","nw_piledirty")
    inst._layers=net_byte(inst.GUID,"nw_pile.layers","nw_piledirty")
    inst._separated=net_bool(inst.GUID,"nw_pile.separated","nw_piledirty")
    inst.displaynamefn=display_name
    show(inst)
    Mark.attach(inst,draw_mark)
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        inst:ListenForEvent("nw_piledirty",show);inst:DoTaskInTime(0,show)
        return inst
    end
    inst:AddComponent("inspectable")
    inst:AddComponent("named")
    inst:AddComponent("container")
    inst.components.container:WidgetSetup("nw_spellpile")
    inst._separated:set(math.random()<C.separation_chance)
    inst.OnSave=on_save
    inst.OnPreLoad=on_preload
    inst.OnLoad=on_load
    inst:ListenForEvent("itemget",schedule)
    inst:ListenForEvent("itemlose",schedule)
    schedule(inst)
    return inst
end
return Prefab("nw_spellpile",fn,assets,{"nw_spellcard"})
