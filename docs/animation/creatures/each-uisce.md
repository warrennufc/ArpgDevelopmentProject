# Each-uisce: motion sheet

Act 1, folklore, elite chaser. The water-horse, bridled with a ship's anchor chain. Scene: `scenes/world/mobs/each_uisce.tscn`. The body is Art's model, see [The model](#the-model).

## Body plan

A gaunt horse, 1.65 m at the withers, head at 2.1 m. Fore leg: shoulder, elbow, knee, fetlock, hoof. Hind leg: hip, stifle, hock, fetlock, hoof. Knee folds forward, hock back, and they can bend no other way. The upper bone and the cannon turn together, copying the tendons that make a horse's stifle and hock fold as one. The shoulder blade and pelvis take a quarter of each foot's swing. Mane and tail are kelp. The chain hangs from the bit, swings free and ends in a broken anchor fluke.

## Gait

The gait follows speed over leg length, not a switch, with 10% slack so it doesn't flicker.

| Speed | Gait | Footfalls | Stride | Foot stands | Feet down | Trunk rise |
| --- | --- | --- | --- | --- | --- | --- |
| 1.6 m/s | Walk | Left hind, left fore, right hind, right fore | 1.6 m | 63% | 2 to 3 | 15 mm |
| 4.0 m/s | Trot | Diagonal pairs | 2.5 m | 45% | 0 to 2 | 74 mm |
| 6.0 m/s | Canter | On the right lead: left hind, pair, right fore. On the left lead: mirrored | 3.1 m | 36% | 1 to 3 | 89 mm |
| 7.5 m/s | Gallop | Hinds, then fores, then all four off the ground | 4.0 m | 28% | 0 to 2 | 83 mm |

What real horses do, and what we matched:

- Walk order and the three-two-three support ([Horse gait](https://en.wikipedia.org/wiki/Horse_gait)).
- Horses walk at 1.4 to 1.8 m/s; ponies break into a trot near 2 m/s and into a gallop at 4 to 5 m/s; a collected trot keeps each foot down 35 to 42% of the stride and hind and fore are half a stride apart ([Clayton and Hobbs 2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6826507)). Ours changes at 2.6, 4.7 and 6.7 m/s.
- At the trot the centre of mass rises and falls 53 mm, 27% less than the trunk, so the trunk moves about 73 mm ([Buchner, Obermüller and Scheidl 2000, abstract](https://madbarn.com/research/body-centre-of-mass-movement-in-the-sound-horse)).

**The lead.** In a canter and a gallop one fore leg lands last and furthest ahead: the lead. A horse leads with the leg on the inside of a bend, or it is off balance ([Lead (leg)](https://en.wikipedia.org/wiki/Lead_(leg))). So does this one:

- Turning faster than 0.4 rad/s (`lead_turn_rate`) asks for the inside lead. On the straight it keeps the one it has, and it strikes off from the trot on the lead that suits the bend.
- It changes as a horse does, with a flying change: each leg goes over during its own next swing, the trailing hind first. That takes one stride, and every foot stands as long as in any other stride.
- It hunts at 5 m/s, which is a canter, so in the game the lead shows in every chase.

The head stays level while the trunk pitches, nods as each fore foot lands and stretches out with speed. In a gallop the loins fold and stretch.

## Attack: rear and strike

| Time | Pose |
| --- | --- |
| 0 to 0.12 s | Dips and gathers |
| 0.12 to 0.62 s | Rears to 45° on planted hind feet, forelegs folded |
| 0.62 to 0.86 s | Hangs at 50°, pawing, jaw open, head cocked |
| **1.00 s** | **Contact.** Both fore hooves land together, 1.0 m ahead of its middle, and stay there; the neck throws the chain forward |
| to 2.0 s | Gathers; from 1.2 s the hooves step home one after the other, the last by 2.2 s |

Its head goes from 2.1 m to about 3 m, the strongest change of outline this camera can show. Red ring 1.3 m in radius.

## Hits

An elite: it shows **nothing** for a hit below its threshold, light or heavy. When 25% of its maximum life has landed faster than its poise recovers (2% of maximum life a second), it **staggers**: head flung up, chest knocked back 24 cm, fore legs nearly folding, chain whipping. 1.15 s, and it breaks off an attack: cut off in mid-rear, it comes down in 0.36 s with the head already flung. Both numbers are PROPOSED by Design. They are shares of life because life and damage both grow with level: a fixed 60 damage would stagger it on every hit from level 23.

## Death

Folklore breaks into its element. Fore legs fold, it rolls onto its side and hits the ground at 0.88 s. At 1.15 s the hide turns to seawater from the inside, bursts, and leaves a pool, kelp and the iron chain. Still at 3.4 s. Jets of water leap from under the body for 0.6 s, drops and kelp fly out of it, the empty bridle and chain topple into a tangle on the ground (`drop_iron` in `each_uisce_flesh.gdshader`), and the pool keeps a thinning rim of foam and follows the ground (`water_break.gd`, `water_sheet.gdshader`, `water_pool.gdshader`).

## The model

One glb on the bones that `each_uisce.gd` makes, tied by bone name (`creature_model.gd`). Change it in the scripts, never by hand:

```
python3 docs/art/blender/creatures/build_each_uisce.py
python3 docs/art/blender/unpack_textures.py assets/models/creatures/each_uisce/each_uisce.glb
```

| Part | Triangles |
| --- | --- |
| Hide: one sculpt of bones and muscles, thinned out | 8,600 |
| Kelp: mane, forelock, tail, fetlocks | 1,408 |
| Iron: bridle, 9 stud links, broken fluke | 3,288 |
| Teeth and barnacles | 1,236 |
| Eyes | 180 |
| **All** | **14,712** |

Two surfaces: the body (one 2048 colour and normal picture, one 1024 roughness and metal) and the eyes. The red channel of the last picture marks flesh, so the iron stays when the hide turns to water.

**Matched against a real horse** ([withers, stifle, hock, pastern](https://en.wikipedia.org/wiki/Equine_anatomy)): 1.66 m at the withers with a dropped back and a high croup, hip point and hollow flank of a starved animal, flat-fronted knees, a hock with its point, a pastern at the slope of the hoof wall. **Against the sea:** acorn barnacles in knots ([Semibalanus](https://en.wikipedia.org/wiki/Semibalanus_balanoides)), a salt crust that dried along the back and ran down, torn blades of oarweed, a [stud-link anchor chain](https://en.wikipedia.org/wiki/Anchor). What no horse has: the face is bare bone, and the mouth runs back to under the eyes.

Three values carry it at the game camera: near-black hide, pale back and skull, dull green kelp. Eyes are Dusk green. Nothing is orange.

## Known gaps

- The channel charge and the chain hook that drags the hero are not made.
- Mane strands are stiff; only the tail and chain swing.
- The white flash of a hit does not know the kelp's torn ends: for 50 ms the cut-away strips show as whole blades.
- The loose chain lies on one height, the ground under its end, so on a slope the other links can float or sink a little.
- The chain swings across the skull at the blow.
- In the Drowned Strand the skull reads only a little paler than the neck; the pale back and the eyes do most of the work there, and the legs sink into dark water.
