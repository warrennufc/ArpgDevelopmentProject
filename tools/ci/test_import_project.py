"""Tests for tools/ci/import_project.sh. Run: python3 -m unittest tools/ci/test_import_project.py"""

from __future__ import annotations

import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class ImportProjectTest(unittest.TestCase):
    def run_with(self, says: str, code: int = 0) -> tuple[int, list[str]]:
        """Runs the script with a stand-in for Godot. Returns its exit code and its errors."""
        with tempfile.TemporaryDirectory() as folder:
            godot = Path(folder) / "godot"
            godot.write_text(f"#!/bin/sh\necho \"args: $*\"\necho '{says}'\nexit {code}\n")
            godot.chmod(0o755)
            env = {**os.environ, "GODOT": str(godot), "LOG_DIR": folder}
            done = subprocess.run(
                [ROOT / "tools/ci/import_project.sh"], env=env, capture_output=True, text=True
            )
            self.assertIn("args: --headless --import", (Path(folder) / "import.log").read_text())
        return done.returncode, re.findall(r"^::error::.*", done.stdout, re.MULTILINE)

    def test_a_clean_import_passes(self) -> None:
        self.assertEqual(self.run_with("[ DONE ] import"), (0, []))

    def test_an_import_that_crashes_fails(self) -> None:
        code, errors = self.run_with("[ 50% ] import", 134)
        self.assertEqual(code, 1)
        self.assertIn("exit code 134", errors[0])

    def test_an_error_fails_although_godot_carries_on(self) -> None:
        for says in (
            "SCRIPT ERROR: Parse Error: Expected expression",
            "ERROR: Failed to load script",
            "ERROR: Failed loading resource: res://a.glb",
        ):
            self.assertEqual(self.run_with(says)[0], 1, says)


class WorkflowOrderTest(unittest.TestCase):
    """The import has to be saved before the tests: a run stopped at its limit does no more steps."""

    def test_ci_saves_the_import_before_the_tests(self) -> None:
        text = (ROOT / ".github/workflows/ci.yml").read_text()
        steps = ["import_project.sh", "cache.py stamp", "actions/cache/save", "SKIP_IMPORT=1"]
        places = [text.index(step) for step in steps]
        self.assertEqual(places, sorted(places), steps)


if __name__ == "__main__":
    unittest.main()
