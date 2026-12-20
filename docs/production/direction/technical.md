# Technical direction

Owner: Technical Director. This page is the engineering standard for the current priority, which is character animation and motion (M, 2026-12-19), held to the [quality bar](../quality-bar.md). Departments cite it in their PRs. Where it disagrees with M, M wins. Last updated 2026-12-20.

Numbers marked **PLACEHOLDER** are starting allocations. They are replaced with measured ones once the test floor can be profiled on the minimum-spec PC (see "How we measure").

## 1. Target and frame budget

**Target (M decided 2026-12-20, issue #86):** an RTX 2060-class GPU with 16 GB RAM must hold 60 fps at 1080p with a screen full of mobs. We judge smoothness by the **worst** frame times, not the average fps, because players feel hitches more than averages ([directors.md](../directors.md#sources), principle 4).

- **Frame budget:** 16.7 ms for every frame, judged on the 99th-percentile and the worst frame over a 60 s capture of the test floor's busiest scene. The first spawn, the first hit and the first effect count as frames like any other: shaders and pools are warmed during loading.
- **Per-department split of the 16.7 ms (PLACEHOLDER, CPU main thread and GPU are budgeted separately):**

| Area | CPU (ms) | GPU (ms) | Notes |
| --- | --- | --- | --- |
| Gameplay logic and physics | 3.0 | - | Fixed tick (60 Hz now, 120 Hz under #85). Combat code stays O(mobs). |
| Animation (AnimationTree, skeleton modifiers, IK) | 2.5 | 1.0 | Skinning runs on the GPU. One AnimationTree per character, and off-screen mobs drop to a cheaper update. |
| Rendering (draw submission, culling, lighting, painterly shading) | 3.0 | 9.5 | Forward+ renderer. Shadows from one sun plus a few short-range lights. |
| VFX (particles, decals, trails) | 1.0 | 2.5 | GPU particles, pooled. No per-hit allocations. |
| Audio | 0.5 | - | Pooled voices with a voice cap. |
| UI | 0.5 | 0.5 | |
| **Headroom** | 6.2 | 3.2 | Absorbs spikes and Windows background load. Never spent on purpose. |

Any PR that adds something visible states its cost against this table (quality bar 5). A PR that pushes an area over its line needs a Technical Director verdict before it goes to M.

## 2. Input and feel (hard rules)

- **Input matches output on the next frame** (issue #35). An attack or dodge pressed on tick *n* changes game state on tick *n*, and the rendered pose on the next frame visibly differs from the pose before the press. A crossfade into an attack is allowed, but it must be short enough that this still holds, and a test asserts it.
- **0 ms hit-stop** (M, 2026-12-18). Impact comes from the target's flinch, a flash and sound, never from pausing time.
- **Game state drives animation, never the other way round.** Movement and hit timing come from data (`AttackData` owns windup, contact and recovery; specs 0002 and 0004 §5a). Clips are retimed to the data, at play rates between 0.75 and 1.5. Root motion is off: locomotion clips play at `velocity / native_speed`, where `native_speed` is written by `tools/animation/retarget.py`.

## 3. Characters, skeleton and asset budgets

**One skeleton.** Every humanoid shares the **56 core bones** by name. Extra bones (half joints, cloth chains, finger detail) are add-ons that hang off the core bones and are never renamed. Measured today:

| Asset | Joints | Triangles | Textures |
| --- | --- | --- | --- |
| Class kits (`assets/characters/*.glb`, PR 32 head) | 88 | 26.9k to 28.9k | 6 per kit, mostly 2048² |
| Castaway hero (`castaway_mocap_clips.glb`, 18:00) | 94 | 106.9k (hair about 50k) | 7 |
| Sluagh test mob | 56 | 27.8k | none |

**Budgets (PLACEHOLDER until profiled):**
- **Hero:** 60k triangles at LOD0, hair included. The castaway is at 107k, so Art owes a hair LOD or card reduction before alpha.
- **Common mob:** 10k triangles at LOD0, with 2 more LODs at about 50% and 25%. One 2048² texture set per family, shared across the family. A screen full of mobs (about 40) then costs roughly 0.4M skinned triangles.
- **Elite or boss:** 40k triangles at LOD0.
- **Weapons and gear:** 3k triangles per weapon, 1024² textures. Gear pieces skin to the core bones only.

## 4. Import path (source to Godot)

Every step is a script under `tools/`, tested and run in CI. Nobody exports by hand ([charter principle 2](../../departments/technical-director.md)).

1. **Source motion:** open libraries only (Quaternius UAL CC0, 100STYLE CC BY 4.0, CMU), fetched by `tools/animation/fetch_sources.sh` and recorded in `assets/animation/SOURCES.md`. No recordings (M, 2026-12-19).
2. **Retarget:** `tools/animation/retarget.py` takes the clips onto the castaway body. Mocap clips need **one** retarget path to the class kits; today PR 32's `docs/art/blender/animate.py` is a second, untested path (issue #99).
3. **Holds and keyed actions:** `carry.py`, `key_*.py` and `half_joints.py`.
4. **Checks (each must fail the build):** `hold_checks.py` (plain numpy, reads glb), `clip_checks.py` and `clip_clearance.py` (Blender's `bpy` wheel, which installs into a venv in about 2 minutes), and the foot-plant metrics in `motion_metrics.py`. They run on the castaway clips **and** on the exported kit glbs.
5. **Export:** glb (Git LFS) with the `.import` settings committed. Godot imports the glb headless in CI (`tools/ci/run_tests.sh`).

## 5. How we use Godot's animation and skeleton systems

- **AnimationTree** per character (issue #57): a locomotion blend space driven by speed, one-shot attacks driven by `AttackData`, and dodges. Physics interpolation is on, so the 60 Hz state renders smoothly at any refresh rate.
- **Skeleton modifiers run after the animation.** Godot 4.6+ has `TwoBoneIK3D`, `ChainIK3D`, `FABRIK3D`, `CCDIK3D` and `JacobianIK3D` on top of `SkeletonModifier3D` ([Godot blog, "Inverse kinematics returns to Godot 4.6"](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/); [TwoBoneIK3D reference](https://docs.godotengine.org/en/4.6/classes/class_twoboneik3d.html)). We use only `TwoBoneIK3D`, because it is deterministic and cheap. We use it for:
  - **Hand IK on weapon grip points.** Every weapon carries a grip marker per hand (`Grip_<weapon>`, and `LeftGrip_<weapon>` for the off hand), kept up to date by `carry.py`. On a two-handed weapon the off hand's `TwoBoneIK3D` targets that marker at weight 1 in every state except a dodge that lets go. This is a runtime safety net. The baked clip must already hold the hand within 2 cm, so the IK only corrects retarget and blend drift, never a wrong clip.
  - **Foot plant on slopes** later, once World builds uneven ground.
  - If deterministic IK makes a joint snap, smooth it with `LimitAngularVelocityModifier3D`. Never smooth it by delaying input.
- **Joint limits** live in one data file per skeleton. The tools and any runtime IK both read it. Today three sets disagree (`carry.py`, `clip_checks.py` and `weapon-handling.md`); see the director review on PR 54.
- **Grip measurement standard:** palm skin (or the midpoint of the Hand and MiddleProximal joints, stated) to the nearest point on the weapon's **mesh surface**, every frame, limit 2 cm. Distances to vertices or bounding boxes give false readings: the sparth's haft has no vertices along most of its length.

## 6. How we measure

- **Frame times:** Godot's `--print-fps` is not enough. Use the Monitor singleton (`Performance.TIME_PROCESS`, `TIME_PHYSICS_PROCESS`) and the GPU frame time from `RenderingServer`, written per frame to CSV over 60 s of the busiest test-floor scene. Report p50, p99 and the worst frame. Cloud runs have no GPU, so CPU timings come from CI and GPU timings from M's PC after 2026-12-28 (it reads high against the 2060 target, so scale by a published 3080 Ti to 2060 ratio until a 2060-class number exists).
- **Animation data:** the checks in section 4, with output pasted into each animation PR.
- **Input latency:** the tick-level tests from spec 0001/0002 (`ceil(t*hz - 0.001)` ticks), at 60 and 120 Hz.
