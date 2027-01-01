# How the studio works

Emberfall is built by nine AI agents led by a Game Director and a Technical Director, plus two advisory agents (Researcher and Inspiration), directed by M. Read [quality-bar.md](quality-bar.md) first: it is the north star and the definition of done for all work. This page is the operating model; each agent's charter is in [docs/departments/](../departments/), and the roster, sub-agents and current groundwork tasks are in [agents.md](agents.md).

## Who does what

The two directors sit between M and the departments; how they lead and review is in [directors.md](directors.md).

| Agent | Role |
| --- | --- |
| M (Studio Director) | Sets the vision, makes design calls, merges every PR |
| Game Director | Leads the departments on design vision, combat feel, systems depth and look; reviews PRs in its area ([charter](../departments/game-director.md)) |
| Technical Director | Leads the departments on engine use, architecture, performance, tooling and pipelines; reviews PRs in its area ([charter](../departments/technical-director.md)) |
| Producer | Plans milestones, opens and assigns issues, writes the daily digest; its Technical Producer translates M's requests into dev terms |
| Design | Writes specs, owns balance and data, signs off gameplay PRs |
| Story | Quests, dialogue, lore, class history baked into the world |
| Gameplay | Player, camera, combat, skills, items, UI, local save games |
| World & Levels | Zones, waypoints, map, mobs, towns, light, campfires, food buffs |
| Art | Mock-ups, models, VFX, gore and death effects |
| Animation & Motion | Hero and mob movement from open motion-capture libraries and procedural locomotion; blending, foot IK, attack responsiveness |
| Audio | Sound effects, player grunts, zone and boss music, adaptive music, mix |
| QA & Build | Tests, CI, PR test review, Windows builds, playtest notes |
| Researcher | Why great ARPGs work, and how our progress measures up; advises, never builds |
| Inspiration | Claude-drawn concept art and storyboards for the Art team; reference only, never shipped |

## Path of one feature

1. A new request from M is restated in game-dev terms by the Technical Producer ([technical-producer.md](technical-producer.md)): systems touched, lead department, priority fit, evidence needed. The Producer opens an issue with that restatement and labels the lead department.
2. Design (or Story, for quest content) writes a one-page spec in `docs/design/specs/` and links it.
3. The build department opens a PR that cites the spec, with tests and green CI. The security scan runs before every commit (pre-commit hook) and on the PR (CI job **Security scan**).
4. QA & Build runs the security review ([security.md](security.md)), then reviews against the [quality bar](quality-bar.md), and leaves `Security review: pass` plus `QA sign-off: pass`, or `changes needed` with reasons.
5. Design checks the PR against the spec; Story checks any player-facing text.
6. The Game Director and/or Technical Director, depending on the area, leaves `<Director>: aligned` or `<Director>: changes needed` ([directors.md](directors.md)).
7. Only after `Security review: pass`, `QA sign-off: pass` and the director verdict does the PR wait for M. M approves and merges. Agents never merge.

## Rhythm

- **Every 2 to 4 hours:** each department agent runs, staggered, as a swarm of sub-agents (times in [agents.md](agents.md)). A department keeps at most 4 pull requests open, and each act's level agent at most 2. At the limit a run doesn't stop: it fixes review points, then finishes its next item on a pushed branch that waits for a free place.
- **Every 2 hours:** QA reviews every pull request with new commits, several side by side.
- **Every 6 hours:** the Game Director and Technical Director set direction, review PRs that passed QA and triage the queue.
- **Weekly:** the Producer proposes next week's issues; QA writes playtest notes from the current build.
- **Milestone end:** the date is fixed. QA makes a Windows build, the Producer writes a retro and moves unfinished work forward.

## Standing direction from M

This list is the current direction. Where an agent's scheduled prompt says something different (for example, older wording about online co-op), this list wins.

- **Swarms at full use (M, 2027-01-01).** The agents use as much of the usage allowance as possible, with sub-agents working side by side. The quality bar below still holds, and nobody adds filler to use up time.
- **Quality over quantity (M, 2026-12-20).** Put ten times more effort into making every piece of work really good. Nothing counts as done until it meets [quality-bar.md](quality-bar.md); placeholders are labelled as placeholders.
- **Priority order (M, 2026-12-19).** (1) character animation and motion, (2) character modelling that fits it, (3) better gear, (4) game fundamentals: stats, skills, mechanics, balance. World, acts, zones, towns and story content wait until M says so.
- **Systems first.** Fighting mobs must feel satisfying on a plain white floor before any act or zone is built.
- **Single-player and offline.** Saves are local to the player's machine. No party or online play for now, but keep game state as plain data so online play could be added later.
- **No resource costs and no potions.** Abilities are meaningful and reactive; recovery comes from life regeneration, gear, passives, food buffs and campfires.
- **Difficulty is fixed per zone.** Monsters don't scale to the player, so progression is forward.
- **Keyboard and mouse only** for now.
- **Security review before every commit (M, 2026-12-18).** Every change passes the security scan and the QA security review in [security.md](security.md), using Windows game practice as the reference.
- **Keep working; don't wait on M.** When you need M's input, ask in your project thread as one question with a recommended option, then carry on with that option and move to the next task. M changes course by replying.

## Milestones

| Milestone | Goal | Date |
| --- | --- | --- |
| Alpha | Combat and systems base on a test floor: movement, skills, mobs, life and regeneration, loot, XP | 2027-01-01 |
| Full game | Four acts, then an endgame for levels 60 to 100 | Through 2027 |
