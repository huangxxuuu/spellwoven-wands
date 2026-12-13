"""Companion FX only. The 16 deer poses stay in nw_field_stages."""

NAMES = (
    "ring_base_a", "ring_base_b", "taunt_wave", "end_burst_ring",
    "inward_wisp_a", "inward_wisp_b", "body_arc_a", "body_arc_b",
    "spirit_motes", "antler_wisps", "burst_flash", "burst_scatter",
)

# Preserve the original sheet indices for all remaining cuts and subparts.
REPLACEMENTS = {
    "ring_base_a": "deer_decoy_rings_hd_20261213/ring_base_hd-01-clean.png",
    "ring_base_b": None,
    "end_burst_ring": "deer_decoy_rings_hd_20261213/end_burst_ring_hd-01-clean.png",
}

# Ellipses through the median band in 120 azimuth bins of each source.
# Use the bright vine (R > 229, alpha > 175) on A and the dense painted
# band (alpha > 175) on the two waves. Trim the 15% largest residuals so
# stray leaves, antler tips and the soft fringe don't set the world radius.
ROUND = {"ring_base_a", "taunt_wave", "end_burst_ring"}
FIT = {
    "ring_base_a": (836.7, 792.3),
    # The five swept tufts leave gaps. Correct their fit by the median
    # radius across 24 sectors after native trimming and compression.
    "taunt_wave": (270.3, 252.0),
    "end_burst_ring": (764.5, 724.1),
}
PIVOTS = {
    "ring_base_a": (509.9, 502.2),
    "taunt_wave": (182.5, 183.8),
    "end_burst_ring": (511.3, 510.5),
    "burst_flash": (181, 161),
}

# One mote or curl per slot. Retain each full alpha island and its own
# highlights. The two left curls overlap in bounds, but not in pixels.
SUBPARTS = {
    "mote_1": ("spirit_motes", (95, 82, 160, 147), (31, 31)),
    "mote_2": ("spirit_motes", (259, 127, 323, 192), (31, 32)),
    "mote_3": ("spirit_motes", (184, 209, 244, 266), (28, 27)),
    "mote_4": ("spirit_motes", (218, 77, 250, 107), (15, 13)),
    "mote_5": ("spirit_motes", (105, 191, 135, 219), (14, 12)),
    "curl_1": ("antler_wisps", (34, 53, 108, 207), (37, 69)),
    "curl_2": ("antler_wisps", (163, 36, 268, 235), (50, 95)),
    "curl_3": ("antler_wisps", (275, 107, 345, 266), (36, 81)),
    "curl_4": ("antler_wisps", (85, 178, 147, 285), (31, 54)),
    "shred_1": ("burst_scatter", (54, 55, 151, 109), (53, 21)),
    "shred_2": ("burst_scatter", (227, 61, 302, 137), (36, 35)),
    "shred_3": ("burst_scatter", (16, 188, 112, 251), (39, 26)),
    "shred_4": ("burst_scatter", (251, 206, 312, 285), (36, 39)),
}
ISOLATE = {key: SUBPARTS[key][2] for key in
           ("curl_1", "curl_4", "shred_2", "shred_3", "shred_4")}
SPIN = {
    "inward_wisp_a", "inward_wisp_b", "burst_flash", "burst_scatter",
    *(name for name in SUBPARTS if name.startswith("shred_")),
}
