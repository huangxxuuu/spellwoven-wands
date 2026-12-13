"""Use the shipped chain bank, including its compiled transforms and glow sampler."""
import hashlib
import json
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from animation_atlas import validate_animation_archive, validate_ktex
from native_animation import read_animation, read_build, texture


class ChainVisualTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.parts = ROOT / "assets_src/projectiles/chain"
        cls.manifest = json.loads((cls.parts / "manifest.json").read_text(encoding="utf8"))
        cls.archive = ROOT / "mod/anim/nw_chain_arc.zip"
        with ZipFile(cls.archive) as source:
            cls.clips = {c["name"]: c for c in read_animation(source.read("anim.bin"))}
            cls.build = read_build(source.read("build.bin"))

    def test_approved_pixels_and_compiled_samplers(self):
        source = ROOT / self.manifest["source"]
        self.assertEqual(source.name, "chain_lightning-split-atlas-02-clean.png")
        self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(), self.manifest["source_sha256"])
        boxes = self.manifest["boxes"]
        self.assertEqual(len(boxes), 12)
        self.assertEqual(set(self.build["names"].values()), set(boxes))
        with Image.open(source) as atlas:
            for key, box in boxes.items():
                with Image.open(self.parts / (key+".png")) as sliced:
                    self.assertEqual(sliced.tobytes(), atlas.crop(box).tobytes(), key)
        self.assertEqual(validate_animation_archive(self.archive)["atlas_count"], 1)
        data = (ROOT / "mod/fx/nw_chain_glow.tex").read_bytes()
        validate_ktex(data, "chain glow")
        glow = texture(data)
        self.assertEqual(glow.size, (512, 512))
        self.assertGreater(glow.getpixel((256, 256))[3], 200)
        self.assertEqual(glow.getpixel((0, 0))[3], 0)

    def test_inked_tips_stay_on_the_projected_chord(self):
        self.assertEqual(len(self.clips), 3*256+6)
        self.assertEqual(len(self.clips["shock"]["frames"]), 8)
        tips = self.manifest["tips"]
        for prefix, k in (("arc", 1), ("short", .6), ("long", 1.2)):
            for direction in range(256):
                angle = math.tau * direction / 256
                frames = self.clips[f"{prefix}_{direction}"]["frames"]
                self.assertEqual(len(frames), 10)
                for i, fr in enumerate(frames):
                    key, _, _, a, b, c, d, tx, ty, _ = fr["elements"][0]
                    name = self.build["names"][key]
                    self.assertEqual(name, self.manifest["arc_poses"][i % 5])
                    for sign, (x, y) in zip((-1, 1), tips[name]):
                        end = sign * 345 * k / 2
                        self.assertAlmostEqual(a*x+c*y+tx, end*math.cos(angle), delta=.001)
                        self.assertAlmostEqual(b*x+d*y+ty, end*math.sin(angle), delta=.001)
