# Weapon handling reference

How a person really grips, carries and swings each Emberfall weapon. Every carry and attack clip is checked against this sheet before it goes to M. M asked for it on 2026-12-20: "perfectly how a human would handle a weapon and how they would swing a weapon".

The open motion libraries we may ship from (Quaternius UAL 1 and 2, 100STYLE, CMU, KayKit) have one-handed sword, shield, punch, throw and spell clips. They have no two-handed weapon, polearm or bow capture. Those moves are keyed on top of captured legs and trunk, following the rules below.

Directions are for a right-handed hero. "Main hand" is the right hand.

## Rules for every weapon

- **Grip.** The hand closes around the handle with the fingers wrapped and the thumb opposite them. On an axe or a polearm, the edge lines up with the knuckles (a hammer grip). The handle runs across the palm from the base of the index finger to the heel of the hand, not along the fingers.
- **Two hands.** Both thumbs point up the haft toward the head, and both sets of knuckles face the same way (a bat grip), so the palms face each other across the haft.
- **Swings come from the body.** Hips and trunk turn first, then the shoulder, then the arm, then the weapon (a kinetic chain). The feet stay planted or step into the blow. Wind-up, strike and recovery form one arc with no stop at the top.
- **Weight.** Heavy weapons have a longer wind-up, a fast strike and a carried-through recovery (see `weight` in `retarget.py`). Light weapons recover fast.
- **Joints stay human.** (M, 2026-12-20: hands looked out of place, "like stick men".) Wrists stay inside the range the captured clips we ship actually reach (flexion about -26 to 72°, deviation -31 to 60° from rest): the forearm rolls and the elbow and collarbone move, the wrist does not fold to make up the difference. Every hand on a two-handed weapon is on the haft in every frame, idle, walk and run included. `carry.HandPlan` picks each hand's roll round the handle and the elbow's swing over the whole clip (Viterbi, so nothing pops); `reach_clavicle` shrugs and protracts the collarbone on long reaches; `GRIP_DIAG` lays the haft 20° obliquely across the palm. `tools/animation/clip_checks.py` measures all three per clip and fails past 70°.
- **Ready means ready.** In combat idle and while moving, the weapon is in front of the body and a strike is one motion away. Nothing hangs behind the back.

## Sparth (Gallowglass long axe, two-handed)

- **Grip.** Lower (left) hand near the end of the haft. Upper (right) hand about 38 cm further up. Both thumbs point toward the head.
- **Ready (guard).** M chose the classic ARPG barbarian hold on 2026-12-20. Both hands are in front of the body: the left hand low near the butt before the stomach, the right hand about 38 cm higher, ahead of the right chest. The haft slants up so the head stands above and ahead of the right shoulder, with the edge forward, ready to chop down. (This replaced the low *queue* guard from *Le Jeu de la Hache*, where the head stood over the left shoulder.)
- **Carry when not fighting.** On the right shoulder. Two-handed axes were carried on the shoulder, and Varangian guards raised them to the right shoulder (see sources).
- **Strikes.** A diagonal downward cut from the high side: the head comes over the left shoulder and down across the body, the hips turn left, and the front hand pulls while the rear hand pushes. Also a rising back-handed blow with the rear end, a jab with the rear end at the face or foot, and a hook with the beard behind the knee. After a miss, return to guard at once.
- **Our clips.** Guard: `carry.py --mode polearm` (`<clip>_carry` over the captured idle, heavy walk and heavy run). The key tables live in `keyed_motion.py`, which carries the blade's speed through the contact key, so there is no built-in hit-stop (`tools/animation/tests/test_keyed_motion.py`). Swings: `key_twohand.py` keys `twohand_cut` (diagonal cut, 1.1 s), `twohand_rising` (rising back-handed cut, 1.0 s), `twohand_chop` (overhead finisher, 1.15 s) and `twohand_jab` (end jab, 0.7 s), each starting and ending in the guard, with the trunk coiling away in the wind-up and unwinding into the blow.

