"""Ground discharge and individually directed sparks with registered HD ground rings.
"""

from copy import deepcopy


NAMES = (
    "arc_ring_1", "arc_ring_2", "arc_ring_3", "arc_ring_fade",
    "etch_ring_a", "etch_ring_cool", "pulse_ring", "inner_bolt",
    "crackle_1", "crackle_2", "sparks", "motes",
)

HD = "shock_ring_hd_20261213/"
# Klei's packer requires the last row to end strictly below 2048 px.
REPLACEMENT_BOX = (4, 4, 1020, 1020)
REPLACEMENTS = {
    "arc_ring_1": HD + "arc_ring_1_hd-clean.png",
    "arc_ring_2": HD + "arc_ring_2_hd-clean.png",
    "arc_ring_3": HD + "arc_ring_3_hd-clean.png",
    "pulse_ring": HD + "pulse_ring_hd-01-clean.png",
    "etch_ring_a": HD + "etch_ring_hd-01-clean.png",
    "arc_ring_fade": None,
    "etch_ring_cool": None,
}


def progress(build, anims, images, parts, bank, unit, fps):
    # Lua fades the end clips. Share the HD symbols without packing copies.
    for name, source in (("arc_ring_fade", "arc_ring_1"), ("etch_ring_cool", "etch_ring_a")):
        clip = deepcopy(anims.find(f"anim[@name='{source}']"))
        clip.set("name", name)
        anims.append(clip)


# Median band in 120 sectors, trimming the largest 15% of fit residuals.
# Fit the bright core (R >= 215, A >= 175) or the scar (A >= 96).
ROUND = {name for name, path in REPLACEMENTS.items() if path}
FIT = {
    "arc_ring_1": (785.9, 734.8),
    "arc_ring_2": (793.1, 758.4),
    "arc_ring_3": (801.1, 737.9),
    "etch_ring_a": (730.1, 696.4),
    "pulse_ring": (759.3, 735.0),
}
PIVOTS = {
    "arc_ring_1": (503.4, 506.6),
    "arc_ring_2": (509.5, 506.8),
    "arc_ring_3": (500.5, 504.2),
    "etch_ring_a": (509.1, 509.3),
    "pulse_ring": (504.9, 508.8),
    # The trough of each low flash sits just above the ground.
    "crackle_1": (198, 216),
    "crackle_2": (192, 213),
}

# All islands are disjoint, including their soft fringes. Anchor each
# branch at its upper right tip and each flying spark at its white core.
SUBPARTS = {
    "bolt_1": ("inner_bolt", (182, 47, 321, 172), (117.6, 20.2)),
    "bolt_2": ("inner_bolt", (68, 171, 195, 287), (96, 18)),
    "spark_1": ("sparks", (72, 104, 143, 151), (35.5, 23.4)),
    "spark_2": ("sparks", (96, 186, 161, 233), (33.2, 23.3)),
    "spark_3": ("sparks", (190, 57, 229, 123), (19.8, 33.8)),
    "spark_4": ("sparks", (254, 127, 316, 172), (30.3, 22.6)),
    "spark_5": ("sparks", (230, 203, 282, 262), (25.2, 30.4)),
    "mote_1": ("motes", (225, 76, 293, 147), (34.5, 34.3)),
    "mote_2": ("motes", (79, 162, 142, 224), (30.5, 29.9)),
    "mote_3": ("motes", (134, 109, 178, 154), (21.7, 22.1)),
    "mote_4": ("motes", (243, 200, 286, 242), (21.1, 20.8)),
}
SPIN = {key for key in SUBPARTS if key.startswith("spark_")}
