local C=require("nw/constants/ui").dustbox
local M={}

local function ToggleLampMode(inst, doer)
    local container=inst and inst.prefab=="nw_emberlamp" and inst.components.container
    if not (container and doer and container:IsOpenedBy(doer) and not container.readonlycontainer) then
        return false
    end
    return inst:ToggleSmartMode()
end

function M.install(env)
    local T=require("nw/locale").t
    local atlas=require("nw/arcane_storage").atlas
    STRINGS.NAMES.NW_DUSTBOX=T("粉尘收纳盒")
    STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_DUSTBOX=T("盒上的符文将魔力余烬拢在一起，小小一格似乎永远装不满。")
    STRINGS.NAMES.NW_EMBERLAMP=T("奥术余烬灯")
    STRINGS.CHARACTERS.GENERIC.DESCRIBE.NW_EMBERLAMP=T("灯芯将晶粉中的余韵引作幽光，静静照亮长夜。")
    for _,icon in ipairs({"nw_dustbox","nw_dustbox_open","nw_dustbox_open_empty",
        "nw_dustbox_open_half","nw_dustbox_open_full","nw_emberlamp","nw_emberlamp_empty",
        "nw_emberlamp_half","nw_emberlamp_full","nw_emberlamp_half_lit","nw_emberlamp_full_lit"}) do
        env.RegisterInventoryItemAtlas(atlas,icon..".tex")
    end
    env.AddMinimapAtlas(atlas)
    local switch_lamp_mode=Action({priority=C.lamp_action_priority,rmb=true,invalid_hold_action=true})
    switch_lamp_mode.id="NW_SWITCH_LAMP_MODE"
    switch_lamp_mode.str=T("切换为智能模式")
    switch_lamp_mode.strfn=function(act)
        return act.target:IsSmartMode() and "ALWAYS_ON" or "SMART"
    end
    switch_lamp_mode.fn=function(act)
        return ToggleLampMode(act.target,act.doer)
    end
    env.AddAction(switch_lamp_mode)
    STRINGS.ACTIONS.NW_SWITCH_LAMP_MODE={
        ALWAYS_ON=T("切换为常亮模式"), SMART=switch_lamp_mode.str,
    }
    env.AddComponentAction("SCENE","container",function(inst,doer,actions,right)
        if not right or inst.prefab~="nw_emberlamp" then return end
        local controller=doer.components.playercontroller
        if controller and controller.isclientcontrollerattached
            and inst.replica.container:IsOpenedBy(doer) and not inst.replica.container:IsReadOnlyContainer() then
            actions[#actions+1]=switch_lamp_mode
        end
    end)
    for _,sg in ipairs({"wilson","wilson_client"}) do
        env.AddStategraphActionHandler(sg,ActionHandler(switch_lamp_mode,"give"))
    end

    local always_on_text,smart_text=T("模式：常亮"),T("模式：智能")
    local containers=require("containers")
    local frame=require("nw/container_skin").frame
    containers.params.nw_dustbox={
        widget=frame({slotpos={Vector3(0,0,0)},pos=Vector3(0,C.y,0),side_align_tip=C.tip},
            C.box_size,C.box_size),
        type="chest",acceptsstacks=true,
        itemtestfn=function(_,item) return item.prefab=="nw_dust" end,
    }
    containers.params.nw_dustbox.priorityfn=containers.params.nw_dustbox.itemtestfn
    containers.params.nw_emberlamp={
        widget=frame({slotpos={Vector3(0,0,0)},
            pos=Vector3(0,C.y,0),side_align_tip=C.tip,
            buttoninfo={
                text=always_on_text,
                position=Vector3(0,C.lamp_button_y,0),
                fn=function(inst,doer)
                    if inst.components.container then
                        ToggleLampMode(inst,doer)
                    elseif not inst.replica.container:IsBusy() then
                        SendRPCToServer(RPC.DoWidgetButtonAction,switch_lamp_mode.code,inst,switch_lamp_mode.mod_name)
                    end
                end,
            },
        },C.lamp_width,C.lamp_height,C.lamp_offset),
        type="chest",acceptsstacks=true,
        itemtestfn=containers.params.nw_dustbox.itemtestfn,
        priorityfn=containers.params.nw_dustbox.itemtestfn,
    }
    containers.MAXITEMSLOTS=math.max(containers.MAXITEMSLOTS,1)
    if not TheNet:IsDedicated() then
        local adapt_open=require("nw/method_adapter")(function(open)
            return function(self,inst,doer)
                open(self,inst,doer)
                if inst.prefab~="nw_emberlamp" or not self.button then return end
                local button=self.button
                button:SetFont(UIFONT);button:SetDisabledFont(UIFONT)
                button:SetTextSize(C.lamp_button_text_size)
                button.text:SetPosition(0,0)
                require("nw/ui_skin").button(button,"wood",C.lamp_width-38,C.lamp_button_height)
                local function RefreshMode()
                    button:SetText(inst:IsSmartMode() and smart_text or always_on_text)
                end
                button.inst:ListenForEvent("nw_emberlamp_mode_dirty",RefreshMode,inst)
                RefreshMode()
            end
        end)
        env.AddClassPostConstruct("widgets/containerwidget",function(widget)
            widget.Open=adapt_open(widget.Open)
        end)
    end
end
return M
