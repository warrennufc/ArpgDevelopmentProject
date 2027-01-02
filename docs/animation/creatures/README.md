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
| `creature_gaze.gd` | Where it looks, and how much at rest it is (`turn`, `calm`, `alert`, `time`) |
| `keyed_move.gd`, `move_track.gd`, `move_player.gd` | Hand keys, stored in `data/animation/moves/`, added on top of the walk |
| `hit_rules.gd` | How each role answers a hit |
| `procedural_creature.gd` | The node. Poses a skeleton in `_process` |
| `mobs/` | One script per creature: its extra bones and its PLACEHOLDER body |

**Rules the rig keeps**

- A foot an attack sets down stays where it landed, then steps home.
- A foot that is down has one stored position until it lifts, so it cannot slide. A foot the leg can no longer hold is lifted, never dragged.
- Two legs alternate, four walk in a lateral sequence, then trot, canter and gallop, six use tripods, eight use two rippling groups of four.
- A canter or gallop leads with the leg on the inside of the bend and changes lead in the air (`leads` in `leg_rig.gd`).
- Weight goes on and off a foot, and a foot rolls over its toe, no quicker than about in an even gait (`PACE_MARGIN`). A step out of rhythm, as when it sets off, would else make the trunk hop or the toe flick in one frame.
- A foot nearly out of reach pulls the trunk down smoothly (`SINK_RATE`, 8 Hz), never at once. If the trunk is not there by the time the leg is 98% straight, the foot is let go and steps (`HOLD_REACH`). During an attack, a hit or a death it holds on to the last, so the blow keeps its footing.
- Setting off at any push from 3 to 16 m/s², the trunk's way changes by at most 0.6 cm from one tick to the next at 120 Hz (#411).
- A foot that is late for its step starts it from the ground, and never hops to where it should have been by then.
- Nothing counts frames. Springs are solved exactly and the creature blends between physics ticks itself when the project's physics interpolation is off, so 60, 120, 144 and 240 fps move alike. That draws it up to one tick (17 ms at 60 Hz) behind its collision body, as the engine's own interpolation does.
- A new move starts on the frame it is asked for. What it cut off fades underneath in 0.12 s, or up to 0.36 s for a body that was tipped far over, so a rearing horse comes down instead of jumping. Nothing ever pauses on a hit.
- A hit during an attack moves the trunk by 40% of its keys, and a living body's hips never come below 36% of their standing height. Two moves together can't fold a leg or push the body into the ground.

**At rest and on notice**

- A body that stands is never frozen. It breathes, shifts its weight and looks about, all from `gaze.time` and `gaze.calm`, so every frame rate shows the same and it is gone once the creature moves or is roused. Nothing at rest may slide a planted foot.
- Set `look_point` (world) to what it is after and its head or eyes go there; `Vector3.INF` lets it look about. `CreatureMob` does this, and gives each mob its own place in time (`gaze.start_at()`), or a pack would breathe in step.
- `notice()` plays the keyed move `notice` over whatever the legs do. A mob stands 0.3 s before it comes, so the pose has to read by 0.2 s. It is no danger signal: it must not look like the wind-up of an attack. A hit or an attack takes over from it.

## Using a creature

