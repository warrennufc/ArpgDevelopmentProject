#!/usr/bin/env python3
"""Emberfall security scan: the automated half of the security review.

Scans the files tracked by git (or only the staged files, for the pre-commit
hook) for the risks listed in docs/production/security.md:

* committed secrets, signing keys and Godot export credentials;
* executables, DLLs and compiled code that must never live in the repo;
* GDScript that launches processes, evaluates code, opens the network, loads
  mods or DLLs, or loads save data in a way that can run embedded scripts;
* unsafe patterns in Python, JavaScript and shell tooling;
* GitHub Actions workflows open to script injection or over-broad tokens.

Every finding is an error (fails CI) or a warning (shown, never blocks).
A reviewed exception is marked on the same line or the line above with:

    # security-ok: <rule-id> <reason of at least 10 characters>

(`//` instead of `#` in JavaScript). The security reviewer checks each one.

Usage:
    python3 tools/ci/security_scan.py            # every tracked file
    python3 tools/ci/security_scan.py --staged   # staged files (pre-commit)
    python3 tools/ci/security_scan.py PATH ...   # just these files

Python 3.10+, standard library only.
"""

from __future__ import annotations

import argparse
import fnmatch
import os
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import PurePosixPath

ERROR = "error"
WARNING = "warning"
# A finding that a reviewed `security-ok` comment suppressed. It never fails
# the scan, but it is always printed so the reviewer can check the reason.
EXCEPTION = "exception"
# Rules that a security-ok marker can never cover (remove the secret or file).
UNSUPPRESSIBLE_PREFIXES = ("secret-", "forbidden-")

# Files larger than this are skipped by the content rules (art, audio, video).
MAX_TEXT_BYTES = 2 * 1024 * 1024
# Files larger than this must be stored in Git LFS (see .gitattributes).
MAX_NON_LFS_BYTES = 10 * 1024 * 1024

SUPPRESS_RE = re.compile(r"security-ok:\s*([a-z0-9-]+)\s+(.{10,})")


@dataclass(frozen=True)
class Rule:
    """One content rule: a regex applied line by line to matching files."""

    rule_id: str
    severity: str
    globs: tuple[str, ...]
    pattern: re.Pattern[str]
    message: str


@dataclass(frozen=True)
class Finding:
    """One problem at one place."""

    path: str
    line: int
    rule_id: str
    severity: str
    message: str


def _rule(rule_id: str, severity: str, globs: str, pattern: str, message: str) -> Rule:
    return Rule(rule_id, severity, tuple(globs.split()), re.compile(pattern), message)


ALL = "*"
GD = "*.gd"
SCENE = "*.tscn *.tres"
PY = "*.py"
JS = "*.js *.cjs *.mjs *.html"
SH = "*.sh *.bash"
WORKFLOW = ".github/workflows/*.yml .github/workflows/*.yaml"

