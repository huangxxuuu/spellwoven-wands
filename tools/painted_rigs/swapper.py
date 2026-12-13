NAMES = ("orb_1", "orb_2", "orb_3", "soft_halo",
         "trail_a", "trail_b", "swap_ring_a", "swap_ring_b",
         "stardust_a", "stardust_b", "swap_wisps", "swap_fade")
PIVOTS = {}
STRETCH = {"swap_ring_a": 240/102, "swap_ring_b": 252/150}
ISLANDS = {"stardust_a": ("star", 2), "stardust_b": ("mote", 2)}
PARTICLES = {"tail": NAMES[4:6], "dust": ("star1", "star2", "mote1", "mote2")}
ORNAMENTS = PARTICLES["dust"]
SPIN = set()
UPRIGHT = True
FRAMES = 8


def head(stage, n):
    i = (0, 1, 2, 1)[n//2]
    return [(NAMES[i], .45+.017*i), ("soft_halo", .76+.045*i)]


def hit(n):
    return [("soft_halo", .42+.06*n)]
