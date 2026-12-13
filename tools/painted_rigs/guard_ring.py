"""Bronze and wood 16-angle 35-deg turnaround guards and single-interception debris."""
from __future__ import annotations

import hashlib
import math
from xml.etree import ElementTree as ET

from PIL import Image

from build_art_assets import ROOT, frame
from build_painted_flights import SOURCE

NAMES = (
    "shield_front", "shield_angled", "shield_back", "shield_glow",
    "orbit_arc_a", "orbit_arc_b", "parry_wave_1", "parry_wave_2",
    "parry_sparks", "gold_motes", "shatter_wood", "shatter_burst",
)

TURNAROUND = "guard_ring_turnaround_20261213/guard_ring_16_pitch35-01-clean.png"
TURNAROUND_ANGLES = 16

# Drop the old 3-pose shields, orbital arcs, orbital motes and unsplit parent cells.
REPLACEMENTS = {
    "shield_front": None,
    "shield_angled": None,
    "shield_back": None,
    "orbit_arc_a": None,
    "orbit_arc_b": None,
    "parry_sparks": None,
    "gold_motes": None,
    "shatter_wood": None,
}

# The two crescent clips share their point of contact and use their vertical
# span as a common reference.
ROUND = set()
FIT = {
    "parry_wave_1": (277, 277),
    "parry_wave_2": (271, 271),
}
PIVOTS = {
    "shield_glow": (179, 186),
    "parry_wave_1": (234, 173),
    "parry_wave_2": (266, 169),
    "shatter_burst": (188, 160),
}

# Separate drawings by their eight-connected ink, including the faint
# antialiasing along the diagonal edges. Three planks and a riveted corner
# have independent flight times; the smallest chip stays in the source cell.
SUBPARTS = {
    "wood_1": ("shatter_wood", (41, 28, 192, 197), (75, 84)),
    "wood_2": ("shatter_wood", (206, 53, 312, 182), (53, 64)),
    "wood_3": ("shatter_wood", (47, 184, 159, 287), (56, 51)),
    "wood_4": ("shatter_wood", (223, 150, 320, 280), (49, 65)),
    "spark_1": ("parry_sparks", (170, 38, 304, 185), (67, 73)),
    "spark_2": ("parry_sparks", (120, 76, 174, 175), (27, 50)),
    "spark_3": ("parry_sparks", (191, 162, 328, 221), (68, 29)),
    "spark_4": ("parry_sparks", (85, 201, 153, 266), (34, 32)),
    "spark_5": ("parry_sparks", (173, 242, 227, 290), (27, 24)),
}
ISOLATE = {
    "wood_1": (37, 84),
    "wood_2": (58, 20),
    "wood_3": (43, 36),
    "wood_4": (36, 70),
    "spark_1": (77, 49),
    "spark_3": (78, 15),
}
SPIN = {key for key in SUBPARTS if key.startswith(("wood_", "spark_"))}


def progress(build, anims, images, parts, bank, unit, fps):
    """Register all 16 elevated-camera shield angles with one shared basis width."""
    sheet_path = SOURCE / TURNAROUND
    digest = hashlib.sha256(sheet_path.read_bytes()).hexdigest()
    source_rel = sheet_path.relative_to(ROOT).as_posix()
    with Image.open(sheet_path) as raw:
        sheet = raw.convert("RGBA")
    if sheet.size != (1024, 1024):
        raise ValueError(f"guard_ring: expected 1024x1024 turnaround sheet, got {sheet.size}")
    cw, ch = sheet.width // 4, sheet.height // 4
    crops = []
    for index in range(TURNAROUND_ANGLES):
        row, col = divmod(index, 4)
        ox, oy = col * cw, row * ch
        cell = sheet.crop((ox, oy, ox + cw, oy + ch))
        ink = cell.getchannel("A").point(lambda a: 255 if a >= 24 else 0).getbbox()
        if not ink:
            raise ValueError(f"guard_ring: empty turnaround cell {index}")
        # Trim transparent gutter while keeping a 4 px pad for soft edge pixels.
        pad = 4
        x0 = max(0, ink[0] - pad)
        y0 = max(0, ink[1] - pad)
        x1 = min(cw, ink[2] + pad)
        y1 = min(ch, ink[3] + pad)
        trimmed = cell.crop((x0, y0, x1, y1))
        local_ink = (ink[0] - x0, ink[1] - y0, ink[2] - x0, ink[3] - y0)
        pivot = ((local_ink[0] + local_ink[2]) / 2, (local_ink[1] + local_ink[3]) / 2)
        crops.append((index, [row + 1, col + 1], [ox + x0, oy + y0, ox + x1, oy + y1],
                      trimmed, local_ink, pivot))
    # Use pose 0 (0 deg front view) ink width as the common world-unit basis so
    # 35-deg vertical foreshortening across all 16 angles stays physically intact.
    basis = crops[0][4][2] - crops[0][4][0]
    scale = unit / basis
    for index, cell_rc, box, image, ink, (px, py) in crops:
        name = f"shield_{index}"
        images[name] = image
        parts[name] = dict(
            source=source_rel, sha256=digest, cell=cell_rc, box=box,
            ink=ink, pivot=(px, py), basis=[basis, basis],
        )
        frame(build, name, name, image.size, (image.width / 2 - px, image.height / 2 - py))
        clip = ET.SubElement(anims, "anim", name=name, root=bank, framerate=str(fps))
        rx, ry = max(px, image.width - px), max(py, image.height - py)
        pose = ET.SubElement(
            clip, "frame", x="0", y="0",
            w=str(math.ceil(2 * scale * rx) + 2),
            h=str(math.ceil(2 * scale * ry) + 2),
        )
        ET.SubElement(
            pose, "element", name=name, layername=name, frame="0", z_index="0",
            m_a=str(scale), m_b="0", m_c="0", m_d=str(scale), m_tx="0", m_ty="0",
        )
