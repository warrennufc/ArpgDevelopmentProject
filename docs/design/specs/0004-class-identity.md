# Spec 0004: Class identity: fantasy, gap-closers, cleave and weapon grips

Owner: Design · Builds: Gameplay (hit shapes, lunges, combos), Art (grips, clips, trails), Audio (per-class sound) · Status: PROPOSED, written from M's 2026-12-19 "Class Design" brief (each class unique and true to its fantasy; melee engages up close with skills that bring you to the mobs; cleave depends on the skill; the weapon is part of the body). **Decided by M:** the weapon holds in section 5 (2026-12-20; on 2026-12-21: two-handed weapons stay, the two-handed axe is carried across the chest, the in-palm grip rule and the straight wrist in holds; on 2026-12-26: the one-handed axe beside the shield is carried low at the side, pointing forward and slightly down, fist closed; its hand slides down the haft to strike; the staff takes two hands only to cast) and the melee ranges in section 5a (2026-12-20, two-handed axe 3.0 → 2.5 m, every range from real reach). **Everything else is PROPOSED until M decides**, including all of section 6 (Shield Rush, Headlong, the tier moves and the Bulwark "blocking heals 1% of life" passive), the gap-closer speeds and cooldowns in section 2, the combo damage split in section 4, and sections 5a rules 1-5 and 5b

Builds on decision 0001 (three classes, trees, dodges) and the skill list in the combat doc's Skills tab. Amends spec 0002 where marked. Timings stay placeholders until the tempo pass (M, 2026-12-18).

## Principle: the weapon lock is the class identity

M, 2026-12-20: the classes are unique first because each is locked to its weapons, and its skill trees can only do what those weapons do (the classic class-locked model of the late-90s ARPGs). So:

- **Weapons are class-locked and stay that way** (decision 0001). No skill, item or passive lets a class use another class's weapon or borrow its signature skills.
- **Every skill needs one of its class's own weapons.** A skill's tag (Melee, Ranged, Spell, plus the weapon setup where it matters) has to match what the hero is holding. The trees grow out of the weapons: two-hander, one-hander and shield, bow, daggers, staff, wand and focus.
- **The rest of this spec serves that weapon fantasy.** Gap-closers, cleave shapes, combos and grips make each weapon feel right in the hand. They are not extra uniqueness systems added on top.
- **The test for a new skill:** would it look natural with that weapon in that class's hands? If it would fit another class just as well, it belongs to neither and gets redesigned.

## Goal

Each class plays like its fantasy from the first ten seconds on a blank test floor, with no gear and no talents. You should be able to tell the three classes apart from a silhouette, from the sound alone, and from how they handle a pack of five.

## 1. Fantasy in one line each

| | Warrior (Gallowglass) | Ranger (Kern) | Mage (Solasi) |
| --- | --- | --- | --- |
| Fantasy | "I crash into the pack and break it." | "I am never where the blow lands." | "I shape the field, then set it off." |
| Fighting range | 0 to 2.5 m. Always closes the gap. | Bow 8 to 12 m (the basic arrow vanishes at 12 m, spec 0002; any longer reach comes from skills and gets its own number when the Ranger skills are specced). Daggers dart in to 1.4 m and out again. | 8 to 10 m (the staff bolt bursts at 10 m, 1.5 m burst, so it reaches 11.5 m; spec 0002). Holds ground, Blinks when pressed. |
| Tempo | Heavy, committed swings with long follow-through. | Quick and steady; stands still to aim, moves between shots. | Deliberate casts, then a payoff burst. |
| How it beats a pack | Charges in, wide cleaves, builds Momentum. | Lines up shots through the pack, kites, traps the lane. | Chills or burns the pack, then triggers a reaction (Shatter, Overload, spreading Ignite). |
| Signature mechanic (decided) | Momentum | Steady Aim | Elemental reactions |
| Silhouette | Broad stance, axe head raised above the dominant shoulder. | Lean, side-on, bow arm out or blades low. | Upright, staff planted or held out, glowing head. |
| Sound | Thuds, crunches, grunts, camera kick. | Bow creak, crisp twang, thin whip of cut air. | Low hum on cast, elemental crack on payoff. |

The historical anchor for the art and animation briefs: gallowglass were armoured mercenaries famous for the long-hafted two-handed axe, and kern were light, fast skirmishers with darts, bows and long knives. Our classes lean on that: the Warrior's alpha weapon is a long-hafted axe, and the Ranger's daggers are long knives.

## What sets our classes apart from the field

M's benchmark (2026-12-19) is the current ARPG shelf: Last Epoch, Grim Dawn, No Rest for the Wicked, Wolcen, Torchlight I to III, Titan Quest I and II, Warhammer 40,000: Inquisitor, plus Diablo and Path of Exile. Most of those let any class wear any role, so classes blur together by the midgame, and most melee in the genre still means standing still and trading hits. Our edge, by class:

| Class | Where the field is weak | What we do instead |
| --- | --- | --- |
| Warrior | Melee often feels like standing in a crowd holding the button; the swing and the damage area rarely match. | Three charges plus Leap and melee magnetism, so the Warrior is always moving into fights. Every hit lands exactly where the axe visibly passed (section 3). |
| Ranger | Bow play is often static turret shooting. | Steady Aim rewards standing still, Dash keeps it, and the dagger set fights up close in quick in-and-out bursts: one class, two clearly different rhythms. |
| Mage | Spells are often a list of separate nukes. | Elements combine (Chill then Shatter, burn then Overload), so the Mage thinks in combos, not in one best button. |
| All | Gear builds overshadow the class. | Weapons are class-locked and the weapon is animated as part of the body, so the class fantasy stays visible at level 1 and at level 60. |

