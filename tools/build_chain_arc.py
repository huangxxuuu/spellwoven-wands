"""Build the chain-only bank from the approved violet lightning cutouts."""
from __future__ import annotations

import hashlib
import io
import json
import math
import subprocess
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image, ImageChops

from animation_atlas import validate_animation_archive, validate_ktex
from build_art_assets import ROOT, frame
from build_elemental_flight import MOD_TOOLS

BANK = "nw_chain_arc"
DIRECTIONS, CHORD, FPS = 256, 345, 30
DEST = ROOT / "mod/anim" / (BANK + ".zip")
GLOW = ROOT / "mod/fx/nw_chain_glow.tex"
RECORD = ROOT / "assets_src/projectiles/chain"
SOURCE = RECORD.parent / "split_atlases_five_spells_20261213/chain_lightning-split-atlas-02-clean.png"
OUTPUT = ROOT / "outputs/spell_fx/chain"
PARTS = [
    "arc", "surge", "fork", "afterglow",
    "net_a", "net_b", "glow", "return_arc",
    "scorch", "sparks", "filament", "fleck",
]
# Register the actual conducting tips, slightly inside their tapered ends.
# The cold curl travels towards the drops on the caster side of the chord.
TIPS = {
    "arc": ((43, 186), (355, 186)),
    "surge": ((25, 183), (357, 184)),
    "fork": ((28, 185), (355, 187)),
    "afterglow": ((24, 185), (340, 186)),
    "return_arc": ((338, 182), (66, 192)),
}
SPANS = {"arc": 1, "short": .6, "long": 1.2}
GUTTER = 12
CENTRES = {
    "net_a": (192, 173), "net_b": (195, 173), "glow": (187, 170),
    "scorch": (198, 178), "sparks": (188, 192),
    "filament": (177, 173), "fleck": (168, 162),
}


def split():
    """Preserve source pixels and each cell's coordinate system, including low alpha."""
    parts, boxes = {}, {}
    with Image.open(SOURCE) as atlas:
        if atlas.mode != "RGBA" or atlas.size != (1536, 1024):
            raise ValueError("Expected the approved RGBA 4 x 3 chain atlas")
        for index, key in enumerate(PARTS):
            row, col = divmod(index, 4)
            box = (col * 384, round(row * 1024 / 3), (col + 1) * 384, round((row + 1) * 1024 / 3))
            boxes[key] = box
            parts[key] = atlas.crop(box)
    return parts, boxes


def for_sampler(image):
    """Fade residual page fog inside the transparent gutter before BC3 compression."""
    w, h = image.size
    def ramp(n):
        return bytes(round(255*min(1, i/GUTTER, (n-i-1)/GUTTER)) for i in range(n))
    x = Image.frombytes("L", (w, 1), ramp(w)).resize((w, h))
    y = Image.frombytes("L", (1, h), ramp(h)).resize((w, h))
    alpha = image.getchannel("A")
    mask = ImageChops.darker(x, y)
    if ImageChops.subtract(alpha, mask).getextrema()[1] > 32:
        raise ValueError("A conducting tip reaches the atlas gutter")
    sampled = image.copy()
    sampled.putalpha(ImageChops.multiply(alpha, mask))
    return sampled


