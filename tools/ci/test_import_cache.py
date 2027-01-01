"""Tests for tools/ci/import_cache.py. Run: python3 -m unittest tools/ci/test_import_cache.py"""

from __future__ import annotations

import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import import_cache as cache  # noqa: E402

HASH = "0123456789abcdef" * 2


class ImportCacheTest(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.made = self.root / cache.IMPORTED
        self.made.mkdir(parents=True)
        (self.root / "project.godot").write_text("config_version=5\n")
        self.add("a.wav", ["sample"])
        # One texture has two outputs and one note.
        self.add("sub/b.png", ["bptc.ctex", "s3tc.ctex"])
        self.everything = {"a.wav": ["md5", "sample"], "b.png": ["bptc.ctex", "md5", "s3tc.ctex"]}

    def add(self, path: str, endings: list[str]) -> None:
        source = self.root / path
        source.parent.mkdir(exist_ok=True)
        source.write_text("content of " + path)
        names = [f"{source.name}-{HASH}.{ending}" for ending in endings]
        listed = ", ".join(f'"res://.godot/imported/{name}"' for name in names)
        settings = f'[deps]\n\nsource_file="res://{path}"\ndest_files=[{listed}]\n\n[params]\n\nmode=0\n'
        (self.root / (path + ".import")).write_text(settings)
        for name in [*names, f"{source.name}-{HASH}.md5"]:
            (self.made / name).write_text("made")

    def left(self) -> dict[str, list[str]]:
        found: dict[str, list[str]] = {}
        for file in sorted(self.made.glob("*-*")):
            source, ending = file.name.split(f"-{HASH}.")
            found.setdefault(source, []).append(ending)
        return found

    def test_nothing_changed_keeps_everything(self) -> None:
        self.assertEqual(cache.stamp(self.root), 5)
        cache.prune(self.root)
        self.assertEqual(self.left(), self.everything)

    def test_a_change_deletes_that_files_outputs_only(self) -> None:
        for changed in ("sub/b.png", "sub/b.png.import"):
            with self.subTest(changed):
                self.setUp()
                cache.stamp(self.root)
                file = self.root / changed
                file.write_text(file.read_text() + "changed\n")
                cache.prune(self.root)
                self.assertEqual(self.left(), {"a.wav": self.everything["a.wav"]})

    def test_a_file_that_is_gone_leaves_nothing(self) -> None:
        for gone in ("a.wav", "a.wav.import"):
            with self.subTest(gone):
                self.setUp()
                cache.stamp(self.root)
                (self.root / gone).unlink()
                cache.prune(self.root)
                self.assertEqual(self.left(), {"b.png": self.everything["b.png"]})

    def test_a_folder_godot_ignores_leaves_nothing(self) -> None:
        cache.stamp(self.root)
        (self.root / "sub/.gdignore").touch()
        cache.prune(self.root)
        self.assertEqual(self.left(), {"a.wav": self.everything["a.wav"]})

    def test_a_project_setting_deletes_everything(self) -> None:
        cache.stamp(self.root)
        (self.root / "project.godot").write_text("config_version=5\n[rendering]\n")
        cache.prune(self.root)
        self.assertEqual(self.left(), {})

    def test_outputs_without_a_good_stamp_are_deleted(self) -> None:
        cache.prune(self.root)
        self.assertEqual(self.left(), {}, "no stamps")
        self.setUp()
        (self.made / cache.STAMPS).write_text("{ half a fi")
        cache.prune(self.root)
        self.assertEqual(self.left(), {}, "broken stamps")
        self.setUp()
        cache.stamp(self.root)
        self.add("late.wav", ["sample"])
        cache.prune(self.root)
        self.assertEqual(self.left(), self.everything, "made after the stamps")

    def test_no_earlier_run_is_fine(self) -> None:
        for file in self.made.iterdir():
            file.unlink()
        self.made.rmdir()
        self.assertEqual(cache.prune(self.root), (0, 0))


class DocsTest(unittest.TestCase):
    """Godot imported every picture of the documentation until #397, and each zone brought more."""

    def test_godot_ignores_the_whole_docs_folder(self) -> None:
        for path in ("docs/new_folder/picture.png", "docs/world/levels/act2/barrowdeep/picture.jpg"):
            self.assertTrue(cache.ignored(cache.ROOT, cache.ROOT / path), path)
        self.assertFalse(cache.ignored(cache.ROOT, cache.ROOT / "assets/picture.png"))


if __name__ == "__main__":
    unittest.main()
