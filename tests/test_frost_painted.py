"""Measure the approved ice spine through the actual DST build and animation."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import read_animation, read_build


class FrostPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with ZipFile(ROOT / "mod/anim/nw_frost.zip") as archive:
            build = read_build(archive.read("build.bin"))
            clips = read_animation(archive.read("anim.bin"))
        cls.clips = {c["name"]: [
            {build["names"][e[0]]: e[3:] for e in frame["elements"]} for frame in c["frames"]
        ] for c in clips}
        cls.spines = {}
        sheet = ROOT / "assets_src/projectiles/split_atlases_three_spells_20261213/frost-split-atlas-01-clean.png"
        with Image.open(sheet) as source:
            for key, name in build["names"].items():
                if name not in ("head_1", "head_2"):
                    continue
                left = 0 if name == "head_1" else 384
                alpha = source.crop((left, 0, left + 384, 341)).getchannel("A")
                ink = alpha.point(lambda a: 255 if a >= 24 else 0)
                l, _, r, _ = ink.getbbox()
                _, _, cx, cy, w, h, *_ = build["frames"][key][0]
                points = []
                for x in (l, r - 1):
                    _, y0, _, y1 = ink.crop((x, 0, x + 1, ink.height)).getbbox()
                    points.append((x + .5 + cx - w / 2, (y0 + y1) / 2 + cy - h / 2))
                cls.spines[name] = points

    def test_both_spines_share_flight_axis_without_overlays(self):
        for i in range(128):
            theta = math.tau * i / 128
            u, v = math.cos(theta), math.sin(theta)
            poses = self.clips[f"frost_dir_{i}"]
            self.assertEqual(len(poses), 8)
            for n, pose in enumerate(poses):
                name = "head_1" if n < 4 else "head_2"
                self.assertEqual(set(pose), {name})
                a, b, c, d, tx, ty, depth = pose[name]
                for (x, y), target in zip(self.spines[name], (-.618, .582)):
                    px, py = a*x + c*y + tx, b*x + d*y + ty
                    self.assertAlmostEqual(px*u + py*v, target*150, places=4)
                    self.assertAlmostEqual(py*u - px*v, 0, places=4)
                self.assertAlmostEqual(a*d-b*c, a*a+b*b, places=5)
                self.assertEqual((tx, ty, depth), (0, 0, -5))

    def test_directional_pass_and_final_break_are_distinct(self):
        for i in range(128):
            theta = math.tau * i / 128
            u, v = math.cos(theta), math.sin(theta)
            through = self.clips[f"frost_pierce_dir_{i}"]
            final = self.clips[f"frost_hit_dir_{i}"]
            self.assertEqual((len(through), len(final)), (6, 6))
            previous = 0
            for n, (p, f) in enumerate(zip(through, final)):
                self.assertEqual(set(p), {"hit_flash", "pierce_arc"} if n < 2 else {"pierce_arc"})
                self.assertEqual(set(f), {"hit_flash"} if n < 2 else {"hit_shatter"})
                for pose in (p, f):
                    for a, b, _, _, x, y, _ in pose.values():
                        self.assertGreater(a*u + b*v, 0)
                        self.assertAlmostEqual(b*u - a*v, 0, places=5)
                        self.assertAlmostEqual(y*u - x*v, 0, places=4)
                _, _, _, _, x, y, _ = p["pierce_arc"]
                self.assertGreater(x*u + y*v, previous)
                previous = x*u + y*v
