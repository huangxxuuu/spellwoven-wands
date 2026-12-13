"""Measure the packed discharge, including its eleven thin strokes and stars."""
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


class ShockRingPainted(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        art = NativeAnimation.__new__(NativeAnimation)
        with ZipFile(ROOT / "mod/anim/nw_shock_ring_layers.zip") as archive:
            art.build = read_build(archive.read("build.bin"))
            art.clips = read_animation(archive.read("anim.bin"))
            art.atlases = [texture(archive.read(path), unpremultiply=True)
                           for path in art.build["atlases"]]
        art.cache = {}
        cls.art = art

    def test_registered_ground_bands_and_colour(self):
        # Unit diameter is 150 px. Sample each sector equally so a long
        # offshoot or a bright knot cannot set the apparent playing radius.
        bright = ("arc_ring_1", "arc_ring_2", "arc_ring_3", "pulse_ring")
        for name in (*bright, "arc_ring_fade", "etch_ring_a", "etch_ring_cool"):
            image, (left, top) = self.art.render_frame(name)
            rgba = np.asarray(image)
            mask = rgba[:, :, 3] >= 96
            if name in bright:
                dense = rgba[:, :, 3] >= 175
                rgb = rgba[dense, :3]
                red, green, blue = rgb.T
                self.assertGreater(np.sum(rgb.min(axis=1) >= 225), 1000, name)
                self.assertGreater(np.mean((blue > red) & (red > green)), .7, name)
                self.assertLess(np.mean(rgb.max(axis=1) < 55), .01, name)
                mask = dense & (rgba[:, :, 0] >= 215)
            y, x = np.where(mask)
            x, y = x + .5 + left, y + .5 + top
            radius = np.hypot(x, y)
            sector = np.floor(np.arctan2(y, x)*12/math.pi)
            self.assertEqual(len(np.unique(sector)), 24, name)
            bands = [np.median(radius[sector == i]) for i in range(-12, 12)]
            self.assertAlmostEqual(np.median(bands), 75, delta=.5, msg=name)
            self.assertLess(max(abs(d-75) for d in bands), 6.5, name)
            if name == "pulse_ring":
                self.assertTrue(29 < radius.min() < 42)
            else:
                self.assertGreater(radius.min(), 47, name)

    def test_live_branch_tips_point_to_the_centre(self):
        # Recover each tip from the most distant 1% of the packed stroke.
        # In DST OnGround, image down maps to +Z and positive yaw rotates
        # towards -Z. Measure the Lua renderer's actual yaw at three roots.
        tips = {}
        for clip in ("bolt_1", "bolt_2"):
            frame, (left, top) = self.art.render_frame(clip)
            y, x = np.where(np.asarray(frame)[:, :, 3] >= 96)
            x, z = x + .5 + left, y + .5 + top
            distance = np.hypot(x, z)
            tip = distance >= np.percentile(distance, 99)
            tips[clip] = complex(x[tip].mean(), z[tip].mean()) / 150

        lua = LuaRuntime(unpack_returned_tuples=True)
        lua.globals().package.path = (ROOT / "mod/scripts/?.lua").as_posix() + ";" + lua.globals().package.path
        draw = lua.execute("""
            local art = require("nw/shock_ring_vfx")
            return function(at, elapsed, radius)
                local ink = {forks={}, billboard=function() end}
                function ink:ground(slot,clip,w,x,z,alpha,yaw)
                    if clip:find("^bolt_") then
                        self.forks[slot] = {clip=clip,w=w,x=x,z=z,yaw=yaw}
                    end
                end
                art.draw({seed=417, duration=2, phase="pulse", age=at+elapsed,
                    elapsed=elapsed, radius=radius, size=radius/2}, ink)
                return ink.forks
            end
        """)
        for at in (.85, 1.85):
            for elapsed, radius in ((0, .2), (.05, 2), (.08, 10)):
                forks = draw(at, elapsed, radius)
                self.assertEqual(len(list(forks)), 3)
                for slot, p in forks.items():
                    angle = math.radians(-p.yaw)
                    origin = complex(p.x, p.z)
                    vector = p.w * tips[p.clip] * complex(math.cos(angle), math.sin(angle))
                    inward = vector / -origin
                    error = math.degrees(math.atan2(inward.imag, inward.real))
                    self.assertAlmostEqual(error, 0, delta=1, msg=slot)
                    self.assertTrue(.5 < abs(origin + vector)/radius < .84, slot)

    def test_independent_strokes(self):
        angles = (153, 31, 69, 30, 130)
        for stem, count in (("bolt", 2), ("spark", 5), ("mote", 4)):
            for i in range(1, count+1):
                name = f"{stem}_{i}"
                image, (left, top) = self.art.symbol(name)
                alpha = np.asarray(image)[:, :, 3]
                y, x = np.where(alpha >= 96)
                self.assertGreater(len(x), 120, name)
                frames = self.art.clip(name)["frames"]
                self.assertEqual(len(frames), 32 if stem == "spark" else 1, name)
                weights = alpha[y, x].astype(float)**2
                x, y = x + .5 + left, -(y + .5 + top)
                if stem == "bolt":
                    # Both forks grow from the upper-right end of the cut.
                    self.assertLess(x.mean(), -30)
                    self.assertLess(y.mean(), -20)
                    self.assertLess(np.hypot(x, y).min(), 3)
                    continue
                self.assertLess(np.hypot(x.mean(), y.mean()), 1)
                if stem == "spark":
                    major = np.linalg.eigh(np.cov([x, y], aweights=weights))[1][:, -1]
                    tilt = math.degrees(math.atan2(major[1], major[0])) % 180
                    self.assertAlmostEqual(tilt, angles[i-1], delta=1, msg=name)
                    for step, pose in enumerate(frames):
                        a, b, c, d = pose["elements"][0][3:7]
                        self.assertAlmostEqual(a/math.hypot(a, b), math.cos(step*math.tau/32))
                        self.assertAlmostEqual(b/math.hypot(a, b), math.sin(step*math.tau/32))
                        self.assertAlmostEqual(a, d)
                        self.assertAlmostEqual(b, -c)
