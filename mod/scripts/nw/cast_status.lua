local T=require("nw/locale").t
local M={}
function M.reason(plan,err)
    if not plan then return err or "NOT_READY" end
    if plan.projectile_count>0 then return "READY" end
    for _,event in ipairs(plan.trace) do if event.event=="skip_mana" then return "NO_MANA" end end
    return "NO_PROJECTILES"
end
function M.tip(reason)
    if reason=="INVALID_SAVE" then return T("法杖存档含无法识别的数据，已保留原物并暂停使用。") end
    if reason=="NO_MANA" then return T("暂不可施法：当前法力不足") end
    if reason=="NO_PROJECTILES" then return T("暂不可施法：未抽到有效的投射物或法术") end
    if reason=="PROJECTILE_LIMIT" then return T("暂不可施法：超过已开启的弹体数量上限") end
    if reason=="COMPILE_LIMIT" then return T("暂不可施法：超过载荷层数或编译安全限制") end
    if reason=="DUPLICATE_CARD" then return T("暂不可施法：卡牌内部编号重复") end
    if reason=="INVALID_DECK" then return T("暂不可施法：抽牌状态异常") end
    if reason=="BROKEN" then return T("法杖破损：用 5 份奥术粉尘修复") end
    return T("暂不可施法：法杖尚未就绪")
end
return M
