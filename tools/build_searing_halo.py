"""Compile the rotating ground arc at its native six-unit diameter."""
import math
import subprocess
import tempfile
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

import numpy as np
from PIL import Image

from build_art_assets import ROOT, frame
from build_elemental_flight import MOD_TOOLS
from build_painted_flights import FPS, SOURCE, UNIT

BANK = "nw_searing_halo"
NATIVE_DIAMETER = 6  # world units, paired with nw/searing_halo.lua
ARC = SOURCE / "searing_halo_hd_20261213/heat_ring_hd-01-clean.png"


def ground_fit():
    # Fit the visible outer edge, giving thin and thick arcs equal angular weight.
    with Image.open(ARC) as image:
        y, x = np.nonzero(np.asarray(image.getchannel("A")) >= 24)
        origin = np.array(image.size) / 2
    points = np.column_stack((x, y)) + .5 - origin
    angles = np.arctan2(points[:, 1], points[:, 0])
    sectors = np.floor(angles * 180 / math.pi).astype(int)
    order = np.lexsort((-np.sum(points**2, axis=1), sectors))
    edge = points[order[np.r_[True, np.diff(sectors[order]) != 0]]]
    x, y = edge.T
    # (p-centre)' Q (p-centre) = 1. Circularize before applying spin.
    design = np.column_stack((x*x, 2*x*y, y*y, x, y))
    a, b, c, d, e = np.linalg.lstsq(design, np.ones(len(x)), rcond=None)[0]
    q = np.array([[a, b], [b, c]])
    centre = np.linalg.solve(q, [-d/2, -e/2])
    values, axes = np.linalg.eigh(q / (1 + centre @ q @ centre))
    transform = (axes * np.sqrt(values)) @ axes.T * (UNIT * NATIVE_DIAMETER / 2)
    bound = 2 * np.linalg.norm(origin + np.abs(centre)) * np.linalg.norm(transform, 2)
    return tuple(-centre), transform, str(math.ceil(bound))


def main():
    build = ET.Element("Build", name=BANK)
    pivot, transform, bound = ground_fit()
    frame(build, "arc", "arc", (1024, 1024), pivot)
    animations = ET.Element("Anims")
    clip = ET.SubElement(animations, "anim", name="idle", root=BANK, framerate=str(FPS))
    poses = 8 * FPS
    for i in range(poses):
        angle = math.tau * i / poses
        c, s = math.cos(angle), math.sin(angle)
        (xx, xy), (yx, yy) = np.array([[c, -s], [s, c]]) @ transform
        pose = ET.SubElement(clip, "frame", x="0", y="0", w=bound, h=bound)
        ET.SubElement(pose, "element", name="arc", layername="arc", frame="0", z_index="0",
                      m_a=str(xx), m_b=str(yx), m_c=str(xy), m_d=str(yy), m_tx="0", m_ty="0")

    with tempfile.TemporaryDirectory() as tmp:
        bundle = Path(tmp) / f"{BANK}.zip"
        with zipfile.ZipFile(bundle, "w") as archive:
            archive.write(ARC, "arc.png")
            archive.writestr("build.xml", ET.tostring(build, encoding="utf-8"))
            archive.writestr("animation.xml", ET.tostring(animations, encoding="utf-8"))
        subprocess.run([MOD_TOOLS / "buildtools/windows/Python27/python.exe",
                        MOD_TOOLS / "tools/scripts/buildanimation.py", bundle,
                        "--outputdir", ROOT / "mod", "--scale", "1", "--force"],
                       cwd=MOD_TOOLS, check=True)


if __name__ == "__main__":
    main()
