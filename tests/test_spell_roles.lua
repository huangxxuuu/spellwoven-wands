local Def=require("nw/definitions").spells
local Compiler=require("nw/compiler")
local Hits=require("nw/expanded_hits")
local Effects=require("nw/spell_effects")
local function near(x,y) assert(math.abs(x-y)<1e-6,x.." ~= "..y) end
local function cast(...)
    local w=require("nw/generator").starter()
    w.stats.mana_max=500;w.stats.recharge=1;w.stats.cast_delay=1;w.cards={}
    for i,id in ipairs({...}) do w.cards[i]={spell_id=id,card_uid=tostring(i)} end
    w.runtime=Compiler.initial(w.cards,w.stats,1)
    local plan=assert(Compiler.compile(w))
    return plan.blocks[1].projectiles[1],plan
end
for _,d in ipairs(require("nw/expansion")) do
    if d.kind=="field" or d.kind=="projectile" then
        local _,plan=cast(d.id,"spark")
        near(plan.next_state.remaining_cast,1+d.delay)
        local _,single=cast(d.id)
        near(single.next_state.remaining_recharge,1+(d.recharge or 0))
    end
end
for _,base in ipairs({"fire","frost","arrow","spark","heavy","scatter"}) do
    for _,suffix in ipairs({"_timer","_hit"}) do
        local p=cast(base..suffix,"spark")
        local b=Def[base]
        assert(p.damage==b.damage and p.speed==b.speed and p.lifetime==b.lifetime and p.payload)
        if base=="frost" then assert(p.flags.pierce.hits==2 and p.freeze==.55) end
        if base=="heavy" then assert(p.flags.knockback.distance==.85 and p.hit_radius==.26) end
    end
end
local function reach(id) return Def[id].speed*Def[id].lifetime end
assert(reach("scatter")<reach("spark") and reach("spark")<reach("arrow"))
assert(Def.scatter.damage*Def.scatter.count>Def.arrow.damage and Def.heavy.damage>Def.scatter.damage*Def.scatter.count)
assert(Def.fire.damage<Def.spark.damage and Def.fire.damage+Def.fire.burn_ticks*Def.fire.burn_damage>Def.arrow.damage)
local amount
Effects.direct=function(_,_,p) amount=p.damage end
local enemy={IsValid=function() return true end,components={}}
local function at(p,t)
    amount=0
    Hits.impact({p=p,age=t},enemy,0,0)
    return amount
end
local p=cast("damage_up","grow_orb")
near(at(p,0),25);near(at(p,.5),40);near(at(p,1.5),56)
near(at(require("nw/cast_templates").resolver()(p,.6,false),1),33.6)
near(at(cast("harmless","grow_orb"),1),0)
near(at({id="grow_orb",damage=12,flags={}},1),26)
print("Spell roles, expansion timings, carrier inheritance, flat bonuses and saved growth curves")
