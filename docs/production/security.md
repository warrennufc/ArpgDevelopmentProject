# Security standard

M, 2026-12-18: "Let's introduce security agents to review code based. Always run the security review before commiting to code on the game. Reference pointe to windows game development."

Emberfall is a **single-player, offline Windows game**. That keeps the attack surface small: no accounts, no servers, no anti-cheat, no player-to-player traffic. What is left is what every Windows game has to get right: the files it reads, the code it loads, the way it is built, signed, installed and updated, and the secrets and tools in this repository. This page is the bar. QA & Build owns it with the Technical Director; every agent follows it.

## How the review runs

1. **Before every commit:** the pre-commit hook runs `tools/ci/security_scan.py --staged`. Install it once per clone with `git config core.hooksPath tools/git-hooks`. Never bypass it with `--no-verify`. The same folder also holds the standard Git LFS hooks (`pre-push`, `post-checkout`, `post-commit`, `post-merge`), because setting `core.hooksPath` stops Git from using `.git/hooks`. Without them, pushes would skip uploading LFS models.
2. **Before every push:** `tools/ci/run_tests.sh` runs the full scan first.
3. **On every PR:** the CI job **Security scan** tests the scanner and scans every tracked file. An error fails the PR.
4. **Human-style review:** the QA agent runs its `qa-security-reviewer` sub-agent on the PR diff against the checklist below, and puts one line in its QA review comment: **`Security review: pass`** or **`Security review: changes needed`**, with reasons. A PR is not ready for QA sign-off, the directors or M without `Security review: pass`.
5. **Technical Director:** decides any `needs design review` item below (mods, packs, GDExtensions, the updater), and owns this page with QA.

### Reviewed exceptions

If a scanner finding is a false alarm or an accepted risk, mark it on the same line or the line above:

```gdscript
# security-ok: gd-dynamic-load paths come from listing res://tests/unit only
var script: GDScript = load(path)
```

The reason must be real (10 characters or more). The security reviewer checks every new `security-ok` in a diff and rejects lazy ones.

- **Exceptions are never silent.** Every suppressed finding is still printed as `path:line: exception: [rule-id] <reason>` (a `::notice` annotation in CI), and the summary line counts them (`N exceptions`). The reviewer reads that list on every PR.
- **The rule id must be real.** A `security-ok` that names a rule the scanner does not have is an error (`security-ok-invalid`), so a typo cannot hide a finding.
- **Secrets and forbidden files can never be marked.** `secret-*` and `forbidden-*` findings ignore `security-ok`, and a marker naming one is itself an error. Remove the secret and rotate it, or remove the file.

### What the scanner cannot see (review items)

The scanner reads one line at a time, so the `qa-security-reviewer` checks these by reading the diff:

- A risky path held in a variable first, such as `var p := "user://save.tres"` and later `load(p)`. The scanner only raises the `gd-dynamic-load` warning on the `load(p)` line. Follow every computed path back to where it is built.
- A call split across lines, such as `ResourceLoader.load(` with its path on the next line.
- A call made by name, such as `OS.call("execute", ...)`, `callv` or `Callable(OS, "execute")`. Any `call`/`callv` on `OS`, `ProjectSettings` or `FileAccess` with a string method name is a change request.
- Scripts built into scenes or resources (`[sub_resource type="GDScript"]` in a `.tscn` or `.tres`) are blocked outright (`gd-embedded-script`): save the script as a `.gd` file so it is scanned and reviewed.

## The checklist

Each item says what the scanner catches automatically (**auto**) and what the reviewer checks by reading (**review**).

### 1. Save files and settings (the main risk for a single-player game)

Players share save files, and saves sit in a folder any program can write to. A save must never be able to run code.

