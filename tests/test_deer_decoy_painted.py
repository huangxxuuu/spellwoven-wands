"""Check the compiled companions in native coordinates after atlas trimming."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class DeerDecoyPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_deer_decoy_layers.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(path)) for path in art.build["atlases"]]
        art.cache = {}
        cls.art = art

    def test_radii_after_compression(self):
        # Unit width means a 150-pixel diameter. Soft alpha, projecting
        # leaves and wisps are intentionally allowed to cross the centreline.
        for name in ("ring_base_a", "taunt_wave", "end_burst_ring"):
            image, (left, top) = self.art.render_frame(name)
            y, x = np.where(np.asarray(image)[:, :, 3] >= 175)
            x, y = x + .5 + left, y + .5 + top
            radius = np.hypot(x, y)
            sector = np.floor(np.arctan2(y, x)*12/math.pi)
            bands = [np.median(radius[sector == i]) for i in range(-12, 12) if np.any(sector == i)]
            self.assertGreaterEqual(len(bands), 21, name)
            self.assertAlmostEqual(np.median(bands), 75, delta=1.6, msg=name)
            self.assertGreater(radius.min(), 34, name)
            if name.startswith("ring_base_"):
                self.assertEqual(len(bands), 24)
                self.assertLess(max(abs(d-75) for d in bands), 5.5, name)

    def test_all_fragments_and_screen_rotations(self):
        names = {c["name"] for c in self.art.clips}
        for stem, count in (("mote", 5), ("curl", 4), ("shred", 4)):
            for i in range(1, count+1):
                name = f"{stem}_{i}"
                self.assertIn(name, names)
                image, _ = self.art.symbol(name)
                self.assertGreater((np.asarray(image)[:, :, 3] >= 96).sum(), 100)
        for name in ("inward_wisp_a", "inward_wisp_b", "burst_flash", "burst_scatter",
                     "shred_1", "shred_2", "shred_3", "shred_4"):
            frames = self.art.clip(name)["frames"]
            self.assertEqual(len(frames), 32)
            for n, frame in enumerate(frames):
                a, b, c, d, x, y = frame["elements"][0][3:9]
                self.assertAlmostEqual(math.cos(n*math.tau/32), a/math.hypot(a, b), places=5)
                self.assertAlmostEqual(math.sin(n*math.tau/32), b/math.hypot(a, b), places=5)
                self.assertAlmostEqual(a, d)
                self.assertAlmostEqual(b, -c)
                self.assertEqual((x, y), (0, 0))

    def test_native_deer_still_owns_all_sixteen_poses(self):
        self.assertFalse(any(name.startswith("deer_pose_") for name in self.art.build["names"].values()))
        with ZipFile(ROOT / "mod/anim/nw_field_stages.zip") as archive:
            names = read_build(archive.read("build.bin"))["names"]
            clips = read_animation(archive.read("anim.bin"))
        poses = {clip["name"]: [names[e[0]] for f in clip["frames"] for e in f["elements"]]
                 for clip in clips if clip["name"].startswith("deer_decoy_")}
        self.assertEqual(set().union(*poses.values()), {f"deer_pose_{i}" for i in range(16)})
        # The same authored turn is now stretched over a 0.9-second dissolve.
        end = next(c for c in clips if c["name"] == "deer_decoy_end")
        self.assertEqual(len(end["frames"]), 27)
        self.assertEqual(end["frames"][-1]["elements"], [])
        sequence = (4, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 13, 14, 15, 15)
        expected = [f"deer_pose_{sequence[round(i * 14 / 26)]}" for i in range(26)]
        self.assertEqual(poses["deer_decoy_end"], expected)
