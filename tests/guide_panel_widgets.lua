-- Native UI shells shared by the cast-key and performance guide tests.
local tasks={}
local Widget={}
local function initialize(w)
    w.shown=true;w.enabled=true;w.events={};w.children={}
    w.position={x=0,y=0,z=0};w.scale={x=1,y=1,z=1}
    w.inst={IsValid=function() return not w.dead end,
        ListenForEvent=function(_,event,fn)
            local previous=w.events[event]
            w.events[event]=function() if previous then previous() end;fn() end
        end,
        DoPeriodicTask=function(_,_,fn)
            w.tick=fn;return {Cancel=function() w.cancelled=true end}
        end,
        DoTaskInTime=function(_,_,fn)
            local task={fn=fn,Cancel=function(self) self.cancelled=true end}
            tasks[#tasks+1]=task;return task
        end}
end
function Widget:AddChild(child)
    self.children[#self.children+1]=child;child.parent=self;return child
end
function Widget:SetPosition(x,y,z)
    self.position=type(x)=="table" and {x=x.x,y=x.y,z=x.z or 0} or {x=x,y=y or 0,z=z or 0}
end
function Widget:GetPosition() return self.position end
function Widget:SetScale(x,y,z) self.scale={x=x,y=y or x,z=z or x} end
-- Native Widget:GetScale includes ancestor scales; GetPosition stays local.
function Widget:GetScale() return self:GetWorldScale() end
function Widget:GetWorldScale()
    local p=self.parent and self.parent:GetWorldScale() or {x=1,y=1,z=1}
    return {x=p.x*self.scale.x,y=p.y*self.scale.y,z=p.z*self.scale.z}
end
function Widget:GetWorldPosition()
    if not self.parent then return self.position end
    local p,s=self.parent:GetWorldPosition(),self.parent:GetWorldScale()
    return {x=p.x+self.position.x*s.x,y=p.y+self.position.y*s.y,z=p.z+self.position.z*s.z}
end
function Widget:SetSize(width,height)
    if height==nil then self.size=width else self.width=width;self.height=height end
end
function Widget:GetSize() return self.width,self.height end
function Widget:SetClickable(value) self.clickable=value end
function Widget:SetTint(...) self.tint={...} end
function Widget:MoveToBack()
    for i,child in ipairs(self.parent.children) do
        if child==self then table.remove(self.parent.children,i);break end
    end
    table.insert(self.parent.children,1,self)
end
function Widget:Kill()
    self.dead=true
    if self.parent then
        for i,child in ipairs(self.parent.children) do
            if child==self then table.remove(self.parent.children,i);break end
        end
    end
end
local function widget()
    local w=setmetatable({},{__index=Widget});initialize(w)
    function w:SetString(value) self.value=value end
    function w:GetString() return self.value or "" end
    function w:SetRegionSize(width,height) self.region={width,height} end
    function w:GetRegionSize()
        if self.region then return unpack(self.region) end
        return #(self.value or "")*(self.size or 18)*.55,(self.size or 18)*1.1
    end
    function w:SetTextSize(size) self.size=size end
    function w:Show() self.shown=true end
    function w:Hide() self.shown=false end
    function w:SetHoverText(text,params)
        self.hovertext_root=self.hovertext_root or self:AddChild(widget())
        self.hovertext=self.hovertext or self.hovertext_root:AddChild(widget())
        self.hovertext:SetString(text)
        if params.region_w then self.hovertext:SetRegionSize(params.region_w,params.region_h) end
    end
    function w:SetTexture(atlas,texture) self.atlas=atlas;self.texture=texture end
    function w:Enable() self.enabled=true end
    function w:Disable() self.enabled=false end
    function w:SetOnClick(fn) self.click=fn end
    function w:SetOnChangedFn(fn) self.changed=fn end
    function w:SetOptions(options) self.options=options end
    function w:SetSelectedIndex(index) assert(self.options[index]);self.selected=index end
    function w:SetFocusChangeDir(dir,target) self.focus=self.focus or {};self.focus[dir]=target end
    for _,method in ipairs({"SetTextColour","SetWrapEnabled","SetFont","SetHAlign","EnableWordWrap","SetColour"}) do w[method]=function() end end
    return w
end
Widget._ctor=initialize
package.loaded["widgets/widget"]=setmetatable(Widget,{__call=function() return widget() end})
package.loaded["widgets/image"]=function(atlas,texture)
    local w=widget();w.atlas=atlas;w.texture=texture;return w
end
Class=function(base,ctor)
    local cls={};cls.__index=cls
    return setmetatable(cls,{__index=base,__call=function(_,...) local w=setmetatable({},cls);ctor(w,...);return w end})
end

package.loaded["widgets/text"]=function(_,size,value)
    local w=widget();w:SetSize(size);w:SetString(value);return w
end
local function button()
    local w=widget()
    w.image=w:AddChild(widget())
    w.text=w:AddChild(widget())
    function w:SetText(value) self.text:SetString(value) end
    function w:SetTextSize(size) self.text:SetSize(size) end
    function w:SetTextures(atlas,texture) self.image:SetTexture(atlas,texture) end
    function w:ForceImageSize(width,height) self.image:SetSize(width,height) end
    for _,name in ipairs({"SetImageNormalColour","SetImageFocusColour","SetImageDisabledColour",
            "SetTextFocusColour","SetTextDisabledColour"}) do w[name]=function() end end
    return w
end
package.loaded["widgets/imagebutton"]=button
local popup_layout={x=960,y=540,scale=1,root_scale=1}
package.loaded["screens/popupdialog"]=function(title,text,buttons)
    local w=widget();w:SetPosition(popup_layout.x,popup_layout.y);w:SetScale(popup_layout.scale)
    w.black=w:AddChild(button());w.black:SetSize(1920,1080)
    w.black.image:SetTint(0,0,0,0);w.black:SetClickable(true)
    w.proot=w:AddChild(widget());w.proot:SetScale(popup_layout.root_scale)
    -- Image metrics can be unavailable before layout or reflect the source
    -- texture; neither is the custom frame's local layout contract.
    w.bg=w.proot:AddChild(widget());w.bg:SetSize(popup_layout.width or 1024,popup_layout.height or 512)
    w.bg:SetScale(.70);w.bg:SetPosition(0,10)
    w.original_bg=w.bg
    w.text=w.proot:AddChild(widget());w.text:SetString(text);w.text:SetTextSize(28)
    w.text:SetPosition(5,-15);w.text:SetRegionSize(500,160)
    w.title=w.proot:AddChild(widget());w.title:SetString(title);w.title:SetTextSize(50);w.title:SetPosition(5,88)
    w.menu=w.proot:AddChild(widget());w.menu:SetPosition(0,-100)
    w.buttons=buttons;w.menu.items={}
    for i,entry in ipairs(buttons) do
        local item=w.menu:AddChild(button())
        item:SetText(entry.text);item:SetOnClick(entry.cb)
        w.menu.items[i]=item
    end
    return w
end
local function tick()
    local queued=tasks;tasks={}
    for _,task in ipairs(queued) do if not task.cancelled then task.fn() end end
end
return {widget=widget,button=button,tick=tick,set_layout=function(layout) popup_layout=layout end}
