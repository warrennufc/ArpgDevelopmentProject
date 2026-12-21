# Story review: gear base names in spec 0005

Owner: Story. Asked for by Design in spec 0005 ("All band words are
placeholders for Story to review", PR #51) and by the Technical Director, Game
Director and QA reviews on that PR (the two-handed axe name clash, and "Mana
Shield" in a game with no mana). Follows the
[naming and tone guide](naming-and-tone.md) (#15).

**Status: PROPOSED.** Story recommends; Design applies the names in
`tools/design/gen_gear_tables.py` and regenerates the JSON. M decided the
defence rename in section 3 on 2026-12-21: Mana Shield becomes **Mana
Barrier**, and the hybrid band word "Warded" becomes **"Ember-Lit"**.
Nothing on this page waits for M any more.

## References used

1. **Period sources on Irish arms, 1300-1600.**
   - Gallowglass fought with the long-hafted two-handed axe, called the
     *sparth* in English sources. They wore a mail shirt over a padded,
     quilted coat (the *cotún*, English *aketon*). See
     [Galloglass](https://en.wikipedia.org/wiki/Galloglass), which quotes John
     Dymmok's *A Treatice of Ireland* (c. 1600), and
     [Renaissance Armies: The Irish](https://myarmoury.com/feature_armies_irish.html),
     which gives the axe as "up to six feet long" and draws on John Derricke's
     *The Image of Irelande* (1581).
   - Kern fought "with darts and skeanes" (William Camden, *Britannia*). The
     skean is a long knife, and the bows were shorter than the English
     longbow. See ['Hags of hell': late medieval Irish kern](https://historyireland.com/?p=6049),
     *History Ireland*, which also cites Dymmok, Spenser and Gerald of Wales.
   - Our own period notes: `docs/art/inspiration/reference/act1-drowned-strand.md`
     ("the long-hafted **sparth axe**") and its README ("a *sparth* axe, not
     'big axe'").
2. **Our decisions.** Spec 0004 (PR #49) names the Warrior's two-hander the
   **sparth** and the one-hander with the targe the **bearded axe**. The art
   kit agrees (`MainHand_Sparth`, `MainHand_BeardedAxe` in
   `docs/art/blender/`). M's rule is that there is no mana (no mana, rage or
   potions).
3. **Originality check.** Each word was checked against defence and material
   names used in the best-known ARPGs and MMOs, so we don't borrow one. The
   findings are in section 4.

## 1. The two-handed axe line (fixes the clash)

The two-handed line was called "Bearded Axe", but the bearded axe is the
one-hander in spec 0004. Bearded axes were mostly one-handed, and the
gallowglass two-hander was the sparth, so the two-handed line becomes the
**Sparth**. The tooltip's type line still says "Two-Handed Axe" under the
name, so a player who doesn't know the word still knows what it is.

| Band | Was | Proposed | Why |
| --- | --- | --- | --- |
| 1 (Alpha) | Rusted Bearded Axe | **Rusted Sparth** | The clash. Matches spec 0004 and the art kit |
| 2 | Bearded Axe | **Ash-Hafted Sparth** | Ash was the usual wood for a long haft |
| 3 | Iron Bearded Axe | **Iron Sparth** | |
| 4 | Long-Hafted Axe | **Long Sparth** | Same idea, kept in the line's name |
| 5 | Gallowglass Axe | **Gallowglass Sparth** | |
| 6-10 | Barrow / Black Iron / Oathbound / Cairnforged / Kingshold Axe | **Barrow-Iron Sparth**, **Black Iron Sparth**, **Oathbound Sparth**, **Cairnforged Sparth**, **Kingshold Sparth** | Same band words as plate (Barrow-Iron at band 6), so a matched kit reads as one set |

One-handed axe line (spec 0004's bearded axe):

| Band | Was | Proposed | Why |
| --- | --- | --- | --- |
| 2 | Wood Hand Axe | **Woodcutter's Axe** | "Wood Hand Axe" reads as an axe made of wood |
| 4 | Bearded Hand Axe | **Bearded Axe** | Spec 0004's own name for the one-hander. It is also the base the naming guide's magic and rare examples use |

The other one-handed names (Rusted Hand Axe, Iron Hand Axe, Gallowglass Hand
Axe and so on) stay as they are.

## 2. Period and tone fixes in the other band words

| Line (generator list) | Was | Proposed | Why |
| --- | --- | --- | --- |
| Bow, band 6 | Bog-Oak Bow | **Holly Bow** | Bog oak is waterlogged, blackened wood, too brittle to bend. Holly is a native Irish wood that makes a sound self bow |
| Bow, band 7 | Horn Bow | **Heartwood Bow** | Horn composite bows belong to the steppe, not Ireland. A good yew stave keeps the dark heartwood on the belly of the bow |
| Bow, band 9 | Elkhorn Bow | **Horn-Nocked Bow** | The giant Irish elk died out thousands of years before 1300. A bow is never made of horn, but horn tips (nocks) for the string were real |
| Skean, band 9 | Elkhorn Skean | **Staghorn Skean** | No elk, as above. Red deer were the great game, and staghorn knife grips were common |
| Leather, band 9 | Elkhide (Hood, Jerkin, Bracers, Boots) | **Stag-Hide** | Same reason |
| Plate + Leather hybrid, boots | Jackboots | **Buskins** | "Jackboot" is a late-1600s word. Buskins were 1500s riding boots |
| Leather + Plate hybrid | Studded (Hood, Jerkin, Bracers, Boots) | **Splinted** | Studded leather armour is a modern myth. Leather set with narrow iron splints (splinted vambraces and greaves) is real 1300s work, and it stays distinct from the Brigandine, which is the plate-led hybrid |
| Hybrid band word, band 5 | Lined | **Felted** | Avoids "Lined Hide-Lined Robe" |
| Hybrid band word, band 8 | Runed | **Knotwork** | Runes are Norse. Irish work used interlace knots and ogham |
| Hybrid band word, band 9 | Ancient | **Clan** | "Ancient" is abstract. A clan piece is one a family kept and handed down. (Heirloom was considered and dropped: it is a World of Warcraft item category) |
| Hybrid band word, band 10 | Hallowed | **Princely** | "Hallowed" sits too close to the guide's "holy" ban. Irish lords were styled princes |

Kept on purpose: **Horn Lantern** (horn-paned lanterns are period),
**Studded Targe** and **Studded Belt** (studs on shields and belts are real),
**Kettle Hat**, **Brigandine**, **Saffron**, **Brogues**, **Wolfhide**
(wolves lived in Ireland until the 1700s), **Ogham** and the **Torc** amulets
(old bog finds, worn as heirlooms).

## 3. "Mana Shield" is renamed "Mana Barrier" (DECIDED by M, 2026-12-21)

M's brief names the three defences Armor, Dodge and Mana Shield. "Mana
Shield" is also the name of a famous Diablo II skill, so this page offered
other names: **Barrier**, Ward and Caim. Ward was rejected because Path of
Exile already has Ward as a defence on its Runic bases. Caim is a real Irish
and Scottish prayer of encircling, but players won't know the word.

**M chose "Mana Barrier"** on 2026-12-21. It keeps the word players know
from the brief and drops the Diablo II skill name.

What this means for the other departments:

- **Design:** the Runecloth defence key `mana_shield` becomes `mana_barrier`.
  Spec 0005's stat lines read "+# Mana Barrier". Spec 0004's focus line
  reads "the focus brightens when Mana Barrier absorbs a hit".
- **Tooltip (Design and UI):** M has ruled out mana as a resource, and
  nothing costs anything to cast. So the first tooltip line must say what the
  barrier is, so nobody looks for a mana bar. Story's suggested line: "A
  shell of emberlight that takes blows before your life does, and slowly
  fills again."
- **"Warded" becomes "Ember-Lit" (DECIDED by M, 2026-12-21 07:18 UK).**
  The hybrid band word "Warded" (Warded Helm, Warded Mail) sits too close to
  Path of Exile's Ward, so it becomes **"Ember-Lit"** (Ember-Lit Helm,
  Ember-Lit Mail). M chose it because it suits the star splinter the hero
  carries inside. This replaces the short-lived "Warded stays" note.
  "Barred" was considered and dropped because it reads as prison bars.

## 4. Player-facing material names

"Runecloth" is the name of a well-known cloth trade good in World of Warcraft,
and runes are Norse, not Irish. **Proposed:** players see **Cloth** (Plate,
Leather, Cloth). Whether the `runecloth` id in data changes too is Design's
call. Plate and Leather need no change.

## Length check

After these changes, the longest base names are the runecloth-led hybrid boots
at up to 27 characters (for example "Princely Hide-Lined Brogues"). That is
longer than the guide's old limit of 1-2 words, so the guide's limit is
updated to match what spec 0005 needs: **at most 4 words and at most 28
characters**, so a name fits on one tooltip line (the longest by words is
"Black Iron Hand Axe"). With every rename on this page applied, all 430 names
in PR #51's table pass, and none repeats.

## Done means

- [ ] Design applies sections 1, 2 and 4 in `gen_gear_tables.py` on PR #51 and
      regenerates the JSON.
- [x] M decides the section 3 name (Mana Barrier, 2026-12-21).
- [ ] Design and Gameplay rename the key `mana_shield` to `mana_barrier`.
- [x] M decides "Warded" to "Ember-Lit" (approved, 2026-12-21).
- [ ] Design renames the "Warded" hybrid line to "Ember-Lit" on #51.
- [ ] Story re-checks the regenerated `gear_bases.json` against this page.
