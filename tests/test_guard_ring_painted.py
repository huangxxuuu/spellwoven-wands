"""Check the compiled guard animations at the pivots the game actually uses."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

import numpy as np
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class GuardRingPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_guard_ring_layers.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(path)) for path in art.build["atlases"]]
        art.cache = {}
        cls.art = art

    def visible(self, name, threshold):
        frame, (left, top) = self.art.render_frame(name)
        y, x = np.where(np.asarray(frame)[:, :, 3] >= threshold)
        self.assertGreater(len(x), 100, name)
        return (x + .5 + left) / 150, (y + .5 + top) / 150

    def test_orbit_shields_leave_the_centre_open(self):
        config = ROOT / "mod/scripts/nw/constants/visuals/guard_ring_vfx.lua"
        styles = LuaRuntime().execute(config.read_text(encoding="utf-8"))
        self.assertEqual(styles.angles, 16)
        self.assertAlmostEqual(styles.width * 150, 102)
        names = {clip["name"] for clip in self.art.clips}
        self.assertFalse({"orbit_arc_a", "orbit_arc_b", "gold_motes"} & names)
        for index in range(16):
            # Only the shield orbits. Its projection must leave the centre
            # open even at the most foreshortened point on the 35-degree orbit.
            angle = math.tau * index / 16
            x, y = self.visible(f"shield_{index}", 96)
            dx = 2.5 * math.sin(angle) + x * styles.width
            dy = 2.5 * math.cos(angle) * math.sin(math.radians(35)) + y * styles.width
            self.assertGreater(float(np.hypot(dx, dy).min()), .7, index)

    def test_body_views_are_centred_and_share_one_scale(self):
        scale = None
        for i in range(16):
            clip = f"shield_{i}"
            frames = self.art.clip(clip)["frames"]
            self.assertEqual(len(frames), 1)
            element, = frames[0]["elements"]
            self.assertEqual(self.art.build["names"][element[0]], clip)
            a, b, c, d, tx, ty = element[3:9]
            if scale is None:
                scale = a
            self.assertEqual((a, b, c, d, tx, ty), (scale, 0, 0, scale, 0, 0))
            x, y = self.visible(clip, 24)
            # The sheet uses the front pose ink width as the common basis.
            self.assertAlmostEqual(x.min() + x.max(), 0, delta=.035, msg=clip)
            self.assertAlmostEqual(y.min() + y.max(), 0, delta=.035, msg=clip)
            if i == 0:
                self.assertAlmostEqual(np.ptp(x), 1, delta=.025)
        for clip in ("parry_wave_1", "parry_wave_2", "shatter_burst"):
            x, y = self.visible(clip, 60)
            self.assertLess(np.hypot(x, y).min(), .035, clip)

    def test_debris_and_sparks_are_single_rotating_pieces(self):
        for stem, count in (("wood", 4), ("spark", 5)):
            for i in range(1, count + 1):
                name = f"{stem}_{i}"
                self.assertEqual(len(self.art.clip(name)["frames"]), 32, name)
                image, _ = self.art.symbol(name)
                y, x = np.where(np.asarray(image)[:, :, 3] >= 64)
                points = set(zip(x.tolist(), y.tolist()))
                n = len(points)
                self.assertGreater(n, 250, name)
                # Alpha compression can add a few scattered edge pixels.
                largest = 0
                while points:
                    stack, size = [points.pop()], 0
                    while stack:
                        u, v = stack.pop()
                        size += 1
                        for a in range(u-1, u+2):
                            for b in range(v-1, v+2):
                                if (a, b) in points:
                                    points.remove((a, b))
                                    stack.append((a, b))
                    largest = max(largest, size)
                self.assertGreater(largest/n, .99, name)
