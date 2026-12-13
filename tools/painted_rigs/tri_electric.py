"""Three live discharges around the same stationary white plasma core."""

NAMES = (
    "orb_1", "orb_2", "orb_3", "core_glow",
    "arc_tail_a", "arc_tail_b", "arc_tail_c", "muzzle_zap",
    "sparks", "motes", "hit_flash", "hit_scatter",
)

# Register the centres of the white discs, not the bounds of the lightning.
# A single source-to-world scale keeps the violet corona steady across poses.
PIVOTS = {
    "orb_1": (232, 183),
    "orb_2": (210, 187),
    "orb_3": (204, 192),
    "core_glow": (186, 188),
    "muzzle_zap": (186, 167),
    "hit_flash": (193, 159),
    "hit_scatter": (184, 165),
}
SUBPARTS = {
    "spark_long": ("sparks", (100, 70, 175, 137), (37.5, 33.5)),
    "spark_short": ("sparks", (264, 60, 304, 106), (20, 23)),
    "mote_fork": ("motes", (106, 79, 165, 123), (29.5, 22)),
    "mote_star": ("motes", (102, 196, 136, 234), (17, 19)),
}
ORNAMENTS = ("spark_long", "mote_fork")
SPIN = {"muzzle_zap", *ORNAMENTS}
PARTICLES = {
    "tail": ("arc_tail_a", "arc_tail_b", "arc_tail_c", "arc_tail_c"),
    "dust": ("spark_long", "spark_short", "mote_fork", "mote_star"),
}
# The last UV separates the surviving short strokes before they go dark.
PARTICLE_SCALES = {"tail": (1, 1, 1, .60)}
UPRIGHT = False
FRAMES = 6


def head(stage, n):
    i = n // 2
    pulse = (.347, .368, .365, .344, .326, .330)[n]
    return [
        ("core_glow", pulse),
        (NAMES[i], (312, 282, 279)[i] / 320),
    ]


def hit(n):
    if n < 2:
        return [("hit_flash", (.79, 1.03)[n])]
    return [("hit_scatter", (.83, 1.04, 1.19, 1.28)[n-2])]
