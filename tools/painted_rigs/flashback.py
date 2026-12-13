"""A single clock clip. Rotate the same unwrapped quarter around its exact origin."""
import math
from xml.etree import ElementTree as ET

import numpy as np
from PIL import Image

from build_art_assets import frame

NAMES = ("ring_bg_360", "ring_full_360", "arc_90", "arc_head_35",
         "diamond_idle", "diamond_peak", "wisp_idle", "wisp_recall",
         "motes", "implode_arcs", "teleport_flash", "teleport_ring")
ROUND = ("ring_bg_360", "ring_full_360", "teleport_ring")
PIVOTS = {"wisp_idle": (190, 285), "wisp_recall": (185, 305)}
ISLANDS = {"motes": ("star", 3), "implode_arcs": ("arc", 3)}
SPIN = set()


def progress(build, anims, images, parts, bank, unit, fps):
    # Reuse 45 two-degree cuts rather than storing 180 full-size rings.
    # Normalize the measured ink first so a quarter turn has no radial drift.
    scale = unit / 304
    clip = ET.SubElement(anims, "anim", name="countdown", root=bank, framerate=str(fps))
    x, y, r, b = parts["ring_full_360"]["ink"]
    ring = images["ring_full_360"].transform((352, 352), Image.Transform.AFFINE,
        ((r-x)/304, 0, x-24*(r-x)/304, 0, (b-y)/304, y-24*(b-y)/304),
        resample=Image.Resampling.BICUBIC)
    quadrant = np.array(ring.crop((176, 0, 352, 176)))
    yy, xx = np.indices((176, 176))
    angle = np.degrees(np.arctan2(xx+.5, 175.5-yy))
    for step in range(45):
        key = f"sector_{step}"
        pixels = quadrant.copy()
        pixels[:, :, 3] = np.where(angle >= 2*step, pixels[:, :, 3], 0)
        images[key] = Image.fromarray(pixels)
        frame(build, key, key, images[key].size, (88, -88))
    for tick in range(180):
        pose = ET.SubElement(clip, "frame", x="0", y="0", w="360", h="360")
        first, cut = divmod(tick, 45)
        for i in range(first, 4):
            key = f"sector_{cut if i == first else 0}"
            c, s = math.cos(i*math.pi/2)*scale, math.sin(i*math.pi/2)*scale
            ET.SubElement(pose, "element", name=key, layername="quarter_"+str(i),
                          frame="0", z_index=str(i), m_a=str(c), m_b=str(s),
                          m_c=str(-s), m_d=str(c), m_tx="0", m_ty="0")
