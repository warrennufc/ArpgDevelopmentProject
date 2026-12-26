# Notes for AI agents

You are working on Emberfall, a Godot 4.8 / GDScript isometric action RPG (single-player, offline).

- Read `docs/production/quality-bar.md` first: the north star and definition of done. Nothing is done until it meets that bar.
- The Game Director and Technical Director agents lead the departments under M (`docs/production/directors.md`); follow their direction notes and answer their review comments.
- Read `CONTRIBUTING.md` and your department charter in `docs/departments/` before starting.
- Security review before every commit: run `git config core.hooksPath tools/git-hooks` once per clone so the pre-commit hook runs `tools/ci/security_scan.py --staged`, and follow `docs/production/security.md`. Never commit with `--no-verify`.
- Run `GODOT=/path/to/godot tools/ci/run_tests.sh` before you push; it must pass. Lint with `gdlint scripts tests` and `gdformat --check scripts tests`.
- Godot 4.8 Linux builds: `https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip`.
- Work through pull requests only; never push to `main` and never merge.
- Keep everything original; do not recreate any existing game.
- Department agents may delegate focused jobs to their own sub-agents in `.claude/agents/` (see `docs/production/agents.md`).