## Bearded axe and targe (Warrior, one hand and shield)

- **Grip.** A hammer grip near the end of the haft, with the edge in line with the knuckles. The targe is strapped to the left forearm (Gaelic targes had straps), with the hand gripping the inner handle.
- **Ready.** The targe leads, held forward with its rim toward the enemy and covering the left side. The axe is drawn back at the right shoulder, head up, ready to come forward. From the sources: "the shield leads ... the sword is pulled back".
- **Strikes.** A forehand diagonal cut from high right to low left with the hips turning into it, and a backhand from low left. The shield pins or bashes while the axe goes around it. Shield punch: the rim is driven forward with a step.
- **Our clips.** `carry.py --mode axeshield` re-seats the axe in a hammer grip 7 cm from the end of the haft, so the captured UAL 2 sword combo (A, B, C) cuts with the edge. Idle, walk and run get `<clip>_shieldready`: targe across the chest with its face forward, axe at the right side with the head up. The sword combo clips get `<clip>_targe`: the swing arm stays as captured and the targe arm holds the guard, so the shield never swings behind the back. Shield bash stays as captured. Ready stance compromise: the axe is held at the hip with the head up rather than drawn back at the shoulder, because from the game camera a raised axe hides the head.

## Bow (Ranger)

- **Stance.** Bow side toward the target, feet about shoulder width apart, weight even.
- **Bow hand.** The bow sits in the web of the thumb and is cradled, not squeezed, with the knuckles at about 45° to the grip. Bow arm straight with the elbow turned down and out.
- **String hand.** Three fingers hook the string: one above the arrow and two below, on the first joint.
- **Carry and ready.** M chose the classic ARPG archer hold on 2026-12-20: the bow is carried low in the bow hand at the side, a little ahead of the thigh, with the top tipped forward and the draw arm free. The shot raises the bow, nocks and draws in one motion. (The archery low ready, with the string hand hooked on the string in front, is still available as `--bow-style ready`.)
- **Shot.** Set-up first: the bow arm rises to shoulder height pointing at the target, with the string hand still hooked. Then the draw: the string-side elbow pulls back along the arrow line, the arrow stays level, and the two arms make one straight line. Anchor: the top finger is under the chin and the string touches the chin and the tip of the nose. Release: the fingers relax and the hand slides back along the jaw. The bow arm holds still through the follow-through.
- **Our clips.** `carry.py --mode bow` (`<clip>_bowready`, the low carry) and `key_bow.py --base idle_bowready` (draw, hold, release, shot). Because the shot is keyed over the carry, it starts from there: the bow arm rises to shoulder height as the string hand comes to the string, the draw pulls to the jaw with the elbow high behind, and the loose returns to the carry.

## Skeans (Ranger, paired daggers)

- **Grip.** A hammer grip with the blade forward for slashes and forward thrusts. A reverse grip (blade down past the little finger) for downward stabs, which is the common medieval dagger stab.
- **Ready.** Loose (M, 2026-12-20: "a bit more loose", not up at the chin). Both hands are at belly height in front, the lead hand forward, elbows relaxed, points forward and a little up.
- **Strikes.** Short straight thrusts and short slashes from the elbow and shoulder, with the body turning behind them. Downward reverse-grip stabs.
- **Our clips.** The UAL punches and hook point the blades at the sky (a boxing fist), so they are not used for the skeans. `carry.py --mode daggers` re-seats both blades in an angled hammer grip (the handle runs diagonally across the palm, so the blade leans 35° toward the fingers instead of standing at 90° to the forearm) and writes `<clip>_daggerready` for idle, walk and run. `key_daggers.py` keys `skean_jab` (lead-hand thrust), `skean_slash` (main-hand forehand slash, high right to low left, palm down) and `skean_thrust` (main-hand thrust from the hip). Reverse-grip stabs: not yet.

## Wand and focus, staff (Mage)

