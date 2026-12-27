# Spec 0007: Test mobs (training dummy and melee chaser)

Issue: #6 · Owner: Gameplay (rules), Animation and Art (body and motion), Audio (sound), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. Both mobs already stand in the main scene; this spec sets their real numbers and six rules the chaser needs.

**Decided by M:** the chaser warns with a wind-up of at least 0.4 s and a red ground marker, and its wind-up has its own sound; the dummy wobbles with a dry wood and straw thud; Sluagh bleed black ichor, never red (2026-12-18). Zones have a fixed level, so mobs never scale to the hero. Standing still must be punished (2026-12-26).

## Goal

The chaser is the ordinary enemy that every other enemy is measured against. One is easy. Three make you move. Seven make you use your dodge. Every blow you take should be one you could see coming, and could have avoided.

**References and the qualities matched.** (1) M's rules above. (2) Spec 0003: what you see is what hits; a dodge pressed when the warning starts is always in time. (3) Doc 04 of the fundamentals: skill beats stats. (4) Genre principle: in the best isometric ARPGs a basic mob is simple alone, and the danger comes from how several of them arrive and surround you.

## What is wrong today

Measured in the running game (`main` at c60b833, 27 Dec 2026, real player scene, 60 Hz) with nobody able to die. A scripted hero with the axe plays four ways: **stands** and swings; an **average player**, who sees 7 wind-ups in 10 and reacts after 0.35 s; a **sharp player**, who sees all and reacts after 0.25 s. The two players step out of a swing they have seen, and swing when it is safe. Scripts: project files, `design/chaser_probe/`.

| # | Today | Why it matters | Rule |
| --- | --- | --- | --- |
| 1 | A sharp player who only walks takes **0 blows a minute** from three chasers and 2 from seven | One step always beats the swing, so the dodge has no job | 3 |
| 2 | Of seven chasers sent from one side, **2 or 3 never strike once** in 20 s. They push against the backs of the others | Harder packs, which M approved, are only half there | 5 |
| 3 | Up to **4 blows land within 0.25 s** | 40% of a level 1 hero's life in one blink | 6 |
| 4 | An arrow from 12.5 m away hits a chaser and it **never reacts**. A chaser that is hit while the hero is more than 12 m off forgets him | A bow (12 m range) kills a pack for free | 7 |
| 5 | Tapping a movement key after each swing gives **144 axe swings a minute instead of 72** | Damage doubles, so no life or balance number holds | Spec 0002, "Moving never makes him attack faster" |

## Rules for the chaser

1. **States.** Idle, chase, wind-up, recover, flinch, dead, as built in `ChaserBrain`.
2. **Chase.** It walks straight at the hero and starts its wind-up when their middles are 1.6 m apart or less.
3. **The place is locked, and it is where the blow lands.** On the wind-up's first tick it picks a circle of radius **1.0 m**, its centre **1.4 m** in front of the chaser, straight toward the hero. The circle never moves after that, and the chaser doesn't walk. Its body finishes turning to face the circle within 0.15 s. On the contact tick, a hero whose middle is inside the circle is hit; anywhere else he is not. This is the rule `CreatureMob` already follows.
4. **The wind-up holds its ground** (spec 0002). A hit rocks it and flashes, but doesn't stop or push it. Outside a wind-up, a hit makes it flinch for 0.25 s and the weapon's knockback moves it.
5. **Walk round, don't queue.** A chasing chaser with another chaser less than 1.1 m away and within 70° of its path walks round the hero at the distance it has, away from the one in its way, until its path is free. If it has moved less than 0.6 m in 1.0 s, it tries the other way round.
6. **One after another.** Two chasers never begin a wind-up at the same hero within **0.15 s** of each other. The later one waits in reach, facing him. So at most two blows land in any 0.25 s, and ten chasers is the most that can keep one hero busy. Heavy attacks (bruisers, bosses) neither wait nor make others wait.
7. **Waking up and giving up.** It notices the hero within 12 m, or when it takes damage from any distance. The first to notice calls: every idle chaser within 6 m of it joins 0.2 s later. While the hero is within 20 m it never forgets him, also after a flinch. Farther than 20 m for 3 s, it stops where it is. It doesn't heal.
8. **Death.** The body stops blocking and being a target on the killing tick, and a wind-up in progress ends with no blow. It stays 1.5 s. Which death it plays (normal or overkill, by damage type) is #24's table.

