"""Approved cuts, compiled poses, and UV strips of the painted flight banks."""
import hashlib
import json
import math
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from animation_atlas import validate_animation_archive, validate_ktex
from native_animation import read_animation, read_build, texture


CARDS = {
    "gust": ("gust-split-atlas-01.png", 8, ("blade_a",)),
    "spore_ball": ("spore_ball-split-atlas-01.png", 18, ("tight", "swollen", "ripe")),
    "grow_orb": ("grow_orb-split-atlas-01.png", 15, ("closed", "opening", "bloom")),
    "heal_bolt": ("heal_bolt-split-atlas-02-clean.png", 10, ("upstroke",)),
    "scatter": ("scatter-split-atlas-01.png", 9, ("head_a",)),
    "fire": ("fire-split-atlas-01.png", 6, ("head_1",)),
    "frost": ("frost-split-atlas-01-clean.png", 8, ("head_1",)),
}
TRIO = {"scatter", "fire", "frost"}
SUBPART_COUNTS = {"heal_bolt": 2, "scatter": 4, "fire": 4, "frost": 5}


def manifest(card):
    folder = ROOT / "assets_src/art_v1/runtime" / ("nw_" + card)
    return folder, json.loads((folder / "manifest.json").read_text(encoding="utf8"))


class PaintedFlights(unittest.TestCase):
    def test_approved_unmodified_crops_and_exclusions(self):
        for card, (filename, _, _) in CARDS.items():
            with self.subTest(card=card):
                folder, meta = manifest(card)
                batch = "three" if card in TRIO else "five"
                sheet = ROOT / f"assets_src/projectiles/split_atlases_{batch}_spells_20261213" / filename
                self.assertEqual(ROOT / meta["source"], sheet)
                self.assertEqual(hashlib.sha256(sheet.read_bytes()).hexdigest(), meta["sha256"])
                cells = {tuple(v["cell"]) for v in meta["parts"].values() if "parent" not in v}
                self.assertEqual(cells, {(r, c) for r in range(1, 4) for c in range(1, 5)})
                extra = {}
                for entry in meta.get("extra_sheets", []):
                    path = ROOT / entry["source"]
                    self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(), entry["sha256"])
                    extra.update(dict.fromkeys(entry["parts"], path))
                brushes = {key for keys in meta["particles"].values() for key in keys} & extra.keys()
                for name, info in meta["parts"].items():
                    with Image.open(extra.get(name, sheet)) as source:
                        if name in brushes:
                            self.assertFalse((folder / (name + ".png")).exists())
                            ink = source.crop(info["box"]).getchannel("A").point(lambda a: 255 if a >= 24 else 0)
                            self.assertEqual(ink.getbbox(), tuple(info["ink"]))
                            continue
                        if name == "shadow":
                            self.assertIn(name, meta["excluded"])
                            continue
                        with Image.open(folder / (name + ".png")) as img:
                            self.assertEqual(img.tobytes(), source.crop(info["box"]).tobytes(), name)
                            self.assertTrue(img.getchannel("A").getbbox())
                self.assertEqual(sum("parent" in v for v in meta["parts"].values()),
                                 SUBPART_COUNTS.get(card, 0))

    def test_native_uv_strips(self):
        for card in CARDS:
            folder, meta = manifest(card)
            self.assertEqual(set(meta["particles"]), {"tail", "dust", "core", "wisp"} if card == "scatter" else {"tail", "dust"})
            for channel, frames in meta["particles"].items():
                with self.subTest(card=card, channel=channel):
                    stem = f"nw_{card}_{channel}"
                    data = (ROOT / "mod/fx" / (stem + ".tex")).read_bytes()
                    validate_ktex(data, stem)
                    strip = texture(data)
                    self.assertEqual(strip.size, (128 * len(frames), 128))
                    widths = []
                    for i in range(len(frames)):
                        tile = strip.crop((128*i, 0, 128*(i+1), 128))
                        ink = tile.getchannel("A").point(lambda a: 255 if a > 30 else 0).getbbox()
                        self.assertIsNotNone(ink)
                        self.assertTrue(ink[0] >= 1 and ink[2] <= 127)
                        widths.append(ink[2] - ink[0])
                    if card == "grow_orb" and channel == "tail":
                        self.assertTrue(widths[0] < widths[1] < widths[2] == widths[3])

    def test_every_shipped_clip_and_tangent(self):
        for card, (_, period, bodies) in CARDS.items():
            with self.subTest(card=card):
                _, meta = manifest(card)
                path = ROOT / "mod/anim" / ("nw_" + card + ".zip")
                self.assertEqual(validate_animation_archive(path)["build"], "nw_" + card)
                with ZipFile(path) as archive:
                    build = read_build(archive.read("build.bin"))
                    clips = {c["name"]: c for c in read_animation(archive.read("anim.bin"))}
                names = {build["names"][key] for key in build["frames"]}
                extra = {k for sheet in meta.get("extra_sheets", []) for k in sheet["parts"]}
                brushes = {k for frames in meta["particles"].values() for k in frames} & extra
                self.assertEqual(names, set(meta["parts"]) - set(meta.get("excluded", [])) - brushes)
                self.assertNotIn("shadow", names)
                self.assertNotIn("shadow", clips)
                if card in TRIO:
                    self.assertTrue(names.isdisjoint({"ground", "skim", "shadow", "pool", "ring"}))
                self.assertEqual(len(clips), meta["clips"])
                self.assertTrue(all(c["fps"] == 30 for c in clips.values()))
                for name in meta["spin"]:
                    self.assertEqual(len(clips[name]["frames"]), 32)
                for direction in range(128):
                    theta = math.tau * direction / 128
                    last_width = 0
                    for i, body in enumerate(bodies):
                        suffix = f"_{i+1}" if len(bodies) > 1 else ""
                        poses = clips[f"{card}{suffix}_dir_{direction}"]["frames"]
                        self.assertEqual(len(poses), period)
                        layers = {build["names"][e[0]]: e[3:] for e in poses[0]["elements"]}
                        a, b, _, _, tx, ty, *_ = layers[body]
                        self.assertAlmostEqual(tx, 0, places=4)
                        self.assertAlmostEqual(ty, 0, places=4)
                        m = math.hypot(a, b)
                        angle = theta
                        if card in ("spore_ball", "grow_orb"):
                            c, d = layers[body][2:4]
                            self.assertEqual(a*d - b*c < 0, math.cos(theta) < -1e-9)
                        if card == "frost":
                            # The two ink endpoints are not level in the source.
                            # test_frost_painted measures both transformed spines.
                            angle += math.atan2(43.5, 325)
                        self.assertAlmostEqual(a/m, math.cos(angle), places=5)
                        self.assertAlmostEqual(b/m, math.sin(angle), places=5)
                        l, _, r, _ = meta["parts"][body]["ink"]
                        width = (r-l)*m/150
                        self.assertTrue(.76 <= width <= 1.35 and width > last_width)
                        last_width = width
                    hits = clips[f"{card}_hit_dir_{direction}"]["frames"]
                    self.assertEqual(len(hits), 6)
                    for frame, fr in enumerate(hits):
                        self.assertEqual(len(fr["elements"]), 1)
                        e = fr["elements"][0]
                        directional = card == "gust" or card in TRIO or (card in ("spore_ball", "grow_orb") and frame < 2)
                        angle = theta if directional else 0
                        self.assertAlmostEqual(e[3]/math.hypot(e[3], e[4]), math.cos(angle), places=5)
                        self.assertAlmostEqual(e[4]/math.hypot(e[3], e[4]), math.sin(angle), places=5)
                        if card == "gust":
                            self.assertEqual(build["names"][e[0]], "pressure")
                    if card == "heal_bolt":
                        mid = {build["names"][e[0]] for e in poses[3]["elements"]}
                        self.assertEqual(mid, {"wing_far", "membrane", "wing_near"})
