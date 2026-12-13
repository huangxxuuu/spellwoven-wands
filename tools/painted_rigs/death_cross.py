NAMES = ("warn_arm_1", "warn_arm_2", "charge_arm", "strike_arm_1",
         "strike_arm_2", "fade_arm", "warn_core", "strike_core",
         "inward_filaments", "strike_sparks", "warn_diamond", "fade_cross")
# Independent bases for the length and full hit width, including both caps.
ROUND = NAMES[:8]
PIVOTS = {}
ISLANDS = {"inward_filaments": ("filament", 3), "strike_sparks": ("spark", 3)}
SPIN = set()
