local C=require("nw/constants/ui").cardpile
local Cards=require("nw/cards")
local T=require("nw/locale").t
local SIDE=C.side
local M={capacity=SIDE*SIDE,stride=C.stride}

local function accepts(box,item,slot)
    if not item:HasTag("nw_spellcard") then return false end
    if not Cards.is_unknown(item) or box._nw_loading then return true end
    if not slot or box:GetItemInSlot(slot) then return false end
    -- Cursor cancellation keeps the origin. A failed quick transfer clears
    -- it before returning the same item to the slot it just vacated.
    if item.prevcontainer==box and item.prevslot==slot then return true end
    local lost=box._nw_return
    return box.currentuser~=nil and lost~=nil and lost.prev_item==item and lost.slot==slot
end

function M.perform(act)
    local player,card,target=act.doer,act.invobject,act.target
    if not player or not player:IsValid() or not card or not card:IsValid()
        or not target or not target:IsValid() or target==card or target:HasTag("INLIMBO")
        or not player:IsNear(target,C.interaction_range) or not card:HasTag("nw_spellcard")
        or Cards.is_unknown(card) then return false end
    local inv=player.components.inventory
    if not inv or inv:GetActiveItem()~=card or card.components.inventoryitem.owner~=player
        or not player.components.health or player.components.health:IsDead() then return false end
    local pile=target
    if target.prefab=="nw_spellcard" then
        if Cards.is_unknown(target) or target.components.inventoryitem.owner then return false end
        pile=SpawnPrefab("nw_spellpile")
        if not pile then return false end
        pile.Transform:SetPosition(target.Transform:GetWorldPosition())
        local bottom=target.components.stackable:Get()
        if not pile.components.container:GiveItem(bottom,nil,nil,false) then pile:Remove();return false end
    elseif target.prefab~="nw_spellpile" or target.components.container:IsFull() then return false end

    card=inv:RemoveItem(card,false)
    if not card then return false end
    if not pile.components.container:GiveItem(card,nil,nil,false) then
        inv:GiveActiveItem(card)
        return false
    end
    return true
end

function M.collect(item,doer,target,actions,right)
    if not right or item==target or not item:HasTag("nw_spellcard") or target:HasTag("INLIMBO")
        or Cards.is_unknown(item) then return end
    if target:HasTag("nw_spellcard") and not Cards.is_unknown(target)
        or target:HasTag("nw_spellpile") and target._surface:value()<M.stride*M.capacity then
        actions[#actions+1]=ACTIONS.NW_PILE
    end
end

function M.install(env)
    local containers=require("containers")
    local slots={}
    for row=0,SIDE-1 do
        for col=0,SIDE-1 do
            slots[#slots+1]=Vector3((col-C.centre)*C.slot_step,(C.centre-row)*C.slot_step,0)
        end
    end
    local widget=require("nw/container_skin").frame({
        slotpos=slots,pos=Vector3(0,C.y,0),side_align_tip=C.tip,
    },C.frame_size,C.frame_size)
    containers.params.nw_spellpile={type="chest",widget=widget,acceptsstacks=false,itemtestfn=accepts}
    containers.MAXITEMSLOTS=math.max(containers.MAXITEMSLOTS,M.capacity)
    local action=Action({priority=C.action_priority,rmb=true,distance=C.action_distance,silent_fail=true})
    action.id,action.str,action.fn="NW_PILE",T("叠放法术卡"),M.perform
    env.AddAction(action)
    env.AddComponentAction("USEITEM","stackable",M.collect)
    for _,sg in ipairs({"wilson","wilson_client"}) do
        env.AddStategraphActionHandler(sg,ActionHandler(action,"doshortaction"))
    end
end
return M
