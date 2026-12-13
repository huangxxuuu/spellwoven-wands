"""Register the calyx spirits by the centre of the luminous fruit."""

import math

NAMES = (
    "idle_1", "idle_2", "attack_1", "lantern_glow",
    "glow_tail_a", "glow_tail_b", "orbit_wisp", "flutter_glow",
    "glow_motes", "tiny_sparks", "hit_flash", "hit_dust",
)
PIVOTS = {
    "idle_1": (207, 201),
    "idle_2": (201, 204),
    "attack_1": (242, 213),
    "lantern_glow": (188, 183),
    "glow_tail_a": (344, 145),
    "flutter_glow": (193, 166),
    "hit_flash": (195, 159),
    "hit_dust": (186, 162),
}
SUBPARTS = {
    "mote_warm": ("glow_motes", (216, 57, 311, 152), (47.5, 47.5)),
    "mote_tiny": ("glow_motes", (124, 56, 183, 114), (29.5, 29)),
    "spark_long": ("tiny_sparks", (180, 85, 295, 208), (57.5, 61.5)),
    "spark_short": ("tiny_sparks", (84, 65, 162, 150), (39, 42.5)),
}
ORNAMENTS = ("mote_warm", "mote_tiny", "spark_short")
SPIN = {"orbit_wisp", "flutter_glow", "spark_short"}
PARTICLES = {
    "tail": ("glow_tail_a", "glow_tail_b"),
    "dust": ("mote_warm", "mote_tiny", "spark_long", "spark_short"),
}
UPRIGHT = False
UPRIGHT_LEFT = True
HOVER_FRAMES = 30
FRAMES = 6


def hover(n):
    # Five wing beats per breath. Keep the lamp fixed as the petals flap.
    i = n // 3 % 2
    halo = .49 + .066 * math.sin(math.tau * n / HOVER_FRAMES)
    return [
        (NAMES[i], (264, 262)[i] / 400),
        ("lantern_glow", halo),
    ]


def head(stage, n):
    # Join the stroke to the painted glint at the back of the lamp.
    return [
        ("attack_1", 1),
        ("lantern_glow", .75 + .036 * math.cos(math.tau * n / FRAMES)),
        ("glow_tail_a", .83, -59 / 265, 41 / 265, 0, .81),
    ]


def hit(n):
    if n < 2:
        return [("hit_flash", (.72, .99)[n])]
    return [("hit_dust", (.78, 1.04, 1.23, 1.34)[n-2])]
