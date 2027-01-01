"""Tests for tools/ci/history_cost.py. Run: python3 -m unittest tools/ci/test_history_cost.py"""

from __future__ import annotations

import contextlib
import io
import os
import random
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import history_cost as cost  # noqa: E402

SIZE = 5000


class HistoryCostTest(unittest.TestCase):
    """A repository with a branch "main" that holds old.res, and a branch "work" made from it."""

    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / "repo"
        self.root.mkdir()
        self.dice = random.Random(454)
        self.git("init", "-b", "main")
        self.first = self.commit("old.res")
        self.git("checkout", "-b", "work")

    def git(self, *command: str, at: Path | None = None) -> None:
        who = ["-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "core.hooksPath=/dev/null"]
        subprocess.run(["git", *who, *command], cwd=at or self.root, check=True, capture_output=True)

    def commit(self, *names: str, content: bytes | None = None) -> bytes:
        """Commits a new version of these files. Random bytes, so git can't make them smaller."""
        content = content or self.dice.randbytes(SIZE)
        for name in names:
            (self.root / name).write_bytes(content)
        self.git("add", ".")
        self.git("commit", "-m", "x")
        return content

    def measured(self, root: Path | None = None, head: str = "work", base: str = "main") -> list[tuple[str, bool]]:
        """(file, is it replaced) for each new version, after checking the sizes."""
        versions = cost.measure(root or self.root, head, [base])
        for version in versions:
            self.assertTrue(SIZE <= version.size < SIZE + 100, version)
        return sorted((version.path, version.replaced) for version in versions)

    def printed(self, *arguments: str, root: Path | None = None) -> str:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertEqual(cost.main(list(arguments), root or self.root), 0)
        return out.getvalue()

    def test_counts_every_version_and_which_are_replaced(self) -> None:
        self.assertEqual(self.measured(), [])
        self.commit("old.res")
        self.commit("old.res")
        self.commit("gone.res")
        self.git("rm", "gone.res")
        self.commit("new.res")
        self.assertEqual(
            self.measured(), [("gone.res", True), ("new.res", False), ("old.res", False), ("old.res", True)]
        )

    def test_a_merge_of_main_adds_nothing(self) -> None:
        self.commit("mine.res")
        self.git("checkout", "main")
        self.commit("theirs.res")
        self.git("checkout", "work")
        self.git("merge", "main", "-m", "x")
        self.git("checkout", "main")
        self.commit("theirs.res")  # main has moved on since
        self.assertEqual(self.measured(), [("mine.res", False)])

    def test_what_a_merge_itself_changes_counts(self) -> None:
        self.git("checkout", "main")
        self.commit("theirs.res")
        self.git("checkout", "work")
        self.git("merge", "--no-ff", "--no-commit", "main")
        self.commit("old.res")
        self.assertEqual(self.measured(), [("old.res", False)])

    def test_a_rename_or_an_older_version_of_main_adds_nothing(self) -> None:
        self.git("checkout", "main")
        self.commit("old.res")
        self.git("checkout", "work")
        self.git("merge", "main")
        self.commit("old.res", content=self.first)
        self.git("mv", "old.res", "renamed.res")
        self.git("commit", "-m", "x")
        self.assertEqual(self.measured(), [])

    def test_the_history_of_every_base_is_left_out(self) -> None:
        self.commit("parent.res")
        self.git("checkout", "-b", "stacked")
        self.commit("mine.res")
        self.git("checkout", "main")
        self.commit("theirs.res")
        self.git("checkout", "stacked")
        self.git("merge", "main", "-m", "x")
        versions = cost.measure(self.root, "stacked", ["work", "main"])
        self.assertEqual([version.path for version in versions], ["mine.res"])

    def test_size_is_what_git_stores(self) -> None:
        self.commit("zeros.res", content=bytes(1_000_000))
        self.assertLess(cost.measure(self.root, "work", ["main"])[0].size, 10_000)

    def test_shallow_clone_says_what_to_do_then_measures_without_the_old_files(self) -> None:
        self.commit("new.res")
        self.commit("new.res")
        for setting in ("uploadpack.allowFilter", "uploadpack.allowAnySHA1InWant"):
            self.git("config", setting, "true")
        clone = self.root.parent / "clone"
        self.git("clone", "--depth=1", "--no-single-branch", self.root.as_uri(), str(clone))
        said = self.printed(root=clone)
        self.assertIn("::warning title=History cost::Not measured: this clone is shallow", said)
        self.assertIn("git fetch --unshallow --filter=blob:none origin", said)
        self.git("fetch", "--unshallow", "--filter=blob:none", "origin", at=clone)
        self.assertEqual(self.measured(clone, "HEAD", "origin/main"), [("new.res", False), ("new.res", True)])

    def test_what_it_cannot_measure_never_fails_the_run(self) -> None:
        said = self.printed("--base=no-such-branch")
        self.assertIn("::warning title=History cost::Not measured: git rev-parse failed", said)
        self.assertEqual(said.count("\n"), 1)

    def test_limits(self) -> None:
        mb = cost.MB
        for added, replaced, expected in (
            (15 * mb, 0, []),
            (15 * mb + 1, 0, ["adds 15.0 MB"]),
            (8 * mb, 2 * mb, []),
            (8 * mb, 2 * mb + 1, ["already replaced"]),
            (mb, mb - 1, []),
            (mb, mb, ["already replaced"]),
            (20 * mb, 10 * mb, ["adds 20.0 MB", "already replaced"]),
            (0, 0, []),
        ):
            with self.subTest(added=added, replaced=replaced):
                found = cost.warnings(added, replaced)
                self.assertEqual(len(found), len(expected), found)
                for text, part in zip(found, expected, strict=True):
                    self.assertIn(part, text)

    def test_prints_the_sums_the_largest_files_and_the_warning(self) -> None:
        versions = [cost.Version(f"{n}.res", n * cost.MB, False) for n in range(1, 7)]
        lines = cost.report([*versions, cost.Version("6.res", 9 * cost.MB, True)])
        self.assertIn("30.0 MB, file versions: 7", lines[0])
        self.assertIn("9.0 MB (30%), file versions: 1", lines[1])
        files = [line.split(", ")[-1] for line in lines if ", versions: " in line]
        self.assertEqual(files, ["6.res", "5.res", "4.res", "3.res", "2.res"])
        self.assertIn("15.00 MB, versions: 2, replaced: 9.00 MB, 6.res", lines[3])
        self.assertEqual(len([line for line in lines if line.startswith("::warning ")]), 2)

    def test_a_file_name_cannot_give_the_log_a_command(self) -> None:
        text = "\n".join(cost.report([cost.Version("a\r::error::b##[error]c", 1, False)]))
        self.assertNotIn("\r", text)
        self.assertNotIn("##[", text)


if __name__ == "__main__":
    unittest.main()
