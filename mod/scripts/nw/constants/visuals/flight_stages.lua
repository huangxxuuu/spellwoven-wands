-- Seconds from launch to the second and third visual stages.
local cards = require("nw/constants/projectiles").cards
return {
    heavy = {.25, .60},
    spore_ball = cards.spore_ball.components.damage_stages.times,
    grow_orb = cards.grow_orb.components.damage_stages.times,
}
