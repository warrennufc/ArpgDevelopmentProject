# Spec 0007: Test mobs (training dummy and melee chaser)

Issue: #6 · Owner: Gameplay (rules), Animation and Art (body and motion), Audio (sound), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. Both mobs already stand in the main scene; this spec sets their real numbers and the rules the chaser needs. It builds on spec 0006 (the dodge, PR #219) and the wind-up rule that PR adds to spec 0002, so #219 merges first.

**Decided by M:** the chaser warns with a wind-up of at least 0.4 s and a red ground marker, and its wind-up has its own sound; the dummy wobbles with a dry wood and straw thud; Sluagh bleed black ichor, never red (2026-12-18). Zones have a fixed level, so mobs never scale to the hero. Standing still must be punished (2026-12-26).

## Goal

The chaser is the ordinary enemy that every other enemy is measured against. One is easy. Three make you move. Seven make you use your dodge. Every blow you take should be one you could see coming, and could have avoided.

**References and the qualities matched.** (1) M's rules above. (2) Spec 0003: what you see is what hits; a dodge pressed when the warning starts is always in time. (3) Doc 04 of the fundamentals: skill beats stats. (4) Genre principle: in the best isometric ARPGs a basic mob is simple alone, and the danger comes from how several of them arrive and surround you.

## What is wrong today

Measured in the running game (`main` at c60b833, 27 Dec 2026, real player scene, 60 Hz) with nobody able to die, and with PR #222's dodge fixes added. A scripted hero with the axe plays four ways: **stands** and swings; an **average player**, who sees 7 wind-ups in 10 and reacts after 0.35 s; a **sharp player**, who sees all and reacts after 0.25 s. The two players step out of a swing they have seen, and swing when it is safe. Scripts: project files, `design/chaser_probe/`.

| # | Today | Why it matters | Rule |
| --- | --- | --- | --- |
| 1 | A sharp player who only walks takes **0 blows a minute** from three chasers and 2 from seven | One step always beats the swing, so the dodge has no job | 3 |
| 2 | Of seven chasers sent from one side, **2 or 3 never strike once** in 20 s. They push against the backs of the others | Harder packs, which M approved, are only half there | 5 |
| 3 | Up to **4 blows land within 0.25 s** | 32% of a level 1 hero's life in one blink, and 40% at the new damage | 6 |
| 4 | Damage from 12.5 m away gets **no reaction**. A chaser that is hit while the hero is more than 12 m off forgets him (damage given by script; no bow is playable yet) | Whoever fights from far off is ignored | 7 |
| 5 | Tapping a movement key after each swing gives **144 axe swings a minute instead of 72** | Damage doubles, so no life or balance number holds | Spec 0002, "Moving never makes him attack faster" |

## Rules for the chaser

