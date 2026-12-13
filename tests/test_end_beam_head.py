"""Check the approved cells, new registered head and shipped terminal layers."""
import hashlib
import math
import statistics
import sys
import unittest
from pathlib import Path

from PIL import ImageChops

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from animation_atlas import validate_animation_archive
from build_end_beam import cells, prepare_art, SOURCE
from build_end_beam_head import load_compiled, make_bank, SHARDS


class EndBeamHead(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        validate_animation_archive(ROOT / "mod/anim/nw_end_beam_head.zip")
        cls.material = load_compiled("nw_end_beam_head")
        cls.body = load_compiled("nw_end_beam")
        _, _, cls.images, cls.manifest = make_bank()

    def test_registered_stars_track_all_projected_headings(self):
        material = self.material
        self.assertEqual(self.manifest["source_sha256"], hashlib.sha256(SOURCE.read_bytes()).hexdigest())
        atlas = cells()
        for n in range(3):
            self.assertEqual(self.images[f"star_{n}"].tobytes(), atlas[4+n].tobytes())
        self.assertEqual(len(material.clip("head")["frames"]), 12)
        for direction in range(128):
            name = f"head_dir_{direction}"
            head = material.clip(name)
            self.assertEqual(head["fps"], 30)
            self.assertEqual(len(head["frames"]), 12)
            self.assertEqual(len(material.clip(f"contact_dir_{direction}")["frames"]), 1)
            for i, pose in enumerate(head["frames"]):
                self.assertEqual(len(pose["elements"]), 1)
                symbol, _, _, a, b, c, d, tx, ty, _ = pose["elements"][0]
                self.assertEqual(material.build["names"][symbol], f"star_{(0,1,2,1)[i%4]}")
                self.assertEqual((tx, ty), (0, 0))
                self.assertAlmostEqual(a, d); self.assertAlmostEqual(b, -c)
                angle = direction * math.tau / 128
                self.assertAlmostEqual(a * math.sin(angle) - b * math.cos(angle), 0)
                self.assertGreater(a * math.cos(angle) + b * math.sin(angle), 0)
            if direction % 16 == 0:
                for i in range(3):
                    image, (ox, oy) = material.render_frame(name, i)
                    self.assertGreater(min(image.getpixel((-ox, -oy))), 220,
                                       "the painted white core must stay on the true anchor")

    def test_legacy_cross_countdown_remains_available(self):
        clip = self.material.clip("legacy_head")
        self.assertEqual((len(clip["frames"]), clip["fps"]), (12, 30))
        self.assertEqual(len({p["elements"][0][0] for p in clip["frames"]}), 12)
        for i in range(2):
            self.assertEqual(len(self.material.clip(f"legacy_connector_{i}")["frames"]), 16)

    def test_all_64_entrances_match_beam_and_cover_the_head(self):
        band, _ = prepare_art()
        for piece in range(4):
            clip = self.material.clip(f"connector_{piece}")
            self.assertEqual((clip["fps"], len(clip["frames"])), (30, 16))
            for index in range(16):
                connector = self.images[f"connector_{piece}_{index}"]
                self.assertEqual(clip["frames"][index]["elements"][0][3:9], (1,0,0,1,0,0))
                shifted = ImageChops.offset(band, index*42, 0)
                end = (piece + 1)*168
                self.assertEqual(connector.crop((0, 0, 1, 64)).tobytes(),
                                 shifted.crop((end-1, 0, end, 64)).tobytes())
                white = [y for y in range(64) if min(connector.getpixel((79, y))) >= 192]
                self.assertTrue(white, "connector reaches a white point inside the star")
                self.assertLessEqual(abs((min(white)+max(white)+1)/2-32), 2)
                for x in range(connector.width):
                    self.assertTrue(any(min(connector.getpixel((x,y))) >= 184 for y in range(21,44)),
                                    f"white core interruption at {piece}/{index} column {x}")
                # Check the shipped atlases, including the quantization of the
                # final texel of the full-span fallback and the two BC3 blocks.
                bi, _ = self.body.render_frame(f"beam_{piece}", index)
                ci, _ = self.material.render_frame(f"connector_{piece}", index)
                def profile(im, x):
                    ys = [y for y in range(64) if im.getpixel((x, y))[3] > 128]
                    core = [y for y in range(64) if min(im.getpixel((x, y))) >= 192]
                    return min(ys), max(ys), (min(core)+max(core))/2
                for a, b in zip(profile(bi, bi.width-1), profile(ci, 0)):
                    self.assertLessEqual(abs(a-b), 2, f"compiled seam {piece}/{index}")

    def test_ground_radii_and_five_independent_cutouts(self):
        for name in ("blast_ring", "blast_fade"):
            image, (ox, oy) = self.material.render_frame(name)
            self.assertEqual(image.getpixel((-ox, -oy))[3], 0)
            radii = []
            for n in range(120):
                theta = n * math.tau/120
                ink = [r for r in range(127, 173)
                       if image.getpixel((round(r*math.cos(theta))-ox, round(r*math.sin(theta))-oy))[3] >= 56]
                if ink:
                    radii.append((min(ink)+max(ink))/2)
            self.assertGreater(len(radii), 45)
            self.assertAlmostEqual(statistics.median(radii), 150, delta=3)
        peak, (ox, oy) = self.material.render_frame("blast_peak")
        self.assertGreater(min(peak.getpixel((-ox, -oy))), 225)
        self.assertEqual(len(SHARDS), 5)
        original = cells()[10]
        ink = 0
        for index, box in enumerate(SHARDS, start=1):
            key = f"shard_{index}"
            image = self.images[key]
            self.assertEqual(image.tobytes(), original.crop(box).tobytes())
            self.assertIsNotNone(image.getchannel("A").getbbox())
            ink += sum(image.getchannel("A").histogram()[24:])
            self.assertEqual(len(self.material.clip(key)["frames"]), 1)
        self.assertEqual(ink, sum(original.getchannel("A").histogram()[24:]),
                         "do not clip or duplicate the five split fragments")


if __name__ == "__main__":
    unittest.main()
