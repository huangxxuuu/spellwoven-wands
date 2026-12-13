"""Build the 128-direction head-forward diving bee bank from native DST bee art.

Reuses the game's existing ``bee_build`` textures at runtime without emitting
any raster atlas. Each clip rotates the native 3-frame side wingbeat cycle from
``bee.zip`` (``walk_loop``, facing 5) into a head-forward, tail-backward attack
dive pose with upright left-facing mirroring.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from hold_cast_rig import apply, compose, encode, name_hash, read_native, transform_point
from native_animation import GAME, NativeAnimation, read_animation

ROOT = Path(__file__).resolve().parents[1]
BANK = "nw_bee_dive"
DIRECTIONS = 128
FRAMES = 3
# Pivot near the bee's thorax/abdomen centerline in native walk_loop side coords.
PIVOT = (-11.25, -152.0)
# Native walk_loop side hangs upright (~48.4 deg from stinger to head); rotating
# clockwise aligns head to +X (forward) and stinger to -X (rear).
TILT_DEGREES = 48.4


def _rotation(radians):
    c, s = math.cos(radians), math.sin(radians)
    return (c, s, -s, c, 0.0, 0.0)


def _frame_bounds(elements, bee):
    xs, ys = [], []
    for elem in elements:
        key, frame_idx = elem[0], elem[1]
        if key not in bee.build["frames"]:
            continue
        im, (sx, sy) = bee.symbol(key, frame_idx)
        for u in (sx, sx + im.width):
            for v in (sy, sy + im.height):
                wx, wy = transform_point(elem[3:9], (u, v))
                xs.append(wx)
                ys.append(wy)
    if not xs:
        return (0.0, 0.0, 200.0, 200.0)
    left, right = min(xs), max(xs)
    top, bottom = min(ys), max(ys)
    return ((left + right) / 2.0, (top + bottom) / 2.0,
            math.ceil(right - left) + 4.0, math.ceil(bottom - top) + 4.0)


def build_clips(game=GAME):
    native_clips, names, _ = read_native(game, "bee")
    bee = NativeAnimation("bee", game=game, build_name="bee_build", unpremultiply=True)
    walk_side = next(c for c in native_clips if c["name"] == "walk_loop" and c["facing"] == 0x05)
    source_frames = walk_side["frames"][:FRAMES]

    to_origin = (1.0, 0.0, 0.0, 1.0, -PIVOT[0], -PIVOT[1])
    to_dive = compose(_rotation(math.radians(TILT_DEGREES)), to_origin)

    root_hash = name_hash(BANK)
    out_names = dict(names)
    out_names[root_hash] = BANK

    clips = []
    for idx in range(DIRECTIONS):
        angle = math.tau * idx / DIRECTIONS
        flip = -1.0 if math.cos(angle) < -1e-9 else 1.0
        mirror = (1.0, 0.0, 0.0, flip, 0.0, 0.0)
        xform = compose(_rotation(angle), compose(mirror, to_dive))

        frames = []
        for src in source_frames:
            elements = [apply(e, xform) for e in src["elements"]]
            elements.sort(key=lambda e: e[9])
            bounds = _frame_bounds(elements, bee)
            frames.append({"bounds": bounds, "events": [], "elements": elements})
        clips.append({
            "name": f"bee_swarm_dir_{idx}",
            "root": root_hash,
            "facing": 0xFF,
            "fps": 30.0,
            "frames": frames,
        })
    return clips, out_names


def build(game=GAME, destination=None):
    clips, names = build_clips(game)
    data = encode(clips, names)
    assert len(read_animation(data)) == DIRECTIONS
    destination = destination or ROOT / f"mod/anim/{BANK}.zip"
    destination.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(destination, "w", ZIP_DEFLATED) as archive:
        info = ZipInfo("anim.bin", date_time=(1980, 1, 1, 0, 0, 0))
        info.compress_type = ZIP_DEFLATED
        archive.writestr(info, data)
    print(f"Built {destination}: {len(clips)} clips x {FRAMES} frames (native bee_build symbols)")
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=GAME)
    parser.add_argument("-o", "--output", type=Path, default=None)
    args = parser.parse_args()
    build(args.game, args.output)
