# Mobs that walk on their own legs

Animals and monsters without a licensed animal clip walk by rule. You describe the legs; the rig works out the gait, plants the feet and lets the body ride on them. Attacks, hits and deaths are keyed by hand on top.

| Sheet | Role | Legs | Status |
| --- | --- | --- | --- |
| [Shellback Crab](shellback-crab.md) | Bruiser | 8 + 2 claws | Motion first pass, body PLACEHOLDER |
| [Each-uisce](each-uisce.md) | Elite chaser | 4 | Motion first pass, body PLACEHOLDER |

## How it works

| File in `scripts/animation/` | Job |
| --- | --- |
| `gait.gd` | Pure maths: which leg steps when, stride from speed and leg length |
| `leg_ik.gd` | Pure maths: solves one leg. Knees, hocks and elbows can only bend their own way |
| `leg_rig.gd` | Where every foot is. No nodes. Steps start from distance covered, not from time |
| `body_follow.gd` | Trunk rise, tilt and lean, read from the feet and the speed change |
| `keyed_move.gd`, `move_track.gd`, `move_player.gd` | Hand keys, stored in `data/animation/moves/`, added on top of the walk |
| `hit_rules.gd` | How each role answers a hit |
| `procedural_creature.gd` | The node. Poses a skeleton in `_process` |
| `mobs/` | One script per creature: its extra bones and its PLACEHOLDER body |

**Rules the rig keeps**

- A foot that is down has one stored position until it lifts, so it cannot slide. A foot the leg can no longer hold is lifted, never dragged.
- Two legs alternate, four walk in a lateral sequence, then trot, canter and gallop, six use tripods, eight use two rippling groups of four.
- Nothing counts ticks. Springs are solved exactly, so 60 and 120 Hz match.
- A new move starts on the frame it is asked for. What it cut off fades underneath in 0.12 s. Nothing ever pauses on a hit.

## Using a creature

Put the scene under whatever moves (normally the mob's `CharacterBody3D`). It watches its parent; there is no velocity to feed in.

```gdscript
creature.attack()                       # starts on this frame
creature.contact_time()                 # seconds until the blow lands
creature.take_hit(damage, heavy, from)  # answers by role, returns the reaction
creature.die()                          # then death_finished
creature.data.travel_yaw(velocity, facing)  # the yaw a crab wants, to go sideways
```

| Signal | For |
| --- | --- |
| `foot(leg_index, position)` | Footstep sound, dust, splash |
| `attack_started(move)` | Red ground telegraph: `strike_point`, `strike_radius`, `contact_time` |
| `contact(move_name, position)` | Impact sound and effects of a blow, or of a dying body landing |
| `reacted(reaction, from_position)` | Hatch click, stagger sound |
| `death_finished` | The body is still. Free it after the corpse time |

Damage timing belongs to Gameplay's physics tick. Read `contact_time()` for it; the `contact` signal is for sound and effects.

The ground comes from one ray per foot on physics layer 1. For a terrain with its own height lookup, call `set_ground_height(func)`, which is cheaper.

## Adding a creature

1. **Look up the animal.** Write the sheet first: body plan, footfall order, speeds, with links.
2. **Describe the legs** in `data/animation/<name>.tres`, front to back, left then right. For each: hip, resting foot, bone lengths and the side the first joint bends to. Make the bones 15 to 25% longer than the resting hip-to-foot distance, or the legs have nothing to push with.
3. **Set the gait group.** Start from the crab (crawlers) or the each-uisce (hoofed animals). Stride and step height are ratios of leg length, so a creature twice the size needs no new numbers.
4. **Set the role** and, for elites, `stagger_damage`.
5. **Key the moves** as `data/animation/moves/<name>_<move>.tres`: `attack`, `death`, and `hit_light` + `hit_heavy` (fodder, bruiser) or `stagger` (elite). Values are offsets from the walking pose. Heavy wind-ups are at least 0.8 s, others 0.5 s. A hit peaks within 3 to 10 frames.
6. **Add the script** in `mobs/`, extending `ProceduralCreature`, for what is not a leg: neck, tail, claws. When Art's skinned model arrives, only `_make_body` changes.
7. **Add it to the tests** (`test_leg_rig.gd`, `test_procedural_creature.gd`) and to `SHOTS` in `scripts/dev/mob_motion_stage.gd`.
8. **Film it and look.** Game camera first, then close and slow:

```
GODOT=/path/to/godot tools/animation/capture_mobs.sh /tmp/clips shellback_crab slow_gait
```

## Cost

`godot --headless --script res://tools/animation/bench_mobs.gd`, on one core of a shared 4-core cloud machine: about 140 µs per frame for the crab and 120 µs for the each-uisce, with a height function. A creature that has finished dying costs nothing. With the default ground ray, each swinging foot adds two ray casts a frame. Not yet measured on the reference PC.
