#!/usr/bin/env python3
"""Keeps the Git LFS files from one CI run to the next, so a run downloads only what is new (#427).

    python3 tools/ci/lfs_cache.py key    # the name of the cache for the commit that is checked out
    python3 tools/ci/lfs_cache.py prune  # after restoring it: keep only whole files this commit uses

GitHub counts every LFS download against a monthly allowance. Git LFS stores a file under
the SHA-256 of its content and downloads only those it doesn't have, but it checks no more
than their size. So prune reads each one: a damaged file is deleted and downloaded again,
and one the commit no longer uses is deleted so the cache does not grow for ever.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
STORE = Path(".git") / "lfs" / "objects"


def used(root: Path) -> dict[str, int]:
    """Every LFS file of the commit that is checked out: {SHA-256: bytes}."""
    command = ["git", "lfs", "ls-files", "--json"]
    listed = subprocess.run(command, cwd=root, check=True, capture_output=True, text=True).stdout
    return {file["oid"]: file["size"] for file in json.loads(listed)["files"] or []}


def key(wanted: dict[str, int]) -> str:
    return "lfs-" + hashlib.sha256("\n".join(sorted(wanted)).encode()).hexdigest()


def prune(root: Path, wanted: dict[str, int]) -> tuple[set[str], int]:
    """Deletes what isn't wanted or isn't whole. Returns (the files kept, how many it deleted)."""
    kept = set()
    deleted = 0
    for file in sorted((root / STORE).rglob("*")):
        if not file.is_file():
            continue
        if file.name in wanted and _digest(file) == file.name:
            kept.add(file.name)
        else:
            file.unlink()
            deleted += 1
    return kept, deleted


def _digest(path: Path) -> str:
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("what", choices=["key", "prune"])
    wanted = used(ROOT)
    if parser.parse_args().what == "key":
        print(key(wanted))
        return 0
    kept, deleted = prune(ROOT, wanted)
    missing = [size for oid, size in wanted.items() if oid not in kept]
    print(f"LFS files from an earlier run: kept {len(kept)}, deleted {deleted}")
    print(f"Still to download: {len(missing)} files, {sum(missing) / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
