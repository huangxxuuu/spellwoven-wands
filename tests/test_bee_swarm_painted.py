"""Inspect the two compressed bee cycles, contact and real particle strips."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class BeeSwarmPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_bee_swarm.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(name), unpremultiply=True)
                           for name in art.build["atlases"]]
        art.cache = {}
        cls.art = art
        cls.poses = {c["name"]: [
            {art.build["names"][e[0]]: e[3:] for e in f["elements"]} for f in c["frames"]
        ] for c in art.clips}

    def test_two_upright_cycles_and_oriented_contact(self):
        self.assertEqual(self.art.build["name"], "nw_bee_swarm")
        self.assertTrue({"shadow", "ground", "pool", "stinger"}.isdisjoint(self.poses))
        for direction in range(128):
            theta = math.tau * direction / 128
            for prefix, symbol in (("bee_swarm", "dive"), ("bee_swarm_hover", "hover"),
                                   ("bee_swarm_hit", "hit")):
                frames = self.poses[f"{prefix}_dir_{direction}"]
                names = (["hit_sting"]*2 + ["hit_burst"]*4 if symbol == "hit"
                         else [symbol + "_1", symbol + "_2"])
                self.assertEqual([list(f) for f in frames], [[k] for k in names])
                mirror = -1 if symbol != "hit" and 32 < direction < 96 else 1
                for frame, name in zip(frames, names):
                    a, b, c, d, x, y, _ = frame[name]
                    self.assertEqual((x, y), (0, 0))
                    self.assertAlmostEqual(math.remainder(math.atan2(b, a)-theta, math.tau), 0, places=6)
                    self.assertAlmostEqual(a, mirror*d)
                    self.assertAlmostEqual(b, -mirror*c)
                    if symbol != "hit":
                        self.assertAlmostEqual(math.hypot(a, b), .85*150/341, places=6)
        for clip, n in (("wing_blur", 32), ("launch_swoop", 32), ("pollen_large", 1), ("pollen_small", 1)):
            self.assertEqual([list(frame) for frame in self.poses[clip]], [[clip]]*n)

    def test_wings_move_without_displacing_the_eyes(self):
        for prefix in ("bee_swarm", "bee_swarm_hover"):
            eyes, tops, fringe = [], [], []
            for direction, sign in ((0, 1), (64, -1)):
                for n in range(2):
                    img, (left, top) = self.art.render_frame(f"{prefix}_dir_{direction}", n)
                    pixels = [(sign*(left+i % img.width+.5), top+i // img.width+.5, r, g, b)
                              for i, (r, g, b, a) in enumerate(img.getdata()) if a > 190]
                    red = [(x, y) for x, y, r, g, b in pixels if r > 80 and max(g, b) < 39]
                    self.assertEqual(len(red) > 6, prefix == "bee_swarm")
                    # The outer right-hand wing arc comes down beside the
                    # face on the second hover frame. Exclude it from the eyes.
                    end = 41 if prefix.endswith("_hover") else 51
                    white = [complex(x, y) for x, y, r, g, b in pixels
                             if 13 < x < end and abs(y) < 20 and min(r, g, b) > 213]
                    self.assertGreater(len(white), 24)
                    eyes.append(sum(white)/len(white))
                    tops.append(min(p[1] for p in pixels))
                    # Keep the black ink of the body. A separate patch of dark
                    # matte outside it, even at low alpha, would show on snow.
                    dark = [(i % img.width, i // img.width)
                            for i, (r, g, b, a) in enumerate(img.getdata())
                            if 16 <= a < 160 and max(r, g, b) < 55]
                    solid = {(i % img.width, i // img.width) for i, p in enumerate(img.getdata())
                             if p[3] >= 160}
                    detached = [(x, y) for x, y in dark if not any(
                        (x+u, y+v) in solid for u in range(-2, 3) for v in range(-2, 3))]
                    # BC3 can leave a lone low-alpha texel on the outer
                    # wing wisps. No patch or ink at the atlas cutoff (24).
                    fringe.append([img.getpixel(xy)[3] for xy in detached])
                    self.assertLessEqual(len(detached), 1, (prefix, direction, n))
                    self.assertTrue(all(a < 24 for a in fringe[-1]), (prefix, direction, n))
            print(prefix, "max eye travel", max(abs(z-eyes[0]) for z in eyes),
                  "wing top px", tops, "isolated low alpha", fringe)
            self.assertLess(max(abs(z-eyes[0]) for z in eyes), 1)
            if prefix.endswith("_hover"):
                self.assertGreater(tops[1]-tops[0], 15)

    def test_golden_strands_and_individual_grains_and_flecks(self):
        for channel, count in (("tail", 2), ("dust", 4)):
            img = texture((ROOT / f"mod/fx/nw_bee_swarm_{channel}.tex").read_bytes(), unpremultiply=True)
            self.assertEqual(img.size, (128 * count, 128))
            sizes = []
            for i in range(count):
                tile = img.crop((128*i, 0, 128*(i+1), 128))
                l, t, r, b = tile.getchannel("A").point(lambda a: 255 if a >= 40 else 0).getbbox()
                self.assertGreater(min(l, t, 128-r, 128-b), 0)
                sizes.append((r-l, b-t))
                if channel == "tail":
                    opaque = [rgb for *rgb, a in tile.getdata() if a >= 170]
                    self.assertTrue(any(min(rgb) > 195 for rgb in opaque))
                    self.assertTrue(any(r > 205 and g > 115 and b < 115 for r, g, b in opaque))
                    self.assertTrue(all(r > 150 for r, g, b in opaque), "muddy outline")
            if channel == "tail":
                self.assertGreater(sizes[0][1], 1.6*sizes[1][1])
            else:
                self.assertTrue(all(.8 < w/h < 1.3 and w <= 42 for w, h in sizes[:2]))
                self.assertTrue(all(w > 5*h for w, h in sizes[2:]))
                self.assertGreater(sizes[0][0], 1.6*sizes[1][0])