CONTENT_RULES: tuple[Rule, ...] = (
    # --- Secrets (any text file) -------------------------------------------
    _rule(
        "secret-private-key",
        ERROR,
        ALL,
        r"-----BEGIN (?:RSA |EC |DSA |OPENSSH |PGP |ENCRYPTED )?PRIVATE KEY",
        "private key committed; remove it and rotate the key",
    ),
    _rule(
        "secret-token",
        ERROR,
        ALL,
        r"\b(?:AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36,}|github_pat_[A-Za-z0-9_]{40,}"
        r"|xox[abprs]-[A-Za-z0-9-]{10,}|sk-ant-[A-Za-z0-9_-]{20,}|sk-proj-[A-Za-z0-9_-]{20,}"
        r"|AIza[0-9A-Za-z_-]{35}|glpat-[A-Za-z0-9_-]{20,})",
        "API token committed; remove it and revoke the token",
    ),
    _rule(
        "secret-godot-export",
        ERROR,
        ALL,
        r"(?:codesign/(?:password|identity)|keystore/\w*(?:password|user)"
        r"|script_encryption_key)\s*=\s*\"[^\"]+\"",
        "signing password or encryption key in a Godot export file; keep it "
        "in export_credentials.cfg or a CI secret",
    ),
    _rule(
        "secret-assignment",
        WARNING,
        ALL,
        r"(?i)\b(?:password|passwd|secret|api_?key|access_?token|auth_?token)\b"
        r"\s*[:=]\s*[\"'][^\"'\s]{8,}[\"']",
        "looks like a hard-coded credential; use a CI secret or env variable",
    ),
    # --- GDScript: the game itself -----------------------------------------
    _rule(
        "gd-process",
        ERROR,
        GD,
        r"\bOS\.(?:execute|execute_with_pipe|create_process|create_instance|kill)\s*\(",
        "the game must not start or kill processes",
    ),
    _rule(
        "gd-shell-open",
        WARNING,
        GD,
        r"\bOS\.(?:shell_open|shell_show_in_file_manager)\s*\(",
        "opens a URL or file with the OS; only fixed https:// or user:// "
        "paths, never text from a file",
    ),
    _rule(
        "gd-embedded-script",
        ERROR,
        SCENE,
        r"\btype\s*=\s*\"GDScript\"",
        "built-in script inside a scene or resource; save it as a .gd file so "
        "the scanner and reviewers can read it",
    ),
    _rule(
        "gd-eval",
        ERROR,
        GD,
        r"\bExpression\.new\s*\(|\bGDScript\.new\s*\(|\.source_code\s*=",
        "evaluating or compiling code at runtime is not allowed",
    ),
    _rule(
        "gd-object-decode",
        ERROR,
        GD,
        r"\bbytes_to_var_with_objects\s*\(|\bget_var\s*\(\s*(?:allow_objects\s*=\s*)?true"
        r"|\bput_var\s*\([^)]*,\s*true\s*\)",
        "decoding objects from data can run embedded scripts; decode plain "
        "values only",
    ),
    _rule(
        "gd-str-to-var",
        WARNING,
        GD,
        r"\bstr_to_var\s*\(",
        "str_to_var can build objects; never use it on save files or other "
        "user:// data (use JSON and validate)",
    ),
    _rule(
        "gd-user-resource",
        ERROR,
        GD,
        r"\b(?:ResourceLoader\.load|load|ResourceSaver\.save)\s*\([^)]*[\"']user://",
        "saves and settings must not be Godot resources: loading a .tres/.res "
        "from user:// runs any script inside it. Use JSON or ConfigFile",
    ),
    _rule(
        "gd-dynamic-load",
        WARNING,
        GD,
        r"(?<![\w.])(?:ResourceLoader\.)?load(?:_threaded_request)?\s*\(\s*(?![\"']res://|\)|[A-Z][A-Z0-9_]*\s*[,)])",
        "load() with a computed path; make sure it can only ever be res:// "
        "(UPPER_CASE constants are assumed to be res:// literals)",
    ),
    _rule(
        "gd-mod-loading",
        ERROR,
        GD,
        r"\bProjectSettings\.load_resource_pack\s*\(|\bGDExtensionManager\b"
        r"|\bTranslationServer\.add_translation\s*\(\s*load\s*\(\s*(?![\"']res://)",
        "loading packs, GDExtensions (DLLs) or translations from outside the "
        "game needs a Technical Director design review first",
    ),
    _rule(
        "gd-network",
        ERROR,
        GD,
        r"\b(?:HTTPRequest|HTTPClient|StreamPeerTCP|StreamPeerTLS|TCPServer|UDPServer"
        r"|PacketPeerUDP|WebSocketPeer|WebRTCPeerConnection|ENetMultiplayerPeer"
        r"|ENetConnection|MultiplayerAPI|JavaScriptBridge)\b",
        "Emberfall is single-player and offline: no network code",
    ),
    _rule(
        "gd-absolute-path",
        ERROR,
        GD,
        r"(?:FileAccess|DirAccess)\.\w+\s*\(\s*[\"'](?:[A-Za-z]:[\\/]|/|\\\\)",
        "absolute file path; the game reads only res:// and writes only user://",
    ),
    _rule(
        "gd-delete",
        WARNING,
        GD,
        r"\bDirAccess\.remove_absolute\s*\(|\.remove\s*\(\s*[\"']?user://",
        "deletes files; make sure the path cannot leave the save folder",
    ),
    # --- Python tooling -----------------------------------------------------
    _rule(
        "py-eval",
        ERROR,
        PY,
        r"(?<![\w.])(?:eval|exec)\s*\(",
        "eval/exec runs arbitrary code",
    ),
    _rule(
        "py-unsafe-deserialise",
        ERROR,
        PY,
        r"\b(?:pickle|cPickle|marshal|shelve|dill)\.(?:loads?|open)\s*\("
        r"|\byaml\.load\s*\((?![^)]*Loader\s*=\s*yaml\.SafeLoader)",
        "unsafe deserialisation; use json or yaml.safe_load",
    ),
    _rule(
        "py-shell",
        ERROR,
        PY,
        r"\bshell\s*=\s*True\b|\bos\.(?:system|popen)\s*\(",
        "shell command built from a string; pass an argument list to subprocess",
    ),
    _rule(
        "py-no-verify",
        ERROR,
        PY,
        r"\bverify\s*=\s*False\b|_create_" r"unverified_context",
        "TLS verification turned off",
    ),
    _rule(
        "py-extractall",
        WARNING,
        PY,
        r"\.extractall\s*\((?![^)]*filter\s*=)",
        "archive extraction without a filter can write outside the target "
        "folder; pass filter='data'",
    ),
    # --- JavaScript tooling -------------------------------------------------
    _rule(
        "js-eval",
        ERROR,
        JS,
        r"(?<![\w.])eval\s*\(|\bnew\s+Function\s*\(",
        "eval / new Function runs arbitrary code",
    ),
    _rule(
        "js-shell",
        WARNING,
        JS,
        r"\b(?:exec|execSync)\s*\(\s*`",
        "shell command built from a template string; use execFile with an "
        "argument list",
    ),
    # --- Shell scripts ------------------------------------------------------
    _rule(
        "sh-pipe-to-shell",
        ERROR,
        SH + " " + WORKFLOW,
        r"\b(?:curl|wget)\b[^|#]*\|\s*(?:sudo\s+)?(?:ba|z)?sh\b",
        "never pipe a download straight into a shell",
    ),
    _rule(
        "sh-world-writable",
        WARNING,
        SH,
        r"\bchmod\s+(?:-R\s+)?0?777\b",
        "world-writable permissions",
    ),
    # --- GitHub Actions -----------------------------------------------------
    _rule(
        "ci-pull-request-target",
        ERROR,
        WORKFLOW,
        r"^\s*pull_request_target\s*:",
        "pull_request_target runs untrusted PR code with secrets",
    ),
    _rule(
        "ci-script-injection",
        ERROR,
        WORKFLOW,
        r"\$\{\{\s*github\.(?:event\.(?:issue|pull_request|comment|review|head_commit|commits)"
        r"[\w.\[\]*]*\.(?:title|body|message|label|name|ref|email)|head_ref)\s*\}\}",
        "untrusted text expanded into the workflow; pass it through env:",
    ),
    _rule(
        "ci-write-all",
        ERROR,
        WORKFLOW,
        r"^\s*permissions\s*:\s*write-all\b",
        "give the workflow token only the permissions it needs",
    ),
    _rule(
        "ci-unpinned-action",
        WARNING,
        WORKFLOW,
        r"uses:\s*[\w.-]+/[\w./-]+@(?:main|master|HEAD)\b",
        "action pinned to a moving branch; pin a release tag or commit",
    ),
)

