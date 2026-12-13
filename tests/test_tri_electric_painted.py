"""Check the compiled orbs, real UV tiles and impact, including premultiplied art."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class TriElectricPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_tri_electric.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(name), unpremultiply=True)
                           for name in art.build["atlases"]]
        art.cache = {}
        cls.art = art
        cls.poses = {c["name"]: [
            {art.build["names"][e[0]]: e[3:] for e in f["elements"]} for f in c["frames"]
        ] for c in art.clips}

    def check_electric_colour(self, img):
        opaque = [(r, g, b) for r, g, b, a in img.getdata() if a >= 160]
        self.assertTrue(opaque)
        self.assertFalse(any(max(rgb) < 100 for rgb in opaque), "dark outlines")
        self.assertLess(sum(g-r > 32 for r, g, b in opaque), .01 * len(opaque), "blue corona")
        return sum(min(rgb) > 227 for rgb in opaque)

    def test_plasma_pulse_and_registered_white_disc(self):
        self.assertEqual(self.art.build["name"], "nw_tri_electric")
        self.assertNotIn("shadow", self.poses)
        for direction in range(128):
            flight = self.poses[f"tri_electric_dir_{direction}"]
            self.assertEqual(len(flight), 6)
            pulse = []
            for n, pose in enumerate(flight):
                orb = f"orb_{1 + n // 2}"
                self.assertEqual(set(pose), {"core_glow", orb})
                self.assertLess(pose["core_glow"][-1], pose[orb][-1])
                for a, b, c, d, x, y, _ in pose.values():
                    self.assertEqual((x, y), (0, 0))
                    self.assertAlmostEqual(math.remainder(math.atan2(b, a) - direction*math.tau/128,
                                                          math.tau), 0, places=6)
                    self.assertAlmostEqual(a, d)
                    self.assertAlmostEqual(b, -c)
                pulse.append(math.hypot(*pose["core_glow"][:2]))
            self.assertTrue(1.1 < max(pulse) / min(pulse) < 1.2)

        widths = []
        for n in range(6):
            img, (left, top) = self.art.render_frame("tri_electric_dir_0", n)
            self.assertGreater(self.check_electric_colour(img), 700)
            l, _, r, _ = img.getchannel("A").point(lambda a: 255 if a >= 24 else 0).getbbox()
            widths.append((r-l)/150)
            # Isolate the white centre from the white tips of the outer forks.
            disc = [z for i, pixel in enumerate(img.getdata()) if min(pixel) >= 240
                    and abs(z := complex(left+i % img.width+.5, top+i // img.width+.5)) < 15]
            self.assertGreater(len(disc), 300)
            self.assertLess(abs(sum(disc)/len(disc)), 1.75)
        self.assertAlmostEqual(sum(widths)/len(widths), .91, delta=.025)

    def test_short_contact_leaves_only_detached_arcs(self):
        for name in ("muzzle_zap", "spark_long", "mote_fork"):
            self.assertEqual(len(self.poses[name]), 32)
            self.assertTrue(all(set(frame) == {name} for frame in self.poses[name]))
        impact = self.poses["tri_electric_hit_dir_0"]
        for direction in range(1, 128):
            self.assertEqual(self.poses[f"tri_electric_hit_dir_{direction}"], impact)
        self.assertEqual([list(p) for p in impact], [["hit_flash"]]*2 + [["hit_scatter"]]*4)
        spread = [p["hit_scatter"][0] for p in impact[2:]]
        self.assertTrue(all(a < b for a, b in zip(spread, spread[1:])))
        for n in range(6):
            img, (x, y) = self.art.render_frame("tri_electric_hit_dir_0", n)
            self.assertGreater(self.check_electric_colour(img), 20)
            self.assertEqual(img.getpixel((-x, -y))[3] > 128, n < 2)

    def test_three_stroke_drawings_then_broken_wire_and_four_flecks(self):
        for channel in ("tail", "dust"):
            strip = texture((ROOT / f"mod/fx/nw_tri_electric_{channel}.tex").read_bytes(),
                            unpremultiply=True)
            self.assertEqual(strip.size, (512, 128))
            boxes, white = [], []
            for i in range(4):
                tile = strip.crop((128*i, 0, 128*(i+1), 128))
                white.append(self.check_electric_colour(tile))
                l, t, r, b = tile.getchannel("A").point(lambda a: 255 if a >= 36 else 0).getbbox()
                self.assertGreater(min(l, t, 128-r, 128-b), 0)
                boxes.append((r-l, b-t))
            if channel == "tail":
                self.assertGreater(white[0], white[1])
                self.assertGreater(white[1], 30)
                self.assertEqual(white[2:], [0, 0], "the last arc loses its white core")
                self.assertGreater(boxes[0][1], 2*boxes[1][1])
                self.assertTrue(boxes[1][1] > boxes[2][1] > boxes[3][1])
                self.assertTrue(.5 < boxes[3][0]/boxes[2][0] < .7)
            else:
                self.assertTrue(all(w < 70 and h < 62 for w, h in boxes))
                self.assertGreater(boxes[0][0], 1.8*boxes[1][0])
                self.assertGreater(boxes[2][0], 1.7*boxes[3][0])
