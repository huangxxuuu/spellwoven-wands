"""Check the shipped heavy orb rig, including the actual compiled transforms."""
import json
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from animation_atlas import validate_animation_archive
from native_animation import read_animation, read_build


class HeavyOrbAssets(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = ROOT / "assets_src/projectiles/heavy_orb"
        cls.manifest = json.loads((cls.source / "manifest.json").read_text(encoding="utf8"))
        cls.path = ROOT / "mod/anim/nw_heavy_orb.zip"
        with ZipFile(cls.path) as archive:
            cls.build = read_build(archive.read("build.bin"))
            cls.clips = {clip["name"]: clip for clip in read_animation(archive.read("anim.bin"))}

    def frame(self, clip, n):
        rows = self.clips[clip]["frames"][n]["elements"]
        return {self.build["names"][row[0]]: row[3:] for row in rows}

    def test_archive(self):
        meta = validate_animation_archive(self.path)
        self.assertEqual(meta["build"], "nw_heavy_orb")
        self.assertEqual(meta["atlas_count"], self.manifest["atlas_count"])
        self.assertEqual(len(self.build["frames"]), 20)
        for key in self.build["frames"]:
            self.assertTrue((self.source / (self.build["names"][key]+".png")).is_file())
        self.assertEqual({k: len(v["frames"]) for k, v in self.clips.items()}, self.manifest["clips"])
        self.assertTrue(all(c["fps"] == 30 for c in self.clips.values()))

    def test_fracture_rotation_and_core(self):
        previous = 0
        for stage in range(3):
            clip = f"fly{stage+1}"
            self.assertEqual(len(self.clips[clip]["frames"]), 36)
            for n in range(36):
                pose = self.frame(clip, n)
                self.assertEqual(len(pose), 10)
                self.assertTrue(all(f"plate_{i}" in pose for i in range(7)))
                a, b, *_ = pose[f"seam_{stage}"]
                self.assertAlmostEqual(math.cos(n*math.tau/36), a / math.hypot(a,b), places=5)
                self.assertAlmostEqual(math.sin(n*math.tau/36), b / math.hypot(a,b), places=5)
                self.assertLess(pose[f"seam_{stage}"][-1], pose["plate_0"][-1])
                self.assertLess(pose["core"][-1], pose[f"mantle_{stage}"][-1])
                scale = math.hypot(*pose["core"][:2])
                if n == 0:
                    base = scale
                    self.assertGreater(base, previous)
                    previous = base
                self.assertAlmostEqual(scale / base, 1 + .1*math.sin(n*math.tau/18), places=5)

    def test_impact_and_detached_clips(self):
        self.assertEqual(len(self.clips["impact"]["frames"]), 6)
        self.assertIn("core", self.frame("impact", 0))
        flash = [math.hypot(*self.frame("impact", i)["flash"][:2]) for i in range(1,6)]
        self.assertLess(flash[0], flash[1])
        self.assertEqual(max(flash), flash[2])
        self.assertLess(flash[-1], flash[-2])
        ring = [math.hypot(*self.frame("ring", i)["ring"][:2]) for i in range(11)]
        self.assertTrue(all(b > a for a, b in zip(ring, ring[1:])))
        for i in range(4):
            self.assertEqual(len(self.clips[f"rock{i+1}"]["frames"]), 18)
            self.assertIn(f"chip_{i}", self.frame(f"rock{i+1}", 0))
