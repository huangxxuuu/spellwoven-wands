local C=require("nw/constants/ui").guide
local G=C.intro
local M={}
local function fit_text(text,limit)
    text:SetScale(1)
    local width=text:GetRegionSize()
    if width>limit then text:SetScale(limit/width) end
    return math.min(width,limit)
end

function M.open()
    local T=require("nw/locale").t
    local Popup=require("screens/popupdialog")
    local Widget=require("widgets/widget")
    local Button=require("widgets/imagebutton")
    local Skin=require("nw/ui_skin")
    local Spinner=require("widgets/spinner")
    local Text=require("widgets/text")
    local Direction=require("nw/cast_direction")
    local Trail=require("nw/trail_budget")
    local Feedback=require("nw/limit_feedback")
    local Settings=require("nw/performance_settings")
    local L=Settings.text
    local screen=Popup(T("织法之杖"),"",{
        {text=T("资料站"),cb=function()
            VisitURL(L("https://www.bilibili.com/toy/spellwoven-wands/index.html",
                "https://huangxxuuu.github.io/spellwoven-wands/en/"),false)
        end},
        {text=T("关闭"),cb=function() TheFrontEnd:PopScreen() end},
    },nil,C.menu_spacing,"dark")
    local root=screen.proot
    local gold,cream=Skin.gold,Skin.cream
    screen.title:SetColour(unpack(cream))
    screen.title:SetPosition(C.title_x,C.title_y)
    screen.title:SetSize(C.title_size)
    fit_text(screen.title,C.title_width)
    Skin.dialog(screen,C.width,C.height)
    Skin.icon(screen.bg,"bookmark",37,47,415,-300):MoveToBack()
    Skin.icon(screen.bg,"header",952,61,0,248)
    Skin.icon(screen.bg,"banner",54,81,-446,251)
    Skin.panel(screen.bg,"inset",C.content_width,C.content_height,0,0)
    screen.menu:SetPosition(C.menu_x,C.menu_y)
    for _,button in ipairs(screen.menu.items) do
        button:SetScale(1);button:SetFont(UIFONT);button:SetTextSize(C.menu_size)
        Skin.button(button,"wood",C.menu_width,C.menu_height)
    end
    local close=root:AddChild(Button())
    close:SetPosition(C.close_x,C.close_y)
    Skin.button(close,"close",C.close_size,C.close_size)
    close:SetOnClick(screen.buttons[2].cb)
    local function label(parent,size,value,x,y,width,height,colour)
        local text=parent:AddChild(Text(UIFONT,size,value))
        text:SetPosition(x,y);text:SetColour(unpack(colour or cream));text:SetClickable(false)
        if width then text:EnableWordWrap(true);text:SetRegionSize(width,height) end
        return text
    end
    screen.row_background=function(parent,i,y,height)
        Skin.row(parent,i,C.row_width,height,0,y)
    end
    screen.option_tip=function(spinner,tip)
        Skin.tooltip(spinner.text,tip,{font_size=C.hover_font,
            region_w=C.hover_width,region_h=C.hover_height,wordwrap=true,offset_x=C.hover_x,offset_y=C.hover_y})
        if spinner.text.hover then
            local w,h=spinner.text:GetRegionSize()
            spinner.text.hover.image:ScaleToSize(math.min(w,spinner.width-2*spinner.height-C.hover_padding),h)
        end
    end
    screen.text_colour=cream
    local guide=root:AddChild(Widget("nw_guide_content"))
    local personal=root:AddChild(Widget("nw_personal_settings"));personal:Hide()
    screen.guide,screen.personal=guide,personal
    local rows={
        {"nw_workbench",T("奥术台"),L("制作法杖与法术卡，装配法术组合。","Craft wands and spell cards; assemble spell combinations.")},
        {"nw_engraver",T("武器刻印台"),L("将武器和工具刻成对应法术卡。","Turn weapons and tools into matching spell cards.")},
        {"nw_disassembler",T("奥术分解炉"),L("回收地面上的法术卡与法杖。","Recycle spell cards and wands placed on the ground.")},
    }
    local hint=L("在炼金引擎旁制作。","Craft beside an Alchemy Engine.")
    local shift=L(0,G.english_shift)
    local icon_x,left=G.icon_x-shift,G.text_left-shift
    local function line(value,size,y,colour)
        local text=label(guide,size,value,0,y,nil,nil,colour)
        local width=fit_text(text,G.text_right-left)
        text:SetPosition(left+width/2,y)
    end
    -- The separators belong to the guide content, independent of the shared frame.
    local function divider(y)
        local length=(G.divider_width-G.divider_gap)/2
        local x=(length+G.divider_gap)/2
        for _,side in ipairs({-1,1}) do
            Skin.icon(guide,"square",length,1.2,side*x,y,"images/global.xml"):SetTint(.30,.23,.17,1)
        end
        Skin.icon(guide,"diamond",10,8,0,y):SetTint(.65,.63,.71,1)
    end
    Skin.icon(guide,"square",C.row_width,G.row_step-10,0,0,"images/global.xml"):SetTint(.11,.086,.07,.34)
    for i,row in ipairs(rows) do
        local y=((#rows+1)/2-i)*G.row_step
        if i>1 then divider(y+G.row_step/2) end
        Skin.icon(guide,"ground",88,22,icon_x,y-37,Skin.guide_atlas)
        Skin.icon(guide,row[1],G.icon_size,G.icon_size,icon_x,y,Skin.guide_atlas)
        line(row[2],G.heading_size,y+G.heading_y,G.heading_colour)
        line(row[3],G.body_size,y+G.body_y,G.body_colour)
        line(hint,G.hint_size,y+G.hint_y,G.muted_colour)
    end

    for i,y in ipairs({C.direction_y,C.trail_y,C.speech_y,C.cast_key_y,C.cast_record_y}) do
        screen.row_background(personal,i,y,C.direction_y-C.trail_y)
    end
    Skin.icon(personal,"strip",C.row_width,C.notice_height,0,C.notice_y)
    label(personal,C.notice_size,L("仅影响自己。施法按键随玩家存档，其余设置保存到本机。","Only affects you. Cast keys save with your character; other preferences save on this device."),0,C.notice_y,C.notice_width,C.notice_height,gold)
    local heading=label(personal,C.label_size,T("施法方向"),C.label_x,C.direction_y,C.label_width,C.label_height)
    heading:SetHAlign(ANCHOR_LEFT)
    local direction=personal:AddChild(Spinner({
        {text=T("目标选择"),data="target"},
        {text=T("鼠标方向"),data="mouse"},
    },C.spinner_width,C.spinner_height,{font=UIFONT,size=C.spinner_size},false,nil,nil,true))
    direction:SetPosition(C.spinner_x,C.direction_y);direction:SetTextColour(unpack(cream));direction:SetWrapEnabled(true)
    Skin.spinner(direction)
    screen.direction=direction
    local descriptions={
        target=T("选中物体时，朝它脚下施法。\n指着 Boss 头部，也会瞄准脚下。\n无目标时，朝鼠标地面点施法。"),
        mouse=T("始终朝鼠标对应的地面点施法。\n不受树冠等物体的选中影响；\n指着物体上半身时，可能打偏。"),
    }
    local function refresh_direction()
        if not screen.inst:IsValid() then return end
        local mode=Direction.get()
        direction:SetSelectedIndex(mode=="mouse" and 2 or 1)
        local tip=descriptions[mode].."\n\n"..T("自动保存，停止切换 1 秒后应用。\n不影响世界设置或其他玩家。")
        screen.option_tip(direction,tip)
    end
    direction:SetOnChangedFn(function(value) Direction.set(value);refresh_direction() end)
    local spec=Settings.trail_spec
    local trail_heading=label(personal,C.label_size,L(spec.zh,spec.en),C.label_x,C.trail_y,C.label_width,C.label_height)
    trail_heading:SetHAlign(ANCHOR_LEFT)
    local options={}
    for i,value in ipairs(spec.options) do options[i]={text=Settings.option_text(value),data=value} end
    local trail=personal:AddChild(Spinner(options,C.spinner_width,C.spinner_height,{font=UIFONT,size=C.spinner_size},false,nil,nil,true))
    trail:SetPosition(C.spinner_x,C.trail_y);trail:SetTextColour(unpack(cream));trail:SetWrapEnabled(true)
    Skin.spinner(trail)
    screen.trail_limit=trail
    local tip=L(unpack(spec.tip)).."\n"..L("立即生效，自动保存到本机。","Applies immediately and saves on this device.")
    local function refresh_trail()
        if screen.inst:IsValid() then
            trail:SetSelectedIndex(Settings.index(spec,Trail.limit))
            screen.option_tip(trail,tip)
        end
    end
    trail:SetOnChangedFn(function(value) Trail.set(value);refresh_trail() end)
    refresh_trail();Trail.load(refresh_trail)
    label(personal,C.label_size,L("限制触发时角色说话","Character speech on spell limits"),C.label_x,C.speech_y,C.label_width,C.label_height):SetHAlign(ANCHOR_LEFT)
    local speech=personal:AddChild(Spinner({{text=L("关闭","Off"),data=false},{text=L("开启","On"),data=true}},C.spinner_width,C.spinner_height,{font=UIFONT,size=C.spinner_size},false,nil,nil,true))
    speech:SetPosition(C.spinner_x,C.speech_y);speech:SetTextColour(unpack(cream));speech:SetWrapEnabled(true)
    Skin.spinner(speech)
    screen.limit_speech=speech
    local function refresh_speech()
        if screen.inst:IsValid() then speech:SetSelectedIndex(Feedback.enabled and 2 or 1) end
    end
    speech:SetOnChangedFn(function(value) Feedback.set(value);refresh_speech() end)
    screen.option_tip(speech,L("仅在实体数量或载荷层数限制实际生效时说话。每位玩家最多每30秒一次。自动保存到本机。",
        "Speak only when an entity or payload-depth limit takes effect. At most once per player every 30 seconds. Saved on this device."))
    refresh_speech();Feedback.load(refresh_speech)
    direction:SetFocusChangeDir(MOVE_DOWN,trail)
    trail:SetFocusChangeDir(MOVE_UP,direction)
    trail:SetFocusChangeDir(MOVE_DOWN,speech)
    speech:SetFocusChangeDir(MOVE_UP,trail)
    speech:SetFocusChangeDir(MOVE_DOWN,screen.menu)
    refresh_direction();Direction.load(refresh_direction)

    screen.tabs={}
    local pages={guide=guide,personal=personal}
    local order={"guide","personal","performance"}
    local function focus_target(key)
        if key=="personal" then return direction,screen.cast_key_reset or speech end
        if key=="performance" and Settings.synced and Settings.allowed and not Settings.pending then
            return screen.performance.rows[1].spinner,screen.performance.rows[#Settings.specs].spinner
        end
        return screen.menu,screen.tabs[key]
    end
    screen.refresh_navigation=function()
        local first,last=focus_target(screen.active_page or "guide")
        for _,key in ipairs(order) do
            screen.tabs[key]:SetFocusChangeDir(MOVE_DOWN,first)
        end
        close:SetFocusChangeDir(MOVE_DOWN,first)
        screen.menu:SetFocusChangeDir(MOVE_UP,last)
    end
    screen.select_page=function(key)
        if not pages[key] then return end
        if screen.binding_panel then screen.binding_panel.cancel() end
        screen.active_page=key
        for _,id in ipairs(order) do
            local active=id==key
            if active then pages[id]:Show() else pages[id]:Hide() end
            local tab=screen.tabs[id]
            local height=active and C.tab_height or C.inactive_height
            Skin.button(tab,active and "tab_on" or "tab_off",C.tab_width,height)
            -- Only the gold lip rises. The label and the tab's bottom edge stay fixed.
            tab.image:SetPosition(0,(height-C.inactive_height)/2)
        end
        screen.performance.active=key=="performance"
        screen.refresh_navigation()
        if key=="performance" then Settings.query() end
        if key=="personal" then require("nw/cast_binding").query() end
    end
    local titles={guide=L("向导","Guide"),personal=L("个人设置","Personal settings"),performance=L("全局性能设置","Global performance")}
    for i,key in ipairs(order) do
        local button=root:AddChild(Button());button:SetFont(UIFONT)
        button:SetPosition(C.tab_x+(i-2)*C.tab_spacing,C.tab_y)
        button:SetTextSize(C.tab_size)
        button:SetText(titles[key]);button:SetOnClick(function() screen.select_page(key) end)
        fit_text(button.text,C.tab_width-18)
        screen.tabs[key]=button
        if i>1 then
            button:SetFocusChangeDir(MOVE_LEFT,screen.tabs[order[i-1]])
            screen.tabs[order[i-1]]:SetFocusChangeDir(MOVE_RIGHT,button)
        end
    end
    screen.performance_tab=screen.tabs.performance
    screen.performance_tab:SetFocusChangeDir(MOVE_RIGHT,close)
    close:SetFocusChangeDir(MOVE_LEFT,screen.performance_tab)
    pages.performance=require("nw/performance_panel").attach(screen,label)
    require("nw/cast_key_panel").attach(screen,label)
    direction:SetFocusChangeDir(MOVE_UP,screen.tabs.personal)
    screen.select_page("guide")
    TheFrontEnd:PushScreen(screen)
    return screen
end
return M
