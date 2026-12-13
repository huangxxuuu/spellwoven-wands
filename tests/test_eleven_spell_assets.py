"""Cross-check the complete eleven-card handoff and native banks."""
import hashlib
import importlib
import json
from pathlib import Path
import sys
import unittest
from zipfile import ZipFile

from lupa.lua51 import LuaRuntime
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from animation_atlas import validate_animation_archive
from build_field_layers import CARDS as FIELDS, NEW_CARDS
from build_painted_flights import ELEVEN, FLIGHTS, SHEETS, SOURCE as PROJECTILES
from native_animation import read_animation


def swapper_profile():
    vm = LuaRuntime(unpack_returned_tuples=True)
    vm.globals().package.path = (ROOT / "mod/scripts/?.lua").as_posix() + ";" + vm.globals().package.path
    return vm.execute("""
        FRAMES=1/30
        return require('nw/constants/native').elemental.profiles.swapper
    """)


class ElevenSpellAssets(unittest.TestCase):
    def test_all_cells_and_sources(self):
        report = json.loads((ELEVEN / "qa/qa_report.json").read_text(encoding="utf8"))
        self.assertEqual(set(report), (set(FIELDS) - set(NEW_CARDS)) | set(FLIGHTS) | {"end_beam", "fireflies"})
        cells = 0
        for card, entry in report.items():
            with self.subTest(card=card):
                source = ELEVEN / entry["recommended"]
                self.assertEqual(source.name, card + "-split-atlas-01-clean.png")
                with Image.open(source) as sheet:
                    self.assertEqual((sheet.size, sheet.mode), ((1536, 1024), "RGBA"))
                    self.assertEqual(len(entry["cells"]), 12)
                    binary = sheet.getchannel("A").point(lambda a: 255 if a >= 24 else 0)
                    for cell in entry["cells"]:
                        region = binary.crop(cell["box"])
                        self.assertEqual(region.getbbox(), tuple(cell["ink"]))
                        # A seam is the first pixel of the next cell. The
                        # preceding cell may end immediately before it.
                        x, y, r, b = region.getbbox()
                        self.assertGreater(x, 0)
                        self.assertGreater(y, 0)
                        if cell["cell"][1] == 4:
                            self.assertLess(r, region.width)
                        if cell["cell"][0] == 3:
                            self.assertLess(b, region.height)
                        cells += 1
                if card == "end_beam":
                    from build_end_beam import SOURCE
                    self.assertEqual(SOURCE, source)
                    continue
                bank = "nw_" + card + ("_layers" if card in FIELDS else "")
                folder = ROOT / "assets_src/art_v1/runtime" / bank
                meta = json.loads((folder / "manifest.json").read_text(encoding="utf8"))
                # Original handoff coverage above stays separate from later redraws.
                rig = importlib.import_module("painted_rigs." + card)
                source = SHEETS.get(card, source)
                self.assertEqual(ROOT / meta["source"], source)
                self.assertEqual(meta["sha256"], hashlib.sha256(source.read_bytes()).hexdigest())
                replacements = getattr(rig, "REPLACEMENTS", {})
                self.assertEqual(len(rig.NAMES), 12)
                for name in rig.NAMES:
                    if name in replacements and replacements[name] is None:
                        self.assertNotIn(name, meta["parts"])
                        continue
                    part = meta["parts"][name]
                    path = source
                    if name in replacements:
                        path = PROJECTILES / replacements[name]
                        self.assertEqual(ROOT / part["source"], path)
                        self.assertEqual(part["sha256"], hashlib.sha256(path.read_bytes()).hexdigest())
                    if name == "shadow" or (card == "glass_disc" and name in {"spin_ring", "cut_a", "cut_b"}):
                        # Source crops may remain on disk. Only the compiled bank is shipped.
                        with ZipFile(ROOT / "mod/anim" / (bank + ".zip")) as archive:
                            self.assertNotIn(name, {c["name"] for c in read_animation(archive.read("anim.bin"))})
                        if not (folder / (name + ".png")).exists():
                            continue
                    with Image.open(path) as sheet, Image.open(folder / (name + ".png")) as tile:
                        self.assertEqual(tile.tobytes(), sheet.convert("RGBA").crop(part["box"]).tobytes(), name)
        self.assertEqual(cells, 132)

    def test_native_animation_banks(self):
        swapper = swapper_profile()
        clips = {}
        def check(bank, name):
            if bank not in clips:
                path = ROOT / "mod/anim" / (bank + ".zip")
                self.assertEqual(validate_animation_archive(path)["build"], bank)
                with ZipFile(path) as z:
                    clips[bank] = {entry["name"] for entry in read_animation(z.read("anim.bin"))}
            self.assertIn(name, clips[bank], bank)

        self.assertEqual(swapper.head_frames, 8)
        self.assertFalse(swapper.trail)
        self.assertTrue(swapper.motion_heading)
        for key in ("legacy_head", "legacy_connector_0", "legacy_connector_1"):
            check("nw_end_beam_head", key)
        for key in (*FLIGHTS, "fireflies", "swapper"):
            bank = "nw_" + key
            for i in range(128):
                check(bank, f"{key}_dir_{i}")
                check(bank, f"{key}_hit_dir_{i}")
                if key in ("bee_swarm", "fireflies"):
                    check(bank, f"{key}_hover_dir_{i}")
            self.assertTrue(clips[bank].isdisjoint({"shadow", "pool", "ground"}))


if __name__ == "__main__":
    unittest.main()
