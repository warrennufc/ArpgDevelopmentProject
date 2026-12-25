# Weapon and off-hand catalogue

Owner: Design (this page), Art (models), Animation (holds, clips) · Issue: #18 · Status: **PROPOSED**. The rules in [README.md](README.md) apply to every line and are not repeated. Base names come from [spec 0005](https://github.com/warrennufc/ArpgDevelopmentProject/pull/51), ranges from [spec 0004 §5a](https://github.com/warrennufc/ArpgDevelopmentProject/pull/49), and measured clips from the [weapon handling sheet](https://github.com/warrennufc/ArpgDevelopmentProject/pull/54). Where this page differs from them, see "Conflicts found".

## The eight lines at a glance

Pixels use the README rule (60 px per metre at 1080p) and assume the shape faces the camera, with **no foreshortening**. An upright length shows at 0.816 of the figure, and a tilted one can show less.

| Line | Class, hand | Overall length | Identifying shape | On screen |
| --- | --- | --- | --- | --- |
| Sparth | Warrior, both | 171 cm | Crescent blade 36 x 22 cm on a very long haft | 103 px long, blade 22 x 13 px |
| Hand axe | Warrior, right | 74 cm | Bearded blade 24 x 17 cm | 44 px long, blade 14 x 10 px |
| Targe | Warrior, left forearm | 62 cm across | Full disc with a 14 cm boss | 37 px, boss 8 px |
| Bow | Ranger, left | 148 cm | One long curve, 14.5 cm deep with the string | 89 px long, 9 px deep |
| Skeans | Ranger, one each | 34 cm each | Two blades, 21 cm each, one per side | 20 px each, blade 13 px |
| Staff | Mage, right (left assists) | 189 cm | Open ring head, 18.4 cm across | 113 px long, ring 11 px |
| Wand | Mage, right | 39.5 cm | Caged head, 10 x 5 cm | 24 px long, head 6 x 3 px |
| Lantern focus | Mage, left palm | 18 cm tall, 10 cm across | Small upright box of light | 11 x 6 px |

**Real holds show less.** In today's stand hold the sparth blade is nearly edge-on (conflict 1), and skeans that point at the camera show only 2 to 9 px. Both need Animation's answer before models are built.

## Shared rules

**Sizes are constant.** Every band, rarity and unique in a line keeps the overall length, head box, handle and socket positions given here. Weapons are not scaled to the hero, so a change of base never changes a range or a clip.

**Sockets.** Each model carries `grip_main`, `grip_off` and `tip`, as spec 0004 §5 requires. A one-handed item leaves `grip_off` out. The positions below are read from Animation's current stand holds on the castaway, except the hand axe's, which follows its attack clips.

**Handles for both heroes.** The castaway's knuckle joints span 7.7 cm. The heroine is 1.74 m against his 1.84 m, so hers are about 7.3 cm, an **estimate by height**, because her hands have not been measured. So:

- Handles are 2.2 to 3.5 cm thick, **wraps included**. The limits are Design's, to be proved by the fist test below.
- Every grip zone has at least 11 cm of clear handle, with no collar, stud, ring or langet in it.
- One handle fits both heroes. If her fist does not close, the handle gets thinner for everyone.

