"""Register the two painted ice spines on one horizontal flight axis."""
import math


NAMES = (
    "head_1", "head_2", "wind_arc", "tip_gleam",
    "mist_a", "mist_b", "mist_wisp", "pierce_arc",
    "ice_shards", "frost_motes", "hit_flash", "hit_shatter",
)
PIVOTS = {
    "wind_arc": (344, 186),
    "tip_gleam": (338, 185.5),
    "pierce_arc": (318, 174),
    "hit_flash": (253, 162),
    "hit_shatter": (203, 166),
}

# Pixel centres at the two extreme ink columns (alpha >= 24). The painted
# points sit 43 px above the rear notch. Rotate each unmodified drawing once
# about the same fraction of its spine so both ends stay put as the face glints.
_BODY = {}
for key, rear_y, front_x in (("head_1", 217, 375.5), ("head_2", 216.5, 374.5)):
    dx, dy = front_x - 50.5, 173.5 - rear_y
    PIVOTS[key] = (50.5 + .515 * dx, rear_y + .515 * dy)
    width = 1.20 * (dx + 1) / math.hypot(dx, dy)
    _BODY[key] = (key, width, 0, 0, -math.degrees(math.atan2(dy, dx)))

# Keep each diamond intact, including its dark rim and soft transparent edge.
SUBPARTS = {
    "shard_long": ("ice_shards", (68, 72, 207, 168), (69, 48)),
    "shard_mid": ("ice_shards", (238, 128, 341, 195), (51, 33)),
    "shard_short": ("ice_shards", (162, 204, 246, 266), (42, 31)),
    "mote_wide": ("frost_motes", (74, 152, 137, 205), (31, 26)),
    "mote_point": ("frost_motes", (206, 100, 255, 146), (24, 23)),
}
ORNAMENTS = ("shard_long", "shard_mid", "shard_short")
SPIN = set(ORNAMENTS)
PARTICLES = {
    "tail": ("mist_a", "mist_b", "mist_wisp", "mist_a"),
    "dust": ("shard_long", "shard_mid", "mote_wide", "mote_point"),
}
PARTICLE_SCALES = {"tail": (1, 1, 1, .82)}
UPRIGHT = False
HIT_DIRECTIONAL = True
FRAMES = 8


def head(stage, n):
    return [_BODY["head_1" if n < 4 else "head_2"]]


def pierce(n):
    # Leave a crescent at the crossing, advancing much less than the live tip.
    push = (0, .32, .58, .78, .92, 1)[n]
    arc = ("pierce_arc", .42 + .54 * push, .08 + .65 * push, 0, 0, .89 + .33 * push)
    if n < 2:
        return [("hit_flash", (.69, .90)[n]), arc]
    return [arc]


def hit(n):
    if n < 2:
        return [("hit_flash", (.83, 1.12)[n])]
    # Only a terminal contact breaks the whole crystal. The individual
    # splinters have independent trajectories and outlast the painted spray.
    spread = (0, .52, .82, 1)[n - 2]
    return [("hit_shatter", .81 + .64 * spread, .14 * spread, 0, 0, 1 + .14 * spread)]
