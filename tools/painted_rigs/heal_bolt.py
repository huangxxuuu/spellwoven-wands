"""Butterfly-winged dew. All three flight drawings register on the same light."""

NAMES = (
    "upstroke", "downstroke", "membrane", "wings",
    "mist", "dew", "pollen", "scales",
    "opening", "rising", "ring", "shadow",
)
PIVOTS = {
    # Local centroids of the round milk-white glints. The wing tips move a
    # great deal between drawings, so using the silhouette centre causes bob.
    "upstroke": (239.1, 234.6),
    "downstroke": (243.3, 224.5),
    "membrane": (212.9, 234.2),
    "opening": (209.9, 169.2),
}

# The source has a clear seam at column 176. Register each half on its hinge.
SUBPARTS = {
    "wing_near": ("wings", (0, 0, 176, 341), (173, 256)),
    "wing_far": ("wings", (176, 0, 384, 341), (2, 256)),
}
PARTICLES = {"tail": ("mist",), "dust": ("dew", "pollen")}
# The two round beads occupy half their tile each. Keep their individual
# diameter under a tenth of the head width while the fine pollen spreads.
PARTICLE_SCALES = {"dust": (.36, 1)}
SPIN = {"scales", "pollen", "dew"}
UPRIGHT = False
# Mirror both wings and their hinge offsets with the dew on leftward flights.
# The released drop and rising particles keep their vertical orientation.
UPRIGHT_LEFT = True
FRAMES = 10
_PX = 1.28 / 305

# Two held drawings, quick downbeat, longer recovery. Each in-between uses
# only the separate membrane and wings. Project the far wing behind the
# membrane and let it fold out of sight slightly before the near wing turns.
# Frame: (near scale, angle, depth, far scale, angle, depth).
_STROKE = {
    2: (.81, -29, .86, .84, 15, .77),
    3: (.88, -38, .92, .91, 0, .55),
    6: (.88, -39, .93, .91, -2, .51),
    7: (.84, -32, .87, .87, 8, .66),
    8: (.79, -26, .84, .83, 17, .80),
    9: (.76, -23, .83, .83, 24, .92),
}


def head(stage, n):
    if n in (0, 1):
        return [("upstroke", 286 * _PX)]
    if n in (4, 5):
        return [("downstroke", 305 * _PX)]
    near, turn, depth, far, tilt, fold = _STROKE[n]
    return [
        ("wing_near", 140 * near * _PX, -45 * _PX, 5 * _PX, turn, depth),
        # From the glint to the point: 112 px here, 110 px on the held poses.
        ("membrane", 262 * _PX * 110 / 112),
        ("wing_far", 137 * far * _PX, -32 * _PX, -25 * _PX, 180 + tilt, -fold),
    ]


def hit(n):
    if n < 3:
        return [("opening", (.96, 1.14, 1.25)[n])]
    # Negative screen Y is up. The separate rising particles carry the
    # motion on after the six-frame contact animation fades.
    return [("rising", (.56, .64, .69)[n - 3], 0, (-.04, -.12, -.21)[n - 3])]
