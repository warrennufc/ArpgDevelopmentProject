# Spec 0007: Test mobs (training dummy and melee chaser)

Issue: #6 · Owner: Gameplay (rules), Animation and Art (body and motion), Audio (sound), QA (tests) · Status: PROPOSED by Design, except what M decided, marked **M**. Both mobs already stand in the main scene; this spec sets their real numbers and the rules the chaser needs. It builds on spec 0006 (the dodge) and the wind-up rule in spec 0002.

**Decided by M:** the chaser warns with a wind-up of at least 0.4 s and a red ground marker, and its wind-up has its own sound; the dummy wobbles with a dry wood and straw thud; Sluagh bleed black ichor, never red (2026-12-18). Zones have a fixed level, so mobs never scale to the hero. Standing still must be punished (2026-12-26).

## Goal

The chaser is the ordinary enemy that every other enemy is measured against. One is easy. Three make you move. Seven make you use your dodge. Every blow you take should be one you could see coming, and could have avoided.

**References and the qualities matched.** (1) M's rules above. (2) Spec 0003: what you see is what hits; a dodge pressed when the warning starts is always in time. (3) Doc 04 of the fundamentals: skill beats stats. (4) Genre principle: in the best isometric ARPGs a basic mob is simple alone, and the danger comes from how several of them arrive and surround you.

## What was wrong before

This is the chaser before this spec was built. Measured in the running game (`main` at c60b833, 27 Dec 2026, real player scene, 60 Hz) with nobody able to die, and with PR #222's dodge fixes added. A scripted hero with the axe plays four ways: **stands** and swings; an **average player**, who sees 7 wind-ups in 10 and reacts after 0.35 s; a **sharp player**, who sees all and reacts after 0.25 s. The two players step out of a swing they have seen, and swing when it is safe. Scripts: project files, `design/chaser_probe/`.

| # | Before | Why it matters | Rule |
| --- | --- | --- | --- |
| 1 | A sharp player who only walks takes **0 blows a minute** from three chasers and 2 from seven | One step always beats the swing, so the dodge has no job | 3 |
| 2 | Of seven chasers sent from one side, **2 or 3 never strike once** in 20 s. They push against the backs of the others | Harder packs, which M approved, are only half there | 5 |
| 3 | Up to **4 blows land within 0.25 s** | 32% of a level 1 hero's life in one blink, and 40% at the new damage | 6 |
| 4 | Damage from 12.5 m away gets **no reaction**. A chaser that is hit while the hero is more than 12 m off forgets him (damage given by script; no bow is playable yet) | Whoever fights from far off is ignored | 7 |
| 5 | Tapping a movement key after each swing gives **144 axe swings a minute instead of 72** | Damage doubles, so no life or balance number holds | Spec 0002, "Moving never makes him attack faster" |

## Rules for the chaser

