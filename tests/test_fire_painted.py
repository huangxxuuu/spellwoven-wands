"""Check registration and the ink left visible by the animated heat layer."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import read_animation, read_build


class FireMotion(unittest.TestCase):
    def test_front_registration_and_pulse(self):
        with ZipFile(ROOT / "mod/anim/nw_fire.zip") as archive:
            build = read_build(archive.read("build.bin"))
            clips = {clip["name"]: clip["frames"] for clip in read_animation(archive.read("anim.bin"))}

        # Right edge and centre of the last ink column on the approved sheet.
        tips = ((369, 184.5), (369, 186), (368, 180))
        drawings = ROOT / "assets_src/art_v1/runtime/nw_fire"
        with Image.open(drawings / "core_glow.png") as image:
            glow = image.getchannel("A")
        for i in range(128):
            theta = math.tau*i/128
            cycle = clips[f"fire_dir_{i}"]
            pulse = []
            for n, frame in enumerate(cycle):
                layers = {build["names"][e[0]]: e for e in frame["elements"]}
                name = f"head_{n//2+1}"
                self.assertEqual(set(layers), {name, "core_glow"})
                body, core = layers[name], layers["core_glow"]
                a, b, c, d, tx, ty, _ = body[3:]
                ox, oy, w, h = build["frames"][body[0]][0][2:6]
                tip_x, tip_y = tips[n//2]
                x, y = tip_x + ox - w/2, tip_y + oy - h/2
                self.assertAlmostEqual(a*x+c*y+tx, 144*150*1.30/345*math.cos(theta), delta=.05)
                self.assertAlmostEqual(b*x+d*y+ty, 144*150*1.30/345*math.sin(theta), delta=.05)
                pulse.append(math.hypot(core[3], core[4]))
                if i == 0:
                    # Test opaque dark red ink under the moving core, in
                    # symbol coordinates. Rotating both together preserves it.
                    self.assertLess(core[-1], body[-1])
                    u, v, gw, gh = build["frames"][core[0]][0][2:6]
                    with Image.open(drawings / (name + ".png")) as source:
                        dark = covered = 0
                        for k, (red, green, blue, alpha) in enumerate(source.getdata()):
                            if alpha < 200 or red > 108 or green > 38 or blue > 35:
                                continue
                            dark += 1
                            py, px = divmod(k, source.width)
                            gx = round(((px+ox-w/2)*a+tx-core[7])/core[3]+gw/2-u)
                            gy = round(((py+oy-h/2)*d+ty-core[8])/core[6]+gh/2-v)
                            if 0 <= gx < gw and 0 <= gy < gh and glow.getpixel((gx, gy)) >= 128:
                                covered += 1
                    self.assertGreater(dark, 500)
                    self.assertLess(covered, dark*.02)
            self.assertEqual(len(cycle), 6)
            self.assertGreater(max(pulse)/min(pulse), 1.08)
            for n in range(0, 6, 2):
                self.assertNotAlmostEqual(pulse[n], pulse[n+1])
