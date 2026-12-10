"""Compile the grounded elemental trails and the original lightning into the DST bank."""
import math
from pathlib import Path
from xml.etree import ElementTree as ET

import numpy as np
from PIL import Image, ImageOps

import build_art_assets as art

BANK = "nw_elemental_trail_particles"
SOURCES = art.ROOT / "assets_src/projectiles"
LIGHTNING = SOURCES / "elemental_trails_review_20261210/particle-atlas.png"
GROUNDED = SOURCES / "elemental_trails_grounded_review_20261210/火水原画.png"
TOOLS = Path("E:/SteamLibrary/steamapps/common/Don't Starve Mod Tools/mod_tools")
PIXELS = 150
RESAMPLE = Image.Resampling.LANCZOS


def cell(sheet, columns, row, col):
    w, h = sheet.size
    tile = sheet.crop((w * col // columns, h * row // 3, w * (col + 1) // columns, h * (row + 1) // 3))
    alpha = tile.getchannel("A")
    box = alpha.point(lambda value: 255 if value > 6 else 0).getbbox()
    if box is None:
        raise ValueError(f"Empty particle cell {row}, {col}")
    return tile.crop(box)


def flame_frames(sheet):
    # Morph the hand-drawn contours scanline by scanline to keep the root still.
    side = 152
    xx, yy = np.meshgrid(np.arange(side), np.arange(side))
    originals = []
    for col in range(4):
        canvas = Image.new("RGBA", (side, side))
        sprite = ImageOps.contain(cell(sheet, 4, 0, col), (150, 145), RESAMPLE)
        canvas.alpha_composite(sprite, ((side - sprite.width) // 2, side - sprite.height))
        rgba = np.asarray(canvas, dtype=float) / 255
        rgba[:, :, :3] *= rgba[:, :, 3, None]
        center = np.full(side, side / 2)
        radius = np.ones(side)
        for row, alpha in enumerate(rgba[:, :, 3]):
            solid = np.flatnonzero(alpha > .17)
            if solid.size:
                center[row] = (solid[0] + solid[-1]) / 2
                radius[row] = max(1., (solid[-1] - solid[0]) / 2)
        originals.append((rgba, center, radius))

    def warp(drawing, positions):
        pixels, center, radius = drawing
        x = np.clip(center[:, None] + radius[:, None] * positions, 0, side - 1.00001)
        left = x.astype(int)
        fraction = (x - left)[:, :, None]
        return pixels[yy, left] * (1 - fraction) + pixels[yy, left + 1] * fraction

    for index in range(16):
        pose, subframe = divmod(index, 4)
        first, second = originals[pose], originals[(pose + 1) % 4]
        t = subframe / 4
        t *= t * (3 - 2 * t)
        center = first[1] * (1 - t) + second[1] * t
        radius = first[2] * (1 - t) + second[2] * t
        lean = 3 * np.sin(math.tau * index / 16 + yy / 35) * ((side - 1 - yy) / side) ** 1.6
        positions = (xx - center[:, None] - lean) / radius[:, None]
        rgba = warp(first, positions) * (1 - t) + warp(second, positions) * t
        rgba[:, :, :3] /= np.maximum(rgba[:, :, 3, None], .0001)
        yield Image.fromarray(np.uint8(np.clip(rgba * 255, 0, 255)))


def colour_water(sprite, ground):
    data = np.array(sprite)
    tone = data[:, :, 1].astype(float) / 255
    if ground:
        brush = np.clip((tone - .55) * 4.5, 0, 1)
        bright = np.maximum(tone - .38, 0)
        for c, (base, tint, gloss, glint) in enumerate(((26, 69, 122, 105), (73, 98, 107, 82), (86, 109, 100, 70))):
            data[:, :, c] = np.clip(base + tint * tone + gloss * bright + brush * glint, 0, 255)
    else:
        for c, (lo, hi) in enumerate(((23, 235), (63, 252), (83, 255))):
            data[:, :, c] = lo + (hi - lo) * np.sqrt(tone)
    return Image.fromarray(data)


def build():
    original = Image.open(LIGHTNING).convert("RGBA")
    grounded = Image.open(GROUNDED).convert("RGBA")
    build_xml = ET.Element("Build", name=BANK)
    animation_xml = ET.Element("Anims")
    images = {}

    def register(name, sprite):
        images[name] = sprite
        art.frame(build_xml, name, name, sprite.size)

    def clip(name, frames, fps=30):
        sequence = ET.SubElement(animation_xml, "anim", name=name, root=BANK, framerate=str(fps))
        for symbol, angle, vertical in frames:
            c, s = math.cos(angle), math.sin(angle)
            shot = ET.SubElement(sequence, "frame", x="0", y=str(vertical), w="218", h="218")
            ET.SubElement(shot, "element", name=symbol, frame="0", layername=name, z_index="0",
                          m_a=str(c), m_b=str(s), m_c=str(-s), m_d=str(c), m_tx="0", m_ty=str(vertical))

    flames = []
    for i, pose in enumerate(flame_frames(grounded)):
        symbol = f"flamepose{i:02}"
        register(symbol, pose)
        flames.append((symbol, 0, -pose.height / 2))
    clip("flamecurl", flames, fps=24)

    for i, name in enumerate(("pool1", "pool2", "pool3", "pool4", "raindrop", "watercrown", "waterring", "glowember")):
        sprite = cell(grounded, 4, 1 + i // 4, i % 4)
        if name != "glowember":
            sprite = colour_water(sprite, i < 4)
        sprite = ImageOps.contain(sprite, (PIXELS, PIXELS), RESAMPLE)
        register(name, sprite)
        clip(name, [(name, 0, -sprite.height / 2 if name == "watercrown" else 0)])

    for col, (name, start, end) in enumerate((("arc_a", 1, -2), ("arc_b", -2, 1), ("flash", -24, 23))):
        # Preserve the source bounds and timing used in the approved lightning.
        w, h = original.size
        sprite = original.crop((col * w // 3, h * 2 // 3, (col + 1) * w // 3, h))
        sprite = ImageOps.contain(sprite.crop(sprite.getchannel("A").getbbox()), (PIXELS, PIXELS), RESAMPLE)
        register(name, sprite)
        clip(name, [(name, math.radians(start + (end - start) * i / 11), 0) for i in range(12)])

    art.RUNTIME = art.ROOT / "dist/trail-particle-build"
    art.compile_bank(BANK, build_xml, animation_xml, images, TOOLS)


if __name__ == "__main__":
    build()
