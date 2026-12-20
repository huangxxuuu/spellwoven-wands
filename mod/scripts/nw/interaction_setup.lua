-- Both peers register the same actions, state graphs and RPCs. Only a
-- process with a local display may require widget constructors.
local M={}
local T=require("nw/locale").t

local function cast_actions(env,G)
    local CastAction=require("nw/cast_action")
    require("nw/cast_binding").install(env,G)
    require("nw/cast_direction").install(env,G)
    local cast=G.Action({priority=10,rmb=true,distance=G.math.huge,
        mount_valid=true,invalid_hold_action=true,silent_fail=true})
    cast.id="NW_CAST";cast.str=T("施法")
    cast.fn=CastAction.perform;cast.pre_action_cb=CastAction.prepare;cast.validfn=CastAction.valid
    env.AddAction(cast)
    require("nw/cast_mode").install(env,G,cast)
    require("nw/hold_pose").install(env,G)
    require("nw/cast_input").install(env,G)
    env.AddComponentAction("POINT","nw_wand",CastAction.point)
    env.AddComponentAction("EQUIPPED","nw_wand",CastAction.equipped)
    env.AddStategraphActionHandler("wilson",G.ActionHandler(cast,CastAction.server_state))
    env.AddStategraphActionHandler("wilson_client",G.ActionHandler(cast,CastAction.client_state))
    env.AddStategraphPostInit("wilson",require("nw/cast_timing").install)
    env.AddStategraphPostInit("wilson_client",require("nw/cast_timing").install)
    env.AddStategraphPostInit("tornado",require("nw/giant_native").install_tornado)
end

local function client(env,G)
    env.AddClassPostConstruct("widgets/redux/craftingmenu_pinbar",require("nw/station_sounds").install)
    env.AddClassPostConstruct("widgets/image",require("nw/card_icon").install)
    require("nw/crafting_filter").install(env,G)
    env.AddComponentPostInit("playercontroller",require("nw/hold_cast").install)
    env.AddClassPostConstruct("widgets/itemtile",require("nw/client").tile)
    env.AddClassPostConstruct("widgets/hoverer",require("nw/cast_hover").install)
    env.AddClassPostConstruct("widgets/controls",function(self)
        self.nw_wandpanel=self.inv.root:AddChild(require("widgets/nw_wandpanel")(self.inv))
    end)
end

function M.install(env,G)
    cast_actions(env,G)
    env.AddClientModRPCHandler("nw_weave","dev_help",require("nw/dev_output").print_lines)
    if not G.TheNet:IsDedicated() then client(env,G) end
end

return M
