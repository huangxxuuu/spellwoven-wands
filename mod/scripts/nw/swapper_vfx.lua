return require("nw/flight_vfx_profile").make("swapper", {
    title="换位弹", head_length=.48, head_frames=8, impact_life=.13,
    tail={
        name="微光细丝", cols=2, spacing=.4, rate=39, lifetime=.13,
        curve={{0,1.18,.62},{.51,1.08,.36},{1,.89,0}},
        spawn=function(f,r)
            return {tile=r()<.65 and 0 or 1,angle=f.angle,x=-.35*f.dx*f.size,z=-.35*f.dz*f.size}
        end,
    },
    dust={
        name="淡蓝星尘", cols=4, spacing=.89, rate=18, lifetime=.25,
        curve={{0,.34,.92},{.55,.31,.72},{1,.18,0}},
        spawn=function(f,r)
            local side=(r()-.5)*.21*f.size
            return {tile=math.floor(4*r()),x=-f.dz*side,z=f.dx*side,vy=.16+r()*.36}
        end,
    },
})
