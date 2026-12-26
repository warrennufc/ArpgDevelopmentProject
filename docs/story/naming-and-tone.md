# Naming and tone guide: skills, items and mobs

Owner: Story. Issue #15. Applies to every player-facing name in the Alpha
(skill bar, tooltips, item labels, mob nameplates, the debug HUD once it shows
text to players) and to everything after it.

This guide follows M's decisions so far: Emberfall is set in **Dorcha**, a
grim, drowned land drawn from Ireland around 1300 to 1600; the hero is the
nameless **Ember-bearer**; there are three classes, **Warrior**, **Ranger** and
**Mage**; the monsters are the **Sluagh**. See
[0001-hero-and-classes](../design/decisions/0001-hero-and-classes.md) once it
is merged.

## The tone in one line

A cold shore after a wreck: plain words, wet and burnt things, old faith, very
little hope. Names should sound like something a tired survivor would call a
thing, not like a sales pitch.

## General rules

1. **Plain English first, Irish colour second.** Most names are ordinary
   English words (Strike, Shot, Hook, Brand). Irish colour comes from places,
   peoples and a few loan words, used sparingly so players can still read the
   skill bar at a glance.
2. **Anglicised spellings only.** Use the spellings already chosen (Dorcha,
   Rathsolas, Sluagh, Gallowglass, Kern, Solasi). No accents (fadas) in UI
   names, so every font and future language can render them.
