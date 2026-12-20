local C=require("nw/constants/ui").nw_wandpanel
local Widget=require("widgets/widget")
local Skin=require("nw/ui_skin")
local Row=require("widgets/nw_slotrow")
local Editing=require("nw/editing")
local Layout=require("nw/hud_layout")
local Position=require("nw/hud_position")

local Panel=Class(Widget,function(self,bar)
    Widget._ctor(self,"nw_wandpanel")
    self.bar=bar
    self.frame=self:AddChild(require("widgets/nw_wandframe")())
    self.frame:SetPosition(unpack(C.frame_position))
    self.row=self:AddChild(Row(Layout.slot,function() end,Layout.slot_step))
    self.status=self:AddChild(require("widgets/nw_wandstatus")())
    local T=require("nw/locale").t
    self.manual=self:AddChild(require("widgets/imagebutton")())
    Skin.button(self.manual,"guide",C.manual_width,C.manual_height,Skin.guide_atlas)
    self.manual:SetFont(UIFONT);self.manual:SetTextSize(unpack(C.manual_text_size));self.manual:SetText(T("向导"))
    self.manual.text:SetPosition(C.manual_label_x,0)
    local label_width=self.manual.text:GetRegionSize()
    if label_width>C.manual_label_width then
        local scale=C.manual_label_width/label_width
        self.manual.text:SetScale(scale,scale,1)
    end
    Skin.icon(self.manual,"book",unpack(C.manual_book))
    Skin.tooltip(self.manual,T("入门向导与个人设置"),{font_size=18,offset_y=42})
    self.manual:SetOnClick(function() require("nw/quickguide").open() end)
    self.count=2
    self:Hide()
    self.inst:DoPeriodicTask(C.refresh_period,function() self:Refresh() end)
    Position.load(function(value)
        if self.inst:IsValid() and not self.position_touched then self.saved_position=value end
    end)
end)

