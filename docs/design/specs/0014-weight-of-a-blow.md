# Spec 0014: The weight of a blow

Issues: #67 (tempo), #115 (attack data), #106 (shield bash) · Owner: Design (numbers), Animation (clips), Gameplay (data) · Status: **PROPOSED**. The two-handed axe's row is PR #465's and holds once that merges. Every timing stays PLACEHOLDER (#67).

## Goal

Every blow answers the button, strikes at once, and shows its weight by how long the body stays in it. Damage per second stays the same. First blows land sooner, which makes the hero a little stronger.

**References and the qualities matched.** (1) PR #465's study of a two-handed blow in Diablo 3 (`docs/animation/heavy-blow-timing.md`): pose in 1 to 2 frames, strike of at most 0.1 s, a long held pose. We take the order, no motion. (2) [League of Legends' attack wind-up](https://wiki.leagueoflegends.com/en-us/Attack_windup): originally 30% of the attack, then free orders. Spec 0003 calls our 46 to 54% heavy.

## Rules

1. **The total never moves,** so neither does damage per second.
2. **Melee contact comes at three tenths of the total, never before 0.14 s.** On paper, turning to an enemy straight behind takes at least 0.114 s (165° at spec 0003's 1,450° a second). An eased turn in 0.14 s would peak near 1,850°, over that limit: try it first ("How to test").
3. **A ranged shot comes as early as retreating allows.** A chaser nobody hits, 8 m away, must reach striking distance (1.6 m) within **15 s** of a hero who shoots and runs, even with the best boots (+25%).
4. **Weight class sets the parts.** The hold and the rise are what is left before and after.

| Weight | In the wind-up pose by | Strike | Low pose held, share of the total |
| --- | --- | --- | --- |
| Light | 0.04 s | 0.06 s | 20% |
| Medium | 0.05 s | 0.08 s | 30% |
| Heavy | 0.07 s | 0.11 s | 35% |

5. **The held pose is a picture, never a lock.** A move, skill or dodge ends it on that tick (spec 0003). Hit-stop stays 0 ms, and the blade is still fast at contact (spec 0004 §5a rule 4).
6. **A draw is not a swing.** Bow up and arrow nocked by 0.05 s, string to the jaw in 0.08 s, **full draw held 0.16 s**, loose at 0.29 s. After it the bow arm stays still, the string hand back along the jaw.
7. **A staff or wand is thrown forward like a blow,** and the arm stays out after the bolt leaves.
8. **Attack speed scales every part alike.** Bodies keep their realistic proportions.

## Numbers

Seconds. The axe, bow and staff files don't change here.

<!-- blow:shape -->
| Weapon | Pose by | Hold | Strike | Contact | Low pose held | Recovery | Total | Damage | DPS | Weight |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Two-handed axe | 0.07 | 0.07 | 0.11 | 0.25 | 0.30 | 0.60 | 0.85 | 18 | 21.2 | Heavy |
| Hand axe + targe | 0.05 | 0.05 | 0.08 | 0.18 | 0.18 | 0.42 | 0.60 | 11 | 18.3 | Medium |
| Paired skeans | 0.04 | 0.04 | 0.06 | 0.14 | 0.08 | 0.26 | 0.40 | 6 | 15.0 | Light |
| Wand + focus | 0.04 | 0.07 | 0.06 | 0.17 | 0.09 | 0.28 | 0.45 | 7 | 15.6 | Light |
| Bow, PROPOSED | 0.05 | 0.16 | 0.08 | 0.29 | 0.20 | 0.36 | 0.65 | 13 | 20.0 | Medium |
| Staff | 0.05 | 0.19 | 0.08 | 0.32 | 0.21 | 0.38 | 0.70 | 12 | 17.1 | Medium |
| Shield bash, PLACEHOLDER (#106) | 0.05 | 0.05 | 0.08 | 0.18 | 0.19 | 0.44 | 0.62 | 29 | n/a, 6 s cooldown | Medium |
<!-- /blow:shape -->

Ticks at 60 / 120 Hz, input tick 1, `ceil(seconds × rate − 0.001)`:

<!-- blow:ticks -->
| Weapon | Contact tick | End tick | Second contact tick |
| --- | --- | --- | --- |
| Two-handed axe | 15 / 30 | 51 / 102 | 66 / 132 |
| Hand axe + targe | 11 / 22 | 36 / 72 | 47 / 94 |
| Paired skeans | 9 / 17 | 24 / 48 | 33 / 65 |
| Wand + focus | 11 / 21 | 27 / 54 | 38 / 75 |
| Bow, PROPOSED | 18 / 35 | 39 / 78 | 57 / 113 |
| Staff | 20 / 39 | 42 / 84 | 62 / 123 |
<!-- /blow:ticks -->

**Shooting while retreating** (#67). From `player.gd` at 120 Hz: he brakes through the wind-up, then gathers speed again. At three tenths of the total, as in melee, fast boots are **never** caught.

<!-- blow:retreat -->
| Shot | Contact | Caught after | With +25% speed |
| --- | --- | --- | --- |
| Wand + focus, chosen | 0.17 | 5.6 s | 11.4 s |
| Wand + focus, before | 0.20 | 4.3 s | 6.5 s |
| Bow, chosen | 0.29 | 6.0 s | 14.1 s |
| Bow, before | 0.35 | 3.9 s | 5.6 s |
| Staff, chosen | 0.32 | 5.8 s | 12.9 s |
<!-- /blow:retreat -->

*Bow, fast boots, 0.29 s:* she gains 1.98 m a shot, the chaser 2.27. He has 6.4 m to win at 0.30 m a shot: 21 to 22 shots, 14.1 s. **The bow's file stays at 0.35 s until a playtest;** 0.29 s is the earliest worth trying. The staff already fits the rule.

**The new data files (#115)** hold the first hit of each combo (spec 0004 §4).

- **Hand axe:** 0004 §5a.
- **Skeans:** the jab. `AttackData` can't hold 0004's 0.8 m wide line yet; 36° is that wide at 1.3 m.
- **Wand:** range as the staff, speed from `mage_basic_wand`, no burst.

**Who each file can hit.** CI compares this with the files, so a changed reach or arc is noticed:

<!-- blow:reach -->
| Weapon | File | Reach | Arc | Shot | Burst |
| --- | --- | --- | --- | --- | --- |
| Two-handed axe | `warrior_axe_basic` | 2.5 m | 150° | none | none |
| Hand axe + targe | `warrior_hand_axe_basic` | 2.4 m | 120° | none | none |
| Paired skeans | `ranger_skean_basic` | 1.3 m | 36° | none | none |
| Wand + focus | `mage_wand_basic` | 10 m | none, a shot | 22 m/s | none |
| Bow, PROPOSED | `ranger_bow_basic` | 12 m | none, a shot | 28 m/s | none |
| Staff | `mage_staff_basic` | 10 m | none, a shot | 18 m/s | 1.5 m |
<!-- /blow:reach -->

## What changes for the player

"Before" is spec 0002, or `skill_data.py`'s guess for the new files. He is rooted until the first hit; for ranged weapons that hit also includes 8 m of flight. "Out" is the share of a chaser's 0.6 s warning in which he can start a blow, **land it**, and still escape (spec 0007, 1.5 m apart, move key held, 120 Hz).

<!-- blow:player -->
| Weapon | First hit, s | Kill 80 life, s | More kills, 4 m apart: 1 / 2 / 5 blows each | Walk out | Leap out | Dash, Blink out |
| --- | --- | --- | --- | --- | --- | --- |
| Two-handed axe | 0.40 → 0.25 | 3.80 → 3.65 | 16% / 8% / 3% | 0% → 11% | 10% → 35% | 33% → 58% |
| Hand axe + targe | 0.28 → 0.18 | 4.48 → 4.38 | 12% / 7% / 3% | 6% → 22% | 29% → 46% | 53% → 69% |
| Paired skeans | 0.20 → 0.14 | 5.40 → 5.34 | 7% / 5% / 2% | 19% → 29% | 43% → 53% | 67% → 76% |
| Wand + focus | 0.56 → 0.53 | 5.51 → 5.48 | 4% / 2% / 1% | 19% → 24% | 43% → 47% | 67% → 71% |
| Bow, PROPOSED | 0.64 → 0.58 | 4.54 → 4.48 | 6% / 4% / 2% | 0% → 4% | 18% → 28% | 42% → 51% |
| Staff | 0.76 | 4.96 | 0% / 0% / 0% | 0% | 22% | 46% |
<!-- /blow:player -->

- **The fewer blows a kill takes, the bigger the gain:** only the first blow moved.
- **The balance model feels it.** `simulate.gd` with the new axe: a Warrior who stands still and hits everything won 9 / 16 / 4 / 4% of hard packs in acts 1 to 4, up from 3 / 9 / 2 / 2. **Act 2 broke the 10% limit.** Moving wins rose 1 to 2 points. Kills were about 0.1 s quicker, which put act 2's normal mob a hair under its 2.4 s floor (2.392 s). Two levers answer that, both in `fundamentals.json` and PROPOSED: a little more enemy life up to level 23 ([doc 04](../fundamentals/04-balance-targets.md), risk 11) and 5% more life for the two bruisers of a hard pack ([spec 0015](0015-packs-and-warnings.md)). With both he wins 3 / 4 / 1 / 2%, and the mob lasts 2.43 s.
- **"Out" is for a blow already under way.** A player who first sees the warning after 0.25 to 0.35 s still can't swing the axe and then walk or Leap out.

**Worked example, axe, 120 Hz.** The warning is ticks 1 to 72 and a walk must begin by 38. A swing begun on tick 8 lands on 37 and he walks on 38: safe. From tick 9 he must dodge.

**Edge cases**

- **Attack speed at the cap (+75%).** Axe contact 0.143 s, tick 9 / 18. Skean contact 0.08 s, tick 5 / 10; the whole jab is 0.229 s but takes 14 / 28 whole ticks, 2% less damage.
- **Dodge on the contact tick.** Hand axe: a dodge on tick 11 / 22 wins and nothing lands. On 12 / 23 the hit has landed once.
- **Buffered press.** Skeans end on tick 24 / 48, so a second press on tick 7 / 13 or later is kept (0.3 s) and lands on 33 / 65. One tick earlier is dropped.

## Should a hit look bigger when it takes a bigger share of life?

Yes, a little: today a hero who comes back stronger sees the same hit until it kills. PROPOSED to the thread that owns hit effects:

> A direct hit that does not kill and takes at least **30%** of the enemy's maximum life, after its defences, rocks a normal mob **30° instead of 20°** and throws **5 more pieces**. Not on swarmers: every blow takes 40 to 61% of their life.

- **Example.** Against an 80 life chaser, the starting axe's 18 is 22.5%: no change. The next axe's 26.5 is 33%: bigger, and 4 blows kill instead of 5.
- **Rules 2 to 4:** flash, push, kick and sound stay, so weight still reads and no fight number moves. A crit adds its 8 pieces on top. In a wind-up it still rocks 10°; bruisers, elites and bosses only throw pieces.
- **Rules 5, 6, 9:** events such as Shatter replace it; damage over time and killing blows never get it.
- **Limits:** the worst tick is still seven overkills, 407 of 420 pieces; seven heavy crits that don't kill make 4 × 39 + 3 × 19.5 = 215. It adds no flash, so flash safety stands.

## What this changes elsewhere

| Where | Row | Change |
| --- | --- | --- |
| 0002 Numbers, 0004 §4, `fundamentals.json`, `ranger_bow_basic.tres` | Bow | After the playtest: 0.29 / 0.36, with 0002's ticks and `basic_attack_case.gd` |
| `fundamentals.json` `basic_attacks.warrior` | 0.40 / 0.45 | Done: 0.25 / 0.60, with spec 0015's lever, and the simulation written again |
| `skill_data.py` `SETUP` | Wind-ups 0.40, 0.28, 0.20, 0.20 | Done: 0.25, 0.18, 0.14, 0.17, and `balance.md` written again |
| 0007, "In the middle of a swing" | PR #465: "0.25 s and can no longer walk out" | Done: he can, if he swings in the first 8 of 72 ticks |
| 0004 §5 | One-handed slide "always fits" | At +75% contact (0.103 s) comes as the slide ends: start it nearer the butt |
| 0004 §2 | 2 m lunge inside the wind-up | Skeans: 14.3 m/s, about a Dash. Playtest, or cap it |
| `warrior_basic_1h`, `ranger_basic_daggers`, `mage_basic_wand` | Contact 0.30, 0.18, 0.20; damage 13, 7, 7 | Read the new files (11, 6, 7), once PR #465's clip retiming is in. Whooshes at 0.07 and 0.03 s; the skean "slash" is a jab |
| `warrior.md`, Shield Bash | 0.22 / 0.40, ticks 14 / 27 | 0.18 / 0.44, ticks 11 / 22 |
| `weapon-handling.md` "Weight" | "Longer wind-up", "no stop at the top" | The weight comes after the blow |

**Clips (0004 §5a rule 5, 0.75 to 1.5).** `skean_jab` passes: 0.202 / 0.14 = 1.44, then 1.31. So does the hand axe's wind-up, 1.39. `skean_slash` fails, 2.29. `shield_bash` lands at 0.080 s of 0.833 (sound table) and fails, 0.44 and 1.71: re-key it (#106). All are PLACEHOLDER (#55).

**Open.** Skeans and wand take 5.3 s and 5.5 s for 80 life, outside spec 0002's 3.5 to 5 s. A light push moves a chaser's edge from 1.2 to 1.4 m, past the jab's 1.3 m, until the lunge is built.

## Out of scope

Totals, damage, other skills, combo hits 2 and 3, creatures, clips, sounds.

## How to test

- **Data:** `test_gear_tables.gd` checks the files, `tools/design/test_blow_timing.py` the rules, ticks and tables.
- **Before any clip is keyed:** rerun spec 0003's turning trial at 0.14, 0.18, 0.25 and 0.29 s. Chest within 15° on the contact tick, at 1,450° a second or less, or contact moves later.
- **Retreat:** a bot shoots and runs, 8 m from a chaser that takes no push or damage, at base speed and +25%. The chaser starts a wind-up within 15 s, for each ranged weapon.
- **In the game,** each weapon at 60 and 120 Hz: contact, end and second contact on the ticks above, ± 1; the dodge and buffer examples exactly. With a move key held he walks on the tick after contact.
- **Each clip, when built** (limits not measured on the axe yet): at least 80% of the tip's way from the wind-up pose to contact falls inside the strike; the hips stay within 5 cm of their height at contact until the held time ends. Bow: the string hand is at the jaw by 0.13 s.
- **By eye (M or QA, five minutes, sound off):** skeans, hand axe and two-handed axe at the game camera, in random order. The tester ranks them by weight, right 9 times in 10.
