"""Tests for tools/ci/lfs_cache.py. Run: python3 -m unittest tools/ci/test_lfs_cache.py"""

from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import lfs_cache as cache  # noqa: E402


class LfsCacheTest(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)

    def store(self, content: bytes) -> Path:
        """A file as Git LFS keeps it, under the SHA-256 of its content."""
        oid = hashlib.sha256(content).hexdigest()
        file = self.root / cache.STORE / oid[:2] / oid[2:4] / oid
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(content)
        return file

    def test_keeps_only_whole_files_the_commit_uses(self) -> None:
        whole, old, cut, changed = (self.store(c) for c in (b"model", b"old model", b"sound", b"cloth"))
        wanted = {file.name: file.stat().st_size for file in (whole, cut, changed)}
        cut.write_bytes(b"sou")
        changed.write_bytes(b"clash")  # as long as before, so Git LFS itself would keep it
        self.assertEqual(cache.prune(self.root, wanted), ({whole.name}, 3))
        self.assertEqual([f for f in (self.root / cache.STORE).rglob("*") if f.is_file()], [whole])

    def test_no_earlier_run_is_fine(self) -> None:
        self.assertEqual(cache.prune(self.root, {"a": 1}), (set(), 0))

    def test_the_key_changes_with_the_files_and_not_with_their_order(self) -> None:
        self.assertEqual(cache.key({"a": 1, "b": 2}), cache.key({"b": 2, "a": 1}))
        self.assertNotEqual(cache.key({"a": 1, "b": 2}), cache.key({"a": 1}))

    def test_reads_what_the_commit_uses_without_having_the_files(self) -> None:
        def git(*command: str) -> None:
            who = ["-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "core.hooksPath=/dev/null"]
            subprocess.run(["git", *who, *command], cwd=self.root, check=True, capture_output=True)

        git("init")
        self.assertEqual(self.committed(git, None), {})
        oid = hashlib.sha256(b"model").hexdigest()
        self.assertEqual(self.committed(git, oid), {oid: 5})

    def committed(self, git, oid: str | None) -> dict[str, int]:
        """What is used after committing a plain file, or a pointer to an LFS file."""
        text = "plain\n"
        if oid:
            (self.root / ".gitattributes").write_text("*.glb filter=lfs diff=lfs merge=lfs -text\n")
            text = f"version https://git-lfs.github.com/spec/v1\noid sha256:{oid}\nsize 5\n"
        (self.root / "a.glb").write_text(text)
        git("add", ".")
        git("commit", "-m", "x")
        return cache.used(self.root)


if __name__ == "__main__":
    unittest.main()
