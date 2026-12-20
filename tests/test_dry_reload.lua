local Compiler=require("nw/compiler")
local Copy=require("nw/util").copy
local w=require("nw/generator").starter()
w.stats.capacity=4
w.stats.mana_max=80
w.stats.shuffle=false
w.stats.draw_count=1
w.cards={}
for i,id in ipairs({"spark","repeat_3","pierce_all","spark"}) do
    w.cards[i]={card_uid=tostring(i),spell_id=id}
end
w.runtime=Compiler.initial(w.cards,w.stats,17)
local first=assert(Compiler.compile(w))
assert(first.projectile_count==1 and not first.recharged)
w.runtime=first.next_state
local r=w.runtime
r.mana=79.9
r.reload_delta=.75
local dry=assert(Compiler.compile(w))
assert(dry.projectile_count==0 and dry.next_afford==80 and dry.recharged)
assert(r.mana==79.9 and r.deck[1]=="2" and r.discard[1]=="1")
r.mana=80
local seed=r.rng_state
for i=1,2 do
    local recovered=assert(Compiler.compile(w))
    assert(recovered.projectile_count==1 and recovered.mana_spent==5)
    assert(recovered.mana_required==5 and recovered.ready_min_mana==80)
    assert(#recovered.trace==1 and recovered.trace[1].card=="1","dry modifiers leaked into the journal")
    local after=recovered.next_state
    assert(after.mana==75 and after.deck[1]=="2" and #after.discard==1)
    assert(after.remaining_recharge==w.stats.recharge+.75 and recovered.cooldown==after.remaining_recharge)
    assert(after.reload_delta==require("nw/definitions").spells.spark.recharge)
    assert(r.mana==80 and r.reload_delta==.75 and r.rng_state==seed and #r.deck==3)
end

-- Shuffle from the original RNG exactly once. Even an external catalog must
-- exclude its own passive slots from the freshly constructed deck.
local definitions={spark=Copy(require("nw/definitions").spells.spark),
    rest={kind="passive",mana=0,delay=0},
    dear={kind="projectile",mana=81,delay=0,speed=10,lifetime=1}}
w.cards={{card_uid="s",spell_id="spark"},{card_uid="p",spell_id="rest"},
    {card_uid="d",spell_id="dear"},false}
w.stats.shuffle=true
r.deck,r.discard={"d"},{"s"}
r.rng_state=100000
local fresh=Compiler.initial(w.cards,w.stats,r.rng_state,definitions)
local retry=assert(Compiler.compile(w,definitions))
assert(retry.projectile_count==1 and retry.mana_spent==5)
assert(retry.next_state.rng_state==fresh.rng_state and #retry.next_state.deck==1)
assert(r.rng_state==100000 and r.deck[1]=="d" and r.discard[1]=="s")
r.rng_state=7713 -- the fresh draw now sees the expensive card first
local limited,why=Compiler.compile(w,definitions,{steps=1})
assert(not limited and why=="COMPILE_LIMIT","retry ignored the caller's compile limit")
definitions.spark.mana=81
local still_dry=assert(Compiler.compile(w,definitions))
assert(still_dry.projectile_count==0 and not still_dry.ready_min_mana and #still_dry.trace==1)
r.deck,r.discard={"s","d"},{}
local no_round=assert(Compiler.compile(w,definitions))
assert(no_round.projectile_count==0 and not no_round.ready_min_mana)
print("dry reload: bounded recovery, true cost, deferred recharge, shuffle, external catalog and limits")
