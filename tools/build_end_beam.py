"""Compile the two flowing beam strips and the dim, contracting afterimage."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageChops, ImageDraw

from build_art_assets import ROOT, compile_bank, frame
from beam_texture import TEXTURE_POLICY, retain_archive_mip0

BANK = "nw_end_beam"
SOURCE = ROOT / "assets_src/projectiles/split_atlases_eleven_spells_20261213/end_beam-split-atlas-01-clean.png"
PREVIEW = ROOT / "docs/previews/end-beam-star-trail"
MOD_TOOLS = Path("E:/SteamLibrary/steamapps/common/Don't Starve Mod Tools/mod_tools")
FRAMES = 16
SLICES = 4
VISUAL_PARTS = 16
PART_RESAMPLE = 2
STRIP_SIZE = (672, 64)


def cells():
    with Image.open(SOURCE) as sheet:
        if sheet.mode != "RGBA" or sheet.size != (1536, 1024):
            raise ValueError(f"{SOURCE}: expected a 1536 × 1024 RGBA sheet")
        return [sheet.crop((384 * col, round(1024 * row / 3), 384 * (col + 1), round(1024 * (row + 1) / 3)))
                for row in range(3) for col in range(4)]


def loop_strip(tiles, overlap):
    """Blend across the cut in premultiplied colour, including the B → A wrap."""
    width, height = tiles[0].size
    mask = Image.new("L", (overlap, height))
    mask.putdata([round(255 * (1 - math.cos(math.pi*x/(overlap-1))) / 2)
                  for _ in range(height) for x in range(overlap)])
    output = Image.new("RGBA", ((width - overlap) * len(tiles), height))
    for i, tile in enumerate(tiles):
        following = tiles[(i + 1) % len(tiles)]
        seam = Image.composite(following.crop((0, 0, overlap, height)).convert("RGBa"),
                               tile.crop((width-overlap, 0, width, height)).convert("RGBa"), mask)
        x = i * (width - overlap)
        output.paste(tile.crop((overlap, 0, width-overlap, height)), (x, 0))
        output.paste(seam.convert("RGBA"), (x + width - 2*overlap, 0))
    return output


def prepare_art():
    a, b, thread = cells()[:3]
    # The cut ends of A and B include a few transparent columns. Trim those
    # columns only; keep their different wave crests and the painted edges.
    tiles = [tile.crop((36, 104, 357, 260)).resize((384, 64), Image.Resampling.LANCZOS)
             for tile in (a, b)]
    band = loop_strip(tiles, 48)
    # The thin art has no white core. Let the two halves of its cycle scroll
    # with the same material clock, so a segment never jumps back to frame 0.
    filament = thread.crop((52, 118, 328, 226)).resize((768, 64), Image.Resampling.LANCZOS)
    dim = loop_strip([filament], 96)
    assert band.size == dim.size == STRIP_SIZE
    return band, dim


def add_material(build, animations, images, band, prefix):
    # Resample an entire period with wraparound neighbours. Cropping *before*
    # resampling each micro-piece would clamp every filtering footprint.
    periodic = Image.new("RGBA", (band.width * 3, band.height))
    for cycle in range(3):
        periodic.paste(band, (cycle * band.width, 0))
    width = band.width * PART_RESAMPLE
    visual = periodic.resize((width * 3, band.height), Image.Resampling.LANCZOS).crop(
        (width, 0, width * 2, band.height))
    step = band.width // FRAMES
    for n in range(FRAMES):
        key = f"{prefix}_span_{n}"
        image = ImageChops.offset(band, -n * step, 0).crop((0, 0, band.width // SLICES, band.height))
        images[key] = image
        frame(build, key, key, image.size)
    count = VISUAL_PARTS * SLICES
    part_width = width // count
    for n in range(count):
        key = f"{prefix}_tile_{n}"
        image = visual.crop((n*part_width, 0, (n+1)*part_width, band.height))
        images[key] = image
        frame(build, key, key, image.size)

    # A frame advances by exactly four tiles. Share the same 64 symbols
    # across all 1,024 poses instead of packing identical BC3 blocks again.
    for piece in range(SLICES):
        for part in range(-1, VISUAL_PARTS):
            whole = part == -1
            name = f"{prefix}_{piece}" + ("" if whole else f"_part_{part}")
            clip = ET.SubElement(animations, "anim", name=name, root=BANK, framerate="30")
            length = 300 if whole else 300 / VISUAL_PARTS
            for index in range(FRAMES):
                if whole:
                    key = f"{prefix}_span_{(piece * FRAMES // SLICES - index) % FRAMES}"
                else:
                    tile = (piece*VISUAL_PARTS + part - index*count//FRAMES) % count
                    key = f"{prefix}_tile_{tile}"
                pose = ET.SubElement(clip, "frame", x="0", y="0", w=str(length), h="64")
                ET.SubElement(pose, "element", name=key, frame="0", layername="beam", z_index="0",
                              m_a=str(length/images[key].width), m_b="0", m_c="0", m_d="1", m_tx="0", m_ty="0")


def make_bank():
    band, dim = prepare_art()
    build, animations, images = ET.Element("Build", name=BANK), ET.Element("Anims"), {}
    add_material(build, animations, images, band, "beam")
    add_material(build, animations, images, dim, "fade")
    manifest = {"bank": BANK, "source": SOURCE.relative_to(ROOT).as_posix(),
                "source_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
                "frames": FRAMES, "fps": 30, "slices": SLICES,
                "visual_parts_per_slice": VISUAL_PARTS,
                "visual_part_pixels": [band.width * PART_RESAMPLE // (SLICES * VISUAL_PARTS), band.height],
                "visual_horizontal_resample": PART_RESAMPLE,
                "visual_part_native_length": 300 / VISUAL_PARTS,
                "beam_world_length": 2, "beam_world_width": 64/150,
                "materials": {"beam": [[1, 1], [1, 2]], "fade": [[1, 3]]}, "direction": "+X",
                "texture_sampling": TEXTURE_POLICY}
    return build, animations, images, manifest


def preview(images, manifest):
    PREVIEW.mkdir(parents=True, exist_ok=True)
    frames = []
    for index in range(FRAMES):
        scene = Image.new("RGBA", (1000, 280), "#353d37")
        draw = ImageDraw.Draw(scene)
        draw.text((24, 18), "END BEAM / flowing ribbon and fading thread", fill="#ede1cc")
        draw.text((24, 246), "Runtime material preview - not an in-game screenshot", fill="#b8bcb5")
        for part in range(12):
            for prefix, y in (("beam", 74), ("fade", 160)):
                sprite = images[f"{prefix}_span_{(part*4-index)%FRAMES}"].resize((76, 40), Image.Resampling.LANCZOS)
                scene.alpha_composite(sprite, (44+part*76, y))
        frames.append(scene.convert("RGB"))
    frames[0].save(PREVIEW / "preview.png")
    frames[0].save(PREVIEW / "flow.gif", save_all=True, append_images=frames[1:],
                   duration=[33, 33, 34, 33]*4, loop=0, disposal=2)
    (PREVIEW / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--prepare-only", action="store_true")
    parser.add_argument("--no-preview", action="store_true", help="rebuild runtime assets without overwriting preview artifacts")
    args = parser.parse_args()
    build, animations, images, manifest = make_bank()
    if not args.prepare_only:
        compile_bank(BANK, build, animations, images, MOD_TOOLS)
        manifest["texture_packaging"] = retain_archive_mip0(ROOT / f"mod/anim/{BANK}.zip")
    if not args.no_preview:
        preview(images, manifest)
    print(json.dumps(manifest, ensure_ascii=False))


if __name__ == "__main__":
    main()
