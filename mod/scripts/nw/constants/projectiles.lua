local Runtime=require("nw/constants/projectile_runtime")
local Casting=require("nw/constants/casting")
local ocarina=require("nw/constants/audio").components.ocarina
local effects={
    grow_orb={growth_duration=1,speed_step=4},
    slime={speed_multiplier=.6,duration=2},
    land_hook={min_distance=.25,max_distance=4,stop_margin=.2},
    end_beam={end_radius=1.5,end_interval=1},
    fire={evaporation_divisor=5,burn_interval=1,burn_time_epsilon=.001,steam_height=.4},
}
local charge=effects.grow_orb.growth_duration
local orb_stages={charge*.5,charge}
local pod_stages={1,2}
local growth_weights={0,15/31,1}
local echo_damage=8

return {
    cards={
        spark={recharge=-0.1,halfangle=3,mana=5,delay=-0.07,damage=18,speed=17.5,lifetime=0.8,count=1},
        arrow={recharge=.02,halfangle=.5,mana=10,delay=.04,damage=24,speed=25,lifetime=1.2,count=1},
        scatter={count=3,angles={-14,0,14},recharge=.08,halfangle=3,mana=12,delay=.03,damage=12,speed=19,lifetime=.54,
            components={lane_spacing=Casting.scatter_offset}},
        heavy={recharge=.2,halfangle=5,mana=22,delay=.19,damage=43,speed=8,lifetime=2,count=1,
            hit_radius=.26,innate={knockback={distance=.85}}},
        fire={burn_damage=5,burn_ticks=4,recharge=.12,halfangle=2.75,mana=13,delay=.1,damage=10,speed=12,lifetime=1.35,count=1,
            components={burn=effects.fire}},
        frost={freeze=.55,recharge=.06,halfangle=1.5,mana=13,delay=.03,damage=8,speed=21,lifetime=.8,count=1,
            innate={pierce={hits=2}},components={pierce_fx=true}},
        -- Plain G did not prime an echo. A hit modifier can still apply its mark.
        ocarina_g={tier=1,speed=14,halfangle=1,lifetime=.45,damage=0,mana=2,delay=.04,
            components={mark_note=ocarina.mark_note,modified_hit_only=true}},
        gust={mana=5,delay=-.06,recharge=-.08,halfangle=2,innate={knockback={distance=2.2}},tier=1,speed=24,lifetime=.35,damage=3,
            components={push_speed=Runtime.collision.egg_impulse_mult}},
        spore_ball={mana=8,delay=.1,recharge=.08,halfangle=3,tier=2,speed=3,lifetime=3,damage=15,growth_damage=31,
            components={prefab="nw_spore_ball_flight",burst_fx="nw_spore_burst_sound",damage_stages={times=pod_stages,weights=growth_weights},burst_on_contact=true,
                end_blast={radius=1,fx="nw_spore_burst_sound",include_contact=true}}},
        flint_lance={mana=21,delay=.14,recharge=.11,halfangle=.75,innate={pierce={hits=3}},tier=2,speed=32,lifetime=.69,damage=19},
        slime={mana=8,delay=-.02,recharge=-.02,halfangle=4,tier=1,speed=10,lifetime=1.25,damage=9,
            components={slow=effects.slime}},
        grow_orb={mana=8,delay=.11,recharge=.15,halfangle=2,tier=2,speed=11,lifetime=1.65,damage=15,growth_damage=31,
            components={damage_stages={times=orb_stages,weights=growth_weights,legacy_growth=14/12},
                speed_growth={stages=orb_stages,step=effects.grow_orb.speed_step},
                radius_growth={rate=Runtime.size.grow_radius,duration=Runtime.size.grow_max_age}}},
        heal_bolt={mana=20,delay=.13,recharge=.25,halfangle=.5,heal=10,tier=1,speed=17,lifetime=.95,damage=0,
            components={center_heal_fx=true}},
        star_vortex={mana=17,delay=.05,recharge=.1,innate={spiral={frequency=1.3,amplitude=.9}},halfangle=1,angles={0,90,180,270},count=4,tier=3,speed=11,lifetime=1.25,damage=11,
            components={share_damage_bonus=true}},
        note_a={mana=2,delay=.04,halfangle=1,tier=1,speed=14,lifetime=.45,damage=0,components=ocarina},
        glass_disc={mana=15,delay=.09,recharge=.02,halfangle=2,innate={pierce={hits=2},returning={}},tier=2,speed=18,lifetime=1.05,damage=27,
            components={pierce_fx=true,reverse_fx=true}},
        land_hook={mana=12,delay=-.04,recharge=.16,halfangle=0,tier=2,speed=30,lifetime=.28,damage=0,
            components={pull_caster=effects.land_hook}},
        tri_electric={mana=20,delay=.14,recharge=.19,halfangle=3,angles={-16,0,16},count=3,tier=3,speed=13,lifetime=.68,damage=8,
            components={electric_hit=true}},
        end_beam={mana=36,delay=.24,recharge=.32,halfangle=.5,end_damage=25,innate={pierce_all={}},tier=3,speed=28,lifetime=.5,damage=10,
            components={prefab="nw_end_beam",beam=true,
                end_blast={radius=effects.end_beam.end_radius,interval=effects.end_beam.end_interval,
                    damage_field="end_damage",fx="nw_end_beam_burst_fx"}}},
        note_c={mana=3,delay=.06,halfangle=1,tier=1,speed=14,lifetime=.45,damage=0,echo_damage=echo_damage,
            components={consume_note=echo_damage}},
    },
    defaults={halfangle=6},
    growth_weights=growth_weights,
    effects=effects,
    engraved={
        lighter={speed=16,lifetime=1.5,damage=17},
        chum={speed=18,lifetime=4,damage=0},
        fishingrod={speed=14,lifetime=1,damage=0},
        oceanfishingrod={speed=16,lifetime=1.3,damage=0},
        trident={speed=16,lifetime=1,damage=0},
        orangestaff={speed=18,lifetime=1.5,damage=0},
        voidcloth_boomerang={speed=15,lifetime=1.3333333333333333,damage=5},
        voidcloth_scythe={speed=10,lifetime=1.6,damage=0},
        farm_hoe={speed=18,lifetime=4,damage=0},
        minifan={speed=15,lifetime=1,damage=5},
        shieldofterror={speed=12,lifetime=5,damage=0},
        yoth_lance={speed=18,lifetime=1,damage=51},
        firestaff={speed=50,lifetime=0.3,damage=0},
        icestaff={speed=50,lifetime=0.3,damage=0},
        staff_lunarplant={speed=15,lifetime=1.6666666666666667,damage=0},
        staff_tornado={speed=10,lifetime=1.6,damage=0},
    },
    engraved_special={dumbbell={speed=15,lifetime=4},chum_delay=10,scythe_hit_radius=1.6,boomerang_planar=5,lance_hits=3,fire_radius=3},
}