1. **States.** Idle, chase, wind-up, recover, flinch, dead, as built in `ChaserBrain`.
2. **Chase.** It walks straight at the hero. When their middles are 1.6 m apart or less it stops, faces him, and starts its wind-up as soon as rules 4 and 6 allow.
3. **The place is locked, and it is where the blow lands.** On the wind-up's first tick it picks a circle of radius **1.0 m**, its centre **1.4 m** from its own middle, straight toward the hero. The circle never moves after that, and the chaser doesn't walk. Its body turns to face the circle at a constant speed and is done within 0.15 s. On the contact tick, a hero whose middle is inside the circle is hit; anywhere else he is not. A blow never lands through a wall.
4. **Hits on it.** In the wind-up, a hit rocks it and flashes, but doesn't stop or push it. Only Stagger, Stun, Freeze, death or a Warrior's Leap landing (spec 0006 rule 7) breaks a wind-up: the marker and the sound stop on that tick and no blow lands. Outside a wind-up, a hit makes it flinch for 0.25 s and the weapon's knockback moves it. After a flinch it may walk at once, but **the next wind-up never starts sooner than 1.0 s after its last blow**. Today a hit cuts that wait short, so hitting a chaser makes it attack faster.
5. **Walk round, don't queue.** This holds only while it is farther than 1.6 m from the hero. When a living mob stands in its way (edges less than 0.3 m apart, within 70° of its path), it walks round the hero at the distance it has, facing him, until its path is free. It goes to the side with less in the way; on a tie, left. If it has moved less than 0.6 m in 1.0 s, it tries the other way round.
6. **One after another.** Two chasers never begin a wind-up at the same hero within **0.15 s** of each other. When several are ready, the one that has waited longest goes first. So at most two blows land in any 0.25 s, and ten chasers is the most that can keep one hero busy. Heavy attacks (bruisers, bosses) neither wait nor make others wait.
7. **Waking up and giving up.** It wakes when the hero is within 12 m with no wall between them, or when it takes damage from any distance. A chaser that wakes this way calls once: every idle chaser within 6 m of it joins 0.2 s later, walls or not. One woken by a call doesn't call. While the hero is within 20 m it never forgets him, also after a flinch. Farther than 20 m for 3 s, it stops where it is. It doesn't heal.
8. **When the hero dies,** a wind-up in progress ends with no blow, and every chaser goes idle and has to notice him again.
9. **When it dies,** it stops blocking and being a target on the killing tick, and a wind-up in progress ends with no blow. The body stays 1.5 s after it has come to rest. Which death it plays (normal or overkill, by damage type) is in spec 0008.
10. **Respawn (test floor).** A spawner waits until its spot is clear of every body.

## Rules for the dummy

It never moves, never dies (damage stops at 1 life), and is not pushed. Every hit makes it wobble: it tilts at least 6° away from the attacker, 10° for a heavy hit, starting on the hit tick, and settles within 0.5 s. After 4 s without a hit it is back to full life and its meter clears. The meter shows damage per second over the last 5 s, or since the first hit if that is shorter (at least 1 s).

## Numbers

Life and damage come from `data/balance/fundamentals.json` (mob level 1 on the test floor); nothing else may hold a copy of those two. The rest goes in one resource, `data/enemies/chaser.tres`.

| Value | Today | New | Why |
| --- | --- | --- | --- |
| Life, level 1 | 40 | **80** | 3.8 to 4.5 s of basic attacks to kill, for every class (spec 0002) |
| Damage, level 1 | 8 | **10** | 10% of a level 1 hero's life |
| Wind-up | 0.6 s | 0.6 s: the blow lands 36 / 72 ticks after the wind-up's first tick | M's minimum is 0.4 s |
| Least time from a blow to the next wind-up | 0.8 s, or 0.25 s if hit | **1.0 s, always** | One blow every 1.6 s, as the fundamentals assume |
| Where the blow lands | Within 1.6 m, any side, moving with it | **Circle, radius 1.0 m, centre 1.4 m ahead, locked** | Rule 3 |
| Start of the wind-up | 1.6 m between middles | same | |
| Walk | 3.5 m/s | same | The hero runs at 6.0 m/s, so he can always leave |
| Body radius | 0.4 m | same | |
| Notice / call / forget | 12 m / none / unclear | **12 m / 6 m / 20 m for 3 s** | Rule 7 |
| Time between two wind-ups | none | **0.15 s**, 9 / 18 ticks | Rule 6 |
| Dummy life, reset, meter | 1,000, 4 s, 5 s | same | |

Ticks are given at 60 / 120 Hz.

### What it does to a fight

Blows that land on the hero in a minute. "New" has rules 3 to 6; both columns already have spec 0002's attack-speed fix, so that only the chaser differs. Six fights of 20 s a cell. Every hero swings the axe, because no other weapon is playable yet.

| Hero | 3 chasers: today | new | 7 chasers: today | new |
| --- | --- | --- | --- | --- |
| Stands and swings | 93 | 91 | 129 | **186** |
| Average player, walking only | 19 | 52 | 20 | 72 |
| Average player, with Leap / Dash / Blink | 19 / 19 / 19 | 28 / 29 / 30 | 17 / 17 / 15 | 34 / 36 / 32 |
| Sharp player, walking only | 0 | 7 | 2 | 11 |
| Sharp player, with Leap / Dash / Blink | not run | 3 / 1 / 1 | not run | 4 / 4 / 1 |

