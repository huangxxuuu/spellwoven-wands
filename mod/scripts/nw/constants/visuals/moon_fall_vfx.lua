-- Dimensions below are fractions of the resolved damage radius. The small
-- light streaks are registered in meteor widths in painted_rigs/moon_fall.py.
return {
    pitch=35, angle=55, flame_turn=33.75, travel=3.15, rock_width=.82,
    target={order=1,light=.48},
    countdown={order=2,light=.94},
    flame={order=1,light=.96},
    meteor={order=2,light=.44},
    gleam={order=3,light=1,extra=true},
    crumb={order=1,light=.46,extra=true,reserve=4},
    ember={order=2,light=1,extra=true,reserve=6},
    cracks={order=1,light=.20},
    wave={order=2,light=.80},
    flash={order=4,light=1},
    shard={order=2,light=.42,extra=true},
    dust={order=1,light=.35,extra=true,reserve=5},

    -- Release and lifetime in fractions of the descent, signed side,
    -- visible width and spin in degrees over the piece's own lifetime.
    wake={
        {clip="chip_1", at=.02, life=.53, side= .53, width=.102, spin= 98},
        {clip="chip_3", at=.18, life=.46, side=-.44, width=.067, spin=-74},
        {clip="chip_2", at=.39, life=.53, side= .39, width=.091, spin=-95},
        {clip="chip_4", at=.59, life=.42, side=-.58, width=.063, spin=120},
        {clip="spark_1",at=.07, life=.44, side=-.46, width=.138},
        {clip="spark_3",at=.25, life=.47, side= .55, width=.089},
        {clip="spark_2",at=.47, life=.39, side=-.36, width=.103},
        {clip="spark_4",at=.69, life=.36, side= .45, width=.083},
    },

    -- Azimuth, time of flight (seconds), landing radius, width and tumble.
    -- Give the two largest rocks separated headings and first budget claim.
    debris={
        {clip="shard_1",az=  6,life=.383,reach=.84,width=.222,spin= 204},
        {clip="shard_2",az=191,life=.421,reach=.91,width=.187,spin=-252},
        {clip="shard_3",az=112,life=.325,reach=.79,width=.133,spin= 317},
        {clip="shard_4",az=266,life=.356,reach=.73,width=.112,spin=-242},
        {clip="chip_1", az= 49,life=.303,reach=.94,width=.103,spin=-201},
        {clip="chip_2", az=226,life=.396,reach=.82,width=.094,spin= 264},
        {clip="chip_3", az=151,life=.288,reach=.70,width=.084,spin=-225},
        {clip="chip_4", az=309,life=.347,reach=.92,width=.077,spin= 311},
    },
    plumes={
        {clip="dust_1",az= 25,life=.334,width=.53},
        {clip="dust_2",az=156,life=.389,width=.62},
        {clip="dust_3",az=275,life=.300,width=.57},
    },
}
