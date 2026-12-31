# Spec 0009: Status effects on enemies and on the hero

Issue: #22 · Owner: Gameplay (rules), Animation and Art (bodies, effects), Audio (sounds), QA (tests) · Status: PROPOSED by Design, except what M decided (listed next). Numbers: [`data/combat/status_effects.json`](../../../data/combat/status_effects.json). Working rules to port: [`status_rules.gd`](../../../tools/design/status/status_rules.gd).

**Decided by M (2026-12-18, issue #22):** what each damage type does (next table), Freeze 1.5 s at full Chill, Stun 0.4 s on a Lightning crit (from talents and gear), a full Stagger bar = 1 s, Shatter and Overload, half-length Freeze and Stun on bosses with a brief immunity after, slows on bosses at most 30%. **Three changes to that table, confirmed by M on 2026-12-28:** a type must be at least 20% of the hit to trigger its effect, not "on every hit" (rule 1); only heavy attacks Freeze the hero, for 0.75 s (rule 7); Blind makes the hero deal 20% less damage instead of missing (rule 7).

The rest of #22 is already written down: Dodge, Block, Armor, resistances and Mana Barrier in [fundamentals 01](../fundamentals/01-stats-and-defences.md), the order of a hit, Bleed, Ignite and Wither in [02](../fundamentals/02-damage-pipeline.md). This page adds the part nobody had: how the effects work on one body, together, and on the hero.

## Goal

Each damage type should feel like a different way to win a fight, and you should see it on the enemy's body. Against the hero the same effects are a threat he can read and avoid. **Only a big, announced attack can ever hold him.**

**References and the qualities matched.** (1) M's table in #22. (2) Spec 0003: input always answers, and what you see is what hits. (3) The [skill trees' shared rules](../skills/README.md), where these numbers were first tried on 12 builds. (4) Genre principles: a hard hold on the player belongs only to big, announced attacks; an enemy you can hold for ever is no longer an enemy.

## What is wrong today

| # | Found | Rule |
| --- | --- | --- |
| 1 | The game has only a stand-in for Stagger: an elite staggers after losing 25% of its life, and wins back 2% a second. A boss fight lasts 75 to 118 s, so a boss loses about 1% a second and **can never stagger** | 4 |
| 2 | The smallest "adds Frost damage" mod would give the full slow, and small mods of three types would give slow, Shock and Blind at once | 1 |
| 3 | Nothing says what Freeze does to the hero. With the enemies' 1.5 s and no pause, a pack that deals Frost holds him **48 to 73% of the time** | 7 |
| 4 | Effects of different kinds can follow each other: a normal mob can be held 77% of the time | 6 |
| 5 | The effect preview (`StatusFx`) slows a Chilled body by 40% and a Withered one by 15%. Chill slows 10 to 30%, Wither not at all | 9 |

## What each type does

| Type | On its hits | Only from skills, talents and gear that say so |
| --- | --- | --- |
| Physical | Fills the Stagger bar; full = Stagger | Bleed |
| Fire | Nothing: it has the highest raw damage | Ignite |
| Frost | Chill: 10, 20, then 30% slower | Freeze at full Chill |
| Lightning | Shock: +5% damage taken a stack, 3 stacks, 3 s | Stun, as a rule when the hit crits |
| Chaos | Blind: 20% of the enemy's attacks miss (4 s is PROPOSED) | Wither |

## Rules

1. **A type counts when it is at least 20% of the attack's average damage,** crits and the target's defences left out. The average, not the roll, so a weapon either Chills or it doesn't, and its tooltip can say which. A real Frost weapon or skill Chills; a splash of Frost on an axe only adds damage. A skill that names an effect always gives it.
2. **A dodged hit leaves nothing. A blocked or absorbed one does.** Damage over time and the bursts (Shatter, Overload) cause none, unless a talent says so.
3. **Order inside one hit:** damage; then reactions with what was there before; then Shock, Blind, Chill and Stagger points; then **at most one** hold, tried in the order Freeze, Stagger, Stun. A hit never reacts with its own effect, but its own Chill step does count towards its Freeze. Nothing Chills a target while it is Frozen.
4. **Stagger bar.** A light hit adds 5 points, medium 12, heavy 25, more with the axes' "stagger" line (+11% = 27.75). Only hits where Physical counts fill it, plus every heavy skill of any type.
   - **One cast fills an enemy's bar once,** with its first hit on it, however often it strikes. So Reaper's Spin or Rain of Shafts can't stagger a crowd by themselves.
   - A skill that says "staggers" fills the bar of a normal mob or a rare at once. On a boss it adds 100.
   - The bar takes nothing while the target is held. After 4 s without points it drains by a quarter a second.
   - It is one bar for every enemy and replaces the 25% rule.
