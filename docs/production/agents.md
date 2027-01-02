# Agent roster and groundwork tasks

The Game Director and Technical Director lead the departments and run every 6 hours (see [directors.md](directors.md)). The department agents run every 2 to 4 hours, staggered, each as a swarm of 3 to 5 sub-agents working side by side (M, 2027-01-01). Story, the Producer and the two advisory agents (Researcher and Inspiration) are switched off for now; their rows below say what they do when M switches them back on. Each agent can hand focused jobs to its own sub-agents, defined in [`.claude/agents/`](../../.claude/agents/) and named `<department>-<job>`. A department agent uses only its own sub-agents, except that any agent may use `qa-test-writer` for tests.

## Roster

| Agent | Runs (UK time) | Sub-agents | Groundwork tasks for the Alpha |
| --- | --- | --- | --- |
| Game Director | every 6 h from 02:52 | `game-director-reviewer` | Direction note for the current priority; review every Animation, Art, Design, Audio and Gameplay PR after QA's pass; rank the PR queue for M |
| Technical Director | every 6 h from 05:52 | `technical-director-reviewer` | Technical standards and frame budget; review every code, tool, shader and pipeline PR after QA's pass; one cross-department technical risk per run |
| Producer | off | `producer-issue-planner`, `producer-digest-writer`, `producer-technical-translator` | Restate each new request from M in dev terms before routing ([technical-producer.md](technical-producer.md)); keep the Alpha issue list current; turn each merged spec into build issues; post the daily digest; cut scope if the 2027-01-01 date is at risk |
| Design | every 3 h from 00:22 | `design-spec-writer`, `design-balance-analyst`, `design-spec-reviewer` | Specs #3 movement and camera, #4 basic attack and hit feedback, #5 one starter skill per class, #6 test mobs, #7 life, Stamina and regeneration, #8 loot and XP, #16 local save and load; sign off build PRs |
| Story | off | `story-lore-writer`, `story-continuity-checker` | #15 naming and tone guide for skills and items; then one class history per run (Warrior, Ranger, Mage) |
| Gameplay | every 2 h from 01:07 | `gameplay-combat-engineer`, `gameplay-ui-engineer`, `gameplay-save-engineer` | #10 movement and isometric camera, #11 basic attack with hit feedback; then starter skills, life and regeneration, HUD, local saves as their specs land |
| World & Levels (one agent per act) | every 4 h: Act 1 from 00:47, Act 2 from 01:47, Act 3 from 02:47, Act 4 from 03:47 | `world-level-builder`, `world-encounter-designer`, `world-survival-engineer` | #9 plain white test floor, #12 training dummy and melee chaser |
| Art | every 2 h from 00:37 | `art-mockup-artist`, `art-vfx-artist` | #14 class silhouettes, test mob and hit VFX mock-ups; then hit effects and gore on Gameplay's signals |
| Animation & Motion | every 2 h from 00:07 | `animation-retargeter`, `animation-locomotion-engineer`, `animation-creature-motion`, `animation-motion-reviewer` | Side-by-side current run vs retargeted captured run; hero locomotion set (idle, walk, run, starts, stops, turns); Warrior swing combo; Act 1 creature motion sheets, then procedural legs for the Shellback Crab |
| Audio | every 3 h from 01:22 | `audio-sfx-designer`, `audio-music-composer`, `audio-implementer`, `audio-mixer` | #25 audio foundation for the test floor (buses, hit sound dispatcher, layered impacts, player grunts); #26 placeholder test-floor music; #28 audio direction in `docs/audio/` |
| QA & Build | every 2 h from 01:37 | `qa-test-writer`, `qa-pr-reviewer`, `qa-security-reviewer`, `qa-build-engineer`, `qa-playtest-bot` | #13 combat test harness and CI coverage; review every PR, including the security review ([security.md](security.md)); weekly playtest report; Windows build for the Alpha |
| Researcher | off | `research-genre-analyst`, `research-progress-reviewer` | Alternate an outside look at why PoE, Grim Dawn, Torchlight and other ARPGs work with an inside look at our progress; notes in `docs/research/`, at most three recommendations each |
| Inspiration | off | `inspiration-prompt-writer` | One pack a day of Claude-drawn concept art and storyboard frames for Art in `docs/art/inspiration/` (SVG/canvas rendered in the cloud, no image service) |

## Order of work for the Alpha

1. **Specs first.** Design writes #3, #4, #6 and #7 before the matching build work; #5, #8 and #16 follow.
2. **Floor and feel.** World & Levels builds the test floor (#9) while Gameplay builds movement (#10) and the basic attack (#11) against their specs.
3. **Something to hit.** World & Levels adds the dummy and chaser (#12); QA's harness (#13) measures time to kill and damage taken.
4. **Make it satisfying.** Art adds hit effects and Audio adds layered hit sounds on Gameplay's signals, on the same frame; Design tunes numbers from QA's playtest reports.
5. **Round out.** Starter skills, life and regeneration, loot and XP, HUD, then local saves.
6. **Alpha build.** QA makes a Windows build; M plays it on the test floor.

## Sub-agent rules

- Every run is a swarm: 3 to 5 independent pieces, one sub-agent each, started together. Sub-agents that edit files each work in their own git worktree and never edit the same file.
- Finish before starting. If an earlier run of the same task is still working, the two split the work by issue and file; if two are, the new run ends at once.
- The cloud machine has 4 cores and 15 GB: at most two Godot or Blender jobs at a time, and the import and the full test run go alone.
- A sub-agent does one job and returns a short summary; the department agent opens the PR and writes the status comment.
- Sub-agents follow the same rules as their department: stay in its folders, never merge, never weaken tests, keep everything original.
- `producer-technical-translator` may be called by the project coordinator, the Producer or a director on any new request from M; its restatement travels with the work to the department.
- Reviews (`design-spec-reviewer`, `qa-pr-reviewer`, `qa-security-reviewer`, `game-director-reviewer`, `technical-director-reviewer`) only comment; they never approve or merge.
