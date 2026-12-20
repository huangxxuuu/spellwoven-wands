"""Exercise smoke installation only against a small temporary workspace."""
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import smoke_server as smoke


class SmokeIsolationTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.server = self.root / "game"
        self.mods = self.server / "mods"
        (self.root / "mod").mkdir()
        (self.root / "mod/modmain.lua").write_text("new")
        self.enterContext(patch.object(smoke, "ROOT", self.root))

    def test_daily_copy_never_selected(self):
        daily = self.mods / "nw_weave_dev"
        daily.mkdir(parents=True)
        (daily / ".nw_workspace").write_text(str(self.root))
        (daily / "modmain.lua").write_text("daily")
        for flags, expected in (([], "default"), (["--pvp"], "pvp"), (["--bag-bonus"], "bag_bonus")):
            suite = smoke.select_suite(smoke.parser.parse_args(flags))
            name = smoke.prepare_test_mod(self.server, suite)
            self.assertEqual(name, f"nw_weave_{expected}_test")
            self.assertEqual((self.mods / name / "modmain.lua").read_text(), "new")
        self.assertEqual((daily / "modmain.lua").read_text(), "daily")

    def test_only_owned_copy_can_be_cleaned(self):
        target = self.mods / "nw_weave_default_test"
        scripts = target / "scripts/nw"
        scripts.mkdir(parents=True)
        retired = [scripts / name for name in ("network.lua", "edit_protocol.lua", "editor_client.lua")]
        for path in retired:
            path.touch()
        (scripts / "other.lua").touch()
        (target / ".nw_workspace").write_text("foreign")
        with self.assertRaisesRegex(SystemExit, "unowned"):
            smoke.prepare_test_mod(self.server, "default")
        self.assertTrue(all(path.exists() for path in retired))
        self.assertFalse((target / "modmain.lua").exists())
        (target / ".nw_workspace").write_text(str(self.root))
        smoke.prepare_test_mod(self.server, "default")
        self.assertFalse(any(path.exists() for path in retired))
        self.assertTrue((scripts / "other.lua").exists())
