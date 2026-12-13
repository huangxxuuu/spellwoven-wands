NAMES = ("orb_1", "orb_2", "orb_3", "mark_eye",
         "smoke_tail_a", "smoke_tail_b", "mark_ring_1", "mark_ring_2",
         "curse_shards", "ink_wisps", "echo_flash", "echo_burst")
PIVOTS = {}
ISLANDS = {"curse_shards": ("shard", 2), "ink_wisps": ("wisp", 2)}
PARTICLES = {"tail": NAMES[4:6], "dust": ("shard1", "shard2", "wisp1", "wisp2")}
ORNAMENTS = PARTICLES["dust"]
SPIN = {"mark_ring_1", "mark_ring_2", *ORNAMENTS}
UPRIGHT = True
FRAMES = 6


def head(stage, n):
    return [(NAMES[n//2], (.78, .755, .71)[n//2])]


def hit(n):
    # The ordinary hit sheds only dark ink. The mark owns the radial flash.
    return [("wisp1", .27+.055*n, -.04*n, -.026*n), ("shard1", .17, .05*n, .028*n)]
