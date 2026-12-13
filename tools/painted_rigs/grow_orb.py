"""Three stages of a golden pod opening around a pulsing, veined seed."""
import math


NAMES = (
    "closed", "opening", "bloom", "seed",
    "silk", "husk", "pollen", "pool",
    "flash", "flower", "afterglow", "double_ring",
)
# UV selection happens on emission. An older thin strand stays thin as the
# next stage opens. The fourth slot pads the strip to a power of two.
PARTICLES = {"tail": ("silk",) * 4, "dust": ("pollen",)}
PARTICLE_SCALES = {"tail": (.68, .84, 1, 1)}
SPIN = {"husk", "pollen"}
UPRIGHT = False
# Mirror shell and seed as one pose. The contracting pod retains the
# incoming heading until the free-standing flower opens.
UPRIGHT_LEFT = True
HIT_DIRECTIONAL_FRAMES = 2
FRAMES = 15

# Local sheet pixels. Centre the *pod* on the projectile throughout flight.
# A different pivot on the flash keeps the exposed seed at the point of impact.
PIVOTS = {
    "closed": (213, 194), "opening": (207.5, 192.5), "bloom": (204.5, 178),
    "seed": (192, 198.5), "flash": (216, 179), "flower": (196, 172),
    "afterglow": (192, 162),
}

# Pod ink width, centre of the exposed seed, visible width, tilt and height
# ratio. At first only the thin diagonal slit between the two lips is lit.
STAGES = (
    (204, (263, 192), 45, -10, .23),
    (263, (250, 170), 66, 12, .76),
    (333, (216, 203), 160, 0, 1),
)


def head(stage, n):
    shell = NAMES[stage - 1]
    pixels, (cx, cy), exposed, turn, height = STAGES[stage - 1]
    px, py = PIVOTS[shell]
    phase = math.tau * n / FRAMES
    # The source drawings already grow in proportion. Use their common
    # scale (0.80, 1.04, 1.31 units) and let the shell lag the seed a little.
    scale = .00394 * (1 + .011 * math.sin(phase - .65))
    pulse = 1 + (.085 if stage < 3 else .043) * math.sin(phase)
    return [
        ("seed", exposed * scale * pulse, (cx - px) * scale, (cy - py) * scale, turn, height),
        (shell, pixels * scale),
    ]


def hit(n):
    # Two frames of contraction, two of radiating leaves, then loose silk.
    # The ground ripple has an independent lifetime and requires full charge.
    return [(("flash", "flower", "afterglow")[n // 2],
             (1.31, 1.01, 1.51, 1.94, 2.04, 2.18)[n])]
