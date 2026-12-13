"""Ground vortex and separately tumbling stones, gravel and dry leaves."""

NAMES = (
    "swirl_1", "swirl_2", "swirl_3", "abyss_eye",
    "outer_ring_a", "outer_ring_b", "wind_arc_single", "dust_swirl",
    "boulders_big", "boulders_small", "grass_tufts", "collapse_pop",
)

# Fit the centres of the four sweeping blades, not the furthest brush tips.
# Use median ink positions in 120 angular bins (alpha >= 144), rejecting
# the 10% largest radial residuals. Register the full swirls on their eyes.
ROUND = {*NAMES[:6], "collapse_pop"}
FIT = {
    "outer_ring_a": (277.9, 244.0),
    "outer_ring_b": (217.7, 199.9),
}
PIVOTS = {
    "swirl_1": (200, 179),
    "swirl_2": (197, 178),
    "swirl_3": (194, 179),
    "abyss_eye": (190, 176),
    "outer_ring_a": (195.2, 187.6),
    "outer_ring_b": (193.0, 189.8),
    # A single curved stroke spins on the centre of its fitted 258 px arc.
    "wind_arc_single": (81.5, 41.6),
    "collapse_pop": (192, 168),
}

# Bounds include the soft fringe. Rotate each cut about its alpha centroid.
SUBPARTS = {
    "boulder_1": ("boulders_big", (40, 148, 225, 313), (95, 84)),
    "boulder_2": ("boulders_big", (110, 26, 246, 147), (66, 55)),
    "boulder_3": ("boulders_big", (233, 109, 357, 222), (62, 55)),
    "pebble_1": ("boulders_small", (224, 69, 300, 129), (38, 31)),
    "pebble_2": ("boulders_small", (94, 74, 153, 145), (30, 34)),
    "pebble_3": ("boulders_small", (227, 205, 281, 252), (27, 24)),
    "pebble_4": ("boulders_small", (109, 189, 154, 244), (21, 25)),
    "leaf_1": ("grass_tufts", (173, 175, 333, 287), (79, 59)),
    "leaf_2": ("grass_tufts", (34, 68, 170, 157), (79, 30)),
    "leaf_3": ("grass_tufts", (204, 60, 321, 170), (76, 69)),
    "leaf_4": ("grass_tufts", (72, 168, 142, 270), (26, 59)),
}
ISOLATE = {key: part[2] for key, part in SUBPARTS.items()}
SPIN = set(SUBPARTS)