# Files that must never be committed, matched against the path.
FORBIDDEN_FILES: tuple[tuple[str, str, str], ...] = (
    ("forbidden-credentials", "export_credentials.cfg", "Godot export credentials"),
    ("forbidden-credentials", "export_presets.cfg", "export presets (kept local; see security.md)"),
    ("forbidden-credentials", "*.pfx", "code-signing certificate"),
    ("forbidden-credentials", "*.p12", "code-signing certificate"),
    ("forbidden-credentials", "*.pem", "key or certificate file"),
    ("forbidden-credentials", "*.key", "key file"),
    ("forbidden-credentials", "*.keystore", "signing keystore"),
    ("forbidden-credentials", ".env", "environment file with secrets"),
    ("forbidden-credentials", ".env.*", "environment file with secrets"),
    ("forbidden-binary", "*.exe", "executable"),
    ("forbidden-binary", "*.dll", "DLL (DLL planting risk; GDExtensions need review)"),
    ("forbidden-binary", "*.so", "native library"),
    ("forbidden-binary", "*.dylib", "native library"),
    ("forbidden-binary", "*.msi", "installer"),
    ("forbidden-binary", "*.pck", "exported game pack"),
    ("forbidden-binary", "*.pyc", "compiled Python"),
    ("forbidden-binary", "*.gdextension", "GDExtension manifest (loads a DLL)"),
)