Put the scene under whatever moves (normally the mob's `CharacterBody3D`). It watches its parent; there is no velocity to feed in.

```gdscript
creature.max_life = 1991.0              # an elite needs it: it staggers at a share of its life
creature.look_point = hero_head          # what it watches; Vector3.INF: nothing
creature.notice()                       # it has just seen him
creature.attack()                       # starts on this frame; false while busy, staggered or dead
creature.contact_time()                 # seconds until the blow lands
creature.take_hit(damage, heavy, from)  # answers by role, returns the reaction
creature.die()                          # then death_finished, once
creature.reset()                        # alive and whole again, for a respawn or a pool
creature.data.travel_yaw(velocity, facing)  # the yaw a crab wants, to go sideways
```

| Signal | For |
| --- | --- |
| `foot(leg_index, position)` | Footstep sound, dust, splash |
| `attack_started(move)` | Red ground telegraph: `strike_point`, `strike_radius`, `contact_time` |
| `attack_cancelled(move)` | Clear the telegraph: a stagger, death or `snap()` broke the attack off |
| `contact(move_name, position)` | Impact sound and effects of a blow, or of a dying body landing |
| `reacted(reaction, from_position)` | Hatch click, stagger sound |
| `marker_reached(marker)` | `death` on the killing blow, and a creature's own moments (`burst`). `CreatureSounds` plays from all of these |
| `death_finished` | The body is still. Free it after the corpse time |

**Telegraphs always end.** Each `attack_started` is followed by exactly one `contact` with that move's name, or one `attack_cancelled`. Remove the ring on either. An attack cut off after its blow has landed sends nothing more.

**Rules for the hookup** (PROPOSED by Design, spec check on PR 158):

- **No knockback on bruisers and elites.** Being pushed 1.0 m in 0.12 s takes their feet off the ground and moves the blow off the ring it was announced with. Their own rock and stagger show the weight.
- **Show the ring's full outline from the first frame** and let only its fill grow, so the player can see at once where safe ground is. The dev stage does this.
- **Lock the mob's facing when an attack starts**, so the ring stays true.
- **Stop the mob walking from the start of a ringed attack to its `contact`** (PROPOSED by Design). A locked facing alone still lets a moving mob carry the blow off its ring. Once spec 0007's "Weight" is built, it may finish stopping, because the ring already counts that glide.
- **Give it weight:** it gathers speed, goes where its nose points and begins to stop early, by the rules and numbers under "Weight" in [spec 0007](../../design/specs/0007-test-mobs.md) (PROPOSED by Design, #410, not built yet).
- **Heavy** hits are the ones that ignore Dodge (PR 149). Damage over time and dodged hits call nothing.

A staggered elite soaks hits without building up the next stagger. A mob killed at a run should be slowed by its mover, not stopped dead: the review clips use 14 m/s².

Damage timing belongs to Gameplay's physics tick. Read `contact_time()` for it; the `contact` signal is for sound and effects.

The ground comes from one ray per foot on physics layer 1. For a terrain with its own height lookup, call `set_ground_height(func)`, which is cheaper.

## Adding a creature

1. **Look up the animal.** Write the sheet first: body plan, footfall order, speeds, with links.
2. **Describe the legs** in `data/animation/<name>.tres`, front to back, left then right. For each: hip, resting foot, bone lengths and the side the first joint bends to. Make the bones 15 to 25% longer than the resting hip-to-foot distance, or the legs have nothing to push with.
3. **Set the gait group.** Start from the crab (crawlers) or the each-uisce (hoofed animals). Stride and step height are ratios of leg length, so a creature twice the size needs no new numbers.
4. **Set the role** and, for elites, `stagger_share` and `poise_regen_share`, both shares of maximum life.
5. **Key the moves** as `data/animation/moves/<name>_<move>.tres`: `attack`, `death`, and `hit_light` + `hit_heavy` (fodder, bruiser) or `stagger` (elite), and `notice`. Values are offsets from the walking pose. Heavy wind-ups are at least 0.8 s, others 0.5 s. A hit peaks within 3 to 10 frames.
6. **Add the script** in `mobs/`, extending `ProceduralCreature`, for what is not a leg: neck, tail, claws. When Art's skinned model arrives, only `_make_body` changes.
7. **Add it to the tests** (`test_leg_rig.gd`, `test_procedural_creature.gd`, `test_creature_interrupts.gd`) and to `SHOTS` in `scripts/dev/mob_motion_stage.gd`.
8. **Film it and look.** Game camera first, then close and slow:

```
GODOT=/path/to/godot tools/animation/capture_mobs.sh /tmp/clips shellback_crab slow_gait
```

## Cost

`godot --headless --script res://tools/animation/bench_mobs.gd`, on one core of a shared 4-core cloud machine: about 165 µs per frame for the crab and 150 to 195 µs for the each-uisce, with a height function (one noisy run, 2 January 2027). A creature that has finished dying costs nothing. With the default ground ray, each swinging foot adds two ray casts a frame. Not yet measured on the reference PC.
