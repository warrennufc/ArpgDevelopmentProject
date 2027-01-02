# Drowned Oarsman: motion sheet

The ordinary enemy (`MeleeChaser`, [spec 0007](../../design/specs/0007-test-mobs.md)). A drowned man bent over a long broken oar. Scene: `scenes/world/mobs/melee_chaser.tscn`, body `scripts/world/mobs/sluagh_body.gd`. **The body, its skin and the oar are PLACEHOLDERS for Art (#12).**

## Who does what

| Part | Job |
| --- | --- |
| `MeleeChaser`, `ChaserBrain`, `MobWeight` | Every rule: where it goes, when it strikes, what hurts. They know nothing of bones |
| `ChaserFigure` | Passes wind-up, blow, hits and death on, and lays the body down where `BodyFall` says |
| `SluaghBody` | The picture: which clip, how far along, feet, the bend of a hit, going limp |
| `SluaghKit`, `MobRig` | What all of them share: clips, oar, grip and the measured bones, loaded once |

## When it moves

The chaser tells the body about every tick. The body poses once **for every drawn frame**, at the place between two ticks where Godot draws it. Posed on the tick instead, a 144 Hz screen would show a smoothly gliding body on legs that move 120 times a second, and the feet would shimmer. It also halves the work on a 60 Hz screen.

## Walking

- Walk 1.1 m/s, chase 3.5 m/s and side steps of 3.5 m/s share one phase. The shares follow the speed and the way it goes against the way it faces.
- The phase runs on with **the metres the body really covered**, so a foot stays where it lands also when a neighbour holds the body up.
- Each new one starts 0.618 of a cycle after the last, so a pack never marches. No random numbers: a fight plays the same with or without the picture.
- Between two loops, as in a turn from chasing to circling (a third of all walking in a pack of seven), blended feet would slide 6 cm in a typical step and 25 cm in a bad one. So a foot that lands is held there by its leg until the clip lifts it: 0 cm in a typical step, and under 1 cm in 95 of 100. With more than 24 in the picture the clip alone moves the feet.
- There is no loop for walking backward. It never does so for more than a moment, and side-steps then.

## Standing and turning

A standing foot keeps its place in the world. Once it is 14 cm or 28° from where it belongs, it steps there in 0.2 s, 8 cm high, one foot at a time. The same rule catches the glide into a wind-up and the step back after a push.

## Attack: up over the shoulder, and down

The clip's time **is** the brain's `windup_share()`, so the blow comes down on the tick that hurts, whatever `windup_time` is.

| Time | Pose |
| --- | --- |
| 0 to 0.20 s | The oar goes up past its right shoulder until it stands nearly upright, the tip more than 0.6 m above the head. The left foot steps out |
| 0.20 to 0.48 s | Held there, both feet planted |
| **0.60 s** | **Contact.** The tip is 2.0 to 2.4 m from its middle, in the red circle |
| to 1.60 s | Bent over its oar, then up again. Walking off, or a broken wind-up, melts out of it |

A hit in the recovery doesn't break the clip off: the oar comes down anyway, and the trunk bends on top of it.

## Hits

Hips, spine, chest and upper chest bend away from the blow, more the higher up. The feet stay where they stand; a push steps them after the body, one at a time: 30° outside a wind-up and 19° inside one. Three quarters of it show in the first drawn frame, all of it after 0.035 s, and it is gone after 0.32 s. Spec 0007 asks for at least 20° and 10°.

## Death

It falls from the pose it is in, along the blow. The arms go limp first, its legs and back only as it topples, or it would stand up before it falls. It lets go of the oar, which drops flat on the ground. Its eyes go out on the killing tick. `BodyFall` flattens a capsule so that it looks like a body; this body undoes that until it crumbles.

## Hands

Both fists are closed round the oar in every clip, and always the same way, so the fingers are set once (`SluaghKit.fists`) and not posed again. In death they fall half open.

## What it costs

On the machine the tests run on, for 40 on the screen: about 2 ms a drawn frame, 30 µs for one that walks straight and 60 µs for one whose feet are held, stands or strikes. Seven take under 0.5 ms. The tick costs what it did (1.1 ms). Those more than 3 m outside the picture are not posed at all. Skin, eyes, oar and materials are shared, and the 27,000 triangles have ten coarser versions that Godot picks by size.

## Known gaps

- No clip of its own for a hit, a death or walking backward.
- The oar gives a little pale light of its own (`SluaghKit.OAR_GLOW`): lit by the zone alone it took the tone of the sand and the tell was lost.
- The eyes are about two pixels at the game camera and mostly hidden, because it looks at the ground. Its outline and the pale oar carry it on dark ground, not its eyes.
- The dead keep the skin of the living. A darker skin would draw less of the eye away from those who still fight.
- In a heap with no room to lie in, it is squashed as the capsule was.
