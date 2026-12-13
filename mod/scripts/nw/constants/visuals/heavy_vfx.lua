-- Tip-to-tip diameter ~165 drawing units / 150 per world unit. At the card's
-- usual 8 units/s a .30 s puff trails by ~2.2 diameters before it disappears.
local PPU = require("nw/constants/visuals/fx_layout").pixels_per_unit
local function colour(t, r,g,b, alpha)
    return {t,{r/255,g/255,b/255,alpha}}
end
local function size(t, width, pixels, stretch)
    local k = width*PPU/pixels
    return {t,{k,k*(stretch or 1)}}
end

local C = {
    bank="nw_heavy_orb", prefab="nw_heavy_emitter", prefix="nw_heavy",
    head_width=1.10, period=1.2, thresholds=require("nw/constants/visuals/flight_stages").heavy,
    interpolation_slack=.1, max_sample_frames=6,
    shake={radius=20, duration=.12, speed=.03, scale=.11, cooldown=.65},
    impact_life=6/30, burst_delay=2/30, ring_life=11/30,
    -- First two frames compress the shell. Later fractures release more debris.
    burst_strength={.85,1,1.15},
    ash={
        name="暗灰短烟", texture="fx/smoke.tex", shader="shaders/vfx_particle.ksh",
        uv_cols=4, spacing=.265, rate=49, lifetime=.39, particles=36, radius=19,
        drag=.19, spin=28, sort_offset=-3, flight_fraction=.79, burst_count=9,
        colour={
            colour(0,37,23,48,.34), colour(.14,30,22,38,.64),
            colour(.49,38,30,46,.48), colour(.78,54,44,60,.23), colour(1,61,50,65,0),
        },
        scale={size(0,.43,64), size(.31,.68,64), size(.8,.83,64), size(1,.91,64)},
    },
    chip={name="坠落岩屑", spacing=.79, rate=15, lifetime=.41, particles=22,
        gravity=21, sort_offset=1, anim="rock1", clip_time=.6, burst_count=10, burst_lifetime=.54},
    echo={name="贴身残影", spacing=.47, rate=24, lifetime=.16, particles=6,
        anim="fly1", clip_time=1.2},
    ember={
        name="冷却余烬", texture="fx/pixel.tex", shader="shaders/vfx_particle_add.ksh",
        uv_cols=1, spacing=.64, rate=20, lifetime=.29, particles=22, radius=15,
        drag=.045, spin=-72, sort_offset=-1, flight_fraction=.91, burst_count=16,
        colour={
            colour(0,255,210,245,.94), colour(.19,219,127,211,.86),
            colour(.55,135,67,176,.64), colour(.83,88,42,114,.36), colour(1,63,31,80,0),
        },
        scale={size(0,.058,16,.69), size(.28,.063,16,.68), size(1,.022,16,.73)},
    },
}
return C
