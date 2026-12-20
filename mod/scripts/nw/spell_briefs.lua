local Locale=require("nw/locale")
local Def=require("nw/definitions")
local arsenal=require("nw/arsenal")
local M={}
local text={
cursed_orb={"命中后在目标头顶留下厄运印记，用另一枚伤害弹引爆。","Marks the target overhead. Hit it with another damaging shot to detonate the mark."},
swapper={"与命中的可移动目标换位，同一世界内不限距离。","Swap with a mobile target on hit at any distance within the same world."},
freeze_field={"连续三次灭火降温，海面保持原状。","Extinguishes fires and chills targets in three pulses without freezing the sea."},
death_cross={"十字爆发默认也会伤及自己和其他玩家，可用目标选择卡限定命中类别。","The cross can hit you and other players. Use target selectors to restrict who gets hit."},
flashback={"标记脚下或触发点。多个标记可共存，到时分别将你送回。","Mark your feet or a trigger point. Each mark returns you to its location when its own timer expires."},
torch={"被动。完好法杖在手中、地上或水面都会发光，收起后熄灭。","Passive. An intact wand lights up in your hand, on the ground or on water. Storing it turns the light off."},
tiny_ghost={"被动。小幽灵在身边环绕，受伤后发射飞弹反击。","Passive. A little ghost circles you and fires a spirit bolt when you take damage."},
fire_trail={"弹体沿途留下火迹，接触时造成火伤，持续接触会反复受伤，并点燃可燃目标。","Leaves a fire trail that deals fire damage on contact and repeatedly while targets stay in it. Flammable targets ignite after sustained contact."},
water_trail={"弹体沿途留下水迹，接触时及持续覆盖期间为可受潮目标和农田补水。农田上同一弹体的重叠水迹只计一份，不同弹体可叠加浇灌。","Leaves a water trail that wets eligible targets and waters farm soil on contact and repeatedly while covered. Overlapping trails from the same projectile water soil once per interval. Watering from different projectiles stacks."},
lightning_trail={"弹体沿途留下电迹，接触时触发无伤电击，持续接触会反复触发。","Leaves an electric trail that shocks eligible targets without damage on contact and repeatedly while they stay in it."},
dark={"沿途留下短暂黑雾，使生物恐惧或目盲；暗影生物加速，玩家不受影响。生物（含巨兽）脱离影响后短暂免疫。","Leaves brief fog that frightens or blinds creatures, speeds up shadow creatures, and does not affect players. Creatures, including bosses, gain brief immunity after the effects end."},
pitch_octave_up={"将同组乐器音升高一个八度；升降先抵消，最终最多升降一个八度。","Raises this group's notes by an octave; shifts cancel before clamping to one octave up or down."},
pitch_octave_down={"将同组乐器音降低一个八度；升降先抵消，最终最多升降一个八度。","Lowers this group's notes by an octave; shifts cancel before clamping to one octave up or down."},
pitch_semitone_up={"将同组乐器音升高一个半音；升降先抵消，最终最多升降一个八度。","Raises this group's notes by a semitone; shifts cancel before clamping to one octave up or down."},
pitch_semitone_down={"将同组乐器音降低一个半音；升降先抵消，最终最多升降一个八度。","Lowers this group's notes by a semitone; shifts cancel before clamping to one octave up or down."},
spark={"发射一枚轻型魔法火花。","Fires a light magical spark."},
arrow={"发射一枚快速而精准的魔法箭。","Fires a fast, accurate magic arrow."},
heavy={"缓慢的大型能量球，命中时击退普通敌人。","A large, slow orb that knocks ordinary enemies back."},
scatter={"扇形发射一簇散弹，每枚独立命中并触发载荷。","Fires a fan of pellets, each with its own hits and triggers."},
fire={"发射炽热的火焰弹，蒸干并点燃目标。","Fires a fiery bolt that dries and ignites its target."},
frost={"冰棱穿透目标，每次命中都能降温灭火。","A piercing shard that chills and extinguishes on each hit."},
speed_up={"提高投射物初速度，也能推动静止法术。乐器改为半拍，与减速按数量抵消，只保留半拍、一拍、两拍。","Increases launch speed and sets stationary spells in motion. Instruments use half a beat; Speed Up and Slow Down cancel by count, leaving half, one or two beats."},
speed_down={"降低投射物速度并延长飞行时间。乐器改为两拍，与加速按数量抵消，只保留半拍、一拍、两拍。","Slows projectiles and extends flight time. Instruments use two beats; Speed Up and Slow Down cancel by count, leaving half, one or two beats."},
damage_up={"提高投射物和攻击法术的伤害。","Increases projectile and attack spell damage."},
precision={"降低投射物的散射。","Reduces projectile spread."},
sine={"使投射物沿波浪形弹道飞行。","Makes projectiles travel in a wave."},
spiral={"使投射物沿螺旋形弹道飞行。","Makes projectiles travel in a spiral."},
homing={"给予投射物向附近目标方向的加速度。","Accelerates projectiles toward nearby targets."},
near_homing={"给予投射物向近距离目标方向的强劲加速度。","Strongly accelerates projectiles toward targets at short range."},
homing_rotate={"使投射物转向附近目标，不增加速度。","Turns projectiles toward nearby targets without adding speed."},
bounce={"使投射物撞墙后反弹。","Makes projectiles bounce off walls."},
pierce={"使投射物穿过目标并继续造成命中。","Lets projectiles pass through targets and keep hitting."},
pierce_all={"使投射物持续穿透目标。","Lets projectiles keep piercing targets."},
phase_wall={"使投射物穿过墙体，不触发撞墙效果。","Lets projectiles pass through walls without a wall impact."},
explosion={"使法术命中时爆炸，伤及周围敌友并点燃物体，不直接摧毁建筑、船和码头。","Makes spell impacts explode, harming friend and foe and igniting objects without directly demolishing structures, boats or docks."},
gunpowder={"放下一堆燃烧的火药。可受移动修饰影响，寿命修饰改变引线时长；被扑灭则消失。","Places burning gunpowder. Movement modifiers affect it; lifetime modifiers change its fuse. Vanishes if extinguished."},
chain={"释放在附近目标之间跳跃的闪电；雨中潮湿时可能反噬。","Releases lightning that jumps between nearby targets; it may backfire when you are wet in the rain."},
knockback={"使法术命中时击退目标。","Adds knockback to spell impacts."},
leech={"将部分造成的伤害转化为施法者的生命。","Restores the caster's health from a portion of damage dealt."},
light={"使投射物发光，并在消失处留下短暂余光。","Makes projectiles shine and leave a brief afterglow."},
double={"同时施放后续的一对法术。","Casts the next pair of spells together."},
triple={"同时施放后续的一组三个法术。","Casts the next three spells together."},
thrust={"向前刺出一柄长矛。","Thrusts a spear forward."},
slash={"挥出扇形斩击，对暗影阵营造成额外伤害。","Sweeps an arc for extra damage against shadow-aligned targets."},
whirl={"旋斧绕柄下端水平扫过一圈，攻击并砍伐周围目标。","Sweeps an axe around its lower grip, striking and chopping nearby targets."},
orbit={"使投射物环绕施法者飞行。","Makes projectiles orbit the caster."},
imprint_hit={"为下一枚普通投射物或连锁闪电添加碰撞载荷。","Adds an impact-triggered payload to the next ordinary projectile or Chain Lightning."},
imprint_timer={"为下一枚普通投射物添加定时载荷。","Adds a timed payload to the next ordinary projectile."},
heal_ally={"使投射物接触受伤的友方时为其治疗。","Lets projectiles heal wounded allies on contact."},
mana_reduce={"降低本次施法的法力消耗。","Reduces the mana cost of the cast."},
recharge_down={"缩短法杖的施放间隔与充能时间。","Reduces cast delay and wand recharge time."},
repeat_2={"复制本组法术，使其成对释放。","Duplicates this spell group."},
repeat_3={"将本组法术复制成三份释放。","Casts three copies of this spell group."},
repeat_4={"释放更多本组法术的副本，但每份威力降低。","Casts more copies of this spell group at reduced power."},
spore_sentry={"种下一株短暂存在、自动攻击附近目标的荚刺哨株。","Plants a temporary thorn sentry that attacks nearby targets."},
vital_ring={"生成一片短暂恢复生命的区域。","Creates a temporary healing area."},
heavy_shot={"增强投射物伤害，但降低速度并增加散射。","Makes projectiles stronger, slower and less accurate."},
giant_shot={"放大法术的外观和实际作用范围，不直接增加伤害。","Enlarges spells and their effective areas without directly increasing damage."},
shrink_shot={"缩小法术的外观和实际作用范围，不降低伤害。","Shrinks spells and their effective areas without reducing damage."},
trident_cast={"将后续法术向前方呈扇形分开施放。","Casts the following spells in a forward fan."},
short_life={"缩短投射物与有限场地法术的存在时间，也缩短火药引线。","Shortens projectile and finite field lifetimes, including star duration and gunpowder fuses."},
gust={"发射推开目标的气流，也能推动载荷卵而不击破它。","Fires a gust that pushes targets and moves payload eggs without breaking them."},
spore_ball={"孢球越鼓，爆炸伤害越高。小心炸到自己。","The spore ball deals more damage as it swells. Stay clear of its blast."},
flint_lance={"投出能够穿透目标的燧晶长枪。","Throws a flint lance that pierces targets."},
crystal_mine={"放置感应附近目标后引爆的晶雷。","Places a crystal mine that detonates when targets approach."},
sleep_crystal={"放置可受击引爆、也可用晶雷引爆令启动的晶体。","Places a crystal that detonates when attacked or activated by Detonate Crystals."},
slime={"发射黏液，黏滞命中的目标。","Fires slime that slows its target."},
grow_orb={"光球在飞行中逐渐变大，每次蓄势都会提速并增加伤害。","Fires a growing orb that gains speed and damage at each charge stage."},
heal_bolt={"发射为命中目标恢复生命的治疗弹。","Fires a bolt that heals its target."},
star_vortex={"发射分裂成旋转弹群的星旋。","Fires a star vortex made of swirling projectiles."},
moon_fall={"在指定地点召唤延迟落下的月石。","Calls down a moon rock after a brief delay."},
bog_whip={"从释放点向前挥出触手鞭击。","Lashes a tentacle forward from the release point."},
detonate={"引爆指定地点附近所有近感晶雷和休眠晶体，不区分释放者。","Detonates all proximity mines and dormant crystals near the selected point, regardless of caster."},
bee_swarm={"召唤短暂袭击附近目标的蜂群。","Summons a swarm that briefly attacks nearby targets."},
delay_seal={"留下符印，稍后从符印处释放载荷法术。","Leaves a seal that releases its payload after a delay."},
rain_cloud={"召唤局部雨云，浸湿附近目标并灭火。","Summons a rain cloud that wets nearby targets and extinguishes fires."},
guard_ring={"召唤环绕自身、抵消敌方投射物的护盾。","Summons orbiting shields that block incoming enemy projectiles."},
wild_charge={"缩短充能时间，但增加投射物散射。","Reduces recharge time at the cost of greater spread."},
long_life={"延长投射物与有限场地法术的存在时间，也延长火药引线。","Extends projectile and finite field lifetimes, including star duration and gunpowder fuses."},
reverse_path={"使投射物飞行一段时间后掉头。","Makes projectiles reverse direction after a short flight."},
return_path={"使投射物飞出后转向施法者返航。","Makes projectiles turn back toward the caster."},
light_shot={"使投射物更快、更精准，但降低伤害。","Makes projectiles faster and more accurate, but weaker."},
accelerate={"使投射物在飞行中逐渐加速。","Makes projectiles accelerate during flight."},
chill_touch={"使法术命中时附带寒冷。","Adds chilling power to spell impacts."},
wet_weak={"提高法术对潮湿目标造成的伤害。","Increases spell damage against wet targets."},
melee_mark={"使命中的目标更易受到接下来的近战攻击。","Marks targets to take more damage from the next melee strike."},
wild_double={"同时施放后续的一对法术，但增加散射。","Casts the next pair of spells together with greater spread."},
two_way={"将后续法术分别向前后施放。","Casts following spells forward and backward."},
note_a={"发出短鸣，为命中的目标留下回声标记。","Fires a short note that marks its target for an echo."},
note_c={"发出应答声波，引发短鸣标记的回声伤害。","Fires a responding note that triggers an echo on marked targets."},
glass_disc={"发射能够穿透目标并折返的月玻璃飞刃。","Fires a piercing moon-glass blade that turns back."},
land_hook={"发射抓钩，将施法者牵引向陆地落点。","Fires a hook that pulls the caster toward its land destination."},
tri_electric={"发射一簇带有电击效果的魔法球。","Fires a cluster of electrified magic orbs."},
end_beam={"发射贯穿光束，留下间隔伤害的紫色光带，光带残留期间终点会持续爆炸并可能伤到自己。","A lingering, piercing purple beam whose tip keeps bursting while the trail remains. Stay clear of the blasts."},
deer_decoy={"召唤吸引附近敌人的灵鹿，结束时旋身消散并造成轻微伤害。","Summons a spirit deer that draws nearby enemies, then spins and fades with a gentle hit."},
payload_egg={"留下储存载荷的空心卵。被攻击打破后释放法术，归击破者施放。","Leaves an egg containing a payload. Breaking it releases the spells under the breaker's ownership."},
fireflies={"召唤萤虫环绕身边，发出柔光，各自出击一次。","Summons fireflies that circle you with a soft glow. Each strikes once."},
shock_ring={"生成电环，外圈接触即电击，环内定时放电。","Creates a ring that shocks on contact and pulses inward at intervals."},
storm_cloud={"召唤向附近目标落雷的局部雷云。","Summons a local storm cloud that strikes nearby targets."},
vortex={"生成将附近目标拉向中心的漩涡。","Creates a vortex that pulls nearby targets inward."},
harmless={"移除投射物的直接伤害，但保留其载荷。","Removes a projectile's direct damage while retaining its payload."},
searing_halo={"持续对附近目标造成火焰伤害，不点燃目标。","Deals periodic fire damage to nearby targets without igniting them."},
twin_arc={"用持续电弧连接同批投射物或同批场地，反复造成电伤。","Sustained arcs link pairs of projectiles or pairs of fields from the same batch, dealing repeated electric damage."},
side_embers={"使飞行中的投射物向两侧发射余烬。","Makes flying projectiles emit embers to either side."},
crit_rune={"提高法术造成暴击的机会。","Increases the chance of a critical spell hit."},
cast_four={"同时施放后续的一组四个法术。","Casts the next four spells together."},
hex_cast={"将后续法术向周围各个方向展开施放。","Spreads the following spells around the caster."},
}
local tools={NET={"捕捉","catch creatures"},CHOP={"砍伐","chop"},DIG={"挖掘","dig"},MINE={"采矿","mine"},HAMMER={"锤击","hammer"},SCYTHE={"采收","harvest"},TILL={"翻土","till soil"},TERRAFORM={"铲起地皮","remove turf"}}
local weapons={
batbat={"扇形挥击，受伤时可消耗理智从每个合格目标汲取生命。","Sweeps an arc. While wounded, spend sanity to drain health from each eligible target."},
nightsword={"快速挥剑，持杖时没有暗夜剑的持续理智损耗。","Swings quickly without the Dark Sword's ongoing sanity drain."},
ruins_bat={"扇形挥击，每个命中目标都有机会召出暗影触手。","Sweeps an arc. Each target hit can summon a shadow tentacle."},
whip={"向前鞭击，有概率让附近的部分生物丢失攻击目标。","Lashes forward and may make nearby creatures lose their targets."},
moonglassaxe={"挥斧砍树，对暗影阵营造成额外伤害。","Chops trees and deals extra damage to shadow-aligned targets."},
dumbbell_redgem={"贯穿沿途目标，落地时范围攻击并撒出火焰。","Pierces targets, strikes an area and scatters flames on landing."},
dumbbell_bluegem={"贯穿沿途目标，落地时范围攻击并施加寒冷。","Pierces targets, then strikes and chills an area on landing."},
lighter={"向施法点抛出旋转的打火机，吸收沿途火焰，命中或落地时烤熟食物并点燃周围物品。","Lobs a spinning lighter toward the cast point, absorbing flames along its path and cooking food and igniting nearby objects on impact or landing."},
oceanfishingrod={"投出鱼钩，将海鱼、漂浮物和海生植物的掉落物拉向岸边或船上。","Casts a hook that reels ocean fish, floating items, and sea plant harvests toward shore or a boat."},
fishingrod={"投出钓竿，从命中的池塘中钓出鱼。","Casts a fishing rod that catches a fish from a pond."},
voidcloth_scythe={"发射旋转的巨大镰刀，持续采收沿途植物。","Fires a large spinning scythe that harvests plants along its path."},
chum={"抛出鱼食，在海面撒下诱鱼的饵屑。","Throws chum that attracts fish on the ocean."},
farm_hoe={"抛出锄头翻土，无法翻土时继续弹跳。","Throws a hoe that tills soil and bounces if it cannot."},
trident={"在陆地或海上引发水爆，造成范围伤害并浸湿周围。","Creates a damaging water blast on land or at sea, wetting the surroundings."},
orangestaff={"发射橙色魔弹，将施法者传送至弹体的落点。","Fires an orange bolt that teleports the caster to its destination."},
voidcloth_boomerang={"投出逐渐变大的阴郁回旋镖，命中后折返。","Throws a growing gloomerang that returns after impact."},
firestaff={"发射能够点燃目标的火魔杖弹。","Fires a fire-staff projectile that ignites targets."},
icestaff={"发射能够灭火和冻结目标的冰魔杖弹。","Fires an ice-staff projectile that extinguishes and chills targets."},
staff_lunarplant={"发射在目标间反弹的亮茄魔杖弹。","Fires a brightshade projectile that bounces between targets."},
staff_tornado={"释放在瞄准点或触发点附近游荡并破坏的龙卷风。","Releases a tornado that roams and destroys near the aim point or trigger point."},
yellowstaff={"召唤提供光亮与温暖的矮星，可被移动修饰推动。","Summons a dwarf star that provides light and warmth and can be moved by modifiers."},
opalstaff={"召唤散发清冷光芒的月光球，可被移动修饰推动。","Summons a chilling lunar light that can be moved by modifiers."},
shieldofterror={"召唤环绕自身、替自己挡下伤害的恐怖盾牌。","Summons an orbiting terror shield that absorbs incoming damage."},
minifan={"发射旋转的扇叶。","Fires a spinning fan blade."},
yoth_lance={"射出能够穿透目标的冲锋骑枪。","Fires a charging lance that pierces targets."},
}
local kind={hostile={"敌对生物","hostile creatures"},neutral={"中立生物","neutral creatures"},friendly={"友好生物","friendly creatures"},building={"建筑","structures"},nature={"自然物","natural objects"},players_other={"其他玩家","other players"},self={"自身","the caster"}}
local lyre_note={"奏响琴音，使周围玩家回复理智。","Plays a lyre note that restores nearby players' sanity."}
local echo_note={"发出短鸣，为命中的目标留下回声标记。","Fires a short note that marks its target for an echo."}
local on_hit={"命中时释放载荷法术。"," Releases its payload on impact."}
local on_timer={"飞行片刻后释放载荷法术，每枚弹体独立触发。"," Releases its payload after a brief flight; each projectile triggers independently."}
local dumbbell={"抛出哑铃贯穿沿途目标，落地时再造成范围伤害。","Lobs a dumbbell through targets, then strikes an area on landing."}
local ignite={"能够点燃目标。"," Can ignite targets."}
local electric={"附带电击效果。"," Carries an electric effect."}
local planar={"附带位面伤害。"," Deals planar damage."}
local knockback={"能够击退目标。"," Can knock targets back."}

