"""A hovering bee, a separate angry dive cycle and a two-beat sting flash."""

NAMES = (
    "hover_1", "hover_2", "dive_1", "dive_2",
    "streak_a", "streak_b", "wing_blur", "launch_swoop",
    "pollen", "dash_flecks", "hit_sting", "hit_burst",
)

# Register the eyes and brows between beats. The large shift in the outer
# bounds is the wing fan folding, not the body rising and falling.
PIVOTS = {
    "hover_1": (207, 244),
    "hover_2": (198, 238),
    "dive_1": (213, 250),
    "dive_2": (213, 251),
    "wing_blur": (200, 226),
    "launch_swoop": (265, 156),
    "hit_sting": (191, 151),
    "hit_burst": (175, 153),
}
SUBPARTS = {
    "pollen_large": ("pollen", (98, 165, 148, 213), (25, 24)),
    "pollen_small": ("pollen", (185, 140, 216, 170), (15.5, 15)),
    "fleck_white": ("dash_flecks", (147, 194, 277, 223), (65, 15)),
    "fleck_gold": ("dash_flecks", (67, 171, 150, 193), (42, 11)),
}
ORNAMENTS = ("pollen_large", "pollen_small")
SPIN = {"launch_swoop", "wing_blur"}
PARTICLES = {
    "tail": ("streak_a", "streak_b"),
    "dust": ("pollen_large", "pollen_small", "fleck_white", "fleck_gold"),
}
UPRIGHT = False
HIT_DIRECTIONAL = True
HOVER_FRAMES = FRAMES = 2
_PX = .85 / 341


def hover(n):
    return [(NAMES[n], (284, 307)[n] * _PX)]


def head(stage, n):
    return [(NAMES[n+2], (337, 341)[n] * _PX)]


def hit(n):
    if n < 2:
        return [("hit_sting", (.63, .88)[n])]
    return [("hit_burst", (.57, .72, .84, .91)[n-2])]
