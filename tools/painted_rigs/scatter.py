"""Three amber wedges, a short line of gold and a two-beat flint impact."""

NAMES = (
    "head_a", "head_b", "head_c", "tip_glint",
    "tail_a", "tail_b", "tail_dash", "muzzle_flash",
    "gravel", "spark_dots", "hit_flash", "hit_shards",
)
EXTRA_SHEETS = {
    "scatter_tail_v2_20261213/scatter_tail-atlas-01-clean.png": (
        "ink_a", "ink_b", "ink_c", "ink_d",
        "core_a", "core_b", "core_c", "core_d",
        "tail_root", "wisp_a", "wisp_b", "wisp_c",
    ),
}

# Keep the last column of each inked tip 138 source pixels ahead of the
# projectile. The small variation belongs at the back, where the tail joins.
PIVOTS = {
    "head_a": (215, 184.5),
    "head_b": (214, 185),
    "head_c": (207, 187),
    "tip_glint": (324, 187.5),
    "tail_root": (256, 147.5),
    "muzzle_flash": (128, 171),
    "hit_flash": (196, 160),
    "hit_shards": (192, 153),
}

# Retain the original size difference between individual grains in the strip.
SUBPARTS = {
    "grit_a": ("gravel", (140, 78, 220, 151), (40, 36.5)),
    "grit_b": ("gravel", (239, 141, 292, 189), (26.5, 24)),
    "fleck_a": ("spark_dots", (157, 89, 248, 146), (45.5, 28.5)),
    "fleck_b": ("spark_dots", (229, 175, 300, 213), (35.5, 19)),
}
ORNAMENTS = ("grit_a", "fleck_a", "tail_root")
SPIN = {"muzzle_flash", "tail_dash", "grit_a", "fleck_a"}
PARTICLES = {
    "tail": ("ink_a", "ink_b", "ink_c", "ink_d"),
    "core": ("core_a", "core_b", "core_c", "core_d"),
    "wisp": ("wisp_a", "wisp_b", "wisp_c", "wisp_a"),
    "dust": ("grit_a", "grit_b", "fleck_a", "fleck_b"),
}
UPRIGHT = False
HIT_DIRECTIONAL = True
FRAMES = 9
_PX = .84 / 295


def head(stage, n):
    # Hold each facet for three ticks. The glint breathes independently,
    # inside the dark rim even at its brightest.
    i = n // 3
    pulse = (.71, .74, .80, .81, .76, .69, .64, .63, .66)[n]
    return [
        ("tip_glint", 201 * _PX * pulse, 122 * _PX, 0, 0, .78),
        (NAMES[i], (292, 295, 298)[i] * _PX),
        # Hide the short join while the projectile is stationary.
        ("tail_root", .34, -.22, 0, 0, .95),
    ]


def hit(n):
    # The client fits these six poses into 150 ms. The star snaps off at
    # 50 ms, leaving just the widening spray and the detached grains.
    if n < 2:
        return [("hit_flash", (.73, 1.00)[n])]
    return [("hit_shards", (.64, .89, 1.08, 1.18)[n-2])]
