"""Register the three moon-glass blades by their bore, not their outer tips."""
import math

from PIL import Image

NAMES = (
    "disc_1", "disc_2", "disc_3", "spin_ring",
    "cut_a", "cut_b", "return_arc", "pierce_slash",
    "glass_shards", "lunar_motes", "hit_flash", "hit_shatter",
)

# Centre the opening on the flight pivot. The hand-painted outer teeth do
# not have quite the same bounding-box centre from one drawing to the next.
PIVOTS = {
    "disc_1": (214.5, 184),
    "disc_2": (196.25, 183.25),
    "disc_3": (193.75, 182.75),
    "spin_ring": (185, 179),
    "return_arc": (193, 174),
    "pierce_slash": (312, 169),
    "hit_flash": (176, 155),
    "hit_shatter": (179, 154),
}
SUBPARTS = {
    "shard_long": ("glass_shards", (180, 77, 311, 135), (65.5, 29)),
    "shard_mid": ("glass_shards", (80, 150, 181, 203), (50.5, 26.5)),
    "shard_short": ("glass_shards", (226, 197, 303, 235), (38.5, 19)),
    "mote_star": ("lunar_motes", (101, 81, 181, 163), (40, 41)),
    "mote_diamond": ("lunar_motes", (116, 199, 165, 227), (24.5, 14)),
}
ORNAMENTS = ("shard_long", "shard_mid", "shard_short")
SPIN = {"return_arc", *ORNAMENTS}
PARTICLES = {
    "dust": ("shard_long", "shard_mid", "mote_star", "mote_diamond"),
}
# Contact poses follow the heading. The blade and glints stay upright.
UPRIGHT = True
HIT_DIRECTIONAL = True
FRAMES = 24


def glint_strip(source, part, tile):
    # Below alpha 24 the soft edges of adjacent strokes touch. Flood the
    # five islands first, then grow all three masks together into that fringe.
    seeds = {
        "lower": [(77, 269), (316, 194)],
        "upper": [(95, 69), (241, 76)],
        "left": [(40, 171)],
    }
    alpha = source.getchannel("A").load()
    owners = {}
    for name, points in seeds.items():
        for xy in points:
            owners[xy] = name
    for threshold in (24, 1):
        queue = list(owners)
        for x, y in queue:
            for i in range(max(0, x-1), min(source.width, x+2)):
                for j in range(max(0, y-1), min(source.height, y+2)):
                    if (i, j) not in owners and alpha[i, j] >= threshold:
                        owners[i, j] = owners[x, y]
                        queue.append((i, j))

    cx, cy = part["pivot"]
    half = 160
    box = (cx-half, cy-half, cx+half, cy+half)
    width = part["ink"][2] - part["ink"][0]
    part["glint_box"] = box
    part["tile_world_width"] = 1.28 * 2 * half / width
    # Keep the fourth UV empty. Never thumbnail a stroke around its own ink.
    sheet = Image.new("RGBA", (tile * 4, tile))
    arcs = {}
    for index, name in enumerate(seeds):
        mask = Image.new("L", source.size)
        points = []
        for (x, y), owner in owners.items():
            if owner == name:
                mask.putpixel((x, y), 255)
                if alpha[x, y] >= 24:
                    points.append(complex(x + .5 - cx, cy - y - .5))
        centre = sum(points) / len(points)
        angle = round(math.degrees(math.atan2(centre.imag, centre.real)), 3)
        radius = round(sum(map(abs, points)) / len(points), 3)
        arcs[name] = dict(tile=index, pixels=len(points), radius_px=radius, angle_up_deg=angle)
        piece = Image.composite(source, Image.new("RGBA", source.size), mask)
        sheet.paste(piece.crop(box).resize((tile, tile), Image.Resampling.LANCZOS), (index*tile, 0))
    part["glints"] = arcs
    return sheet, (*arcs, None)


def head(stage, n):
    # The eight teeth repeat every 45 degrees. Compensate the measured
    # tooth phases (-3.1, -13.7, +2.7 degrees), then advance 15 degrees
    # per tick independently of the reflections.
    i, angle = n % 3, -15 * n
    return [(NAMES[i], 1.10, 0, 0, angle + (0, 10.6, -5.8)[i])]


def pierce(n):
    # Pin the leading edge of the crescent to the crossing, then let it
    # advance in the outgoing direction. No shattered blade on a pass.
    push = (0, .34, .60, .8, .93, 1)[n]
    slash = ("pierce_slash", .44 + .51 * push, .08 + .61 * push, 0, 0, 1.16)
    if n < 2:
        return [("hit_flash", (.68, .94)[n]), slash]
    return [slash]


def hit(n):
    if n < 2:
        return [("hit_flash", (.90, 1.22)[n])]
    spread = (0, .48, .81, 1)[n - 2]
    return [("hit_shatter", .87 + .67 * spread, .13 * spread, 0)]
