# Technical direction

Owner: Technical Director. This page is the engineering standard for the current priority, which is character animation and motion (M, 2026-12-19), held to the [quality bar](../quality-bar.md). Departments cite it in their PRs. Where it disagrees with M, M wins. Last updated 2026-12-30.

**Current scope (M):** the stand, walk and run holds for every weapon are approved (2026-12-26) and on `main`. Skills are rebuilt one at a time on those holds. Every swing, shot, cast and dodge clip on `main` is PLACEHOLDER until its skill is rebuilt (#55, #195). Section 5's one-shot attacks are the target for that work, not a reason to ship the old attack clips, and the hand-IK rules apply to the holds first.

Numbers marked **PLACEHOLDER** are starting allocations. They are replaced with measured ones once the test floor can be profiled on the minimum-spec PC (see "How we measure"), tracked in #242.

## 1. Target and frame budget

**Target (M decided 2026-12-20, issue #86):** an RTX 2060-class GPU with 16 GB RAM must hold 60 fps at 1080p with a screen full of mobs. We judge smoothness by the **worst** frame times, not the average fps, because players feel hitches more than averages ([Technical Director charter](../../departments/technical-director.md), principle 4).

- **Frame budget:** 16.7 ms for every frame. Over a 60 s capture of the busiest scene, a build passes when:
  - p99 frame time ≤ 16.7 ms;
  - 1% low ≥ 50 fps, so the slowest 1% of frames average ≤ 20 ms (M kept this from spec 0003 when deciding #86);
  - the worst single frame ≤ 33.3 ms (PLACEHOLDER, #242).
- **Busiest scene:** the test floor with 40 common mobs on screen plus the hero, skills and hit effects firing. This is the "screen full of mobs" from #86. If Design defines a different count, use Design's. The first spawn, the first hit and the first effect count as frames like any other: shaders and pools are warmed during loading.
- **Per-department split of the 16.7 ms (PLACEHOLDER, #242; CPU main thread and GPU are budgeted separately):**

| Area | CPU (ms) | GPU (ms) | Notes |
| --- | --- | --- | --- |
| Gameplay logic and physics | 3.0 | - | Fixed tick at 120 Hz (`project.godot`, #85). Combat code stays O(mobs). |
| Animation (AnimationTree, skeleton modifiers, IK) | 2.5 | 1.0 | Skinning runs on the GPU. One AnimationTree per character, and off-screen mobs drop to a cheaper update. |
| Rendering (draw submission, culling, lighting, painterly shading) | 3.0 | 9.5 | Forward+ renderer. Shadows from one sun plus a few short-range lights. |
| VFX (particles, decals, trails) | 1.0 | 2.5 | GPU particles, pooled. No per-hit allocations. |
| Audio | 0.5 | - | Pooled voices with a voice cap. |
| UI | 0.5 | 0.5 | |
| **Headroom** | 6.2 | 3.2 | Absorbs spikes and Windows background load. Never spent on purpose. |

Any PR that adds something visible states its cost against this table (quality bar 5). A PR that pushes an area over its line needs a Technical Director verdict before it goes to M.

## 2. Input and feel (hard rules)

- **Input matches output on the next frame** (issue #35). An attack or dodge pressed on tick *n* changes game state on tick *n*, and the pose on the next frame visibly differs from the pose before the press. A crossfade into an attack is allowed, but it must be short enough that this still holds, and a test asserts it.
- **With physics interpolation on** (`project.godot`), node transforms are drawn between ticks *n-1* and *n*, so the drawn root can trail game state by up to one tick (8.3 ms at 120 Hz). That is inside the rule. The next-frame test therefore asserts on game state and the skeleton pose after tick *n*, not on the interpolated node transform. Its threshold: at least one hand or weapon bone moves ≥ 1 cm, or turns ≥ 2°, compared with the pose before the press.
- **0 ms hit-stop** (M, 2026-12-18). Impact comes from the target's flinch, a flash and sound, never from pausing time.
- **Game state drives animation, never the other way round.** Movement and hit timing come from data (`AttackData` owns windup, contact and recovery; specs 0002 and 0004 §5a). Clips are retimed to the data, at play rates between 0.75 and 1.5. Root motion is off: locomotion clips play at `velocity / native_speed`, where `native_speed` is written by `tools/animation/retarget.py`.

## 3. Characters, skeleton and asset budgets

**One skeleton.** Every humanoid shares the **56 core bones** by name. Extra bones (half joints, cloth chains, finger detail) are add-ons that hang off the core bones and are never renamed. Measured today:

| Asset | Joints | Triangles | Textures |
| --- | --- | --- | --- |
| Class kits (`assets/characters/*.glb`, measured on PR 32 on 2026-12-20) | 88 | 26.9k to 28.9k | 6 per kit, mostly 2048² |
| Castaway hero (`castaway_mocap_clips.glb`, 2026-12-20 18:00) | 94 | 106.9k (hair about 50k) | 7 |
| Sluagh test mob | 56 | 27.8k | none |

**Budgets (PLACEHOLDER until profiled, #242):**
- **Hero:** 25k triangles drawn at the game camera at 1080p. The model itself may be finer: M wants his detail kept (2026-12-20). Godot's automatic levels of detail already draw the 105k soldier as 15.8k there (measured 2026-12-29), so Art owes no hair reduction. Skinning still moves every vertex of the full model; its cost is part of #242.
- **Common mob:** 10k triangles at LOD0, with 2 more LODs at about 50% and 25%. A screen full of mobs (about 40) then costs roughly 0.4M skinned triangles.
- **Elites, bosses and all mob textures:** the sizes in Art's [detail budget](../../art/performance-budget.md#detail-budget-proposal) (elite up to 20k triangles, act boss up to 60k). They count towards the fight limit below, their lamp shadows included; a fight with a boss has not been measured yet (#362).
- **Weapons and gear:** 3k triangles per weapon, 1024² textures. Gear pieces skin to the core bones only.

**Zones: what a view may draw (PLACEHOLDER until profiled, #242).** Triangles and draw calls, shadow passes included, at the heaviest view and at 1920x1080.

| | Triangles | Draw calls |
| --- | --- | --- |
| The zone alone, nothing moving (`zone_load.gd` measures this today) | 1.4 million | 1,100 |
| The zone in a fight: the hero and 40 mobs of 10k, all moving | 2.5 million | 1,500 |

A lamp keeps its shadow picture for as long as nothing near it moves. Once a character moves in its light, it draws everything it lights again, the walls and props included, on every frame. So the first row can pass while the second fails. Counting the second row is #362. Measured 2026-12-29 with all open zone PRs joined, 40 plain stand-ins of 10k each, no levels of detail:

| Heaviest view | Alone | One moving 12-triangle box | Hero | Hero and 40 mobs | The same, lamps leave mobs out |
| --- | --- | --- | --- | --- | --- |
| Ember Mines, harvest hall (18 shadow lamps in the zone) | 1.05 M | 1.48 M | 1.51 M | 3.75 M | 2.25 M |
| Queen's Rath, first beacon | 0.65 M | 0.65 M | 0.68 M | 2.11 M | 1.48 M |

- **Zones with many shadow lamps need to rest nearer 1.2 million.** In the harvest hall the redrawn lamps add 0.43 million and 40 mobs about 0.75 million even with lamps leaving them out, so a zone like it resting at 1.4 million would reach about 2.6.
- **Common mobs are left out of lamp shadows** (`shadow_caster_mask`). Bruisers and bosses keep theirs, because their weight is part of the warning. The sun still draws everyone's. Under ground, where there is no sun, a soft dark spot under the feet can stand in (PROPOSED, for Art to look at). The hero keeps all his shadows.
- **Lamps leave out heavy goods and rock** that throw no shadow the player would miss, as Dunkeel and the Solasi quarter do.
- **Measure at 1920x1080.** Zone pieces cost the same at any size, but models with automatic levels of detail do not: the hero draws 8.1k triangles at 320x180 and 15.8k at 1080p.

## 4. Import path (source to Godot)

Every step is a script under `tools/` and must be tested and run in CI. Nobody exports by hand ([charter principle 2](../../departments/technical-director.md)).

1. **Source motion:** open libraries only (Quaternius UAL CC0, 100STYLE CC BY 4.0, CMU), fetched by `tools/animation/fetch_sources.sh` and recorded in `assets/animation/SOURCES.md`. No recordings (M, 2026-12-19).
2. **Retarget:** `tools/animation/retarget.py` takes the clips onto the castaway body. Mocap clips need **one** retarget path to the class kits. `docs/art/blender/animate.py` (from PR 32) is a second path (issue #99); folding the two together stays open.
3. **Holds and keyed actions:** `carry.py`, `open_elbows.py`, `straight_wrists.py`, `regrip.py`, `key_*.py`, then `docs/art/blender/half_joints.py` and `hand_bones.py` as the last steps.
4. **Checks (each must fail the build):** `hold_checks.py` and `clip_checks.py` (plain numpy, read a glb), `clip_clearance.py` (Blender's `bpy` wheel, which installs into a venv in about 2 minutes), and the foot-plant metrics in `motion_metrics.py`. They must run on the castaway clips **and** on the exported kit glbs.
   - **In CI today:** the plain-Python tool tests (`pytest tools/animation/tests`, job "Animation tool tests") and the Godot kit grip test (`tests/unit/test_weapon_grips.gd`, via `run_tests.sh`).
   - **Not yet in CI:** `clip_checks.py` over the kit glbs (the Python job does not download them) and the `bpy` checks. Both run when a clip is built, and their output goes in the PR. Adding them to CI is owed to QA & Build under #130.
5. **Export:** glb (Git LFS) with the `.import` settings committed. Godot imports the glb headless in CI (`tools/ci/run_tests.sh`).

## 5. How we use Godot's animation and skeleton systems

- **AnimationTree** per character (issue #57): a locomotion blend space driven by speed, one-shot attacks driven by `AttackData`, and dodges. Physics interpolation is on (`project.godot`), so the 120 Hz state renders smoothly at any refresh rate.
- **Skeleton modifiers run after the animation.** Godot 4.6+ has `TwoBoneIK3D`, `ChainIK3D`, `FABRIK3D`, `CCDIK3D` and `JacobianIK3D` on top of `SkeletonModifier3D` ([Godot blog, "Inverse kinematics returns to Godot 4.6"](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/); [TwoBoneIK3D reference](https://docs.godotengine.org/en/4.6/classes/class_twoboneik3d.html)). We use only `TwoBoneIK3D`, because it is deterministic and cheap. We use it for:
  - **Hand IK on weapon grip points.** Each hand has a socket bone (`LeftHandSocket`/`RightHandSocket`, added by `hand_bones.py`), and the kits key a grip bone per weapon hand (`<Bone>Grip`, from `animate.py`). On a two-handed weapon the off hand's `TwoBoneIK3D` targets that marker at weight 1 in every state except a dodge that lets go. This is a runtime safety net. The baked clip must already hold the hand within 2 cm, so the IK only corrects retarget and blend drift, never a wrong clip.
  - **Foot plant on slopes** later, once World builds uneven ground.
  - If deterministic IK makes a joint snap, smooth it with `LimitAngularVelocityModifier3D`. Never smooth it by delaying input.
- **Joint limits:** the target is one data file per skeleton that the tools and any runtime IK both read. For hands, wrists and collarbones that file is `tools/animation/joint_limits.json`, which the Python tools and the Godot grip test read; `tools/animation/joint_metrics.py` is the one definition of how each is measured. Knees, ankles and elbows still have theirs in the tools that check them.
  
  `carry.py`'s planner ranges are construction limits, not pass/fail limits. Putting the other joints in the file is tracked in #130.
- **Grip measurement standard:** the palm's skin (`joint_metrics.palm_point`: under the middle of the knuckles, 2.2 cm toward the wrist and 2.4 cm out of the palm) to the nearest point on the weapon's **mesh surface**, every frame, limit 2 cm. Distances to vertices or bounding boxes give false readings: the sparth's haft has no vertices along most of its length.

## 6. How we measure

- **Frame times:** Godot's `--print-fps` is not enough. Write one CSV row per frame over 60 s of the busiest scene, then report p50, p99, the 1% low and the worst frame.
  - **Whole frame:** the delta passed to `_process` (or `Performance.TIME_FPS`, sampled every frame). `Performance.TIME_PROCESS` and `TIME_PHYSICS_PROCESS` show only the script and physics part of the frame, so they are not the frame time.
  - **Render time:** turn on `RenderingServer.viewport_set_measure_render_time(vp, true)`, then read `viewport_get_measured_render_time_cpu(vp)` and `viewport_get_measured_render_time_gpu(vp)` each frame.
- **Hardware:** cloud runs have no GPU, so CPU timings come from CI and GPU timings from M's PC (RTX 3080 Ti) after 2026-12-28. Until a 2060-class run exists, M's PC must hold the GPU frame time at ≤ 6.7 ms p99. That assumes a 2060 is about 40% as fast as a 3080 Ti. The ratio is PLACEHOLDER: replace it with a sourced or measured one under #242.
- **Animation data:** the checks in section 4, with output pasted into each animation PR.
- **Input latency:** the tick-level tests from spec 0001/0002 (`ceil(t*hz - 0.001)` ticks), at 60 and 120 Hz.
