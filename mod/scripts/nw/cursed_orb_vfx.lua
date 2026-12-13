return require("nw/flight_vfx_profile").make("cursed_orb", {
    title="诅咒球", head_length=.78, head_frames=6, impact_life=.16,
    tail={
        name="烟墨咒缕", cols=2, spacing=.29, rate=34, lifetime=.22,
        curve={{0,1.12,.83},{.4,1.06,.69},{.75,.86,.4},{1,.69,0}},
        spawn=function(f,r)
            return {tile=r()<.64 and 0 or 1, x=-.25*f.dx*f.size,z=-.25*f.dz*f.size,
                angle=f.angle,spin=26*(r()-.5)}
        end,
    },
    dust={
        name="咒屑", cols=4, spacing=.64, rate=19, lifetime=.26,
        curve={{0,.35,.95},{.51,.46,.74},{1,.27,0}},
        spawn=function(f,r)
            local side=(r()-.5)*3.8
            return {tile=math.floor(4*r()),vx=-f.dz*side,vz=f.dx*side,vy=r()-.35,spin=180*r()}
        end,
    },
})
