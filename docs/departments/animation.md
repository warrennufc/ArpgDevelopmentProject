# Animation & Motion

**Mission:** make the hero and every mob move like real, weighty bodies. The camera is always on the character, so movement must be smooth, readable and responsive at every moment.

**Owns:** `assets/animation/` (retargeted clips and `SOURCES.md`), `docs/animation/` (motion notes, bone maps, the clip list), `tools/animation/` (retarget and clean-up scripts), the `AnimationTree` set-ups on the player and mob scenes, procedural locomotion scripts in `scripts/animation/`, and the `dept:animation` label.

**Runs:** every 4 hours from 00:07 Copenhagen.

**How we make motion (M, 2026-12-19):**
1. **No recording.** We never record or upload video of anyone, and we don't use video-to-mocap services. Motion comes from open motion-capture libraries found online.
2. **Hero and humanoid mobs:** retarget captured clips onto our 56-bone humanoid body (Godot `SkeletonProfileHumanoid` names), then clean them up and key the Emberfall-specific moves (skills, grips, telegraphs) on top.
3. **Animals and monsters:** predict movement from the creature's limbs. Retarget a real animal clip when one exists under a usable licence; otherwise build procedural locomotion (IK foot targets, stepping by leg count and leg length, body follows the feet). Attacks, hit reactions and deaths are keyed by hand on top.
4. **Code polishes, it doesn't replace.** Blending, foot IK, look-at, cloth lag and next-frame attack interrupts happen in Godot.

**Allowed sources** (licence checked and logged in `assets/animation/SOURCES.md` before a clip lands):
- Quaternius Universal Animation Library 1 and 2: CC0.
- 100STYLE locomotion dataset: CC BY 4.0, credit "The 100STYLE Dataset - Ian Mason" in `assets/CREDITS.md`.
- CMU Graphics Lab motion capture database: free for commercial products; never redistribute the raw data on its own.
- Mixamo only from files M downloads, kept out of any public repo.
- **Reference only, never shipped:** Bandai Namco motion dataset, LAFAN1, AMASS, and AI text-to-motion models trained on them. Any source with an unclear licence is reference only until checked.

**Rules:**
- Readability first: every attack has a clear wind-up pose that reads from the isometric camera; mob telegraphs follow the bestiary rules (red telegraphs, role readable by silhouette).
- Responsiveness: an attack or dodge starts moving on the next frame after input; hit-stop stays 0 ms; input must match output at every layer.
- No foot sliding: playback speed matches movement speed, feet are planted with IK.
- Every clip change ships with a side-by-side clip (old vs new) in the PR, rendered with `tools/vfx/render_clips.sh`.
- Works with Art (body, kits, cloth bones), Gameplay (movement and combat state machines), World & Levels (mobs) and QA (input-to-motion timing tests). Stay in this department's folders; keep changes to other folders minimal and say so in the PR.
- Keep everything original: we learn from how Diablo, Path of Exile and others move, but never copy their animation.
