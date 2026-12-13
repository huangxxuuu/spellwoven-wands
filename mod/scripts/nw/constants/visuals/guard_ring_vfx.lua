-- World units at size 1. Shield scale and elevation match the released 1.0.18
-- guard ring (51x54 px at 2x scale, 150 px per world unit -> 0.68 wide, 0.95 high).
return {
    speed=2.2, height=.95, bob=.10, bob_rate=2.8, width=102/150, angles=16,
    shatter_scale=.50,
    wave={order=4},
    flash={order=5},
    wood={order=2,light=.62,extra=true,reserve=1},
    sparks={order=3,extra=true,reserve=4},
    gravity=22,
    -- World azimuth relative to the radial direction, flight time, distance
    -- travelled, initial lift speed, ink width and spin over the flight.
    debris={
        {az=  18,life=.290,reach=1.37,lift=5.1,width=.68,spin= 156},
        {az= 118,life=.255,reach=1.52,lift=3.3,width=.46,spin=-210},
        {az= -78,life=.216,reach=1.04,lift=2.0,width=.43,spin= 250},
        {az=-166,life=.272,reach=1.19,lift=6.0,width=.41,spin=-185},
    },
    -- Each spark's angle in the original drawing is subtracted before
    -- rotating it towards its own projected velocity.
    rays={
        {az=  64,life=.167,reach=1.95,rise= .79,width=.67,angle= 48},
        {az= -32,life=.151,reach=1.30,rise=1.65,width=.23,angle= 65},
        {az= -89,life=.190,reach=2.21,rise= .28,width=.66,angle= 22},
        {az= 151,life=.123,reach=1.80,rise=-.26,width=.31,angle= 43},
        {az=-115,life=.145,reach=1.18,rise=-.66,width=.25,angle=-39},
    },
}
