# Combat-feel playtest checklist

A repeatable playtest for the white test floor, so "does fighting feel good?" gets the same questions and the same pass marks every time. Issue #19. Direction approved by M on 2026-12-18: systems and combat must feel satisfying on a plain floor before any zone is built.

**When:** on every PR that changes how combat plays or sounds (paste the results table into the PR), and weekly on the current build (write `docs/qa/playtest-YYYY-MM-DD.md`).
**Who:** at least one tester who did not build the change. A check that needs a "fresh" tester (marked *fresh*) needs someone who has not played that class or sound set in the last day.
**Time:** about 35 minutes for the full run; the PR quick pass (marked ★) takes about 10.

## Setup

1. Run the current build of the main scene, windowed at 1920×1080, 60 fps, sound at a normal level on headphones.
2. Use the white test floor with the training dummy and the chaser (#12). No art beyond the placeholder capsules unless the check says so.
3. Note the commit hash, class, and any debug options in the results table.
4. Keyboard and mouse only.

## 1. Blank-floor test

The class has to be recognisable from how it feels, not from how it looks.

| # | Check | Pass when |
| --- | --- | --- |
| 1.1 ★ | **Name the class.** All three classes use the same placeholder body and no class VFX. A *fresh* tester plays each for 2 minutes in a random order and names it. | 3 of 3 named correctly. 2 of 3 is a warning; under 2 fails. |
| 1.2 | **Keep fighting.** Fight the chaser for 5 minutes, then answer: "Do you want to keep going?" (yes / unsure / no) and "What made you want to stop?" | "Yes". "Unsure" is a warning; write down the reason either way. |
| 1.3 ★ | **No dead input.** During the 5 minutes, note any press that did nothing, fired late, or fired twice. | None noticed. Any one is logged as a bug for Gameplay with the steps. |

## 2. Mastery target

A skilled player should clearly beat someone who only holds left click, so skills and the dodge are worth learning.

Set encounter: start at full life in the middle of the floor; the chaser spawns 8 m away; fight until it dies. Do 3 runs of each style and use the median.

- **Basic:** hold left click on the chaser. No skills, no dodge, no repositioning except what click-to-attack does.
- **Skilled:** use the class's skills and dodge as well as you can.

| # | Check | Pass when |
| --- | --- | --- |
| 2.1 | **Clear time.** `speedup = 1 − skilled_time / basic_time` | ≥ 0.40 (about 40% faster). 0.30 to 0.39 is a warning. |
| 2.2 | **Damage taken.** `saved = 1 − skilled_damage / basic_damage` | ≥ 0.60 (about 60% less damage). 0.45 to 0.59 is a warning. |
| 2.3 | **Basic still works.** The basic run kills the chaser. | Kills it without dying. If it can't, the encounter is too hard for a test of mastery; report to Design. |

If a result misses by a lot, it is a Design balance note, not a bug. Read the times from the debug HUD; once the combat harness (#31) covers the class, add its simulated numbers next to the played ones.

## 3. Sound

| # | Check | Pass when |
| --- | --- | --- |
| 3.1 ★ | **Sound off, then on.** Fight the chaser for 2 minutes with sound muted, then 2 minutes with it on. | Muted still feels good (flinch, flash, numbers carry it), and with sound it is clearly better. Write one line on what sound adds. |
| 3.2 | **Name the damage type, eyes closed.** Someone else hits the dummy with a random mix of the damage types in the build (for example physical, fire, cold). The tester listens only. | At least 80% named correctly over 10 hits. |
| 3.3 | **Nothing grates.** 10 minutes of continuous fighting. | No sound the tester wants to turn off, and no sound heard twice in a row with the same variant. Name any offender. |

## 4. Input matches output

M, 2026-12-18: "Input needs to match output at every layer." The automated checks are in #34 and #35; this is the eyes-and-ears pass.

| # | Check | Pass when |
| --- | --- | --- |
| 4.1 ★ | **No hit-stop.** Watch the hero, the target and a second mob during heavy hits and crits. | Nothing freezes or pauses on impact, ever (hit-stop is 0 ms). |
| 4.2 ★ | **Same moment.** On a hit, the flinch, flash, sound and damage number all land together with the contact frame of the swing. | No visible or audible offset. |
| 4.3 | **Buffered input.** Press a skill during another skill's recovery. | It fires on the first legal frame; it never gets lost and never fires twice. |
| 4.4 | **Movement.** The 2-minute movement check from [spec 0001](../design/specs/0001-movement-and-camera.md): figure eight with WASD, then click to move; one-frame tap; full-speed reverse. | Steps, doesn't slide; pivots, doesn't arc; the hero stays in the camera's inner third. |

## Results template

Copy this into the PR or the weekly report. Mark each row pass, warn, fail, or n/a (feature not in the build yet).

```markdown
### Playtest: <date>, commit <hash>, tester <name/agent>, fresh: <yes/no>

| Check | Result | Notes |
| --- | --- | --- |
| 1.1 Name the class | | |
| 1.2 Keep fighting | | |
| 1.3 No dead input | | |
| 2.1 Clear time (speedup) | | basic _ s, skilled _ s |
| 2.2 Damage taken (saved) | | basic _, skilled _ |
| 2.3 Basic still works | | |
| 3.1 Sound off / on | | |
| 3.2 Damage type, eyes closed | | _ / 10 |
| 3.3 Nothing grates | | |
| 4.1 No hit-stop | | |
| 4.2 Same moment | | |
| 4.3 Buffered input | | |
| 4.4 Movement | | |

Bugs filed: #
Design notes: 
```

## What happens with a result

- **Fail** on 1.3, 4.1, 4.2 or 4.3: a bug for the owning department, with steps. QA adds an automated check when the fix lands.
- **Fail or warn** on 1.1, 1.2, 2.x or 3.x: a feel note for Design (and Audio for 3.x) in the weekly report, compared with last week's result.
- A check is never removed or loosened to make a build pass. Changing a pass mark needs Design's sign-off and M's merge.

## Not yet testable

Until these land, mark the rows n/a: classes and skills (1.1, 2.x, 4.3; #4, #5), the chaser (#12), damage types and hit sounds (3.2, 3.3; Audio), skill FX (4.1, 4.2; #32).
