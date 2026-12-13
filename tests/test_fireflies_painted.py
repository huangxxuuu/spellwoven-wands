"""Measure the moving lantern and its joins in the shipped, BC3-compressed art."""
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from native_animation import NativeAnimation, read_animation, read_build, texture


def transform(matrix, point):
    a, b, c, d, x, y, _ = matrix
    return complex(a, b)*point.real + complex(c, d)*point.imag + complex(x, y)


class FirefliesPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_fireflies.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(name)) for name in art.build["atlases"]]
        art.cache = {}
        cls.art = art
        cls.clips = {c["name"]: [
            {art.build["names"][e[0]]: e[3:] for e in f["elements"]} for f in c["frames"]
        ] for c in art.clips}
        # The redesigned fruit is the pivot. Its white petals and eyes
        # extend to both sides, so splitting the image at x=0 is ambiguous.
        cls.glow, cls.glow_origin = art.symbol("lantern_glow")

    def test_upright_poses_and_real_light_centres(self):
        for i in range(128):
            left = 32 < i < 96
            for prefix, count in (("fireflies_hover", 30), ("fireflies", 6)):
                cycle = self.clips[f"{prefix}_dir_{i}"]
                self.assertEqual(len(cycle), count)
                for n, pose in enumerate(cycle):
                    body = f"idle_{1 + n//3 % 2}" if count == 30 else "attack_1"
                    a,b,c,d,_,_,depth = pose[body]
                    self.assertEqual(a*d-b*c < 0, left)
                    self.assertAlmostEqual(math.remainder(math.atan2(b,a)-math.tau*i/128, math.tau), 0, places=6)
                    self.assertLess(depth, pose["lantern_glow"][-1])
                    lamp = transform(pose[body], 0j)
                    halo = transform(pose["lantern_glow"], 0j)
                    self.assertLess(abs(lamp-halo), 1, (i,n))
                    self.assertLess(abs(lamp), 1)
                    if count == 30:
                        self.assertAlmostEqual(math.hypot(a,b), 150/400, places=5)
                        self.assertEqual(set(pose), {body, "lantern_glow"})
                    else:
                        root = transform(pose["glow_tail_a"], 0j)
                        # The tail starts at the lower rear glint of the fruit.
                        self.assertLess(abs(root-transform(pose[body], complex(-59,41))), 1, (i,n))

    def test_full_breath_and_staggered_pair(self):
        cycle = self.clips["fireflies_hover_dir_0"]
        widths, brightness = [], []
        for n, pose in enumerate(cycle):
            matrix = pose["lantern_glow"]
            width = matrix[0]*231/150
            widths.append(width)
            self.assertAlmostEqual(width, .49+.066*math.sin(math.tau*n/30), places=5)
            # Sample the halo itself, as the redesigned fruit now occludes
            # the old fixed patch beside the abdomen.
            extent = round(36 / matrix[0])
            x, y = (-p for p in self.glow_origin)
            band = self.glow.crop((x-extent-3, y-8, x-extent+3, y+8))
            brightness.append(sum(min(p[0], p[1], p[3]) for p in band.getdata()))
        self.assertAlmostEqual(min(widths), .42436, places=4)
        self.assertAlmostEqual(max(widths), .55564, places=4)
        for i, width in enumerate(widths):
            self.assertAlmostEqual(width+widths[(i+15) % 30], .98, places=5)
            self.assertLess(abs(width-widths[i-1]), .014)
        self.assertGreater(brightness[7], brightness[22])
        self.assertGreater(brightness[9], brightness[24])
        self.assertGreater(brightness[7], 96*24)

    def test_left_and_right_trail_overlap_at_nominal_speed(self):
        tail = texture((ROOT / "mod/fx/nw_fireflies_tail.tex").read_bytes())
        self.assertEqual(tail.size, (256,128))
        widths = []
        for i in range(2):
            tile = tail.crop((i*128,0,(i+1)*128,128))
            a = tile.getchannel("A").point(lambda value: 255 if value >= 48 else 0)
            l,t,r,b = a.getbbox()
            self.assertGreater(min(l,t,128-r,128-b), 0)
            widths.append(b-t)
        self.assertGreater(widths[0], 2*widths[1])
        # The last stroke can be one complete sample gap behind the head.
        # Only count pixels with visible ink in BOTH native layers.
        for direction, sign in ((0,1), (64,-1)):
            img, (l,t) = self.art.render_frame(f"fireflies_dir_{direction}")
            for gap in (0, 16/54):
                common = set()
                for u in range(128):
                    for v in range(128):
                        if tail.getpixel((u,v))[3] < 48:
                            continue
                        x = sign*(-.68-gap+(u+.5-64)*1.02/128)
                        y = .155+sign*(v+.5-64)*1.02*.90/128
                        px,py = round(x*150-l),round(y*150-t)
                        if 0 <= px < img.width and 0 <= py < img.height and img.getpixel((px,py))[3] >= 48:
                            common.add(px)
                self.assertGreaterEqual(len(common), 15, (direction, gap))

    def test_motes_and_contact_art(self):
        dust = texture((ROOT / "mod/fx/nw_fireflies_dust.tex").read_bytes())
        self.assertEqual(dust.size, (512,128))
        for i in range(4):
            tile = dust.crop((128*i,0,128*(i+1),128))
            white = [complex(j%128-63.5, j//128-63.5) for j,p in enumerate(tile.getdata()) if min(p)>=210]
            self.assertGreater(len(white), 18)
            self.assertLess(abs(sum(white)/len(white)), 3)
            self.assertLess(max(map(abs,white)), 20)
        for clip in ("flutter_glow", "orbit_wisp"):
            self.assertEqual(len(self.clips[clip]), 32)
        for i in range(128):
            hit = self.clips[f"fireflies_hit_dir_{i}"]
            self.assertEqual([list(p) for p in hit], [["hit_flash"]]*2+[["hit_dust"]]*4)
            spread = [p["hit_dust"][0] for p in hit[2:]]
            self.assertTrue(all(a < b for a,b in zip(spread,spread[1:])))
