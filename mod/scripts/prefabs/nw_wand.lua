local C=require("nw/constants/prefabs").wand
local Visual=require("nw/visual")
local Passives=require("nw/passives")
local assets = {
    Asset("ATLAS","images/inventoryimages/nw_icons.xml"),
    Asset("IMAGE","images/inventoryimages/nw_icons.tex"),
    Asset("ANIM", "anim/nw_parts.zip"),
    Asset("ANIM", "anim/nw_torch_layers.zip"),
    Asset("ANIM", "anim/swap_cane.zip"),
    Asset("ANIM", "anim/staffs.zip"),
    Asset("ANIM", "anim/swap_staffs.zip"),
    Asset("ANIM", "anim/ui_board_5x3.zip"),
}
do
    local atlas=Visual.atlas(0)
    table.insert(assets,Asset("ATLAS",atlas))
    table.insert(assets,Asset("IMAGE",(atlas:gsub("%.xml$",".tex"))))
end
local function equip(inst, owner)
    owner.AnimState:OverrideSymbol("swap_object", "nw_parts", "anchor")
    if inst._held_visual and inst._held_visual:IsValid() then inst._held_visual:Remove() end
    inst._held_visual = SpawnPrefab("nw_wand_visual")
    inst._held_visual.entity:SetParent(owner.entity)
    inst._held_visual:SetLook(inst._nw_look:value(),inst._nw_broken:value())
    owner.AnimState:Show("ARM_carry")
    owner.AnimState:Hide("ARM_normal")
    Passives.equip(inst,owner)
    -- Equip fires just before Inventory assigns the hands slot. Light the
    -- held wand now rather than waiting for the next passive update.
    if not owner:HasTag("playerghost") and not (owner.components.health and owner.components.health:IsDead()) then
        inst._held_visual:SetWandGlow(inst._nw_glow_active:value(),inst._nw_glow_radius)
    end
end
local function unequip(inst, owner)
    Passives.unequip(inst)
    if inst._held_visual and inst._held_visual:IsValid() then inst._held_visual:Remove() end
    inst._held_visual=nil
    owner.AnimState:Hide("ARM_carry")
    owner.AnimState:Show("ARM_normal")
end
local function refresh(inst)
    Visual.apply_dropped(inst,inst._nw_look:value())
end
local function landed(inst) inst:DoTaskInTime(0,refresh) end
local function float_start(inst) Visual.apply_dropped(inst,inst._nw_look:value(),true) end
local function float_stop(inst) Visual.apply_dropped(inst,inst._nw_look:value(),false) end
local function draw_mark(glow,item)
    Visual.apply_dropped(glow,item._nw_look:value(),item.components.floater and item.components.floater:IsFloating())
end
local function display_name(inst)
    if inst.name_author_netid or inst:HasTag("nw_customname") then return end
    return require("nw/locale").translate(inst.name)
end
local function remove(inst)
    Passives.unequip(inst)
    if inst._held_visual and inst._held_visual:IsValid() then inst._held_visual:Remove() end
    inst._held_visual=nil
end
local function damage(inst) return inst:HasTag("nw_broken") and 0 or TUNING.UNARMED_DAMAGE end
local function save(inst,data) data.nw_customname=inst:HasTag("nw_customname") or nil end
local function load_name(inst,data)
    if type(data)=="table" and data.nw_customname then inst:AddTag("nw_customname") end
    -- A saved entity can still have its name and inventory data even when
    -- its component record is missing. Do not turn it into a fresh starter.
    local wand=inst.components.nw_wand
    if not wand.data and not wand.invalid_save and (type(data)~="table" or data.nw_wand==nil) then
        wand:OnLoad(nil)
    end
end
local function prebuilt(inst,builder,materials,recipe)
    local row=require("nw/acquisition").by_name[recipe.name]
    inst.components.nw_wand:InitializeNew(row and row.tier or 0,recipe.name)