## 2. Melee engages up close: gap-closers

**Rule:** a melee player always has a way into the pack by level 5, whichever tree they pick, plus the class dodge.

**Melee magnetism (every Warrior strike and every dagger strike, basic attacks included):** the target is spec 0003 §4's aim-lock pick: the hovered enemy, otherwise one whose collision edge is within 1.0 m of the cursor's ground point, otherwise the nearest enemy in a 60° cone toward the aim point within reach + 2.0 m. If that enemy is out of reach but within reach + 2.0 m, the windup carries the hero forward to it. The lunge happens inside the windup, so windup time does not change. It never passes through walls or other enemies and never moves the hero toward an enemy behind them. In click-to-move mode the hero still walks into range first (spec 0001); magnetism covers the last 2 m.

**Gap-closer skills.** Three are new or moved; the rest exist in the Skills tab.

| Skill | Tree, tier | Change | Travel | Travel time (60 / 120 Hz ticks) | Landing | Cooldown, PLACEHOLDER (#67) | Arrival |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Shield Rush | Warrior Bulwark, tier 1 | New. Replaces Second Wind (its heal moves into a Bulwark passive) | 7 m at 28 m/s, shield first | 0.250 s (15 / 30) | Default: stops at the first enemy's edge | 6 s | Knocks the group back 1.5 m in a 2 m circle, staggers the target 1 s |
| Headlong | Warrior Ravager, tier 1 | New. Replaces Rend (its Bleed and armour cut move onto Headlong hits) | 8 m at 30 m/s, through enemies | 0.267 s (16 / 32) | **Exception:** passes through enemies to its full distance | 7 s | Cuts everything along the path (a 1.2 m wide capsule), ends with a 180° sweep |
| Gallowglass Charge | Warrior Warcry, tier 1 | Moved up from a later tier | 8 m at 30 m/s | 0.267 s (16 / 32) | Default: stops at the target's edge | 9 s | As written (stagger) |
| Cutthroat Step | Ranger Rogue (daggers), tier 1 | Moved up from a later tier | 6 m at 30 m/s | 0.200 s (12 / 24) | **Exception:** lands 0.5 m behind the target's far edge | 5 s | Strikes from behind |
| Leap (dodge) | Warrior, all | Unchanged: still the 5 m, 50% damage-reduction dodge from #17 | | | | 3 s (M, 2026-12-18, #17) | Can be aimed at a pack to get in, but deals no damage |

Ticks use the cross-spec rule ceil(t × hz − 0.001) with the press tick as tick 1. Cooldowns are PLACEHOLDER until the tempo pass (#67); the starting order follows how much each one does: Cutthroat Step (single target, 6 m) is the cheapest, Gallowglass Charge (the Warcry tree's opener with a group stagger) the dearest. With basic hits taking 0.25 s off each cooldown per landed attack (spec 0002), a Warrior holding attack on a pack gets Shield Rush back after about 6 / (1 + 0.25 / 0.85) = 4.6 s.

**Rules for every gap-closer** (spec 0003 §5 states the same values; this spec owns them):

- **Travel time at most 0.3 s** (`gap_closer_max_time`): 18 ticks at 60 Hz, 36 at 120 Hz. Every gap-closer states its speed, so the check is distance / speed ≤ 0.3 s.
- **Target:** spec 0003 §4's aim-lock pick: the hovered enemy, otherwise one whose collision edge is within 1.0 m of the cursor's ground point, otherwise the nearest enemy in a 60° cone toward the aim point within the skill's travel distance. If that enemy is within the skill's travel distance, the gap-closer aims at it; otherwise it travels its full distance toward the cursor. There is no separate snap radius.
- **Landing:** by default the hero stops at the target's collision edge and never overshoots. Headlong and Cutthroat Step are the only named exceptions (table above); a new gap-closer uses the default unless this table lists it as an exception.
- The hero cannot be stopped or knocked back while travelling but still takes damage. Any input buffered during travel fires on arrival (spec 0002 and 0003 buffer rules).

The bow and the Mage get no gap-closers; their escapes stay Dash, Blink, Smoke and Shadow, and Glacier Shell. Cutthroat Step belongs to the Ranger's dagger set, which is a melee weapon set, so it follows the melee rule above.

## 3. Cleave follows the swing

**Rule:** the hit shape is the path the weapon travels in the animation. If the clip swings the axe from right to left across the front, the hit is an arc across the front, and enemies on the right are hit a moment before enemies on the left. Every melee skill picks one of these shapes:

| Swing family | Hit shape | Used by |
| --- | --- | --- |
| Horizontal sweep | Arc around the hero, width set by the skill | Axe and sword basics (150°), Cleave (240°), Headlong's finish (180°) |
| Overhead chop | Narrow 40° cone, length = the attack's range from the §5a melee ranges table, plus a circle where the blade lands | Axe combo finisher, Sundering Strike (2 m shockwave) |
| Thrust | Line, 0.8 m wide, length = the attack's range from the §5a melee ranges table, passes through | Shield Bash, dagger stabs, staff thrust cast |
| Spin | Full circle at reach | Reaper's Spin |
| Slam | Circle around the impact point | Shield Rush arrival, Bulwark slams |
| Charge path | Capsule along the travel line | Headlong |

- **Full damage to everything in the shape.** No falloff for secondary targets, so cleave reads clearly; balance is done through shape size and cooldown.
- **Swept hits (amends spec 0002 from the combo build on).** The Alpha basic attack is hit 1 alone and keeps spec 0002's single contact tick. When the combos in section 4 are built, a sweep or spin applies its hits over a short contact window, at most 0.08 s for basics (5 ticks at 60 Hz, 10 at 120 Hz), in the order the blade passes each enemy. Its contact tick (the one `AttackData`'s windup points at, and the one the clip is retimed to) is the start of the window. Thrusts, chops and slams keep the single contact tick from 0002. Sound, flash, number and knockback still fire on the frame each enemy is struck, so input still matches output on every hit.
- **Data.** A `HitShape` resource (kind, radius, angle, width, length, sweep direction, contact start and end) sits on each `AttackData`. **The `HitShape` on the `AttackData` resource is the single source of truth** for where and when an attack hits. There is one data path, the one spec 0002 and Gameplay PR #44 already use: one `AttackData` file per attack in `data/skills/`, so hit 1 keeps today's name, `data/skills/warrior_axe_basic.tres`, and the combo build adds `warrior_axe_basic_2.tres` and `warrior_axe_basic_3.tres` beside it. Hit 1 is never renamed: spec 0005's gear data (PR #51) names that file in `attack_data`, and its test requires a path ending in `_basic.tres`. PR #44's `shape` enum, `attack_range` and `arc_degrees` fields are the first cut of `HitShape`: `shape` becomes `kind`, `attack_range` becomes `radius` (arcs) or `length` (lines and capsules), and `arc_degrees` becomes `angle`. Width, sweep direction and the contact window are added when sweeps and thrusts are built, and the three old fields move into `HitShape` in the same PR, so there is never a second copy of a number. Skill animation, VFX and sound timings (`SkillFx`, PR 32) read their contact time from the same `AttackData`, never from their own constants. Art authors the clip's contact markers from those values, never the other way round, so the debug overlay of the shape must line up with the weapon trail. Every weapon scene carries a `WeaponTip` marker node at the far end of its striking edge (axe blade, sword point, shield face, staff head), so tests can read where the weapon actually went. Root-motion distance in lunges and charges equals the gameplay distance exactly.

See [class-identity-hit-shapes.svg](../images/class-identity-hit-shapes.svg) for the shapes from above.

## 4. Basic attacks become short combos

So that holding attack does not repeat one identical swing, each weapon cycles through a short string. The chain resets after 0.6 s without attacking (36 ticks at 60 Hz, 72 at 120 Hz, counted from the end tick of the last hit). Average damage per second stays at spec 0002's values; the finisher hits harder and the openers a little lighter.

**Per-hit damage and timing, PLACEHOLDER (#67).** Hits 2 and 3 use the same windup and recovery as hit 1 (spec 0002), so section 5a's rule 5 applies to all three. Chain DPS = sum of damage / (3 × total).

| Weapon (Alpha) | Windup / recovery per hit | Hit 1 / 2 / 3 damage | Chain | Chain DPS | Spec 0002 DPS |
| --- | --- | --- | --- | --- | --- |
| Two-handed axe | 0.25 / 0.60 s | 16 / 16 / 22 | 54 in 2.55 s | 21.18 | 18 / 0.85 = 21.18 |
| Staff | 0.32 / 0.38 s | 12 / 12 / 12 (the bolt is the same each time) | 36 in 2.10 s | 17.14 | 12 / 0.70 = 17.14 |
| Bow | 0.35 / 0.30 s | 13 every shot (no combo) | n/a | 20.00 | 13 / 0.65 = 20.00 |

The one-hander + shield, daggers and wand + focus get their per-hit numbers when their `AttackData` is written (not Alpha weapons). The axe finisher's +6 is 37.5% over an opener, enough to read as the heavy hit without making the chain a wait for hit 3.

| Weapon | Hit 1 | Hit 2 | Hit 3 (finisher) |
| --- | --- | --- | --- |
| Two-handed axe | Right-to-left sweep, 150° | Backhand left-to-right sweep, 150° | Overhead chop: cone + landing circle, heavy knockback, camera kick, +1 Momentum |
| One-hander + shield | Forehand slash, 120° | Backhand slash, 120° | Shield punch (thrust line), short stagger |
| Paired daggers | Lead-hand jab (thrust) (PROPOSED 2026-12-20, was main-hand stab) | Main-hand forehand slash, 90° (PROPOSED 2026-12-20, was off-hand reverse-grip slash) | Cross cut, 120°, crit chance +10% |
| Bow | Same shot each time (consistency is the Ranger's fantasy; Steady Aim provides the build-up) | | |
| Staff | Cast from a right-side swing | Cast from a left-side swing | Cast from a forward thrust; the bolt is the same each time |
| Wand + focus | Flick | Flick | Flick (no variation needed; it is fast) |

## 5. The weapon is part of the body: grips and animation rules

**Every weapon model carries three sockets** (part of the gear standard): `grip_main` (dominant hand), `grip_off` (second hand, if any) and `tip` (trail start, projectile spawn, impact point). Hands are locked to the weapon with IK in every clip, including idle, walk and hit reactions, and sit at these sockets except in three cases. M confirmed the one-handed axe's slide and the staff's two hands only to cast on 2026-12-26; the distances, times and speed limit below are Design's numbers and stay PROPOSED:

- **Two-handed axe, lower hand:** slides toward the butt in big swings. Neither hand ever leaves the haft.
- **One-handed axe:** the fist sits 18 to 19 cm from the butt in stand, walk and run, and at `grip_main`, 7 cm from the butt, on every frame of an attack clip. Section 5a's reaches are measured at 7 cm; striking from 18 cm would cost up to 11 cm of reach. The game makes the slide, not the clips: the haft runs through the closed fist in the first 0.10 s of the windup (6 ticks at 60 Hz, 12 at 120 Hz), eased in and out. It stays at `grip_main` through chained hits, and slides back over 0.10 s once the hero returns to stand, walk or run, whether the attack ended or was cancelled. Dodges and hit reactions leave the hand wherever it is on the haft.
- **Staff, second hand:** free in stand, walk and run, as the hold rules have it. It is on `grip_off` from the start of a cast's forward motion until the spell leaves.

A sliding hand stays closed round the handle, inside the grip limit in section 5b, and never moves along it by more than 3 cm in 1/60 s, so it reads as a slide and not a jump. Worked check, one-handed axe: 12 cm in 6 ticks averages 2 cm a tick, and with a smooth ease the largest step is 24% of the slide, 2.9 cm. It always fits: the shortest attack clips make contact at frame 15 (0.25 s), and at the fastest retime section 5a allows (1.5) that is still a 0.167 s windup. A slide is part of the windup or the return and never adds time to an attack.

**One grip rule for every weapon (M, 2026-12-21 08:20 UK):** the handle sits in the palm, the fingers wrap round it and the thumb closes over the fingers. It applies to every row below, in every clip, including idle, walk and run. The bow's string hand and the wand's pinch do not close round a handle; the bow hand does. Where the table names a grip (hammer, reverse), it says which way the handle leaves that fist, not a different hand shape.

**Straight wrists in every hold (M, 2026-12-21 15:09 UK):** the hand stays in line with the forearm, and only the fingers angle round the handle. The weapon turns with the hand; the wrist never bends to aim the weapon. It applies to every hand that holds a weapon, shield or focus, in stand, walk and run, for every row below. Section 5b has the limit a test can check. Swings and casts may bend the wrist, within the strike limit there.

**One source for hold numbers.** Hold positions and angles for stand, walk and run (hand heights, haft angles, elbow ranges) live in the hold rules doc (M approved its rules on 2026-12-20 19:16 UK; https://claude.ai/artifact/W7zHzrVJiJyGv1KAHpXGgK) and its checker data `hold_spec.json` and scorer `hold_checks.py` (both built for PR 54's `tools/animation/`, copies in the project files under `animation/hold_checks/`). Always use the current version of `hold_spec.json`; this spec names no version, so tuning a hold does not make it stale. This table keeps only the fantasy and the motion order. Where the two disagree on a position, the hold rules doc wins and this table is corrected.

| Weapon | Grip | Idle and move | Attack motion |
| --- | --- | --- | --- |
| Two-handed axe | Dominant (right) hand high on the haft below the head, other hand lower toward the butt. Barbarian-like: wrists straight and fists closed, per the two rules above (M, 2026-12-21 07:14 and 15:09 UK). The lower hand slides down to the butt during big swings for reach. | Carried across the chest (M, 2026-12-21 10:58 UK, matching the second of the four Barbarian reference stills he picked): the haft runs diagonally up to the hero's right (angle in `hold_spec.json`), so the head sits above the right shoulder and to the right of the hero's head, blade face toward the camera, never pointing forward like a spear. Elbows open away from the body (M, 2026-12-21 08:24 UK). Hold positions and angles are not repeated here (see the hold rules note above this table). In town the axe rests on the right shoulder. | Swings start from the carry: the head drops back from above the right shoulder. Hips turn first, then shoulders, then arms, and the axe head comes last. The follow-through carries the body a quarter-turn past the target before recovering. |
| One-hander + shield | A one-handed weapon (the bearded axe in the current kit, hammer grip near the end of the haft) in the dominant hand; shield strapped on the forearm, held across the chest. | Shield up and forward in every pose. The axe is carried low at the right side, arm nearly straight, haft pointing forward and slightly down, fist closed round the handle (M, 2026-12-26; angle in `hold_spec.json`). | Short, tight slashes from behind the shield; the shield never drops below the chest during attacks. Bashes lead with the shoulder. |
| Bow | Bow hand in the middle of the grip, arm straight; draw to the jaw. | Bow carried low in the bow hand at the side, a little ahead of the thigh, top tipped forward, draw arm free (M, 2026-12-20: the classic ARPG archer hold); head and eyes up. | The shot raises the bow, nocks and draws in one motion, then anchor and release. When aiming, the upper body turns to the cursor while the legs keep their own pose, so moving shots do not skate. |
| Paired daggers | Forward (hammer) grip in both hands for jabs and slashes; reverse grip (blade along the forearm) for downward stabs in skills. | Loose: on the balls of the feet, both hands at belly height in front, elbows relaxed, points forward and a little up (M, 2026-12-20: looser, not up at the chin). | Quick steps in and out; each strike starts from the legs. |
| Staff | Right hand alone to stand and move; both hands, spread at shoulder width, to cast (M, 2026-12-26). The head is the focus of the spell. | Upright; the staff planted beside the hero at rest, carried diagonally when moving, left arm free. | Spells come from the staff head (the `tip` socket), never the hand. Ground spells (Frost Nova, Pyre) plant the butt into the floor. The head glows during windup. |
| Wand + focus | Wand pinched in the dominant hand; focus held at chest height in the other. | Wand down, focus glowing faintly. | Small, fast flicks; the focus brightens when the Mana Barrier defence absorbs a hit (M renamed it from Mana Shield on 2026-12-21: a recharging barrier that soaks damage before life; it is not a mana resource, and no skill costs anything to cast). |

Other rules for every class:

- Weapon trail on every melee swing and staff gesture, tinted by damage type (Physical is a pale silver).
- The weapon's weight shows: anticipation before heavy swings, overshoot and settle after them. Light weapons skip the overshoot.
- Gear and cloth follow the body (M, 2026-12-18), and no weapon clips through the body or cape in idle.
- Clip timing equals the `AttackData` timing exactly: the game retimes the clip so its contact marker lands on the `AttackData` contact tick (section 5a, rule 5), as already required for PR 32.
- Grips are held to measurable limits (section 5b).
- **The chest's breathing pauses for a blow** (PROPOSED, not built). The motion fades from the windup's first tick, as it does in a dodge, is down to a third or less on the contact tick at base attack speed, and returns in the recovery. The sound and the cold breath go on. In a standing, unarmed hero it changes the gap between the hands by up to 1.7 cm rested, 3.3 cm in a long fight and 5.2 cm when he is spent, against the 2.0 cm grip limit; in a long fight it would also swing an axe head about 7 cm off its path. In the holds, where he does breathe, hand IK runs after the breath, so the grip stays shut.

## 5a. Strike readability and clip match (PROPOSED, 2026-12-20)

Section 3 promises that every hit lands where the weapon visibly passed. This section turns that into numbers that Animation can key to and QA can measure, using the swing-match test below.

**References and the qualities matched.** (1) M's decisions: hit-stop 0 ms (2026-12-18), the mocap look for every weapon skill (2026-12-19), the classic ARPG weapon holds (2026-12-20), and the two-handed axe carried across the chest with the head above the right shoulder (2026-12-21). (2) Genre principle: in the best isometric ARPGs a basic melee swing is a wide, mostly horizontal arc at the height of the enemy's body, so the trail on screen and the damage area are the same shape; the finisher is a vertical chop whose landing point is the centre of the effect. (3) Real long-axe use (`docs/animation/weapon-handling.md`): the body turns first and the blade comes last, with no stop at the top.

**Rules for every melee strike clip** (one row per `AttackData`):

1. **Contact marker.** Sweep: the frame the `WeaponTip` crosses the aim line. Thrust: the frame of full extension, with the tip within 15° of the aim line. Chop: the frame the head comes down to 0.3 m above the floor.
2. **Body band.** Across the whole `HitShape` arc the tip stays between 0.3 m and 2.0 m above the floor (the body of a man-sized enemy), with 0.05 m tolerance. Whatever arc the blade passes above 2.0 m is windup, not hit area.
3. **Reach.** At the contact marker, the tip's horizontal distance from where the hero's root stood on the clip's first frame is at least the shape's range minus 0.3 m. So a step into the blow counts; a magnetism lunge is not part of the clip and does not.
4. **No built-in hit-stop.** Tip speed on the contact frame is at least 50% of its peak strike speed (QA's test in `tools/animation/tests/test_keyed_motion.py`).
5. **Retiming.** The game plays the windup part of the clip (start to contact marker) at rate `clip contact / AttackData windup` and the rest at rate `clip recovery / AttackData recovery`, so the contact marker always lands on the contact tick. Both rates must stay between 0.75 and 1.5; outside that the motion looks fast-forwarded or slowed, and the clip is re-keyed instead.

**Worked example, historical: the v3 keyed two-handed axe clips (PR 54, commit 2845441), superseded by the re-keyed clips of commit cf8e60b in the melee ranges table below.** Kept to show how the rules are applied. **Current state of the cf8e60b clips:** rule 3 (reach) and rule 5 (retime) are measured below; rules 1 (contact marker on the aim crossing), 2 (body band) and 4 (contact speed) have **not yet been measured** on the re-keyed clips and are pending, owner Animation, on #80 (Sparth) and #79 (skeans). Until then no verdict on those three rules applies to the current clips. Tip position from `keyed_motion.blade_track`, turned by the keyed trunk yaw, with the chest taken at 1.35 m above the floor and the root under the chest. Angles are measured from the aim line, + to the hero's right. Heights and reaches at each angle are the nearest sample at 240 Hz; times are at the 120 Hz physics tick.

| Clip | Planned combo hit | Tip at +75° / 0° / -75° (height, reach) | Contact marker vs aim crossing | Verdict |
| --- | --- | --- | --- | --- |
| `twohand_cut` (1.10 s) | Hit 1, right-to-left sweep 150° | 2.51 m, 0.65 m / 1.85 m, 1.28 m / 0.24 m, 1.39 m | Keyed 0.55 s; the tip crosses the aim line at 0.49 s, 7 ticks earlier | Fails rules 1, 2 (above 2.0 m from +75° to about +8°, and 0.24 m at -75°) and 3 (1.28 m at the crossing). The right half of the arc is above the head and inside 0.8 m, so a mob there would be hit by a blade that never came near it. Re-key: keep the diagonal cut from the high guard that the weapon sheet describes, but let the head drop into the body band during the windup, before it reaches +75°, then cross ±75° at 0.8 to 1.6 m. |
| `twohand_rising` (1.00 s) | Hit 2, left-to-right sweep 150° | 1.99 m, 1.30 m / 1.02 m, 1.54 m / 0.13 m, 1.29 m (at -75°) | Keyed 0.50 s; aim crossing 0.45 s | Fails rules 1 and 3 (1.54 m at the crossing) and rule 2 at both ends: 0.13 m at -75°, and 1.99 m at +75° is at the edge of the band (2.02 m at the 120 Hz sample). Move the marker to the crossing, start the rise from knee height, and extend the arms. |
| `twohand_jab` (0.70 s) | none | butt end, 0.46 m reach, 5.7 m/s peak | | A butt jab, not the overhead chop that hit 3 needs. Keep it unassigned for a later skill. A `twohand_chop` clip is still missing. |

Peak tip speeds (32.1 and 24.0 m/s) and contact speeds (19.8 and 16.7 m/s, 62% and 70% of peak) pass rule 4. Retiming with the aim crossings as markers: `twohand_cut` windup 0.49 / 0.40 = 1.23, recovery 0.61 / 0.45 = 1.36; `twohand_rising` 1.13 and 1.22. Both pass rule 5 against the axe's first timing, 0.40 / 0.45 s. At today's 0.25 s both fail it (1.96 and 1.80), so they have to be re-keyed for the combo.

**Reach for the two-handed axe (DECIDED, changes spec 0002).** The sum, from the keyed sparth in `keyed_motion.py` (1.50 m haft: the lower hand holds it 0.20 m up from the butt, 1.30 m from the blade; sliding that hand down to the butt for a big swing adds the 0.20 m):

| Part | Metres |
| --- | --- |
| Both hands on the haft, arms extended forward of the chest | 0.6 |
| Lower hand to blade tip, before the slide | 1.3 |
| Lower hand slid down to the butt for a big swing (section 5) | +0.2 |
| Step into the blow | +0.4 |
| **Best tip reach a real body can show** | **2.5** |

The v3 clips reached only 1.28 m (`twohand_cut`) and 1.54 m (`twohand_rising`) at the aim crossing; the re-keyed clips in the table below reach 2.11 to 2.23 m. Spec 0002's 3.0 m would need a 2.7 m tip reach under rule 3, more than the 2.5 m best case. M approved on 2026-12-20 cutting the two-handed axe to **2.5 m** and setting every melee weapon's range from how it is really held and swung (see the table below). Section 1's Warrior fighting range is now 0 to 2.5 m and magnetism reaches out to 4.5 m; the Leap (5 m) and the 7 to 8 m gap-closers cover the difference. DPS is unchanged because range does not enter it.

**Melee ranges (DECIDED by M, 2026-12-20).** Each range is the clip's measured reach at its `contact` marker plus 0.3 m (rule 3), **rounded down to the nearest 0.1 m** (PROPOSED, 2026-12-21; M approved ranges from real reach, and this rounding is how Design applies it), so every row meets rule 3. The one exception is the Sparth, whose 2.5 m M fixed for all three hits. The three rows changed by the rounding (Targe 0.9 m, skean jab 1.3 m, skean slash 1.2 m) are PROPOSED. Reach is from the hero's root on the clip's first frame to the weapon's farthest point; the measurements and contact frames are copied from `docs/animation/weapon-handling.md` (PR 54, commit cf8e60b). `AttackData` takes the range from this table. It does **not** take its timing from the clip: the windup and recovery stay `AttackData`'s own (spec 0002, PLACEHOLDER until the tempo pass, #67), and the clip is retimed to them by rule 5. The contact frame column is only what rule 5 divides by. Reaches are re-measured after the rebuild on the new body (2026-12-20); the weapon rework thread flags any later move over 5 cm and this table is updated.

| Weapon | Attack (clip) | Contact frame (60 fps) | Reach at contact (m) | Range (m) |
| --- | --- | --- | --- | --- |
| Sparth (two-handed axe) | Hit 1 cut (`twohand_cut`) | 32 | 2.23 | 2.5 |
| Sparth | Hit 2 rising cut (`twohand_rising`) | 29 | 2.11 | 2.5. PLACEHOLDER: the clip is 0.09 m short of rule 3, so its reach clip test is expected to fail until the re-key on #80 lands |
| Sparth | Hit 3 chop (`twohand_chop`) | 32 | 2.21 | 2.5 |
| Sparth | Butt jab, later skill (`twohand_jab`) | 18 | 1.12 | 1.4 |
| Bearded axe (one-hander) | Hit 1 cut (`sword_a_targe`) | 15 | 2.15 | 2.4 |
| Bearded axe | Hit 2 cut (`sword_b_targe`) | 15 | 1.63 | 1.9 (was 1.8 before the rebuild on the new body) |
| Bearded axe | Lunge thrust (`sword_c_targe`) | 39 | 2.90 | 3.2 (the lunge travels) |
| Targe | Shield bash (`shield_bash`) | PLACEHOLDER: no contact marker yet (#106) | 0.69 (rim) | 0.9 (0.99 rounded down; was 1.0). PLACEHOLDER until #106 marks the contact frame, so rule 5 can't be computed yet |
| Skeans (paired daggers) | Jab (`skean_jab`) | 12 | 1.07 | 1.3 (1.37 rounded down; was 1.4). #79 may re-key for more reach |
| Skeans | Slash (`skean_slash`) | 20 | 0.99 | 1.2 (1.29 rounded down; was 1.3) |
| Skeans | Thrust (`skean_thrust`) | 19 | 1.10 | 1.4 |
| Bow, wand, staff | Ranged | | | Unchanged (spec 0002) |

Shape angles (150°, 120° and so on) stay as in sections 3 and 4; the radius (arcs, spins) or length (chops, thrusts) is always this table's range, never range plus an extra. The chop's landing circle is extra area at the far end of the cone, inside the range. Magnetism's reach + 2.0 m uses these ranges.

**Replaced for the basic attack on 1 Jan 2027:** the axe's windup is now 0.25 s and its recovery 0.60 s. That is past rule 5's limit for these three clips, so, as the last line below asks, the basic attack got a clip of its own, keyed at that timing (`tools/animation/key_axe.py`, `docs/animation/heavy-blow-timing.md`). The sums below stay as the worked example of rule 5 and for the combo, which is not built yet.

**Worked retime, the three Sparth hits against spec 0002's first axe timing (windup 0.40 s, recovery 0.45 s).** Clip lengths from `docs/animation/weapon-handling.md` (PR 54); contact frames from the table above.

| Clip | Length | Contact (frame / 60) | Windup rate (contact / 0.40) | Recovery rate ((length - contact) / 0.45) | Rule 5 |
| --- | --- | --- | --- | --- | --- |
| `twohand_cut` | 1.10 s | 0.533 s | 1.33 | 1.26 | pass |
| `twohand_rising` | 1.00 s | 0.483 s | 1.21 | 1.15 | pass |
| `twohand_chop` | 1.15 s | 0.533 s | 1.33 | 1.37 | pass |

The example's point: a tester asserts the contact where `AttackData` puts it, never where the clip has it. **Today that is 0.25 s (tick 30 at 120 Hz, tick 15 at 60 Hz, ± 1 tick)**, and DPS stays 18 / 0.85 = 21.2. Rule 5's limits in the other direction: `twohand_cut` and `twohand_chop` leave it once the windup is under 0.533 / 1.5 = 0.356 s, `twohand_rising` under 0.322 s. At 0.25 s their windups would run at 2.13, 2.13 and 1.93, so the combo's hits are re-keyed, not sped up.

**Paired daggers (PROPOSED).** The keyed clips have a lead-hand jab (`skean_jab`) and a main-hand forehand slash (`skean_slash`, crosses ±45° in 0.10 s). Hits 1 and 2 above now use those, which keeps the left-right alternation without a reverse-grip slash. The reverse grip moves to skills (downward stabs). The cross cut is still missing. Rules 1 to 3 apply when the dagger `AttackData` is written (not an Alpha weapon): today `skean_jab` points 23° off the aim line at contact (fails rule 1's 15°), and the tips reach only 0.67 m (slash) and 0.85 m (jab), so the dagger ranges must be set from re-keyed clips, not the other way round. The re-keyed clips now set them (melee ranges table above).

## 5b. Grips you can measure (PROPOSED, 2026-12-20)

Section 5 says hands are locked to the weapon with IK. These are the numbers that make that testable. They use the measurements Animation's `tools/animation/clip_checks.py` (PR 54) already takes and its constants (`WRIST_LIMIT` 70°, `GRIP_LIMIT` 2.0 cm), so the strike and grip limits here and in the tool are one set of numbers. The 10° hold limit is new: Animation adds it as its own constant, so holds stop passing at 70° (#89). Today the tool fails a clip only on the wrist: it reports the grip gap (to the nearest point of the weapon, for both hands) and the collarbone turn but does not fail on them. Making it fail on those two, with the gap measured to the socket of each hand the weapon uses, is #89; until then the grip and collarbone test lines below are pending.

| Check | Limit | Clips | Why |
| --- | --- | --- | --- |
| Grip gap: palm skin (knuckle line and palm pad) to the handle surface, where the hand sits: at its socket, or along the handle during the slides section 5 allows. `grip_off` counts on the two-handed axe always, and on the staff only while section 5 puts a hand on it | ≤ 2.0 cm on every frame (`GRIP_LIMIT`) | Every clip that holds the weapon: idle, walk, run, carry, attacks, hit reactions, dodges | A gap of a few centimetres reads from the game camera as a floating hand. PR 32's warrior misses the haft by 49 to 58 cm in idle; once #89 lands, this check fails that clip. |
| Wrist in holds: flexion and deviation, each measured from the hand in line with the forearm | ≤ 10° on every frame (number PROPOSED, 2026-12-25; the straight wrist is DECIDED by M, 2026-12-21) | Stand, walk and run holds, every hand that holds a weapon, shield or focus | M: the wrist is locked in line with the forearm. PR 32's straight-wrist build (1fa4201) reports 0 to 10° in game, so the limit is reachable, and it leaves no room for a visible bend. |
| Wrist in strikes: flexion or deviation from the rest pose | ≤ 70° on every frame (`WRIST_LIMIT`) | Attacks, casts, bow draw, hit reactions, dodges | Past about 70° a real wrist cannot carry a weight, and the forearm skin pinches (#64). |
| Collarbone (`LeftShoulder` / `RightShoulder`) turn | ≥ 5° in any clip where that hand rises above the chest (`clip_checks.py` reports 0 for a collarbone that is never posed) | Attacks, bow draw, staff casts | A hand raised overhead with an unposed collarbone gives the stiff, code-keyed shoulder that M rejected (2026-12-19). |

Worked example, strike: `twohand_rising` peaks at a 77° wrist (#80), so today it fails the strike wrist line as well as rule 3's reach; both are fixed by the same re-key.

Worked example, hold: on PR 54's build fc10aa5 the two-handed axe's right wrist bends 36° in stand, 52° in walk and 54° in run (Game Director's measurement, 2026-12-25). All three passed the old 70° line and look bent on screen; all three fail the 10° hold line, which is what M asked for.

## 6. Proposed changes to the skill list

1. Bulwark: Second Wind becomes **Shield Rush** (tier 1 gap-closer). Second Wind's heal becomes a Bulwark passive: "blocking a hit heals 1% of life."
2. Ravager: Rend becomes **Headlong** (tier 1 gap-closer). Headlong hits Bleed and cut Armor by 20% for 6 s, as Rend did.
3. Warcry: Gallowglass Charge moves to tier 1 next to Battle Shout.
4. Rogue: Cutthroat Step moves to tier 1 next to Twin Cut.
5. Sundering Strike (core) is tagged as an overhead chop: 40° cone plus the 2 m shockwave where the axe lands.
6. Cleave (Ravager starter) is tagged as a horizontal sweep, 240°.

The Warrior keeps four mobility-type skills (Leap plus three charges) against the Ranger's two and the Mage's one, which fits "melee engages up close".

## Out of scope

Exact timings and speeds (tempo pass), passive numbers, gear and stats (Gear thread), combat-feel research (Combat feel thread), mob behaviour (Mobs thread), the second weapon sets' full skill kits.

## How to test

**Unit tests (Gameplay):**

- Each `HitShape` kind includes targets inside and excludes targets outside (arc edge, cone edge, line width, capsule ends).
- **Shape matches swing (one test per melee `AttackData`).** Step the attack's clip frame by frame through its contact window and read the `WeaponTip` position, flattened to the ground and taken relative to the hero. Every sample lies inside the `HitShape` within 0.15 m; the samples cover the shape's sweep within 10° at each end; for a sweep, the tip passes the shape's sides in its `sweep direction` order. This turns "hits what the weapon passed through" into a CI check.
- A sweep hits enemies in blade order across its contact window and each enemy once; a thrust hits all targets on one frame.
- The chest's breathing (not built): at exertion 0, 0.5 and 1, on the contact tick of the axe, bow and staff basics, the breath layer turns and moves each hand by at most a third of its largest effect in a standing hero. At least 95% of it is back 1 s after the recovery ends.
- Magnetism: a target 1.9 m beyond reach in the cone is reached by contact; 2.1 m is not; a wall between stops it; windup time is the same with or without the lunge.
- Gap-closers: every row's distance / speed is at most 0.3 s (≤ 18 ticks at 60 Hz, ≤ 36 at 120 Hz), and travel ends on the tick count in the table ± 1 physics tick; from 8 m the Warrior is in melee reach of the target in under 1.0 s, counting from the press; Shield Rush and Gallowglass Charge stop at the target's edge; Headlong ends at full distance past the target; Cutthroat Step ends 0.5 m past the target's far edge; the target is the spec 0003 §4 pick, cone fallback included; input buffered during travel fires on arrival; knockback does not move the hero during travel.
- Combo: three attacks in a row play hits 1, 2, 3; a gap of 36 ticks at 60 Hz (72 at 120 Hz) after the last hit's end tick resets to hit 1, and 35 / 71 does not; chain DPS equals the per-hit table in section 4 (axe 21.18, staff 17.14) and spec 0002 within 1%.
- One-handed axe slide (DECIDED by M 2026-12-26, numbers PROPOSED; when the one-hander is built, #115): started from stand, the hand is at `grip_main` (± 1 cm) by tick 6 of the windup at 60 Hz and tick 12 at 120 Hz, ± 1 tick; it stays there through a three-hit chain; after the last hit, or a dodge in the windup, it is back at the hold position within 0.10 s of the return to stand, walk or run; it never moves more than 3 cm along the haft in 1/60 s; the contact tick is the same with and without the slide.

**Clip tests (Animation, `tools/animation/tests`, from sections 5a and 5b, one per melee strike clip).** They run in Python over clips baked at 60 fps, so they do not depend on the game's physics tick. They need PR 54's `tools/animation/keyed_motion.py` and `clip_checks.py` on `main` (tip track, wrist), and #89 for the grip and collarbone lines; QA runs each line once its tool is in:

- The contact marker is within ± 1 clip frame (1/60 s) of the aim crossing (sweep), full extension (thrust) or the floor touch (chop).
- Across the `HitShape` arc, every tip sample is 0.3 to 2.0 m high.
- Tip reach at the contact marker is at least range - 0.3 m.
- Tip speed on the contact frame is at least 50% of peak.
- Both retime rates are between 0.75 and 1.5 against the clip's `AttackData`.
- Grip gap ≤ 2.0 cm (pending #89) for every hand section 5 puts on the weapon at that moment, measured where the hand sits, on every frame of every clip that holds it, idle, walk and run included.
- One-handed axe grip (numbers PROPOSED, pending #89): the hand is within 1 cm of 7 cm from the butt on every frame of an attack clip, and 17 to 20 cm from the butt on every frame of a stand, walk or run clip.
- Staff casts (DECIDED by M 2026-12-26, check pending #89): the left hand is within 2.0 cm of the handle at `grip_off` from the first frame the staff head moves forward until the contact marker. PR 32's mage clips cast with the left palm open: the hand never comes closer to the staff than 37 cm in `attack_basic` and 13 cm in `fireball` (63b6ca8, knuckle to staff axis), so both fail this until they are re-keyed (PLACEHOLDER, #195).
- Fist closed (rule DECIDED by M 2026-12-21; check pending #89): in every hold clip each weapon hand's fingers wrap the handle and the thumb tip lies over the index or middle finger, never along the handle. Animation's `regrip.py` (PR 54) closes each hand this way; turning it into a failing check is added to #89 (pending until then).
- Hold clips (stand, walk, run per weapon) pass the hold rules doc's rows in `hold_checks.py` against `hold_spec.json` (paths in section 5); for the two-handed axe that is the across-the-chest carry. A row the build can't meet is listed by Animation, not loosened here.
- Wrist in holds (stand, walk, run): ≤ 10° flexion and ≤ 10° deviation from in line with the forearm, on every frame, for every hand that holds an item (pending #89).
- Wrist in every other clip that holds a weapon: ≤ 70° on every frame; collarbone turn ≥ 5° (pending #89) in any clip where that hand rises above the chest.

**Playtest (QA, per class, on the test floor with five chasers):** can a new player name the class from a muted, silhouette-only clip? Does the Warrior reach the pack in under a second from 8 m? Does every swing hit what the weapon visibly passed through, and nothing it did not? Turn on the hit-shape overlay and check it against the weapon trail. The overlay is drawn 1.0 m above the floor, at the middle of the body band, not on the floor: from the 35.264° camera a trail at body height shows well above its ground point, so a floor overlay could never line up with it.
