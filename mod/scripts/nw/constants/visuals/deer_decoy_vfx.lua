-- The antler rim, attraction and final slash remain readable when the
-- shared budget cannot fit any of the smaller drifting brushstrokes.
return {
    rim={order=1,light=.76},
    wave={order=3,light=.55},
    mist={order=0,light=.52,extra=true,reserve=3},
    mote={order=1,light=.93,extra=true,reserve=5},
    front={order=1,light=.87,extra=true},
    back={order=-1,light=.79,extra=true},
    slash={order=3,light=.93},
    flash={order=2,light=1},
    scatter={order=1,light=.90,extra=true},
    strand={order=0,light=.52,extra=true,reserve=4},

    -- Degrees around the field, width and height in fractions of its
    -- resolved radius. Delay and life are fractions of one scan interval.
    inward={
        {clip="inward_wisp_a",az=  0,width=.40,lift=.23,delay=0,   life=.86,tilt=56},
        {clip="inward_wisp_b",az=117,width=.42,lift=.28,delay=.09, life=.91,tilt=42},
        {clip="inward_wisp_a",az=251,width=.33,lift=.20,delay=.04, life=.89,tilt=56},
        {clip="mote_1",az= 58,width=.063,lift=.30,delay=.10,life=.85},
        {clip="mote_2",az=186,width=.058,lift=.26,delay=.01,life=.81},
        {clip="mote_3",az=324,width=.053,lift=.32,delay=.15,life=.85},
        {clip="mote_4",az=147,width=.041,lift=.37,delay=.12,life=.74},
        {clip="mote_5",az=279,width=.035,lift=.29,delay=.03,life=.90},
    },

    -- On the turn, separate the four broad slivers from the rising curls.
    -- Each stop is a fraction of the end clip.
    release={
        {clip="shred_1",az= 15,width=.21,reach=.76,lift=.24,stop=.72,turn= 102},
        {clip="shred_2",az=104,width=.17,reach=.89,lift=.20,stop=.67,turn=-117},
        {clip="shred_3",az=210,width=.20,reach=.81,lift=.19,stop=.77,turn= 135},
        {clip="shred_4",az=296,width=.15,reach=.92,lift=.23,stop=.81,turn= -92},
        {clip="curl_1",az= 62,width=.13,reach=.41,lift=.57,stop=.96},
        {clip="curl_2",az=143,width=.17,reach=.35,lift=.65,stop=1},
        {clip="curl_3",az=236,width=.15,reach=.56,lift=.49,stop=.87},
        {clip="curl_4",az=325,width=.12,reach=.44,lift=.50,stop=.93},
    },
}
