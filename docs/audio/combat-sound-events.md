# Track 2: Combat and world sound, fired from animation

**Status:** runtime built, contract proposed 2026-12-21 (M: start work with the Animation team so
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
| `breath` | Nothing: the breath is seen, not heard (M, 2027-01-01) | Silent |
| `effort` | Start of a heavy wind-up, a dodge, a heavy landing | Hero grunt or effort, never words, through `HeroVoice` (Combat) |
| `whoosh` | Blade or haft starts its fastest arc | Swing whoosh sized by weapon type and speed (Combat) |
| `contact` | Weapon reaches its hit point (already the logic windup frame) | Nothing by itself; `hit_landed` plays the layered hit on this same frame (Combat) |
| `grip` | Weapon drawn, re-gripped or sheathed | Leather and wood or metal handling (Combat) |
| `dodge` | First moving frame of Warrior Leap, Ranger Dash, Mage Blink | Class dodge sound: Leap push-off, Dash cloth rush, Blink ember crack (Combat) |
| `bow:draw`, `bow:release` | String starts to bend; string leaves the fingers | Creak of the draw; string snap and arrow hiss (Combat) |
| `cast:charge` | First frame of a staff wind-up | Staff hum while it gathers; the wand has none (Combat) |
| `cast` | Spell leaves the hand or staff | Spell sound per skill spec (Combat) |
| `vocal` | Mobs only: snarl, screech or telegraph cry | Mob voice set for the creature (Combat) |
| `body:fall` | Hero or mob body hits the ground in a death or knockdown | Body fall on the surface, ichor or bone for Sluagh (Combat) |

Rules:
- Every walk, run and turn clip has `foot:*` on every plant. A clip without them
  fails Animation's clip checks once #84 lands.
- Markers sit on the *frame of the event*, not a lead-in. Audio adds any
  pre-roll in the sound file, never by moving the marker.
- Mob clips use the same names. Procedural mobs (Animation's IK legs) have no
  clips; `CreatureSounds` plays from the creature's own signals instead, see
  "Creatures that walk on their own legs" below.

## Surfaces (the environment track)

Footsteps, scuffs, lands and body falls pick their sound from the surface under
the foot: `sand`, `wet_sand`, `shallow_water`, `stone`, `wet_stone`, `grass`,
`brush`, `mud`, `wood`, `shingle`. The surface comes from a physics material tag
on the ground (World & Levels and Art set it per zone; the test floor is `stone`).
The climate layer (`scripts/climate/`) adds wetness: rain makes stone and sand play their
wet variants. Surfaces change looks and sound only, never gameplay (M,
2026-12-20).

How it works in the build:

- **Tag:** StringName metadata `surface` on the ground body's `PhysicsMaterial`,
  or on the body itself. `SurfaceProbe` reads it with a short ray under the foot.
  No tag means `stone`.
- **Recordings:** five so far: `stone`, `wet_stone`, `sand`, `mud`, `grass`. The
  other contract surfaces play the nearest one:

| Contract surface | Plays |
|---|---|
| `wet_sand` | `sand` |
| `shallow_water` | `wet_stone` |
| `shingle`, `wood` | `stone` |
| `brush` | `grass` |

- **Rain:** the bridge's `wetness` (0 to 1) turns `stone` into `wet_stone` from
  0.5 up. There is no wet variant of sand yet.

Hero footwear for now is the castaway's torn boots on every surface. His armour adds
its own layer, see "The hero's armour" below.

## Sound sets per source

| Source | Sets | Variations |
|---|---|---|
| Hero body | footsteps x surface x gait, scuffs, lands, cloth (rags), efforts | at least 3 per key, 5 for footsteps |
| Weapons | whoosh, grip and hit layers per weapon type (axe, sparth (the two-handed axe), skeans, bow, staff, wand, targe) | at least 3 per key |
| Mobs | per creature family: footsteps (by size and foot type), vocal, attack whoosh, hurt, death, body fall | at least 3 per key |
| Dodges | Leap, Dash, Blink start and land | at least 3 per key |

## Runtime (as built)

`AnimationSoundBridge` (`scripts/audio/`) sits under the character and watches
its `AnimationPlayer`. Every physics tick, after the animation has moved, it
fires each marker the clip crossed since the last tick, once, and starts the
sound in that same tick.

| Case | What happens |
|---|---|
| Loop wrap, any speed, backwards | Every crossed marker fires once per pass |
| Seek | What it skipped stays silent; a marker it lands on exactly fires |
| Clip change or restart | The old clip's unplayed markers are dropped; the new one fires from its start |
| Clip ends inside a tick | Its last markers still fire |
| Pause | Silent; resuming repeats nothing |
| Blend | Only the clip with the larger weight is heard. During an `AnimationPlayer` cross-fade that is the clip fading in |
| Same event twice within 60 ms | Heard once |
| Same foot again in a loop | Heard once per 0.25 s, or per 40 % of the loop when it plays faster |
| First 0.1 s of a walk or run | Steps stay silent while the pose blends in, so tapping move never clicks |
| Attack cut short before its `contact`, `bow:release` or `cast` | The wind-up sound (swing, bow draw, staff hum) fades out in 50 ms (PROPOSED). `cancel_windup()` does the same when no other clip starts |
| Wind-up split over two clips | `bow_*` to `bow_*` and `spell_*` to `spell_*` hand over (bow draw; staff hum and swing): the sound plays on, and a later cancel still fades it. If the second clip starts its own hum, draw or swing, that one takes over and the first fades out. Other names count as a cancel, so keep a staff attack in one clip or name its parts `spell_*` |
| Step within 50 ms of a `land` in the same clip | Only the landing is heard; it has the feet in it |

**Every voice starts at full level.** Godot 4.8 sends each 3D voice through a
distance filter that starts from zero and opens over the first mix block (12 ms). It
faded every sound in and took 4 to 6 dB off the first 3 ms of a hit. We don't use
that filter, because the camera is always 40 m away, so
`AudioMix.start_at_full_level()` turns it off. Call it on any `AudioStreamPlayer3D`
made outside `HitAudio` and `SfxBank`. A take is now heard exactly as it is in its
file, so it must start cleanly by itself: nothing hides a click at sample 0 any more.

**One swing through a crowd is one sound, a little bigger.** A swing lands on every
enemy in its arc on the same tick, and each of them starts the weapon's hit and its
own cry. Four axe hits at once were 7 dB louder than one and went over full scale,
and from the fifth on each took the voice of the first. So what a swing multiplies
goes through `HitAudio.play_in_crowd()`: the first start of a key in a tick is at
full level, each further one 4 dB softer (`crowd_step_db`, PROPOSED), and once the
key's voices are all used in that tick the rest stay silent instead of cutting the
first. Four enemies are then about 2 dB louder than one. It covers the hit and its
crit ring (`on_hit_landed()`), a chaser's `hurt`, `death`, `fall` and `crumble`, and a
creature's `hurt`, `flinch` and `stagger` (`MobSounds._play_struck()`). Steps, tells and
blows are never thinned this way. A new sound that answers the hero's swing should use it too.
Skill and status sounds get the same rule by themselves from `SfxBank.play_at()`, for
everything within 0.1 s, so never play an enemy's warning through `SfxBank`: it belongs in
`MobVoices`, where no crowd thins it.

**Low life dulls the sound effects.** `LowLifeMuffle` (added by `PlayerVitals`) turns
the hero's life into a cutoff for `AudioMix.set_muffle_hz()`: open down to 30% life, then a
low-pass on the `Combat` and `World` buses that closes as life falls (about 10 kHz at
15%, 900 Hz at none), open again on healing, on standing up again and when the hero
leaves the scene. Music and the interface are not dulled. The 30% and the depth are
PLACEHOLDER until someone listens (#103). It opens at once but closes late: after a
blow the filter stays where it was for 0.15 s and then shuts at 15 octaves a second, so
within 0.3 s (PROPOSED). Life falls on the tick the blow
lands, so the blow that killed used to be the dullest one of the fight.

**The hero's own mouth is never dulled** (PROPOSED). `HeroVoice` plays on
the `Voice` bus (`bridge.voice_audio`), which has no low-pass: he hears himself from the
inside. The filter is at its dullest when he is dead, and on the shared bus it took about
4 dB off his death cry. Now the cry is clear and it is the world under it that goes
dull. `Voice` sends to `SFX` like the others, so one volume setting covers all three. Only
`Combat` ducks the music, so blows do and his cries alone do not. A
sound effect that must be dulled has to play on `Combat` or `World`, not on `SFX`.

A swing's sound is pitched with its clip's speed (0.85 to 1.3), so attack speed
keeps its peak ahead of the hit.

The bridge switches the `AnimationPlayer` to physics ticks. A marker counts as
reached 0.5 ms early, because rounded times would otherwise cost a whole tick.
An `AnimationTree` needs its own `ClipSource` (`scripts/audio/clip_source.gd`);
ping-pong loops and `AnimationPlayer` sections are not followed.

### A body posed by code (`HeroAnimator`, PR 163)

It has no `AnimationPlayer`, so it is hooked up in two places:

- **Dodges** come from their clips. `SoundEventTable.from_clips()` reads the
  `sound_events` of `hero_dodges.clips.json`; `install_clip()` puts them on each
  clip once. Every tick of a dodge, call `PosedClipSource.show_clip(name,
  animation, seconds)` before the bridge runs.
- **Steps** come from the feet: connect `foot_planted(side, at)` to
  `on_foot_planted`. That covers loops, starts, stops, turns and pivots, each with
  its cloth. From 2.2 m/s they sound like a run. During a dodge the clip's own steps
  are used instead, so nothing doubles.

**How heavy a step is** follows what the foot does (numbers PROPOSED, in
`data/audio/hero_steps.tres`; `StepWeight` does the weighing):

| The foot | Sounds like |
|---|---|
| Stops the body or turns it back | A running step, up to 2 dB louder and a little lower, with the surface's `scuff` as grit under it. Starts at 2 m/s lost against the old direction, full from 6 m/s (a run), counted over 0.25 s or since the last step |
| Catches a stumble (a stagger's steps) | The same at half load |
| Carries a run (from 2.2 m/s until he drops below 1.7), or less | `foot_*_run`, or `foot_*_walk`. His drawn body goes from walk to run in the same place, and the gap keeps a slowed hero from flickering between the two |
| Carries a blow: comes down within 45 ms of its `contact`, one foot each swing | `foot_*_run` at -3 dB and 12 % lower, `land_*` under it at -2 dB, and grit. It is part of the attack, so company does not turn it down |
| Shuffles: moved less than 0.7 m while he turns or settles on the spot | A walking step, up to 9 dB softer |

**Steps stay out of the way** (M, 2027-01-01). `StepCompany` turns the whole step, with its
grit, cloth and armour, by 6 dB down while he is by himself and 16 dB down with a living
enemy within 14 m (numbers PROPOSED, in `data/audio/hero_steps.tres`). It goes down in
0.5 s and comes back over 3 s. The practice post is no enemy. Landings, dodges and falls keep their level, and so do the
steps of creatures.

Set the bridge's `mover` to the character's `CharacterBody3D`. A body drawn once a
frame stands still in every second tick at 120 Hz and 60 fps, so without it a run is
heard as a walk. His feet hardly ever turn on the ground in play (Animation keeps
them planted), so there is no separate sound for that.

Do not give the loops to the source as well: it would then use their clip markers
instead of the real feet.

### The two-handed axe's blow

Timed on what the game plays (`PlayerAttack`'s own clip, 0.85 s), 2027-01-02, all levels
PLACEHOLDER until someone listens (#103):

| Seconds | The body | The sound |
|---|---|---|
| 0.00 | The right fist slides down the haft, fastest at 0.05 to 0.07 | `grip_sparth`, a quiet dry rub. Started by `effort`, as this clip has no `grip` marker |
| 0.18 | The axe is coming round (strike: 0.14 to 0.25) | `whoosh_sparth` starts, peaks at 0.225 to 0.235 and is 20 dB down 35 to 70 ms after the contact |
| 0.217 to 0.233 | The left foot lands | The step that carries the blow |
| 0.25 | Contact | `impact_sparth`: edge at once, body from 1 ms, bone and armour 9 to 27 ms in, over within 0.44 s, inside the held low pose |

The hit is heavy by its spectrum: a knock that falls from about 118 to 55-70 Hz, a second body at
120 to 300 Hz for small speakers, and less at 300 Hz to 2 kHz, at the same -14 LUFS.

`contact` plays nothing by itself. The hit does, on the same tick:
`HitAudio.on_hit_landed({"weight", "position", "crit", "kill", "weapon"})`. With
`weapon` it plays `impact_<weapon>` in place of the plain weight layer; crit and
kill layers still add.

### When a hit is more than a hit

Spec 0008 (PR #246) decides when these happen; `HitFeedback` (#11) will start them. The
sounds are ready and loaded, but **nothing in the game plays them yet**, because crits,
dodge chance, blocking, bursting bodies, status effects (spec 0009) and the Barrier are not
rules in the game yet.

| Key | When | What it is |
|---|---|---|
| `hit_crit` | `"crit": true` in the `hit_landed` event | A short steel ring on top of the weapon's hit |
| `burst_physical` | Overkill by a Physical blow | The body cracks open, bone rains down, ash settles. Plays *in place of* the enemy's `death`, and only together with the burst itself |
| `hero_dodged` | His Dodge chance saved him. Not for a Dash or Blink, which are silent here | A whisk of air past the ear |
| `hero_blocked` | The targe stopped the blow | Board and iron. The attacker's own `blow` still plays |

These four go with any blow; all but the crit are one call:
`bridge.combat_audio.play(key, position)`. A kill has no layer of its own, because the
enemy's death is its sound.

The other bursts and the big status moments have a sound each, four takes of it, by
`tools/audio/build_status_events.py`. They play on the tick of the event, together with the
weapon's hit, whose first 100 ms and middle range they leave alone.

| Key | When | What it is, and its place beside the hit |
|---|---|---|
| `burst_fire` | Overkill by Fire | A low whump that opens behind the blow, then falling embers. Up to 60% of it is under 150 Hz |
| `burst_frost` | Overkill by Frost | A dry crack, then ice raining on stone, from 2 kHz up |
| `burst_lightning` | Overkill by Lightning | A snap and a clap, then a short, dirty buzz. The shortest burst |
| `burst_chaos` | Overkill by Chaos | A wet gulp, the air drawn in, and a swarm of flies let go. No note in it |
| `status_stagger` | The Stagger bar is full | A dull blow through body and harness, 150 Hz to 2.5 kHz; the harness comes 0.04 to 0.13 s later, when the hit has gone by |
| `status_freeze` | Freeze begins | Ticks of ice that close faster and faster and lock after 0.19 to 0.32 s |
| `status_shatter` | A heavy hit on a Frozen enemy | The biggest: a slab breaks, a sheet of ice bursts, pieces rain for over a second. The loudest hit in the game |
| `status_overload` | Lightning on a burning enemy | Two claps and a low roll. The first clap is the event's tick, the second comes 86 to 94 ms later |
| `status_ignite` | Ignite is lit, or spreads | A soft catch of flame and the first crackles |
| `hero_barrier` | The Barrier takes a blow meant for him | Thick glass struck through cloth, without edge. In place of his `flinch` cry; the attacker's `blow` still plays |

Who starts them, once the rules exist (`HitFeedback`, #11, from the `sound` field of its row
in `hit_feedback.json`):

- **The bursts:** `bridge.combat_audio.play_in_crowd(key, position)` at the body, *in place
  of* the enemy's `death` and only when it really bursts (Gore setting, material).
- **The status moments:** the same call at the enemy, on top of the weapon's hit.
  `play_in_crowd()` and not `play()`, because one blow can set off several.
- **The Barrier:** `bridge.combat_audio.play(&"hero_barrier", position)` at the hero.

A burst, Shatter or Overload uses 2 voices at most, the other three 3. The levels are in
[sfx-loudness.md](sfx-loudness.md) and PLACEHOLDER until someone listens (#103).

- **One flash, two claps.** With reduced flashing Overload shows one pulse but still claps
  twice. Whoever draws the second pulse should put it 0.09 s after the first (PROPOSED).
- **The older stand-ins stay** for now: `SfxBank` has its own `shatter`, `overload`,
  `stagger` and `freeze` for skills. Play one or the other for an event, never both.
- A status sound is not a warning. It never plays through `MobVoices`.

References, and the qualities matched. They are principles and real things, not recordings:

| Family | References | Quality |
|---|---|---|
| Fire (burst, Ignite) | Petrol catching; a log collapsing in a hearth | The low push comes a moment after the light; embers tick down unevenly |
| Frost (burst, Freeze, Shatter) | River ice giving way; gravel thrown on stone | Dry, without a bottle's ring; a crack first, many small pieces after |
| Lightning (burst, Overload) | A Tesla coil; thunder close by | No rise at all, then a ragged tail; a near clap is short, the roll is what is far |
| Chaos (burst) | A wasps' nest kicked open; breath sucked through teeth | Inward before outward; every wing at its own, wandering rate |
| Stagger, Barrier | A man in harness shoved off balance; a shop window hit through a blanket | The body first, what it wears after; weight without an edge |

Isometric action RPGs, Diablo III among them, show the principle behind all of them: a
short, heavy start that says *hit*, then a tail that says *which kind*.

`CombatSfx` reads the keys, takes and buses from `data/audio/combat_sfx.json`.

### The hero's armour

Set the bridge's `armour` to the material of the chest item (`plate`, `leather_plate`, ...
as in `data/items/gear_bases.json`). Empty is the castaway's rags. **Nothing in the game
sets it yet**, because nothing can be worn yet.

The armour moves when the body does, on top of the rag cloth and on the same tick:

| Movement | Takes | Level against the takes (PROPOSED) |
|---|---|---|
| A step, or `cloth` in a walk or run clip | `gear_<set>_walk`, `_run` | As the step's cloth |
| `cloth` in any other clip (dodge, attack) | `gear_<set>_burst` | 0 dB |
| A hard stop or a stumble, with its `scuff` | `_burst`: the body stops, the armour swings on | As the grit, -10 to 0 dB |
| `land` / `body:fall` / `whoosh` | `_burst` | -1 / 0 / -5 dB |

Two movements within 0.15 s are one jolt: only a harder one is still heard, and it fades
the first. The sets are `leather` (hide that creaks, a buckle now and then) and `mail`
(dark rings that run over each other and swing back once, over a quilted coat).
`data/audio/armour_sounds.json` says which sets each of the nine materials uses and at what
level, so a hybrid is heard as both of its materials. Plate and its hybrids also lower his
steps by 5 %. The robe adds nothing yet.

### The hero's voice

`HeroVoice` (`scripts/audio/hero_voice.gd`) is the hero's one mouth. It plays
`hero_<voice>_<what>` and never a word (M, 2026-12-18).

| Cry | Fired by | Rests at least (PROPOSED) |
|---|---|---|
| `strike` | `effort` in an attack clip | 2.2 s, so about every third axe swing |
| `dodge` | `dodge` of Leap. A Dash is silent (Design, #17) and ends only the grunt of the swing it cancels; a Blink is silent and ends every cry | 1.2 s |
| `flinch` | `effort` of a flinch, so only hits that show | 1.6 s |
| `stagger` | `effort` of a stagger. A heavy blow taken while moving or swinging shows less, so it cries on the tick of the damage | 0.7 s |
| `death` | `effort` of a death | never left out |

The list runs from weakest to strongest. A stronger or equal cry cuts the one
sounding (50 ms fade); a weaker one is not heard over it. Coming back to life ends
every cry.

`HeroVoice.voice` says who is heard: `man` for the soldier (the default) or `woman` for
the shieldmaiden. Both have every row, with the same levels, limits and rests, so
neither hero is easier to hear. Whoever builds the choice of hero (#249) sets it where
the body is chosen.

### The hero's breath

It is not heard (M, 2027-01-01). `BreathCycle` still moves his chest and the cloud in cold
air, tired by `AttackData.exertion` and `DodgeData.exertion`: looks only, never a rule.
Grunts and pain cries stay, and a cry is the out-breath: the cloud leaves with it.

### Creatures that walk on their own legs

Put a `CreatureSounds` node under the `ProceduralCreature` and set its `voice`
(`crab`, `uisce`). It plays `mob_<voice>_<event>` when the body does the thing:

| Creature signal | Event | Note |
|---|---|---|
| `foot` | `step_hard` or `step_soft` | Hard on stone and wet stone, soft on everything else |
| `foot` of a front leg | `gear` | What the body wears: the crab's hatch, the Each-uisce's chain |
| `attack_started` | `tell_<move>`, else `tell` | Rises through the wind-up and ends before the blow. A creature with a heavy attack needs a `tell_<move>` for it, because only heavy attacks ignore Dodge |
| `attack_cancelled` | | The tell fades out in 50 ms |
| `contact` of an attack | `blow` | Feet that land within 60 ms are part of it |
| `reacted` | `hurt`, `flinch`, `stagger` | On top of the weapon's own hit. An elite that shows nothing is still heard |
| `marker_reached` | `death`, `burst`, ... | `death` on the killing blow; a creature can add its own |
| `contact` of a death | `fall` | |

All creatures share one set of voices (`MobVoices`). Steps of one kind start at
least 30 ms apart over the whole pack, so many feet are thinned out and never cut
each other off. A new creature needs its rows in the manifest, its takes, and the
node; an event without a recording is silent.

A tell is never cut short by another tell. Its row sets `max_voices` to 8, one more
than the largest pack in the balance targets (PR #149); other sounds keep 4, where
the oldest voice gives way. With 4, the fifth crab silenced the first one just
before its blow. Raise the number if packs grow.

A tell belongs to one wind-up length. If Animation changes an attack's
`contact_time`, `test_creature_sounds.gd` fails and the takes need a rebuild.

### The melee chaser

`ChaserSounds` sits under the `MeleeChaser` and plays `mob_oarsman_<event>` (Story's
Drowned Oarsman: a low, choked man's voice, an oar and wet rags) on the tick its
brain or body does the thing:

| Event | Fired by |
|---|---|
| `spot` | It notices the hero. A pack answers with one voice |
| `tell` | Its wind-up starts. Growl to 0.42 s, then the oar comes round. Fades out if the blow never comes; a plain hit leaves it sounding, as it leaves the wind-up |
| `blow` / `miss` | `struck`, on the tick of the damage. A blow that was dodged or fell short digs into the ground |
| `hurt` | Every hit it lives through, under the weapon's own hit |
| `death` | The killing blow, in place of `hurt` |
| `fall` | `body_landed`: the thrown body hits the ground, 0.45 s after a Physical death, or later when it goes over an edge. Wet weight, then the oar bouncing |
| `crumble` | `body_crumbling`: it starts to fade, 0.5 s before it is gone. Ash and small bones |

It has no steps, because its body is a capsule that glides (PLACEHOLDER, #6). `fall` and
`crumble` do not change with the ground yet. `ChaserSounds` and `CreatureSounds` share `MobSounds`.

### Marker data

Godot 4.8's glTF import drops markers and clip extras. So the events also live in
`data/audio/sound_events/<rig>.json`, and `SoundEventTable.install(player)` puts
them on the clips at load. A clip that already has sound markers keeps its own.

```json
{"rig": "castaway", "clips": {"walk": {
  "length": 1.3333, "loop": true, "speed": 1.181, "source": "measured",
  "events": [{"t": 0.0, "event": "foot:l"}, {"t": 0.6667, "event": "foot:r"}]}}}
```

- `t` is in clip seconds. `speed` (loops only) is the ground speed in m/s.
- `source` is `clip` when Animation's own `sound_events` were used, which always
  win (#120), or `measured` when `tools/audio/clip_sound_events.py` read them
  from the motion.
- `whoosh` starts at least 50 ms before its `contact`, and every swing sound peaks
  at least 10 ms before the hit (`test_sound_event_table.gd` checks each take).
- Marker names must be unique in a Godot clip, so repeats get a number: `foot:l`,
  `foot:l#2`, `foot:l#3`. Two markers cannot share a time either, so simultaneous
  events sit 0.2 ms apart.

### Checking the sync

`tools/audio/render_sync.sh <clips.glb> <rig> after|before` renders every clip
with the game's own mix and prints how late each sound started after its marker.

### Still open

- No marker comes from Animation yet (#120); all are measured. Steps inside
  attacks are the least certain, because those clips hover and slide (#73).
- The ten other hit-event sounds of spec 0008 (four bursts, five status effects, the
  Mana Barrier) come with their effects (#247).
- `grip` has recordings for the sparth only, so it is silent for the rest. `breath` markers in clips play nothing
  on purpose ("The hero's breath" above).
- Armour: no robe, helm or belt sounds, one weight for all six gear bands, and both heroes share it.
- Creatures: one loudness for walk and gallop, and no idle or first-sight sounds.
  The chaser has no steps until it has a body (#6).
- The sparth chop's `contact` follows Animation's rule (blade 0.3 m above the
  ground), about 5 frames after it passes chest height. Animation owns that rule.
- No `ClipSource` for an `AnimationTree`, and the climate layer does not set
  `wetness` yet.
- The five surfaces above without their own recordings, and wet sand in rain.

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
