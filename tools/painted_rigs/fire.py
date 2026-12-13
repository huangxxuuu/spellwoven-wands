"""Three rolling flame silhouettes with a separately pulsing white-hot centre."""

NAMES = (
    "head_1", "head_2", "head_3", "core_glow",
    "puff_a", "puff_b", "smoke_a", "smoke_b",
    "embers", "char_bits", "hit_flash", "hit_splash",
)

# Register the rightmost ink on the tangent, 144 painted pixels ahead of
# the projectile. The frayed rear edges can change length without tip jitter.
PIVOTS = {
    "head_1": (225, 184.5),
    "head_2": (225, 186),
    "head_3": (224, 180),
    "core_glow": (336, 185),
    "hit_flash": (252, 164),
    "hit_splash": (208, 163),
}

# Single grains, with room around the soft edge. Keep the smaller coal and
# red cinder at their natural sizes when packing the four native UV cells.
SUBPARTS = {
    "ember_a": ("embers", (172, 92, 314, 156), (71, 33.5)),
    "ember_b": ("embers", (87, 149, 190, 194), (52, 22)),
    "coal": ("char_bits", (96, 129, 156, 179), (30, 25)),
    "cinder": ("char_bits", (181, 111, 218, 140), (18.5, 14.5)),
}
ORNAMENTS = ("ember_a", "ember_b", "cinder")
SPIN = {"smoke_a", "smoke_b", *ORNAMENTS}
PARTICLES = {
    "tail": ("puff_a", "puff_b"),
    "dust": ("ember_a", "ember_b", "coal", "cinder"),
}
UPRIGHT = False
HIT_DIRECTIONAL = True
FRAMES = 6
_PX = 1.30 / 345


def head(stage, n):
    # Each silhouette holds for two ticks (15 drawings/s). The core moves
    # at 30 Hz, anchored just inside the tip so bloom leaves the dark rim.
    i = n // 2
    pulse = (.75, .79, .83, .81, .76, .73)[n]
    return [
        ("core_glow", 269 * _PX * pulse, 130 * _PX),
        (f"head_{i+1}", (333, 345, 352)[i] * _PX),
    ]


def hit(n):
    # Register on the flash, then open only the two tongues and loose sparks.
    if n < 3:
        return [("hit_flash", (.72, .98, .89)[n])]
    return [("hit_splash", (.93, 1.12, 1.24)[n - 3])]
