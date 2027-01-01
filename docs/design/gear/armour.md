# Armour, belts and jewellery

Part of the [gear catalogue](README.md) · Owner: Design · Status: **PROPOSED**

What each armour base looks like, how it fits, and how it moves. The [README rules](README.md#rules-every-piece-follows) apply throughout. Names and numbers belong to [spec 0005](https://github.com/warrennufc/ArpgDevelopmentProject/pull/51), and bones and slot prefixes to the [rig standard](../../art/character-rig-standard.md).

**How heights are given.** "Knee" is the `LowerLeg` joint (the patella centre), "ankle" the `Foot` joint and "wrist" the `Hand` joint. The belt line is the top of the hip bones. All are offsets, so they hold on both heroes. Pixels are for 1080p: widths x 60 px/m, upright lengths x 60 x 0.816 = 49 px/m. The worked examples use the design profile in `docs/art/blender/v1_profile.json` (knee 0.515 m, ankle 0.088 m) and the belt at 1.00 m; re-measure them on the final bodies.

## 1. The nine materials

"Hem" is the lowest hem of the chest item, and it is the main thing that separates the three outlines.

| Material (defence) | Outline | Main piece | Hem | Second material shows as | Weight and motion | Period reference |
| --- | --- | --- | --- | --- | --- | --- |
| **Plate** (Armor) | Broad shoulders, skirt to the knee | Mail over a quilted coat, iron on the shoulders | 3 cm above the knee | None | Heavy; lags, settles fast | Gallowglass harness |
| **Leather** (Dodge) | Hood, narrow waist, long legs | Fitted jerkin and short mantle | 21 cm above the knee | None | Light; broad creases | Kern dress |
| **Cloth** (Mana Barrier) | One column from cowl to ankle | Long robe | 8 cm above the ankle | None | Soft; sways, settles slowly | Long Gaelic tunic, bent toward the invented Solasi |
| **Brigandine** (Plate + Leather) | Plate | Riveted coat of small plates | 3 cm above the knee | Leather coat face | Heavy, stiff trunk | Brigandine, 1300s-1500s |
| **Ember-Lit** (Plate + Cloth) | Plate | Mail under a stitched tabard | 3 cm above the knee | Tabard, front and back | Heavy; the tabard hangs and moves with the mail | Mail as Plate; tabard unsourced for Ireland |
| **Splinted** (Leather + Plate) | Leather | Jerkin | 21 cm above the knee | Iron splints on forearm, shin and shoulder | Light, stiff limbs | Splint armour |
| **Waxed** (Leather + Cloth) | Leather | Dark waxed coat | 21 cm above the knee | Cloth wraps on the arms, cloth hood lining | Light; coat skirt stiff | Unsourced for Ireland |
| **Mailed** (Cloth + Plate) | Cloth | Robe | 8 cm above the ankle | Mail sleeves to the elbow, mail collar | Soft skirt, heavy arms | Mail as Plate |
| **Hide-Lined** (Cloth + Leather) | Cloth | Robe | 8 cm above the ankle | Hide mantle over the shoulders | Soft skirt, stiff yoke | Seal, otter and badger skin capes |

**Why it reads.** The leg showing below the hem is 27 px for Plate, 35 px for Leather and 8 px for Cloth. The closest pair is 8 px apart, above the 6 px needed to identify a base.

**Which skirts lie on the legs** (PROPOSED). The chest piece itself says so; nothing guesses it from the slot. Plate, Brigandine and Ember-Lit: yes, their mail hangs heavy to the knee. Leather, Splinted and Waxed: no, their skirt is short and has vents. Cloth, Mailed and Hide-Lined: no, a robe falls free from the belt.

## 2. Plate

**Reference.** Gallowglass wore "a mail shirt or a short cape of mail over a padded quilted coat" and usually an iron bascinet ([myArmoury](https://myarmoury.com/feature_armies_irish.html)). Some effigies show gauntlets, but leg defences are "difficult to detect" ([History Ireland](https://www.originalsite.historyireland.com/?p=6261)). Shapes come from the gallowglass harness section in PR 140.

| Slot | Layers, skin outward | Coverage |
| --- | --- | --- |
| Head | Arming cap; mail coif with a shoulder cape; iron skull with an open face (band 2 up) | Crown, ears, nape, throat. Rim at the brows. The cape ends 15 cm from the midline |
| Chest | Shirt; quilted aketon; mail; shoulder lames and small breast plate; straps | Neck base to knee. Aketon sleeve to 4 cm above the wrist, mail sleeve to 3 cm above the elbow. Mail hem 18 cm above the knee, aketon hem 3 cm above. Padded hose to 3 cm above the ankle |
| Gloves | Leather glove; mail or plate on the back of the hand; flared cuff | Fingertips to 14 cm above the wrist |
| Boots | Turned leather shoe; padded lining; shin plate | Toes to 4 cm below the knee. The toe stays leather |

**Silhouette.** The shoulder lames add 5 cm a side (3 px each, 6 px in all). Below the belt come 30 cm of mail (15 px) and a 15 cm band of paler aketon (7 px). That two-step skirt is Plate's signature.

**Fit and motion.**

- The helm is rigid to `Head`. The coif's cape is skinned to `Neck`, `UpperChest` and the shoulders, and only its rear edge takes up to 20% `Cape` weight.
- The upper lame is rigid to `Shoulder`, the lower two to `UpperArm`. At a 160° raise they stack under the coif's cape, and the mail beneath stretches instead of the iron.
- The breast plate (bands 4-6) is rigid to `UpperChest`. It is one plain curved plate, stopping 12 cm above the belt so a bend never drives it into the hip.
- Mail and aketon skirts share the eight `Skirt` chains, so they move together on one setting: high gravity, high drag. Both are **whole, with no split and no painted line** where one would be. With slits each half followed its own leg, and at game size he seemed to wear shorts (seen on the first hauberk, #395). Instead the front is laid on the leading thigh and the back on the trailing one, so a deep lunge lifts the skirt and doesn't open it.
- **The aketon must be over twice as light as the mail** (0.12 against 0.05, linear, on the Riveted Hauberk), or the pale band that tells Plate apart is gone at game size.
- The shin plate is rigid to `LowerLeg`. Its top is cut 4 cm below the knee so the calf can close at 120°.
- Straps are skinned with the plate's host. The coif's lace is texture only.

| Band | Head | Chest | Gloves | Boots | Look |
| --- | --- | --- | --- | --- | --- |
| 1 | Rusted Coif | Rusted Hauberk | Rusted Gauntlets | Rusted Greaves | Castaway: torn aketon with surviving scraps of rusted mail on the chest and one shoulder; a ragged coif with no helm; one mitt with an iron back; one shin plate tied on with rope |
| 2 | Riveted Coif | Riveted Hauberk | Riveted Gauntlets | Riveted Greaves | Wayfarer: whole mail shirt, low iron skull, one lame a side. Trim: rivet-studded iron strips |
| 3 | Ring Coif | Ring Hauberk | Ring Gauntlets | Ring Greaves | Same model, darker mail. Trim: a second row of heavy rings at the neck and sleeve ends replaces the strips |
| 4 | Scale Coif | Scale Hauberk | Scale Gauntlets | Scale Greaves | Hardened: tall pointed skull, three lames, breast plate. Trim: iron scales on the shoulders and breast only |
| 5 | Gallowglass Coif | Gallowglass Hauberk | Gallowglass Gauntlets | Gallowglass Greaves | Same model, mail in place of the scales, first knotwork cut into the lames, except the left shoulder's |
| 6 | Barrow-Iron Coif | Barrow-Iron Hauberk | Barrow-Iron Gauntlets | Barrow-Iron Greaves | Relic: near-black pitted iron, a 6 cm ridge on the skull, broader lames, worn knotwork on every plate outside the section 8 zones |

**Names against looks.** "Coif" names the mail hood, so mail must show below the iron on every one. "Hauberk" is the mail shirt, so from band 2 mail is always the largest visible surface. The Rusted Hauberk is the exception: a ruined one, with the mail mostly gone. "Greaves" are shin plates, so the shin plate is the main piece and the shoe is secondary. "Ring" and "Riveted" both describe ordinary mail, so only trim separates them.

## 3. Leather

**Reference.** Kern wore a loose tunic, sometimes a short coat, and a shaggy cloak; Froissart's account of their armour is read as "perhaps leather or fabric" ([History Ireland](https://historyireland.com/?p=6049)). The *cochull* was a short cape, often hooded, and seal, otter and badger skins were used for capes and jackets ([Joyce](https://libraryireland.booksulster.com/SocialHistoryAncientIreland/III-XVIII-2.php)). The fitted leather jerkin itself is unsourced as Irish kit.

| Slot | Layers, skin outward | Coverage |
| --- | --- | --- |
| Head | Linen cap; hide hood with a soft peak and short cape | Crown, ears, nape. Face open from the brow. The cape ends 15 cm from the midline |
| Chest | Linen shirt; jerkin laced at the front; fringed wool mantle (band 2 up); straps | Jerkin hem 26 cm above the knee, shirt hem 21 cm above. Sleeve gathered 4 cm above the wrist. Mantle to 5 cm above the elbow, and at the back to 10 cm below the belt. Close trews to 3 cm above the ankle |
| Gloves | Linen wrap; laced hide bracer | Knuckles to 14 cm above the wrist. **Fingers and palm stay bare** |
| Boots | Hose; soft turned boot, laced at the side | Toes to 14 cm below the knee |

**Silhouette.** The hood's peak rises 6 cm above the crown (3 px) and leans back. The mantle's back is about 55 cm long (27 px). The waist is cinched, with no layer over 2 cm thick, so it stays the narrowest of the three.

**Fit and motion.**

- The jerkin is skinned and folds in broad creases at waist and armpit. It is sleeveless and cut 3 cm inside the shoulder joint, so a 160° raise moves only the shirt.
- The mantle's back hangs on the two `Cape` chains. Its front and sides have no chains, so they are skinned to the shoulders and upper arms and must not hang loose. Fringe follows its host.
- The jerkin skirt uses the `Skirt` chains on a stiff setting, with side vents to 12 cm above the hem.
- The boot is skinned through the ankle, with three modelled creases.
- Laces are flat and sit tight. No loose end is over 10 cm.

| Band | Head | Chest | Gloves | Boots | Look |
| --- | --- | --- | --- | --- | --- |
| 1 | Salt-Stiff Hood | Salt-Stiff Jerkin | Salt-Stiff Bracers | Salt-Stiff Boots | Castaway: cracked, salt-bloomed hide held with rope; no mantle; one bracer; split boots |
| 2 | Sealskin Hood | Sealskin Jerkin | Sealskin Bracers | Sealskin Boots | Wayfarer: short-haired grey-black sealskin, plain mantle |
| 3 | Tanned Hood | Tanned Jerkin | Tanned Bracers | Tanned Boots | Same model in dark brown smooth hide, buckles for laces |
| 4 | Boiled Hood | Boiled Jerkin | Boiled Bracers | Boiled Boots | Hardened: moulded stiff panels on chest, forearm, shin and crown, soft hide between |
| 5 | Kern Hood | Kern Jerkin | Kern Bracers | Kern Boots | Same model, heavier shaggy mantle edge, first knotwork tooling, outside the section 8 zones |
| 6 | Bog-Cured Hood | Bog-Cured Jerkin | Bog-Cured Bracers | Bog-Cured Boots | Relic: peat-black hide, fur collar, antler toggles, worn knotwork on every panel outside the section 8 zones |

**Names against looks.** Hardened leather was real armour elsewhere ([Boiled leather](https://en.wikipedia.org/wiki/Cuir_bouilli)), and one effigy shows elbow pieces "possibly of cuir-bouilli" ([History Ireland](https://www.originalsite.historyireland.com/?p=6261)). A "Boiled Hood" cannot be a fully hard hood: only the crown panel is hard. "Kern Boots" is a game need, not a period claim.

## 4. Cloth

**Reference.** Irish dress included a linen tunic with very wide sleeves, often dyed with saffron ([myArmoury](https://myarmoury.com/feature_armies_irish.html)). Joyce describes a long, narrow garment reaching "to the insteps", but from the Book of Kells, centuries before our period ([Joyce](https://libraryireland.booksulster.com/SocialHistoryAncientIreland/III-XVIII-2.php)). The robe belongs to the Solasi, who are invented.

| Slot | Layers, skin outward | Coverage |
| --- | --- | --- |
| Head | Linen cap; deep cowl with a short cape and tail | Crown, ears, nape, throat. Edge 2 cm in front of the brow; the face stays visible. The cape ends 15 cm from the midline |
| Chest | Shirt; dark hose; robe; over-panel (band 4 up) | Neck base to 8 cm above the ankle. Open sleeve ends 12 cm above the wrist. Hose to 3 cm above the ankle |
| Gloves | Cloth strips wound over the palm heel and forearm | Knuckles to 14 cm above the wrist. **Fingers bare** |
| Boots | Hose; low leather brogue with cloth ankle wraps | Toes to 6 cm above the ankle |

**Silhouette.** The robe falls 83 cm from belt to hem (41 px) with no break. The shoulders add only 1.5 cm a side. The hem is no wider than the Plate shoulders, so the shape stays a column.

**Fit and motion.**

- The robe skirt uses all eight `Skirt` chains on the soft setting. Its front keeps 65% leg weight, as today's robe does. It has deep front and back pleats, not open slits, so a deep lunge opens the pleat and shows hose, never skin.
- At 120° of knee bend the skirt rides on the leg colliders. The hem may touch the ground but not pass through it.
- No arm bones exist for cloth, so an open sleeve hangs at most 8 cm below the forearm. It is skinned to the arm and does not slide at a 160° raise.
- The cowl's tail (25 cm) uses the `Cape` chains. The cowl is skinned to `Head` and `Neck`.

| Band | Head | Chest | Gloves | Boots | Look |
| --- | --- | --- | --- | --- | --- |
| 1 | Sackcloth Cowl | Sackcloth Robe | Sackcloth Wraps | Sackcloth Brogues | Castaway: coarse sacking, rope tie, hem torn unevenly by up to 6 cm |
| 2 | Wool Cowl | Wool Robe | Wool Wraps | Wool Brogues | Wayfarer: thick dark wool, one deep hem fold |
| 3 | Linen Cowl | Linen Robe | Linen Wraps | Linen Brogues | Same model, flatter linen surface, grey-brown |
| 4 | Ogham-Stitched Cowl | Ogham-Stitched Robe | Ogham-Stitched Wraps | Ogham-Stitched Brogues | Hardened: front over-panel 20 cm wide (12 px), its edges stitched with ogham strokes |
| 5 | Solasi Cowl | Solasi Robe | Solasi Wraps | Solasi Brogues | Same model, blue-black, knotwork panel edge, dull metal clasps |
| 6 | Saffron Cowl | Saffron Robe | Saffron Wraps | Saffron Brogues | Relic: layered shoulders, tall collar, full knotwork panel, in **dark oatmeal** |

**Names against looks.** Saffron reads as orange, and the [Act 1 reference](../../art/inspiration/reference/act1-drowned-strand.md) already fades it to bone and oatmeal. Here it is a stained, dark oatmeal. Cloth brogues are leather shoes; the named cloth is their ankle wrap.

## 5. The hybrids

The main material keeps its section 2-4 outline, hems, coverage and motion for at least 70% of the visible area. The second appears only where listed. **Exception:** a Brigandine's coat face counts as Plate, because its rivet rows and plate edges are the armour. Iron splints sit close enough together to read as one light block at least 10 cm wide.

| Line | Head | Chest | Gloves | Boots |
| --- | --- | --- | --- | --- |
| **Brigandine** | Kettle Hat: iron, 7 cm brim (4 px a side), leather chin strap, padded coif below | Brigandine: dark hide coat with small plates riveted inside, rivets in rows, over the aketon; one plain iron lame a side keeps Plate's 5 cm shoulder | Mitts: hide mitts split at the trigger finger, riveted backs | Buskins: hide boot to 8 cm below the knee with a riveted shin panel |
| **Splinted** | Splinted Hood: hide hood, three iron strips over the crown | Splinted Jerkin: two iron strips on each shoulder, a 10 cm hip panel a side | Splinted Bracers: four iron strips along the forearm | Splinted Boots: four strips down the shin |
| **Waxed** | Hooded Mantle: a hood with the shoulder mantle attached, cloth-lined | Waxed Coat: sleeved, dull black; no separate chest mantle | Waxed Gloves: thin full gloves, cloth-wrapped cuffs | Waxed Shoes: ankle shoes with cloth wraps to 14 cm below the knee |
| **Mailed** | Mailed Cowl: mail lining shows as a 6.5 cm throat edge | Mailed Robe: mail sleeves to the elbow, mail collar | Mailed Wraps: mail on the back of the hand | Mailed Brogues: mail flap over the ankle |
| **Hide-Lined** | Hide-Lined Cowl: hide edge 5 cm wide round the face | Hide-Lined Robe: hide mantle to 8 cm above the elbow | Hide-Lined Wraps: hide panel on the outer forearm | Hide-Lined Brogues: hide turn-down at the top |

**Ember-Lit** is section 6.

**References.** Brigandines had small steel plates riveted into cloth, canvas or leather, with the rivets showing ([Brigandine](https://en.wikipedia.org/wiki/Brigandine)). One Irish chief is captioned as "probably in a type of brigantine" ([myArmoury](https://myarmoury.com/feature_armies_irish.html)). Splints are narrow metal strips on a cloth or leather base, most common on forearms and shins ([Splint armour](https://en.wikipedia.org/wiki/Splint_armour)), so that is where ours sit. Kettle hats in Ireland are unsourced.

**Motion.** Iron strips are rigid to one bone each and stop 3 cm short of a joint. Brigandine plates are inside the coat, so the coat is skinned but its waist bends at half the depth of plain hide.

**One band rule for all six lines**

| Band | Word | Look | What the word changes, on the second material and its seams |
| --- | --- | --- | --- |
| 2 | Patched | Wayfarer | Two or three visible repairs in a mismatched dark tone |
| 3 | Sturdy | Wayfarer | Repairs gone; doubled seams, thicker straps |
| 4 | Quilted | Hardened | Padded channels at collar, cuffs and lining edge |
| 5 | Felted | Hardened | Channels replaced by dense matted wool, first knotwork |
| 6 | Bound | Relic | Every seam bound in dark cord or hide, full worn knotwork |

At every band the section 8 zones stay plain. On an iron hat the word applies to its lining and cover: a Felted Kettle Hat has a felt cover on the brim's underside and band.

## 6. The Ember-Lit line

M named this line on 2026-12-21 because it suits the splinter the hero carries. It gives mostly Armor with some Mana Barrier, and its design shows that pairing: **iron outside, with stitching that carries the hero's own ember when the barrier takes a blow.**

**The idea.** The armour has no light of its own. A knot-stitched band runs from the opening round the chest ember. It is dark until the Mana Barrier absorbs a hit. Then the ember's light runs out along the stitches and dies.

### The four pieces

| Piece | Look | Can it light? |
| --- | --- | --- |
| Ember-Lit Mail | The Plate chest with a charcoal wool tabard, 28 cm wide (17 px), front and back, tucked under the belt. Hem 8 cm above the knee. At least 8 cm of mail shows either side | **Yes, the front only** |
| Ember-Lit Helm | The Plate skull and mail cape, with a charcoal cloth band round the brow in the same stitch | Never |
| Ember-Lit Gloves | Hide gloves, iron on the back of the hand, stitched cloth cuff | Never |
| Ember-Lit Boots | Plate shin piece over a stitched cloth gaiter | Never |

The other three pieces stay dark because nothing joins them to the ember, and because lit hands or feet would read as a fire skill. They belong to the line through charcoal cloth and the shared stitch.

### The stitched band

It is one connected "Y": a 5 cm wide band (3 px) from the ember to the belt, about 34 cm (17 px), and two arms that rise from the ember toward the shoulders, each 18 cm long, 10 cm out and 15 cm up. A head piece's cape covers the upper part of the arms, so the stem has to read on its own. Thread fills about 30% of it. Unlit, the thread is soot-grey on charcoal, so it reads as a slightly paler band.

### Exact limits

| Rule | Limit |
| --- | --- |
| Trigger | The Mana Barrier absorbs a hit. Nothing else: not skills, drops, rarity, low life or recharge |
| Lit area | Thread only, at most 120 cm². Worked: (34 + 18 + 18) x 5 x 0.3 = 105 cm² |
| Brightness | Peak thread brightness 0.5 to 0.75 in Godot (bloom starts at about 0.8), and never above 15% of the chest ember. Art records the ember's own value first; if 15% of it is under 0.5, the ember rule is reviewed, not the minimum |
| Colour | The ember's own `#FF8A2A`, never paler or yellower |
| Timing | Runs outward in 0.25 s and fades by 0.85 s |
| Repeat | One pulse a second at most. Hits in between are ignored: no stacking, no brightening |
| Dark | At rest, for hits taken while the barrier is already empty (the hit that empties it still plays its full pulse), when the ember is hidden, on the floor, in icons, and on anyone but the hero |
| Never | Cast light, particles, flicker, heat haze, or light below the belt or on the back |

**Bands 2-6.** The band rule in section 5 changes the tabard. The stitch grows from plain running lines (Patched) through doubled lines (Sturdy), padded channels (Quilted) and a first knot at the ember (Felted), to one continuous knot (Bound). **Lit area and brightness never change**, so a brighter chest never means better loot.

**On any class.** Every hero carries the ember, and the base itself grants Mana Barrier, so it works the same for all three. On a Mage the lantern focus also brightens when the barrier absorbs a hit (spec 0004); both may happen together. If a mantle or raised weapon covers the band, nothing compensates. With another chest item on, the other three pieces simply stay dark.

**Staying distinct**

| Could be mistaken for | Difference |
| --- | --- |
| Fire damage or Ignite | Fire has flame, particles and cast light, and sits on the target or weapon. This is thin, steady and only on the chest |
| A unique | A unique has a bespoke part. This looks the same at every rarity |
| A telegraph | Telegraphs are red and on the ground. This is never red and never on the ground |

It needs one new signal from Gameplay (barrier absorbed a hit) and one emissive mask with a "distance from ember" value. No new light, bone or mesh.

## 7. Belts, torcs and rings

Belts are visible (`Belt_`). They sit on the belt line outside the chest garment, cinched to it, skinned to `Hips` and `Spine`. One hanging end may use `SkirtFrontLeft`, clear of the right hand. The Dungiven outfit, probably late 16th century, included a leather belt ([Reconstructing History](https://reconstructinghistory.com/blogs/irish/the-dungiven-costume-a-16thc-anglo-irish-mans-outfit)); the other three are unsourced.

| Belt | Look |
| --- | --- |
| Rope Belt | Three turns of tarred rope, 6.5 cm high in all, one knot, a 15 cm frayed end |
| Hide Belt | One 6.5 cm strap of thick dark hide, iron buckle, a flat pouch on the left |
| Chain Belt | Two rows of dull iron links over a cloth backing, a 20 cm hanging end. It grants Mana Barrier but **does not glow** |
| Studded Belt | 7 cm hide with one row of 2 cm iron domes and a plain plate buckle |

Torcs and rings have **no body mesh**, so they need only a floor model and an icon. Real jewellery would vanish: a 2.2 cm ring is about 1 px. The floor models are therefore oversized tokens. Nothing on them emits light.

| Item | Floor model | Design |
| --- | --- | --- |
| Torcs | 20 cm wide (12 px) | An open ring with two terminals of at least 5 cm |
| Rings | 20 cm wide (12 px) with a 10 cm gem (6 px) | One worn iron band and claw for all five; only the gem changes |

- **Cord Torc:** plaited cord with bone ends. **Iron Torc:** twisted dark bar with ball ends. **Antler Torc:** two tines bound at the back. **Ogham Torc:** flat ring with notched ogham strokes. **Gold Torc:** a thick tube with buffer ends, tarnished grey-gold, kept well away from orange. It borrows only the general form of the 1st century BC [Broighter collar](https://museum.ie/en-IE/Collections-Research/Collection/The-Treasury/Artefact/The-Broighter-Collar/26dc0a99-6da3-40a3-8ae1-78b0c6513dc5). Torcs were ancient by 1300, so they are found heirlooms.
- **Ruby:** deep wine red, darker than telegraph red. **Sapphire:** dark blue. **Topaz:** clear lemon yellow, to match Lightning, well away from amber. **Amethyst:** dark purple. **Diamond:** cloudy white. Each has a different cut (oval, square, long, six-sided, pointed), so colour is not the only cue.

## 8. Rarity finish by slot

These zones stay plain on a common item at every band, so trim is always a change. This rule wins over every look table above: knotwork, tooling, stitching and quilting stop at the edge of a zone. A splint or riveted plate that is part of the base may cross one, but stays undecorated there. Upright sizes from README rule 1 apply: a band is 6.5 cm high (3 px) and an ornament 10 cm wide x 12.5 cm high (6 x 6 px). Accents are blackened bronze or pewter on metal and a paler dark thread on cloth and hide. Nothing emits.

| Slot | Magic: one trim band, 6.5 cm high | Rare: that band plus one ornament, 10 x 12.5 cm |
| --- | --- | --- |
| Head | Lower edge of the cape (coif, hood or cowl) | Plate or stitched panel on the front of the crown, above the brow |
| Chest | The lowest hem, all the way round | Plate or brooch on the **left** shoulder; a sparth's head covers the right |
| Gloves | The wrist end of the cuff, 0 to 6.5 cm above the wrist | The band grows into one plate on the outer forearm, 10 x 12.5 cm in all |
| Boots | Top edge | Front of the shin; on brogues, one panel from sole to top edge on the outer ankle, 10 x 12.5 cm, with the trim as its upper part |
| Belt | The strap's full height, 40 cm across the front | Hanging plaque on the left hip |
| Torc, ring | Icon only | Icon only |

**Unique:** one bespoke part, inside the slot budget and the section 9 envelopes.

## 9. Any piece with any piece

| Joint | Rule |
| --- | --- |
| Neck | The head piece's cape always lies **over** the chest item. Chest collars rise at most 4 cm above the collarbone. Capes end 15 cm from the midline; shoulder iron starts at 13 cm and tucks 2 cm under. In front, capes stop 4 cm above the ember opening |
| Neck, Waxed only | The Hooded Mantle reaches the shoulder points and lies over any chest mantle and any shoulder iron; it is fitted over the three-lame Plate shoulder, the largest case. Its back is at most 25 cm long, so the two hems never meet on the shared `Cape` chains |
| Wrist, fitted sleeve | Plate, Leather and their hybrids: sleeve goes **under** the glove cuff |
| Wrist, open sleeve | Cloth and its hybrids: sleeve hangs **over** the cuff, ending 12 cm above the wrist so the cuff still shows |
| Glove envelope | Cuff at most 14 cm long and 1.5 cm proud, so it fits every sleeve. Sleeve and cuff together stay under 2.5 cm on the left forearm, the room the targe's straps leave. Palm at most 3 mm thick, so the hold does not move |
| Waist | Belt over the chest garment, under any mantle. No hard part within 4 cm of the belt line. With no belt, the chest item closes with its own cord |
| Ankle | Hose always goes **inside** the boot, at most 8 mm thick below mid-shin. Robe hems hang outside and clear any boot by 1.5 cm |
| Quiver | PROPOSED: it belongs to the bow, not the chest item. Rigid to `UpperChest`, outside every mantle and cape, which are pressed flat under it |
| Ember | One fixed point on each body, 1.335 m up on the castaway (PROPOSED: today's 1.39 m sits under hoods and capes), measured once on the heroine, and never moved by a chest item. Every chest item leaves an 8 cm opening there. Nothing from another slot may cover it at rest |

**Male and female.** One design, re-fitted. Bust, hip and shoulder differences change only the shell's shape: the gaps between layers, the hems, the coverage and the 5 cm shoulder addition stay the same. Mail and cloth fall straight from the fullest point and do not cling below it. The breast plate stays one plain curve. Each body is tested separately.

**Hair.** Every head piece covers the crown, so any head piece switches to the short hair. Hair may show only at the front hairline. A tail or long hair is hidden, not pushed through. The proposed "hide helm" setting would restore the full hair.

## 10. Triangle budgets

The rig standard and the gear overview disagree (section 13). This page proposes:

| Slot | Budget | Split |
| --- | --- | --- |
| Head | 3,500 | Without hair |
| Chest | 12,000 | `Chest_` 6,500, `Legs_` 2,200, `Shoulders_` 1,800, `Back_` 1,500 |
| Gloves | 2,000 | The pair |
| Boots | 3,000 | The pair |
| Belt | 1,000 | |
| **Full set** | **21,500** | |
| Floor torc or ring | 300 | |

**Check against the 110k hero ceiling.** The worst case is a bare head with full hair: body 24k + hair cards 48k (Art's count, 21 December) + hair volumes 12k (the overview's full head budget) + gear without a head piece 18k + weapons 4k (two meshes) = **106k**. Body masking lowers this. Any head piece removes most of the hair, so a full set is cheaper.

## 11. What must never happen

1. Iron bends or stretches.
2. A higher band looks cleaner or shinier than a lower one.
3. A glove, sleeve or cape moves a hand off its hold, or covers the bowstring's path.
4. A piece adds a bone, slows the hero, or changes an animation.
5. The female version shows more skin or has a shaped breast plate.

## 12. Acceptance criteria

| # | Test | Pass |
| --- | --- | --- |
| 1 | Black silhouette at the game camera, 1080p, 8 facings, all three pure sets on each hero with no weapon | Five people who know the three shapes each name at least 22 of 24 |
| 2 | Leg below the hem, both heroes | Heights measured on the castaway model give 27, 35 and 8 px at 49 px/m, within 2 px; at the game camera the three hems stay in that order on both heroes |
| 3 | Hem heights in the rest pose, both heroes | Within 1 cm of this page (torn band 1 hems within 6 cm) |
| 4 | `deform_check.py` (PR 63, not yet in this branch) over every clip, plus shoulder 160°, knee 120° and deep lunge | No skin or lower layer visible at the game camera |
| 5 | Pair test: 9 heads, 9 gloves and 9 boots against 9 chests (243 pairs) in Wayfarer, Hardened and Relic, both heroes; Castaway's 27 pairs too; plus the bulkiest and slimmest piece of each slot across all four looks, and all four belts on all nine chests | No hole, no wrong layer order, hems and cuffs as section 9 |
| 6 | Ember-Lit pulse, frame by frame | Peak brightness and lit area inside section 6; four of five viewers notice the pulse at the game camera; dark at rest; gone by 0.85 s; at most one a second under 10 hits a second; no bloom; no light on the ground |
| 7 | Ember orange (hue 15-40°, saturation over 0.6, value over 0.55) under neutral white light, ember off. Art first tunes these on one approved rust and one approved hide sample | No patch over 2 x 2 px on any piece |
| 8 | Common, magic and rare copies side by side at the game camera, each slot judged with a chest item that does not cover it (a robe may hide tall boots) | Trim at least 3 px, ornament at least 6 px, on every armour slot |
| 9 | Second material's share of visible pixels on each hybrid, 8 facings averaged (Brigandine's coat face counts as Plate) | 10% to 30%, and four of five people tell the hybrid from its pure parent side by side at the game camera |
| 10 | Hold checks with the thickest gloves on, all six weapon setups | Same result as bare hands |
| 11 | Triangle count | Within section 10; hero at most 110k |

## 13. Conflicts found

| Conflict | Used here |
| --- | --- |
| The ember mesh is `Chest_Ember`, and swapping the chest swaps every `Chest_` mesh, so the ember would vanish | The ember belongs to the hero; rename it, for example `Body_Ember` |
| Story says the hero carries the splinter **inside**; the build script makes a **brooch** on the garment | An opening in each chest item suits both. M or Story to settle |
| Budgets: rig standard has Chest 7,000 + Shoulders 2,400 + Legs 2,200 + Back 2,600; the overview has 10,500 for all four yet lists Legs at 6,000 | Section 10 |
| The overview has the mail skirt to the knee; the harness reference has mail to mid-thigh and aketon to the knee | The reference |
| Bands inside a look share a model, but "Scale" (4) and "Gallowglass" (5) name different armour | Scales are swappable trim |

## 14. Open questions

For Story:

1. **Scale (band 4 Plate).** No source found shows scale armour in Ireland, and scale other than brigandine was uncommon in medieval Europe ([Scale armour](https://en.wikipedia.org/wiki/Scalemail)). Keep it as trim, or rename it? Recommendation: rename; the look then needs only a trim change.
2. **Greaves.** Gallowglass effigies show no clear leg armour. Recommendation: keep the name as a game need.
3. **Kettle Hat.** Unsourced for Ireland. Is there a better period word?
4. **Ring and Riveted.** Both mean ordinary mail. Is a clearer pair of words wanted?
5. **Ember-Lit helm, gloves and boots** never light. Is the name still right for them?

The questions for M are in the [README](README.md#what-m-decides).
