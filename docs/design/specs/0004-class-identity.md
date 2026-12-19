# Spec 0004: Class identity: fantasy, gap-closers, cleave and weapon grips

Owner: Design · Builds: Gameplay (hit shapes, lunges, combos), Art (grips, clips, trails), Audio (per-class sound) · Status: approved by M on 2026-12-19

Builds on decision 0001 (three classes, trees, dodges) and the skill list in the combat doc's Skills tab. Amends spec 0002 where marked. Timings stay placeholders until the tempo pass (M, 2026-12-18).

## Goal

Each class plays like its fantasy from the first ten seconds on a blank test floor, with no gear and no talents. You should be able to tell the three classes apart from a silhouette, from the sound alone, and from how they handle a pack of five.

## 1. Fantasy in one line each

| | Warrior (Gallowglass) | Ranger (Kern) | Mage (Solasi) |
| --- | --- | --- | --- |
| Fantasy | "I crash into the pack and break it." | "I am never where the blow lands." | "I shape the field, then set it off." |
| Fighting range | 0 to 3 m. Always closes the gap. | Bow 8 to 14 m. Daggers dart in to 2 m and out again. | 8 to 12 m. Holds ground, Blinks when pressed. |
| Tempo | Heavy, committed swings with long follow-through. | Quick and steady; stands still to aim, moves between shots. | Deliberate casts, then a payoff burst. |
| How it beats a pack | Charges in, wide cleaves, builds Momentum. | Lines up shots through the pack, kites, traps the lane. | Chills or burns the pack, then triggers a reaction (Shatter, Overload, spreading Ignite). |
| Signature mechanic (decided) | Momentum | Steady Aim | Elemental reactions |
| Silhouette | Broad, low stance, weapon across the body. | Lean, side-on, bow arm out or blades low. | Upright, staff planted or held out, glowing head. |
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

**Melee magnetism (every Warrior strike and every dagger strike, basic attacks included):** if the targeted enemy (under the cursor, or the nearest one in a 60° cone toward the aim point) is out of reach but within reach + 2.0 m, the windup carries the hero forward to it. The lunge happens inside the windup, so windup time does not change. It never passes through walls or other enemies and never moves the hero toward an enemy behind them. In click-to-move mode the hero still walks into range first (spec 0001); magnetism covers the last 2 m.

**Gap-closer skills.** Three are new or moved; the rest exist in the Skills tab.

| Skill | Tree, tier | Change | Travel | Arrival |
| --- | --- | --- | --- | --- |
| Shield Rush | Warrior Bulwark, tier 1 | New. Replaces Second Wind (its heal moves into a Bulwark passive) | 7 m at 28 m/s, shield first | Stops at the first enemy: knocks the group back 1.5 m in a 2 m circle, staggers the target 1 s |
| Headlong | Warrior Ravager, tier 1 | New. Replaces Rend (its Bleed and armour cut move onto Headlong hits) | 8 m at 30 m/s, through enemies | Cuts everything along the path (a 1.2 m wide capsule), ends with a 180° sweep |
| Gallowglass Charge | Warrior Warcry, tier 1 | Moved up from a later tier | 8 m, as written | As written (stagger) |
| Cutthroat Step | Ranger Rogue, tier 1 | Moved up from a later tier | 6 m, as written | Appears behind the target and strikes |
| Leap (dodge) | Warrior, all | Unchanged: still the 5 m, 50% damage-reduction dodge from #17 | | Can be aimed at a pack to get in, but deals no damage |

All three Warrior gap-closers: aimed at the enemy under the cursor, otherwise full distance toward the cursor; the hero cannot be stopped or knocked back while travelling but still takes damage; travel time is at most 0.3 s; any input buffered during travel fires on arrival (spec 0002 buffer rules).

Ranged classes do not get gap-closers. Their escapes stay Dash, Blink, Smoke and Shadow, and Glacier Shell.

## 3. Cleave follows the swing

**Rule:** the hit shape is the path the weapon travels in the animation. If the clip swings the axe from right to left across the front, the hit is an arc across the front, and enemies on the right are hit a moment before enemies on the left. Every melee skill picks one of these shapes:

| Swing family | Hit shape | Used by |
| --- | --- | --- |
| Horizontal sweep | Arc around the hero, width set by the skill | Axe and sword basics (150°), Cleave (240°), Headlong's finish (180°) |
| Overhead chop | Narrow 40° cone to reach + 0.5 m, plus a circle where the blade lands | Axe combo finisher, Sundering Strike (2 m shockwave) |
| Thrust | Line, 0.8 m wide, to reach + 1 m, passes through | Shield Bash, dagger stabs, staff thrust cast |
| Spin | Full circle at reach | Reaper's Spin |
| Slam | Circle around the impact point | Shield Rush arrival, Bulwark slams |
| Charge path | Capsule along the travel line | Headlong |

