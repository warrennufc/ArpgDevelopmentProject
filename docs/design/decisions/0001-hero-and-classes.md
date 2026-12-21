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

- Abilities use no resource. Cooldowns limit them, and basic hits shorten
  cooldowns slightly. The Combat thread sets the movement cooldown and
  distances.
- Damage types: Physical, Fire, Frost, Lightning, Chaos.

## Skill trees

- 1 skill point at level 1, then 1 per level: 99 by level 100. Free respec.
- Each class has 3 trees. Each tree has 10 talents over 5 tiers:
  - 4 actives, up to 5 ranks each
  - 5 passives, up to 3 ranks each
  - 1 capstone, 1 rank
- Tier 2 opens after 5 points spent in that tree, tier 3 after 10, and tier 4
  after 15. The capstone needs 20 points in the tree and character level 30.
- Each class also has one core skill learned at level 1, outside the trees
  (Warrior Sundering Strike, Ranger Blast Shot, Mage Fireball). Tier 1 holds 2
  actives, so the player has 3 to 4 actives by level 10.
- The single source for skill names and effects is the Skills tab of the
  combat doc: https://claude.ai/artifact/E2r21mYWaixLEV9R8bsYbz (16 skills per
  class).
- Some passives boost skills in the class's other trees (cross-tree synergy).
- Each tree leans on one weapon setup. Skills are tagged Melee, Ranged or
  Spell and need a matching weapon.

| Class | Trees (weapon fit) |
| --- | --- |
| Warrior | Bulwark (one-hander + shield), Ravager (two-hander), Warcry (either) |
| Ranger | Hunter (bow), Rogue (daggers), Saboteur (either; Chaos specialty) |
| Mage | Fire, Frost, Storm (any weapon; a staff makes spells bigger and slower, a wand + focus makes them faster, and the focus adds Mana Barrier) |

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
