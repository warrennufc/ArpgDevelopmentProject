#!/usr/bin/env python3
"""Prints how many MB of new file versions a pull request adds to the git history (#454).

    python3 tools/ci/history_cost.py                       # HEAD against origin/main
    python3 tools/ci/history_cost.py --head <commit> --base <commit>

Every version of a file that a merged branch ever held stays in the history for good, and each
full clone downloads it, also when a later commit of the same branch replaced it. Counted is
each version (blob) the branch's commits hold and the history of no --base holds: a merge of
main adds nothing, nor does a renamed file or one put back to an older version.

The size is what git stores on disk in this clone (objectsize:disk: compressed, and only the
difference where git packed it as one), not the size of the file. A Git LFS file counts as the
small pointer git stores. CI can print about a tenth more than a full clone does: it has fewer
old versions of text files and scenes to store only the difference to.

It needs the whole list of commits, but not the old files: in a clone without them
(--filter=blob:none) it downloads only the versions it has to measure. It only ever warns:
the exit code is 0 even when it can't measure.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MB = 1_000_000
MAX_ADDED = 15 * MB
MAX_REPLACED_SHARE = 0.25
# Below this the share says nothing: a small text file edited in two commits is half replaced.
MIN_REPLACED = 1 * MB
TOP = 5


class CannotMeasure(Exception):
    pass


@dataclass(frozen=True)
class Version:
    """One version of a file that only the pull request adds."""

    path: str
    size: int
    replaced: bool  # no longer in the last commit


def git(root: Path, *command: str, given: list[str] | None = None) -> list[str]:
    done = subprocess.run(
        ["git", *command],
        cwd=root,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        input="".join(f"{line}\n" for line in given or []),
    )
    if done.returncode:
        raise CannotMeasure(f"git {command[0]} failed: {done.stderr.strip()}")
    return done.stdout.split("\n")[:-1]


def measure(root: Path, head: str, bases: list[str]) -> list[Version]:
    if git(root, "rev-parse", "--is-shallow-repository") == ["true"]:
        raise CannotMeasure(
            "this clone is shallow, so older commits are missing. Get them, without the old files: "
            "git fetch --unshallow --filter=blob:none origin"
        )
    head, *bases = [
        git(root, "rev-parse", "--verify", "--end-of-options", f"{name}^{{commit}}")[0] for name in [head, *bases]
    ]
    # Two full lists, not "head --not bases": git then still lists some older versions of main.
    known = _objects(root, bases).keys()
    new = {oid: path for oid, path in _objects(root, [head]).items() if oid not in known}
    missing = [oid for oid, path in new.items() if path is None]
    if missing:
        _download(root, missing)
        new = {oid: path for oid, path in _objects(root, [head]).items() if oid in new}
    kept = {line.split()[2] for line in git(root, "ls-tree", "-r", head)}
    form = "--batch-check=%(objectname) %(objecttype) %(objectsize:disk)"
    found = [line.split() for line in git(root, "cat-file", form, given=list(new))]
    return [Version(new[oid] or "", int(size), oid not in kept) for oid, kind, size in found if kind == "blob"]


def _objects(root: Path, commits: list[str]) -> dict[str, str | None]:
    """Everything these commits hold: {id: path, or None if this clone doesn't have it}."""
    listed: dict[str, str | None] = {}
    for line in git(root, "rev-list", "--objects", "--missing=print", "--stdin", given=commits):
        oid, _, path = line.partition(" ")
        if oid.startswith("?"):
            listed[oid[1:]] = None
        else:
            listed[oid] = path
    return listed


def _download(root: Path, oids: list[str]) -> None:
    """Fetches these files in one go; left to itself, git would fetch them one by one."""
    options = ["--no-tags", "--no-write-fetch-head", "--no-auto-maintenance", "--filter=blob:none", "--stdin"]
    git(root, "-c", "fetch.negotiationAlgorithm=noop", "fetch", *options, "origin", given=oids)


def warnings(added: int, replaced: int) -> list[str]:
    found = []
    if added > MAX_ADDED:
        found.append(f"adds {added / MB:.1f} MB to the history for good (limit {MAX_ADDED / MB:.0f} MB)")
    if replaced >= MIN_REPLACED and replaced > added * MAX_REPLACED_SHARE:
        found.append(
            f"{replaced / MB:.1f} MB of the {added / MB:.1f} MB it adds to the history is already replaced "
            f"({replaced / added:.0%}, limit {MAX_REPLACED_SHARE:.0%})"
        )
    return found


def report(versions: list[Version]) -> list[str]:
    added = sum(version.size for version in versions)
    gone = [version.size for version in versions if version.replaced]
    lines = [
        f"New in the history: {added / MB:.1f} MB, file versions: {len(versions)}",
        f"No longer in the last commit: {sum(gone) / MB:.1f} MB"
        + (f" ({sum(gone) / added:.0%})" if added else "")
        + f", file versions: {len(gone)}",
        "(MB as git stores them on disk in this clone; a Git LFS file counts as its pointer."
        f" The share is not judged while less than {MIN_REPLACED / MB:.0f} MB is replaced.)",
    ]
    files: dict[str, list[Version]] = {}
    for version in versions:
        files.setdefault(version.path, []).append(version)
    sizes = {path: sum(version.size for version in of) for path, of in files.items()}
    for path in sorted(sizes, key=lambda path: (-sizes[path], path))[:TOP]:
        old = sum(version.size for version in files[path] if version.replaced)
        lines.append(
            f"{sizes[path] / MB:7.2f} MB, versions: {len(files[path])}, replaced: {old / MB:.2f} MB, {_shown(path)}"
        )
    advice = "Commit a zone's build once per pull request, at the end: docs/world/levels/README.md"
    for text in warnings(added, sum(gone)):
        lines.append(f"::warning title=History cost::This pull request {text}. {advice}")
    return lines


def _shown(path: str) -> str:
    """A file name as plain text, so that it can't give GitHub's log reader a command."""
    return "".join(c if c.isprintable() else "?" for c in path).replace("##[", "## [")


def main(arguments: list[str] | None = None, root: Path = ROOT) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--head", default="HEAD", help="the pull request's last commit (default: HEAD)")
    parser.add_argument("--base", action="append", help="what it is merged into (default: origin/main); repeatable")
    options = parser.parse_args(arguments)
    try:
        lines = report(measure(root, options.head, options.base or ["origin/main"]))
    except CannotMeasure as error:
        lines = [f"::warning title=History cost::Not measured: {' '.join(str(error).split())}"]
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