3. **Short.** Skills: 1 to 3 words, at most 18 characters. Item base types:
   at most 4 words and 28 characters, so they fit one tooltip line (spec
   0005's banded names need the room). Mob names: 1 to 3 words. Unique items: at most 4 words.
4. **Concrete nouns and verbs.** Prefer things you could touch or hear (salt,
   ash, iron, bog, tide, bone, peat, rope, lantern) over abstract fantasy words
   (doom, chaos, ultimate, mega, supreme).
5. **Title Case** for every name. Class, people and place names are always
   capitalised in descriptions too.
6. **Original only.** No names, phrases or naming jokes from any existing game,
   book or film. If a name feels familiar, change it. Real Irish myth figures
   are not used by name (no Cú Chulainn, no Morrígan); we borrow only the feel.
7. **Mage, not Wizard.** M renamed the class. Use Mage in all text; older
   notes that say Wizard mean Mage.

## Words to reach for, and words to avoid

| Reach for | Avoid |
| --- | --- |
| ember, cinder, ash, brand, char, smoke | holy, divine, sacred light |
| tide, wrack, salt, brine, drowned, keel | ocean of, abyss, void |
| bog, peat, turf, moor, cairn, barrow | dungeon, castle, kingdom |
| iron, hook, gallows, rope, chain, bone | laser, plasma, energy, power-up |
| frost, rime, sleet, hail | ice-blast, freezy, cool |
| dusk, lantern, beacon, dawn | darkness lord, shadow master |
| kin, oath, toll, debt, wake (for the dead) | hero, chosen one, legend |

Modern words, jokes and puns are out. "Fallen", "dark" and "shadow" are allowed
but worn out: use them at most once per item list.

## Skills

Pattern: **verb or adjective + noun**, or a **single strong noun**. The name
says what the skill does with the weapon in hand.

| Class | People | Weapon words | Element or theme words |
| --- | --- | --- | --- |
| Warrior | Gallowglass | axe, edge, haft, targe, shield, hook | iron, oath, blood, war-cry, toll |
| Ranger | Kern | arrow, shaft, skean (dagger), snare, quiver | bog, briar, gutter, smoke, rot (Chaos) |
| Mage | Solasi | staff, wand, focus, lantern | fire, frost, storm, ember, cinder, rime |

Alpha core skills (from the decision record): **Sundering Strike** (Warrior),
**Blast Shot** (Ranger), **Fireball** (Mage). Fireball is a plain genre word
and is kept because a new player instantly knows what it does; later Mage
skills should lean more on Emberfall's own words (Cinderfall, Rime Lance).

Examples that fit, as patterns only, not a skill list (the Skills tab of the
combat doc stays the single source of skill names):
- Warrior: Oathbreaker Swing, Targe Rush, Iron Toll, Gallows Hook
- Ranger: Bogshot, Briar Volley, Gutter Skean, Smoke Snare
- Mage: Cinderfall, Rime Lance, Storm Lantern, Ember Veil

Tree names are fixed: Warrior Bulwark, Ravager, Warcry; Ranger Hunter, Rogue,
Saboteur; Mage Fire, Frost, Storm. Capstones get a two-word name ending in a
strong noun (for example "Last Bulwark"), so they read as the end of a tree.

Tooltips: first line says what happens, in under 12 words, with numbers. Flavour,
if any, goes on a second line in italics and is at most one short sentence.

## Items

### Base types

Plain, period-true names for what the thing is. Each class's weapons:

| Class | Alpha base | Later bases (examples) |
| --- | --- | --- |
| Warrior | Rusted Sparth (two-hander) | Gallowglass Sparth, Bearded Axe (one-hander), Iron-Rimmed Targe |
| Ranger | Wrack-Wood Bow | Yew Longbow, Kern Skean, Paired Skeans |
| Mage | Driftwood Staff | Ash Wand, Lantern Focus, Solasi Staff |

The **sparth** is the gallowglass's long-hafted two-handed axe; the **bearded
axe** is the one-hander carried with the targe (spec 0004). Never call the
two-hander a bearded axe. The tooltip's type line ("Two-Handed Axe") carries
the plain meaning under a period name.

Armour bases name the material and the piece: Salt-Stiff Jerkin, Mail Coif,
Peat-Black Hood, Rope-Bound Boots. Story's review of every banded base name in
spec 0005, with the period sources behind each change, is in
[gear-base-names-review.md](gear-base-names-review.md).

### Magic and Rare items (blue and yellow)

- **Magic**: one prefix word and/or one "of" suffix around the base:
  *Tide-Worn Bearded Axe of Embers*. Prefixes are materials or states
  (Salt-Cured, Ashen, Rimed, Bog-Stained, Iron-Shod); suffixes are "of" + a
  noun (of Embers, of the Shoal, of Long Dusk, of Cinders).
- **Rare**: a generated two-word name from two short word lists, then the base
  on the second line: **Wrack Hunger** / Bearded Axe. First list: grim nouns
  (Wrack, Cairn, Gallows, Brine, Toll, Ash, Barrow, Keel). Second list: what it
  does or wants (Hunger, Song, Debt, Mouth, Wake, Bite, Grief, Tooth). Design
  owns the actual word lists in `data/`; Story reviews them.
- Affix names describe the stat loosely and never name the number (no "of +5
  Strength").

### Unique items (orange)

A proper name with a person, place or event of Dorcha behind it, and one line
of grim flavour text. Pattern: **"Name's Thing"** or **"The Thing of Place"**.
Examples: *Aoife's Last Oar*, *The Lantern of Kilfarrow*, *Fergal's Unlit
Brand*. Each unique's flavour line must fit the story doc, so Story writes or
checks every unique.

## Mobs

The Sluagh are the drowned and the starless dead of the Long Dusk. Mob names
say **what the thing was** and **what the Dusk made of it**.

- Pattern: **state + former thing** (Drowned Oarsman, Ash-Eaten Kern, Starless
  Hound) or a **folk name** a survivor would use (Wrackling, Peat Crawler,
  Lantern-Thief).
- Act-specific words: Act 1 shore and wreck (drowned, wrack, brine, keel);
  Act 2 mountain holds (cairn, barrow, iron, unlit); Act 3 forest and abbey
  (briar, rot, bog, penitent); Act 4 the ruined city (glass, ember, ash,
  hospice).
- Champions and rare mobs add one title: *Moll the Brine-Hag*,
  *Corrig the Hookhand*. Use short, made-up Irish-sounding first names; check
  each one against real place and saint names to avoid odd meanings.
- Bosses use their court title as in the story doc (the Wrack Mother, Lord
  Marshal Fergal the Unlit, the Thorn Abbess, Iseult the Black Queen).

### Alpha test floor names

| Thing | Name shown in game | Note |
| --- | --- | --- |
| Training dummy | **Wicker Effigy** | A woven straw figure survivors beat for practice; doesn't fight back |
| Melee chaser | **Drowned Oarsman** | A wrecked ship's rower, waterlogged and fast; the first Sluagh the player meets |
| Plain test floor | **The Salt Flats** | Debug name only; not a story zone |

## Checklist for any new name

- [ ] Fits a pattern above and the length limit
- [ ] Plain enough to read at a glance on the skill bar or a nameplate
- [ ] Uses only anglicised spellings, no accents
- [ ] Not taken from, or close to, a name in an existing game
- [ ] Stored as data (in `story/` or `data/`), not hard-coded in a script
