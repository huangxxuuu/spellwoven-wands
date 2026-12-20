local C=require("nw/constants/acquisition").first_boss
local M={radius=C.radius,modifier_chance=C.modifier_chance}
local variants=require("nw/util").copy(C.variants)
M.variants=variants
function M.choose(random)
    return random()<M.modifier_chance and "imprint_hit" or variants[random(#variants)]
end
local function configure(card,source)
    card.source="first_boss:"..source
    return card:SetSpell(M.choose(math.random))
end
local function award(drop,source)
    local ok,card=pcall(drop,"nw_spellcard")
    if not ok then print("[NW] First boss drop failed",source,card);return false end
    if not card or card.IsValid and not card:IsValid() then return false end
    local success,result=pcall(configure,card,source)
    if success and result~=false and (not card.IsValid or card:IsValid()) then return true end
    if card.Remove and (not card.IsValid or card:IsValid()) then card:Remove() end
    print("[NW] First boss card unavailable",source,result)
    return false
end
function M.pay(inst,origin,drop,rule)
    if not (rule.group or inst:HasTag("epic")) then return 0 end
    local count=0
    for _,player in ipairs(AllPlayers or {}) do
        local receipt=player.components.nw_firstboss
        if receipt and not receipt.claimed and not receipt._paying and player:IsValid() and not player:IsInLimbo()
            and player:GetDistanceSqToInst(origin)<=M.radius*M.radius then
            receipt._paying=true
            local paid=award(drop,inst.prefab)
            receipt._paying=nil
            if paid then
                receipt.claimed=true
                count=count+1
            end
        end
    end
    return count
end
function M.install(env)
    env.AddPlayerPostInit(function(player)
        if not TheWorld.ismastersim then return end
        player:AddComponent("nw_firstboss")
        require("nw/reroll")(player,"nw_firstboss")
    end)
end
return M