- **Saves and settings are data, never Godot resources.** Loading a `.tres` or `.res` from `user://` with `load()` or `ResourceLoader.load()` runs any script embedded in it, before the game can check it. Use JSON (`JSON.parse_string`) or `ConfigFile`. (**auto**: `gd-user-resource`)
- **No object decoding.** Never call `bytes_to_var_with_objects`, `get_var(true)` or `put_var(..., true)`. `str_to_var` can build objects too: never use it on anything from `user://`. (**auto**: `gd-object-decode`, `gd-str-to-var`)
- **Validate everything you load.** Check types, ranges and array lengths for every field (level 1 to 100, stat points not more than earned, item ids that exist in `data/`). A bad or hand-edited save loads as an error message and a fallback, never a crash or a hang. (**review**; Gameplay's save tests must include a corrupt-file case and an out-of-range case)
- **Write safely.** Write to a temporary file, then rename over the old one, and keep one backup, so a crash or power cut never destroys a save. (**review**)
- **Paths stay in the save folder.** The game writes only under `user://` (on Windows, `%APPDATA%\Godot\app_userdata\Emberfall` or the custom user dir) and reads only `res://` and `user://`. No absolute paths, and no path built from save contents. (**auto**: `gd-absolute-path`, `gd-delete`; **review** for path joins)
- **Tampering:** single-player, so editing your own save is allowed and is not a security bug. We do not encrypt or sign saves. We only make sure a tampered save cannot run code or crash the game.

### 2. Loading code and content from outside the game

- **No runtime code.** No `Expression`, no `GDScript.new()` or setting `source_code`, no `OS.execute`, `create_process` or `create_instance`. (**auto**: `gd-eval`, `gd-process`)
- **No mods, packs or GDExtensions without a design review.** `ProjectSettings.load_resource_pack`, GDExtensions (native DLLs) and translations loaded from outside `res://` are blocked until the Technical Director approves a design. A future mod system would load data only (JSON), from one folder, never scripts. (**auto**: `gd-mod-loading`, `forbidden-binary` for `.gdextension`)
- **Translations ship inside the game.** A crafted `.po` translation file can run code in Godot 4.1 to 4.7.2 through its plural-forms header (reported on oss-security, 26 Oct 2026). Only load translations from `res://`, and QA confirms the engine version we ship has the fix before any translation loading goes in. (**review**)
- **Computed `load()` paths** are allowed only when they can only ever be `res://`. (**auto, warning**: `gd-dynamic-load`)
- **`OS.shell_open`** only with fixed `https://` links or the save folder, never text from a file. (**auto, warning**: `gd-shell-open`)

### 3. Network

Emberfall is offline. No `HTTPRequest`, sockets, multiplayer peers or WebRTC in game code. Any future update check or online feature needs M's decision and a Technical Director design first. (**auto**: `gd-network`)

### 4. Windows build, DLLs and signing

- **No binaries in the repo.** No `.exe`, `.dll`, `.so`, `.msi`, `.pck` or compiled Python. Builds come from CI or from M's machine, never from a committed binary. (**auto**: `forbidden-binary`)
- **DLL search path.** Windows looks for a DLL in the game's own folder first, so a planted DLL next to the `.exe` runs inside the game. The exported game folder holds only what Godot exports. The installer puts the game under `Program Files` (only admins can write there), never in a user-writable folder like Downloads. We do not load DLLs by name from the current folder. If we ever add a GDExtension or native code, it loads from the game's folder by full path and uses the safe search order (`SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_DEFAULT_DIRS)`), per Microsoft's Dynamic-Link Library Security guidance. (**review**, Technical Director)
- **Code signing.** Every Windows release `.exe` and installer is Authenticode-signed with SHA-256 and an RFC 3161 timestamp (`signtool sign /fd SHA256 /tr <timestamp-url> /td SHA256`), so SmartScreen and antivirus trust it and players can tell it is ours. The certificate and its password live only in a CI secret or on M's machine, never in the repo. Until we have a certificate, builds are labelled `PLACEHOLDER: unsigned` with an issue. (**review**; QA's Windows build checklist)
- **Export presets.** `export_presets.cfg` and `export_credentials.cfg` stay out of the repo (`.gitignore`). No signing password, keystore or `script_encryption_key` in any committed file. (**auto**: `forbidden-credentials`, `secret-godot-export`)
- **PCK encryption is not security.** Godot can encrypt the game pack, but the key ships inside the `.exe`. It does not protect against anyone determined. We do not rely on it, and we never put secrets in the game. (**review**)
- **Run as a normal user.** The game never asks for admin rights and never writes outside `user://`. (**review**)

### 5. Installer and updater

- The installer (when we make one) is signed, installs per-machine to `Program Files`, writes no files with world-write permissions, and adds no services, drivers or start-up entries. The uninstaller leaves saves unless the player asks.
- If we ship through a store (Steam, itch.io), the store's client does updates. We do not write our own updater. If we ever must, it downloads over HTTPS only, checks a signature before running anything, and never runs from a temp folder that other users can write to. (**needs design review**)

### 6. Repository, secrets and tools

- **No secrets in the repo.** API tokens, private keys, passwords and `.env` files are blocked. If one is ever committed, deleting it is not enough: revoke or rotate it at once and tell M. (**auto**: `secret-*`, `forbidden-credentials`)
- **Tool scripts** (Python, JavaScript, shell under `tools/` and `docs/art/`): no `eval`/`exec`, no `pickle` or unsafe `yaml.load`, no `shell=True` or `os.system`, no TLS verification turned off, no `curl | sh`, archives extracted with a filter. (**auto**: `py-*`, `js-*`, `sh-*`)
- **CI workflows:** least-privilege `permissions:` (read-only by default), no `pull_request_target`, no untrusted PR text expanded inside `run:`, actions pinned to release tags. (**auto**: `ci-*`)
- **Dependencies and assets:** every third-party asset, library or tool package has a licence that allows commercial use, recorded in `assets/CREDITS.md` (assets) or the PR (tools). Downloads come from the official source over HTTPS, and binaries we download in CI (like the Godot zip) come from the official GitHub release. (**review**)
- **Large files** over 10 MB go through Git LFS. (**auto, warning**: `large-file`)

### 7. Out of scope for now

Anti-cheat, server security, account systems, DRM and online multiplayer. If M brings online play back, this page gets a network section before any code.

## References

- Microsoft, [Dynamic-Link Library Security](https://learn.microsoft.com/windows/win32/dlls/dynamic-link-library-security) and [Secure loading of libraries to prevent DLL preloading attacks](https://support.microsoft.com/kb/2389418): DLL search order and planting.
- Microsoft, [SetDefaultDllDirectories](https://learn.microsoft.com/windows/win32/api/libloaderapi/nf-libloaderapi-setdefaultdlldirectories): the safe search order for any native code.
- Microsoft SignTool and Authenticode documentation: SHA-256 signing with RFC 3161 timestamps.
- Godot community, [Godot Safe Resource Loader](https://github.com/derkork/godot-safe-resource-loader): why loading `.tres` from `user://` runs embedded scripts, and why a blacklist loader is not a full fix (so we use JSON instead).
- GDQuest, [Save and Load cheat sheet for Godot 4](https://www.gdquest.com/library/cheatsheet_save_systems/): save-format options and their trade-offs.
- oss-security, [Godot `.po` translation plural-forms code execution](https://openwall.com/lists/oss-security/2026/10/26/19) (Godot 4.1 to 4.7.2, reported 26 Oct 2026).
- GitHub, Security hardening for GitHub Actions: token permissions, `pull_request_target`, script injection.
