NAMES = ("idle_1", "idle_2", "cast_charge", "cast_release",
         "cast_ripple", "bolt_1", "bolt_2", "bolt_tail",
         "orbit_wisp", "spirit_motes", "hit_flash", "hit_fade")
ROUND = ()
# Keep the skull steady as the hands extend to the right.
PIVOTS = {"idle_1": (237, 177), "idle_2": (207, 170),
          "cast_charge": (167, 179), "cast_release": (128, 181)}
ISLANDS = {"spirit_motes": ("dust", 3)}
SPIN = set(NAMES[5:8])
ANGLE_STEPS = 128
