local C=require("nw/compiler")
local D=require("nw/definitions")
local M=require("nw/constants/modifiers")
local Multi=require("nw/constants/multicast")
local function wand(ids)
    local w=require("nw/generator").starter()
    w.stats.mana_max,w.stats.cast_delay,w.stats.recharge=1000,1,1
    w.cards={}
    for i,id in ipairs(ids) do w.cards[i]={spell_id=id,card_uid=tostring(i)} end
    w.runtime=C.initial(w.cards,w.stats,1)
    return w
end
local function close(a,b,id)
    assert(math.abs(a-b)<1e-8,id..": "..a.." vs "..b)
end

-- Check the registered definitions as compiled, including nonzero expansion delays.
local n=0
local spark=D.spells.spark
for _,id in ipairs(D.order) do
    local d=D.spells[id]
    if d.kind=="multicast" or d.kind=="modifier" and not d.pitch_shift then
        local spec=assert(d.select_target and M.selector or M.cards[id] or Multi.cards[id],id)
        local ids,lanes={id},spec.draws or 1
        for i=1,lanes do ids[#ids+1]="spark" end
        if spec.imprint then ids[#ids+1]="spark" end
        local plan=assert(C.compile(wand(ids)))
        local root=plan.blocks[1].projectiles
        assert(plan.recharged and #root==lanes,id)
        assert(plan.mana_spent==spec.mana+(#ids-1)*5,id)
        close(plan.next_state.remaining_cast,1+(spec.delay or 0)+lanes*spark.delay,id)
        close(plan.next_state.remaining_recharge,1+(spec.recharge or 0)+(#ids-1)*spark.recharge,id)
        if spec.fan then
            for i,angle in ipairs(spec.fan) do assert(root[i].formation==angle,id) end
        end
        if d.select_target then assert(root[1].flags.targets[d.select_target],id) end
        if spec.imprint then assert(root[1].event==spec.imprint and root[1].payload==2,id) end
        n=n+1
    end
end
assert(n==62,n)

-- Repeat four trades per-shot strength for extra coverage between two and three.
local previous_damage,previous_mana=0,0
for _,id in ipairs({"repeat_2","repeat_4","repeat_3"}) do
    local p=assert(C.compile(wand({id,"spark"})))
    local b=p.blocks[1]
    local damage=p.projectile_count*b.projectiles[1].damage*(b.copy_damage or 1)
    assert(damage>previous_damage and p.mana_spent>previous_mana,id)
    previous_damage,previous_mana=damage,p.mana_spent
end
local nested=wand({"repeat_4","spark_hit","repeat_4","spark"})
local failed,reason=C.compile(nested,nil,{projectiles=19})
assert(not failed and reason=="PROJECTILE_LIMIT" and #nested.runtime.deck==4 and nested.runtime.mana==1000)
local p=assert(C.compile(nested,nil,{projectiles=20}))
assert(p.projectile_count==20 and p.mana_spent==86)
-- The payload adds reload cost, but its cast delay belongs to its own block.
close(p.next_state.remaining_cast,1+.35+D.spells.spark_hit.delay,"cast")
close(p.next_state.remaining_recharge,1+.24*2+D.spells.spark_hit.recharge+spark.recharge,"recharge")
local heavy=assert(C.compile(wand({"heavy_shot","spark"}))).blocks[1].projectiles[1]
assert(heavy.damage==36 and heavy.speed==spark.speed*.65)
assert(M.effects.crit.chance==.20 and M.effects.crit.multiplier==1.5)
assert(M.effects.melee_mark.duration==3 and M.effects.halo.radius==3)
assert(M.cards.twin_arc.effect_damage==5 and M.cards.side_embers.effect_damage==5)
print("modifier balance: 62 cards, root and payload timing, repeat efficiency and nested limits")
