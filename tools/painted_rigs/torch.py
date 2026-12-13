"""Warm light layers for the native held, planted and floating wand clips."""
import math
from copy import deepcopy
from xml.etree import ElementTree as ET

NAMES = ("halo_1", "halo_2", "ring_a", "ring_b",
         "wide_halo", "core_gleam", "sparkle_a", "sparkle_b",
         "soft_motes", "diamond_motes", "ignite_ring", "fade_motes")
ROUND = NAMES[:4]
PIVOTS = {}
ISLANDS = {"soft_motes": ("soft", 2), "diamond_motes": ("diamond", 2)}
SPIN = set()


def add_wand_clips(build, animations):
    """Use the head's exact affine transform, including the tilt of planted wands.

    The build just declares empty sockets. The wand overrides them with the
    existing nw_torch_layers symbols and their registered centres at runtime.
    """
    from build_art_assets import frame
    from build_painted_flights import SEVEN, split
    from painted_rigs import torch

    _, parts = split("torch", torch, SEVEN / "torch-split-atlas-01-clean.png")
    layers = ("halo_1", "halo_2", "ring_a", "ring_b", "wide_halo", "core_gleam",
              "soft1", "soft2", "diamond1")
    for key in layers:
        frame(build, "glow_" + key, "anchor", (4, 4))

    for base in list(animations):
        if not base.get("name").startswith(("ground_", "held_", "floating_")):
            continue
        clip = ET.SubElement(animations, "anim", dict(base.attrib, name=base.get("name")+"_glow"))
        original = base.find("frame")
        head = original.find("element[@name='head']")
        a, b, c, d, tx, ty = (float(head.get("m_"+k)) for k in ("a", "b", "c", "d", "tx", "ty"))
        # Keep one set of bounds for the whole loop, regardless of mote phase.
        cx, cy, w, h = (float(original.get(k)) for k in ("x", "y", "w", "h"))
        margin = 176 * math.hypot(a, b)
        left, right = min(cx-w/2, tx-margin), max(cx+w/2, tx+margin)
        top, bottom = min(cy-h/2, ty-margin), max(cy+h/2, ty+margin)
        for i in range(90):
            pose = deepcopy(original)
            clip.append(pose)
            pose.attrib.update(x=str((left+right)/2), y=str((top+bottom)/2),
                               w=str(math.ceil(right-left)), h=str(math.ceil(bottom-top)))
            for el in pose:
                el.set("z_index", str(int(el.get("z_index"))+4))

            def layer(key, order, width, x=0, y=0):
                l, t, r, bot = parts[key]["ink"]
                sx = width / (r-l)
                sy = width / (bot-t) if key in ROUND else sx
                name = "glow_" + key
                ET.SubElement(pose, "element", name=name, layername=name, frame="0",
                              z_index=str(order), m_a=str(a*sx), m_b=str(b*sx),
                              m_c=str(c*sy), m_d=str(d*sy),
                              m_tx=str(tx+a*x+c*y), m_ty=str(ty+b*x+d*y))

            phase = i / 90
            wave = math.sin(phase * math.tau)
            # Backlight the opaque crown. Only the small gleam and motes
            # cross in front of it, leaving the gem or wood clearly visible.
            layer("halo_1", 9, 185 + 9*wave)
            layer("halo_2", 10, 211 + 12*wave)
            layer("ring_a", 11, 157 + 8*wave)
            layer("ring_b", 12, 183 - 6*wave)
            layer("wide_halo", 13, 235 + 9*wave)
            layer("core_gleam", 3, 68 + 5*wave)
            for j, key in enumerate(("soft1", "soft2", "diamond1")):
                u = (phase + j/3) % 1
                x = (-74, 68, 30)[j] + 15*math.sin(math.tau*u+j)
                layer(key, j, max(.1, (13 if j==2 else 11)*math.sin(math.pi*u)), x, 62-158*u)
