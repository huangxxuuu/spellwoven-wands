"""Compile the registered advancing star, connector, contact and terminal art."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageChops, ImageDraw

from build_art_assets import ROOT, compile_bank, frame
from beam_texture import TEXTURE_POLICY, retain_archive_mip0
from native_animation import NativeAnimation, read_animation, read_build, texture
from build_end_beam import cells, prepare_art, SOURCE, FRAMES as BEAM_FRAMES, SLICES

BANK = "nw_end_beam_head"
LEGACY_HEAD = ROOT / "assets_src/projectiles/end_beam_head_v3_20261114"
LEGACY_BAND = ROOT / "assets_src/projectiles/end_beam_v2_20261114/source-01.png"
PREVIEW = ROOT / "docs/previews/end-beam-star-head"
MOD_TOOLS = Path("E:/SteamLibrary/steamapps/common/Don't Starve Mod Tools/mod_tools")
FRAMES = 12
FPS = 30
LEGACY_STAR_SCALE = 1.12
CONNECTOR_HEIGHT = 64
CONNECTOR_LENGTH = 80
CONNECTOR_END_SCALE = .85


def legacy_connector(band, piece, index):
    """Keep the actual beam edge; taper the continuing painted UV window.

    The first column is deliberately identical, including alpha and vertical
    core position. The white core then gently settles at the star's registered
    centre. There is no separately faded overlap or median-height assumption.
    """
    shifted = ImageChops.offset(band, round(index*band.width/BEAM_FRAMES), 0)
    edge = (piece+1)*(band.width//SLICES)-1
    image = Image.new("RGBA", (CONNECTOR_LENGTH, CONNECTOR_HEIGHT))
    for x in range(CONNECTOR_LENGTH):
        t = x/(CONNECTOR_LENGTH-1)
        easing = t*t*(3-2*t)
        # The beam displays 168 source pixels over 300 native animation units.
        source_x = (edge+round(x*(band.width//SLICES)/300)) % band.width
        column = shifted.crop((source_x, 0, source_x+1, band.height))
        if x == 0:
            image.paste(column, (0, 0))
            continue
        core = [y for y in range(band.height)
                if min(column.getpixel((0,y))[:3]) >= 210 and column.getpixel((0,y))[3] >= 192]
        core_y = (min(core)+max(core)+1)/2 if core else band.height/2
        scale = 1-(1-CONNECTOR_END_SCALE)*easing
        offset = (band.height/2-core_y)*scale*easing
        column = column.transform((1, band.height), Image.Transform.AFFINE,
                                  (1, 0, 0, 0, 1/scale, band.height/2-(band.height/2+offset)/scale),
                                  Image.Resampling.BICUBIC)
        image.paste(column, (x, 0))
    return image


def clean(image):
    image = image.convert("RGBA")
    image.putalpha(image.getchannel("A").point(lambda a: 0 if a <= 2 else min(255, round(a*255/254))))
    return image


def add_legacy_cross(build, animations, images):
    # The independent cross warning uses the former symmetric turning star
    # as its replicated countdown, plus the first two old arm materials.
    registration = json.loads((LEGACY_HEAD / "registration.json").read_text(encoding="utf-8"))
    source_path = LEGACY_HEAD / registration["source"]
    source = clean(Image.open(source_path))
    poses = registration["frames"]
    assert len(poses) == FRAMES
    # A single source scale preserves authored size changes. Registration
    # translates each white core to the origin, not each asymmetrical bbox.
    radius = 0
    for pose in poses:
        left, top, right, bottom = pose["box"]
        px, py = pose["pivot"]
        for y in range(top, bottom):
            for x in range(left, right):
                if source.getpixel((x, y))[3] > 8:
                    radius = max(radius, math.hypot(x-px, y-py))
    scale = 40/radius
    for index, pose in enumerate(poses):
        px, py = pose["pivot"]
        left, top, _, _ = pose["box"]
        cutout = source.crop(pose["box"])
        # Each output comes from a different authored frame. These transforms
        # only register/resample the frames, never synthesize missing poses.
        image = cutout.transform((96, 96), Image.Transform.AFFINE,
                                 (1/scale, 0, px-left-48/scale, 0, 1/scale, py-top-48/scale),
                                 Image.Resampling.BICUBIC)
        key = f"legacy_star_{index}"
        images[key] = image
        frame(build, key, key, image.size)
    clip = ET.SubElement(animations, "anim", name="legacy_head", root=BANK, framerate=str(FPS))
    for index in range(FRAMES):
        pose = ET.SubElement(clip, "frame", x="0", y="0", w="108", h="108")
        # Rotation is already painted into these twelve poses. Adding a second
        # matrix turn would double the spin and collapse the apparent cycle.
        ET.SubElement(pose, "element", name=f"legacy_star_{index}", frame="0", layername="star", z_index="0",
                      m_a=str(LEGACY_STAR_SCALE), m_b="0", m_c="0", m_d=str(LEGACY_STAR_SCALE), m_tx="0", m_ty="0")
    band = clean(Image.open(LEGACY_BAND)).crop((100, 112, 935, 276)).resize((768, 64), Image.Resampling.LANCZOS)
    mask = Image.new("L", (96, 64))
    mask.putdata([round(255 * (1 - math.cos(math.pi*x/95)) / 2) for _ in range(64) for x in range(96)])
    band.paste(Image.composite(band.crop((0, 0, 96, 64)), band.crop((672, 0, 768, 64)), mask), (672, 0))
    band = band.crop((96, 0, 768, 64))
    for piece in range(2):
        clip = ET.SubElement(animations, "anim", name=f"legacy_connector_{piece}", root=BANK, framerate=str(FPS))
        for index in range(BEAM_FRAMES):
            key = f"legacy_connector_{piece}_{index}"
            images[key] = legacy_connector(band, piece, index)
            frame(build, key, key, images[key].size)
            pose = ET.SubElement(clip, "frame", x="0", y="0", w=str(CONNECTOR_LENGTH), h=str(CONNECTOR_HEIGHT))
            ET.SubElement(pose, "element", name=key, frame="0", layername="connector", z_index="0",
                          m_a="1", m_b="0", m_c="0", m_d="1", m_tx="0", m_ty="0")


# Centre of the dense white core of each authored star, in cell coordinates.
STAR_PIVOTS = ((275, 163), (266, 165), (262, 166))
RINGS = {"blast_ring": (8, (207, 177), 142.75), "blast_fade": (11, (186, 155), 128.5)}
SHARDS = ((82, 24, 209, 122), (233, 40, 295, 104), (207, 132, 327, 175),
          (214, 200, 271, 262), (73, 139, 181, 286))
DIRECTIONS = 128


def connector_art(band, tip, piece, index):
    """Match the live edge texel, then blend its white core into cell [1,4]."""
    shifted = ImageChops.offset(band, index * band.width // BEAM_FRAMES, 0)
    end = (piece+1)*(band.width // SLICES)-1
    # Stretch enough of the moving UV window across the back of the authored
    # taper that the bright stroke still connects through its split entrance.
    flow = Image.new("RGBA", tip.size)
    def centre(image, x):
        white = [y for y in range(23, 42) if min(image.getpixel((x, y))) >= 195]
        return (min(white)+max(white))/2 if white else 32

    for x in range(tip.width):
        u = (end + round(x * (band.width // SLICES) / 300)) % band.width
        # The authored tip starts with split wisps. Keep the moving white
        # stroke up to their convergence and register both centres before
        # dissolving the seam, rather than mixing two offset bright lines.
        shift = round((centre(tip, x) - centre(shifted, u))*min(1, x/34))
        flow.paste(shifted.crop((u, 0, u+1, band.height)), (x, shift))
    mask = Image.new("L", tip.size)
    mask.putdata([round(255*(1-math.cos(math.pi*min(1,max(0,x-33)/22)))/2)
                  for _ in range(tip.height) for x in range(tip.width)])
    art = Image.composite(tip.convert("RGBa"), flow.convert("RGBa"), mask).convert("RGBA")
    art.paste(flow.crop((0, 0, 1, band.height)), (0, 0))
    return art


def make_bank():
    atlas = cells()
    images = {}
    build, animations = ET.Element("Build", name=BANK), ET.Element("Anims")
    add_legacy_cross(build, animations, images)

    def symbol(key, image, pivot=None):
        images[key] = image
        x, y = pivot or (image.width/2, image.height/2)
        frame(build, key, key, image.size, (image.width/2-x, image.height/2-y))

    def clip(name):
        return ET.SubElement(animations, "anim", name=name, root=BANK, framerate=str(FPS))

    def pose(seq, key, scale, angle=0, bound=180):
        a, b = scale*math.cos(angle), scale*math.sin(angle)
        f = ET.SubElement(seq, "frame", x="0", y="0", w=str(bound), h=str(bound))
        ET.SubElement(f, "element", name=key, frame="0", layername=key, z_index="0",
                      m_a=str(a), m_b=str(b), m_c=str(-b), m_d=str(a), m_tx="0", m_ty="0")

    for n, pivot in enumerate(STAR_PIVOTS):
        symbol(f"star_{n}", atlas[4+n], pivot)
    # The source is asymmetric. Each projected camera direction rotates about
    # its white core, which never leaves the real front of the path.
    for direction in range(-1, DIRECTIONS):
        seq = clip("head" if direction < 0 else f"head_dir_{direction}")
        angle = math.tau * max(0, direction) / DIRECTIONS
        for i in range(FRAMES):
            key = f"star_{(0, 1, 2, 1)[i % 4]}"
            pose(seq, key, (0.94, 1, 1.05, 1)[i % 4] * 90/340, angle, 196)

    band, _ = prepare_art()
    tip = atlas[3].crop((24, 104, 355, 248)).resize((CONNECTOR_LENGTH, CONNECTOR_HEIGHT), Image.Resampling.LANCZOS)
    for piece in range(SLICES):
        seq = clip(f"connector_{piece}")
        for index in range(BEAM_FRAMES):
            key = f"connector_{piece}_{index}"
            symbol(key, connector_art(band, tip, piece, index))
            pose(seq, key, 1, bound=CONNECTOR_LENGTH)

    # The luminous circular line is the boundary, not the decorative long
    # star points. Each ring's measured line has a native radius of 1 unit.
    for key, (cell, pivot, radius) in RINGS.items():
        symbol(key, atlas[cell], pivot)
        pose(clip(key), key, 150/radius, bound=510)
    symbol("blast_peak", atlas[9], (225, 146))
    pose(clip("blast_peak"), "blast_peak", 150/315, bound=240)
    for n, box in enumerate(SHARDS, start=1):
        key = f"shard_{n}"
        cut = atlas[10].crop(box)
        symbol(key, cut)
        pose(clip(key), key, 150 / max(cut.size), bound=170)
    # Along-path contact uses the separate drifting filaments only, never
    # the ring or a second copy of the terminal white flash.
    symbol("contact", atlas[7], (199, 160))
    for direction in range(-1, DIRECTIONS):
        seq = clip("contact" if direction < 0 else f"contact_dir_{direction}")
        angle = math.tau * max(0, direction) / DIRECTIONS
        pose(seq, "contact", 150/324, angle, 260)
    digest = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
    manifest = {"bank": BANK, "frames": FRAMES, "fps": FPS,
                "source": SOURCE.relative_to(ROOT).as_posix(), "source_sha256": digest,
                "head_pivots": STAR_PIVOTS, "head_directions": DIRECTIONS,
                "connector_world_width": CONNECTOR_HEIGHT/150,
                "connector_clips": SLICES, "connector_frames": BEAM_FRAMES,
                "connector_taper_length": CONNECTOR_LENGTH, "connector_rear_overlap": 0,
                "rings": RINGS, "shard_boxes": SHARDS,
                "star_orientation": "BillBoard", "texture_sampling": TEXTURE_POLICY}
    return build, animations, images, manifest


def load_compiled(bank):
    material = NativeAnimation.__new__(NativeAnimation)
    with zipfile.ZipFile(ROOT / f"mod/anim/{bank}.zip") as archive:
        material.clips = read_animation(archive.read("anim.bin"))
        material.build = read_build(archive.read("build.bin"))
        # Klei's buildanimation pipeline premultiplies alpha; Pillow expects
        # straight RGB for compositing, for BOTH ribbon and head materials.
        material.atlases = [texture(archive.read(p), unpremultiply=True) for p in material.build["atlases"]]
    material.cache = {}
    return material


def draw_material(canvas, material, clip, index, x, y, sx, sy, angle=0, opacity=1, matrix=None):
    if sx <= 0 or sy <= 0:
        return
    sprite, (ox, oy) = material.render_frame(clip, index)
    # Resolve exact pixel-centre/quad-edge ties consistently for adjacent
    # Pillow draws (the GPU resolves shared raster edges itself).
    x += .00001
    y += .00001
    if matrix is None:
        c, s = math.cos(angle), math.sin(angle)
        a, b, cc, d = sx*c, sx*s, -sy*s, sy*c
    else:
        # Forward affine basis: screen = origin + (a,b)*u + (cc,d)*v.
        a, b, cc, d = matrix
    det = a*d-b*cc
    if abs(det) < 1e-12:
        return
    corners = [(x+a*u+cc*v, y+b*u+d*v) for u in (ox,ox+sprite.width) for v in (oy,oy+sprite.height)]
    left, top = math.floor(min(p[0] for p in corners)), math.floor(min(p[1] for p in corners))
    right, bottom = math.ceil(max(p[0] for p in corners)), math.ceil(max(p[1] for p in corners))
    sprite = sprite.transform((right-left,bottom-top), Image.Transform.AFFINE,
                              (d/det,-cc/det,(d*(left-x)-cc*(top-y))/det-ox,
                               -b/det,a/det,(-b*(left-x)+a*(top-y))/det-oy), Image.Resampling.BICUBIC)
    if opacity < 1:
        sprite.putalpha(sprite.getchannel("A").point(lambda p: round(p*opacity)))
    canvas.alpha_composite(sprite, (left,top))


def compiled_preview(manifest):
    material, body = load_compiled(BANK), load_compiled("nw_end_beam")
    PREVIEW.mkdir(parents=True, exist_ok=True)
    frames = []
    # 48 frames is the shared loop of 16 beam frames and 12 head frames.
    for index in range(48):
        canvas = Image.new("RGBA", (1000, 260), "#353d37")
        draw = ImageDraw.Draw(canvas)
        draw.text((24, 18), "END BEAM / shared flowing material, pulsing star", fill="#ede1cc")
        draw.text((24, 228), "Compiled material cycle preview - not an in-game screenshot", fill="#b8bcb5")
        beam_end = 874-CONNECTOR_LENGTH*38/CONNECTOR_HEIGHT
        last_piece = None
        for piece in range(12):
            left = 34+piece*70
            visible = max(0, min(70, beam_end-left))
            if visible == 0:
                continue
            draw_material(canvas, body, f"beam_{piece%4}", index%16,
                          left+visible/2, 129, visible/300, 38/64)
            last_piece = piece
        scale = 38/CONNECTOR_HEIGHT
        draw_material(canvas, material, f"connector_{last_piece%4}", index%16,
                      (beam_end+874)/2, 129, scale, scale)
        draw_material(canvas, material, "head", index%FRAMES, 874, 129, scale, scale)
        frames.append(canvas.convert("RGB"))
    frames[0].save(PREVIEW / "preview.png")
    frames[0].save(PREVIEW / "flow.gif", save_all=True, append_images=frames[1:],
                   duration=[33, 33, 34]*16, loop=0, disposal=2)
    closeups = []
    for frame_image in frames:
        detail = Image.new("RGB", (570, 380), "#353d37")
        detail.paste(frame_image.crop((760, 75, 950, 185)).resize((570, 330), Image.Resampling.NEAREST), (0, 30))
        ImageDraw.Draw(detail).text((16, 10), "Shared flowing connection / independent star (3x detail)", fill="#ede1cc")
        closeups.append(detail)
    closeups[0].save(PREVIEW / "head-layers.png")
    closeups[0].save(PREVIEW / "head-layers.gif", save_all=True, append_images=closeups[1:],
                     duration=[33, 33, 34]*16, loop=0, disposal=2)
    board = Image.new("RGB", (1000, 260*4))
    for row, index in enumerate((0, 3, 6, 9)):
        board.paste(frames[index], (0, row*260))
    board.save(PREVIEW / "frames.png")
    (PREVIEW / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--prepare-only", action="store_true")
    parser.add_argument("--no-preview", action="store_true")
    args = parser.parse_args()
    build, animations, images, manifest = make_bank()
    if not args.prepare_only:
        compile_bank(BANK, build, animations, images, MOD_TOOLS)
        manifest["texture_packaging"] = retain_archive_mip0(ROOT / f"mod/anim/{BANK}.zip")
        if not args.no_preview:
            compiled_preview(manifest)
    print(json.dumps(manifest, ensure_ascii=False))


if __name__ == "__main__":
    main()
