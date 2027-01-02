# North star and quality bar

Every agent reads this page at the start of every run. It says where Emberfall is going and what "done" means. Where an older prompt, charter or issue asks for less, this page wins. Only M's own newer words beat it.

M, 2026-12-20: "I would like us to put 10 times more effort into making sure that everything that we make is really, really good."

## North star

Emberfall ships as a **finished, high-quality product**, not a prototype. It is a grim, single-player, offline isometric action RPG set on a drowned Irish/Celtic coast (Dorcha). There are three classes (Warrior, Ranger, Mage) and four acts on one linear story, about ten hours long. A player should feel it is made with the same care as the best of the genre:

- **Motion:** characters move like real, weighty bodies, as smooth as Diablo III. This comes from mocap retargeted onto our one skeleton. There is no foot sliding, no popping and no stiff, code-keyed limbs.
- **Bodies and gear:** one realistic universal body. Gear, cloth and hair hang and move naturally, and nothing clips through the body.
- **Look:** a stylised painterly finish on a grim palette, with Torchlight-style lighting. Every action reads clearly from the isometric game camera.
- **Combat feel:** input matches output on the next frame at every layer, with 0 ms hit-stop. Impact comes from flinch, flash, knockback, sound and ichor.
- **Systems:** stats, skills and balance are written down with numbers, tested, and easy to reason about.

The goal is to **learn principles** from Diablo, Path of Exile, Grim Dawn and Torchlight and never copy them. Everything we make is original.

## What we work on, in order

This is M's order from 2026-12-19. World, acts, zones, towns and story content wait until M says so.

1. Character animation and motion (top priority).
2. Character modelling that fits those animations.
3. Better gear: armour and weapons rigged on the one body.
4. Game fundamentals: stats, spells and skills, core mechanics, the vision for each, and a balancing direction.

Doing one item really well beats starting three. A run can be spent entirely on polishing one clip, one joint or one spec. That is a good run. A swarm follows the same rule: its 3 to 5 sub-agents may all work on parts of one item, and every piece must meet this page before it goes into a pull request.

## The quality bar: definition of done

A piece of work is **done** only when all six of these are true. If any one is missing, the work is still in progress, and it is reported as in progress.

### 1. Reference first

Before you build, write down what "good" looks like:

- At least two concrete references. These can be the art direction board, M's decisions in project memory, an approved earlier clip, real-world motion data, or principles from a shipped game, described in words.
- The specific qualities you are matching (for example "heel strike plants and stays planted", "shoulder holds shape at 120° raise").

Put both in the PR body.

### 2. Self-review against the references, at least twice

- View the result the way the player will: at the isometric game camera, at game speed. Then view it close up and in slow motion.
- Compare it side by side with the references. Write an honest critique that lists **at least three flaws you found**, then fix them and look again.
- Do at least two review-and-fix passes before you open a PR. Use your department's reviewer sub-agent (for example `animation-motion-reviewer`, `design-spec-reviewer`, `qa-pr-reviewer`) for one of them.
- Open the PR only when you would be happy for M to see it as the finished thing. If you would not, keep working, or report honestly what is still wrong.

### 3. Before/after evidence

- **Anything visible** (a clip, model, gear, VFX, UI) needs a side-by-side of old vs new at the game camera, plus a close-up and slow motion for motion. Copy it to the project files (Animation and VFX under `vfx/`, Art under `art/`) and link it in the PR.
- **Anything you can hear** needs a before/after audio render with the matching clip.
- **Logic** needs tests that fail before the change and pass after it, plus the numbers (frame timings, damage tables, speeds) shown in the PR.
- **Specs** need worked examples with real numbers and acceptance criteria a tester can check.

### 4. Department bar met

Meet the bar for your department in the table below. Write in the PR body how you checked each line.

### 5. Security review and QA sign-off before M's queue

