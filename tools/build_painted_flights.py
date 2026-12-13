"""Slice the approved 4×3 flight sheets and compile the client banks.

Run with zero or more card IDs.  A rig supplies named parts, measured pivots,
flight poses and contact poses.  It never has to paint or resample a source.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib
import json
import math
import subprocess
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image

from animation_atlas import validate_ktex
from build_art_assets import ROOT, RUNTIME, compile_bank, frame
from build_elemental_flight import MOD_TOOLS, prepare

SOURCE = ROOT / "assets_src/projectiles"
SEVEN = SOURCE / "split_atlases_seven_new_spells_20261213"
FIVE = SOURCE / "split_atlases_five_spells_20261213"
THREE = SOURCE / "split_atlases_three_spells_20261213"
ELEVEN = SOURCE / "split_atlases_eleven_spells_20261213"
FLIGHTS = ("star_vortex", "glass_disc", "tri_electric", "bee_swarm")
SHEETS = {
    **{card: SEVEN / f"{card}-split-atlas-01-clean.png" for card in ("cursed_orb", "swapper")},
    "gust": FIVE / "gust-split-atlas-01.png",
    "spore_ball": FIVE / "spore_ball-split-atlas-01.png",
    "grow_orb": FIVE / "grow_orb-split-atlas-01.png",
    "heal_bolt": FIVE / "heal_bolt-split-atlas-02-clean.png",
    "scatter": THREE / "scatter-split-atlas-01.png",
    "fire": THREE / "fire-split-atlas-01.png",
    "frost": THREE / "frost-split-atlas-01-clean.png",
    **{card: ELEVEN / f"{card}-split-atlas-01-clean.png" for card in FLIGHTS},
    "fireflies": SOURCE / "split_atlases_fireflies_redesign_20261213/fireflies_a-split-atlas-01-clean.png",
}
FPS, DIRECTIONS, UNIT = 30, 128, 150
TILE = 128


def component(image, seed):
    """Keep just the eight-connected island containing a local RGBA crop seed."""
    w, h = image.size
    sx, sy = seed
    alpha = image.getchannel("A").load()
    if not (0 <= sx < w and 0 <= sy < h and alpha[sx, sy]):
        raise ValueError(f"Component seed {seed} does not point to ink")
    mask = Image.new("L", image.size)
    seen = mask.load()
    seen[sx, sy] = 255
    stack = [seed]
    while stack:
        x, y = stack.pop()
        for j in range(max(0, y-1), min(h, y+2)):
            for i in range(max(0, x-1), min(w, x+2)):
                if not seen[i, j] and alpha[i, j]:
                    seen[i, j] = 255
                    stack.append((i, j))
    return Image.composite(image, Image.new("RGBA", image.size), mask)


def split_sheet(card, rig, sheet_path, names):
    """Keep all ink, including soft alpha. Ignore the transparent matte for sizing."""
    images, parts = {}, {}
    if len(names) != 12 or len(set(names)) != 12:
        raise ValueError(f"{card}: each of the twelve cells needs a unique name")
    with Image.open(sheet_path) as sheet:
        if sheet.mode != "RGBA" or sheet.size != (1536, 1024):
            raise ValueError(f"{card}: expected a 1536 × 1024 RGBA sheet")
        for i, key in enumerate(names):
            row, col = divmod(i, 4)
            box = [384 * col, round(1024 * row / 3), 384 * (col + 1), round(1024 * (row + 1) / 3)]
            # The tip of the pink wisp crosses into the transparent margin of
            # the dew cell. Move only this seam, without cutting either drawing.
            if card == "heal_bolt" and row == 1 and col < 2:
                box[2 if col == 0 else 0] = 412
            image = sheet.crop(box)
            ink = image.getchannel("A").point(lambda a: 255 if a >= 24 else 0).getbbox()
            if not ink:
                raise ValueError(f"{card}: empty {key}")
            x, y, r, b = ink
            cx, cy = rig.PIVOTS.get(key, ((x + r) / 2 + box[0] - 384 * col, (y + b) / 2))
            pivot = (cx + 384 * col - box[0], cy)
            parts[key] = dict(cell=[row + 1, col + 1], box=box, ink=ink, pivot=pivot)
            images[key] = image
    return images, parts


def split(card, rig, sheet_path=None):
    images, parts = split_sheet(card, rig, sheet_path or SHEETS[card], rig.NAMES)
    for source, names in getattr(rig, "EXTRA_SHEETS", {}).items():
        if images.keys() & set(names):
            raise ValueError(f"{card}: duplicate part names in {source}")
        extra, cells = split_sheet(card, rig, SOURCE / source, names)
        images.update(extra)
        parts.update(cells)
    if hasattr(rig, "ISLANDS"):
        from painted_rigs.seven import islands
        islands(images, parts, rig.ISLANDS)
    # A pair of wings shares one cell, but each wing turns about its own
    # joint. Keep the complete cell as well as the two unmodified sub-crops.
    for key, (parent, crop, pivot) in getattr(rig, "SUBPARTS", {}).items():
        x, y, r, b = crop
        source = images[parent]
        if key in images or not (0 <= x < r <= source.width and 0 <= y < b <= source.height):
            raise ValueError(f"{card}: invalid sub-crop {key}")
        image = source.crop(crop)
        seed = getattr(rig, "ISOLATE", {}).get(key)
        if seed is not None:
            image = component(image, seed)
        ink = image.getchannel("A").point(lambda a: 255 if a >= 24 else 0).getbbox()
        if not ink:
            raise ValueError(f"{card}: empty sub-crop {key}")
        ox, oy, *_ = parts[parent]["box"]
        parts[key] = dict(parent=parent, cell=parts[parent]["cell"],
                          box=[ox+x, oy+y, ox+r, oy+b], ink=ink, pivot=pivot)
        images[key] = image
    return images, parts


def strip(images, parts, keys, scales=None):
    """Pack 1, 2 or 4 equal UV cells. A world width denotes the whole 128px tile."""
    if len(keys) not in (1, 2, 4):
        raise ValueError("Particle sheets require a power-of-two column count")
    if scales is not None and (len(scales) != len(keys) or not all(0 < s <= 1 for s in scales)):
        raise ValueError("Expected one scale in (0, 1] per particle tile")
    sheet = Image.new("RGBA", (len(keys) * TILE, TILE))
    for i, key in enumerate(keys):
        x, y, r, b = parts[key]["ink"]
        tile = images[key].crop((max(0, x-4), max(0, y-4), r+4, b+4))
        # Select the UV at birth. Earlier gold strands then keep their size
        # while the pod opens, instead of widening the entire existing trail.
        side = round((TILE-4)*(scales[i] if scales else 1))
        tile.thumbnail((side, side), Image.Resampling.LANCZOS)
        sheet.paste(tile, (TILE*i + (TILE-tile.width)//2, (TILE-tile.height)//2))
    return sheet


def make_bank(card):
    rig = importlib.import_module("painted_rigs." + card)
    bank, path = "nw_" + card, SHEETS[card]
    images, parts = split(card, rig)
    # Record the approved cell in the source manifest but never put a
    # projectile shadow into a build, animation, or selectable studio clip.
    images.pop("shadow", None)
    scales = getattr(rig, "PARTICLE_SCALES", {})
    strips = {k: strip(images, parts, keys, scales.get(k)) for k, keys in rig.PARTICLES.items()}
    particles = dict(rig.PARTICLES)
    if card == "glass_disc":
        strips["glint"], particles["glint"] = rig.glint_strip(images.pop("spin_ring"), parts["spin_ring"], TILE)
        images.pop("cut_a")
        images.pop("cut_b")
    # Supplemental brushes live in the particle strips only. Keep the named
    # ornaments (such as the attached tail root) in the animation bank.
    extra_sheets = []
    for source, names in getattr(rig, "EXTRA_SHEETS", {}).items():
        sheet = SOURCE / source
        extra_sheets.append(dict(source=sheet.relative_to(ROOT).as_posix(),
                                 sha256=hashlib.sha256(sheet.read_bytes()).hexdigest(), parts=names))
        for key in names:
            if key not in getattr(rig, "ORNAMENTS", ()):
                images.pop(key)
    build, anims = ET.Element("Build", name=bank), ET.Element("Anims")
    for key, image in images.items():
        x, y = parts[key]["pivot"]
        frame(build, key, key, image.size, (image.width / 2 - x, image.height / 2 - y))

    def clip(name):
        return ET.SubElement(anims, "anim", name=name, root=bank, framerate=str(FPS))

    def pose(seq, layers, direction, upright_left=False):
        # Parts in front come first (DST z_index). Offsets are in world units
        # from the measured pivot. Angles are clockwise in drawing coordinates.
        f = ET.SubElement(seq, "frame", x="0", y="0")
        max_x, max_y = 0, 0
        cs, sn = math.cos(direction), math.sin(direction)
        # Mirror the *whole* pose in its local flight axis before rotation.
        # Keep the left-facing pose upright, including wings or a glowing slit.
        flip = -1 if upright_left and cs < -1e-9 else 1
        for layer in layers:
            key, width, *options = layer
            x, y, turn, stretch = (options + [0, 0, 0, 1][len(options):])
            pivot_x, pivot_y = parts[key]["pivot"]
            left, _, right, _ = parts[key]["ink"]
            m = UNIT * width / (right - left)
            angle = direction + flip * math.radians(turn)
            a, b = math.cos(angle)*m, math.sin(angle)*m
            c, d = -b*stretch*flip, a*stretch*flip
            y *= flip
            tx, ty = UNIT*(x*cs-y*sn), UNIT*(x*sn+y*cs)
            w, h = images[key].size
            for u in (-pivot_x, w-pivot_x):
                for v in (-pivot_y, h-pivot_y):
                    max_x = max(max_x, abs(a*u+c*v+tx))
                    max_y = max(max_y, abs(b*u+d*v+ty))
            ET.SubElement(f, "element", name=key, layername=key, frame="0", z_index=str(len(f)),
                          **{"m_"+k: f"{value:.8g}" for k, value in zip(
                              ("a","b","c","d","tx","ty"), (a,b,c,d,tx,ty))})
        f.set("w", str(math.ceil(2*max_x)+2))
        f.set("h", str(math.ceil(2*max_y)+2))

    for key in (*rig.NAMES, *getattr(rig, "ORNAMENTS", ())):
        if key not in images:
            continue
        seq = clip(key)
        # Each detached ornament has one world unit of visible ink at scale 1.
        # Billboard transforms don't rotate in screen space. Seek a pose instead.
        count = 32 if key in rig.SPIN else 1
        for i in range(count):
            pose(seq, [(key, 1, 0, 0, 0, getattr(rig, "STRETCH", {}).get(key, 1))], math.tau*i/count)
    stages = 3 if card in ("spore_ball", "grow_orb") else 1
    directional_hit = getattr(rig, "HIT_DIRECTIONAL", card == "gust")
    directional_frames = getattr(rig, "HIT_DIRECTIONAL_FRAMES", 6 if directional_hit else 0)
    contacts = {"hit": rig.hit}
    insect = hasattr(rig, "hover")
    upright_left = getattr(rig, "UPRIGHT_LEFT", insect)
    if hasattr(rig, "pierce"):
        contacts["pierce"] = rig.pierce
    for i in range(DIRECTIONS):
        angle = math.tau * i / DIRECTIONS
        for stage in range(1, stages+1):
            suffix = f"_{stage}" if stages > 1 else ""
            seq = clip(f"{card}{suffix}_dir_{i}")
            for n in range(rig.FRAMES):
                pose(seq, rig.head(stage, n), 0 if rig.UPRIGHT else angle, upright_left)
        if insect:
            seq = clip(f"{card}_hover_dir_{i}")
            for n in range(rig.HOVER_FRAMES):
                pose(seq, rig.hover(n), angle, True)
        for event, drawing in contacts.items():
            seq = clip(f"{card}_{event}_dir_{i}")
            for n in range(6):
                # A rupturing cap keeps its flight heading until the upright plume opens.
                pose(seq, drawing(n), angle if n < directional_frames else 0,
                     upright_left and not insect)
    manifest = dict(bank=bank, source=path.relative_to(ROOT).as_posix(),
                    sha256=hashlib.sha256(path.read_bytes()).hexdigest(), parts=parts,
                    fps=FPS, units_per_world_unit=UNIT, directions=DIRECTIONS, stages=stages,
                    head_frames=rig.FRAMES, impact_frames=6, spin=sorted(rig.SPIN),
                    particles=particles, tile_size=TILE, clips=len(anims))
    if extra_sheets:
        manifest["extra_sheets"] = extra_sheets
    if scales:
        manifest["particle_scales"] = scales
    if "pierce" in contacts:
        manifest["pierce_frames"] = 6
    if upright_left:
        manifest["orientation"] = "upright_left"
    if insect:
        manifest["hover_frames"] = rig.HOVER_FRAMES
    if "shadow" in parts:
        manifest["excluded"] = ["shadow"]
    return build, anims, images, manifest, strips


def build_card(card, tools=MOD_TOOLS, prepare_only=False):
    build, anims, images, manifest, strips = make_bank(card)
    bank = manifest["bank"]
    folder = RUNTIME / bank
    prepare(build, anims, images, manifest, folder)
    if card == "glass_disc":
        ring = manifest["parts"]["spin_ring"]
        print(f"glint: {ring['glint_box']}, width {ring['tile_world_width']:.6f}, {ring['glints']}")
    (ROOT / "test_reports").mkdir(exist_ok=True)
    for channel, strip_image in strips.items():
        png = folder / f"{bank}_{channel}.png"
        strip_image.save(png)
        if not prepare_only:
            output = ROOT / "mod/fx" / f"{png.stem}.tex"
            output.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run([str(tools / "tools/bin/TextureConverter.exe"), "--swizzle",
                            "--format", "bc3", "--platform", "opengl", "--premultiply",
                            "-i", str(png), "-o", str(output)], check=True, timeout=30)
            validate_ktex(output.read_bytes(), output.name)
    if not prepare_only:
        compile_bank(bank, build, anims, images, tools)
    print(f"{bank}: {len(images)} pieces, {len(anims)} clips, {len(strips)} particle textures")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cards", nargs="*", help="Card IDs (default: all sheets)")
    parser.add_argument("--mod-tools", type=Path, default=MOD_TOOLS)
    parser.add_argument("--prepare-only", action="store_true")
    args = parser.parse_args()
    for card in args.cards or SHEETS:
        if card not in SHEETS:
            parser.error(f"Unknown card: {card}")
        build_card(card, args.mod_tools, args.prepare_only)
