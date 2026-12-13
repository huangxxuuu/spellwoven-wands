-- Distances are fractions of the resolved radius. Time is in seconds.
-- Only the etching and the actual boundary bypass the ornament budget.
return {
    fps=15,
    arcs={"arc_ring_1","arc_ring_2","arc_ring_3"},
    flash_time=.13, spray_time=.15, fade_time=.105,
    etch={order=1,light=.14},
    arc={order=2,light=.90},
    pulse={order=3,light=1},
    bolt={order=4,light=.98,extra=true,reserve=2},
    crackle={order=1,light=.96,extra=true,reserve=3},
    spark={order=2,light=1,extra=true,reserve=4},
    mote={order=1,light=.94,extra=true,reserve=6},
    cool={order=1,light=.08},
    fade={order=2,light=.60},

    -- Place the forks between painted tines. OnGround maps image down to
    -- +Z, so the two root-to-tip bearings of 136/134 degrees need negative
    -- yaw offsets to point along the inward radius at every azimuth.
    branches={
        {clip="bolt_1",az=319,turn=-44,width=.42,life=.090},
        {clip="bolt_2",az=222,turn=-46,width=.34,life=.122},
        {clip="bolt_1",az=118,turn=-44,width=.37,life=.106},
    },
    flashes={
        {az= 74,width=.49,life=.135},
        {az=192,width=.54,life=.106},
        {az=328,width=.42,life=.119},
    },
    -- Each needle is tilted in its source cell. Subtract that angle from
    -- its projected path, so even the near-vertical one flies point first.
    sparks={
        {clip="spark_1",az= 12,width=.16,reach=.34,lift=.12,life=.148,tilt=153},
        {clip="spark_2",az= 75,width=.14,reach=.23,lift=.26,life=.120,tilt=31},
        {clip="spark_3",az=165,width=.07,reach=.28,lift=.18,life=.135,tilt=69},
        {clip="spark_4",az=217,width=.17,reach=.31,lift=.15,life=.144,tilt=30},
        {clip="spark_5",az=325,width=.10,reach=.25,lift=.22,life=.113,tilt=130},
        {clip="mote_1",az= 46,width=.071,reach=.12,lift=.15,life=.109},
        {clip="mote_2",az=113,width=.064,reach=.14,lift=.19,life=.143},
        {clip="mote_3",az=239,width=.056,reach=.18,lift=.10,life=.126},
        {clip="mote_4",az=273,width=.048,reach=.08,lift=.18,life=.101},
    },
}
