"""Independent ground and billboard clips for painted fields, anchors and passives.

All cuts are unmodified source pixels. A scale of one means a world unit
across the ink (or the rig's measured ring diameter). Ground projection is
left to DST. Only billboards with a specified SPIN need screen-space poses.
"""
from __future__ import annotations

import hashlib
import importlib
import math
from xml.etree import ElementTree as ET

from PIL import Image

from build_art_assets import ROOT, RUNTIME, compile_bank, frame
from build_elemental_flight import MOD_TOOLS, prepare
from build_painted_flights import ELEVEN, SEVEN, SOURCE, FPS, UNIT, split

NEW_CARDS = ("freeze_field", "death_cross", "flashback", "torch", "tiny_ghost")
CARDS = NEW_CARDS + ("deer_decoy", "moon_fall", "shock_ring", "vortex", "guard_ring")
ANGLE_STEPS = 32


def make_bank(card):
    if card not in CARDS:
        raise ValueError(f"Unknown field rig: {card}")
    rig = importlib.import_module("painted_rigs." + card)
    path = (SEVEN if card in NEW_CARDS else ELEVEN) / f"{card}-split-atlas-01-clean.png"
    images, parts = split(card, rig, path)
    for name, source in getattr(rig, "REPLACEMENTS", {}).items():
        if source is None:
            del images[name], parts[name]
            continue
        png = SOURCE / source
        with Image.open(png) as raw:
            image = raw.convert("RGBA")
        box = getattr(rig, "REPLACEMENT_BOX", (0, 0, *image.size))
        px, py = rig.PIVOTS[name]
        image = image.crop(box)
        images[name] = image
        parts[name] = dict(source=png.relative_to(ROOT).as_posix(),
                           sha256=hashlib.sha256(png.read_bytes()).hexdigest(),
                           box=list(box), pivot=(px - box[0], py - box[1]),
                           ink=image.getchannel("A").point(lambda a: 255 if a >= 24 else 0).getbbox())
    bank = f"nw_{card}_layers"
    build, anims = ET.Element("Build", name=bank), ET.Element("Anims")
    circular, spin = set(rig.ROUND), set(rig.SPIN)
    fit = getattr(rig, "FIT", {})
    unknown = (circular | spin | set(fit)) - images.keys()
    if unknown:
        raise ValueError(f"{card}: unbound parts {sorted(unknown)}")
    for name, image in images.items():
        meta = parts[name]
        px, py = meta["pivot"]
        left, top, right, bottom = meta["ink"]
        width, height = fit.get(name, (right - left, bottom - top if name in circular else right - left))
        if not (0 < width <= image.width and 0 < height <= max(image.size)):
            raise ValueError(f"{card}: invalid reference dimensions for {name}")
        meta["basis"] = [width, height]
        frame(build, name, name, image.size, (image.width / 2 - px, image.height / 2 - py))
        clip = ET.SubElement(anims, "anim", name=name, root=bank, framerate=str(FPS))
        poses = getattr(rig, "ANGLE_STEPS", ANGLE_STEPS) if name in spin else 1
        for i in range(poses):
            angle = math.tau * i / poses
            cs, sn = math.cos(angle), math.sin(angle)
            a, b, c, d = cs * UNIT / width, sn * UNIT / width, -sn * UNIT / height, cs * UNIT / height
            # Bound the full registered cell, including a glow beyond the
            # threshold used for fitting, at every rotation.
            x, y = max(px, image.width - px), max(py, image.height - py)
            pose = ET.SubElement(clip, "frame", x="0", y="0",
                                 w=str(math.ceil(2 * (abs(a)*x + abs(c)*y)) + 2),
                                 h=str(math.ceil(2 * (abs(b)*x + abs(d)*y)) + 2))
            ET.SubElement(pose, "element", name=name, layername=name, frame="0", z_index="0",
                          m_a=str(a), m_b=str(b), m_c=str(c), m_d=str(d), m_tx="0", m_ty="0")
    if card in ("death_cross", "flashback", "freeze_field"):
        # A replicated 1s blank clip carries phase to late observers.
        timer = ET.SubElement(anims, "anim", name="clock", root=bank, framerate=str(FPS))
        for _ in range(FPS):
            ET.SubElement(timer, "frame", x="0", y="0", w="2", h="2")
    if hasattr(rig, "progress"):
        rig.progress(build, anims, images, parts, bank, UNIT, FPS)
    return build, anims, images, dict(
        bank=bank, source=path.relative_to(ROOT).as_posix(), sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
        parts=parts, fps=FPS, units_per_world_unit=UNIT, spin=sorted(spin), round=sorted(circular),
        angle_steps=getattr(rig, "ANGLE_STEPS", ANGLE_STEPS), clips=len(anims),
    )


def build_card(card, prepare_only=False, tools=MOD_TOOLS):
    build, anims, images, manifest = make_bank(card)
    bank = manifest["bank"]
    prepare(build, anims, images, manifest, RUNTIME / bank)
    if not prepare_only:
        (ROOT / "test_reports").mkdir(exist_ok=True)
        compile_bank(bank, build, anims, images, tools)
    print(f"{bank}: {len(images)} pieces, {len(anims)} clips, {len(manifest['spin'])} spin sequences")
