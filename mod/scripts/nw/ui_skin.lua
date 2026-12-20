local C=require("nw/constants/arcane_ui")
local Image=require("widgets/image")
local Frame=require("widgets/nw_wandframe")
local Skin={atlas=C.atlas,guide_atlas=C.guide_atlas,cream=C.cream,gold=C.gold,muted=C.muted}

function Skin.dialog(screen,width,height,edge)
    screen.black.scale_on_focus=false
    screen.black.move_on_click=false
    screen.black.image:SetTint(.055,.035,.025,.58)
    screen.bg:Kill()
    screen.bg=Skin.panel(screen.proot,"modal",width,height,0,0,edge)
    screen.bg:MoveToBack()
    return screen.bg
end

function Skin.icon(parent,name,width,height,x,y,atlas)
    local image=parent:AddChild(Image(atlas or C.atlas,name..".tex"))
    image:SetSize(width,height)
    image:SetPosition(x or 0,y or 0)
    image:SetClickable(false)
    return image
end

function Skin.panel(parent,style,width,height,x,y,edge)
    local panel=parent:AddChild(Frame(style,edge))
    panel:SetSize(width,height)
    panel:SetPosition(x or 0,y or 0)
    return panel
end

function Skin.row(parent,index,width,height,x,y)
    local image=parent:AddChild(Image("images/global.xml","square.tex"))
    image:SetSize(width,height-1)
    image:SetPosition(x,y)
    image:SetClickable(false)
    if index%2==1 then image:SetTint(.12,.095,.078,1) else image:SetTint(.09,.071,.061,1) end
    return image
end

-- Let the game own the hover root and the input handlers. Its text uses
-- a 1.1 scale, so size this independent backing in the same local units.
function Skin.tooltip(widget,text,params)
    params=params or {}
    params.bg=false
    params.font=params.font or UIFONT
    params.colour=params.colour or C.cream
    widget:SetHoverText(text,params)
    local root=widget.hovertext_root
    local w,h=widget.hovertext:GetRegionSize()
    w,h=w*1.1+28,h*1.1+20
    if not root.nw_plate then
        root.nw_plate=Skin.panel(root,"trim",w,h,0,0,14)
        root.nw_plate:MoveToBack()
    else
        root.nw_plate:SetSize(w,h)
    end
    root.nw_width,root.nw_height=w,h
end

-- Keep ImageButton's own focus, click and controller handlers. ForceImageSize
-- also reapplies the intended size after the native state changes textures.
function Skin.button(button,style,width,height,atlas)
    local texture=style..".tex"
    button.scale_on_focus=false
    button:SetTextures(atlas or C.atlas,texture,texture,texture,nil,texture)
    button:ForceImageSize(width,height)
    button:SetImageNormalColour(1,1,1,1)
    button:SetImageFocusColour(1.32,1.24,1.12,1)
    button:SetImageDisabledColour(.63,.61,.58,1)
    button:SetTextColour(style=="tab_on" and C.gold or style=="tab_off" and C.muted or C.cream)
    button:SetTextFocusColour(C.focus)
    button:SetTextDisabledColour(C.disabled)
    return button
end

-- Lean Spinner toggles its own background on focus. Leave that behaviour
-- intact and put the dark resting plate underneath it.
function Skin.spinner(spinner)
    local plate=Skin.icon(spinner,"badge",spinner.width,spinner.height)
    plate:MoveToBack()
    spinner.background:SetTexture(C.atlas,"wood.tex")
    spinner:UpdateBG()
    local size=32
    spinner.arrow_scale=spinner.height/size
    for direction,button in pairs({left=spinner.leftimage,right=spinner.rightimage}) do
        Skin.button(button,direction,size,size)
        button:SetScale(spinner.arrow_scale,spinner.arrow_scale,1)
        button.move_on_click=false
    end
    spinner:Layout()
    return spinner
end

return Skin
