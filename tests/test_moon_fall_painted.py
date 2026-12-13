"""Measure the game archive after native trimming and texture compression."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class MoonFallPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_moon_fall_layers.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(path)) for path in art.build["atlases"]]
        art.cache = {}
        cls.art = art

    def visible(self, clip, pose=0):
        image, (left, top) = self.art.render_frame(clip, pose)
        y, x = np.where(np.asarray(image)[:, :, 3] >= 100)
        self.assertGreater(len(x), 100, clip)
        return x + left + .5, -(y + top + .5)

    def test_ground_bands_are_centered_on_the_gameplay_radius(self):
        # The rig uses 150 px per unit of *diameter*. Compare band centres
        # around the full circle, excluding hand-drawn teeth as radius cues.
        for name in ("target_ring", "countdown_ring", "impact_wave"):
            x, y = self.visible(name)
            r = np.hypot(x, y)
            sectors = np.floor(np.arctan2(y, x)*12/math.pi)
            centers = [np.mean(r[sectors == i]) for i in range(-12, 12)]
            self.assertAlmostEqual(np.mean(centers), 75, delta=1.25, msg=name)
            self.assertLess(max(abs(d-75) for d in centers), 5.5, name)
            self.assertGreater(r.min(), 40, name)

    def test_compiled_tail_axis_and_overlap_with_both_meteors(self):
        # painted_layers.lua maps +33.75 degrees to frame 29 of 32.
        self.assertEqual(len(self.art.clip("entry_flame")["frames"]), 32)
        x, y = self.visible("entry_flame", 29)
        angle = math.radians(55)
        c, s = math.cos(angle), math.sin(angle)
        along, across = x*c + y*s, y*c - x*s
        tip = along >= np.percentile(along, 99.5)
        apparent = math.degrees(math.atan2(y[tip].mean(), x[tip].mean()))
        self.assertAlmostEqual(apparent, 55, delta=3)
        for body, scale in (("meteor_1", 1.78), ("meteor_2", 1.9)):
            u, v = self.visible(body)
            rock = (u*c + v*s)[abs(v*c - u*s) <= 4]
            tail = along[abs(across) <= 3]*scale
            self.assertLess(tail.min(), rock.max()-6, body)
            self.assertGreater(tail.min(), 35, body)
            self.assertGreater(tail.max(), 240, body)

    def test_each_piece_keeps_one_ink_island(self):
        # A rectangular crop of the big plume contains the roots of both
        # neighbours. Run this check on the actual packed symbols.
        for stem, count in (("shard", 4), ("chip", 4), ("spark", 4), ("dust", 3)):
            for i in range(1, count+1):
                name = f"{stem}_{i}"
                frames = self.art.clip(name)["frames"]
                self.assertEqual(len(frames), 1 if stem == "dust" else 32, name)
                image, _ = self.art.symbol(name)
                y, x = np.where(np.asarray(image)[:, :, 3] >= 64)
                pts = set(zip(x.tolist(), y.tolist()))
                self.assertGreater(len(pts), 100, name)
                largest, size = 0, len(pts)
                while pts:
                    stack, n = [pts.pop()], 0
                    while stack:
                        u, v = stack.pop()
                        n += 1
                        for a in range(u-1, u+2):
                            for b in range(v-1, v+2):
                                if (a, b) in pts:
                                    stack.append((a, b))
                                    pts.remove((a, b))
                    largest = max(largest, n)
                self.assertLessEqual(size-largest, 4, name)
