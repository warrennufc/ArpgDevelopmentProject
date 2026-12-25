# Gear catalogue

Owner: Design (this folder), Art (models), Animation (holds) · Issue: #18 · Status: **PROPOSED**. Everything on these pages waits for M unless a line says "decided".

What each base type in [spec 0005](https://github.com/warrennufc/ArpgDevelopmentProject/pull/51) should **look like, sit like and move like** on the one hero body. Spec 0005 owns the numbers, names and drop rules, [spec 0004](https://github.com/warrennufc/ArpgDevelopmentProject/pull/49) owns reach and swings, and the [hold rules](https://claude.ai/artifact/W7zHzrVJiJyGv1KAHpXGgK) own how a weapon is held. This catalogue never repeats their numbers as a second source; where a number is quoted, theirs wins.

- [weapons.md](weapons.md): the eight weapon and off-hand lines, plus a proposed sword.
- [armour.md](armour.md): four slots in nine materials, belts and jewellery, and the Ember-Lit line.
- [board/](board/notes.md): rough fit renders of six key pieces on the hero's body.

## What M decides

1. **Four looks** (Castaway, Wayfarer, Hardened, Relic) with trim changes between, rather than a new model every ten levels. Recommended: yes.
2. **The Ember-Lit pulse** as the only armour that ever lights up. Recommended: yes.
3. **A one-handed sword** as the Warrior's second one-hander. Recommended: yes, after the axes are finished; nothing here depends on it.
4. **Rarity as finish only**, with rarity colour kept to labels and beams. Recommended: yes.

## Rules every piece follows

### 1. What the camera can see

The game camera is orthographic, 18 m tall, tilted 35.264°. At 1080p that is **60 pixels per metre**, so:

| To get | Across the screen | Upright | Lying on the floor, pointing at the camera |
| --- | --- | --- | --- |
| 6 px, the smallest shape that may **identify** a base type | 10 cm | 12.5 cm | 17.5 cm |
| 3 px, the smallest trim that may show rarity or band (a block of value, not a pattern) | 5 cm | 6.5 cm | 9 cm |

Anything smaller is close-up and tooltip detail: rivets, stitches, knotwork lines. Upright lengths shrink to 0.816 of their size and lengths along the floor to 0.577. A shape that points at the camera shows less still, so check it in its real hold.

**Worked example:** a 1.5 m haft held upright is 1.5 x 0.816 x 60 = 73 px. The 36 cm sparth blade, flat-on and upright, is 18 px. A 2 cm knotwork edge is about 1 px and will not be seen in play.

### 2. One body, two heroes

M decided (2026-12-21) that the player picks a male or female hero. Both use the same 56 bones, weights and UVs, so a base type is **one design, one mesh set, one set of names**. Fit differences are handled by re-running the fit on each body, not by a second design: same garment, same coverage, same hem heights measured from the joints. No piece gets a more revealing cut or a shaped breastplate on the female hero.

### 3. Four looks, ten bands

| Look | Bands | Item levels | Where | What changes |
| --- | --- | --- | --- | --- |
| Castaway | 1 | 1-10 | Act 1 | Rags and scavenged pieces, repairs, rust |
| Wayfarer | 2-3 | 11-30 | late Act 1, Act 2 | Practical worn kit that covers more |
| Hardened | 4-5 | 31-50 | Act 3, early Act 4 | Full coverage, layered, first knotwork |
| Relic | 6 | 51-60 | Act 4 | The heaviest shapes and full ornament, worn and dark |
| Endgame | 7-10 | 61-100 | not designed | Waits for M's endgame decision; these bases reuse the Relic model with a new finish until then (PLACEHOLDER) |

A new **look** brings a new model. A new **band** inside a look changes trim, wear and one material colour on the same model. This follows the directors' [gear overview](https://claude.ai/artifact/YHMM1K9RRP44DxmGof4YbU) (PROPOSED), which lines the looks up with spec 0005's bands; `docs/art/gear-tiers.md` splits them at slightly different levels and would be updated to match.

Every look stays dark, gritty and broken in (M, 2026-12-19). Higher looks are heavier, never cleaner.

### 4. Rarity is a finish, not a glow

| Rarity | On the model | On the floor label, beam and tooltip only |
| --- | --- | --- |
| Common | The base as modelled | White |
| Magic | One trim accent of at least 3 px (rule 1), so it survives the camera | Blue |
| Rare | That trim plus one ornament of at least 6 px | Yellow |
| Unique | One bespoke part no other item has; it may change the outline | Deep amber-gold and a tall beam |

No rarity colour ever appears on the worn piece. (`docs/art/gear-tiers.md` gives uniques an amber-gold trim; this would replace that, because amber sits too close to the ember.) Orange belongs to the ember, fire and beacons.

### 5. How each material moves

| Material | Behaviour | On the rig |
| --- | --- | --- |
| Quilted cloth (aketon) | Stiff, folds at elbow and waist only | Skinned; skirt on the hem chains, stiff |
| Mail | Heavy: hangs straight, lags, settles fast, no flutter | Skinned on the torso; skirt on the hem chains with high gravity and drag; a coif's cape is skinned, with only its rear edge on the cape chains |
| Plate, helm, boss | Never bends | Rigid to one bone; lames overlap at a joint instead of stretching |
| Leather | Bends in broad creases | Skinned; loose skirts on stiff chains |
| Wool mantle, robe | Falls in deep folds, sways, settles slowly | Skirt and cape chains, soft |
| Straps, laces, belts | Sit tight, follow what they hold | Skinned with their host; only a hanging end over 10 cm gets a chain |

The rig's existing 32 cloth bones (8 skirt chains, 2 cape chains) are all there is. No piece adds bones. Layers that share the hem chains use one setting, set by the outer layer.

### 6. Fit order

Skin, underlayer, main garment, hard pieces, straps, hanging cloth. Each layer clears the one below at rest and in the deform check's extreme poses. Hair switches to its short version under any head piece.
