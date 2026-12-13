-- Seconds from launch to the second and third visual stages.
local charge = require("nw/constants/projectiles").effects.grow_orb.growth_duration
return {
    heavy = {.25, .60},
    spore_ball = {1, 2},
    grow_orb = {.5 * charge, charge},
}
