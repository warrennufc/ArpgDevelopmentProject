# Track 2: Combat and world sound, fired from animation

**Status:** contract proposed 2026-12-21 (M: start work with the Animation team so
mob, weapon, character and environment sounds all match the motion). Audio owns
the sounds and the runtime bridge; Animation & Motion owns where the markers sit
in each clip.

## Why markers, not timers

A sound that is timed in code drifts as soon as a clip is retimed, blended or
retargeted. A sound that is fired from a marker *inside the clip* stays on the
frame where the foot lands or the blade passes, whatever speed the clip plays at.
That is how we meet the Audio bar: triggered by animation events within one frame.

References and qualities matched:
1. M's rule "input must match output at every layer" (QA #35): the sound, the
   motion and the hit happen on the same frame. Hit-stop stays 0 ms.
2. Genre principle for isometric ARPGs: the camera is far away, so the ear does
   much of the work of reading weight. Heavy things sound heavy before they look
   heavy; every footstep tells you what you are standing on.
3. Our clips already carry foot-plant data (`planted_foot_frames`, Animation #84)
   and a `contact` marker on attacks (#106), so the data mostly exists.

## The marker names

Markers are Godot animation markers (`Animation.add_marker`) on each clip, placed
on the clip frame of the event and named `<event>` or `<event>:<side>`. The bridge
fires on the first physics tick at or after the marker (ticks, not render frames,
per the cross-spec rule; 120 Hz once #107 lands). Animation's tools
also list them in the clip metadata JSON (`sound_events`) so Audio can test them
without opening the glb.

| Marker | Where it goes | Sound it fires (bus) |
|---|---|---|
| `foot:l`, `foot:r` | First frame the heel or forefoot is planted (from the foot-plant check) | Footstep for the surface under that foot, weight from the clip type (walk, run, heavy) (World) |
| `scuff:l`, `scuff:r` | Foot drags or pivots without lifting (turns, stops) | Short scrape on the surface (World) |
| `land` | Both feet take weight after a jump, Leap or fall | Heavy land plus surface splash or dust (World) |
| `cloth` | Peaks of arm or hip swing in walk and run, about 2 per cycle | Rag cloth rustle, later leather or mail by armour weight (Combat) |
| `breath` | Inhale/exhale points in idle and run (synced with the breath clock, #97) | Breath, louder at low stamina (Combat) |
| `effort` | Start of a heavy wind-up, a dodge, a heavy landing | Hero grunt or effort, never words (Combat) |
| `whoosh` | Blade or haft starts its fastest arc | Swing whoosh sized by weapon type and speed (Combat) |
| `contact` | Weapon reaches its hit point (already the logic windup frame) | Nothing by itself; `hit_landed` plays the layered hit on this same frame (Combat) |
| `grip` | Weapon drawn, re-gripped or sheathed | Leather and wood or metal handling (Combat) |
| `dodge` | First moving frame of Warrior Leap, Ranger Dash, Mage Blink | Class dodge sound: Leap push-off, Dash cloth rush, Blink ember crack (Combat) |
| `bow:draw`, `bow:release` | String starts to bend; string leaves the fingers | Creak of the draw; string snap and arrow hiss (Combat) |
| `cast` | Spell leaves the hand or staff | Spell sound per skill spec (Combat) |
| `vocal` | Mobs only: snarl, screech or telegraph cry | Mob voice set for the creature (Combat) |
| `body:fall` | Hero or mob body hits the ground in a death or knockdown | Body fall on the surface, ichor or bone for Sluagh (Combat) |

Rules:
- Every walk, run and turn clip has `foot:*` on every plant. A clip without them
  fails Animation's clip checks once #84 lands.
- Markers sit on the *frame of the event*, not a lead-in. Audio adds any
  pre-roll in the sound file, never by moving the marker.
- Mob clips use the same names. Procedural mobs (Animation's IK legs) emit
  `foot:<leg>` from the IK step code instead of from markers, through the same
  bridge.

## Surfaces (the environment track)

Footsteps, scuffs, lands and body falls pick their sound from the surface under
the foot: `sand`, `wet_sand`, `shallow_water`, `stone`, `wet_stone`, `grass`,
`brush`, `mud`, `wood`, `shingle`. The surface comes from a physics material tag
on the ground (World & Levels and Art set it per zone; the test floor is `stone`).
The climate layer (`scripts/climate/`) adds wetness: rain makes stone and sand play their
wet variants. Surfaces change looks and sound only, never gameplay (M,
2026-12-20).

Hero footwear for now is the castaway's torn boots on every surface; armour
weight classes (light, medium, heavy) add a gear layer later (priority 3).

## Sound sets per source

| Source | Sets | Variations |
|---|---|---|
| Hero body | footsteps x surface x gait, scuffs, lands, cloth (rags), breath, efforts | at least 3 per key, 5 for footsteps |
| Weapons | whoosh, grip and hit layers per weapon type (axe, two-handed axe, sparth, skeans, bow, staff, wand, targe) | at least 3 per key |
| Mobs | per creature family: footsteps (by size and foot type), vocal, attack whoosh, hurt, death, body fall | at least 3 per key |
| Dodges | Leap, Dash, Blink start and land | at least 3 per key |

## Runtime (Audio builds this)

`AnimationSoundBridge` (scripts/audio/) sits beside each `AnimationPlayer` or
`AnimationTree`. Every physics tick it checks which markers the playing clips
crossed since the last tick (including across loop wrap and at any playback
speed) and plays the mapped sound on the right bus in the same tick. Blended
clips fire only from the clip with the larger blend weight, so a walk-to-run
blend never doubles footsteps. Tests cover: wrap-around, double speed, half
speed, seek, blend dominance.

## Order of work

1. Marker list agreed with Animation (this page) and added to Animation's clip
   tools for the hero's idle, walk, run, turns and the class dodges.
2. Audio builds `AnimationSoundBridge` with tests, plus the hero footstep and rag
   cloth sets on stone and sand (#58).
3. Dodge sounds for Leap, Dash, Blink as Animation's clips land (#92, #55).
4. Weapon whoosh and grip per weapon as the hold and swing clips are approved.
5. Mob sets per creature family as mob clips arrive.

Evidence for each step: the clip rendered at game speed from the game camera
with its sounds synced, before and after, with loudness numbers, in the project
files under `audio/`.
