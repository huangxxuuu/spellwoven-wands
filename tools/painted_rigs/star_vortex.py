"""Spin the three silver stars around their painted white cores."""

import math

NAMES = (
    "head_1", "head_2", "head_3", "core_glow",
    "ribbon_a", "ribbon_b", "swirl_arc", "launch_star",
    "star_motes", "arc_flecks", "hit_flash", "hit_burst",
)

# The detached wisps pull the ink bounds off the actual rotation centre.
PIVOTS = {
    "head_1": (219.5, 189),
    "head_2": (217, 188.5),
    "head_3": (211, 190),
    "core_glow": (191.5, 192),
    "launch_star": (191, 170.5),
    "hit_flash": (192, 155),
    "hit_burst": (191, 157),
}
SUBPARTS = {
    "mote_large": ("star_motes", (86, 60, 191, 170), (52.5, 55)),
    "mote_small": ("star_motes", (132, 200, 185, 257), (26.5, 28.5)),
    "fleck_long": ("arc_flecks", (100, 78, 219, 139), (59.5, 30.5)),
    "fleck_short": ("arc_flecks", (113, 192, 182, 237), (34.5, 22.5)),
}
ORNAMENTS = ("mote_large", "fleck_long")
SPIN = {"launch_star", "swirl_arc", *ORNAMENTS}
PARTICLES = {
    "tail": ("ribbon_a", "ribbon_b"),
    "dust": ("mote_large", "mote_small", "fleck_long", "fleck_short"),
}
UPRIGHT = True
FRAMES = 24


def head(stage, n):
    # Measured bright rays are at 0, 22.6 and 44.5 degrees. Advance by 15
    # degrees per tick even at each drawing change and the full-turn seam.
    i = n // 2 % 3
    angle = 15 * n
    width = (250, 240, 248)[i] * .83 / 250
    glow = .345 + .023 * math.sin(math.tau * n / 8)
    return [
        ("core_glow", glow, 0, 0, angle),
        (NAMES[i], width, 0, 0, angle - (0, 22.6, 44.5)[i]),
    ]


def hit(n):
    if n < 2:
        return [("hit_flash", (.84, 1.10)[n])]
    return [("hit_burst", (.75, 1.04, 1.23, 1.34)[n-2])]
