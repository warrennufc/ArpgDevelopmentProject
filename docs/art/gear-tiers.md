# Gear tiers: from rags to relics (v0.1)

Direction from M (19 Dec 2026): all armour is dark, gritty and broken in (rags, worn leather,
dull dark steel, old clothing). The hero starts with little armour; gear gets heavier and carries
more design as the game goes on.

Tier is the *look* of an item and grows with zone level. Rarity (white / blue / yellow / amber-gold)
stays a separate signal: the label and drop colour, plus a small trim accent on uniques.

| Tier | Name | Where (level) | Warrior | Ranger | Mage | Ornament |
|---|---|---|---|---|---|---|
| 1 | Castaway | Act 1 start (1-10) | Quilted gambeson, wool trews, boots, belt; bare head and hands | Léine, trews, brogues, hood; no jerkin, mantle or bracers | Robe, dark hose, soft boots, wraps; bare head | None: patches, frayed hems, rope and knots |
| 2 | Wayfarer | Act 1 late to Act 2 (10-25) | Mail hauberk and skirt, bascinet + aventail, spaulders, gloves | Leather jerkin, fringed mantle, bracers | Deep cowl, rope sash, glyph bands | Rivets, buckles, simple stitching |
| 3 | Hardened | Act 2 to Act 3 (25-45) | Brigandine or plates over mail, gorget, vambraces, greaves | Studded or scale-backed leather, fur collar, layered cloak | Layered robes, metal clasps, bone and charm talismans | Engraved trim, knotwork bands on edges |
| 4 | Relic | Act 4 (45-60) | Blackened plate harness, crested helm | Dark scale, antler and horn fittings | Tall vestments, bronze torcs, inscribed panels | Full Celtic knotwork etching, silhouette pieces (crests, high collars) |

Rules
- Every tier keeps the same wear: dirt in folds, grit, old stains, mud up the hems, rust on steel,
  ragged cloth edges. Higher tiers are heavier and more ornate, never clean or shiny.
- Colours stay dark and desaturated at every tier. Orange stays reserved for the chest ember, fire and
  beacons, plus the amber-gold trim on uniques.
- The silhouette widens with tier, so power reads from the isometric camera.
- Budget stays at 31k triangles per dressed character. Heavier pieces hide the layers under them,
  and the body mask and layer mask remove the hidden faces.
- Build: `build_gear.py OUT <class>_starter` makes tier 1 by leaving off tier 2's heavy pieces
  (`STARTER_DROP`). Tiers 3 and 4 will be new pieces on the same slots and rig (character-rig-standard.md),
  coming from concept sheets and the TRELLIS import pipeline (pipeline/README.md).
