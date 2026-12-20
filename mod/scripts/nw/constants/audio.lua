local chord=require("nw/constants/prefabs").garden.chord
local timing={half_beat=.5,double_beat=2,normal_beat=1,mark_duration=2,mark_height=.8,mark_parent_height=1}
local harmony={restore_sanity={sanity=chord.sanity,cooldown=chord.cooldown},suppress_secondary=true}
return {
    cards={
        chord_d={radius=3,mana=4,delay=.08,components=harmony},
    },
    timing=timing,
    components={ocarina={mark_note=timing.mark_duration},kantele=harmony},
    instruments={
        ocarina={notes={{"A",21},{"B",23},{"C",12},{"D",14},{"E",16},{"F",17},{"G#",20},{"A2",21}},tier=1,mana=2,delay=.04,speed=14,lifetime=.45,halfangle=1},
        kantele={notes={{"A",21},{"D",14},{"D#",12},{"E",16},{"G",19}},tier=2,mana=4,delay=.08,radius=3},
        extra_notes={{"kantele_f","F",17},{"kantele_b","B",23}},ocarina_g_pitch=19,base_octave=3,semitones_per_octave=12,
    },
    pitch_cards={
        {"pitch_octave_up","升八度",12},{"pitch_octave_down","降八度",-12},
        {"pitch_semitone_up","升半音",1},{"pitch_semitone_down","降半音",-1},
    },
    pitch_cost={mana=0,delay=0,tier=1},
}