SUPPRESSIBLE_RULE_IDS = frozenset(
    r.rule_id for r in CONTENT_RULES if not r.rule_id.startswith(UNSUPPRESSIBLE_PREFIXES)
) | {"large-file"}


def _matches(path: str, globs: tuple[str, ...]) -> bool:
    name = PurePosixPath(path).name
    return any(fnmatch.fnmatch(path, g) or fnmatch.fnmatch(name, g) for g in globs)


def _suppressed(lines: list[str], index: int, rule_id: str) -> str | None:
    """Returns the reviewed reason when a `security-ok` marker covers this rule."""
    if rule_id.startswith(UNSUPPRESSIBLE_PREFIXES):
        return None
    for i in (index, index - 1):
        if 0 <= i < len(lines):
            match = SUPPRESS_RE.search(lines[i])
            if match and match.group(1) == rule_id:
                return match.group(2).strip()
    return None


def _bad_marker(path: str, line_no: int, line: str) -> Finding | None:
    """Flags a `security-ok` marker that names an unknown or unsuppressible rule."""
    match = SUPPRESS_RE.search(line)
    if not match:
        return None
    rule_id = match.group(1)
    if rule_id.startswith(UNSUPPRESSIBLE_PREFIXES):
        message = f"'{rule_id}' can never be marked security-ok; remove it instead"
    elif rule_id not in SUPPRESSIBLE_RULE_IDS:
        message = f"security-ok names an unknown rule '{rule_id}'"
    else:
        return None
    return Finding(path, line_no, "security-ok-invalid", ERROR, message)


def _is_comment(line: str, path: str) -> bool:
    stripped = line.lstrip()
    if path.endswith((".gd", ".py", ".sh", ".yml", ".yaml")):
        return stripped.startswith("#")
    if path.endswith((".js", ".cjs", ".mjs")):
        return stripped.startswith("//")
    return False


def scan_text(path: str, text: str) -> list[Finding]:
    """Applies every content rule that matches the path to the text.

    Findings covered by a valid `security-ok` marker come back with severity
    EXCEPTION and the marker's reason as the message.
    """
    rules = [r for r in CONTENT_RULES if _matches(path, r.globs)]
    findings: list[Finding] = []
    lines = text.splitlines()
    for index, line in enumerate(lines):
        if "security-ok:" in line:
            bad = _bad_marker(path, index + 1, line)
            if bad:
                findings.append(bad)
        for rule in rules:
            # Code rules ignore comments; secret rules check comments too,
            # including comments that carry a security-ok marker.
            if not rule.rule_id.startswith("secret") and _is_comment(line, path):
                continue
            if not rule.pattern.search(line):
                continue
            reason = _suppressed(lines, index, rule.rule_id)
            if reason is None:
                findings.append(
                    Finding(path, index + 1, rule.rule_id, rule.severity, rule.message)
                )
            else:
                findings.append(Finding(path, index + 1, rule.rule_id, EXCEPTION, reason))
    return _drop_duplicates(findings)


def _drop_duplicates(findings: list[Finding]) -> list[Finding]:
    """Drops the dynamic-load warning on a line that already has the user-resource error."""
    user_lines = {(f.path, f.line) for f in findings if f.rule_id == "gd-user-resource"}
    return [
        f
        for f in findings
        if not (f.rule_id == "gd-dynamic-load" and (f.path, f.line) in user_lines)
    ]


def scan_path_name(path: str) -> list[Finding]:
    """Flags files that must never be committed, by name alone."""
    for rule_id, glob, what in FORBIDDEN_FILES:
        if _matches(path, (glob,)):
            return [Finding(path, 1, rule_id, ERROR, f"{what} must not be committed")]
    return []


def _is_lfs_pointer(data: bytes) -> bool:
    return data.startswith(b"version https://git-lfs.github.com/spec/")