def rig(parts):
    build, anims = ET.Element("Build", name=BANK), ET.Element("Anims")
    for key, image in parts.items():
        # The animation matrices below use the upper left of the full cell.
        frame(build, key, key, image.size, (image.width / 2, image.height / 2))

    def clip(name):
        return ET.SubElement(anims, "anim", name=name, root=BANK, framerate=str(FPS))

    def pose(seq, key, a, b, c, d, tx, ty):
        w, h = parts[key].size
        f = ET.SubElement(seq, "frame", x=str(tx + (a*w+c*h)/2), y=str(ty + (b*w+d*h)/2),
                          w=str(abs(a)*w + abs(c)*h + 2), h=str(abs(b)*w + abs(d)*h + 2))
        ET.SubElement(f, "element", name=key, frame="0", layername=key, z_index="0",
                      m_a=str(a), m_b=str(b), m_c=str(c), m_d=str(d), m_tx=str(tx), m_ty=str(ty))

    for prefix, length in SPANS.items():
        for direction in range(DIRECTIONS):
            seq = clip(f"{prefix}_{direction}")
            angle = math.tau * direction / DIRECTIONS
            cs, sn = math.cos(angle), math.sin(angle)
            for mirror in (1, -1):
                for key, ((x0, y0), (x1, y1)) in TIPS.items():
                    # First align the two inked tips, then reflect across their
                    # common chord and rotate into the camera's projected plane.
                    sx = CHORD * length / (x1 - x0)
                    sy = mirror * min(1, abs(sx))
                    shear = -sy * (y1 - y0) / (x1 - x0)
                    dx, dy = -CHORD * length / 2 - sx*x0, -sy*y0 - shear*x0
                    pose(seq, key, cs*sx-sn*shear, sn*sx+cs*shear, -sn*sy, cs*sy,
                         cs*dx-sn*dy, sn*dx+cs*dy)

    def centred(seq, key, angle=0, stretch=1):
        x, y = CENTRES[key]
        a, b = math.cos(angle), math.sin(angle)
        c, d = -b*stretch, a*stretch
        pose(seq, key, a, b, c, d, -a*x-c*y, -b*x-d*y)

    net = clip("shock")
    for i in range(8):
        centred(net, ("net_a", "net_b")[i % 2], math.tau * i * 3 / 8)
    for key in ("glow", "scorch", "sparks", "filament", "fleck"):
        seq = clip(key)
        if key in ("glow", "scorch"):
            # The scorch source already has a perspective ellipse. Restore
            # some depth before the OnGround plane projects it a second time.
            centred(seq, key, stretch=1.55 if key == "scorch" else 1)
        else:
            for j in range(12):
                centred(seq, key, math.tau * j / 12)
    return build, anims


def build():
    for folder in (OUTPUT, RECORD, DEST.parent, GLOW.parent):
        folder.mkdir(parents=True, exist_ok=True)
    parts, boxes = split()
    for key, image in parts.items():
        image.save(RECORD / f"{key}.png")
    bild, anims = rig(parts)
    bundle = OUTPUT / (BANK + ".zip")
    with zipfile.ZipFile(bundle, "w", zipfile.ZIP_DEFLATED) as z:
        for key, part in parts.items():
            png = io.BytesIO()
            for_sampler(part).save(png, format="PNG")
            z.writestr(f"{key}.png", png.getvalue())
        z.writestr("build.xml", ET.tostring(bild, encoding="utf-8", xml_declaration=True))
        z.writestr("animation.xml", ET.tostring(anims, encoding="utf-8", xml_declaration=True))
    # A separate power-of-two sampler allows a real additive VFX bloom pass.
    glow = Image.new("RGBA", (512, 512))
    cx, cy = CENTRES["glow"]
    glow.paste(for_sampler(parts["glow"]), (256 - cx, 256 - cy))
    glow.save(OUTPUT / GLOW.with_suffix(".png").name)
    with (OUTPUT / "compile.log").open("wb") as log:
        for cmd in (
            [MOD_TOOLS / "buildtools/windows/Python27/python.exe",
             MOD_TOOLS / "tools/scripts/buildanimation.py", bundle,
             "--outputdir", ROOT / "mod", "--scale", "1", "--force"],
            [MOD_TOOLS / "tools/bin/TextureConverter.exe", "--swizzle", "--format", "bc3",
             "--platform", "opengl", "--premultiply", "-i", OUTPUT / GLOW.with_suffix(".png").name,
             "-o", GLOW],
        ):
            subprocess.run(cmd, cwd=MOD_TOOLS, stdout=log, stderr=subprocess.STDOUT, check=True, timeout=120)
    report = validate_animation_archive(DEST)
    validate_ktex(GLOW.read_bytes(), GLOW.name)
    manifest = dict(bank=BANK, source=SOURCE.relative_to(ROOT).as_posix(),
                    source_sha256=hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
                    boxes=boxes, sampler_gutter=GUTTER, tips=TIPS, centres=CENTRES, span=CHORD, span_scales=SPANS,
                    arc_poses=list(TIPS), mirror_pose_offset=len(TIPS), directions=DIRECTIONS,
                    fps=FPS, clips=len(anims), atlas_count=report["atlas_count"],
                    glow=GLOW.relative_to(ROOT).as_posix())
    (RECORD / "manifest.json").write_text(json.dumps(manifest, indent=2)+"\n", encoding="utf-8")
    print(f"{BANK}: {len(parts)} parts, {len(anims)} clips, {report['atlas_count']} atlas pages")


if __name__ == "__main__":
    build()
