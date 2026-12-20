return {
    compile_min_steps=128,compile_min_nodes=32,compile_card_factor=2,
    -- Includes delayed payloads. Cheap compact repeats must stay bounded
    -- even for actions that never occupy a live projectile slot.
    instant_actions=1024,
    max_speed=95,min_speed=2,min_lifetime=.1,min_size=.1,max_damage=200,max_pitch=12,min_motor_scale=.001,
}
