"""Isolated offline server smoke test. Never reads/writes the user's clusters."""
import argparse
import os
import re
import shutil
import socket
import subprocess
import time
from pathlib import Path
from install_mod import RETIRED_SCRIPTS

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--server", type=Path, default=Path("E:/SteamLibrary/steamapps/common/Don't Starve Together"))
parser.add_argument("--seconds", type=int, default=360,
                    help="maximum time for startup and the suite, in seconds (default: 360)")
parser.add_argument("--pvp",action="store_true",help="use a separate PvP-enabled test world")
parser.add_argument("--bounds",action="store_true",help="isolated boundary suite with a separate test mod installation")
parser.add_argument("--cleanup",action="store_true",help="isolated native sleep and permanent motion cleanup suite")
parser.add_argument("--scenes",action="store_true",help="isolated naming, inspection and test scene supply suite")
parser.add_argument("--bag-bonus",action="store_true",help="native spell punching bag and first-boss bonus suite")
parser.add_argument("--fresh",action="store_true",help="create a new isolated world without overwriting prior test saves")
parser.add_argument("--revision",action="store_true",help="isolated spell revision integration suite")
parser.add_argument("--wands",action="store_true",help="native crafted wand generation, replication and save/load suite")
parser.add_argument("--journal",action="store_true",help="isolated player spell journal integration suite")
parser.add_argument("--crafting",action="store_true",help="isolated native station recipe and class-filter integration suite")
parser.add_argument("--dustbox",action="store_true",help="isolated native dust coffer stacking, transfer and save/load suite")
parser.add_argument("--loot-only",action="store_true",help="isolated loot-only difficulty crafting and reward suite")
parser.add_argument("--balance",action="store_true",help="isolated fresh balanced-world resource and damage suite")
parser.add_argument("--dark-fog",action="store_true",help="isolated native creature control, fog trail and lifetime suite")

PASS_MARKERS = {
    "default": "NW_SMOKE_PASS:",
    "pvp": "NW_SCOPE_PASS:",
    "loot_only": "NW_LOOT_ONLY_PASS:",
    "balance": "NW_BALANCE_PASS:",
    "dark_fog": "NW_DARK_FOG_PASS:",
    "dustbox": "NW_DUSTBOX_PASS:",
    "crafting": "NW_CRAFTING_FILTER_PASS:",
    "journal": "NW_JOURNAL_PASS:",
    "wands": "NW_WAND_GENERATION_PASS:",
    "revision": "NW_REVISION_PASS:",
    "bag_bonus": "NW_BAG_BONUS_PASS:",
    "scenes": "NW_SCENES_PASS:",
    "cleanup": "NW_CLEANUP_PASS:",
    "bounds": "NW_BOUNDS_PASS:",
}


def select_suite(args):
    selected = [name for name in PASS_MARKERS if name != "default" and getattr(args, name)]
    if len(selected) > 1:
        parser.error("Select only one smoke suite; --balance and the other suite flags use separate worlds")
    return selected[0] if selected else "default"


def prepare_test_mod(server, suite):
    if suite not in PASS_MARKERS:
        raise ValueError(f"Unknown smoke suite: {suite}")
    target = server.resolve() / "mods" / f"nw_weave_{suite}_test"
    marker = target / ".nw_workspace"
    if target.resolve() != target or marker.is_symlink():
        raise SystemExit(f"Refusing redirected test directory or marker: {target}")
    if target.exists():
        if not marker.is_file() or marker.read_text() != str(ROOT):
            raise SystemExit(f"Refusing to overwrite unowned directory: {target}")
        # copytree follows existing links, which could lead into the daily install.
        for root, dirs, files in os.walk(target):
            for name in dirs + files:
                path = Path(root) / name
                if path.is_symlink() or (hasattr(path, "is_junction") and path.is_junction()):
                    raise SystemExit(f"Refusing redirected test file: {path}")
                if path.is_file() and path.stat().st_nlink > 1:
                    raise SystemExit(f"Refusing hard-linked test file: {path}")
    source = ROOT / "mod"
    shutil.copytree(source, target, dirs_exist_ok=True)
    marker.write_text(str(ROOT))
    for relative in RETIRED_SCRIPTS:
        if not (source / relative).exists():
            (target / relative).unlink(missing_ok=True)
    return target.name