**Triangles.** The budget is **2,000 per held mesh**, the upper limit in the [rig standard](../../art/character-rig-standard.md). The [gear overview](https://claude.ai/artifact/YHMM1K9RRP44DxmGof4YbU) proposes 6,000, but at 60 px per metre the extra detail cannot be seen. Working targets are in the line entries.

**Moving parts.** No weapon adds bones. Lace ends are under 10 cm and rigid. Only the bow changes shape in play: its string and limbs.

**Stowing.** Weapons stay in the hands. The only other carry on record is the sparth resting on the right shoulder in town (spec 0004 §5). No back or hip stow is specified, so none is designed here.

**Never, on any line:** hostile green; a part that crosses the grip zone; a change of length between bands; a shape copied from another game.

## Warrior

### Sparth

**Identity:** the gallowglass long axe, a broad thin crescent at the very top of a haft almost as tall as the man.

**Period:** a two-handed axe "up to six feet long" (183 cm) in [Renaissance Armies: The Irish](https://myarmoury.com/feature_armies_irish.html). [Dane axes](https://en.wikipedia.org/wiki/Dane_axe) had a thin blade with horns at toe and heel and a 20 to 30 cm edge. The project's [harness notes](https://github.com/warrennufc/ArpgDevelopmentProject/pull/140) add the long lower beard, socket and langets.

- **Size:** 171 cm overall on a 162 cm haft, 3.4 cm thick. The blade is 36 cm from horn to beard and reaches 22 cm from the haft. Its upper horn is the highest point.
- **Silhouette:** two points and a hollow. The blade narrows to a neck about 14 cm tall at the socket, so sky shows above and below it. Today's half-moon has no neck and reads as a paddle.
- **Sockets, from the butt:** `grip_main` 123 cm, `grip_off` 81 cm, `tip` at the upper horn. In big swings the lower hand slides towards the butt, so the haft stays bare and smooth from 10 to 116 cm.
- **Fixed parts:** a leather wrap from 117 to 129 cm, with the haft thinned to 3.1 cm under it so the wrap stays flush, and two iron langets that never pass below 130 cm, just above the fist. They are shorter on bands 1 to 3.
- **Triangles:** 1,200.
- **Never:** a top spike that makes it a spear, a double head, or a blade part way down the haft.

### Hand axe

**Identity:** the bearded one-hander, a working axe made for war.

**Period:** Gerald of Wales, writing before our period, lists axes among Irish arms, as cited in [History Ireland](https://historyireland.com/?p=6049). The size and the beard on an Irish one-hander are **unsourced**.

- **Size:** 74 cm overall on a 72 cm haft, 3.2 cm thick. The blade box is 24 cm tall and stands 17 cm out from the socket.
- **Silhouette:** a flat top line and a beard that drops well below the socket, leaving a notch.
- **Sockets, from the butt:** `grip_main` 7 cm, where the attack clips seat the hand and where spec 0004 §5a measured their reach. The stand, walk and run holds slide the hand up to 18 cm (conflict 7), so the whole zone from 2 to 24 cm stays clear. `tip` is at the upper corner of the edge.
- **Fixed parts:** a flush leather wrap over that zone, 3.5 cm thick at most.
- **Triangles:** 900.

### Targe

**Identity:** a flat, round, leather-faced board that covers the forearm and leads every step.

**Period:** John Dymmok (c. 1600) gives kern "a target of wood" ([History Ireland](https://historyireland.com/?p=6049)). [Wilde Irishe](https://www.wildeirishe.com/post/sciath-and-starga-16th-century-gaelic-irish-shields) describes round, flat, leather-covered wood with brass nails. The diameter, the boss and its use by gallowglass are **unsourced**.

- **Size:** 62 cm across and about 8 cm deep at the 14 cm boss. The board is 2.5 cm thick.
- **Silhouette:** the unbroken disc. The rim is shown as a band 6.5 cm wide (3 px even at the top and bottom), since today's 2.4 cm rim is about 1 px.
- **Sockets:** the mesh sits on `LeftLowerArm`. `grip_off` is a wooden bar 20 cm from the centre, 12 cm long and 2.8 cm thick. `tip` is at the front of the boss.
- **Straps:** one leather arm strap, 5 cm wide, just below the elbow, plus the bar. They leave 2.5 cm over the bare forearm, enough for the thickest sleeve and cuff together.
- **Triangles:** 1,500. Studs go in the normal map.
- **Never:** a central spike, a kite shape, or a heraldic device in bright paint.

### Warrior look by band

| Band | Sparth | Hand axe | Targe |
| --- | --- | --- | --- |
| 1 | **Rusted Sparth:** flaking rust, chipped edge, split haft bound with cord | **Rusted Hand Axe:** pitted head, loose wedge, rag wrap | **Rotted Targe:** bare warped boards, torn hide, no metal rim, wooden boss |
| 2 | **Ash-Hafted Sparth:** new model with a pale, dirty ash haft and sound blade | **Woodcutter's Axe:** plain thick head with a hammer-like back | **Hide Targe:** full rawhide face, hair left at the edge, stitched rim |
| 3 | **Iron Sparth:** dark oiled haft, darker iron, iron butt shoe | **Iron Hand Axe:** dark oiled haft, darker iron | **Iron-Rimmed Targe:** the stitched rim becomes a dull iron band |
| 4 | **Long Sparth:** new model with a narrower neck, so the beard looks deeper inside the same box, and langets at their full length | **Bearded Axe:** new model with the widest notch, inside the same box | **Studded Targe:** new model with a domed iron boss and a ring of studs |
| 5 | **Gallowglass Sparth:** a worn knotwork band along the blade's back | **Gallowglass Hand Axe:** the same band along the back of the head | **Gallowglass Targe:** knotwork tooled in the leather just inside the rim, bronze boss |
| 6 | **Barrow-Iron Sparth:** new model with a thick black blade, a wider worn band along its back and a plain neck | **Barrow Hand Axe:** black blade with plain cheeks, inlay on the back of the head, bog-dark haft | **Barrow Targe:** plain black iron plates quarter the face around a heavy boss |

## Ranger

### Bow

**Identity:** a plain self bow of one stave, shorter than an English longbow.

**Period:** [History Ireland](https://historyireland.com/?p=6049) calls the Irish bow "a shorter weapon than the awesome English longbow". The [Viking-age archery catalogue](https://vikingage.org/wiki/wiki/Catalogue_of_Archery_Evidence) lists a complete yew bow of 126 cm from Waterford (11th century, dating uncertain) and one of 190 cm from Ballinderry (late 10th century). Both predate our period, and 148 cm sits between them.

- **Size:** 148 cm strung, 14.5 cm deep. The limbs taper from 3.2 cm at the grip to 1.6 cm at the tips.
- **Silhouette:** the single D-shaped curve and straight string. The stave is only 2 px wide, so it needs a value clearly lighter or darker than the Ranger's clothes.
- **Sockets:** `grip_main` at the middle of the stave, in the **left** hand. `grip_off` is the nocking point on the string. `tip` is where the arrow leaves, 5 cm above the grip. The leather wrap is 12 cm long and 3.3 cm thick.
- **Moving parts:** the string follows `grip_off` from draw to release, then snaps straight. Limbs bend by blend shape. The string is always strung and sits on the archer's side.
- **Quiver:** 55 cm long and 9 cm across, about 75 cm with arrows, on the back. Its slot is an open question.
- **Triangles:** 900, with the quiver counted separately.
- **Never:** recurved horn limbs, metal limbs, blades on the bow, or a glowing string.

### Skeans

**Identity:** a matched pair of long, single-edged Irish knives.

**Period:** Camden's kern serve "with darts and skeanes" ([History Ireland](https://historyireland.com/?p=6049)). A 16th or 17th century dagger from the Shannon at Corbally has a single-edged triangular blade and a cylindrical wooden handle with a spiral ridge and iron hoops, as quoted from Limerick Museum on a [myArmoury thread](https://myarmoury.com/talk/viewtopic.php?p=219031). Its length is not given, so our 34 cm is **unsourced**. Fighting with a pair is a game choice.

- **Size:** 34 cm each: a 1 cm pommel hoop, an 11 cm handle, a 1 cm hoop and a 21 cm blade, 3.6 cm wide at the base.
- **Silhouette:** two straight wedges with a gap between them.
- **Sockets:** each has its own `grip_main` 6 cm from the pommel (1 cm further than today, for Animation to confirm) and a `tip` at the point. The handle is 2.6 cm thick. The spiral ridge stays under 2 mm high.
- **Fixed parts:** iron hoops at both ends of the handle, no wider than 3.4 cm. These replace the current 6 cm disc guard, which the Corbally description does not mention.
- **Triangles:** 500 each.
- **Never:** curved fantasy blades, wide crossguards, or two different knives.

### Ranger look by band

| Band | Bow | Skeans |
| --- | --- | --- |
| 1 | **Wrack-Wood Bow:** salt-grey, knotted driftwood stave with cord binding | **Rusted Skean:** pitted blade, cord-wrapped tang |
| 2 | **Ash Bow:** new model with a straight, pale, grubby stave | **Bone Skean:** new model with a yellowed bone handle and sound blade |
| 3 | **Elm Bow:** darker brown stave, leather binding on the lower limb | **Iron Skean:** dark wood handle, iron hoops, darker blade |
| 4 | **Yew Bow:** new model with a thicker stave, dark belly and paler back | **Kern Skean:** new model with a deeper blade and spiral-cut handle |
| 5 | **Kern Bow:** hide grip and dark knotwork bands on the lower limb | **Barbed Skean:** three notches filed in the blade's back, halfway along (close-up only), knotwork hoop |
| 6 | **Holly Bow:** new model with a heavy stave, smoke-darkened holly, horn tips and a carved lower limb | **Bog-Iron Skean:** new model with a thick, plain black blade and worn knotwork cut into the bog-oak handle |

## Mage

The Solasi are invented, so the staff and wand have **no period source**. Their parts are kept to materials the period had: wood, bronze, cord, horn. Starglass is ours.

### Staff

**Identity:** a tall blackthorn walking staff whose open ring holds a shard of starglass.

- **Size:** 189 cm overall on a 170 cm haft, 3.4 cm thick. The ring is 18.4 cm across and the shard is 10 cm tall.
- **Silhouette:** the hole. Dark must show between ring and shard, so at every band the ring bar is at most 2.5 cm thick and the shard at most 5 cm wide. That leaves (18.4 - 5 - 5) / 2 = 4.2 cm, or 2.5 px, on each side.
- **Sockets, from the butt:** `grip_main` 107 cm; `grip_off` 62 cm, a proposed starting point for the two-handed cast that Animation must confirm; `tip` at the shard's centre. Keep 55 to 114 cm clear, so the bronze collar sits at 120 cm.
- **Moving parts:** the shard is fixed in the ring by three bronze prongs. It does not float free or spin.
- **Triangles:** 1,500.
- **Never:** a crook, a skull, a crystal wider than the ring, or a glow when no spell is being cast.

### Wand

**Identity:** the staff's small sister, a short rod with a caged splinter of starglass.

- **Size:** 39.5 cm overall. The rod is 2.2 cm thick, or 2.6 cm at the wrap. The head is 10 cm long and 5 cm wide. Today's 5 cm crystal is only 3 px, too small to identify the line.
- **Silhouette:** a thin rod ending in a clear knob. The rod alone is about 1 px, so the head and the lantern identify the setup together.
- **Sockets:** `grip_main` 12 cm from the butt, `tip` at the point of the splinter. The wrap covers 3 to 18 cm, leaving 5 cm of bare rod for the +Skill glyph below a magic collar. It suits either a closed fist or the pinch in spec 0004.
- **Triangles:** 500.

### Lantern focus

**Identity:** a small horn-paned lantern carried on the palm.

**Period:** a pierced iron candle lantern of 1450 to 1500 in the [Science Museum Group](https://collection.sciencemuseumgroup.org.uk/objects/co42813/late-15th-century-pierced-sheet-iron-candle-lantern-from-munich) is 18.3 x 8.2 x 10 cm. It is from Munich, not Ireland. Flattened horn panes are shown on a much later [Aberdeen lantern](https://emuseum.aberdeencity.gov.uk/objects/11825/lantern-bouat).

- **Size:** 18 cm tall with the carrying ring folded down, and 10 cm across. The base is 8 cm, so it sits in either hero's palm.
- **Silhouette:** an upright, capped box with a lit middle. Panes cover at least 12.5 cm of the height (6 px).
- **Socket:** `grip_off` at the centre of the base, on the raised palm, fingers up the sides. `tip` is the centre of the light.
- **Moving parts:** none in play. A lantern on the palm does not swing, and the ring lies folded.
- **Light:** a tallow flame at bands 1 to 3, a starglass shard behind horn from band 4. The flame is dim behind dirty horn and always weaker than the chest ember. The light brightens when Mana Barrier absorbs a hit.
- **Triangles:** 1,500.
- **Never:** clear glass, or a lantern that outshines the ember or lights the ground by itself.

### Mage look by band

| Band | Staff | Wand | Lantern focus |
| --- | --- | --- | --- |
| 1 | **Driftwood Staff:** bleached wood, ring of bent root, cloudy shard tied with cord | **Driftwood Wand:** bleached twig, splinter bound in cord | **Tallow Lantern:** dented iron, one cracked pane, dripping stub |
| 2 | **Ash Staff:** new model with a straight ash haft and iron ring | **Ash Wand:** new model with a turned rod and iron cage | **Horn Lantern:** new model with four yellowed horn panes |
| 3 | **Rowan Staff:** redder dark wood, bronze ring | **Rowan Wand:** redder dark wood, bronze cage | **Bronze Lantern:** the frame turns to dull bronze |
| 4 | **Ogham Staff:** new model with a thicker ring and a ladder of deep notches from 122 to 148 cm, leaving the top of the haft plain | **Ogham Wand:** new model with a plain four-bar cage and ogham strokes stitched into the wrap | **Ogham Lantern:** new model with notched corner posts and first starglass |
| 5 | **Solasi Staff:** knotwork ring, dark glyph cloth from 122 to 148 cm, above the fixed bronze collar | **Solasi Wand:** plain cage, dark glyph cloth wrap, knotwork cut into the butt | **Solasi Lantern:** knotwork corner posts, plain base |
| 6 | **Saffron Staff:** new model with a heavy double-strand ring; faded oat-coloured cloth over the same stretch, not orange | **Saffron Wand:** double-strand cage, oat cloth wrap | **Saffron Lantern:** double-strand frame; oat cloth tied to the carrying ring |

## Rarity and mod marks

The magic and rare positions below stay plain on every common weapon at every band, and this rule wins over the look tables. Rare items carry the magic trim as well. Where the ornament and the glyph share a spot, the glyph is cut into the ornament. A unique's bespoke part stays inside the line's size box. The glyph is worn and dark at rest, and glows softly in a pale bone-white only while its tree's skill is used.

| Line | Magic trim (3 px: 5 cm across or 6.5 cm along an upright part) | Rare ornament (6 px: 10 cm across or 12.5 cm along) | Unique: where the bespoke part goes | Damage-type edge effect | +Skill glyph |
| --- | --- | --- | --- | --- | --- |
| Sparth | Bronze band on the socket | Knotwork panel on the blade cheek | Blade outline | Along the cutting edge | Blade cheek by the neck |
| Hand axe | Bronze collar under the head | Knotwork panel along the cheek | Beard or back of the head | Along the cutting edge | Centre of the cheek |
| Targe | One bronze segment of rim | Knotwork plate round the boss | Boss | None | Leather above the boss |
| Bow | Bronze band on the upper limb root | Carved panel above the grip | Limb tips | Last 10 cm of both limbs and the arrowhead | Belly of the upper limb |
| Skeans | Blade root plate, 6.5 cm long | Etched panel, 12.5 cm along the blade | Pommel or blade back | Along the cutting edge | Flat of the blade |
| Staff | Collar below the ring | Knotwork sleeve under the ring | Ring | Shard and inside of the ring | Haft just below the ring |
| Wand | Collar below the cage | Knotwork cast over the whole 10 cm cage | Cage | Splinter | Rod, just above the wrap |
| Lantern | Band round the cap | Pierced panel on the front frame, between the corner posts | Cap and frame | None | Base rim, facing out |

**The skeans' marks are often too small to see.** The blade is 3.6 cm wide, about 2 px, so both marks are at most 2 px across even side-on, below README rule 1. When the skeans point at the camera, the whole weapon shows only 2 to 9 px, and the plate and panel shrink to about 1 and 3 px. PROPOSED: accept this, judge them only where the blade shows (check 7), and let the label and tooltip carry rarity in the other facings.

Effect colours follow [art direction](../../art/art-direction.md). In spec 0005's mod data, Fire, Frost and Lightning roll on every weapon line, and Chaos only on the bow and skeans. The targe and lantern take no added-damage mods, so they never show an edge effect. Added Physical damage shows nothing.

## PROPOSED: a one-handed sword line

**This section stands alone.** Spec 0005 has no sword, nothing above depends on this, and it goes no further without M's yes.

**Recommendation:** add it as the Warrior's second one-hander, sharing the hand axe's damage row and used with the targe.

**Look:** the Irish ring-pommel sword, with an open ring through which the tang passes. A [study of surviving examples](https://www.wildeirishe.com/post/irish-ring-pommel-sword-new-insight-into-use) calls it single-handed, dates its group to about the second quarter of the 16th century, and gives a blade of about 84 cm, 3.2 cm wide, with a rounded tip and curved, flat-ended guard arms. The blades were mostly imported and the swords hilted by Irish smiths, and Dürer's 1521 drawing shows it.

**Size (PROPOSED):** 84 cm blade and about 101 cm overall (61 px). Grip zone 11 cm, 2.8 cm thick. Guard 18 cm wide (11 px) and ring 7 cm across (4 px); the hilt sizes are **unsourced**. The ring is below the 10 cm rule, so in play the long straight blade and wide guard identify it and the ring is a close-up feature.

| | Hand axe | Sword |
| --- | --- | --- |
| Damage row, base crit, block with targe | Spec 0005 | Same |
| Implicit | Stagger | Increased crit chance, using an existing key; values to be set below the skean's |
| Length past the hand (stand grip) | 56 cm | About 90 cm |
| Range | Spec 0004 §5a | Its own, measured from its clips; it cannot copy the axe's |
| Read | Short and hooked | Long and straight |

**What it would need:** ten bases and a new slot type in spec 0005, attack data with its own range, rows in spec 0004 and the hold rules, clips (the hand axe's cuts began as captured sword clips, so those are tried first), a model in four looks, and sounds. An issue will list them if M says yes.

**Why it is not assumed:** M's settled weapon list is the sparth, or the hand axe and targe. A sword adds a full line of work, competes with the axe for the same job, and weakens the Warrior's one clear image, the axe.

## How to check it

1. **Size.** Measure every band, rarity and unique mesh. Overall length and head box are within 1 cm of the glance table, and identical across the line within 0.5 cm.
2. **Sockets.** The required sockets exist, and each is within 1 cm of its stated place. The empty handle zone measures at least 11 cm.
3. **Fist.** On both the male and the female hero, in every hold clip, the palm-to-handle gap is 2.0 cm or less (`GRIP_LIMIT`) at each gripping hand. The fingers wrap and the thumb lies over them. For the lantern, check palm contact with its base. The string hand and any wand pinch are exempt.
4. **Reach.** Swap band 1 for band 6 in every melee clip. Reach at the contact marker changes by no more than 1 cm between bands, and no clip that meets spec 0004's rule 3 today stops meeting it. `twohand_rising` is already 9 cm short ([#80](https://github.com/warrennufc/ArpgDevelopmentProject/issues/80)) and is not judged here.
5. **Silhouette.** Shown black silhouettes in the idle hold at 8 facings, five people match each to one of the six labelled weapon setups. At least four of five are right for each setup in at least 6 of 8 facings.
6. **Gaps.** At the same camera, at least 2 px of background shows through the staff ring on each side of the shard, and in the hand axe's notch when each faces the camera.
7. **Rarity.** Common, magic and rare are told apart side by side at the game camera, and a colour pick finds no white, blue, yellow or amber-gold rarity tint on the mesh. The skeans are judged in the idle hold at 8 facings, and pass if the three can be told apart in at least 4. Every common mesh, at every band, is also checked for plain magic and rare positions.
8. **Marks.** Added Fire shows on six lines and never on the targe or lantern. The glyph is dark at rest and lit during its tree's skill.
9. **Budget and bones.** Each held mesh is 2,000 triangles or fewer, and no weapon adds a bone.
10. **Clipping.** No weapon passes more than 1 cm into the body in stand, walk or run, on either hero.

## Conflicts found

**These need a decision.**

| # | Disagreement | Used here | Owner |
| --- | --- | --- | --- |
| 1 | **Sparth facing.** Spec 0004 wants the blade face towards the camera. In QA's render of the stand hold (PR 54, fc10aa5) the game view shows it nearly edge-on, so the 22 x 13 px shape is mostly lost. | Not changed here | Animation |
| 2 | **Sparth head.** The built head has a 9 cm top spike and a half-moon blade with no neck or beard. The harness notes show a necked crescent with a 32 cm edge. | The notes' shape in the built 36 x 22 cm box. Drop the spike and raise the blade 3 cm to keep 171 cm. The 36 cm edge is above the usual 20 to 30 cm. Re-measure reach. | Art, Animation |
| 3 | **Staff hands.** Spec 0004 says both hands. The hold spec leaves the left arm free in stand, walk and run. | One hand to move, two to cast | Design, Animation |
| 4 | **Focus.** Spec 0005 names a lantern. Art's model is a 10.8 cm caged shard. The new shape is 7 cm taller, so its centre sits about 4 cm higher in the hold check. | Lantern | Art, Animation |
| 5 | **Quiver.** The rig standard ties `Back_` quivers to the Chest item, so a Ranger in plate has a bow and no quiver. | Open question: tie it to the bow | Design, Art |
| 6 | **Heroine's reach.** She is 10 cm shorter. All §5a reaches were measured on the male body, and the sparth's margins are 1 to 3 cm on two hits. | Constant weapon size | Animation, to measure |
| 7 | **Hand axe grip.** Stand uses 18 cm from the butt (the sheet says 20), attacks use 7 cm and the script 12 cm. Spec 0004 locks the hand to `grip_main` in every clip. Seated at 18 cm, the attacks would lose up to 11 cm of reach, and they have only 5, 3 and 0 cm to spare. | `grip_main` at 7 cm. The hand slides up to 18 cm in stand, walk and run, as the sparth's lower hand already slides. Spec 0004 needs a line allowing it | Design, Animation |
| 8 | **Staff ring.** In the board's stand hold the ring, built at 18.5 cm, sits in front of the hood and shoulder, so its hole does not show in the outline. | Size unchanged. The real hold should carry the ring clear of the shoulder; check 5 judges it | Animation |

**Build notes for Art and Animation.** Measured mismatches to clear when each model is rebuilt.

| Disagreement | Used here | Owner |
| --- | --- | --- |
| **Sparth length.** Spec 0004's reach sum uses a 1.50 m haft. The model measures 1.71 m overall with a 1.62 m haft, though its script comment says 1.75 m. The harness notes say 1.72 m. | 171 cm, the model the holds use | Design, on 0004 |
| **Sparth hands.** The script seats the right hand at 109 cm with wraps at 105 and 113 cm. The current hold puts it at 123 cm. The hands are 42 cm apart, where the handling sheet says about 38. | The current hold | Art |
| **Two bows.** The Ranger kit's bow is 160 cm (`MainHand_Longbow`). The holds use a 148 cm bow (`OffHand_Bow`). | 148 cm, one name to be agreed | Art, Animation |
| **Two staffs.** The kit's staff is 189 cm with a ring head. The holds use a plain 194 cm pole. The hand is at 115 cm in one and 107 cm in the other. | 189 cm, hand at 107 cm | Art, Animation |
| **Wand grip.** M's fist rule covers every weapon, while spec 0004 exempts the wand's pinch. | A handle that allows both | Animation |
| **Triangles.** The rig standard says up to 2,000 and the overview 6,000. The built targe is already 2,220. | 2,000 | Art |
| **Weapon scale.** Art direction says about 1.3 times real size. M later asked for realistic proportions. | Real size | Art |
| **Belt skean.** The Ranger kit has a skean fixed at the belt, which makes three when the pair is in hand. | Empty sheaths | Art |
| **Name.** "Long Sparth" suggests a longer weapon, but length is constant. | Langets at full length | Story |
