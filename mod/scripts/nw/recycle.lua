local C=require("nw/constants/acquisition").recycle
local Cards=require("nw/cards")
local Locale=require("nw/locale")
local T=Locale.t
local M={}
local radius=C.radius
local tags={"nw_spellcard","nw_spellpile","nw_wand"}
local exclude={"INLIMBO"}
local claim_events={"onputininventory","onopen","itemget","itemlose","stacksizechange"}

function M.amount(item)
    if item.prefab=="nw_spellcard" then
        if not Cards.is_unknown(item) then return item.components.stackable:StackSize() end
        return
    end
    if item.prefab=="nw_spellpile" then
        local box=item.components.container
        for _,card in pairs(box.slots) do
            if Cards.is_unknown(card) then return end
        end
        return box:NumItems()
    end
    local wand=item.components.nw_wand
    local data=wand and wand.data
    if data and not wand.invalid_save then
        return (data.starter or data.source=="legacy" or data.source=="debug") and C.special_wand_amount
            or C.wand_amounts[data.tier]
    end
end

local function ground(item)
    if not item:IsValid() or item:HasTag("INLIMBO") or item.entity:GetParent() then return false end
    local inv=item.components.inventoryitem
    return (not inv or not inv.owner) and (not item.components.container or not item.components.container:IsOpen())
end

local function valid(entry,station)
    local item=entry.item
    if not ground(item) or item._nw_claim~=station then return false end
    local x,_,z=item.Transform:GetWorldPosition()
    return (x-entry.x)^2+(z-entry.z)^2<C.position_epsilon_squared and item:IsNear(station,radius)
end

local function release(entry,station)
    local item=entry.item
    if item:IsValid() and item._nw_claim==station then
        item._nw_claim=nil
        item:SetNWMarked(false)
        for _,event in ipairs(claim_events) do
            station:RemoveEventCallback(event,entry.invalidate,item)
        end
    end
    entry.expired=true
end