- **Full damage to everything in the shape.** No falloff for secondary targets, so cleave reads clearly; balance is done through shape size and cooldown.
- **Swept hits (amends spec 0002).** A sweep or spin applies its hits over a short contact window, at most 0.08 s for basics, in the order the blade passes each enemy. Thrusts, chops and slams keep the single contact frame from 0002. Sound, flash, number and knockback still fire on the frame each enemy is struck, so input still matches output on every hit.
- **Data.** A `HitShape` resource (kind, radius, angle, width, length, sweep direction, contact start and end) sits on each `AttackData`. **The `HitShape` on the `AttackData` resource is the single source of truth** for where and when an attack hits (one file per attack, for example `data/attacks/warrior_axe_basic_1.tres`). Art authors the clip's contact markers from those values, never the other way round, so the debug overlay of the shape must line up with the weapon trail. Every weapon scene carries a `WeaponTip` marker node at the far end of its striking edge (axe blade, sword point, shield face, staff head), so tests can read where the weapon actually went. Root-motion distance in lunges and charges equals the gameplay distance exactly.

See [class-identity-hit-shapes.svg](../images/class-identity-hit-shapes.svg) for the shapes from above.

## 4. Basic attacks become short combos

So that holding attack does not repeat one identical swing, each weapon cycles through a short string. The chain resets after 0.6 s without attacking. Average damage per second stays at spec 0002's values; the finisher hits harder and the openers a little lighter.

| Weapon | Hit 1 | Hit 2 | Hit 3 (finisher) |
| --- | --- | --- | --- |
| Two-handed axe | Right-to-left sweep, 150° | Backhand left-to-right sweep, 150° | Overhead chop: cone + landing circle, heavy knockback, camera kick, +1 Momentum |
| One-hander + shield | Forehand slash, 120° | Backhand slash, 120° | Shield punch (thrust line), short stagger |
| Paired daggers | Main-hand stab (thrust) | Off-hand reverse-grip slash, 90° | Cross cut, 120°, crit chance +10% |
| Bow | Same shot each time (consistency is the Ranger's fantasy; Steady Aim provides the build-up) | | |
| Staff | Cast from a right-side swing | Cast from a left-side swing | Cast from a forward thrust; the bolt is the same each time |
| Wand + focus | Flick | Flick | Flick (no variation needed; it is fast) |

## 5. The weapon is part of the body: grips and animation rules

**Every weapon model carries three sockets** (part of the gear standard): `grip_main` (dominant hand), `grip_off` (second hand, if any) and `tip` (trail start, projectile spawn, impact point). Hands are locked to these with IK in every clip, including idle, walk and hit reactions. A hand never floats free of a two-handed weapon.

| Weapon | Grip | Idle and move | Attack motion |
| --- | --- | --- | --- |
| Two-handed axe | Lead hand a third of the way down the haft, rear hand at the butt. The lead hand slides down to the butt during big swings for reach. | Low, wide stance; haft angled across the body, head low on the dominant side. Walks with the weight forward. | Hips turn first, then shoulders, then arms, and the axe head comes last. The follow-through carries the body a quarter-turn past the target before recovering. |
| One-hander + shield | Sword in the dominant hand; shield strapped on the forearm, held across the chest. | Shield up and forward in every pose, sword cocked back at the hip. | Short, tight slashes from behind the shield; the shield never drops below the chest during attacks. Bashes lead with the shoulder. |
| Bow | Bow hand in the middle of the grip, arm straight; draw to the jaw. | Bow held low and slanted when moving; head and eyes up. | Draw, anchor, release. When aiming, the upper body turns to the cursor while the legs keep their own pose, so moving shots do not skate. |
| Paired daggers | Main hand forward grip, off hand reverse grip (blade along the forearm). | Crouched, on the balls of the feet, blades low and close. | Quick steps in and out; each strike starts from the legs. |
| Staff | Both hands, spread at shoulder width; the head is the focus of the spell. | Upright; the staff planted beside the hero at rest, carried diagonally when moving. | Spells come from the staff head (the `tip` socket), never the hand. Ground spells (Frost Nova, Pyre) plant the butt into the floor. The head glows during windup. |
| Wand + focus | Wand pinched in the dominant hand; focus held at chest height in the other. | Wand down, focus glowing faintly. | Small, fast flicks; the focus brightens when Mana Shield absorbs a hit. |

Other rules for every class:

- Weapon trail on every melee swing and staff gesture, tinted by damage type (Physical is a pale silver).
- The weapon's weight shows: anticipation before heavy swings, overshoot and settle after them. Light weapons skip the overshoot.
- Gear and cloth follow the body (M, 2026-12-18), and no weapon clips through the body or cape in idle.
- Clip timing equals the `AttackData` timing exactly (contact markers equal contact times), as already required for PR 32.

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
- Magnetism: a target 1.9 m beyond reach in the cone is reached by contact; 2.1 m is not; a wall between stops it; windup time is the same with or without the lunge.
- Gap-closers: from 8 m the Warrior is in melee reach of the target in under 1.0 s, counting from the press (Shield Rush and Headlong each arrive within 0.3 s); stop at the first enemy (Shield Rush) or pass through (Headlong); input buffered during travel fires on arrival; knockback does not move the hero during travel.
- Combo: three attacks in a row play hits 1, 2, 3; a 0.6 s gap resets to hit 1; average DPS over the chain equals spec 0002 within 1%.

**Playtest (QA, per class, on the test floor with five chasers):** can a new player name the class from a muted, silhouette-only clip? Does the Warrior reach the pack in under a second from 8 m? Does every swing hit what the weapon visibly passed through, and nothing it did not? Turn on the hit-shape overlay and check it against the weapon trail.