function Panel:Refresh()
    local p=ThePlayer
    local inv=p and p.replica.inventory
    local w=inv and inv:GetEquippedItem(EQUIPSLOTS.HANDS)
    if self.wand~=w then self:StopWindowDrag();self.wand=w end
    if not w or not w:HasTag("nw_wand") or not w._nw_ready:value() then
        self:StopWindowDrag()
        if self.shown then self:Hide() end
        return
    end
    if not self.shown then self:Show() end
    self.row:SetCards(w._nw_cards:value())
    local native=self.native_container
    if native and native.isopen and native.container==w then
        if native._nw_slot_count~=#self.row.spells or native._nw_slot_widgets~=native.inv then
            require("nw/wand_container").layout(native,#self.row.spells)
        end
        if self.row.shown then self.row:Hide() end
    elseif not self.row.shown then self.row:Show() end
    local count,maximum=#self.row.spells,w._nw_maxmana:value()
    if self.count~=count or self.max_mana~=maximum or not self.frame_width then
        self.count,self.max_mana=count,maximum
        self.mana_width=Layout.mana_width_for(maximum)
        self.frame_width=Layout.frame_width(count,self.mana_width)
        self.frame:SetSize(self.frame_width,C.frame_height)
        local mana_x,manual_x=Layout.status_positions(self.frame_width,self.mana_width)
        self.status:Place(mana_x,self.mana_width)
        self.manual:SetPosition(manual_x,Layout.status_y)
    end
    self:PlaceWindow()
    self.row:PlaceHover()
    if not self.checked or GetTime()-self.checked>=C.near_check_period then
        self.near=Editing.near(p);self.checked=GetTime()
    end
    self.status:Refresh(w,self.near)
end

function Panel:PlaceWindow()
    local sw,sh=TheSim:GetScreenSize()
    local width,bottom,top=Layout.bounds(self.count,self.mana_width)
    local parent_scale=self.parent:GetScale()
    local fit=math.min(1,(sw-C.screen_margin)/(width*parent_scale.x),(sh-C.screen_margin)/((top-bottom)*parent_scale.y))
    if self.fit~=fit then self.fit=fit;self:SetScale(fit) end
    local sx,sy
    if self.GetLooseScale then
        sx,sy=self:GetLooseScale()
        sx,sy=sx*parent_scale.x,sy*parent_scale.y
    else
        local scale=self:GetScale()
        sx,sy=scale.x,scale.y
    end
    local localpos=self:GetPosition()
    if not self.saved_position then
        local row_y=self.bar.toprow and self.bar.toprow:GetPosition().y or 0
        local default_y=row_y+C.default_y_offset
        if localpos.x~=0 or localpos.y~=default_y then
            self:SetPosition(0,default_y)
            localpos=self:GetPosition()
        end
    end
    local at=self:GetWorldPosition()
    local x,y=at.x,at.y
    if self.saved_position then x,y=self.saved_position.x*sw,self.saved_position.y*sh end
    x,y=Position.clamp(x,y,width*sx,bottom*sy,top*sy,sw,sh)
    if at.x~=x or at.y~=y then
        self:SetPosition(localpos.x+(x-at.x)/parent_scale.x,localpos.y+(y-at.y)/parent_scale.y)
    end
end
function Panel:BeginWindowDrag(x,y)
    if self.window_drag then return true end
    if self.manual and self.manual.focus then return false end
    local p=ThePlayer
    if not self.shown or not self.focus or not p or not p.HUD or TheFrontEnd:GetActiveScreen()~=p.HUD then return false end
    local pos,scale=self:GetWorldPosition(),self:GetScale()
    local lx,ly=(x-pos.x)/scale.x,(y-pos.y)/scale.y
    local width,bottom,top=Layout.bounds(self.count,self.mana_width)
    if math.abs(lx)>width/2 or ly<bottom or ly>top or Layout.slot_at(lx,ly,self.count) then return false end
    self.window_drag={x=x,y=y,dx=pos.x-x,dy=pos.y-y,time=GetTime(),owner=p}
    p._nw_hud_dragging=self
    return true
end
function Panel:StopWindowDrag()
    local drag=self.window_drag
    if not drag then return end
    self.window_drag=nil
    if drag.owner._nw_hud_dragging==self then drag.owner._nw_hud_dragging=nil end
    if drag.moved then
        local p=self:GetWorldPosition();local sw,sh=TheSim:GetScreenSize()
        self.saved_position={version=1,x=p.x/sw,y=p.y/sh}
        Position.save(self.saved_position)
    end
end
function Panel:OnMouseButton(button,down,x,y)
    if button==MOUSEBUTTON_RIGHT then
        if not down and self.window_drag then self:StopWindowDrag();return true end
        if down and self:BeginWindowDrag(x,y) then return true end
    end
    return Widget.OnMouseButton(self,button,down,x,y)
end
function Panel:OnControl(control,down)
    if control==CONTROL_SECONDARY then
        if self.window_drag then if not down then self:StopWindowDrag() end;return true end
        if self.focus and down and TheInput:IsMouseDown(MOUSEBUTTON_RIGHT) then
            local p=TheInput:GetScreenPosition()
            if self:BeginWindowDrag(p.x,p.y) then return true end
        end
    end
    return Widget.OnControl(self,control,down)
end
function Panel:OnUpdate(dt)
    local drag=self.window_drag
    if drag then
        if not TheInput:IsMouseDown(MOUSEBUTTON_RIGHT) or not self.shown
            or TheFrontEnd:GetActiveScreen()~=drag.owner.HUD then self:StopWindowDrag()
        else
            local p=TheInput:GetScreenPosition()
            if GetTime()-drag.time>=C.drag_delay and (drag.moved or (p.x-drag.x)^2+(p.y-drag.y)^2>=C.drag_distance_squared) then
                local sw,sh=TheSim:GetScreenSize()
                drag.moved=true;self.position_touched=true
                self.saved_position={version=1,x=(p.x+drag.dx)/sw,y=(p.y+drag.dy)/sh}
            end
        end
    end
    if self.shown then
        self:PlaceWindow()
        self.status:OnUpdate(dt)
        self.row:PlaceHover()
    end
end
function Panel:OnShow(was_hidden)
    if was_hidden then self:StartUpdating() end
end
function Panel:OnHide(was_visible)
    if was_visible then self:StopUpdating() end
    self:StopWindowDrag()
    self.row:PlaceHover()
end
function Panel:Kill()
    self:StopWindowDrag()
    Widget.Kill(self)
end

return Panel
