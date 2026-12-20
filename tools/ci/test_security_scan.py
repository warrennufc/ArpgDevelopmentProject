"""Tests for tools/ci/security_scan.py. Run: python3 -m unittest tools/ci/test_security_scan.py

Risky samples are built from pieces ("ev" + "al") so this file does not trip
the scanner itself.
"""

from __future__ import annotations

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import security_scan as scan  # noqa: E402

# (rule id, file path, a line that must be flagged, a similar line that must not)
CASES: tuple[tuple[str, str, str, str], ...] = (
    (
        "secret-private-key",
        "notes.md",
        "-----BEGIN " + "RSA PRIVATE KEY-----",
        "-----BEGIN PUBLIC KEY-----",
    ),
    ("secret-token", "a.json", '"t": "' + "AKIA" + "ABCDEFGHIJKLMNOP" + '"', '"t": "AKIA-short"'),
    ("secret-token", "a.yml", "token: gh" + "p_" + "a" * 36, "token: ${{ secrets.GITHUB_TOKEN }}"),
    (
        "secret-godot-export",
        "export_presets.txt",
        'codesign/' + 'password="hun' + 'ter22"',
        'codesign/password=""',
    ),
    ("secret-assignment", "x.py", "api_key = " + '"abcd1234efgh"', "api_key = os.environ['KEY']"),
    ("gd-process", "a.gd", 'OS.exe' + 'cute("cmd", [])', "var executed := true"),
    ("gd-shell-open", "a.gd", 'OS.shell_' + 'open(url)', "# shell_open is fine in a comment"),
    ("gd-eval", "a.gd", "var e := Expr" + "ession.new()", "var expression_count := 0"),
    ("gd-eval", "a.gd", "s.source_" + "code = text", "var source_code_lines := 3"),
    ("gd-object-decode", "a.gd", "f.get_" + "var(true)", "f.get_var()"),
    ("gd-object-decode", "a.gd", "bytes_to_var_with_" + "objects(b)", "bytes_to_var(b)"),
    ("gd-str-to-var", "a.gd", "var d = str_to_" + "var(t)", "var d = JSON.parse_string(t)"),
    (
        "gd-user-resource",
        "a.gd",
        'var s = lo' + 'ad("user://save.tres")',
        'var s = load("res://data/a.tres")',
    ),
    (
        "gd-user-resource",
        "a.gd",
        'ResourceSaver.save(r, "us' + 'er://s.res")',
        'ResourceSaver.save(r, "res://tmp.res")',
    ),
    ("gd-dynamic-load", "a.gd", "var r = lo" + "ad(path)", "var r = load(MAIN_SCENE)"),
    (
        "gd-mod-loading",
        "a.gd",
        "ProjectSettings.load_resource_" + "pack(p)",
        "ProjectSettings.get_setting(p)",
    ),
    ("gd-network", "a.gd", "var h := HTTP" + "Request.new()", "var request_count := 0"),
    (
        "gd-absolute-path",
        "a.gd",
        'FileAccess.open("C:' + '/Users/x.txt", FileAccess.READ)',
        'FileAccess.open("user://x.json", FileAccess.READ)',
    ),
    ("gd-delete", "a.gd", "DirAccess.remove_" + "absolute(p)", "DirAccess.make_dir_absolute(p)"),
    ("py-eval", "t.py", "x = ev" + "al(s)", "x = retrieval(s)"),
    ("py-unsafe-deserialise", "t.py", "d = pickle.lo" + "ad(f)", "d = json.load(f)"),
    ("py-unsafe-deserialise", "t.py", "d = yaml.lo" + "ad(f)", "d = yaml.safe_load(f)"),
    ("py-shell", "t.py", "subprocess.run(c, shell" + "=True)", "subprocess.run([c, arg])"),
    ("py-shell", "t.py", "os.sys" + "tem(c)", "os.path.join(c)"),
    ("py-no-verify", "t.py", "get(u, verify" + "=False)", "get(u, verify=True)"),
    ("py-extractall", "t.py", "tar.extract" + "all(d)", "tar.extractall(d, filter='data')"),
    ("js-eval", "r.cjs", "const f = new Func" + "tion(src)", "const f = new Map()"),
    ("js-shell", "r.js", "exec" + "Sync(`blender ${f}`)", "execFileSync('blender', [f])"),
    (
        "sh-pipe-to-shell",
        "i.sh",
        "curl -fsSL https://x.test/i.sh | ba" + "sh",
        "curl -fsSL -o /tmp/i.zip https://x.test/i.zip",
    ),
    ("sh-world-writable", "i.sh", "chmod 7" + "77 out", "chmod +x out"),
    (
        "ci-pull-request-target",
        ".github/workflows/ci.yml",
        "  pull_request_" + "target:",
        "  pull_request:",
    ),
    (
        "ci-script-injection",
        ".github/workflows/ci.yml",
        'run: echo "${{ github.event.pull_request.' + 'title }}"',
        'run: echo "$TITLE"',
    ),
    ("ci-write-all", ".github/workflows/ci.yml", "permissions: write" + "-all", "permissions: read-all"),
    (
        "ci-unpinned-action",
        ".github/workflows/ci.yml",
        "uses: actions/checkout@ma" + "in",
        "uses: actions/checkout@v6",
    ),
)


