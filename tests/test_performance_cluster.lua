-- Exercise actual shard handlers with isolated copies of settings per world.
local Cluster=require("nw/performance_cluster")
local nodes,active={},nil
SHARDID={MASTER="1"}
local now=100;GetTime=function() return now end
TheNet={GetClientTableForUser=function(_,id) return {admin=id=="admin"} end}
Shard_IsWorldAvailable=function(id) return nodes[tostring(id)]~=nil end
Shard_GetConnectedShards=function() local result={};for id in pairs(nodes) do if id~=active then result[id]={} end end;return result end
local function use(id)
    active=id;TheWorld=nodes[id].world;AllPlayers=nodes[id].players
end
SHARD_MOD_RPC={nw_weave={performance_query="performance_query",performance_edit="performance_edit",performance_state="performance_state"}}
local events,deliveries={},{}
SendModRPCToShard=function(name,target,...)
    events[#events+1]={source=active,target=tostring(target),name=name,args={...}}
    if name=="performance_state" then deliveries[tostring(target)]=(deliveries[tostring(target)] or 0)+1 end
end
local function drain()
    local count=0
    while #events>0 do
        count=count+1;assert(count<100,"shard sync must not echo forever")
        local e=table.remove(events,1);use(e.target);nodes[e.target].handlers[e.name](e.source,unpack(e.args))
    end
end
for _,id in ipairs({"1","2","3"}) do
    package.loaded["nw/performance_settings"]=nil
    local S=require("nw/performance_settings")
    for _,spec in ipairs(S.specs) do S.values[spec.key]=spec.options[1] end
    S.values.sync_performance=true;S.enabled=true
    local player={userid="admin",IsValid=function() return true end}
    local spectator={userid="viewer",IsValid=function() return true end}
    nodes[id]={settings=S,handlers={},players={player,spectator},world={ismastersim=true,ismastershard=id=="1"},
        player=player,replies={},spectator={}}
    S.send=function(p,request,key,index,code)
        local queue=p==player and nodes[id].replies or nodes[id].spectator
        queue[#queue+1]=code
    end
    use(id)
    Cluster.install({AddShardModRPCHandler=function(_,name,fn) nodes[id].handlers[name]=fn end,AddPrefabPostInit=function() end,AddSimPostInit=function() end},{},S)
end
local primary,caves,third=nodes["1"].settings,nodes["2"].settings,nodes["3"].settings
use("1");primary.commit("limit_projectiles",600);drain()
assert(caves.values.limit_projectiles==600 and third.values.limit_projectiles==600)
-- An authenticated edit in a secondary is committed by the primary and fanned out.
deliveries={}
local prev=#nodes["2"].replies
local viewed=#nodes["2"].spectator
use("2");assert(caves.handle(nodes["2"].player,1,"limit_projectiles",4));drain()
assert(primary.values.limit_projectiles==100 and caves.values.limit_projectiles==100 and third.values.limit_projectiles==100)
assert(nodes["2"].replies[#nodes["2"].replies]=="OK")
assert(deliveries["2"]==1 and deliveries["3"]==1,"duplicate state plus acknowledgment")
assert(#nodes["2"].replies==prev+1 and #nodes["2"].spectator==viewed+1)
-- Rejection by the primary has no state change and never wakes other clients.
use("1")
nodes["1"].handlers.performance_edit("2","admin",42,"limit_projectiles",5)
assert(#events==1 and events[1].target=="2")
drain()
assert(nodes["2"].replies[#nodes["2"].replies]=="BUSY" and #nodes["2"].spectator==viewed+1)
use("2");now=now+1
assert(caves.handle(nodes["2"].player,43,"limit_projectiles",4))
assert(#events==0 and #nodes["2"].spectator==viewed+1,"no-op edit was broadcast")
-- Simulate each startup configuration; the switch is not a runtime RPC option.
use("3");third.values.sync_performance=false;third.commit("limit_projectiles",800)
local excluded=#nodes["3"].replies
use("1");primary.commit("limit_projectiles",200);drain()
assert(#nodes["3"].replies==excluded,"opted-out shard broadcast a rejected change")
assert(caves.values.limit_projectiles==200 and third.values.limit_projectiles==800 and not third.values.sync_performance)
use("3");third.values.sync_performance=true;drain();assert(third.values.limit_projectiles==800,"enabling does not replay old changes")
-- A primary that opts out still relays for other opted-in worlds, but keeps its own values.
use("1");primary.values.sync_performance=false
use("2");now=now+1
assert(caves.handle(nodes["2"].player,2,"limit_projectiles",8));drain()
assert(primary.values.limit_projectiles==200 and caves.values.limit_projectiles==500 and third.values.limit_projectiles==500)
use("1");primary.values.sync_performance=true
assert(primary.values.limit_projectiles==200,"primary opt-in also applies only future edits")
-- A real source edit must reach the third world even when the primary already agrees.
local primary_count=#nodes["1"].replies
use("2");now=now+1
local at200=caves.index(caves.bykey.limit_projectiles,200)
assert(caves.handle(nodes["2"].player,44,"limit_projectiles",at200));drain()
assert(primary.values.limit_projectiles==200 and third.values.limit_projectiles==200)
assert(#nodes["1"].replies==primary_count)
-- A later runtime edit synchronizes again. No old values are replayed on startup.
use("1");primary.commit("limit_projectiles",400);drain()
assert(caves.values.limit_projectiles==400 and third.values.limit_projectiles==400)
use("2");nodes["2"].handlers.performance_state("3",third.snapshot(),"",0,"",0,"STATE")
assert(caves.values.limit_projectiles==400)
-- Ordinary players cannot forward writes, even when the local UI is bypassed.
use("2");local visitor={userid="visitor",IsValid=function() return true end}
assert(not caves.handle(visitor,3,"limit_projectiles",1) and #events==0)
print("performance cluster: actual RPC routes, primary fanout, secondary writes, per-world opt-out, primary opt-out with continued relay, no stale replay, source validation and visitor denial")