- Every commit passes the security scan (`tools/ci/security_scan.py`, run by the pre-commit hook, `run_tests.sh` and the CI job **Security scan**). Every PR gets a security review against [security.md](security.md): QA's comment says **`Security review: pass`** or **`Security review: changes needed`**. No `QA sign-off: pass` without `Security review: pass`.
- QA & Build reviews every PR against this page and the department bar. Then it leaves a comment that starts with **`QA sign-off: pass`** or **`QA sign-off: changes needed`**, followed by the reasons.
- Gameplay and data PRs also need Design's spec check.
- `QA sign-off: pass` is the first gate, not the last: the PR then needs its director verdict(s) below before it is ready for M. Until QA passes, the PR body says `QA sign-off: pending`. Fix every "changes needed" point before asking again.
- After QA's pass, the Game Director and/or Technical Director (by area, see [directors.md](directors.md)) leaves `<Director>: aligned` or `<Director>: changes needed`. Animation PRs need a verdict from **both** directors, checked against [director-animation-review.md](director-animation-review.md). The PR waits for M only after both QA's pass and the director verdict(s). **While the director agents are not running** (their scheduled tasks are switched off), QA's pass, with `Security review: pass`, is enough, and the PR body says `Director review: not running`.
- Nobody merges except M. Agents never approve or merge, and never push to `main`.

### 6. No placeholder work shipped as done

- A placeholder is anything you know falls short of the north star, such as temporary timings, stand-in meshes, a missing clip or a hard-coded number.
- Placeholders are allowed only when they are **labelled**: `PLACEHOLDER` in the PR title or body and in a code or asset comment, with a linked issue that tracks the real version.
- Never describe placeholder work as finished, "good enough" or "done" in a PR, comment or digest.
- Report what is still wrong, plainly. A short list of honest known gaps is better than a confident summary.

## Department bars

| Department | The bar |
| --- | --- |
| Animation & Motion | Mocap-based (licensed open sources only), never code-keyed limbs. Feet plant with no sliding at walk or run speed. Weight shifts, with anticipation and follow-through. No pops between blends. Attacks and dodges move on the next frame. Contact frames are marked as events. Cloth and hair settle naturally. Every weapon grip and carry looks like a real person holding a real weight. |
| Art | It reads at the isometric camera (silhouette check). Joints deform cleanly at extreme poses (shoulder, hip, knee, elbow, wrist), checked with the real mocap clips. No stretching, pinching or clipping. Painterly finish within the palette rules (orange only for ember and fire). The poly and texture budget is stated. |
| Gameplay | Input matches output on the next frame, with 0 ms hit-stop (issue #35). Steady 60 fps on the test floor. Every rule is unit tested. Tunables live in data, not code. It follows a Design spec. |
| Design | Every spec has numbers, worked examples, acceptance criteria a tester can check, and references to M's decisions. Balance claims come with a table or simulation. New ideas are marked PROPOSED until M decides. |
| Audio | Sounds are triggered by animation events within one frame. At least three variations per repeated sound. Loudness is normalised to the mix target. Sources are licensed and credited. |
| QA & Build | Enforces this page and [security.md](security.md): one review comment per PR with a security line and a sign-off line, tests for every logic change, CI green. Never skips or weakens a test. Checks before/after evidence exists and matches the claim. |
| Game Director, Technical Director | Every verdict names the principle, quality-bar line or M decision behind it. Direction notes carry references and numbers. They never pass work their own principles would reject, and never speak as a real person. |
| Producer | Issues are small and match the priority order, each with a "done means" line taken from this page. The digest reports honest status, including what is still placeholder. |
| Inspiration, Researcher | Concept art is checked against real-world reference and fixed where it reads as fake. Research notes cite sources and give a principle, never a copy. |
| World & Levels, Story | On hold except for support work another department asks for. The same bar applies to that work. |

## PR body checklist

Add this to every PR (it is also in the PR template):

```
## Quality bar (docs/production/quality-bar.md)
- References: <two or more, and the qualities matched>
- Self-review passes: <n>; flaws found and fixed: <list>
- Before/after evidence: <links>
- Department bar: <how each line was checked>
- Placeholders: none | PLACEHOLDER: <what> (issue #)
- Security review: pending
- QA sign-off: pending
- Director review: pending
```
