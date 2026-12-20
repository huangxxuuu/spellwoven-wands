local C=require("nw/constants/ui_misc").naming
local T=require("nw/locale").t
local adapt=require("nw/method_adapter")
local M={}
local function quarantined(inst)
    local wand=inst.components.nw_wand
    return wand and wand.invalid_save
end
function M.describe(inst)
    if quarantined(inst) then return require("nw/cast_status").tip("INVALID_SAVE") end
    local named=inst.components.named
    return named and named.name or inst:GetBasicDisplayName(),TEXT_FILTER_CTX_CHAT,named and named.name_author_netid
end
local function owns(doer,item)
    return doer and item and item:IsValid() and item.components.inventoryitem
        and item.components.inventoryitem:GetGrandOwner()==doer
end
function M.begin(act)
    local wand,pencil,doer=act.target,act.invobject,act.doer
    if not wand or not wand:IsValid() or not wand:HasTag("nw_wand") or quarantined(wand)
        or not pencil or pencil.prefab~="featherpencil" or not owns(doer,pencil)
        or not doer.components.health or doer.components.health:IsDead() or doer:HasTag("playerghost") then return false end
    local w=wand.components.writeable
    if not w or w:IsBeingWritten() then return false,"INUSE" end
    if wand.components.inventoryitem:IsHeld() and not owns(doer,wand) then return false end
    if not owns(doer,wand) and not (doer:IsNear(wand,C.distance) and CanEntitySeeTarget(doer,wand)) then return false end
    wand._nw_name_pencil=pencil
    local named=wand.components.named
    local name=named.name or wand:GetBasicDisplayName()
    if not named.name_author_netid and not wand:HasTag("nw_customname") then name=require("nw/locale").for_player(doer,name) end
    wand._nw_name_original=name
    w:SetText(name)
    w:BeginWriting(doer)
    return true
end
local begin_writing=adapt(function(begin)
    return function(self,doer)
        if owns(doer,self._nw_wand._nw_name_pencil) then return begin(self,doer) end
    end
end)
local update_writing=adapt(function(update)
    return function(self,dt)
        if self.writer and owns(self.writer,self._nw_wand)
            and not (self.writer.components.rider and self.writer.components.rider:IsRiding()) then return end
        return update(self,dt)
    end
end)
local function written(self,text,doer)
    local pencil=self._nw_name_pencil
    local name=type(text)=="string" and text:gsub("[\r\n\t]"," "):match("^%s*(.-)%s*$") or nil
    if not quarantined(self) and name and name~="" and name~=self.components.named.name and name~=self._nw_name_original and owns(doer,pencil)
        and doer.components.health and not doer.components.health:IsDead() and not doer:HasTag("playerghost")
        and (owns(doer,self) or not self.components.inventoryitem:IsHeld() and doer:IsNear(self,C.distance) and CanEntitySeeTarget(doer,self)) then
        self.components.named:SetName(name,doer.userid)
        self:AddTag("nw_customname")
        require("nw/spelljournal").renamed(self,doer)
        local one=pencil.components.stackable and pencil.components.stackable:Get() or pencil
        one:Remove()
    end
    self.components.writeable:SetText(self.components.named.name or self:GetBasicDisplayName())
end
local function ended(self)
    self._nw_name_pencil=nil
    self._nw_name_original=nil
end
function M.setup(inst)
    inst:AddComponent("writeable")
    local w=inst.components.writeable
    w._nw_wand=inst
    w:SetDefaultWriteable(false)
    w:SetAutomaticDescriptionEnabled(false)
    w.BeginWriting=begin_writing(w.BeginWriting)
    w:SetOnWrittenFn(written)
    w:SetOnWritingEndedFn(ended)
    w.OnUpdate=update_writing(w.OnUpdate)
    inst.components.inspectable.getspecialdescription=M.describe
end

local function style_editor(screen)
    if not screen.writeable or screen.writeable.prefab~="nw_wand" then return end
    local Skin=require("nw/ui_skin")
    local Text=require("widgets/text")
    -- The native writeable screen owns editing, cancellation and the close
    -- delay. Parent all decoration to its existing hide-on-close background.
    screen.bgimage:SetSize(630,308)
    local frame=Skin.panel(screen.bgimage,"modal",664,344,0,0,42)
    Skin.icon(frame,"header",630,62,0,125)
    Skin.icon(frame,"banner",52,78,-268,127)
    local title=frame:AddChild(Text(UIFONT,29,screen.config.prompt))
    title:SetPosition(20,125)
    title:SetColour(unpack(Skin.gold))
    title:SetClickable(false)
    Skin.panel(frame,"inset",584,144,0,7,28)
    local edit=screen.edit_text
    edit:SetFont(UIFONT);edit:SetSize(32);edit:SetColour(unpack(Skin.cream))
    edit:SetPosition(0,7);edit:SetRegionSize(542,106)
    local menu=screen.menu
    menu:SetTextSize(30)
    if menu.items[1].prompt then
        -- Controller prompts include the player's actual mapped control.
        local w=menu:AutoSpaceByText(44)
        menu:SetPosition(-w/2,C.menu_offset[2])
        for _,button in ipairs(menu.items) do
            button.prompt:SetColour(unpack(Skin.gold))
        end
    else
        menu:SetPosition(0,C.menu_offset[2])
        for i,button in ipairs(menu.items) do
            button:SetFont(UIFONT);button:SetPosition((i-1.5)*212,0)
            button.text:SetPosition(0,0)
            Skin.button(button,i==1 and "wood" or "gold",196,58)
        end
    end
end

function M.install(env)
    local layouts=require("writeables")
    layouts.AddLayout("nw_wand",{
        prompt=T("为法杖命名（最多 32 字）"),
        bgatlas=require("nw/constants/arcane_ui").atlas,bgimage="modal_2_2.tex",
        menuoffset=Vector3(unpack(C.menu_offset)),maxcharacters=C.max_characters,
        defaulttext=function(inst) return inst:GetBasicDisplayName() end,
        cancelbtn={text=T("取消"),control=CONTROL_CANCEL},acceptbtn={text=T("改名"),control=CONTROL_ACCEPT},
    })
    if not TheNet:IsDedicated() then
        env.AddClassPostConstruct("widgets/writeablewidget",style_editor)
    end
    local action=Action({priority=C.action_priority,rmb=true,distance=C.distance})
    action.id="NW_RENAME";action.str=T("改名");action.fn=M.begin
    env.AddAction(action)
    env.AddComponentAction("USEITEM","drawingtool",function(inst,doer,target,actions,right)
        if right and inst.prefab=="featherpencil" and target:HasTag("nw_wand")
            and not (target._nw_castreason and target._nw_castreason:value()=="INVALID_SAVE") then
            table.insert(actions,action)
        end
    end)
    env.AddStategraphActionHandler("wilson",ActionHandler(action,"doshortaction"))
    env.AddStategraphActionHandler("wilson_client",ActionHandler(action,"doshortaction"))
end
return M