local function prepare(outputs,item,count)
    local dust=SpawnPrefab("nw_dust")
    if not dust then return false end
    outputs[1]=dust
    if dust.components.stackable:SetStackSize(count)==false then return false end
    local wand=item.components.nw_wand
    if wand then
        for _,slot in ipairs(wand.data.cards) do
            if slot then
                local card=Cards.codes[slot.spell_id] and SpawnPrefab("nw_spellcard")
                if not card then return false end
                outputs[#outputs+1]=card
                card.card_uid,card.source=slot.card_uid,slot.source
                if card:SetSpell(slot.spell_id)==false then return false end
            end
        end
    end
    local x,y,z=item.Transform:GetWorldPosition()
    for _,out in ipairs(outputs) do
        if out.IsValid and not out:IsValid() then return false end
        out.Transform:SetPosition(x,y,z)
    end
    return true
end

local function convert(entry,station)
    if entry.expired or not valid(entry,station) then return "skipped" end
    local item=entry.item
    local count=entry.count
    if M.amount(item)~=count then return "skipped" end
    local outputs={}
    local ok,created=pcall(prepare,outputs,item,count)
    -- Prefab callbacks can move the input. Keep its claim until all
    -- outputs exist, then check ownership and contents one final time.
    local unchanged=not entry.expired and valid(entry,station) and M.amount(item)==count
    if not ok or not created or not unchanged then
        for _,out in ipairs(outputs) do
            if not out.IsValid or out:IsValid() then out:Remove() end
        end
        if not ok then print("[NW] Disassembly output failed",item.prefab,created) end
        return unchanged and "failed" or "skipped"
    end
    release(entry,station)
    local x,y,z=item.Transform:GetWorldPosition()
    -- Wand removal disposes of its own slot mirrors without an edit.
    if item.prefab=="nw_spellpile" then
        local box=item.components.container
        for i=1,box:GetNumSlots() do
            local card=box:RemoveItemBySlot(i)
            if card then card:Remove() end
        end
    end
    item:Remove()
    local spawned,flash=pcall(SpawnPrefab,"carnival_sparkle_fx")
    if spawned and flash then flash.Transform:SetPosition(x,y+C.flash_height,z) end
    if not station._nw_pulse or GetTime()-station._nw_pulse>C.pulse_interval then
        station._nw_pulse=GetTime()
        station.AnimState:PlayAnimation("pulse")
        station.AnimState:PushAnimation("active",true)
    end
    return "converted"
end

local function say(player,text,...)
    if player:IsValid() and player.components.talker then player.components.talker:Say(string.format(Locale.for_player(player,text),...)) end
end

function M.stop(station)
    local run=station._nw_run
    if not run then return end
    station._nw_run=nil
    run.task:Cancel()
    for _,entry in ipairs(run.entries) do release(entry,station) end
    station:SetNWActive(false,true)
end

-- Ground validity remains live for every claim on every scan frame, even
-- before the visible wave reaches it. Queue order is the original scan order.
local function scan(station,run,elapsed)
    local complete=elapsed>=C.scan_duration
    local reached=radius*math.min(1,elapsed/C.scan_duration)
    local cards,wands=0,0
    for _,entry in ipairs(run.entries) do
        if not entry.expired then
            if not valid(entry,station) then
                release(entry,station)
            elseif entry.distance<=reached then
                if not entry.marked then
                    entry.item:SetNWMarked(true)
                    entry.marked=true
                end
                if complete then
                    local count=M.amount(entry.item)
                    if count and count>0 then
                        entry.count=count
                        run.queue[#run.queue+1]=entry
                        if entry.item.prefab=="nw_wand" then wands=wands+1 else cards=cards+count end
                    end
                end
            end
        end
    end
    return complete,cards,wands
end

local function schedule_queue(queue)
    local count=#queue
    for i=count,2,-1 do
        local j=math.random(i)
        queue[i],queue[j]=queue[j],queue[i]
    end
    for i,entry in ipairs(queue) do
        entry.at=C.start_time+C.convert_duration*(i-1+C.slot_offset+C.slot_random*math.random())/count
    end
end

local function finish(channel,player,message,...)
    channel:StopChanneling(false)
    say(player,message,...)
end
local function report(channel,player,run)
    if run.failed>0 then
        finish(channel,player,T("分解结束，已分解 %d 件，跳过 %d 件，另有 %d 件因产物生成失败而保留原物。"),run.converted,run.skipped,run.failed)
    elseif run.skipped>0 then
        finish(channel,player,T("分解结束，已分解 %d 件，跳过 %d 件已移走或状态变化的物品。"),run.converted,run.skipped)
    else
        finish(channel,player,T("分解完成。"))
    end
end

function M.start(station,player)
    local x,y,z=station.Transform:GetWorldPosition()
    local run={entries={},start=GetTime(),phase=1,next=1,queue={},converted=0,skipped=0,failed=0}
    station._nw_run=run
    station:SetNWActive(true)
    say(player,T("准备分解，检索地面物品。"))
    for _,item in ipairs(TheSim:FindEntities(x,y,z,radius,nil,exclude,tags)) do
        if ground(item) and not item._nw_claim and (M.amount(item) or 0)>0 then
            local ix,_,iz=item.Transform:GetWorldPosition()
            local entry={item=item,x=ix,z=iz,distance=math.sqrt((ix-x)^2+(iz-z)^2)}
            item._nw_claim=station
            entry.invalidate=function(_,data)
                -- SetStackSize also notifies listeners when the size did not change.
                if type(data)=="table" and data.stacksize~=nil and data.stacksize==data.oldstacksize then return end
                release(entry,station)
            end
            for _,event in ipairs(claim_events) do station:ListenForEvent(event,entry.invalidate,item) end
            run.entries[#run.entries+1]=entry
        end
    end
    local channel=station.components.channelable
    run.task=station:DoPeriodicTask(FRAMES,function()
        if channel.channeler~=player or not player:IsValid() or not channel:IsChanneling(player)
            or player.sg.statemem.target~=station or not player:IsNear(station,C.channel_distance)
            or player.components.health:IsDead() then
            channel:StopChanneling(true)
            return
        end
        local elapsed=GetTime()-run.start
        if run.phase==1 then
            local complete,cards,wands=scan(station,run,elapsed)
            if complete then
                if #run.queue==0 then finish(channel,player,T("附近没有可分解的物品。"));return end
                run.phase=2
                say(player,T("有 %d 张法术卡、%d 根法杖将被分解。"),cards,wands)
            end
        elseif run.phase==2 and elapsed>=C.start_time then
            run.phase=3
            say(player,T("开始分解。"))
            schedule_queue(run.queue)
        elseif run.phase==3 then
            while run.queue[run.next] and run.queue[run.next].at<=elapsed do
                local entry=run.queue[run.next]
                run.next=run.next+1
                local result=convert(entry,station)
                run[result]=run[result]+1
                if not entry.expired then release(entry,station) end
            end
            if elapsed>=C.finish_time then report(channel,player,run) end
        end
    end)
end

function M.install(env)
    local action=Action({priority=C.action_priority,rmb=true,distance=C.action_distance,silent_fail=true})
    action.id,action.str="NW_RECYCLE",T("分解附近物品")
    action.fn=function(act)
        local target=act.target
        return target and target:IsValid() and target.prefab=="nw_disassembler"
            and not target._nw_run and act.doer:IsNear(target,C.channel_distance)
            and target.components.channelable:StartChanneling(act.doer)
    end
    env.AddAction(action)
    env.AddComponentAction("SCENE","inspectable",function(target,doer,actions,right)
        if right and target:HasTag("nw_disassembler") and not target:HasTag("channeled") then
            actions[#actions+1]=action
        end
    end)
    for _,sg in ipairs({"wilson","wilson_client"}) do
        env.AddStategraphActionHandler(sg,ActionHandler(action,"startchanneling"))
    end
end
return M
