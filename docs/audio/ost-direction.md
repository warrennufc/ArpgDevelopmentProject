# Track 1: Original soundtrack (OST)

**Status:** direction proposed 2026-12-21 from M's ask. The instrument blend is
waiting on M's pick (recommended: orchestra and choir core with Irish colour).
All music made by agents is PLACEHOLDER until a human composer and a sean-nós
singer join (M, 2026-12-18).

## What M asked for

"An OST for the game, a similar vibe to that of Elden Ring." We take the *vibe*,
described below as principles, and write everything ourselves for Dorcha's Irish
setting. Nothing is copied or imitated note for note (see README, rules).

## References and the qualities we match

1. **The vibe M named (Elden Ring's score), as principles only:**
   - *Faded grandeur and sorrow.* Music sounds like a great age that has already
     ended. Majesty, but grieving. Slow tempos, minor and modal harmony, long
     phrases that resolve late or not at all.
   - *Silence as the default in the wild.* Out in the open the world is mostly
     scored by wind, water and footsteps. Music is rare there, so when it comes it
     means something.
   - *Small and intimate at rest.* Places of safety get a soft solo voice (one
     instrument, close and dry), never a full band.
   - *Overwhelming at the boss.* Each boss gets full orchestra and a large choir,
     its own theme, and a second phase where the theme returns transformed (faster,
     higher, more voices) when the boss changes.
   - *Leitmotifs.* Important figures and places have short themes that come back
     in other cues, so the score tells the story without words.
   - *Choir as a texture.* Voices sing in an old language, more sound than
     lyric.
2. **Our own approved direction** ([visceral combat, sound and music](https://claude.ai/artifact/2QK6WcvYMtAASD1NYJE7QB), M
   2026-12-18): dark Irish lament, never a jig; zone based music with unique
   boss music per boss zone; adaptive states Town / Exploration / Tension /
   Combat / Aftermath / Boss / Death; themes for the Ember, the Sluagh and Iseult.
3. **Genre principle (ARPGs):** in a game of constant fighting, music that never
   stops becomes noise. Holding back the big sound for bosses keeps it special.

## Palette (recommended blend, pending M)

| Role | Instruments | Used for |
|---|---|---|
| Core | Low strings, horns, low brass, timpani and frame drums, mixed choir | Bosses, Tension, act openings |
| Irish colour | Concert harp, low whistle, uilleann-pipe drones, bodhrán, fiddle | Towns, Exploration motifs, laments |
| Voice | Solo sean-nós voice (keening, wordless or Old Irish text by Story) | Main theme, Iseult's theme, Death |
| Texture | Drones, bowed metal, distant bells, breath noise | Tension, Sluagh cues |

The choir sings original texts in Old or Modern Irish written by Story, or
wordless vowels. No Latin pastiche.

## How the music behaves

| State | What plays | Notes |
|---|---|---|
| Exploration | Ambience only most of the time; a short sparse motif (harp or whistle over a drone) on entering a zone, at landmarks and at waypoints | Silence is part of the score |
| Town | One gentle solo theme per town (harp, fiddle or voice) | Each act's town has its own |
| Tension | Low drone and pulse when elite mobs are near | Fades in over 2 s |
| Combat (normal mobs) | Proposed change: drums and low strings layer only, no melody, no choir | Keeps full orchestra for bosses |
| Boss | Full orchestra and choir; phase 2 brings the theme back transformed | Unique per boss zone |
| Aftermath | 4-8 s solo resolve after a boss or a big fight | |
| Death | Solo voice, unaccompanied, one phrase | |

Layers are stems at a fixed tempo in `AudioStreamSynchronized`; state changes go
through `AudioStreamInteractive` transitions on bar lines.

## Themes to write first

1. **Main theme ("The Ember")**: the hero's motif, heard on the title screen,
   at waypoints and woven into each boss victory.
2. **Act 1 boss theme** (the first boss zone), with a phase 2 variation.
3. **Act 1 town theme** (Ballywrack).
4. **Exploration motif set for Act 1** (3 short cues).

Zone and act music beyond Act 1 stays on hold under the studio priority order
until M says so; the main theme and the boss template come first because they
set the sound of the whole game.

## How placeholders are made

- Sample sources: **VSCO 2 Community Edition** and **Versilian Community Sample
  Library (VCSL)**, both CC0 (https://versilian-studios.com/vsco-community/,
  https://github.com/sgossner/VCSL), played from SFZ in the cloud and mixed to
  -23 LUFS stems. Voice and choir are placeholders until the singer joins.
- Each cue ships with intent notes (key, tempo, motif, what it should feel like)
  so the human composer can replace it cleanly.
- Evidence per PR: the cue rendered over a game-camera capture of its zone or
  boss, plus loudness numbers, in the project files under `audio/music/`.
