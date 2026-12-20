-- Both peers expose native inventory actions only. An older client must not
-- be able to mutate an equipped wand by supplying card and revision numbers.
local function noop() end
local server,client={},{}
local env={AddAction=noop,AddComponentAction=noop,AddStategraphActionHandler=noop,AddStategraphPostInit=noop,
    AddModRPCHandler=function(_,name,fn) server[name]=fn end,
    AddClientModRPCHandler=function(_,name,fn) client[name]=fn end}
local G={Action=function(settings) return settings end,ActionHandler=noop,math=math,
    TheNet={IsDedicated=function() return true end}}
for _,name in ipairs({"cast_action","cast_binding","cast_direction","cast_mode","hold_pose","cast_input",
    "cast_timing","giant_native","dev_output"}) do
    package.loaded["nw/"..name]={install=noop,print_lines=noop}
end
require("nw/interaction_setup").install(env,G)
assert(not server.focus and not server.edit and not client.edit_result and not client.edit_status)
assert(client.dev_help and not require("nw/editing").commit)
print("editor registration: no duplicate RPC path for wand inventory changes")
