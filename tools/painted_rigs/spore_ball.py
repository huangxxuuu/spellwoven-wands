"""Right-facing swelling mushroom with a pulse registered to the open gill."""
import math


NAMES = (
    "tight", "swollen", "ripe", "spore_core",
    "mist", "wisp", "spores", "gill",
    "flash", "dome", "ring", "shadow",
)
PARTICLES = {"tail": ("mist", "wisp"), "dust": ("spores",)}
SPIN = {"gill", "spores"}
UPRIGHT = False
UPRIGHT_LEFT = True
HIT_DIRECTIONAL_FRAMES = 2
FRAMES = 18

# Centre the silhouette, not the asymmetrical slit, over the real projectile.
# Local sheet pixels. The flash retains the cap alignment and the plume grows
# outwards and up from its bright interior.
PIVOTS = {
    "tight": (198, 191.5), "swollen": (191.5, 185.5), "ripe": (194, 176.5),
    "spore_core": (205, 199), "flash": (195.5, 164), "dome": (187, 213),
}

# Body ink width (px), width in world units, slit centre (px), exposed length
# (px), slit angle and thickness. Only the ripe mushroom exposes a round core.
STAGES = (
    (232, .86, (174, 226), 16, -57, .30),
    (265, 1.04, (246, 222), 21, 70, .37),
    (320, 1.28, (256, 217), 34, 0, 1.10),
)


def head(stage, n):
    body = NAMES[stage - 1]
    pixels, width, (cx, cy), exposed, angle, thickness = STAGES[stage - 1]
    px, py = PIVOTS[body]
    # The last second has two beats per cycle. A slight delay in the cap's
    # expansion makes the pressure read from the core outwards.
    phase = math.tau * n / FRAMES * (2 if stage == 3 else 1)
    width *= 1 + .007 * stage * math.sin(phase - .55)
    scale = width / pixels
    glow = exposed * scale * (1 + .15 * math.sin(phase))
    return [
        ("spore_core", glow, (cx - px) * scale, (cy - py) * scale, angle, thickness),
        (body, width),
    ]


def hit(n):
    # The flash is already painted into this pose. The ground ring is a
    # separate, delayed layer so it can outlive the 6-frame airborne burst.
    if n < HIT_DIRECTIONAL_FRAMES:
        return [("flash", (1.24, 1.05)[n])]
    return [("dome", (1.02, 1.48, 1.77, 1.94)[n - 2])]
