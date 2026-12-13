-- Times are fractions of the cast, so a duration modifier scales the pull
-- and its short closing gesture together. Lengths use the resolved radius.
return {
    pull=.25/.40,
    body={order=1,light=.52},
    rim={order=4,light=.90},
    dust={order=2,light=.39,extra=true,reserve=5},
    blade={order=3,light=.78,extra=true,reserve=6},
    rock={order=1,light=.43,extra=true,reserve=2},
    grass={order=2,light=.61,extra=true,reserve=3},
    gravel={order=1,light=.47,extra=true,reserve=4},
    eye={order=1,light=.38},
    pop={order=2,light=.89},

    -- Successive paintings already turn their pale crests by 19 and 13
    -- degrees. Align those features with the continuous ground rotation.
    swirls={{"swirl_1",0},{"swirl_2",19},{"swirl_3",32}},
    blade_width=292/(2*258.2), -- ink width / fitted sweep diameter

    -- Start and stop are fractions of the pull. Azimuth, sweep and tumble
    -- are degrees. The large stones get the first claim on the shared pool.
    pieces={
        {clip="boulder_1",kind="rock",  az=  9,reach=.79,width=.265,lift=.086,at=0,  stop=1,  sweep=179,spin= 106},
        {clip="boulder_2",kind="rock",  az=148,reach=.84,width=.215,lift=.123,at=0,  stop=.94,sweep=192,spin=-143},
        {clip="boulder_3",kind="rock",  az=258,reach=.73,width=.191,lift=.078,at=0,  stop=.82,sweep=157,spin= 127},
        {clip="leaf_1",   kind="grass", az= 53,reach=.95,width=.213,lift=.218,at=0,  stop=.91,sweep=209,spin= 221},
        {clip="leaf_2",   kind="grass", az=207,reach=.90,width=.167,lift=.167,at=.12,stop=1,  sweep=193,spin=-203},
        {clip="leaf_3",   kind="grass", az=301,reach=.86,width=.150,lift=.193,at=0,  stop=.80,sweep=172,spin= 178},
        {clip="leaf_4",   kind="grass", az=113,reach=.94,width=.101,lift=.237,at=.19,stop=.97,sweep=177,spin= 201},
        {clip="pebble_1", kind="gravel",az= 91,reach=.71,width=.121,lift=.096,at=0,  stop=.77,sweep=143,spin=-151},
        {clip="pebble_2", kind="gravel",az=187,reach=.82,width=.092,lift=.137,at=0,  stop=.87,sweep=181,spin= 143},
        {clip="pebble_3", kind="gravel",az=235,reach=.96,width=.094,lift=.104,at=.21,stop=1,  sweep=155,spin=-178},
        {clip="pebble_4", kind="gravel",az=336,reach=.90,width=.083,lift=.138,at=.09,stop=.96,sweep=192,spin= 189},
    },
}
