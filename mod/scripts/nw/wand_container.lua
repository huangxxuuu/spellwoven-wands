local C=require("nw/constants/ui").wand_container
local adapt=require("nw/method_adapter")
local M={}
local Layout=require("nw/hud_layout")
local Updates=require("nw/wand_updates")
local Slots=require("nw/wand_slots")

function M.owner(inst)
    local wand=inst.components.nw_wand
    if not wand or not wand.data then return end
    local item=inst.components.inventoryitem
    local p=item and item.owner
    return p and (not p.IsValid or p:IsValid()) and p.components.inventory
        and p.components.inventory:GetEquippedItem(EQUIPSLOTS.HANDS)==inst
        and p.components.health and not p.components.health:IsDead()
        and require("nw/editing").near(p) and p or nil
end

function M.install(env)
    local containers=require("containers")
    local positions={}
    for i=1,C.slots do
        positions[i]=Vector3((i-C.centre)*Layout.slot_step,0,0)
    end
    containers.params.nw_wand={type="nw_wand",acceptsstacks=false,
        widget={slotpos=positions,slotbg=require("nw/container_skin").slots(positions),
            pos=Vector3(0,0,0),slotscale=C.slot_pixels/C.texture_pixels,
            bgatlas=require("nw/constants/arcane_ui").atlas,bgimage="slot.tex"},
        itemtestfn=function(container,item,slot)
            if not item:HasTag("nw_spellcard") or not item._spell
                or not require("nw/cards").playable[require("nw/cards").bycode[item._spell:value()]] then return false end
            local capacity=container.inst._nw_capacity:value()
            if slot then return type(slot)=="number" and slot>=1 and slot<=capacity and slot==math.floor(slot) end
            for i=1,capacity do if not container:GetItemInSlot(i) then return true end end
            return false
        end}
    containers.MAXITEMSLOTS=math.max(containers.MAXITEMSLOTS,12)
    if not TheNet:IsDedicated() then
        env.AddClassPostConstruct("widgets/containerwidget",M.widget)
    end
end

function M.layout(widget,count)
    for i,slot in ipairs(widget.inv) do
        if i<=count then
            slot:SetPosition((i-(count+1)/2)*Layout.slot_step,0)
            slot:Show()
        else slot:Hide() end
    end
    widget._nw_slot_count,widget._nw_slot_widgets=count,widget.inv
end

local widget_open=adapt(function(open)
    return function(self,inst,doer)
        open(self,inst,doer)
        if not inst:HasTag("nw_wand") then return end
        local panel=doer.HUD and doer.HUD.controls.nw_wandpanel
        if panel then
            panel:AddChild(self)
            self:SetScale(1)
            self:SetPosition(0,0)
            self.bgimage:Hide();self.bganim:Hide()
            M.layout(self,inst._nw_capacity:value())
            panel.native_container=self
            panel.row:Hide()
        end
    end
end)

function M.widget(widget)
    widget.Open=widget_open(widget.Open)
end

M.sync=Slots.sync
M.changed=Slots.changed

local function monitor(inst)
    local c=inst.components.container
    if c._nw_edit_task then return end
    c._nw_edit_task=Updates.schedule(inst,C.refresh_interval,function()
        local owner=M.owner(inst)
        for p in pairs(c.openlist) do if p~=owner then c:Close(p) end end
        if owner and M.sync(inst) and not c:IsOpenedBy(owner) then c:Open(owner) end
    end)
end

local function close_editor(inst)
    local c=inst.components.container
    if c._nw_edit_task then c._nw_edit_task:Cancel();c._nw_edit_task=nil end
    c:Close()
end

local function no_save() return nil end
local function no_load() end

-- Native returns from the cursor may omit currentuser. Explicit transfer
-- methods always supply an opener, including inventory-to-wand moves.
local function authorized(c,actor)
    local owner=M.owner(c.inst)
    return owner and (not actor or actor==owner) and c:IsOpenedBy(owner)
        and Slots.current(c,c.inst.components.nw_wand.data)
end

