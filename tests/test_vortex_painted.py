"""Measure the packed vortex art in DST animation coordinates."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class VortexPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_vortex_layers.zip") as bank:
            art.build = read_build(bank.read("build.bin"))
            art.clips = read_animation(bank.read("anim.bin"))
            art.atlases = [texture(bank.read(name)) for name in art.build["atlases"]]
        art.cache = {}
        cls.art = art

    def test_centerline_after_trimming_and_compression(self):
        # 150 px per unit diameter. Each of the four tapered blades curls
        # inward, so give all azimuths equal weight, regardless of ink area.
        for name in ("outer_ring_a", "outer_ring_b"):
            image, (left, top) = self.art.render_frame(name)
            y, x = np.where(np.asarray(image)[:, :, 3] >= 144)
            x, y = x + left + .5, y + top + .5
            radius = np.hypot(x, y)
            sector = np.floor(np.arctan2(y, x) * 12 / math.pi)
            self.assertEqual(len(np.unique(sector)), 24, name)
            bands = np.array([np.median(radius[sector == i]) for i in range(-12, 12)])
            centerline = np.median(bands)
            print(f"{name} radius: {centerline:.3f} px, {5*centerline/150:.4f} at diameter 5")
            self.assertAlmostEqual(centerline, 75, delta=.8, msg=name)
            self.assertLess(np.quantile(abs(bands - 75), .9), 12, name)
            self.assertGreater(radius.min(), 43, name)

    def test_separate_pivots_and_tumble_poses(self):
        ground = {"swirl_1", "swirl_2", "swirl_3", "abyss_eye", "outer_ring_a",
                  "outer_ring_b", "wind_arc_single", "dust_swirl", "collapse_pop"}
        sources = {"boulders_big", "boulders_small", "grass_tufts"}
        loose = {f"{stem}_{i}" for stem, n in (("boulder", 3), ("pebble", 4), ("leaf", 4))
                 for i in range(1, n+1)}
        self.assertEqual({clip["name"] for clip in self.art.clips}, ground | sources | loose)
        for name in ground | sources:
            self.assertEqual(len(self.art.clip(name)["frames"]), 1, name)
        for name in loose:
            image, (left, top) = self.art.symbol(name)
            alpha = np.asarray(image)[:, :, 3]
            y, x = np.where(alpha >= 64)
            self.assertGreater(len(x), 600, name)
            cx = np.average(x + .5 + left, weights=alpha[y, x])
            cy = np.average(y + .5 + top, weights=alpha[y, x])
            self.assertLess(math.hypot(cx, cy), 1.5, name)
            frames = self.art.clip(name)["frames"]
            self.assertEqual(len(frames), 32, name)
            for i, frame in enumerate(frames):
                self.assertEqual(len(frame["elements"]), 1)
                element = frame["elements"][0]
                self.assertEqual(self.art.build["names"][element[0]], name)
                a, b, c, d, tx, ty = element[3:9]
                self.assertAlmostEqual(a/math.hypot(a, b), math.cos(i*math.tau/32), places=5)
                self.assertAlmostEqual(b/math.hypot(a, b), math.sin(i*math.tau/32), places=5)
                self.assertAlmostEqual(a, d)
                self.assertAlmostEqual(b, -c)
                self.assertEqual((tx, ty), (0, 0))