## Rules for the dummy

It never moves, never dies (damage stops at 1 life), and is not pushed. Every hit makes it wobble: it tilts at least 6° away from the attacker, 10° for a heavy hit, starting on the hit tick, and settles within 0.5 s. After 4 s without a hit it is back to full life and its meter clears. The meter shows damage per second over the last 5 s.

## Numbers

Life and damage come from `data/balance/fundamentals.json` (mob level 1 on the test floor); nothing else may hold a copy. The rest goes in one resource, `data/enemies/chaser.tres`.

| Value | Today | New | Why |
| --- | --- | --- | --- |
| Life, level 1 | 40 | **80** | 3.8 to 4.5 s of basic attacks to kill, for every class (spec 0002) |
| Damage, level 1 | 8 | **10** | 10% of a level 1 hero's life |
| Wind-up | 0.6 s | 0.6 s, tick 36 / 72 | M's minimum is 0.4 s |
| Recovery | 0.8 s | **1.0 s** | One blow every 1.6 s, as the fundamentals assume |
| Where the blow lands | Within 1.6 m, any side, moving with it | **Circle, radius 1.0 m, centre 1.4 m ahead, locked** | Rule 3 |
| Start of the wind-up | 1.6 m between middles | same | |
| Walk | 3.5 m/s | same | The hero runs at 6.0 m/s, so he can always leave |
| Body radius | 0.4 m | same | |
| Notice / call / forget | 12 m / none / unclear | **12 m / 6 m / 20 m for 3 s** | Rule 7 |
| Time between two wind-ups | none | **0.15 s**, 9 / 18 ticks | Rule 6 |
| Dummy life, reset, meter | 1,000, 4 s, 5 s | same | |

Ticks are given at 60 / 120 Hz.

### What it does to a fight

Blows that land on the hero in a minute. "New" has all the rules above; both columns already have spec 0002's attack-speed fix, so that only the chaser differs. Six fights of 20 s a cell. The Dash was used with the axe because no other weapon is playable yet; the Leap and Blink were not measured this way.

| Hero | 3 chasers: today | new | 7 chasers: today | new |
| --- | --- | --- | --- | --- |
| Stands and swings | 93 | 91 | 130 | **180** |
| Average player, walking only | 19 | 50 | 21 | 78 |
| Average player, with Dash | 19 | 29 | 13 | 34 |
| Sharp player, walking only | 0 | 8 | 2 | 9 |
| Sharp player, with Dash | 0 | 2 | 0 | 3 |

- **The dodge gets its job.** Today it saves the average player nothing against three chasers. Now it saves 4 blows in 10, and more than half against seven.
- **Playing well still wins.** A sharp player avoids nearly everything.
- **Standing still in a big pack costs about 40% more**, because all seven now reach him. Against a hero who does nothing, each of the seven landed 9 to 12 blows in 20 s, in all six fights.

**Worked example.** A level 1 Warrior (100 life, 34% of Physical damage removed) fights three chasers and hits one at a time. Three times 80 life is 15 swings. An average player with a Dash manages 57 swings a minute, so 16 s. At 29 blows a minute he takes about 8, of 6.6 each: **about 51 life**. It is a little less in play, because the pack shrinks. Hitting two at a time roughly halves it.

### Can you always get out?

The latest press that takes no damage, in ticks before the blow at 60 / 120 Hz, then in seconds, from 1.5 m between middles. This row replaces the chaser's in spec 0006 once rule 3 is built.

| | Walk away | Walk sideways | Leap away | Leap sideways | Leap over it | Dash or Blink, any way |
| --- | --- | --- | --- | --- | --- | --- |
| Today | 5 / 11, 0.09 s | 13 / 26, 0.22 s | 2 / 4, 0.03 s | 6 / 12, 0.10 s | 21 / 43, 0.36 s | Same tick |
| New | 17 / 34, 0.28 s | 18 / 36, 0.30 s | 9 / 17, 0.15 s | 9 / 18, 0.15 s | 9 / 19, 0.16 s | Same tick |

