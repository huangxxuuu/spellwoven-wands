-- Costs apply after a weapon is inscribed. Native damage, work credit,
-- secondary effects and explicit cooldown floors keep their own rules.
return {
    -- Utility and harvest. Tough work, multi-action and full-credit tools
    -- trade throughput for more mana or a longer deck recharge.
    shovel={mana=4,delay=.03,recharge=0},
    goldenshovel={mana=5,delay=0,recharge=-.02},
    fumaroleshovel={mana=4,delay=.06,recharge=-.02},
    shovel_lunarplant={mana=10,delay=.04,recharge=.02},
    hammer={mana=5,delay=.07,recharge=.02},
    fumarolehammer={mana=6,delay=.03,recharge=.01},
    pickaxe={mana=7,delay=.06,recharge=.01},
    goldenpickaxe={mana=8,delay=.02,recharge=0},
    goldenaxe={mana=8,delay=.02,recharge=0},
    fumarolepickaxe={mana=10,delay=.06,recharge=.03},
    fumaroleaxe={mana=10,delay=.06,recharge=.03},
    moonglassaxe={mana=14,delay=.07,recharge=.04},
    multitool_axe_pickaxe={mana=17,delay=.10,recharge=.06},
    pickaxe_lunarplant={mana=19,delay=.09,recharge=.07},
    shadow_battleaxe={mana=20,delay=.10,recharge=.08},
    farm_hoe={mana=4,delay=.04,recharge=0},
    voidcloth_scythe={mana=18,delay=.15,recharge=.15},
    fishingrod={mana=8,delay=.12,recharge=.06},
    oceanfishingrod={mana=10,delay=.14,recharge=.08},
    chum={mana=3,recharge=0}, -- dedicated bait delay in engraved_special

    -- A wider sweep or a stronger shove never adds damage to pillows.
    handpillow_petals={mana=2,delay=0,recharge=0},
    handpillow_kelp={mana=3,delay=.02,recharge=0},
    handpillow_beefalowool={mana=4,delay=.04,recharge=.01},
    handpillow_steelwool={mana=5,delay=.06,recharge=.02},
    propsign={mana=7,delay=.08,recharge=.06},

    -- Price on-hit effects per sweep, including life drain and tentacle rolls
    -- on each eligible target. Held-item drains do not persist between casts.
    fence_rotator={mana=9,delay=.06,recharge=.02},
    torch={mana=7,delay=.03,recharge=0},
    nightstick={mana=15,delay=.06,recharge=.04},
    tentaclespike={mana=15,delay=.07,recharge=.03},
    batbat={mana=25,delay=.12,recharge=.09},
    ruins_bat={mana=24,delay=.14,recharge=.10},
    hambat={mana=23,delay=.17,recharge=.12},
    sword_lunarplant={mana=25,delay=.12,recharge=.09},
    nightsword={mana=24,delay=.02,recharge=0},

    -- Narrow attacks: reach and wet/planar bonuses matter separately.
    spear_wathgrithr={mana=11,delay=.03,recharge=0},
    spear_wathgrithr_lightning={mana=21,delay=.06,recharge=.06},
    spear_wathgrithr_lightning_charged={mana=29,delay=.09,recharge=.10},
    bullkelp_root={mana=8,delay=.08,recharge=.02},
    whip={mana=12,delay=.06,recharge=.03},
    pocketwatch_weapon={mana=29,delay=.16,recharge=.14},

    -- Flight hits and the native landing attack can overlap. The temporary
    -- heated bell vanishes on landing, so carrying it grants no lasting heat.
    dumbbell={mana=11,delay=.08,recharge=.04},
    dumbbell_heat={mana=11,delay=.08,recharge=.04},
    dumbbell_golden={mana=16,delay=.11,recharge=.07},
    dumbbell_marble={mana=20,delay=.14,recharge=.10},
    dumbbell_gem={mana=24,delay=.17,recharge=.13},
    dumbbell_redgem={mana=28,delay=.20,recharge=.16},
    dumbbell_bluegem={mana=31,delay=.22,recharge=.18},
    lighter={mana=12,delay=.10,recharge=.08},

    -- Native spells, movement and defence. The stars retain their
    -- independent 240/60 second cooldowns, including in payloads.
    minifan={mana=3,delay=-.04,recharge=-.03},
    voidcloth_boomerang={mana=18,delay=.09,recharge=.06},
    yoth_lance={mana=30,delay=.19,recharge=.16},
    shieldofterror={mana=22,delay=.18,recharge=.16},
    trident={mana=36,delay=.27,recharge=.25},
    orangestaff={mana=18,delay=.14,recharge=.12},
    firestaff={mana=8,delay=.05,recharge=.03},
    icestaff={mana=10,delay=.07,recharge=.04},
    staff_lunarplant={mana=23,delay=.13,recharge=.12},
    staff_tornado={mana=30,delay=.26,recharge=.24},
    yellowstaff={mana=12,delay=0,recharge=0},
    opalstaff={mana=16,delay=0,recharge=0},
}
