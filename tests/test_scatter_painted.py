"""Registration of the three flint facets, their glint and the joined gold stroke."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import read_animation, read_build


class ScatterMotion(unittest.TestCase):
    def test_registered_tips_and_breakup(self):
        with ZipFile(ROOT / "mod/anim/nw_scatter.zip") as archive:
            build = read_build(archive.read("build.bin"))
            clips = {c["name"]: c["frames"] for c in read_animation(archive.read("anim.bin"))}

        def projected_tip(element, x, y):
            ox, oy, w, h = build["frames"][element[0]][0][2:6]
            a, b, c, d, tx, ty, _ = element[3:]
            x, y = x + ox - w/2, y + oy - h/2
            return a*x + c*y + tx, b*x + d*y + ty

        # Compare the actual painted sections on the horizontal clip. The
        # tangent and the two scales are checked through every turn below.
        drawings = ROOT / "assets_src/art_v1/runtime/nw_scatter"
        with Image.open(drawings / "tail_root.png") as image:
            stroke = image.copy()
        ink = stroke.getchannel("A").point(lambda a: 255 if a >= 24 else 0)
        left, top, right, bottom = ink.getbbox()

        def check_join(name, head, tail):
            with Image.open(drawings / (name + ".png")) as image:
                alpha = image.getchannel("A")
            l, t, r, b = alpha.point(lambda a: 255 if a >= 24 else 0).getbbox()
            hx, hy = projected_tip(head, 0, 0)
            row = round(-hy/head[6])
            rear = next(x for x in range(l, r) if alpha.getpixel((x, row)) >= 128)
            seam = hx + rear*head[3]
            x0, y0 = projected_tip(tail, 0, 0)
            sx, sy = tail[3], tail[6]
            # The new short root bridges the body to the detached ink strip.
            # Its rear is visible and its opaque front tucks into the head.
            self.assertLess(x0 + left*sx, seam)
            self.assertGreater(x0 + right*sx, seam)
            self.assertAlmostEqual((bottom-top)*sy, 150*.34*.95*45/161, places=4)
            overlap = exposed = 0
            for x in range(left, right):
                for y in range(top, bottom):
                    if not ink.getpixel((x, y)):
                        continue
                    u, v = round((x0+x*sx-hx)/head[3]), round((y0+y*sy-hy)/head[6])
                    if 0 <= u < alpha.width and 0 <= v < alpha.height and alpha.getpixel((u, v)) >= 200:
                        overlap += 1
                    elif x0+x*sx < seam:
                        exposed += 1
            self.assertGreater(overlap, 0, name)
            self.assertGreater(exposed, 0, name)

        # Right ink edge and centre of the last column at alpha >= 24.
        bodies = (("head_a", 353, 184.5), ("head_b", 352, 185), ("head_c", 345, 187))
        for i in range(128):
            angle = math.tau*i/128
            cycle, pulse = clips[f"scatter_dir_{i}"], []
            self.assertEqual(len(cycle), 9)
            for n, frame in enumerate(cycle):
                elements = {build["names"][e[0]]: e for e in frame["elements"]}
                name, x, y = bodies[n//3]
                self.assertEqual(set(elements), {name, "tip_glint", "tail_root"})
                head, glint, tail = elements[name], elements["tip_glint"], elements["tail_root"]
                self.assertLess(glint[-1], head[-1])
                self.assertLess(head[-1], tail[-1])
                if i == 0 and n%3 == 0:
                    check_join(name, head, tail)
                for e, axis in ((tail[3:5], (math.cos(angle), math.sin(angle))),
                                (tail[5:7], (-math.sin(angle), math.cos(angle)))):
                    scale = math.hypot(*e)
                    for value, direction in zip(e, axis):
                        self.assertAlmostEqual(value/scale, direction, places=5)
                self.assertAlmostEqual(math.hypot(*tail[3:5]), 150*.34/(right-left), places=5)
                self.assertAlmostEqual(math.hypot(*tail[5:7]), 150*.34*.95/(right-left), places=5)
                join_x, join_y = projected_tip(tail, 256, 147.5)
                self.assertAlmostEqual(join_x, -.22*150*math.cos(angle), delta=.05)
                self.assertAlmostEqual(join_y, -.22*150*math.sin(angle), delta=.05)
                for e, tip, distance in ((head, (x, y), 138), (glint, (324, 187.5), 122)):
                    px, py = projected_tip(e, *tip)
                    radius = distance * .84/295 * 150
                    self.assertAlmostEqual(px, radius*math.cos(angle), delta=.05)
                    self.assertAlmostEqual(py, radius*math.sin(angle), delta=.05)
                pulse.append(math.hypot(glint[3], glint[4]))
            self.assertGreater(max(pulse)/min(pulse), 1.1)
            hits = [fr["elements"][0] for fr in clips[f"scatter_hit_dir_{i}"]]
            self.assertEqual([build["names"][e[0]] for e in hits],
                             ["hit_flash"]*2 + ["hit_shards"]*4)
            spray = [math.hypot(e[3], e[4]) for e in hits[2:]]
            self.assertTrue(all(a < b for a, b in zip(spray, spray[1:])))
