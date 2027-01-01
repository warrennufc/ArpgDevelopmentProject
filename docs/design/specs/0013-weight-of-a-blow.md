# Spec 0013: The weight of a blow

Issues: #67 (tempo), #115 (attack data), #106 (shield bash) · Owner: Design (numbers), Animation (clips), Gameplay (data) · Status: **PROPOSED**. The two-handed axe's row is PR #465's and holds once that merges. Every timing stays PLACEHOLDER (#67).

## Goal

Every blow answers the button, strikes at once, and shows its weight by how long the body stays in it. One rule for every weapon, and none gets stronger.

**References and the qualities matched.** (1) PR #465's study of a two-handed blow in Diablo 3 (`docs/animation/heavy-blow-timing.md`): wind-up pose in 1 to 2 frames, strike of at most 0.1 s, then a long held pose. We take the order, no motion. (2) [League of Legends' attack wind-up](https://wiki.leagueoflegends.com/en-us/Attack_windup): a baseline of 30% of the attack, then free orders. Spec 0003 calls our 46 to 54% heavy.

## Rules

1. **The total never moves.** Only contact moves inside it, so damage per second is unchanged.
2. **Contact comes at three tenths of the total, never before 0.14 s.** An enemy straight behind needs 0.114 s of turning first (165° at spec 0003's 1,450° a second).
3. **Weight class sets the parts.** The hold and the rise are what is left before and after.

| Weight | In the wind-up pose by | Strike | Low pose held, share of the total |
| --- | --- | --- | --- |
| Light | 0.04 s | 0.06 s | 20% |
| Medium | 0.05 s | 0.08 s | 30% |
| Heavy | 0.07 s | 0.11 s | 35% |

4. **The held pose is a picture, never a lock.** A move, skill or dodge ends it on that tick (spec 0003). Hit-stop stays 0 ms, and the blade is still fast at contact (spec 0004 §5a rule 4).
5. **A draw is not a swing.** The arrow strikes, so the middle is turned around: bow up and arrow nocked by 0.05 s, string to the jaw in 0.08 s, **full draw held 0.07 s**, loose at 0.20 s. Its held pose is the follow-through: bow arm still, string hand back along the jaw.
6. **A staff or wand is thrown forward like a blow.** The bolt leaves on contact; the arm stays out.
7. **Attack speed scales every part alike.** Bodies keep their realistic proportions.

## Numbers

Seconds. This spec does not change the axe, bow and staff files.

<!-- blow:shape -->
| Weapon | Pose by | Hold | Strike | Contact | Low pose held | Rise | Recovery | Total | Damage | DPS | Weight |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Two-handed axe | 0.07 | 0.07 | 0.11 | 0.25 | 0.30 | 0.30 | 0.60 | 0.85 | 18 | 21.2 | Heavy |
| Hand axe + targe | 0.05 | 0.05 | 0.08 | 0.18 | 0.18 | 0.24 | 0.42 | 0.60 | 11 | 18.3 | Medium |
| Paired skeans | 0.04 | 0.04 | 0.06 | 0.14 | 0.08 | 0.18 | 0.26 | 0.40 | 6 | 15.0 | Light |
| Wand + focus | 0.04 | 0.04 | 0.06 | 0.14 | 0.09 | 0.22 | 0.31 | 0.45 | 7 | 15.6 | Light |
| Bow, PROPOSED | 0.05 | 0.07 | 0.08 | 0.20 | 0.20 | 0.25 | 0.45 | 0.65 | 13 | 20.0 | Medium |
| Staff, PROPOSED | 0.05 | 0.08 | 0.08 | 0.21 | 0.21 | 0.28 | 0.49 | 0.70 | 12 | 17.1 | Medium |
| Shield bash, PLACEHOLDER (#106) | 0.05 | 0.05 | 0.08 | 0.18 | 0.19 | 0.25 | 0.44 | 0.62 | 29 | n/a, 6 s cooldown | Medium |
<!-- /blow:shape -->

Ticks at 60 / 120 Hz, input tick 1, `ceil(seconds × rate − 0.001)`:

<!-- blow:ticks -->
| Weapon | Contact tick | End tick | Second contact tick |
| --- | --- | --- | --- |
| Two-handed axe | 15 / 30 | 51 / 102 | 66 / 132 |
| Hand axe + targe | 11 / 22 | 36 / 72 | 47 / 94 |
| Paired skeans | 9 / 17 | 24 / 48 | 33 / 65 |
| Wand + focus | 9 / 17 | 27 / 54 | 36 / 71 |
| Bow, PROPOSED | 12 / 24 | 39 / 78 | 51 / 102 |
| Staff, PROPOSED | 13 / 26 | 42 / 84 | 55 / 110 |
| Shield bash, PLACEHOLDER | 11 / 22 | 38 / 75 | n/a |
<!-- /blow:ticks -->

**Why change the bow and staff.** They root the hero for 54% and 46% of the attack, and he can never walk out of a warning. The risk: shooting while retreating gets easier. Play both versions before deciding.

**The new data files (#115)** hold the first hit of each combo (spec 0004 §4).

| File | Reach | Why |
| --- | --- | --- |
| `warrior_hand_axe_basic` | 2.4 m, 120° | 0004 §5a, cut 1 |
| `ranger_skean_basic` | 1.3 m, 36° | The jab. 0004 wants a line 0.8 m wide, which `AttackData` can't hold yet: 36° is 0.8 m wide at 1.3 m |
| `mage_wand_basic` | 10 m, 22 m/s, no burst | Range as the staff; speed from `mage_basic_wand` |

`exertion` is 0.04 / 0.03 / 0.03: a minute of any of them tires him about as much as the axe.

## What changes for the player

"Before" is spec 0002, or `skill_data.py`'s guess for the three new files. Ranged hits include 8 m of flight. "Out" is the share of a chaser's 0.6 s warning in which he can start a blow, **land it**, and still escape (spec 0007, 1.5 m apart, move key already held, 120 Hz).

<!-- blow:player -->
| Weapon | Rooted, s | First hit, s | Kill 80 life, s | Kills a minute, no gap | Kills a minute, 4 m apart | Walk out | Leap out | Dash, Blink out |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Two-handed axe | 0.40 → 0.25 | 0.40 → 0.25 | 3.80 → 3.65 | 14.1 | 13.4 → 13.9 | 0% → 11% | 10% → 35% | 33% → 58% |
| Hand axe + targe | 0.28 → 0.18 | 0.28 → 0.18 | 4.48 → 4.38 | 12.5 | 11.7 → 11.9 | 6% → 22% | 29% → 46% | 53% → 69% |
| Paired skeans | 0.20 → 0.14 | 0.20 → 0.14 | 5.40 → 5.34 | 10.7 | 9.9 → 10.0 | 19% → 29% | 43% → 53% | 67% → 76% |
| Wand + focus | 0.20 → 0.14 | 0.56 → 0.50 | 5.51 → 5.45 | 11.1 | 10.3 → 10.4 | 19% → 29% | 43% → 53% | 67% → 76% |
| Bow, PROPOSED | 0.35 → 0.20 | 0.64 → 0.49 | 4.54 → 4.39 | 13.2 | 12.2 → 12.6 | 0% → 19% | 18% → 43% | 42% → 67% |
| Staff, PROPOSED | 0.32 → 0.21 | 0.76 → 0.65 | 4.96 → 4.85 | 12.2 | 11.6 → 11.8 | 0% → 17% | 22% → 40% | 46% → 64% |
<!-- /blow:player -->

- **Standing still gains nothing.** Moving between enemies gains at most 4%, because the next blow still waits for the old total.
- **A dodge was always free.** Now the blow has more often landed first.

**Worked example, axe, 120 Hz.** The chaser's warning is ticks 1 to 72 and a walk must begin by tick 38. A swing begun on tick 8 lands on 37 and he walks on 38: safe. Begun on tick 9, he must dodge. With 0.40 s, a swing begun on tick 1 rooted him until tick 48: never safe.

**Edge cases**

- **Attack speed at the cap (+75%).** Axe contact 0.143 s, tick 9 / 18. Skean contact 0.08 s, tick 5 / 10; the whole jab is 0.229 s, 14 / 28 ticks, so whole ticks cost it 2% of its damage.
- **Dodge on the contact tick.** Hand axe: a dodge on tick 11 / 22 wins and nothing lands. On 12 / 23 the hit has landed once.
- **Buffered press.** Skeans end on tick 24 / 48, so a second press on tick 7 / 13 or later is kept (0.3 s) and lands on 33 / 65. One tick earlier is dropped. At the cap the jab is shorter than the buffer, so every press is kept.

## Should a hit look bigger when it takes a bigger share of life?

Yes, a little. In spec 0008 a hero who comes back stronger sees the same hit until it kills. **Smallest rule, PROPOSED to the thread that owns hit effects:**

> A direct hit that does not kill and takes at least **30%** of the enemy's maximum life, after its defences, rocks a normal mob **30° instead of 20°** and throws **5 more pieces**.

- **Example.** Against an 80 life chaser, the starting axe's 18 is 22.5%: no change. The next axe (22 to 31, average 26.5) is 33%: bigger, and it dies in 4 blows, not 5.
- **Rules 2 and 3:** flash, push, kick and sound stay, so weight still reads and no fight number moves. A crit adds its 8 pieces on top.
- **Rule 4:** a mob in its wind-up still rocks 10°. Bruisers, elites and bosses only throw the pieces.
- **Rules 5, 6, 9:** an event such as Shatter replaces it; damage over time and killing blows never get it.
- **The 420 pieces:** the worst tick is still seven overkills, 407. Seven heavy crits that don't kill make 4 × 39 + 3 × 19.5 = 215.
- **Flash safety:** no flash is added.

## What this changes elsewhere

| Where | Row | Change |
| --- | --- | --- |
| 0002 Numbers, 0004 §4, `fundamentals.json` and the two `.tres` | Bow, staff | If M agrees: 0.20 / 0.45 and 0.21 / 0.49. Then 0002's ticks and kill times, and `basic_attack_case.gd` |
| `fundamentals.json` `basic_attacks.warrior` | 0.40 / 0.45 | 0.25 / 0.60. PR #465 misses it; regenerate the simulation |
| `skill_data.py` `SETUP` | Wind-ups 0.40, 0.28, 0.20, 0.20 | 0.25, 0.18, 0.14, 0.14; regenerate `balance.md` |
| 0007, "In the middle of a swing" | PR #465: "0.25 s and can no longer walk out" | He can, if he swings in the first 8 of 72 ticks |
| 0004 §5 | One-handed slide "always fits" | At +75% contact is at 0.103 s, as the 0.10 s slide ends: start it nearer the butt |
| 0004 §2 | 2 m lunge inside the wind-up | Skeans would travel at 14.3 m/s, about a Dash. Playtest, or cap it |
| `warrior_basic_1h` | Contact 0.30, damage 13 | Read the new file (0.18, 11); whoosh at 0.07 s |
| `ranger_basic_daggers` | Contact 0.18, damage 7, "slash" | Read the new file (0.14, 6), a jab; whoosh at 0.03 s |
| `mage_basic_wand` | Contact 0.20 | Read the new file (0.14) |
| `warrior.md`, Shield Bash | 0.22 / 0.40, ticks 14 / 27 | 0.18 / 0.44, ticks 11 / 22 |
| `weapon-handling.md` "Weight"; 0004 §5a reference 3 | "Longer wind-up", "no stop at the top" | A short held wind-up, and the weight after the blow |

The three effect files wait for PR #465's clip retiming.

**Clips (0004 §5a rule 5, 0.75 to 1.5).** `skean_jab` passes: 0.202 / 0.14 = 1.44, then 1.31. `skean_slash` fails at 2.29. The hand axe's cut passes before contact, 1.39. `shield_bash` lands at 0.080 s of 0.833 in the sound table, so it fails (0.44, then 1.71) and is re-keyed (#106). All are PLACEHOLDER clips (#55).

**Open.** Skeans and wand take 5.3 s and 5.5 s for 80 life, outside spec 0002's 3.5 to 5 s. A light push moves a chaser's edge from 1.2 to 1.4 m, past the jab's 1.3 m, until the lunge is built.

## Out of scope

Totals, damage, other skills, combo hits 2 and 3, creature attacks, new clips and sounds.

## How to test

- **Data:** `test_gear_tables.gd` loads every weapon's `attack_data` and checks its total and damage. `python3 -m pytest tools/design/test_blow_timing.py` checks rules 1 to 3, the ticks and these tables.
- **In the game,** each weapon at 60 and 120 Hz: contact, end and second contact on the ticks above, ± 1; the dodge and buffer examples exactly.
- **Each clip, when built** (limits not yet measured on the axe): at least 80% of the tip's way from the wind-up pose to contact falls inside the strike; the hips stay within 5 cm of their height at contact until the held time ends. Bow: the string hand is at the jaw by 0.13 s.
- **Freedom:** with a move key held, he walks on the tick after contact, for every weapon.
- **By eye (M or QA, five minutes, sound off):** one blow each of skeans, hand axe and two-handed axe at the game camera, in random order. The tester ranks them by weight, right 9 times in 10.
