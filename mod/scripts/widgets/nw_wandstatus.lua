local C=require("nw/constants/ui").nw_wandstatus
local Locale=require("nw/locale")
local T=Locale.t
local Widget=require("widgets/widget")
local Image=require("widgets/image")
local Skin=require("nw/ui_skin")
local Layout=require("nw/hud_layout")
local Hint=require("nw/inventory_hint")
local ATLAS="images/nw_hud.xml"
local function tip(widget,text)
    if widget._nw_tip==text then return end
    widget._nw_tip=text
    Skin.tooltip(widget,text,{font_size=C.tooltip_font_size})
end
local Status=Class(Widget,function(self)
    Widget._ctor(self,"nw_wandstatus")
    self.edit=self:AddChild(Image(ATLAS,"readonly.tex"))
    self.edit:SetSize(unpack(C.edit_size))
    self.mana_width=Layout.mana_width
    self.mana=Skin.icon(self,"mana_trough",self.mana_width,Layout.mana_height,0,Layout.status_y)
    self.mana:SetClickable(true)
    self.fill=Skin.icon(self.mana,"mana_fill",1,C.fill_height,0,0)
    self.fill:Hide()
    self.cast=self:AddChild(Image(ATLAS,"ring_60.tex"))
    self.cast:SetSize(unpack(C.cast_size))
    self.spark=self.cast:AddChild(Image(ATLAS,"cast.tex"))
    self.spark:SetSize(unpack(C.spark_size));self.spark:SetClickable(false)
    self.tip_widgets={self.edit,self.mana,self.cast}
end)
function Status:Place(mana_x,mana_width)
    if self.mana_width~=mana_width then
        self.mana_width=mana_width
        self.mana:SetSize(mana_width,Layout.mana_height)
        self.fill_width=nil
    end
    local offset=self.mana_width/2+C.side_gap
    self.mana:SetPosition(mana_x,Layout.status_y)
    self.edit:SetPosition(mana_x-offset-C.edit_size[1]/2,Layout.status_y)
    self.cast:SetPosition(mana_x+offset+C.cast_size[1]/2,Layout.status_y)
end
local function update_fill(self)
    -- Both the brass edges and the 128 px opening scale with the 140 px trough.
    local inner=self.mana_width*C.fill_ratio
    local width=inner*self.shown_mana
    if self.fill_width==width then return end
    self.fill_width=width
    if width<C.minimum_fill_width then
        self.fill:Hide()
    else
        self.fill:Show();self.fill:SetSize(width,C.fill_height)
        self.fill:SetPosition((width-inner)/2,0)
    end
end
function Status:Refresh(wand,near)
    local mana,maximum=wand._nw_mana:value(),wand._nw_maxmana:value()
    local cooling,total=wand._nw_cooldown:value(),wand._nw_cooltotal:value()
    local fraction,_,state=Layout.state(mana,maximum,cooling,total,wand._nw_cancast:value())
    if self.wand~=wand or self.tip_max~=maximum then
        self.shown_mana=fraction
        update_fill(self)
    end
    if self.wand~=wand or cooling~=self.cooling or total~=self.total then
        self.cool_at=GetTime();self.cooling=cooling;self.total=total
    end
    self.wand=wand;self.target_mana=fraction;self.state=state
    local translated=self.tip_language~=Locale.language
    self.tip_language=Locale.language
    if self.near~=near or translated then
        tip(self.edit,(near and T("可编辑：点击或拖动法术卡") or T("只读：靠近奥术台可编辑"))..T("\n按住右键拖动窗口"))
    end
    if self.near~=near then
        self.near=near;self.edit:SetTexture(ATLAS,near and "edit.tex" or "readonly.tex")
        self.edit:SetSize(unpack(C.edit_size))
    end
    if self.tip_mana~=mana or self.tip_max~=maximum or translated then
        self.tip_mana,self.tip_max=mana,maximum
        tip(self.mana,string.format(T("法力 %d / %d\n按住右键拖动窗口"),mana,maximum))
    end
    local broken=wand._nw_broken and wand._nw_broken:value()
    local reason=state=="blocked" and wand._nw_castreason and wand._nw_castreason:value()
    if self.tip_state~=state or self.tip_broken~=broken or self.tip_cooling~=cooling or self.tip_reason~=reason or translated then
        self.tip_state,self.tip_broken,self.tip_cooling,self.tip_reason=state,broken,cooling,reason
        tip(self.cast,broken and T("法杖破损：用 5 份奥术粉尘修复") or state=="cooling" and string.format(T("冷却剩余 %.1f 秒"),cooling/100)
            or state=="ready" and T("可以施法") or require("nw/cast_status").tip(reason))
    end
end
function Status:OnUpdate(dt)
    if not self.wand then return end
    local target=self.target_mana
    self.shown_mana=self.shown_mana+(target-self.shown_mana)*math.min(1,dt*C.mana_smoothing)
    if math.abs(self.shown_mana-target)<C.mana_snap_threshold then self.shown_mana=target end
    update_fill(self)
    local step=60
    if self.state=="cooling" then
        local remaining=math.max(0,self.cooling-(GetTime()-self.cool_at)*100)
        local _,progress=Layout.state(0,1,remaining,self.total,false)
        step=math.min(59,math.floor(progress*60))
    end
    if self.step~=step then
        self.step=step;self.cast:SetTexture(ATLAS,string.format("ring_%02d.tex",step));self.cast:SetSize(unpack(C.cast_size))
    end
    if self.draw_state~=self.state then
        self.draw_state=self.state
        local tint=self.state=="blocked" and C.blocked_tint or 1
        self.cast:SetTint(tint,tint,tint,1)
        local glow=self.state=="ready" and 1 or C.inactive_glow
        self.spark:SetTint(glow,glow,glow,1)
    end
    for _,widget in ipairs(self.tip_widgets) do
        if widget.focus and widget.hovertext_root and widget.hovertext_root.shown then
            local root=widget.hovertext_root
            local scale=root:GetScale();local p=widget:GetWorldPosition()
            local sw,sh=TheSim:GetScreenSize()
            local x,y=Hint.position(p.x,p.y,root.nw_width*scale.x,root.nw_height*scale.y,sw,sh,C.tooltip_gap*widget:GetScale().y,scale.y)
            root:SetPosition(x,y,0)
        end
    end
end
return Status
