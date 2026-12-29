#!/usr/bin/env python3
"""How far does one small edit of a layout reach? (World & Levels tool, not shipped.)

Builds a zone twice into a scratch folder: as it is, and with one thing moved by 1 m.
It then counts the pieces (.res files) that differ. A small edit should rebuild what
stands near it and nothing else, or every review, measurement and clone pays for it
(issue #346). The limit is 10% of the pieces.

    GODOT=/path/to/godot python3 tools/world/levels/rebuild_reach.py \\
        data/world/levels/act4/solasi_quarter.json

By default it moves the first light whose "why" starts with "house fire". Give
--light "<start of its why>" to pick another light. Needs a real renderer, like
build_zone.gd itself (xvfb-run and VK_ICD_FILENAMES on a machine with no screen).
"""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys

SCRATCH = "build/rebuild_reach"
LIMIT = 0.10


def moved(layout: dict, why: str, by: float) -> dict:
    """A copy of the layout with the first light whose reason starts with `why` moved."""
    edited = json.loads(json.dumps(layout))
    for light in edited.get("lights", []):
        if str(light.get("why", "")).startswith(why):
            light["pos"][0] += by
            return edited
    raise SystemExit(f"no light whose 'why' starts with {why!r}")


def differing(before: dict, after: dict) -> list:
    """Names of the pieces that were added, removed or changed."""
    names = set(before) | set(after)
    return sorted(n for n in names if before.get(n) != after.get(n))


def verdict(pieces: int, changed: int, limit: float = LIMIT) -> bool:
    return pieces > 0 and changed <= pieces * limit


def _hashes(folder: str) -> dict:
    found = {}
    for name in sorted(os.listdir(folder)):
        with open(os.path.join(folder, name), "rb") as f:
            found[name] = hashlib.sha256(f.read()).hexdigest()
    return found


def _build(godot: str, layout: dict) -> dict:
    shutil.rmtree(SCRATCH, ignore_errors=True)
    os.makedirs(SCRATCH)
    with open(os.path.join(SCRATCH, "layout.json"), "w", encoding="utf-8") as f:
        json.dump(layout, f)
    cmd = [godot, "--rendering-driver", "vulkan", "--script"]
    cmd += ["res://tools/world/levels/build_zone.gd", "--"]
    cmd += [f"res://{SCRATCH}/layout.json", f"res://{SCRATCH}/zone.tscn"]
    if not os.environ.get("DISPLAY"):
        cmd = ["xvfb-run", "-a"] + cmd
    run = subprocess.run(cmd, capture_output=True, text=True, timeout=1800, check=False)
    log = run.stdout + run.stderr
    if run.returncode != 0 or "SCRIPT ERROR" in log:
        sys.stderr.write(log[-4000:])
        raise SystemExit("the build failed")
    return _hashes(os.path.join(SCRATCH, "zone"))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", maxsplit=1)[0])
    ap.add_argument("layout")
    ap.add_argument("--light", default="house fire")
    ap.add_argument("--by", type=float, default=1.0)
    args = ap.parse_args()
    godot = os.environ.get("GODOT", "godot")
    with open(args.layout, encoding="utf-8") as f:
        layout = json.load(f)
    before = _build(godot, layout)
    after = _build(godot, moved(layout, args.light, args.by))
    changed = differing(before, after)
    size = sum(os.path.getsize(os.path.join(SCRATCH, "zone", n)) for n in changed if n in after)
    shutil.rmtree(SCRATCH, ignore_errors=True)
    ok = verdict(len(after), len(changed))
    print(f"{args.layout}: light '{args.light}' moved {args.by} m")
    print(f"pieces {len(after)}, rebuilt {len(changed)} ({size / 1e6:.1f} MB), limit {LIMIT:.0%}")
    print(", ".join(changed))
    print("PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