5. **Chill, Shock and Blind** are one timer each: a new hit adds a step or stack and starts the time again, and all of it ends together. A shorter time never replaces a longer one. Chill slows walking, attacks and casts. It adds to other slows, never past 50% in total (30% on a boss).
6. **Held means it can do nothing: Freeze, Stagger or Stun.** It breaks off an attack in its wind-up, and the red ring and warning sound stop on that tick. Afterwards the target rests:

| Target | Stagger bar | Stagger / Freeze / Stun lasts | Before the same one again | Before **any** hold |
| --- | --- | --- | --- | --- |
| Normal and magic mobs, bruisers | 100 | 1.0 / 1.5 / 0.4 s | 1.5 / 3 / 1.5 s | 1.0 s |
| Rare, and every elite (the Each-uisce) | 200 | 1.0 / 1.5 / 0.4 s | 4 s | 1.0 s |
| Boss | 400 | 0.5 / 0.75 / 0.2 s | 6 s | 1.0 s |
| **Hero** | none | none / **0.75** / 0.4 s | 6 s | **6 s** |

   Rests count from the end of the hold. In a rest, damage, Chill, Shock and points still land. A full bar waits, undrained, and the first hit after the rest that adds points staggers. Root is not a hold: a rooted enemy still attacks. Keening's cower and flee aren't either: they need no hit and have no rest.

7. **On the hero.**
   - Only an attack tagged **heavy** (a bruiser's slam, a boss's big blow) can Freeze or Stun him, and only if its own description says so. That is the same tag that ignores his Dodge chance, and those always show a warning. Freeze also needs full Chill. A Stun needs no crit here, because enemies don't crit. Ordinary swings, though they warn too, only Chill, Shock or Blind him.
   - He is held at most once every 6 s, whatever the kind. There is no Stagger bar for him: a heavy hit makes his body stagger only when he is idle, and he keeps control (spec 0003).
   - While held, no key moves him, the dodge included. A press in the last 0.3 s is kept and fires on the tick he is free. Cooldowns keep running. A swing or cast in its wind-up is lost, and a skill gets its cooldown back, as when a dodge cancels it. A channel ends. Held keys and a click-to-move order carry on afterwards.
   - Untouchable in a Dash or Blink means no effect lands. In a Leap effects land, but a hold waits for the landing: a hit never stops a dodge (spec 0006).
   - Chill never slows the dodge or cooldowns.
   - **Blind never makes his attacks miss.** An axe that passes through a body without hitting breaks "what you see is what hits". His hits do 20% less damage instead, which costs the same on average.
   - Nothing Shatters or Overloads him, and a mob's Bleed, Ignite and Wither are a quarter as strong (fundamentals 02).
   - Death, a respawn and entering a zone clear everything.
8. **On enemies.**
   - Chill that lands during a wind-up doesn't stretch it: an attack keeps the speed it started with, so the ring always tells the truth. The next one is slower.
   - Blind is rolled once per attack, on the contact tick and before Dodge. A miss plays the hero's "dodged" sound and doesn't move his Dodge meter.
   - A held enemy still blocks the way and can't be pushed, except that a normal mob stumbles back as its Stagger starts.
   - **Shatter:** a heavy hit on a Frozen enemy ends the Freeze and deals 200% Skill Power as Frost within 2.5 m. **Overload:** Lightning on a burning enemy uses up the Ignite and deals 150% as Fire within 3 m.
   - Two limits for each kind, both 2 s: one enemy **sets off** at most one, and one enemy is **hurt** by at most one. One Fireball on three Frozen enemies side by side: all three Shatter, and each takes the damage once. An enemy that can't set one off yet keeps its Freeze or its Ignite.
9. **You can read it on the body.** The body moves at its true speed: 90, 80 or 70% in Chill, still in a Freeze or Stun, normal otherwise. Only one tint and two particle effects show at once, the first ones on this list: Freeze, Stun, Stagger, Ignite, Bleed, Wither, Chill, Shock, Blind. The hero's own effects also show as small icons above his life, with stacks and time left. Flashes, kicks and sounds of the big moments are in [spec 0008](0008-hit-feedback-and-deaths.md).

### Skills that keep their own rule

A card in the skill trees wins where it names a number. These do:

| Skill | Its own rule |
| --- | --- |
| Shield Bash | Staggers for 1.5 s |
| Keening, rank 3 | The first hit on a cowering enemy Staggers it, up to 3 s together |
| Defiant Roar, rank 3 | The one key that works while Frozen or Stunned, and it ends the hold. The 6 s rest starts then |
| First Frost | Basic attacks Chill up to 20%, at rank 3 for 6 s |
| Static Field | Three Shock stacks at once. Rank 3: Stuns without a crit |
| Struck Flint | Overload does light a new Ignite |
| Black Ice | Shatters when the Freeze ends by itself |
| Cold Patience | Pays out whenever a Freeze at full Chill is stopped by a rest or another hold |
| Long Winter | 1 s instead of 3 s before the next Freeze on a normal mob |

## Why these numbers

From [`status_sim.gd`](../../../tools/design/status/status_sim.gd). They are calculations on the average hero of [doc 04](../fundamentals/04-balance-targets.md#the-gear-we-assume), not playtests.

**How much of a hit is added damage?** Best roll of the best tier, on a basic attack. "All" is the weapon, gloves and both rings.

| Level | Sparth, Frost: weapon / all | Sparth, Lightning | Bow, Frost | Bow, Lightning | Skeans, Frost | Skeans, Lightning |
| --- | --- | --- | --- | --- | --- | --- |
| 8 | 25 / 37% | 31 / 44% | 26 / 41% | 32 / 48% | 37 / 57% | 44 / 64% |
| 30 | 20 / 31% | 29 / 41% | 21 / 34% | 30 / 46% | 32 / 51% | 42 / 62% |
| 60 | 17 / 27% | 26 / 38% | 18 / 30% | 26 / 42% | 28 / 46% | 38 / 58% |
| 85 | 15 / 23% | 22 / 34% | 15 / 26% | 23 / 38% | 24 / 41% | 34 / 54% |

- With Frost, one perfect mod is enough early on, when it is an exciting find. From level 60 a two-handed weapon needs help from gloves and rings, and that still works at level 85 (a 25% line would not).
- Lightning mods roll higher (spec 0005), so one perfect mod on the weapon is enough at every level. That gives Shock, 5 to 15% more damage, and no hold. An average or low roll needs help too.
- Skeans get there with one mod of either, because their own damage is small.
- **Mixing types:** with every way of spreading Frost, Lightning and Chaos over the four pieces, a Sparth or bow gets one type to count from level 30 on, skeans two, nobody three.

**How often does the bar fill?** Basic attacks only, as a stand-in for the whole fight, levels 1 to 60. A Mage who casts only light and medium spells adds nothing.

| Weapon | Chaser | Bruiser: first after, times | Rare chaser: first after, times | Boss: first after, times | Boss with today's rule |
| --- | --- | --- | --- | --- | --- |
| Sparth | dies first, or at the last blow at 60 | 2.4 to 3.0 s, 2 | 5.2 to 6.4 s, 1 to 2 | 10 to 12 s, 6 to 8 | **0** |
| Hand axe | dies first | 3.7 to 4.5 s, 2 | 7.6 to 9.3 s, 1 to 2 | 15 to 18 s, 5 to 6 | **0** |
| Bow | dies first | 4.5 to 5.5 s, 1 | 8.8 to 10.7 s, 1 | 18 to 22 s, 3 to 5 | **0** |
| Skeans | dies first | 6.4 to 7.8 s, 1 | 13 to 16 s, 1 | 26 to 32 s, 3 to 4 | **0** |
| Staff | dies first | 4.9 to 6.0 s, 1 | 9.5 to 11.6 s, 1 | 19 to 24 s, 3 to 4 | **0** |

So Stagger is for the big ones, and the Warrior is best at it. To stagger a chaser you need a skill that says so.

**How long can someone be held?** Every effect always ready, so the worst case.

| Target | With the 1 s rest between kinds | Without it |
| --- | --- | --- |
| Normal | 56% | 77% |
| Rare | 50% | 53% |
| Boss | 22% | 22% |

A normal mob has at least 1 s after every hold, enough to begin a blow.

**The hero in the worst pack:** act 4, seven enemies, two of them bruisers, and every hit is Frost.

| Rule | Held, standing / moving | Most in any 10 s | Life lost during one Freeze, no defences |
| --- | --- | --- | --- |
| 1.5 s, from any Frost hit | 73 / 48% | 9.0 s | 48% |
| 1.5 s, any Frost hit, a normal mob's rests | 32 / 30% | 4.0 s | 53% |
| **0.75 s, heavy attacks only, 6 s rest** | **10 / 5%** | **1.5 s** | **31%** |

A 1.5 s Freeze costs half his life before he can press a key: that is a death sentence with a delay. At 0.75 s it is a hard punishment for a slam he saw coming. The last column is what the other enemies do to him meanwhile.

## Worked example

A Mage throws Frost Shards (heavy, two Chill steps, rank 3 so it can Freeze) at a **rare** enemy, then a Lightning spell with a Stun talent. Times are examples, not cooldowns.

| Time | Hit | What happens |
| --- | --- | --- |
| 0.0 s | Shard | 20% slower. Bar 25 of 200 (each Shard is its own cast) |
| 1.0 s | Shard | Third step, so full Chill: **Freeze** for 1.5 s. The Chill is used up. Bar 50 |
| 1.5 s | Shard | Heavy on ice: **Shatter**, the Freeze ends. Then 20% slower again. Bar 75. It can't Freeze again until 5.5 s |
| 2.5 s | Lightning crit; the enemy burns | **Overload**; then 1 Shock, and 1.0 s has passed since the Freeze, so **Stun** for 0.4 s |

This is a unit test, together with every rule above that has a number.

## Build order for Gameplay

1. **Alpha:** the Stagger bar for all targets and "held" in the mob brain. Only Physical is in the Alpha.
2. Chill, Freeze and Shatter with the first Frost skill; the hero's side of rule 7 before any mob deals Frost.
3. Shock, Stun and Overload; then Blind.

## What this changes elsewhere

- **0003:** Freeze on the hero is 0.75 s, not 1.5 s (changed here).
- **Skill trees README:** points to this page (changed here). New against it: the 20% line, one fill per cast, rare bars of 200, the drain, the 1.0 s rest between kinds. The skill simulation has not been run again with the new rests; it holds enemies less, never more.
- **0008:** its rule 4 and its table no longer hold the 25% rule; they point to the bar here (changed).
- **Creatures:** `HitRules`, `stagger_share` and `poise_regen_share` make way for the bar in step 1.
- **0001 and `Player.min_speed_bonus`:** the slowest speed was −70% there and −50% in the fundamentals. The fundamentals win: both now say −50% (changed 30 Dec 2026), and a test holds them together.
- **`StatusFx`:** Chill plays at 0.6 and Wither at 0.85 of normal speed. They become 0.9 / 0.8 / 0.7 and 1.0.

## Out of scope

Resistances of each creature, which mobs deal which type, Root and other skill slows (the trees), the look of the icons, final sounds.

## How to test

**Automatic now,** on the reference rules, in `tests/unit/test_status_effects.gd`:

- every hold and rest of every target, to the tick at 60 and 120 Hz;
- the 20% line, Chill's steps and time, the bar (fill, once per cast, wait, drain), Shatter and Overload with both limits, the hero's rules, the worked example;
- the promises: held 50 to 60% (normal), 40 to 55% (rare), 15 to 25% (boss), 8 to 12% (hero) in the worst case; the hero at most 12% in the Frost pack; 3 to 8 Staggers in a boss fight with basic attacks.

**Automatic when built,** real scene, 60 and 120 Hz:

- A Sparth hits a training bruiser four times at base speed: Stagger on the fourth contact tick, 60 / 120 ticks long. A wind-up it was in ends on that tick, ring and sound too.
- A Frozen chaser stays on the spot for 90 / 180 ticks, blocks the way, isn't pushed by an axe hit, and starts its next blow from the beginning of the wind-up.
- Chill lands halfway through a wind-up: the blow comes on the tick it was going to.
- 1,000 ordinary Frost and Lightning swings on the hero: never held. One heavy Frost slam at full Chill: held 45 / 90 ticks, a dodge pressed 0.2 s before the end starts on the first free tick, one pressed 0.4 s before does not.
- A Dash through the same slam: no Chill, no Freeze. A slam in mid-Leap: he lands, then freezes.
- A Blinded hero hits a dummy 100 times: 100 hits, each 20% smaller.
- An axe with 19% average Frost never Chills; with 20% it always does, on low rolls too.
- Blind on a chaser: about 200 of 1,000 blows miss. Chill plus other slows never goes past 50%, or 30% on a boss.

**By eye (five minutes, game camera):** a tester who hasn't read this names the effect on five enemies, one each of Chill, Freeze, Stagger, Ignite and Shock, at least 4 out of 5. Then he fights the Frost pack and answers one question: "Did you ever lose control without knowing why?" The answer must be no.