def _read_disk(path: str) -> tuple[int, bytes] | None:
    try:
        with open(path, "rb") as handle:
            return os.fstat(handle.fileno()).st_size, handle.read(MAX_NON_LFS_BYTES + 1)
    except OSError:
        return None


def _read_staged(path: str) -> tuple[int, bytes] | None:
    """Reads the staged blob (what the commit will hold), not the working copy."""
    sized = subprocess.run(
        ["git", "cat-file", "-s", f":{path}"], capture_output=True, text=True
    )
    if sized.returncode != 0:
        return None
    size = int(sized.stdout.strip())
    if size > MAX_TEXT_BYTES:
        # Only the first bytes matter (LFS pointer check); skip reading big art.
        return size, b"" if size <= MAX_NON_LFS_BYTES else _staged_head(path)
    result = subprocess.run(["git", "cat-file", "blob", f":{path}"], capture_output=True)
    return (size, result.stdout) if result.returncode == 0 else None


def _staged_head(path: str) -> bytes:
    cmd = ["git", "cat-file", "blob", f":{path}"]
    with subprocess.Popen(cmd, stdout=subprocess.PIPE) as proc:
        assert proc.stdout is not None
        head = proc.stdout.read(64)
        proc.kill()
    return head


def scan_file(path: str, staged: bool = False) -> list[Finding]:
    """Scans one file: its name, its size and its text.

    With staged=True the content comes from the Git index, so the pre-commit
    hook checks exactly what will be committed.
    """
    findings = scan_path_name(path)
    read = _read_staged(path) if staged else _read_disk(path)
    if read is None:
        return findings
    size, data = read
    if size > MAX_NON_LFS_BYTES:
        if not _is_lfs_pointer(data[:64]):
            findings.append(
                Finding(path, 1, "large-file", WARNING, "file over 10 MB not in Git LFS")
            )
        return findings
    if size > MAX_TEXT_BYTES:
        return findings
    if b"\0" in data[:8192] or _is_lfs_pointer(data):
        return findings
    return findings + scan_text(path, data.decode("utf-8", errors="replace"))


def _git_files(staged: bool) -> list[str]:
    if staged:
        cmd = ["git", "diff", "--cached", "--name-only", "--diff-filter=ACMR", "-z"]
    else:
        cmd = ["git", "ls-files", "-z"]
    out = subprocess.run(cmd, check=True, capture_output=True).stdout
    return [p for p in out.decode("utf-8").split("\0") if p]


def _report(findings: list[Finding], github: bool) -> None:
    kinds = {ERROR: "error", WARNING: "warning", EXCEPTION: "notice"}
    for f in findings:
        if github:
            title = f"security-ok {f.rule_id}" if f.severity == EXCEPTION else f.rule_id
            print(f"::{kinds[f.severity]} file={f.path},line={f.line},title={title}::{f.message}")
        else:
            print(f"{f.path}:{f.line}: {f.severity}: [{f.rule_id}] {f.message}")


def summary(findings: list[Finding], file_count: int) -> str:
    """The one-line result, counting reviewed exceptions separately."""
    counts = {ERROR: 0, WARNING: 0, EXCEPTION: 0}
    for f in findings:
        counts[f.severity] += 1
    return (
        f"Security scan: {file_count} files, {counts[ERROR]} errors, "
        f"{counts[WARNING]} warnings, {counts[EXCEPTION]} exceptions"
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("paths", nargs="*", help="files to scan (default: all tracked)")
    parser.add_argument("--staged", action="store_true", help="scan staged files only")
    args = parser.parse_args(argv)

    root = subprocess.run(
        ["git", "rev-parse", "--show-toplevel"], check=True, capture_output=True, text=True
    ).stdout.strip()
    os.chdir(root)
    paths = args.paths or _git_files(args.staged)

    findings: list[Finding] = []
    for path in sorted(paths):
        if args.staged or os.path.isfile(path):
            findings.extend(scan_file(path, staged=args.staged))

    _report(findings, github=os.environ.get("GITHUB_ACTIONS") == "true")
    errors = sum(1 for f in findings if f.severity == ERROR)
    print(summary(findings, len(paths)))
    if errors:
        print("Fix each error, or mark a reviewed exception with "
              "'security-ok: <rule-id> <reason>' (see docs/production/security.md).")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