- **Wand.** Held like a pointer in the main hand, with the tip toward the target on the cast. The focus is cupped in the off hand in front of the chest.
- **Staff.** Held upright in the main hand by the side when moving, and with both hands across the body (quarterstaff style, hands a shoulder width apart) for a melee guard. On a cast, the staff head points at the target or the butt strikes the ground.
- **Our clips.** The captured UAL spell clips cast with the off hand. `carry.py --mode wand` mirrors them so the wand hand casts (`<clip>_wand`), turns the wand to point along the reach at the target as the arm extends, and holds the focus palm-up in front of the chest. The wand is re-seated like a baton (60° tilt, so it continues the forearm line). Idle, walk and run get `<clip>_wandready`: wand low in front of the right hip pointing ahead and down, focus in front of the stomach. Staff: no staff model yet.

## Holds built from the hold rules (2026-12-20)

**PLACEHOLDER (#55): every swing, shot, cast and strike clip named in this document and in the reach table below.** M's redirection: holds first (stand, walk, run), swings later, one skill at a time. The keyed and captured attack clips (`twohand_cut`, `twohand_rising`, `twohand_chop`, `twohand_jab`, the `sword_*_targe` cuts, `shield_bash`, the `skean_*` strikes, the bow shot and the wand and staff casts) were built before the hold rules and before the straight-wrist rule. They start from older guards, have not been through the hold checks, and are not deliverables of this pass: the deliverable is the 18 stand, walk and run holds. Their measured reaches below stand as the approved ranges' evidence, and each skill gets rebuilt on the new holds, one at a time. The rules are the hold rules doc, section 5; the numbers we build are in `tools/animation/hold_spec.py`. What the build taught us about this rig, measured:

- **A relaxed fist holds a shaft about 55 degrees to the forearm.** So an upright bow or staff needs a near-level forearm (elbow near a right angle), and a low straight arm tips the top far forward. The staff hand rides just above the elbow; the bow hand sits on a level forearm.
- **The one-handed axe beside the shield points forward (M, 2026-12-26).** The arm is nearly straight, the haft 0 to 25° below level, 25° across the palm, and the fist closed. The earlier hanging carry (head down from hooked fingers) is dropped: with the wrist locked straight it left the haft lying along the fingers, not gripped.
- **A carried shield hangs from the pelvis, not the chest.** In a hunched stance a guard fixed to the chest folds the forearm into the belly. The targe guard uses an upright frame, forward measured from the pelvis (from the shoulder in the run, where the whole trunk leans), following half the chest's heading.
- **A two-handed block rides the chest.** Hands fixed to the travel line make both arms pump 9-12 degrees in the walk; riding the chest's heading fully brings that to 6-7.
- **The string hand cannot rest on the string** of a bow held at the bow-hand side without the arm crossing through the belly, so the string arm stays free.
- **In the run the knife arms are the captured arms.** Any hold laid over them pumps less than the capture does.

Results on the castaway hero (18 hold clips, PR 54 on 2026-12-26):

- **Wrists:** every weapon hand is straight (0 to 8° by any of the three measures in use), checked by `clip_checks.py` at a 10° limit.
- **Grip:** every weapon hand's palm is on the handle and the handle lies within 25° of the knuckle line (the wand is a baton grip by design); `clip_checks.py` fails a clip otherwise.
- **Rule rows:** `hold_checks.py` passes 127 of 138. The 11 that fail:
  - six bow and staff angle rows, by design: the wrist is locked, so in these source clips the weapon turns with the hand, and the game kits (PR 32) seat it back in the fist;
  - **PLACEHOLDER (#194):** three knife elbow rows (74 to 83°, wanted 80 to 100) and two `walk_shieldready` rows (left elbow 97 to 105°, targe 10 to 18 cm left of centre).
- **Clipping** (`clip_clearance.py`, limits weapon 1 cm, arm 1.5 cm): 16 clips clear. Standing, the turned staff is 3.2 cm and the one-handed axe 1.6 cm inside the body proxy. **PLACEHOLDER (#194)** for the axe, which M has now chosen to carry forward; the staff is re-seated by the kit.
- **PLACEHOLDER (#89):** the hand cupping the focus orb is not straightened (wrist 31 to 53°); the check prints it as a known miss.

## Measured reach at contact (attack ranges)

PLACEHOLDER (#55): the clips in this table are the older swings, see the note above.

M approved on 2026-12-20 cutting the two-handed axe's range from 3.0 m to 2.5 m and scaling every weapon's range to its real hold and swing. Measured on the castaway body of PR 61 (1e8d858) and the warrior kit. Reach is from the hero's root at the start of the clip to the weapon's farthest point at the clip's `contact` marker (the real point of contact, read off the baked clip). The proposed range follows spec 0004's rule, reach at contact >= range - 0.3 m.

| Weapon | Clip | Contact frame (60 fps) | Reach (m) | Proposed range (m) |
| --- | --- | --- | --- | --- |
| Sparth (2H axe) | `twohand_cut` (hit 1) | 32 | 2.23 | 2.5 (approved) |
| Sparth | `twohand_rising` (hit 2) | 29 | 2.11 | 2.5 (0.09 short of the rule: open) |
| Sparth | `twohand_chop` (hit 3) | 32 | 2.21 | 2.5 |
| Sparth | `twohand_jab` (butt) | 18 | 1.12 | 1.4 |
| Bearded axe | `sword_a_targe` (cut 1) | 15 | 2.15 | 2.4 |
| Bearded axe | `sword_b_targe` (cut 2) | 15 | 1.63 | 1.9 |
| Bearded axe | `sword_c_targe` (lunge thrust) | 39 | 2.90 | 3.2 (the lunge travels) |
| Targe | `shield_bash` | | 0.69 (rim) | 1.0 |
| Skeans | `skean_jab` | 12 | 1.07 | 1.4 |
| Skeans | `skean_slash` | 20 | 0.99 | 1.3 |
| Skeans | `skean_thrust` | 19 | 1.10 | 1.4 |
| Bow, wand | ranged | | | unchanged |

The spec (PR 49) and the game's AttackData own the ranges; this table is the measurement they are set from.

## Sources

- [Le Jeu de la Hache, notes (ARMA)](https://www.thearma.org/spotlight/NotesLEJEUDELAHACHE.htm) and [Le Jeu de la Hache (Wikipedia)](https://en.wikipedia.org/wiki/Le_Jeu_de_la_Hache): poleaxe guards, hand changes, strikes, return to guard.
- [Two-handed axes (Sagy)](https://sagy.vikingove.cz/en/two-handed-axes/): grips in the sources, the shoulder carry, two-handed blows.
- [Dane axe (Wikipedia)](https://en.wikipedia.org/wiki/Dane_axe) and [Galloglass (Wikipedia)](https://en.wikipedia.org/wiki/Galloglass): the Gallowglass long axe.
- [Tactics in Viking single combat with sword and shield](https://science-and-fiction.org/swordfighting/sword_and_shield.html): shield leads, weapon drawn back, how they combine.
- J. R. Napier, "The prehensile movements of the human hand", Journal of Bone and Joint Surgery 38B (1956): the power grip holds a handle obliquely across the palm.
- [Establish perfect archery form (Human Kinetics)](https://us.humankinetics.com/blogs/excerpt/establish-perfect-archery-form) and [Form tips for beginners (Archery 360)](https://archery360.com/2023/09/12/form-tips-for-beginners-part-1/): stance, hook, set-up, draw, anchor, bow arm.
- [Quarterstaff (Wikipedia)](https://en.wikipedia.org/wiki/Quarterstaff): staff guards and hand placement.
- [Knife fight (Wikipedia)](https://en.wikipedia.org/wiki/Knife_fight): forward and reverse dagger grips.