- **The dodge gets its job.** Today it saves the average player nothing against three chasers. Now each class's dodge saves more than 4 blows in 10, and half or more against seven.
- **Playing well still wins.** A sharp player avoids nearly everything.
- **Standing still in a big pack costs 44% more**, because all seven now reach him. Against a hero who does nothing, each of the seven landed 9 to 12 blows in 20 s, in all six fights.

**Worked example.** A level 1 Warrior (100 life, 34% of Physical damage removed, so 6.6 a blow) fights three chasers of 80 life with basic attacks and Leap. Measured with mobs that die: the average player needs 6 to 8 s and takes 2 or 3 blows, **about 16 life** (12 fights). Standing still he takes 4 to 10 blows, **about 37 life** (6 fights). So three chasers are a warm-up. Seven are not.

### Can you always get out?

The latest press that takes no damage, in ticks before the blow at 60 / 120 Hz, then in seconds. Measured with the hero passing cleanly through mobs in a dodge (spec 0006 rule 4, PR #222). The first "New" row replaces the chaser's row in spec 0006 once rule 3 is built.

| Distance between middles | Walk away | Walk sideways | Leap away | Leap sideways | Leap over it | Dash or Blink, any way |
| --- | --- | --- | --- | --- | --- | --- |
| Today, 1.5 m | 5 / 11, 0.09 s | 13 / 26, 0.22 s | 2 / 4, 0.03 s | 6 / 12, 0.10 s | 21 / 43, 0.36 s | Same tick |
| New, 1.5 m | 17 / 34, 0.28 s | 18 / 36, 0.30 s | 9 / 17, 0.15 s | 9 / 18, 0.15 s | 9 / 19, 0.16 s | Same tick |
| New, touching (0.85 m) | 24 / 47, 0.40 s | 16 / 32, 0.27 s | 13 / 25, 0.21 s | 8 / 16, 0.13 s | 5 / 11, 0.09 s | Same tick |

- **From 1.5 m,** a walk must begin within 0.3 s of the warning: possible, if you are watching. A Leap leaves at least 0.44 s, and a Dash or Blink all of it, against a typical reaction of 0.25 s.
- **Pressed against it,** walking straight away leaves only 0.2 s, on purpose: step sideways, or dodge any way you like (0.38 s or more).
- **In the middle of a swing:** a hero who begins an axe swing on the same tick as the wind-up is rooted for 0.40 s and can no longer walk out, but can still dodge. That is the choice this mob teaches.

## How it must read (Animation, Art, Audio)

The camera shows 60 px per metre at 1080p, and a metre of height is 49 px. The body is a capsule today: PLACEHOLDER. The chaser is a two-legged Sluagh with a long weapon (the bestiary proposes the Drowned Oarsman), so its motion comes from the licensed captured-motion libraries on the hero's pipeline, not from hand-keyed limbs.

| Moment | In one look | Must be true |
| --- | --- | --- |
| Chase | Heavy, leaning, wants you | 3.5 m/s with planted feet inside spec 0003's `foot_slide_max` |
| Walking round (rule 5) | Circling you | Side steps at 3.5 m/s, chest toward the hero |
| Wind-up, 0 to 0.48 s | The weapon goes **up** | Its tip is at least 0.6 m above the head (29 px) by 0.20 s and stays there. Feet planted from 0.15 s, once the turn is done |
| Strike, last 0.12 s | It comes **down** in the circle | On the contact tick the tip is 2.0 to 2.4 m from its middle, inside the circle |
| Recovery, up to 1.0 s | Spent: your turn | The weapon stays below the waist for the first 0.6 s, unless it is hit |
| Hit in the wind-up | It takes the blow and keeps coming | The trunk rocks at least 10° from the hit tick; the weapon stays up |
| Hit outside it | It gives way | The trunk rocks at least 20° and a foot steps back |

- **Marker (M: red).** The full outline shows on the first tick and only the fill grows, as `AttackRing` does. A normal mob's ring is lighter than a heavy one: line 0.04 m wide at 75%, fill at 10%, against 0.07 m, 90% and 45%. With the heavy style, five chasers' fills add up to one solid red patch in which a bruiser's ring no longer stands out (checked at the game camera: project files, `design/chaser_probe/rings.jpg`, heavy style above, light below). PROPOSED: both styles get a near-black edge 0.03 m wide at 70% on each side of the line, because red on Act 4's fire-lit streets nearly vanishes (measured at 105 fights, #235).
- **Sound.** One each for notice, wind-up, hit and death; the wind-up starts on its first tick and stops if the wind-up is broken. PR #223 builds these.

## What this changes elsewhere

- **0002:** the chaser's life is 80, so the "80" row of its time-to-kill table is the real one.
- **0006:** the chaser's escape row (above). "Leap over it" becomes a real escape: 0.16 s instead of 0.36 s.
- **QA's random fights (PR #224):** a hero is "free to swing" only once the last attack's total time has passed (spec 0002).

## Out of scope

Other mobs, ranks (magic, rare), pack sizes and where packs stand (World & Levels), ranged attackers, final models, damage types other than Physical, Stagger and other status effects (#22), death reactions (#24), loot and XP (#8), tempo (#67).

## How to test

Automatic, with the real player scene, at 60 and 120 Hz unless noted. Values are read from the data files, never copied.

- **Data:** one test asserts that `chaser.tres` matches the rows from Wind-up down, that wind-up plus the 1.0 s wait equals the chaser's `attack_interval` in the fundamentals (1.6 s), and that a level 1 chaser in the game has their life and damage (80 and 10).
- **Rhythm:** against an idle hero in reach, blows land every 1.6 s (± 2 ticks). Hit 0.1 s after its blow, it still starts its next wind-up no sooner than 1.0 s after that blow.
- **What you see is what hits:** on the contact tick a hero 0.95 m from the circle's centre is hit and one 1.05 m away is not, in the seven of eight directions that don't point at the chaser. A wall between them stops the blow. Moving the hero during the wind-up never moves the circle.
- **Escape:** every cell of the two "New" rows, from the stated distance (needs #222): pressed 2 ticks earlier, no damage; for Walk and Leap, 2 ticks later, he is hit.
- **Surround:** seven chasers spawned 4 to 6 m away inside a 100° arc, an idle hero, 20 s, six seeds, 60 Hz. Each chaser lands at least 8 blows. Today 2 or 3 of them land none. Then the same with a crab in the way, and with one chaser killed in front: nobody waits behind the body.
- **One after another:** in the same fights, no more than 2 blows land in any 0.25 s, and no two wind-ups begin less than 9 ticks apart.
- **Waking:** a chaser hit from 14 m chases. An idle one 5 m from it joins and one 7 m from it doesn't (both placed 14 m or more from the hero). A chaser hit while the hero is 15 m away still chases. With the hero 21 m away for 3 s it stops.
- **Hero dies in a wind-up:** no blow, all chasers idle; a hero who returns 15 m away is left alone.
- **Standing still:** `test_standing_still.gd` still passes (measured with these rules: 85% of the blows on an idle hero, limit 75%).
- **Dummy:** 2,000 damage leaves it at 1 life; it has not moved; it tilts away from the attacker on the hit tick and is upright 0.5 s later.
- **Clip check (Animation):** the "Must be true" column, measured on the bones in the game.

**Playtest (five minutes):** the main scene needs a key that puts out one, three or seven chasers (part of this spec; keys 1 to 3 already pick the dodge). Fight each number with each dodge. After each blow you take, say where it came from. If you can't, the warning has failed. Then stand in the pack and hold attack: you should lose.
