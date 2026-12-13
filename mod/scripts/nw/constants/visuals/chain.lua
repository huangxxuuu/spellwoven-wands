-- Screen-plane measurements in world units, with actual server endpoints.
-- The bank has a 345 px chord and two alternate spans for single short / long
-- hops. Only the drawing size responds to modifiers, never the landing point.
return {
    bank="nw_chain_arc", directions=256, pixels_per_unit=150, chord_pixels=345,
    section=345/150, frame=1/30, camera_pitch=35,
    -- Two world units reduce rounding noise at low-resolution zoom levels.
    ruler=2,
    flash=.132, contact=.19, flare_life=.133,
    echo_start=.10, echo_life=.32, echo_fade=.21,
    ground_life=.88, ground_fade=.22, ground_offset=.025,
    sparks_life=.17, filament_life=.205, fleck_life=.253,
    -- The strongest point is always the new landing, even on the fourth hop.
    brightness={1,.99,.97,.95},
    -- The autumn daytime colour cube strongly desaturates pale violet.
    -- Keep a lighter white-purple core and a bluer, lower-value thread.
    tint={
        bolt={.89,.78,1},echo={.70,.49,1},hook={.82,.93,1},seam={.77,.57,1},
    },
    autumn_tint={
        bolt={.73,.53,1},echo={.48,.27,1},hook={.68,.85,1},seam={.61,.35,1},
    },
    echo_blue=.16,glow_colour={.86,.63,1},
    order={arc=4,hook=4,seam=3,echo=2,shock=6,scorch=-1,sparks=7,filament=5,fleck=5},
    reserve={scorch=1,echo=1,seam=3,sparks=4,filament=6,fleck=8},
    glow_texture="fx/nw_chain_glow.tex", glow_shader="shaders/vfx_particle_add.ksh",
}
