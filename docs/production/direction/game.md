# Game direction

Owner: Game Director ([charter](../../departments/game-director.md)). Updated 2026-12-21. Any idea here that M has not decided is marked PROPOSED. M's direction always wins.

## Current priority

**Natural weapon holds, then one skill at a time.** M set the order on 2026-12-19: (1) character animation and motion, (2) character modelling that fits it, (3) better gear, (4) game fundamentals. On 2026-12-21 (07:10 UK) M started level generation: the four Act agents now turn their inspiration packs into blockout zones. That work runs beside the animation work. It does not take priority over it, and it never touches player, combat or animation code. Story content stays on hold.

M narrowed the animation work on 2026-12-20 at 18:47 UK. Swings and skills are **paused**. Every weapon first gets a natural stand, walk and run hold, built to the hold rules M approved at 19:16 ([rules doc](https://claude.ai/artifact/W7zHzrVJiJyGv1KAHpXGgK)). M then approves the holds, and only after that is each skill built on its own, inside the same rules.

So, in order:
1. Holds for the two-handed axe, axe and targe, skeans, bow, wand and focus, and staff, in stand, walk and run (the weapon thread, PR 54's tools).
2. M reviews the holds.
3. Skills one at a time (PR 32 work resumes), each passing the [director animation review](../director-animation-review.md).

**Where the holds stand (21 Dec morning review).** Five of the six setups hold well at idle and in the run. The two-handed axe, the one M called out, still fails. PR 54 carries it diagonally and out at arm's length, with the top hand open. PR 32 carries it upright beside the body (round 5), and that is the closest match to M's note. The two PRs must build one pose: PR 32's round 5, recorded in the hold rules doc.

## What "good" looks like

A hold is good when someone who has never played sees a person carrying a real weapon of that weight, at the game camera and close up. Concretely:

- **M's approved look (2026-12-19):** the 100STYLE mocap retarget is the standard for all motion. Realistic body proportions, castaway rags, no stylised big hands.
- **M's approved idle:** `idle_sway` (PR 84; M called it "perfect"). The sway pivots at the ankles, the hips lead, the chest lags, and the feet don't move. Every weapon stand should feel this alive.
- **M's target holds (2026-12-20, 14:45):** the classic barbarian two-handed hold and the archer's bow hold from early-2000s ARPGs, described in words, never copied. The two-handed weapon rides in both fists at chest-to-shoulder height, lead hand near the head, haft angled up and away from the body. The bow is held in the bow hand at the side, the string hand free, and the free arm swings naturally. Daggers sit loose in the hands at belly height.
- **Real-world motion:** a person carrying a long felling axe or a polearm keeps both hands on it, carries it either across the body or sloped on the shoulder, and lets the hips and shoulders counter-rotate when walking. A walker with a long staff plants it or carries it upright in one hand. Nobody carries a long pole flat through their own hip.
- **Shipped-game principle (described in words):** in the best ARPGs the stance alone tells you the weapon and the class from across the screen, at a tiny size and from above. So silhouette at the game camera matters more than close-up detail (charter principle 2, players react to what they see).
- **M's grip rule (2026-12-21, 08:20 UK):** the handle sits in the palm, the fingers wrap round it and the thumb closes over the fingers. On the two-handed axe (07:14 UK) the wrist is less open, with a Barbarian-like grip, and the head sits to the right of the hero's head. Swapping the hands is allowed to get there.
- **Both control schemes (M, 2026-12-21, 08:22 UK):** WASD with mouse aim, and point-and-click, are built separately, each to full quality. Neither is primary. Holds, turns and stops must look right under both.
- **Sound follows the motion (M, 2026-12-21, 07:15 UK):** footsteps, cloth, weapon whooshes and mob voices fire from markers in the clips (#120, #121), so every new clip carries its sound markers.
- **Numbers:** every `hold_checks.py` check passes against `hold_spec.json` on the shipped glb. The baseline at 18:00 on 20 Dec was 56 of 109. The palm stays within 2 cm of the grip on every frame, the wrists stay under 70° of total bend, and nothing clips (`clip_clearance.py`).

## What we've seen go wrong (don't repeat)

- A two-handed weapon in one hand, with the free hand raised in front (M, 20 Dec).
- A haft running through the hip, the belt or the shin. A weapon hanging from the fingertips. Open palms beside a weapon.
- Fighting crouches used as a "stand".
- A strike's hit landing while the weapon is still behind the shoulder.
- Fingers lying straight along a haft, or a run where the weapon swings 40° every stride (PR 54's axe, 21 Dec).
- Two PRs building different versions of the same hold.
- Judging by eye alone: measure first, then look at the game camera with the hero turned 90°.

## Open questions for M

- Asked 21 Dec: should the two-handed axe carry be PR 32's upright round-5 pose, the axe beside the body with its head over the right shoulder? Recommended: yes. Both PRs build to it while M decides.
- PROPOSED, not decided: bosses tuned so a new player wins in about three tries.
- Decided 20 Dec: minimum spec RTX 2060-class, 16 GB, 60 fps at 1080p (#86). Still with M: switching the repo's default branch to `main`.
