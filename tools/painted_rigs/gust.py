"""Goose quill in a wind sheath. All positions are local to the flight tangent."""

NAMES = (
    "blade_a", "blade_b", "sheath", "quill",
    "streak", "thread", "curl", "skim",
    "twig", "straw", "down", "pressure",
)
PIVOTS = {
    # Keep the same 166 px from the projectile centre to the knife tip.
    # The differences in the length of the ragged rear edge are intentional.
    "blade_a": (208, 201),
    "blade_b": (207, 201),
    "sheath": (205, 201),
    "quill": (352, 203),  # the shaft, not the centre of the fluttering vane
    "pressure": (83, 164),  # trailing edge of the fan starts at contact
}
SPIN = {"curl", "down"}
PARTICLES = {"tail": ("streak", "thread"), "dust": ("twig", "straw")}
UPRIGHT = False
FRAMES = 8

# Both held drawings and the in-betweens have the same pixels per world unit.
_PIXEL = 1.28 / 333


def head(stage, n):
    if n in (0, 1):
        return [("blade_a", 333 * _PIXEL)]
    if n in (4, 5):
        return [("blade_b", 343 * _PIXEL)]

    # Ease the vane up, then let the air snap it back down. The split poses
    # replace the complete drawing, so there is only one inked feather.
    turn = {2: -1.7, 3: -.4, 6: -.1, 7: -2.2}[n]
    return [
        ("quill", 266 * _PIXEL, 139 * _PIXEL, 2 * _PIXEL, turn, .94),
        ("sheath", 331 * _PIXEL),
    ]


def hit(n):
    # One painted fan. Open across the tangent as the leading edge decelerates.
    t = n / 5
    push = t * (2 - t)
    return [("pressure", .48 + .80 * push, .50 * push, 0, 0, .88 + .31 * push)]