function M.get(id)
    local lang=Locale.language=="en" and 2 or 1
    local row=text[id]
    if arsenal.notes[id] then
        local summary=row and row[lang] or (arsenal.notes[id].instrument=="kantele"
            and lyre_note[lang]
            or echo_note[lang])
        return summary.."\n"..arsenal.tone_description(id)
    end
    if row then return row[lang] end
    local d=Def.spells[id]
    if d and d.base then
        return M.get(d.base)..(d.event=="hit" and on_hit[lang]
            or on_timer[lang])
    end
    if d and d.select_target then
        return lang==1 and "使本组法术选取"..kind[d.select_target][1].."作为目标。" or "Lets this spell group target "..kind[d.select_target][2].."."
    end
    if d and d.source_weapon then
        local key=d.source_weapon
        if weapons[key] then return weapons[key][lang] end
        if key:find("^dumbbell") then return dumbbell[lang] end
        local actions
        if d.work then
            for _,a in ipairs(d.work) do
                if tools[a] then
                    actions=actions or {}
                    actions[#actions+1]=tools[a][lang]
                end
            end
        end
        local summary=lang==1 and "挥出"..require("nw/spell_info").names[id].."的攻击。" or "Attacks with "..require("nw/spell_info").names[id].."."
        if actions then summary=summary..(lang==1 and "同时可以"..table.concat(actions,"、").."。" or " Can also "..table.concat(actions,", ")..".") end
        if key=="torch" or key=="lighter" then summary=summary..ignite[lang] end
        if d.electric then summary=summary..electric[lang] end
        if d.planar then summary=summary..planar[lang] end
        if d.pillow then summary=summary..knockback[lang] end
        return summary
    end
    error("Missing brief spell description: "..tostring(id))
end
return M
