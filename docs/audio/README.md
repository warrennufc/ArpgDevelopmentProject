# Audio direction

Emberfall's audio is split into **two tracks** (M, 2026-12-21). Each has its own
documents, its own buses and its own order of work, so music never waits on combat
sound and combat sound never waits on music.

| Track | What it covers | Buses | Direction | Works with |
|---|---|---|---|---|
| **1. Original soundtrack (OST)** | Zone music, town themes, boss music, stings, the main theme | `Music` | [ost-direction.md](ost-direction.md) | Story (themes, sung texts), Design (music states) |
| **2. Combat and world sound** | The hero's body (footsteps, cloth, efforts), weapons, mobs, and the environment the body touches (sand, water, stone, brush) | `Combat`, `World`, `Voice` (the hero's cries); all send to `SFX` | [combat-sound-events.md](combat-sound-events.md) | **Animation & Motion** (clip markers), Gameplay (signals), Art (surfaces) |

The bus layout itself (PR #39, `scripts/audio/audio_mix.gd`) already keeps `Music`
apart from `Combat`, `World` and `Voice`; the player gets a separate volume slider for each
track (with Gameplay, #27).

## Rules for both tracks

- **Original only.** We describe what we want in words (qualities, instruments,
  structure) and write our own. We never copy, quote, sample or closely imitate a
  melody, motif, chord progression, lyric or sound from another game, Elden Ring
  included. Sources are our own synthesis/recordings or CC0, credited in
  `assets/CREDITS.md`.
- **Quality bar** (`docs/production/quality-bar.md`): references written first,
  two review passes with audio-mixer, before/after renders in the project files
  under `audio/` with loudness numbers, PLACEHOLDER label plus issue for anything
  not final.
- **Loudness targets** (integrated, measured with ffmpeg `ebur128`): music stems
  -23 LUFS, combat and world one-shots normalised per key ([sfx-loudness.md](sfx-loudness.md)),
  Master limiter at -0.5 dBTP.
- Short sounds as WAV, music as Ogg Vorbis with loop points. Godot built-ins only
  (`AudioStreamRandomizer`, `AudioStreamInteractive`, `AudioStreamSynchronized`).
- The hero never speaks: grunts, cries and effort sounds only; his breathing is not heard (M, 2027-01-01).
