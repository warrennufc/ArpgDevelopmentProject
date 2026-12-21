# 0001: One nameless hero, three classes

Status: decided by M on 2026-12-18. The full design and lore notes are in the
"Emberfall: The Ember-bearer and the three classes" Claude Doc
(https://claude.ai/artifact/1vybi4FLnW8KWn2kKP65PJ). This file is the short
version for code agents.

## The hero

- The player character is the **Ember-bearer**: a survivor of an exile ship
  wreck with a splinter of the fallen star in its chest. The ember explains
  why the hero respawns at the zone entrance, why campfires save the game,
  and why darkness hurts.
- The hero has **no name** and there is **no customisation**. Character
  creation is choosing a class. One base model is used for every hero, and all
  gear is built to rig onto it.
- NPCs use a **title** that changes with the act and with what the player has
  done. Examples: Stranger, the Drowned One, Lamplighter, Outlander or
  Shieldkin, Shieldfriend, Glowkiller, Wayfinder, Pilgrim, Spark, Challenger
  (from bosses), Ember-thief (from the Sluagh and the Black Queen), and
  Dawnbringer (after the ending). A save slot shows title, class and level.

## Classes

The class is chosen at the start. Weapons and drops are locked to the class,
and about 75% of drops are usable by the player's class.

| Class | People | Weapon setups | Movement (Space) | Defence (stat) |
| --- | --- | --- | --- | --- |
| Warrior | Gallowglass | Two-hander, or one-hander + shield | Leap | Armor (Strength) |
| Ranger | Kern | Bow, or paired daggers | Dash | Dodge (Agility) |
| Mage | Solasi | Staff, or wand + focus | Blink | Mana Barrier (Intellect; renamed from Mana Shield by M, 2026-12-21) |

- Abilities use no resource. Cooldowns limit them, and every landed basic
  hit takes **0.25 s** off each skill cooldown (M, 2026-12-18; spec 0002).
  It does not shorten the class dodge cooldown (M, 2026-12-21).
- The class dodge is on Space with a **3 s cooldown** (M, 2026-12-18): Warrior
  Leap 5 m with 50% damage reduction, Ranger Dash 5 m with
  0.25 s of invulnerability, Mage Blink 6 m (issue #17). These are M's
  numbers; the tunable values live in `data/`, not in code.
- Damage types: Physical, Fire, Frost, Lightning, Chaos.

## Skill trees

- 1 skill point per level gained (levels 2 to 100): 99 points by level 100.
  The core skill (below) is learned free at level 1 and costs no point
  (PROPOSED reading of M's "1 point per level"; the talent details wait
  for the skill-tree pass, M 2026-12-21). Respec: see below.
- Each class has 3 trees. Each tree has 10 talents over 5 tiers (tiers 1 to 4
  hold the actives and passives, tier 5 is the capstone; the Skills tab
  places each talent):
  - 4 actives, up to 5 ranks each
  - 5 passives, up to 3 ranks each
  - 1 capstone, 1 rank
- Tier 2 opens after 5 points spent in that tree, tier 3 after 10, and tier 4
  after 15. The capstone needs 20 points in the tree and character level 30.
- Each class also has one core skill learned at level 1, outside the trees
  (Warrior Sundering Strike, Ranger Blast Shot, Mage Fireball). Tier 1 holds 2
  actives, so a hero who stays in one tree has 3 to 4 actives by level 10 (core
  skill, the 2 tier-1 actives and a tier-2 active once 5 points are in). A
  hero who spreads 1 point into each tree's tier-1 actives can hold up to 7
  by then; the hotbar, not the tree, limits how many are in use.
- The single source for skill names and effects is the Skills tab of the
  combat doc: https://claude.ai/artifact/E2r21mYWaixLEV9R8bsYbz (16 skills per
  class: 3 trees x (4 actives + 1 capstone) + 1 core skill).
- Spec 0004 (`docs/design/specs/0004-class-identity.md`, PR #49) owns the
  skill content from here on: its skill changes, gap-closers and the
  weapon-lock principle (no skill, item or passive lets a class use another
  class's weapon or borrow its skills). Where this record and 0004 differ on a
  skill, 0004's parts that M decided win; its PROPOSED parts (for example its
  §6 tree changes and gap-closer cooldowns) wait for M. This record keeps the
  tree rules. 0004 is still on its PR branch, so the path resolves on `main`
  once #49 merges.
- Some passives boost skills in the class's other trees (cross-tree synergy).
- Each tree leans on one weapon setup. Skills are tagged Melee, Ranged or
  Spell and need a matching weapon.

| Class | Trees (weapon fit) |
| --- | --- |
| Warrior | Bulwark (one-hander + shield), Ravager (two-hander), Warcry (either) |
| Ranger | Hunter (bow), Rogue (daggers), Saboteur (either; Chaos specialty) |
| Mage | Fire, Frost, Storm (any weapon; a staff makes spells bigger and slower, a wand + focus makes them faster, and the focus adds Mana Barrier) |

## Respec (M, 2026-12-21: Design decides)

M asked for respec to be free in town for now, or to cost gold at a rate
linear with the story, and left the choice to Design. Decision:

- Respec happens only in town (each act's town), at any time, one point at a
  time or the whole class at once.
- **Now (Alpha and until playtests log gold per zone): free.**
- **Later: gold per refunded point**, cost = 5 + 2 x character level
  (7 gold at level 1, 25 at level 10, 125 at level 60). It uses the same
  linear curve as the vendor base price (5 + 2 x item level, spec 0005), so
  it grows linearly with the story, as gold drops do. A full respec at
  level 60 (59 points) costs 59 x 125 = 7,375 gold. Switching it on, and the
  final rate, follow the gold playtests M approved on 2026-12-20; until then
  the rate is PLACEHOLDER (#124).
- A single-point refund takes back the most recent tier first: it is refused
  if it would leave a higher tier of that tree holding points below its
  threshold (the player removes those first).

## Worked example

A level 30 Warrior has 29 points (levels 2 to 30).

- 20 points in Ravager opens tiers 2, 3 and 4 (at 5, 10 and 15 points) and,
  with level 30 reached, unlocks its capstone. A 21st point takes the
  capstone's single rank. The tree holds 4 x 5 + 5 x 3 + 1 = 36 ranks, so 21
  fits.
- The other 8 points go to Warcry: tier 2 opens (5 points or more), tier 3
  does not (it needs 10).
- The same hero at level 29 has 28 points. Even with 20 in Ravager, the
  capstone stays locked, because it also needs level 30.
- The earliest capstone is at level 30. A hero has 21 points (20 to unlock
  plus 1 to take it) at level 22, so the level gate, not the points, is what
  holds the capstone back.

## Acceptance criteria (for the skill-tree build and QA)

1. Unspent points = character level - 1 - points spent (total 0 at level 1,
   99 at level 100).
2. Tier N (1 to 4) of a tree is locked while points spent in that tree are
   below 5 x (N - 1); tier 1 is always open.
3. The capstone is locked unless points in its tree are 20 or more **and**
   character level is 30 or more.
4. A talent never takes more ranks than its max (active 5, passive 3,
   capstone 1).
5. Respec works only in town. A full respec returns every spent point; the
   core skill stays learned. While respec is free, the gold cost is 0; once
   switched on, each refunded point costs 5 + 2 x level gold.
6. A single-point refund is refused if it would leave points in a tier whose
   threshold the tree no longer meets (example: 10 points in a tree with 1 in
   tier 3; refunding a tier-1 point is refused until the tier-3 point goes).
7. Equipping a weapon of another class is refused, and a skill whose tag does
   not match the held weapon cannot be used (spec 0004).

## Story rules this depends on

- Play is linear with one fixed ending and no story choices.
- Rescued survivors give permanent survival boons in town. They do not gate
  skills.
- Names are anglicised Irish, in the spirit of 1300 to 1600.

## For code agents

- Model each tree as a `.tres` file. Each talent lists its tier, max ranks,
  type (active, passive or capstone), weapon tag and per-rank values.
- Unlocking a tier is a pure function of points spent in that tree and the
  character's level, so it can be unit tested.
- The Alpha covers levels 1 to 10.
