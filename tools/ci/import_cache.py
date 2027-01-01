#!/usr/bin/env python3
"""Keeps Godot's imported files from one CI run to the next, without ever trusting an old one.

    python3 tools/ci/import_cache.py stamp   # after an import: note what every output was made from
    python3 tools/ci/import_cache.py prune   # before an import: delete every output that no longer fits

Godot imports a file again when its content changes, but in a fresh checkout it does
not notice new import settings (the file's .import), a new project setting or a file
that is gone. So prune deletes the output of every file that differs in any of those,
and Godot makes it again. Without stamps it deletes everything: a full import.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IMPORTED = Path(".godot") / "imported"
STAMPS = "ci_stamps.json"
SOURCE = re.compile(r'^source_file="res://(.+)"$', re.M)
OUTPUT = re.compile(r'"res://\.godot/imported/([^"/]+)"')


def digest(*files: Path) -> str:
    total = hashlib.sha256()
    for file in files:
        total.update(hashlib.sha256(file.read_bytes()).digest())
    return total.hexdigest()


def ignored(root: Path, file: Path) -> bool:
    """Whether Godot leaves this file alone: a .gdignore lies in a folder above it."""
    above = file.relative_to(root).parents
    return any((root / folder / ".gdignore").is_file() for folder in above)


def outputs(root: Path) -> dict[str, str]:
    """Every file an import should have made, with the stamp of what it is made from."""
    project = digest(root / "project.godot")
    found = {}
    for settings in sorted(root.rglob("*.import")):
        if ".godot" in settings.relative_to(root).parts or ignored(root, settings):
            continue
        text = settings.read_text(encoding="utf-8")
        source = SOURCE.search(text)
        names = set(OUTPUT.findall(text))
        if not source or not names or not (root / source[1]).is_file():
            continue
        stamp = project + digest(root / source[1], settings)
        # Godot's own note about an output: the name without what follows the path's hash.
        names |= {re.sub(r"(-[0-9a-f]{32})\..+$", r"\1.md5", name) for name in names}
        found.update(dict.fromkeys(names, stamp))
    return found


def stamp(root: Path) -> int:
    """Writes the stamps of all outputs that exist, and returns how many do."""
    folder = root / IMPORTED
    made = {name: made_from for name, made_from in outputs(root).items() if (folder / name).is_file()}
    (folder / STAMPS).write_text(json.dumps(made, indent=0, sort_keys=True), encoding="utf-8")
    return len(made)


def prune(root: Path) -> tuple[int, int]:
    """Deletes every output that does not fit its source any more. Returns (kept, deleted)."""
    folder = root / IMPORTED
    if not folder.is_dir():
        return 0, 0
    try:
        stamps = json.loads((folder / STAMPS).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        stamps = {}
    wanted = outputs(root)
    kept = deleted = 0
    for file in sorted(folder.iterdir()):
        if file.name in wanted and stamps.get(file.name) == wanted[file.name]:
            kept += 1
        elif file.is_file():
            file.unlink()
            deleted += 1
    return kept, deleted


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("what", choices=["stamp", "prune"])
    if parser.parse_args().what == "stamp":
        print(f"Stamped {stamp(ROOT)} imported files")
    else:
        print("Imported files from an earlier run: kept %d, deleted %d" % prune(ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
