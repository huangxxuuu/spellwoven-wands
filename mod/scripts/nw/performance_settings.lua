local C=require("nw/constants/performance")
local Codec=require("nw/performance_codec")
local M={enabled=false,values={},allowed=false,synced=false,client_values={},serial=0,listeners={}}
local Limits=require("nw/spell_limits")
local Trail=require("nw/trail_budget")
local function L(zh,en) return require("nw/locale").language=="en" and en or zh end
M.text=L
local bool={false,true}
local depth={0};for i=1,C.max_depth do depth[#depth+1]=i end
local live_options=require("nw/util").copy(C.live_options)
M.trail_spec={key="client_trail_limit",zh="客户端尾焰总上限",en="Client trail segment limit",options=Trail.options,
        tip={"默认1700。仅本机；他人达到总额的75%时跳过，自己达到总额时跳过。已有尾段自然消散。", "Default: 1700. This client only. Others stop at 75% of the shared total; you stop at 100%. Existing tails fade naturally."}}
M.specs={
    {key="limit_projectiles",zh="世界活动弹体上限",en="Live projectiles per world",options=live_options,
        tip={"默认600。当前世界所有施法共用额度，地面与洞穴分别计数。实际生成前检查，满额跳过新增；不预留载荷、不禁止整次施法。", "Default: 600. All casts share the current world's budget; surface and caves count separately. Checks actual emissions and skips new entities at capacity, without payload reservations or whole-cast rejection."}},
    {key="limit_fields",zh="玩家限时驻留实体上限",en="Timed spell entities per player",options=live_options,
        tip={"默认200。哨株、雷云、残光、星体等限时驻留法术共享额度。满额跳过新增，已有实体自然结束。", "Default: 200. Sentries, clouds, lingering lights, stars and other timed placements share a budget. Skip new spawns at capacity; existing entities expire normally."}},
    {key="limit_permanent_fields",zh="世界不限时驻留实体上限",en="Permanent spell entities per world",options=live_options,
        tip={"默认100。当前世界晶体与载荷卵共用；同次施法及其载荷累计生成达到上限后跳过新增。本次未满但世界已满时，静默替换世界最旧实体，不引爆、不释放载荷。地面与洞穴分别计数，读档保留顺序。", "Default: 100. Crystals and payload eggs share a world budget; each cast and its payloads stop creating placements after reaching the same cumulative limit. If only the world is full, silently replace its oldest placement without detonation or payload release. Surface and caves count separately; saves retain order."}},
    {key="limit_range",zh="子弹累计射程限制",en="Projectile travel limit",options=require("nw/util").copy(C.range_options),
        tip={"下一次弹体更新起生效；累计路程超限的弹体按原规则结束。旧30单位设置迁移为60。", "Effective on the next projectile update; projectiles over the travel limit end normally. Legacy 30 migrates to 60."}},
    {key="limit_depth",zh="载荷嵌套层数限制",en="Payload nesting limit",options=depth,
        tip={"根法术不计层数，实际触发时超过层数则跳过该载荷；不禁止整次施法，不重新编排已释放弹体。", "The root does not count. Over-depth payloads are skipped when triggered, without rejecting the cast or recompiling released projectiles."}},
    {key="boundary_cleanup",zh="越界法术实体清理",en="Out-of-bounds cleanup",options=bool,
        tip={"开启后也检查已存在的本Mod法术实体；清理不释放载荷。", "Also checks existing registered spell entities when enabled. Cleanup does not release payloads."}},
    {key="permanent_motion_cleanup",zh="永久移动实体自动清理",en="Permanent motion cleanup",options=bool,
        tip={"超过20个时清理连续休眠16分钟的永久移动晶体和卵。静止机关不计入；关闭时停止监测。", "Above 20, removes permanent moving crystals and eggs asleep for 16 minutes. Static traps are excluded; disabling stops monitoring."}},

}
M.bykey={};for _,s in ipairs(M.specs) do M.bykey[s.key]=s end
M.index=Codec.index
function M.option_text(value)
    if type(value)=="boolean" then return value and L("开启","On") or L("关闭","Off") end
    return value==0 and L("不限","Unlimited") or tostring(value)
end
local function integer(n) return type(n)=="number" and n==math.floor(n) and n>=0 and n<=C.request.max_integer end
function M.authorized(player)
    if not M.enabled or not player or not player:IsValid() or not player.userid then return false end
    local client=TheNet:GetClientTableForUser(player.userid)
    return client~=nil and client.admin==true
end
local function set_runtime(key,value)
    if key=="limit_projectiles" then require("nw/executor").set_projectile_limit(value)
    elseif key=="limit_fields" then require("nw/entity_limits").configure("fields",value)
    elseif key=="limit_permanent_fields" then require("nw/entity_limits").configure("permanent_fields",value)
    else Limits[key:gsub("^limit_","")]=value end
end
local function apply(key,value)
    if M.values[key]==value then return end
    M.values[key]=value
    set_runtime(key,value)
    if not TheWorld or not TheWorld.ismastersim then return true end
    if key=="boundary_cleanup" then
        require("nw/world_bounds").refresh(TheWorld,value)
    elseif key=="permanent_motion_cleanup" then
        require("nw/permanent_motion_cleanup").refresh(TheWorld,value)
    end
    return true
end
local previous,encoded={}
function M.snapshot()
    for _,spec in ipairs(M.specs) do
        local key=spec.key
        if previous[key]~=M.values[key] then
            previous[key],encoded=M.values[key],nil
        end
    end
    encoded=encoded or Codec.encode(M.specs,M.values)
    return encoded
end
function M.send(player,id,key,index,code)
    SendModRPCToClient(CLIENT_MOD_RPC.nw_weave.performance_result,player.userid,
        M.authorized(player),M.snapshot(),id,key,index,code)
end
function M.broadcast(exclude_userid)
    for _,p in ipairs(AllPlayers or {}) do
        if p.userid and p.userid~=exclude_userid and p:IsValid() then M.send(p,0,"",0,"STATE") end
    end
end
function M.commit(key,value,from_sync)
    if not M.bykey[key] or M.bykey[key].options[M.index(M.bykey[key],value)]~=value then return false,false end
    local changed=apply(key,value)==true
    if changed and M.cluster and not from_sync then M.cluster.changed(key) end
    return true,changed
end
function M.decode(encoded)
    return Codec.decode(M.specs,encoded)
end
function M.handle(player,id,key,index)
    if not player or not player.userid or not integer(id) or type(key)~="string" or #key>C.request.max_key_length or not integer(index) then return end
    if not player:IsValid() then return end
    if key=="" then M.send(player,id,key,index,"STATE");return true end
    if not M.authorized(player) then M.send(player,id,key,index,"DENIED");return false end
    local spec=M.bykey[key]
    if not spec or spec.options[index]==nil then M.send(player,id,key,index,"INVALID");return false end
    if (player._nw_performance_next or 0)>GetTime() then M.send(player,id,key,index,"BUSY");return false end
    player._nw_performance_next=GetTime()+C.request.interval
    if M.values[key]==spec.options[index] then M.send(player,id,key,index,"OK");return true end
    if M.cluster and M.cluster.route(player,id,key,index) then return true end
    local _,changed=M.commit(key,spec.options[index])
    M.send(player,id,key,index,"OK")
    if changed then M.broadcast(player.userid) end
    return true
end
local function notify()
    for callback in pairs(M.listeners) do callback() end
end
function M.receive(allowed,encoded,id,key,index,code)
    local values=M.decode(encoded)
    if not values then return end
    M.allowed=allowed==true;M.synced=true
    for _,spec in ipairs(M.specs) do
        M.client_values[spec.key]=values[spec.key]
        if TheWorld and not TheWorld.ismastersim then apply(spec.key,values[spec.key]) end
    end
    local pending=M.pending
    if pending and pending.id==id and pending.key==key and pending.index==index then
        M.pending=nil;M.status=code
    end
    if not M.allowed then M.pending=nil;M.status=nil end
    notify()
end
function M.query()
    if not ThePlayer then return end
    SendModRPCToServer(MOD_RPC.nw_weave.performance,0,"",0)
end
function M.change(key,index)
    local spec=M.bykey[key]
    if not M.synced or not M.allowed or M.pending or not spec or not integer(index) or spec.options[index]==nil then return false end
    M.serial=M.serial%C.request.max_integer+1
    M.pending={id=M.serial,key=key,index=index,time=GetTime()};M.status="PENDING"
    SendModRPCToServer(MOD_RPC.nw_weave.performance,M.serial,key,index)
    notify();return true
end
function M.poll()
    if M.pending and GetTime()-M.pending.time>C.request.timeout then M.pending=nil;M.status="TIMEOUT";notify() end
    M.query()
end
function M.value(spec) return M.client_values[spec.key] end
function M.subscribe(callback)
    M.allowed=false;M.synced=false;M.client_values={};M.pending=nil;M.status=nil;M.listeners[callback]=true
    M.query()
    return function() M.listeners[callback]=nil end
end
local function read_config(env)
    local values={}
    for _,spec in ipairs(M.specs) do values[spec.key]=env.GetModConfigData(spec.key) end
    if values.limit_range==C.legacy_range then values.limit_range=C.migrated_range end
    return values
end

function M.install(env,G,config)
    config=config or read_config(env)
    M.enabled=env.GetModConfigData("developer_options")==true
    M.values.sync_performance=env.GetModConfigData("sync_performance")~=false
    for _,s in ipairs(M.specs) do
        local value=config[s.key]
        if s.key=="limit_projectiles" and type(value)=="boolean" then value=value and C.legacy_live_limit or 0 end
        M.values[s.key]=s.options[M.index(s,value)]
    end
    env.AddModRPCHandler("nw_weave","performance",M.handle)
    env.AddClientModRPCHandler("nw_weave","performance_result",M.receive)
    require("nw/performance_cluster").install(env,G,M)
end

function M.start(env,G)
    local config=read_config(env)
    -- Apply the raw host settings before loading the executor. Its legacy
    -- booleans and the option indices used by the panel have separate rules.
    Limits.range=config.limit_range or 0
    Limits.depth=config.limit_depth or 0
    Limits.boundary_cleanup=config.boundary_cleanup==true
    Limits.permanent_motion_cleanup=config.permanent_motion_cleanup==true
    set_runtime("limit_projectiles",config.limit_projectiles)
    set_runtime("limit_fields",config.limit_fields)
    set_runtime("limit_permanent_fields",config.limit_permanent_fields)
    M.install(env,G,config)
end
return M