end
local function initialize(inst)
    local wand=inst.components.nw_wand
    if not wand.data and not wand.invalid_save then wand:InitializeNew(0,"starter") end
end
local function fn()
    local inst = CreateEntity()
    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddLight()
    inst.entity:AddNetwork()
    MakeInventoryPhysics(inst)
    inst:AddTag("nw_wand")
    inst:AddTag("rechargeable")
    inst:AddTag("_writeable")
    inst:AddTag("allow_action_on_impassable")
    inst:AddTag("nopunch");inst:AddTag("rangedweapon")
    inst._nw_broken = net_bool(inst.GUID,"nw_wand.broken","nw_lookdirty")
    inst._nw_ready = net_bool(inst.GUID, "nw_wand.ready", "nw_wanddirty")
    inst._nw_cancast = net_bool(inst.GUID, "nw_wand.cancast", "nw_wanddirty")
    inst._nw_castreason = net_string(inst.GUID,"nw_wand.castreason","nw_wanddirty")
    inst._nw_capacity = net_smallbyte(inst.GUID, "nw_wand.capacity", "nw_wanddirty")
    inst._nw_mana = net_ushortint(inst.GUID, "nw_wand.mana", "nw_wanddirty")
    inst._nw_look = net_ushortint(inst.GUID, "nw_wand.look", "nw_lookdirty")
    inst._nw_cards=net_string(inst.GUID,"nw_wand.cards","nw_wanddirty")
    inst._nw_stats=net_string(inst.GUID,"nw_wand.stats","nw_wanddirty")
    inst._nw_revision=net_uint(inst.GUID,"nw_wand.revision","nw_wanddirty")
    inst._nw_maxmana=net_ushortint(inst.GUID,"nw_wand.maxmana","nw_wanddirty")
    inst._nw_cooldown=net_ushortint(inst.GUID,"nw_wand.cooldown","nw_wanddirty")
    inst._nw_cooltotal=net_ushortint(inst.GUID,"nw_wand.cooltotal","nw_wanddirty")
    require("nw/wand_icon").install(inst)
    Visual.apply(inst, 0, "ground")
    MakeInventoryFloatable(inst, "med", C.float_offset)
    require("nw/recycle_mark").attach(inst,draw_mark)
    require("nw/wand_glow").bind(inst,false)
    inst.entity:SetPristine()
    inst.displaynamefn=display_name
    if not TheWorld.ismastersim then
        inst:ListenForEvent("nw_lookdirty",refresh)
        inst:ListenForEvent("landeddirty",landed)
        inst:DoTaskInTime(0,refresh)
        return inst
    end
    inst:ListenForEvent("floater_startfloating",float_start)
    inst:ListenForEvent("floater_stopfloating",float_stop)
    inst:ListenForEvent("onremove",remove)
    inst:AddComponent("inspectable")
    inst:AddComponent("named")
    inst:RemoveTag("_writeable")
    require("nw/wand_naming").setup(inst)
    inst:AddComponent("inventoryitem")
    inst.components.inventoryitem.atlasname=Visual.atlas(0)
    inst.components.inventoryitem:ChangeImageName(Visual.icon(0))
    require("nw/wand_recharge").setup(inst)
    inst:AddComponent("equippable")
    inst.components.equippable.equipslot=EQUIPSLOTS.HANDS
    inst.components.equippable:SetOnEquip(equip)
    inst.components.equippable:SetOnUnequip(unequip)
    inst:AddComponent("nw_wand")
    require("nw/wand_updates").bind(inst)
    require("nw/wand_container").setup(inst)
    inst:AddComponent("weapon")
    inst.components.weapon:SetDamage(damage)
    inst.components.weapon:SetOnAttack(require("nw/wand_damage").hit)
    inst.OnSave=save
    inst.OnLoad=load_name
    inst.onPreBuilt=prebuilt
    inst:DoTaskInTime(0,initialize)
    return inst
end
return Prefab("nw_wand", fn, assets, {"nw_wand_visual","nw_projectile","nw_passive_ghost"})
