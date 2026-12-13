"""Inspect the compiled, compressed stars and particle strips in game units."""
import cmath
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class StarVortexPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_star_vortex.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(name)) for name in art.build["atlases"]]
        art.cache = {}
        cls.art = art
        cls.clips = {c["name"]: [
            {art.build["names"][e[0]]: e[3:] for e in f["elements"]} for f in c["frames"]
        ] for c in art.clips}

    def test_unbroken_spin_through_all_trajectory_changes(self):
        cycle = self.clips["star_vortex_dir_0"]
        self.assertEqual(len(cycle), 24)
        for i in range(1, 128):
            self.assertEqual(self.clips[f"star_vortex_dir_{i}"], cycle)
        pulse = []
        for n, pose in enumerate(cycle):
            body = f"head_{1 + n // 2 % 3}"
            self.assertEqual(set(pose), {body, "core_glow"})
            a, b, _, _, x, y, depth = pose["core_glow"]
            self.assertLess(depth, pose[body][-1])
            self.assertEqual((x, y), (0, 0))
            pulse.append(math.hypot(a, b))
            # The four-fold moment measures the actual white rays in the
            # composite. Bounds alone include the asymmetric orbiting wisps.
            img, (left, top) = self.art.render_frame("star_vortex_dir_0", n)
            rays = [complex(left + i % img.width + .5, top + i // img.width + .5)
                    for i, pixel in enumerate(img.getdata()) if min(pixel) >= 220]
            self.assertGreater(len(rays), .02 * (.83 * 150) ** 2)
            self.assertLess(abs(sum(rays) / len(rays)), 1.25, n)
            angle = math.degrees(cmath.phase(sum(z ** 4 for z in rays))) / 4
            self.assertAlmostEqual(math.remainder(angle - n * 15, 90), 0, delta=1.5, msg=n)
        self.assertTrue(1.1 < max(pulse) / min(pulse) < 1.2)

    def test_single_piece_clips_and_real_contact_sequence(self):
        self.assertNotIn("shadow", self.clips)
        for name in ("launch_star", "swirl_arc", "mote_large", "fleck_long"):
            self.assertEqual(len(self.clips[name]), 32)
            self.assertTrue(all(set(pose) == {name} for pose in self.clips[name]))
        impact = self.clips["star_vortex_hit_dir_0"]
        for i in range(1, 128):
            self.assertEqual(self.clips[f"star_vortex_hit_dir_{i}"], impact)
        self.assertEqual([list(p) for p in impact], [["hit_flash"]] * 2 + [["hit_burst"]] * 4)
        spread = [p["hit_burst"][0] for p in impact[2:]]
        self.assertTrue(all(a < b for a, b in zip(spread, spread[1:])))

    def test_bright_ribbon_root_and_single_motes(self):
        for channel, count in (("tail", 2), ("dust", 4)):
            strip = texture((ROOT / f"mod/fx/nw_star_vortex_{channel}.tex").read_bytes())
            self.assertEqual(strip.size, (128 * count, 128))
            sizes = []
            for i in range(count):
                tile = strip.crop((128 * i, 0, 128 * (i + 1), 128))
                mask = tile.getchannel("A").point(lambda a: 255 if a > 48 else 0)
                l, t, r, b = mask.getbbox()
                self.assertTrue(min(l, t, 128 - r, 128 - b) > 0)
                sizes.append((r - l, b - t))
                if channel == "tail" and i == 0:
                    white = [j % 128 for j, p in enumerate(tile.getdata()) if min(p) >= 220]
                    self.assertLess(sum(white) / len(white), 32)
            if channel == "tail":
                self.assertGreater(sizes[0][1], 1.8 * sizes[1][1])
            else:
                self.assertGreater(sizes[0][0], 2 * sizes[1][0])
                self.assertGreater(sizes[2][0], 1.7 * sizes[3][0])
