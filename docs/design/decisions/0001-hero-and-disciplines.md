# 0001: One nameless hero, three disciplines

Status: decided by M on 2026-12-18. Full design and lore notes: the
"Emberfall: The Ember-bearer and the three disciplines" Claude Doc
(https://claude.ai/artifact/1vybi4FLnW8KWn2kKP65PJ). This file is the short
version for code agents. It replaces the earlier plan of three playable
classes (Warrior, Ranger, Wizard).

## The hero

- There is one player character, the **Ember-bearer**. It has no class, no
  people and no name.
- The hero survived the wreck of an exile ship. A splinter of the fallen star
  (the ember) lodged in its chest. The ember is the reason the hero respawns,
  the reason campfires work as save points, and the reason darkness is
  dangerous.
- Character creation: 2 body types, about 6 face and 6 hair presets. There is
  no name field.
- NPCs call the hero by a **title** that depends on the act and on reputation
  with their people, for example Stranger, the Drowned One, Lamplighter,
  Outlander, Shieldfriend, Glowkiller, Wayfinder, Pilgrim, Spark, Challenger
  (bosses), Ember-thief (the Sluagh and the Black Queen), and Dawnbringer
  (after the ending). A save slot shows the current title and level.

## Disciplines

The world has three peoples. Each one teaches a fighting discipline, and the
hero can learn and mix all three.

| Discipline | Taught by | Trees | Defence it leans on |
| --- | --- | --- | --- |
| Might | Gallowglass (mountain holds, Act 2) | Bulwark, Ravager, Warcry | Armor (Strength) |
| Cunning | Kern (coast and jungle, Act 3) | Hunter, Rogue, Saboteur | Dodge (Agility) |
| Sorcery | Solasi (the capital, Act 4) | Fire, Frost, Storm | Mana Shield (Intellect) |

- Each tree has 4 tiers plus a capstone. You get 1 skill point per level, 99 by
  level 100. Respec is free at any time.
- Weapons are open to everyone. Skills are tagged Melee (needs a melee
  weapon), Ranged (needs a bow) or Spell (works with any weapon).
- There is one dodge on Space with a 3 s cooldown. Its form comes from the
  equipped weapon: a two-hander or shield gives Dash (a 4 m shoulder charge), a
  bow or daggers gives Leap (a 5 m jump with brief invulnerability), and a
  staff or wand gives Blink (a 6 m teleport).
- Signature mechanics come from what the player does. Melee hits build
  Momentum, bow shots build Steady Aim, and mixing damage types triggers
  elemental reactions.
- Damage types are Physical, Fire, Frost, Lightning and Chaos. Storm is the
  Lightning tree. Chaos is the Saboteur's specialty.

## Unlocking tiers

A tier opens when the character reaches its level **and** has met the tier's
story requirement for that discipline's people.

| Tier | Level | Story requirement |
| --- | --- | --- |
| 1 | 1 | None. Teachers in Ballywrack (Act 1) show the first skill. |
| 2 | 12 | 2 survivors of that people rescued (any act) |
| 3 | 24 | 5 survivors of that people rescued (4 for the Solasi) |
| 4 | 36 | Homeland master's task done: Dunkeel, Kilfarrow or Rathsolas |
| Capstone | 48 | Same as tier 4 |

- Every act has at least 2 survivors of each people, out of 6 to 10 survivors
  in total.
- Unlocks are permanent. A respec never removes them.
- A rescued survivor also gives a permanent survival boon in town.

## Story rules this depends on

- Play is linear and the game has one fixed ending, with no story choices.
  The story is told through the world and its NPCs.
- Names are anglicised Irish, in the spirit of 1300 to 1600: Dorcha (the
  land), Rathsolas (the capital), the Sluagh (monsters), Iseult the Black Queen
  (final boss).

## For code agents

- Model a discipline unlock as data: one `.tres` per tree that lists its tiers,
  the level for each tier, and the requirement for each tier (a survivor count
  per people, or a quest flag).
- Keep the rescued-survivor counts per people in the save file.
- The Alpha covers levels 1 to 10 and one starter skill per discipline (issue
  #5). Tier gating can be stubbed until survivors exist.
