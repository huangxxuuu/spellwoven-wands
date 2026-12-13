"""Measure the spinning bore and both contacts in the compiled game archive."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


class GlassDiscPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_glass_disc.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(p)) for p in art.build["atlases"]]
        art.cache = {}
        cls.art = art
        cls.clips = {c["name"]: [
            {art.build["names"][e[0]]: e[3:] for e in f["elements"]} for f in c["frames"]
        ] for c in art.clips}

    def test_pivot_hole_and_spin_across_return(self):
        poses = self.clips["glass_disc_dir_0"]
        self.assertEqual(len(poses), 24)
        # Switching the trajectory clip in the middle of a return must not
        # rotate the tooth pattern or the wood grain an extra half turn.
        for i in range(1, 128):
            self.assertEqual(self.clips[f"glass_disc_dir_{i}"], poses)
        glints = texture((ROOT / "mod/fx/nw_glass_disc_glint.tex").read_bytes()).getchannel("A")
        self.assertEqual(glints.size, (512, 128))
        for tile in range(4):
            alpha = glints.crop((128*tile, 0, 128*(tile+1), 128))
            self.assertEqual(alpha.getbbox() is None, tile == 3)
        angles = []
        for n, pose in enumerate(poses):
            body = f"disc_{n % 3 + 1}"
            self.assertEqual(set(pose), {body})
            a, b, c, d, x, y, _ = pose[body]
            self.assertEqual((x, y), (0, 0))
            self.assertAlmostEqual(math.hypot(a, b), math.hypot(c, d), places=6)
            angles.append(math.degrees(math.atan2(b, a)) - (0, 10.6, -5.8)[n % 3])
            # Sample after native atlas compression and layering, not the raw
            # cutout. All eight rays should meet the wooden rim at ~28 px.
            image, (left, top) = self.art.render_frame("glass_disc_dir_0", n)
            alpha = image.getchannel("A")
            self.assertIsNone(alpha.crop((-left-16, -top-16, -left+16, -top+16)).getbbox())
            for i in range(8):
                angle = i * math.pi / 4
                ray = (alpha.getpixel((round(r*math.cos(angle))-left, round(r*math.sin(angle))-top))
                       for r in range(40))
                first = next(r for r, opacity in enumerate(ray) if opacity >= 128)
                self.assertTrue(25 <= first <= 31, (n, i, first))
        for a, b in zip(angles, angles[1:] + angles[:1]):
            self.assertAlmostEqual((a-b) % 360, 15, places=4)

    def test_directional_pass_and_terminal_break(self):
        for i in range(128):
            angle = math.tau * i / 128
            u, v = math.cos(angle), math.sin(angle)
            through = self.clips[f"glass_disc_pierce_dir_{i}"]
            final = self.clips[f"glass_disc_hit_dir_{i}"]
            self.assertEqual((len(through), len(final)), (6, 6))
            advance, spread = 0, 0
            for n, (p, h) in enumerate(zip(through, final)):
                self.assertEqual(set(p), {"hit_flash", "pierce_slash"} if n < 2 else {"pierce_slash"})
                self.assertEqual(set(h), {"hit_flash"} if n < 2 else {"hit_shatter"})
                for pose in (p, h):
                    for a, b, _, _, x, y, _ in pose.values():
                        self.assertGreater(a*u+b*v, 0)
                        self.assertAlmostEqual(b*u-a*v, 0, places=5)
                        self.assertAlmostEqual(y*u-x*v, 0, places=4)
                x, y = p["pierce_slash"][4:6]
                self.assertGreater(x*u+y*v, advance)
                advance = x*u+y*v
                if n >= 2:
                    width = math.hypot(*h["hit_shatter"][:2])
                    self.assertGreater(width, spread)
                    spread = width

    def test_old_glass_disc_is_still_available_to_swapper(self):
        with ZipFile(ROOT / "mod/anim/nw_elemental_flight.zip") as archive:
            names = {clip["name"] for clip in read_animation(archive.read("anim.bin"))}
        self.assertTrue({f"glass_disc_dir_{i}" for i in range(32)} <= names)