1. **States.** Idle, chase, wind-up, recover, flinch, dead, as built in `ChaserBrain`.
2. **Chase.** It walks straight at the hero, setting off, turning and stopping as rule 11 says, and round what is solid as rule 12 says. It stands with their middles 1.6 m apart, faces him, and starts its wind-up as soon as rules 4 and 6 allow.
3. **The place is locked, and it is where the blow lands.** On the wind-up's first tick it picks a circle of radius **1.0 m**, its centre **1.4 m** from its own middle, straight toward the hero (rule 11: counted from where its middle comes to rest). The circle never moves after that, and the chaser doesn't walk; at most it finishes stopping (rule 11). Its body turns to face the circle at a constant speed and is done within 0.15 s. On the contact tick, a hero whose middle is inside the circle is hit; anywhere else he is not. A blow never lands through a wall. The drawn circle lies over the ground, slopes and steps included, so its whole line shows. Height doesn't count: a hero on a low ledge inside the circle is hit, as the hero's own swing hits a mob there. A ledge that stopped blows would become the best place to fight from. So zones have no walkable ledge higher than **0.25 m** where mobs fight: that is what a mob can climb, and as high as the drawn line follows. Of 56,000 circles tried in 14 zones, 6 had one, all in Doirewood (both rules PROPOSED).
4. **Hits on it.** In the wind-up, a hit rocks it and flashes, but doesn't stop or push it. Only Stagger, Stun, Freeze, death or a Warrior's Leap landing (spec 0006 rule 7) breaks a wind-up: the marker and the sound stop on that tick and no blow lands. Outside a wind-up, a hit makes it flinch for 0.25 s and the weapon's knockback moves it. After a flinch it may walk at once, but **the next wind-up never starts sooner than 1.0 s after its last blow**. Before, a hit cut that wait short, so hitting a chaser made it attack faster.
5. **Walk round, don't queue.** This holds only while it is farther than 1.6 m from the hero. When a living mob stands in its way (edges less than 0.3 m apart, within 70° of its path), it walks round the hero at the distance it has, facing him, until its path is free. It goes to the side with less in the way; on a tie, left. If it has moved less than 0.6 m in 1.0 s, it tries the other way round. It forgets its side only once its path has been free for 0.5 s, and it changes direction by at most 600° a second, so it never dithers. Eight chasers fit around a hero who stands still; a ninth waits outside.
6. **One after another.** Two chasers never begin a wind-up at the same hero within **0.15 s** of each other. When several are ready, the one that has waited longest goes first. So at most two blows land in any 0.25 s, and with blows 1.6 s apart no more than ten chasers can take turns. Heavy attacks (bruisers, bosses) neither wait nor make others wait.
7. **Waking up and giving up.** It wakes when the hero is within 12 m with no wall between them, or when it takes damage from any distance. A chaser that wakes this way calls once: every idle chaser within 6 m of it joins 0.2 s later, walls or not. It also calls when the hit that wakes it kills it (PROPOSED, not built yet), or a strong hero could pick a pack off one by one from afar while the rest look on. One woken by a call doesn't call. While the hero is within 20 m it never forgets him, also after a flinch. Farther than 20 m for 3 s, it stops where it is. It doesn't heal.
8. **When the hero dies,** a wind-up in progress ends with no blow, and every chaser goes idle and has to notice him again. Nobody notices a hero who has just arrived (on foot, by a waypoint, by loading or back from death) until his first order: a step, an attack, a skill or a dodge (PROPOSED, [spec 0011](0011-saving-and-loading.md) rule 9, not built yet).
9. **When it dies,** it stops blocking and being a target on the killing tick, and a wind-up in progress ends with no blow. The body stays 1.5 s after it has come to rest. Which death it plays (normal or overkill, by damage type) is in spec 0008.
10. **Respawn (test floor).** A spawner waits until its spot is clear of every body.
11. **Weight** (PROPOSED, built for #410). It doesn't jump to full speed or stop dead. "Weight" below has the rules, for this and every other enemy that walks.

12. **Round what is solid** (PROPOSED, #438, not built yet). No post, tree or cart keeps it from the hero. "Ways round" below has the rules, for this and every other enemy that walks.

## Weight: how every enemy sets off, turns and stops

PROPOSED, 31 December 2026. Built by Gameplay for #410. It covers the chaser, the Shellback Crab, the water-horse (Each-uisce) and every walking enemy after them.

**Why.** Motion is M's first priority, and the legs already move like an animal's. But the body they carry is pushed about like a chess piece. Measured on `main` at c610746c, on a bare floor, 120 Hz:

| | Chaser | Crab | Water-horse |
| --- | --- | --- | --- |
| Reaches full speed in | 1 tick | 1 tick | 1 tick, from 0 to 5 m/s |
| The hero is suddenly 5 m behind it | Turns within 0.3 s, at most 50° off its nose. With him exactly behind it, it walks backwards for a moment | Goes sideways, as a crab does | **Runs 2.8 m backwards or sideways** before it has turned round |
| Stops | in 1 tick | in 1 tick | in 1 tick |

A real horse pushes off with about 6 m/s² at most ([Williams and others 2009](https://pmc.ncbi.nlm.nih.gov/articles/PMC2781967/), polo ponies). Any harder and its fore end would lift off, so it needs nearly a second to reach 5 m/s. Ours takes 8 ms.

**References and the qualities matched.** (1) M, 2026-12-19: the hero's start is eased over about 0.3 s; he stays the quickest thing on the field. (2) The polo ponies: a big animal is slow to get going and fast once it goes. (3) Genre principle: a big enemy's slow turn is the player's reward for getting behind it.

**Rules.**

1. **It notices first.** On waking by itself or by a call it stands for `notice_time`, turning to the hero, with its notice sound on the first tick. It neither walks nor winds up in that time. So a sleeping chaser's first blow lands no sooner than 0.9 s after it noticed him. A call's delay comes before this (0.2 + 0.3 s). A chaser woken by a hit flinches instead and goes at once. A hit from beyond 12 m doesn't wake a crab or a water-horse today; it should, with its `notice_time` as usual, because a big creature doesn't flinch.
2. **It gathers speed** at `speed_up` until it runs at full speed. After a wind-up it starts from standing. A flinch, Stagger, Stun, Freeze or a push takes its walking speed to 0 on that tick, so nothing adds to a knockback's distance (spec 0002) and a frozen enemy stays on its spot (spec 0009). A slow or a speed bonus changes `speed_up` by the same factor, as for the hero.
3. **What has a front goes where its nose points.** A hoofed animal never moves sideways or backwards. It has full speed while the hero is within 30° of its nose, evenly less beyond, and none from 90° on. A running one slows down at `slow_down`, along its nose, while it turns; a standing one turns on the spot. The chaser may step aside (its rule 5) and turns quickly enough already, so it needs no limit. With the hero exactly behind it, though, its body must turn the same way round as its path: today they can go opposite ways. This one fix was not in the trial. A crab goes any way it likes.
4. **It stops in time, not dead.** A big creature slows down as it comes close, at `slow_down`, so that it reaches the hero at no more than `arrive_speed`. Then every enemy stops at `stop_brake`. It begins early enough to stand **where it stands today**: its wind-up starts when *distance to the hero − speed² ÷ (2 × `stop_brake`)* is at most `attack_range`. A body that walks round the hero brings its glide no nearer, so for it only the part toward him counts. Speed here is what the body really moved on the last tick, so one that is held by a wall or another enemy doesn't strike early. The other conditions stay: turns between chasers, and a creature's nose within 12° of the hero.
5. **The circle counts from where it will stand.** The body still glides in the first 0.1 s of the wind-up. The circle is placed once, on the first tick, and never moves. Both its distance and its direction toward the hero are taken from the place where the body will come to rest. If something stops the body sooner, the circle stays where it was drawn: what you see is what hits.

| Value | Chaser | Crab | Water-horse | Unit |
| --- | --- | --- | --- | --- |
| `notice_time` | 0.3 | 0.3 | 0.3 | s |
| `speed_up` | 14 | 7 | 6 | m/s² |
| gives full speed after | 0.25 | 0.34 | 0.83 | s, worked out |
| `slow_down`, `arrive_speed` | none | 12, 2.0 | 12, 2.0 | m/s², m/s |
| `stop_brake` | 35 | 20 | 20 | m/s² |
| glides into its wind-up, hero standing | 0.18 | 0.10 | 0.10 | m at most, worked out |
| the same, hero running at it | 0.18 | 0.15 | 0.63 | m at most, worked out: speed² ÷ (2 × `stop_brake`) |
| Full speed up to / none from | no limit | no limit | 30° / 90° | off its nose |

The chaser's values go in `chaser.tres`. The creatures' go beside their `move_speed`, one home each.

**A new enemy:** on two legs and no bigger than the hero, full speed after 0.25 s. On hooves or paws, at most 6 m/s². Many-legged and heavy, 7. Nothing gathers speed quicker than the hero (30 m/s²).

**Worked example.** The water-horse notices a hero who stands 9 m away. It turns its head to him for 0.30 s. In the next 0.83 s it covers 5² ÷ (2 × 6) = 2.08 m and is at full speed. It must be down to 2.0 m/s at 2.2 m from him, so it brakes over the last (5² − 2²) ÷ (2 × 12) = 0.88 m. Then the wind-up starts and it glides the last 0.10 m. The time from noticing to the wind-up was 1.4 s and becomes 2.2 s (measured). The blow lands 1.0 s later, as before.

**Fights with weight.** A trial of these rules in the real game, against the scripted hero from "What it does to a fight" below. Blows a minute, today and then with the trial:

| Enemies | Stands and swings | Average player, walking | Average player, with Leap |
| --- | --- | --- | --- |
| 3 chasers, 24 fights | 93, then 90 | 46, then 43 | 28, then 28 |
| 7 chasers, 12 fights | 208, then 196 | 76, then 78 | 32, then 35 |
| 1 crab, 12 fights | 27, then 25 | 10, then 10 | 8, then 9 |
| 1 water-horse, 12 fights | 21, then 21 | 8, then 7 | 7, then 7 |

- **Fights stay as hard as they are,** within the noise of so few fights. So no life, damage or balance number moves.
- **Rule 4 is what makes that true.** A first trial let the chaser begin to stop at 1.6 m and pushed the circle along with it. Then the hero stood in the middle of the circle instead of near its edge, and an average player on foot took 72 blows a minute instead of 46.
- **Getting behind the water-horse pays.** Its next wind-up starts 1.5 s after the hero is 5 m behind it, instead of 0.7 s. It never runs backwards any more.

Film, today beside the trial: project files, `design/mob_weight_31dec/horse_today_and_proposed.mp4`. The trial patch and the scripts are beside it.

**Not solved by these rules.** While a creature gathers speed, its trunk can drop in a single tick: the crab's by up to 9 cm, the water-horse's by 4 cm. It happens because the rig lowers the body at once when a standing foot gets out of reach. It happens with today's start too. Animation has it as #411.

## Ways round: how every enemy gets past something solid

PROPOSED, 1 January 2027, for #438. Not built yet. It covers the same enemies as "Weight".

**Why.** An enemy that meets a post, a tree or a rock head on pushes against it for ever. So a player can rest behind any tree, or kill a pack from there one by one. In 1,356 fights in the ten zones with fighting, one enemy each, with the straight way to a standing hero shut but a short way round open, **229 enemies (17%) never landed a blow in 12 s**. These fights were picked because the way is shut; it is not one fight in six of the whole game.

**References and the qualities matched.** (1) M, 2026-12-26: standing still must be punished, so no spot may be safe. (2) Spec 0003: what you see is what hits, so nothing strikes at a hero it can't reach. (3) Genre principle: cover buys the player a moment, never a rest.

**Rules.**

1. **It feels 1.0 m ahead.** While it walks, it sweeps its own body shape 1.0 m (never past the hero) along its way, against the world only, 0.3 m above the ground so that slopes and steps don't count. If that meets something too steep to walk on, it walks along its face instead.
2. **It keeps its side.** It goes to the side that bends its way less; on a tie, left. It forgets the side once its way has been free for 0.5 s. If it moves slower than 0.5 m/s for 1.0 s, it tries the other side.
3. **It asks the map for the long way.** Every 0.25 s while it chases, not all enemies on the same tick, it asks the zone's navigation map for the way to the hero and aims for the next corner more than 0.4 m off. Without a map it aims at the hero. Feeling ahead still holds on top, because the map leaves room for a body of 0.5 m and the crab's is 0.9 m.
4. **The map's edge is not the end.** Where the hero stands off the map, it goes from the last corner straight at him, feeling ahead. It never stops at the edge.
5. **No wind-up without sight.** With a wall or a post between them at chest height, the hero counts as out of reach, and it keeps walking round until it sees him. Today a hero right behind a 0.3 m post can't be hurt: the enemy strikes at the post for ever.
6. **Nothing else changes.** Other enemies are still the business of the chaser's rule 5, and "Weight" still sets its speed and how fast a hoofed one turns.

**What it does.** A trial in the running game, on top of #433:

| Never lands a blow in 12 s | Before | Feels ahead only | The whole rule |
| --- | --- | --- | --- |
| Chaser | 64 of 452 | 7 | **1** |
| Water-horse | 78 of 450 | 6 | **2** |
| Crab | 87 of 454 | 21 | **11** |

Seconds to the first blow on a standing hero 9 m away, the obstacle in the middle of the way or up to 0.5 m off it, on a floor without a map. Most of these were "never":

| | Chaser | Crab | Water-horse |
| --- | --- | --- | --- |
| Nothing in the way | 3.1 | 4.2 | 3.1 |
| Post, 0.3 m | 3.1 to 3.2 | 4.4 to 4.6 | 3.2 to 3.3 |
| Post, 0.8 m | 3.2 to 3.4 | 4.5 to 4.8 | 3.2 to 3.4 |
| Cart, 2.2 m | 3.6 to 3.8 | 5.2 to 5.5 | 3.6 to 3.8 |
| Wall, 4 m wide | 3.8 to 4.0 | 5.4 to 5.8 | 3.8 to 4.0 |
| Hero right behind a 0.3 m post | 3.1 to 3.4 | 4.7 to 5.3 | 3.2 to 3.9 |

- **No balance number moves in the open.** Seven chasers land 221 blows a minute on an idle hero with and without it. With a 0.8 m post in front of him 196 becomes 215, with a cart 184 becomes 214, and the chaser that lands fewest goes from 0 blows to 7 in 20 s.
- **Cost.** 40 walking chasers took 1.28 ms a tick before, 1.50 ms with rules 1 and 2, and 1.66 ms with all of it. That is too dear for a crowd. Feel ahead on every third tick, in turns (not tried), and hold `test_mob_crowd.gd`.

**Not solved or not tried.** The crab still sticks in 11 of 454, mostly in the Thorn Abbey and Doirewood; the likely cause is gaps that the map allows and its body doesn't fit. Rule 4 was read in the trial's code, not run. Nothing was filmed, and the hero never ran round the tree. Trial patch and scripts: project files, `design/ways_round_1jan/`.

## Rules for the dummy

It never moves, never dies (damage stops at 1 life), and is not pushed. Every hit makes it wobble: it tilts at least 6° away from the attacker, 10° for a heavy hit, starting on the hit tick, and settles within 0.5 s. After 4 s without a hit it is back to full life and its meter clears. The meter shows damage per second over the last 5 s, or since the first hit if that is shorter (at least 1 s).

## Numbers

Life and damage come from `data/balance/fundamentals.json` (mob level 1 on the test floor); nothing else may hold a copy of those two. The rest goes in one resource, `data/enemies/chaser.tres`.

| Value | Before | New | Why |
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
| Keeps to a side / bends its path | none | **0.5 s** / **600° a second** | Rule 5 |
| Dummy life, reset, meter | 1,000, 4 s, 5 s | same | |

Ticks are given at 60 / 120 Hz.

### What it does to a fight

Blows that land on the hero in a minute. "New" is the chaser as built (PR #280, rules 3 to 7 but for the call on a killing hit), measured on 28 December. Both columns have spec 0002's attack-speed fix. Fights of 20 s: 6 a cell for "before", 24 for "new" (12 for "stands" and "sharp"). Every hero swings the axe, because no other weapon is playable yet. In "new", the reaction time varies from blow to blow as a person's does (standard deviation 0.05 s, an assumption); "before" used one fixed time, so compare the two columns loosely, except for "stands", where nobody reacts. How much it matters: a walk out of the circle must begin 0.28 s before the blow, and an average player who always takes exactly 0.35 s is one or two ticks late every time. One tick faster, and three chasers land 21 blows on him instead of 55.

| Hero | 3 chasers: before | new | 7 chasers: before | new |
| --- | --- | --- | --- | --- |
| Stands and swings | 93 | 92 | 129 | **204** |
| Average player, walking only | 19 | 46 | 20 | 76 |
| Average player, with Leap / Dash / Blink | 19 / 19 / 19 | 27 / 26 / 25 | 17 / 17 / 15 | 35 / 34 / 33 |
| Sharp player, walking only | 0 | 6 | 2 | 20 |
| Sharp player, with Leap | not run | 7 | not run | 5 |

- **The dodge gets its job.** Before, it saved the average player nothing against three chasers. Now each class's dodge saves 4 blows in 10, and more than half against seven.
- **Playing well still wins.** A sharp player avoids most blows on foot and nearly all with the dodge. Against three, 6 and 7 are the same result: the difference is noise.
- **Standing still in a big pack costs 58% more**, because all seven now reach him.
- **A longer gap than 0.15 s would help the wrong player.** At 0.25 s, seven chasers land 85 a minute on the average walker, no fewer than at 0.15 s. Only the one who stands still gains, and M wants him punished.

**Worked example.** A level 1 Warrior (100 life, 34% of Physical damage removed, so 6.6 a blow) fights three chasers of 80 life with basic attacks and Leap. Measured with mobs that die: the average player needs 6 to 8 s and takes 2 or 3 blows, **about 16 life** (12 fights). Standing still he takes 4 to 10 blows, **about 37 life** (6 fights). So three chasers are a warm-up. Seven are not: with the chaser as built, a level 1 hero who stands still among seven wins 19 fights of 40, and the average player wins all 40, with 61 life left on foot and 77 with Leap. **Open:** 19 of 40 may be too kind for M's rule that standing still is punished. The playtest decides before any number moves.

### Can you always get out?

The latest press that takes no damage, in ticks before the blow at 60 / 120 Hz, then in seconds. Measured with the hero passing cleanly through mobs in a dodge (spec 0006 rule 4, PR #222). The first "New" row is also the chaser's row in spec 0006.

| Distance between middles | Walk away | Walk sideways | Leap away | Leap sideways | Leap over it | Dash or Blink, any way |
| --- | --- | --- | --- | --- | --- | --- |
| Before, 1.5 m | 5 / 11, 0.09 s | 13 / 26, 0.22 s | 2 / 4, 0.03 s | 6 / 12, 0.10 s | 21 / 43, 0.36 s | Same tick |
| New, 1.5 m | 17 / 34, 0.28 s | 18 / 36, 0.30 s | 9 / 17, 0.15 s | 9 / 18, 0.15 s | 9 / 19, 0.16 s | Same tick |
| New, touching (0.85 m) | 22 / 46, 0.38 s | 16 / 32, 0.27 s | 13 / 25, 0.21 s | 8 / 16, 0.13 s | 5 / 11, 0.09 s | Same tick |

- **From 1.5 m,** a walk must begin within 0.3 s of the warning: possible, if you are watching. A Leap leaves at least 0.44 s, and a Dash or Blink all of it, against a typical reaction of 0.25 s.
- **Pressed against it,** walking straight away leaves only 0.2 s, on purpose: step sideways, or dodge any way you like (0.38 s or more).
- **In the middle of a swing:** an axe swing roots him for 0.25 s, 15 / 30 ticks. From 1.5 m his walk must begin by tick 19 / 38 of the wind-up's 36 / 72. So a swing begun in the first **4 / 8 ticks** still lands and lets him walk out: begun on the first tick it lands on tick 15 / 30, he walks on the next, and has 0.05 s to spare. Begun later, it lands only if he dodges right after it: by tick 25 with Leap, by tick 42 with Dash or Blink (120 Hz). Later still he has to choose, because a dodge inside the swing throws the swing away. Nobody reacts within 8 ticks, so a player who swings *after* he sees the warning can never walk out. Walking straight away from a chaser that touches him is too late after any swing; sideways it works. That is the choice this mob teaches: swing first, or be ready to dodge.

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

- **Marker (M: red).** The full outline shows on the first tick and only the fill grows, as `AttackRing` does. A normal mob's ring is lighter than a heavy one: line 0.04 m wide at 75%, fill dark red at 45%, against 0.07 m, 90% and the line's red at 45%. With the heavy style, five chasers' fills add up to one solid red patch in which a bruiser's ring no longer stands out (checked at the game camera: project files, `design/chaser_probe/rings.jpg`, heavy style above, light below). Both styles have a near-black edge on each side of the line, because red on Act 4's fire-lit streets nearly vanishes (measured at 105 fights, #235). At first 0.03 m wide at 70% (PR #263), which was still too faint on the three brightest streets; now **0.04 m at 95%**, and a normal ring's fill is **dark red (0.45, 0.03, 0.03) at 45%** instead of the line's red at 10%. The line stays M's red (PROPOSED, built in PR #445 for #396). At 22%, the first proposal, a half-grown fill could not be told from an empty ring there. The heavy ring gets the same edge and keeps its bright fill at 45%, which shows on those streets: bright is a big blow, dark a small one.
  - **Still to build** (PROPOSED, #444): the ring also shows on paving up to **0.25 m** above the ground it lies on, which hides it today at seven fights in Acts 2 and 3. It never shows on a hero or an enemy above 5 cm, and its outer edge comes first where stones are uneven. In the same step the normal line becomes **0.05 m at 90%**, because between its two dark edges it looks dark red and not bright.
- **Sound.** One each for notice, wind-up, hit and death; the notice sounds on the first tick of its `notice_time` ("Weight"); the wind-up starts on its first tick and stops if the wind-up is broken. PR #223 builds these.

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
- **What you see is what hits:** on the contact tick a hero 0.95 m from the circle's centre is hit and one 1.05 m away is not, in the seven of eight directions that don't point at the chaser. A wall between them stops the blow. Moving the hero during the wind-up never moves the circle. A hero inside it on a 0.2 m ledge is hit, and the line lies on top of the ledge there.
- **Escape:** every cell of the two "New" rows, from the stated distance (needs #222): pressed 2 ticks earlier, no damage; for Walk and Leap, 2 ticks later, he is hit.
- **Surround:** seven chasers spawned 4 to 6 m away inside a 100° arc, an idle hero, 20 s, six seeds, 60 Hz. Each chaser lands at least 8 blows. Before, 2 or 3 of them landed none. Then the same with a crab in the way, and with one chaser killed in front: nobody waits behind the body.
- **One after another:** in the same fights, no more than 2 blows land in any 0.25 s, and no two wind-ups begin less than 9 ticks apart.
- **Waking:** a chaser hit from 14 m chases. An idle one 5 m from it joins and one 7 m from it doesn't (both placed 14 m or more from the hero). The same when the hit kills it (not built yet). A chaser hit while the hero is 15 m away still chases. With the hero 21 m away for 3 s it stops.
- **Hero dies in a wind-up:** no blow, all chasers idle; a hero who returns 15 m away is left alone.
- **Standing still:** `test_standing_still.gd` still passes (measured with these rules: 85% of the blows on an idle hero, limit 75%).
- **Weight** (`test_mob_weight.gd`; chaser, crab and water-horse, 60 and 120 Hz):
  - From standing, no tick changes its speed by more than `speed_up` ÷ tick rate, and it is at full speed after the time in the table (± 2 ticks), `notice_time` not counted.
  - With the hero put 5 m behind it, straight behind and 8° to one side, a running water-horse never moves in a direction more than 45° off its nose, and a chaser never more than 60° (both judged above 1 m/s).
  - With the hero standing, it comes to rest within 0.12 s of its wind-up's first tick, at most 0.2 m from where it was then. With the hero running at it, it glides at most as far as the table says. The circle's middle is then as far ahead of the body as the attack's own data says, ± 2 cm, if nothing blocked the glide.
  - A chaser that pushes against a wall 1.7 m from the hero doesn't start a wind-up. One pushed or flinched at a run moves no farther than its knockback.
  - A hero who appears 1.0 m from an idle chaser takes no blow in the first 0.9 s.
  - Three and seven chasers still land the blows of the trial (the second number in "Fights with weight"), ± 15%, for all three heroes (24 fights each). Measured by script in the pull request, not in the suite.
  - Two tests change with these rules: `test_after_a_flinch_it_follows_at_once` measures the way of a full-speed start, and `test_it_comes_over_warns_and_hits_on_the_contact_tick` allows 5 cm of movement from the wind-up's first tick. Measure the second from 0.12 s on.
- **Ways round** (not built yet; chaser, crab and water-horse, 60 and 120 Hz):
  - Every row of the table of seconds is at most 2 s slower than with nothing in the way.
  - No enemy starts a wind-up at a hero it can't see at chest height.
  - Seven chasers in the open land the same blows as before, ± 5%; with a 0.8 m post in front of the hero, each lands at least 5 in 20 s.
  - A hero who stands off the map (Thorn Abbey, x 148, y 200) is struck by each of the three from 8 m away.
  - In the real zones a chaser and a water-horse reach the hero in at least 98 of 100 fights with the way shut. By script in the pull request, not in the suite.
- **Ring on paving** (not built yet): at the fights of #444 (Barrowdeep p02, p03, p16; Ember Mines p13, p17, p21; Thorn Abbey p09) at least 90% of the outer edge can be seen at the game camera, parts behind upright things such as posts aside, and no red lies on a shin. A check then holds it for every fight marker of every zone.
- **Dummy:** 2,000 damage leaves it at 1 life; it has not moved; it tilts away from the attacker on the hit tick and is upright 0.5 s later.
- **Clip check (Animation):** the "Must be true" column, measured on the bones in the game.

**Playtest (five minutes):** the main scene needs a key that puts out one, three or seven chasers (part of this spec; keys 1 to 3 already pick the dodge). Fight each number with each dodge. After each blow you take, say where it came from. If you can't, the warning has failed. Then stand in the pack of seven and hold attack, five times: you should lose at least twice.
