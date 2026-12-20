local chain={source_height=.75,ground_height=.05,backfire_chance=.2,
    first_spread_degrees=45,empty_spread_degrees=85,interval=.15}
return {
    cards={
        chain={max_targets=4,radius=6,jump_damage=12,damage=19,mana=24,delay=.16,recharge=.17,
            components={instant="chain",chain=chain,accept_imprint="hit"}},
    },
    chain=chain,
}