local can_take=adapt(function(can)
    return function(self,item,slot)
        if self._nw_syncing or authorized(self,self.currentuser) then return can(self,item,slot) end
        return false
    end
end)
local give_item=adapt(function(give)
    return function(self,item,slot,...)
        if not self._nw_syncing and not authorized(self,self.currentuser) then return false end
        if slot and self:GetItemInSlot(slot) then slot=nil end
        return give(self,item,slot,...)
    end
end)
local remove_item=adapt(function(remove)
    return function(self,...)
        if self._nw_syncing or authorized(self,self.currentuser) then return remove(self,...) end
    end
end)
local open_editor=adapt(function(open)
    return function(self,doer)
        if doer and M.owner(self.inst)==doer and M.sync(self.inst) then return open(self,doer) end
    end
end)

local function complete(c,previous,ok,...)
    c._nw_transfer=nil
    c.currentuser=previous
    if c._nw_dirty then
        c._nw_dirty=nil
        Slots.changed(c.inst)
    end
    if not ok then error((...),0) end
    return ...
end

-- Some native methods call other transfer methods. A full destination may
-- emit itemlose followed by itemget for the same entity. Commit only once,
-- after the outer call, using the final slots rather than its return value.
local with_owner=adapt(function(method)
    return function(self,slot,...)
        if select("#",...)==0 then return end
        local opener=select(-1,...)
        if self._nw_syncing or not opener or not authorized(self,opener)
            or type(slot)~="number" or slot<1 or slot>self.inst._nw_capacity:value()
            or slot~=math.floor(slot) then return end
        if self._nw_transfer then
            if self._nw_transfer==opener then return method(self,slot,...) end
            return
        end
        self._nw_transfer=opener
        return complete(self,self.currentuser,pcall(method,self,slot,...))
    end
end)
local swap_one=adapt(function(method)
    local transfer=with_owner(method)
    return function(self,slot,opener)
        -- Native SwapOne sends the old card straight to inventory. It may
        -- drop it on the ground if neither the bag nor a matching stack fits.
        if not opener or not authorized(self,opener) then return end
        local old=self:GetItemInSlot(slot)
        if old and opener.components.inventory:CanAcceptCount(old,1)<1 then return end
        return transfer(self,slot,opener)
    end
end)
local transfers={
    "PutOneOfActiveItemInSlot","PutAllOfActiveItemInSlot",
    "TakeActiveItemFromHalfOfSlot","TakeActiveItemFromCountOfSlot","TakeActiveItemFromAllOfSlot",
    "AddOneOfActiveItemToSlot","AddAllOfActiveItemToSlot",
    "SwapActiveItemWithSlot",
    "MoveItemFromAllOfSlot","MoveItemFromHalfOfSlot","MoveItemFromCountOfSlot",
}

function M.setup(inst)
    inst:AddComponent("container")
    local c=inst.components.container
    c:WidgetSetup("nw_wand")
    c.canbeopened=false
    c.skipopensnd=true;c.skipclosesnd=true
    c.excludefromcrafting=true
    c.OnSave,c.OnLoad=no_save,no_load
    c.CanTakeItemInSlot=can_take(c.CanTakeItemInSlot)
    c.GiveItem=give_item(c.GiveItem)
    c.RemoveItem_Internal=remove_item(c.RemoveItem_Internal)
    c.Open=open_editor(c.Open)
    for _,name in ipairs(transfers) do c[name]=with_owner(c[name]) end
    c.SwapOneOfActiveItemWithSlot=swap_one(c.SwapOneOfActiveItemWithSlot)
    inst:ListenForEvent("itemget",M.changed)
    inst:ListenForEvent("itemlose",M.changed)
    inst:ListenForEvent("equipped",monitor)
    inst:ListenForEvent("unequipped",close_editor)
    inst:ListenForEvent("onremove",function()
        c._nw_syncing=true
        for i=1,c:GetNumSlots() do
            local item=c:GetItemInSlot(i)
            if item then item:Remove() end
        end
    end)
    -- Setup may also run on a wand which is already in the hands slot.
    local item=inst.components.inventoryitem
    local inv=item and item.owner and item.owner.components.inventory
    if inv and inv:GetEquippedItem(EQUIPSLOTS.HANDS)==inst then monitor(inst) end
end

return M