# LAN servers reject ports outside this engine-defined range and silently
# fall back to 10999, which may belong to the user's running world.
def available_lan_port():
    for candidate in range(11018,10997,-1):
        with socket.socket(socket.AF_INET,socket.SOCK_DGRAM) as probe:
            if hasattr(socket,"SO_EXCLUSIVEADDRUSE"):
                probe.setsockopt(socket.SOL_SOCKET,socket.SO_EXCLUSIVEADDRUSE,1)
            try:
                probe.bind(("0.0.0.0",candidate))
            except OSError:
                continue
            return candidate
    raise SystemExit("No free DST LAN test port (10998-11018); existing servers left untouched")


def main(argv=None):
    args = parser.parse_args(argv)
    suite = select_suite(args)
    suffix = "" if suite == "default" else "_" + suite
    lan_port = available_lan_port()
    print("Isolated LAN test port:", lan_port, flush=True)
    test_mod = prepare_test_mod(args.server, suite)
    storage = ROOT / "test_worlds"
    version = (args.server / "version.txt").read_text().strip()
    mod_version=re.search(r'^version = "([^"]+)"',(ROOT/"mod/modinfo.lua").read_text("utf8"),re.M).group(1)
    conf_dir = "nw_smoke_" + version + "_" + mod_version + suffix
    if args.fresh or args.balance or args.loot_only:
        conf_dir += "_run_" + str(time.time_ns())
    cluster = storage / conf_dir / "Cluster_1"
    master = cluster / "Master"
    master.mkdir(parents=True, exist_ok=True)
    (cluster / "cluster.ini").write_text(f"[GAMEPLAY]\ngame_mode = survival\nmax_players = 2\npvp = {str(args.pvp).lower()}\npause_when_empty = false\n\n[NETWORK]\ncluster_name = NW Isolated Offline Smoke\nlan_only_cluster = true\noffline_cluster = true\n\n[SHARD]\nshard_enabled = false\n", encoding="utf-8")
    (master / "server.ini").write_text(f"[NETWORK]\nserver_port = {lan_port}\n\n[STEAM]\nmaster_server_port = 27997\nauthentication_port = 8797\n", encoding="utf-8")
    smoke_mode = "true" if suite in ("default", "pvp") else f'"{suite}"'
    smoke_options = ', world_difficulty = "balanced_loot"' if args.loot_only else ', world_difficulty = "balanced"' if args.balance else ', permanent_motion_cleanup = true, boundary_cleanup = false' if args.cleanup else ', boundary_cleanup = true' if args.bounds else ''
    (master / "modoverrides.lua").write_text('return { ["' + test_mod + '"] = { enabled = true, configuration_options = { development_smoke = ' + smoke_mode + smoke_options + ' } } }\n', encoding="utf-8")
    report = ROOT / "test_reports" / f"server_smoke{suffix}.log"
    report.parent.mkdir(exist_ok=True)
    # The cooperative run covers the full suite; the second world verifies PvP specifically.
    pass_marker = PASS_MARKERS[suite]
    command = [str(args.server / "bin64/dontstarve_dedicated_server_nullrenderer_x64.exe"),
               "-persistent_storage_root", str(storage), "-conf_dir", conf_dir, "-cluster", "Cluster_1",
               "-shard", "Master", "-offline", "-console"]
    with report.open("wb") as stream:
        process = subprocess.Popen(command, cwd=args.server / "bin64", stdout=stream, stderr=subprocess.STDOUT,
                                   stdin=subprocess.PIPE, creationflags=subprocess.CREATE_NO_WINDOW)
        try:
            deadline = time.monotonic() + args.seconds
            while process.poll() is None and time.monotonic() < deadline:
                time.sleep(.5)
                progress=report.read_text(encoding="utf-8", errors="replace")
                if any(marker in progress for marker in (pass_marker,"LUA ERROR","Server failed to start!")):
                    break
            if process.poll() is None:
                try:
                    process.stdin.write(b"c_shutdown(false)\n")
                    process.stdin.flush()
                    process.wait(timeout=5)
                except (subprocess.TimeoutExpired, BrokenPipeError, OSError):
                    process.terminate()
                    process.wait(timeout=5)
        finally:
            if process.poll() is None:
                process.kill()
                process.wait()
    text = report.read_text(encoding="utf-8", errors="replace")
    passed = pass_marker in text and "LUA ERROR" not in text
    if args.pvp: passed = passed and any("NW_SCOPE_PASS:" in line and "true" in line for line in text.splitlines())
    print("PASS" if passed else "NOT PASSED", report)
    print(text[-6500:])
    raise SystemExit(0 if passed else 1)


if __name__ == "__main__":
    main()
