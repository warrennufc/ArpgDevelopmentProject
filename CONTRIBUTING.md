# Contributing

This project is built by AI department agents working through pull requests, with M as the only person who approves and merges. These rules apply to every agent and to any human contributor.

## Departments

| Department | Owns | Charter |
| --- | --- | --- |
| Game Director | Design vision, combat feel, systems depth, PR direction reviews | [game-director.md](docs/departments/game-director.md) |
| Technical Director | Engine use, architecture, performance, tooling, pipelines, PR technical reviews | [technical-director.md](docs/departments/technical-director.md) |
| Producer (off for now) | Milestone plan, issues, daily digest | [producer.md](docs/departments/producer.md) |
| Design | Game design doc, specs, balance, data in `data/` | [design.md](docs/departments/design.md) |
| Story | Main quest, dialogue, lore, act structure | [story.md](docs/departments/story.md) |
| Gameplay | Player, camera, combat, skills, inventory, UI | [gameplay.md](docs/departments/gameplay.md) |
| World & Levels | Zones and instances, waypoints, map and minimap, mobs, light and darkness, campfires, food buffs, act hazards | [world-survival.md](docs/departments/world-survival.md) |
| Art | Mock-ups, models, textures, VFX, art direction | [art.md](docs/departments/art.md) |
| Animation & Motion | Hero and mob movement, retargeted clips, AnimationTrees, procedural locomotion | [animation.md](docs/departments/animation.md) |
| Audio | Sound effects, player grunts, zone and boss music, adaptive music, mix | [audio.md](docs/departments/audio.md) |
| QA & Build | Tests, CI, PR test review, Windows builds, playtest reports | [qa.md](docs/departments/qa.md) |

How the departments work together (feature flow, review order, daily rhythm) is in [docs/production/README.md](docs/production/README.md).

Stay inside your department's folders (see the layout table in the README). If a change must touch another department's files, say so in the PR and keep that part minimal.

## Workflow

1. **One task, one branch, one PR.** Branch names: `<department>/<short-topic>`, for example `gameplay/dodge-roll` or `world/day-night-cycle`.
2. **Keep PRs small.** Aim for under about 400 changed lines of code (data and generated files excluded). Split bigger work.
3. **Fill in the PR template**: department, what changes, why, how to test, and the quality-bar section ([docs/production/quality-bar.md](docs/production/quality-bar.md)). Link the issue and, for gameplay changes, Design's spec.
4. **Security review before every commit.** Install the hook once with `git config core.hooksPath tools/git-hooks`; it runs `tools/ci/security_scan.py` on staged files. Follow [docs/production/security.md](docs/production/security.md). QA adds `Security review: pass` before sign-off.
5. **CI must be green** before review. Never disable, skip or delete a test to get green; fix the cause or ask.
6. **Agents never merge**, including their own PRs. M approves and merges.
7. **Answer review comments** with a fix or a short reason, then push again.
8. **Don't wait on M.** If you need a decision, ask it in your project thread with a recommended option, go ahead on that option, and move to the next task.

## Code style

- GDScript only, static typing everywhere (`var speed: float`, `-> void`).
- Format with `gdformat`, lint with `gdlint` (gdtoolkit 4). CI checks both.
- `snake_case` for files, functions and variables; `PascalCase` for `class_name` and nodes; `UPPER_CASE` for constants.
- Give reusable scripts a `class_name` and a `##` doc comment explaining what they do.
- Prefer small components (a node with one job, like `Health`) over large scripts.
- Put game logic in static or plain functions where possible so it can be unit tested without a scene.
- Tunable numbers are `@export` variables or `data/` resources, never magic numbers buried in code.
- Signals for "something happened"; direct calls for "do this".

## Tests

- Every new piece of logic gets a test in `tests/unit/test_<topic>.gd`. Test files extend `res://tests/test_case.gd`; methods starting with `test_` run automatically.
- Tests may `await tree.physics_frame` to run the game for a few frames (see `test_main_scene.gd`).
- A test that plays long fights or runs can carry the line `const FREE_CLOCK := true`. Its file then runs in a Godot that does not wait for the real clock, several times faster, with every tick just as long. Don't use it where a sound is heard or a level's walking map is asked: both are worked out beside the game, in real time. A marked test must pass without the free clock too.
- A test that hits a GDScript runtime error (including a failed built-in `assert()`) is reported as FAIL, even if it made assertions first. `push_error()` does not fail a test.
- `tests/fixtures/` holds fixtures for the runner's own self-test (`tools/ci/check_test_runner.sh`); they are not part of the suite. To run one folder: `godot --headless --script res://tests/test_runner.gd -- --test-dir=res://tests/<folder>`.
- Run `GODOT=/path/to/godot tools/ci/run_tests.sh` before pushing. The unit tests run in up to four Godot processes side by side; `TEST_PARTS=1` runs them in one.
- CI keeps the imported files of the last `main` run and imports only what differs. A pull request based on another one can't read that copy, so its first run imports everything and saves the import for its own next runs, even if the tests then fail or run out of time. `tools/ci/import_cache.py` first deletes every output whose source, `.import` settings or `project.godot` changed. If you ever doubt the result, delete the `import-…` caches on GitHub's Actions page: the next run imports everything.
- CI also keeps the Git LFS files from run to run, because GitHub counts every download against a monthly allowance (#427). Only the job that runs the Godot tests gets them all. Another job that needs some fetches just those, as `tools` does with the clip libraries: never set `lfs: true` on a checkout. `tools/ci/lfs_cache.py prune` prints how much a run still has to download.

## Scenes and assets

- Scenes (`.tscn`) and resources (`.tres`) are text: keep diffs readable and avoid unrelated re-saves.
- Godot leaves all of `docs/` alone (`docs/.gdignore`), so its pictures need no `.import` file. Read a report there with `FileAccess`, never with `load()`, and keep what the game itself needs in `assets/` or `data/`.
- Don't commit the `.godot/` folder or export presets with credentials.
- Placeholder art is allowed only when labelled `PLACEHOLDER` with an issue tracking the real version (see the quality bar). Any asset added must be original or under a licence that allows commercial use, with the source noted in `assets/CREDITS.md`.

## Originality

Mechanics common to the genre are fine. Names, characters, story, art, music, UI layouts and level designs must be original. Never copy or closely imitate a specific existing game.

## Commit messages

Imperative and short: `Add stamina drain to sprint`. Reference the issue if there is one.