So a walk must begin within 0.3 s of the warning: possible, if you are watching. A dodge has at least 0.44 s, against a typical reaction of 0.25 s. A hero who begins an axe swing on the same tick as the wind-up is rooted for 0.40 s and can no longer walk out, but can still dodge. That is the choice this mob teaches.

## How it must read (Animation, Art, Audio)

The camera shows 60 px per metre at 1080p, and a metre of height is 49 px. The body is a capsule today: PLACEHOLDER. The chaser is a two-legged Sluagh with a long weapon (the bestiary proposes the Drowned Oarsman), so its motion comes from the licensed captured-motion libraries on the hero's pipeline, not from hand-keyed limbs.

| Moment | In one look | Must be true |
| --- | --- | --- |
| Chase | Heavy, leaning, wants you | 3.5 m/s with planted feet inside spec 0003's `foot_slide_max` |
| Wind-up, 0 to 0.48 s | The weapon goes **up** | Its tip is at least 0.6 m above the head (29 px) by 0.20 s and stays there. Feet planted |
| Strike, last 0.12 s | It comes **down** in the circle | On the contact tick the tip is 2.0 to 2.4 m from its middle, inside the circle |
| Recovery, 1.0 s | Spent: your turn | The weapon stays below the waist for the first 0.6 s |
| Hit in the wind-up | It takes the blow and keeps coming | The trunk rocks at least 10° from the hit tick; the weapon stays up |
| Hit outside it | It gives way | The trunk rocks at least 20° and a foot steps back |

- **Marker (M: red).** The full outline shows on the first tick and only the fill grows, as `AttackRing` does. A normal mob's ring is lighter than a heavy one: line 0.04 m wide at 75%, fill at 10%, against 0.07 m, 90% and 45%. With the heavy style, five chasers' fills add up to one solid red patch in which a bruiser's ring no longer stands out (checked at the game camera: project files, `design/chaser_probe/rings.jpg`, heavy style above, light below).
- **Sound.** One each for notice, wind-up, hit and death; the wind-up starts on its first tick and stops if the wind-up is broken. PR #223 builds these.

## Out of scope

Other mobs, ranks (magic, rare), pack sizes and where packs stand (World & Levels), ranged attackers, final models, damage types other than Physical, Stagger and other status effects (#22), death reactions (#24), loot and XP (#8), tempo (#67).

## How to test

Automatic, with the real player scene, at 60 and 120 Hz unless noted. Values are read from the data files, never copied.

- **Data:** one test asserts that `chaser.tres` matches the table, and that level 1 life and damage equal the fundamentals' (80 and 10).
- **Rhythm:** against an idle hero in reach, blows land every 1.6 s (± 2 ticks).
- **What you see is what hits:** on the contact tick a hero 0.95 m from the circle's centre is hit and one 1.05 m away is not, in eight directions. Moving the hero during the wind-up never moves the circle.
- **Escape:** every cell of the "New" row: pressed 2 ticks earlier, no damage; for Walk and Leap, 2 ticks later, he is hit.
- **Surround:** seven chasers spawned 4 to 6 m away inside a 100° arc, an idle hero, 20 s, six seeds, 60 Hz. Each chaser lands at least 8 blows. Today 2 or 3 of them land none.
- **One after another:** in the same fights, no more than 2 blows land in any 0.25 s, and no two wind-ups begin less than 9 ticks apart.
- **Waking:** a chaser hit from 14 m chases. An idle one 5 m from it joins; one 7 m away doesn't. A chaser hit while the hero is 15 m away still chases. With the hero 21 m away for 3 s it stops.
- **Standing still:** `test_standing_still.gd` still passes.
- **Dummy:** 2,000 damage leaves it at 1 life; it has not moved; it tilts away from the attacker on the hit tick and is upright 0.5 s later.
- **Clip check (Animation):** the "Must be true" column, measured on the bones in the game.

**Playtest (five minutes):** fight one, three, then seven chasers with each dodge. After each blow you take, say where it came from. If you can't, the warning has failed. Then stand in the pack and hold attack: you should lose.
