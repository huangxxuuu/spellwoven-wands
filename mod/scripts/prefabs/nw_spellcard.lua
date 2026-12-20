local C=require("nw/constants/prefabs").spellcard
local Cards=require("nw/cards")
local Identity=require("nw/card_identity")
local T=require("nw/locale").t
local Ground=require("nw/ground_card")
local assets=Ground.assets()
assets[#assets+1]=Asset("ATLAS","images/inventoryimages/nw_icons.xml")
assets[#assets+1]=Asset("IMAGE","images/inventoryimages/nw_icons.tex")
local function refresh(inst)
    local code=inst._spell:value()
    Ground.show(inst,code,1)
    if inst._nw_outline then Ground.show(inst._nw_outline,code,1) end
end

-- These callbacks read their own instance at call time. Inventory stacks,
-- container mirrors and loose cards can share them without sharing state.
local function display_name(self)
    if self:HasTag("nw_unknown_card") then return T("未识别的法术卡") end
    return Cards.names[Cards.bycode[self._spell:value()]]
end
local function can_stack(a,b)
    local code=a._spell:value()
    return code~=0 and code==b._spell:value()
end
local function draw_mark(glow,item)
    Ground.show(glow,item._spell:value(),1)
end
local function set_spell(self,id)
    assert(Cards.codes[id],"unsupported card")
    self:RemoveTag("nw_unknown_card")
    self.spell_id=id;self._spell:set(Cards.codes[id])
    self.components.named:SetName(Cards.names[id])
    self.components.inventoryitem:ChangeImageName("nw_spell_"..id)
    self.components.inspectable.description=Cards.names[id]
    refresh(self)
    local journal=require("nw/spelljournal")
    journal.observe(journal.owner(self),self)
end
-- Only loading and splitting can encounter a retired or future record.
-- Code zero keeps it out of casting and stack merges without losing its ID.
local function restore_spell(self,raw)
    local id=Cards.migrate_id(raw)
    if Cards.codes[id] then return self:SetSpell(id) end
    self.spell_id=raw
    self:AddTag("nw_unknown_card")
    self._spell:set(0)
    self.components.named:SetName(T("未识别的法术卡"))
    self.components.inspectable.description=T("卡牌数据已保留，暂时无法使用或分解。")
    refresh(self)
end
local function split_stack(one,stack)
    one.source=stack.source
    restore_spell(one,stack.spell_id)
end
local function get_card_uid(self)
    return self.card_uid
end
local function ensure_card_uid(self)
    if not Identity.valid(self.card_uid) then self.card_uid=require("nw/wand_factory").uid() end
    Identity.observe(self.card_uid)
    return self.card_uid
end
local function on_prebuilt(self, builder, materials, recipe)
    self.source = recipe.name
    local row = require("nw/acquisition").by_name[recipe.name]
    self:SetSpell(row and row.card or "spark")
end
local function on_save(self,data)
    data.spell_id, data.card_uid, data.source = self.spell_id, self:EnsureCardUID(), self.source
end
local function on_load(self,data)
    self.card_uid, self.source = data and data.card_uid, data and data.source or "legacy"
    self:EnsureCardUID()
    restore_spell(self,data and data.spell_id)
end

local function fn()
    local inst=CreateEntity()
    inst.entity:AddTransform();inst.entity:AddAnimState();inst.entity:AddNetwork()
    MakeInventoryPhysics(inst)
    MakeInventoryFloatable(inst,"small")
    inst:AddTag("nw_spellcard")
    inst._spell=net_ushortint(inst.GUID,"nw_card.spell","nw_carddirty")
    inst.displaynamefn=display_name
    inst.stackable_CanStackWithFn=can_stack
    require("nw/recycle_mark").attach(inst,draw_mark)
    inst.entity:SetPristine()
    if not TheWorld.ismastersim then
        inst:ListenForEvent("nw_carddirty",refresh);inst:DoTaskInTime(0,refresh)
        return inst
    end
    inst:AddComponent("stackable")
    inst.components.stackable.maxsize=C.stack_size
    inst.components.stackable:SetOnDeStack(split_stack)
    inst:AddComponent("inventoryitem")
    inst.components.inventoryitem.atlasname="images/inventoryimages/nw_icons.xml"
    inst:AddComponent("inspectable");inst:AddComponent("named")
    inst.SetSpell=set_spell
    inst.GetCardUID=get_card_uid
    inst.EnsureCardUID=ensure_card_uid
    inst.onPreBuilt=on_prebuilt
    inst.OnSave=on_save
    inst.OnLoad=on_load
    inst:EnsureCardUID()
    inst:SetSpell("spark")
    return inst
end
return Prefab("nw_spellcard",fn,assets)
