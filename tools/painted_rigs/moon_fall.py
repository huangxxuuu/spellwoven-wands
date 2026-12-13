"""Moonstone warning, diagonal entry and independent impact debris."""

NAMES = (
    "meteor_1", "meteor_2", "entry_flame", "crater_gleam",
    "target_ring", "countdown_ring", "impact_wave", "ground_cracks",
    "rock_shards_a", "rock_shards_b", "impact_dust", "impact_flash",
)

# Means of the painted bands in equal-angle bins, measured on the clean
# sheet. The four projecting teeth and the shockwave tips straddle the rim.
ROUND = {"target_ring", "countdown_ring", "impact_wave", "ground_cracks"}
FIT = {
    "target_ring": (276.4, 266.0),
    "countdown_ring": (264.5, 251.9),
    "impact_wave": (294.9, 255.1),
}
PIVOTS = {
    "target_ring": (200.9, 168.1),
    "countdown_ring": (193.4, 166.8),
    "impact_wave": (190.8, 166.8),
    "ground_cracks": (192, 164),
    "meteor_1": (206, 180),
    "meteor_2": (203, 179),
    # The flame already climbs 20.7 degrees. Place its pivot inside the
    # rock so the curved mouth overlaps the rim even on its shortest pose.
    "entry_flame": (-10, 232),
    "impact_flash": (179, 162),
}

# The two lit fissures have different spacing on the meteor and on the
# isolated drawing. Register each one against the same meteor centre.
SUBPARTS = {
    "gleam_upper": ("crater_gleam", (130, 90, 310, 225), (-2, 65)),
    "gleam_lower": ("crater_gleam", (65, 225, 146, 287), (78, -175)),
    "shard_1": ("rock_shards_a", (71, 44, 231, 202), (80, 76)),
    "shard_2": ("rock_shards_a", (201, 148, 334, 274), (65, 63)),
    "shard_3": ("rock_shards_a", (251, 73, 314, 133), (31, 30)),
    "shard_4": ("rock_shards_a", (96, 222, 157, 277), (31, 27)),
    "chip_1": ("rock_shards_b", (78, 75, 146, 140), (35, 31)),
    "chip_2": ("rock_shards_b", (231, 201, 298, 267), (34, 32)),
    "chip_3": ("rock_shards_b", (124, 219, 172, 261), (23, 20)),
    "chip_4": ("rock_shards_b", (248, 79, 293, 117), (23, 19)),
    "spark_1": ("rock_shards_b", (198, 142, 293, 215), (48, 33)),
    "spark_2": ("rock_shards_b", (67, 155, 135, 222), (35, 33)),
    "spark_3": ("rock_shards_b", (165, 48, 225, 108), (32, 27)),
    "spark_4": ("rock_shards_b", (154, 115, 208, 164), (26, 24)),
    "dust_1": ("impact_dust", (9, 38, 256, 239), (10, 188)),
    "dust_2": ("impact_dust", (190, 114, 374, 213), (12, 88)),
    "dust_3": ("impact_dust", (40, 204, 222, 278), (12, 66)),
}

# These bounding rectangles overlap neighbouring strokes. Each seed is a
# pixel of the intended island in crop-local coordinates, not a new pivot.
ISOLATE = {
    "shard_1": (80, 76),
    "chip_2": (34, 32),
    "spark_1": (48, 33),
    "dust_1": (114, 80),
    "dust_2": (109, 52),
    "dust_3": (84, 35),
}
SPIN = {"entry_flame", *(name for name in SUBPARTS if name.startswith(("shard_", "chip_", "spark_")))}