def _ids(findings: list[scan.Finding]) -> list[str]:
    return [f.rule_id for f in findings]


class ContentRuleTests(unittest.TestCase):
    def test_each_case_flags_bad_line_and_passes_good_line(self) -> None:
        for rule_id, path, bad, good in CASES:
            with self.subTest(rule=rule_id, line=bad):
                self.assertIn(rule_id, _ids(scan.scan_text(path, bad)))
            with self.subTest(rule=rule_id, line=good):
                self.assertNotIn(rule_id, _ids(scan.scan_text(path, good)))

    def test_every_rule_has_a_case(self) -> None:
        covered = {case[0] for case in CASES}
        for rule in scan.CONTENT_RULES:
            self.assertIn(rule.rule_id, covered, f"add a test case for {rule.rule_id}")

    def test_rules_only_apply_to_their_file_types(self) -> None:
        line = "x = ev" + "al(s)"
        self.assertEqual(_ids(scan.scan_text("notes.md", line)), [])

    def test_code_rules_skip_comments_but_secret_rules_do_not(self) -> None:
        self.assertEqual(_ids(scan.scan_text("a.gd", "# OS.exe" + "cute is banned")), [])
        token = "# old key AKIA" + "ABCDEFGHIJKLMNOP"
        self.assertIn("secret-token", _ids(scan.scan_text("a.gd", token)))

    def test_reviewed_exception_on_line_above_suppresses(self) -> None:
        text = "# security-ok: gd-dynamic-load paths come from res:// only\nload(path)"
        self.assertEqual(_ids(scan.scan_text("a.gd", text)), [])

    def test_exception_on_same_line_suppresses(self) -> None:
        text = "load(path)  # security-ok: gd-dynamic-load paths are res:// only"
        self.assertEqual(_ids(scan.scan_text("a.gd", text)), [])

    def test_exception_needs_matching_rule_and_a_reason(self) -> None:
        wrong_rule = "# security-ok: gd-eval paths come from res:// only\nload(path)"
        self.assertIn("gd-dynamic-load", _ids(scan.scan_text("a.gd", wrong_rule)))
        no_reason = "# security-ok: gd-dynamic-load ok\nload(path)"
        self.assertIn("gd-dynamic-load", _ids(scan.scan_text("a.gd", no_reason)))

    def test_findings_report_the_right_line(self) -> None:
        text = "var a := 1\nvar b := 2\nOS.exe" + "cute('x', [])"
        findings = scan.scan_text("a.gd", text)
        self.assertEqual([(f.line, f.severity) for f in findings], [(3, scan.ERROR)])


class FileNameTests(unittest.TestCase):
    def test_forbidden_files(self) -> None:
        for path in (
            "export_credentials.cfg",
            "export_presets.cfg",
            "build/Emberfall.exe",
            "addons/x/bin/x.dll",
            "certs/sign.pfx",
            "tools/__pycache__/a.cpython-313.pyc",
            ".env",
            "addons/x/x.gdextension",
        ):
            with self.subTest(path=path):
                findings = scan.scan_path_name(path)
                self.assertEqual(len(findings), 1)
                self.assertEqual(findings[0].severity, scan.ERROR)

    def test_normal_files_pass(self) -> None:
        for path in ("scripts/player/player.gd", "assets/models/body.glb", "docs/a.md"):
            with self.subTest(path=path):
                self.assertEqual(scan.scan_path_name(path), [])


if __name__ == "__main__":
    unittest.main()
