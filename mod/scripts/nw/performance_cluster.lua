local Codec=require("nw/performance_codec")
local Request=require("nw/constants/performance").request
local Protocol=require("nw/constants/protocol").performance
local M={}
function M.install(env,G,S)
    local C={}
    S.cluster=C
    local function primary() return TheWorld and TheWorld.ismastershard~=false end
    local function masterid() return tostring(SHARDID.MASTER) end
    local function connected(id) return Shard_IsWorldAvailable(tostring(id)) end
    local function rpc(name,id,...)
        SendModRPCToShard(SHARD_MOD_RPC.nw_weave[name],tostring(id),...)
    end
    local function apply_shared(values)
        if not S.values.sync_performance then return false end
        local changed=false
        for key,value in pairs(values) do
            local _,applied=S.commit(key,value,true)
            if applied then changed=true end
        end
        return changed
    end
    local function publish(id,encoded,userid,request,key,index,code)
        rpc("performance_state",id,encoded,userid or "",request or 0,key or "",index or 0,code or "STATE")
    end
    local function relay(encoded,source)
        for id in pairs(Shard_GetConnectedShards()) do
            if tostring(id)~=source then publish(id,encoded) end
        end
    end
    function C.changed(key)
        if S.values.sync_performance and key~="sync_performance" and primary() then
            relay(Codec.encode(S.specs,{[key]=S.values[key]},true))
        end
    end
    function C.route(player,id,key,index)
        if primary() or key=="sync_performance" or not S.values.sync_performance then return false end
        if not connected(masterid()) then S.send(player,id,key,index,"UNAVAILABLE");return true end
        rpc("performance_edit",masterid(),player.userid,id,key,index)
        return true
    end
    local next_edit={}
    env.AddShardModRPCHandler("nw_weave","performance_edit",function(source,userid,id,key,index)
        if not primary() or not connected(source) or type(userid)~="string" or #userid>Protocol.max_userid_length
            or type(id)~="number" or id~=math.floor(id) or id<0 or id>2147483647 then return end
        local spec=type(key)=="string" and S.bykey[key]
        if not spec or key=="sync_performance" or type(index)~="number" or spec.options[index]==nil then return end
        if (next_edit[userid] or 0)>GetTime() then
            publish(source,Codec.encode(S.specs,{},true),userid,id,key,index,"BUSY")
            return
        end
        next_edit[userid]=GetTime()+Request.interval
        local changes={[key]=spec.options[index]}
        local encoded=Codec.encode(S.specs,changes,true)
        -- The originating shard receives the change inside its acknowledgment.
        -- A primary that opted out still orders edits for the other shards.
        if apply_shared(changes) then S.broadcast() end
        relay(encoded,tostring(source))
        publish(source,encoded,userid,id,key,index,"OK")
    end)
    env.AddShardModRPCHandler("nw_weave","performance_state",function(source,encoded,userid,id,key,index,code)
        if primary() or tostring(source)~=masterid() or not connected(source) then return end
        local values=Codec.decode(S.specs,encoded,true)
        if not values then return end
        if apply_shared(values) then S.broadcast(userid) end
        if userid~="" then
            for _,p in ipairs(AllPlayers or {}) do
                if p.userid==userid and p:IsValid() then S.send(p,id,key,index,code);break end
            end
        end
    end)

end
return M
