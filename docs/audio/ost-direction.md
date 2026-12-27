# Track 1: Original soundtrack (OST)

**Status:** direction from M's asks of 2026-12-21. Instruments: period
instruments from about 1300 to 1600 with human breath in them (M, 07:22 UK). All
music made by agents is PLACEHOLDER until a human composer, period players and a
sean-nós singer join (M, 2026-12-18).

## What M asked for

"An OST for the game, a similar vibe to that of Elden Ring" (07:15), played on
"instruments that are kind of to that era, so from the 1300s, 1600s, something
that has human breath to it", giving an eerie setting "especially when it comes
to just walking around and listening to the ambience and having the OST running
in the background" (07:22). We take the *vibe*,
described below as principles, and write everything ourselves for Dorcha's Irish
setting. Nothing is copied or imitated note for note (see README, rules).

## References and the qualities we match

1. **The vibe M named (Elden Ring's score), as principles only:**
   - *Faded grandeur and sorrow.* Music sounds like a great age that has already
     ended. Majesty, but grieving. Slow tempos, minor and modal harmony, long
     phrases that resolve late or not at all.
   - *Restraint in the wild.* Out in the open the music never crowds the world.
     M wants the OST running in the background while walking, so exploration
     music is a quiet, breathing bed under the ambience (drones, long notes,
     sparse phrases with gaps), not silence and not a busy tune.
   - *Small and intimate at rest.* Places of safety get a soft solo voice (one
     instrument, close and dry), never a full band.
   - *Human breath.* Instruments and voices you can hear breathing, which makes
     the world feel old, lonely and slightly wrong.
   - *Overwhelming at the boss.* Each boss gets a big massed ensemble and a large choir,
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

## Palette: period instruments with breath (M, 2026-12-21)

Everything is played on instruments from roughly 1300-1600, or on voices.
Breath is the point: wind instruments and voices whose airy, breathy tone you can hear (the musician's air, the reed buzz), plus the
bow catching on gut strings. That close, imperfect, human sound over the
wind and sea is what makes walking around eerie.

| Role | Instruments (period) | Used for |
|---|---|---|
| Breath, lead | Recorders (tenor, bass), gemshorn, medieval transverse flute, shawm (low and distant), medieval bagpipe drones | Exploration phrases, laments, the Sluagh |
| Voice | Solo voice (keening, sean-nós style ornament), low male drone, small consort of voices in plainchant and organum-like parallel lines | Main theme, Iseult's theme, Death, waypoints |
| Strings | Wire-strung Gaelic harp (cláirseach), hurdy-gurdy drone, vielle and rebec, viola da gamba (tenor, bass), lute, psaltery | Towns, motifs, Tension (gamba and hurdy-gurdy drones) |
| Brass and drums | Sackbuts, natural horn, tabor, large frame drum, hand bells, a distant tower bell | Bosses, act openings |

Rules:
- Close, dry-ish recording perspective with the musicians' air and mechanical noise kept in
  (no cleaning breaths out). Space comes from the zone's reverb, not the sample.
- Bodhrán and uilleann pipes are later (18th-19th century) than M's window, so
  they are left out; frame drum and medieval bagpipe take their place.
- Bosses: the same period instruments in large numbers (massed voices and
  sackbuts, several drums, gamba consort doubled) for the grand, overwhelming
  sound. Our reading: a low string and choir bed may sit under them for weight,
  as long as the period instruments lead.
- Choir sings original texts in Old or Modern Irish written by Story, or
  wordless vowels. No Latin pastiche.
- Modes rather than modern major/minor (Dorian, Aeolian, Phrygian), open fifths
  and drones, slow free rhythm in exploration.

## How the music behaves

| State | What plays | Notes |
|---|---|---|
| Exploration | A quiet bed always running under the ambience: drone (hurdy-gurdy, gamba, low voice) with sparse breathy phrases (recorder, gemshorn, solo voice) and long gaps; a fuller motif on entering a zone, at landmarks and at waypoints | Sits about 6 LU under the ambience so wind, sea and footsteps stay on top (sketch 1b) |
| Town | One gentle solo theme per town (Gaelic harp, lute, vielle or voice) | Each act's town has its own |
| Tension | Gamba and hurdy-gurdy drone with a slow frame-drum pulse when elite mobs are near | Fades in over 2 s |
| Combat (normal mobs) | Proposed change: frame drum and gamba or hurdy-gurdy drone only, no melody, no choir | Keeps the big sound for bosses |
| Boss | Massed period ensemble and choir; phase 2 brings the theme back transformed | Unique per boss zone |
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

- Sample sources: **Versilian Community Sample Library (VCSL)**, which has
  recorders, folk and early instruments, harp and percussion, and **VSCO 2
  Community Edition** for low strings and brass, both CC0
  (https://github.com/sgossner/VCSL, https://versilian-studios.com/vsco-community/),
  played from SFZ in the cloud and mixed to -23 LUFS stems. Any instrument the CC0
  libraries lack (gemshorn, hurdy-gurdy, sackbut, shawm) is synthesised with
  breath noise as a placeholder and listed in the cue notes. Voices are
  placeholders until the singer and period players join.
- Each cue ships with intent notes (key, tempo, motif, what it should feel like)
  so the human composer can replace it cleanly.
- Evidence per PR: the cue rendered over a game-camera capture of its zone or
  boss, plus loudness numbers, in the project files under `audio/music/`.

## First sketches (2026-12-21, PLACEHOLDER)

Three short original sketches to test the palette, in the project files under
`audio/music/` (source MIDI and the generator script beside them). Rendered with
the FluidR3 General MIDI soundfont (MIT licence), so several instruments are
stand-ins: concert harp for the wire-strung harp, nylon guitar for lute, viola
and cello for vielle and viols, a breathy GM flute for the medieval flute.
Bagpipes and recorder are close to the real thing.

| Sketch | Use | Instruments | Loudness (preview) |
|---|---|---|---|
| 1. Strand at Low Tide (1b with wind and sea) | Exploration | Pipe drone, viol pedal, breathy flute, harp, distant recorder | -16.1 LUFS, LRA 10.5 (1b: 5.2) |
| 2. Ballywrack Hearth | Town | Harp air in 3/4, lute, vielle, viol | -16.1 LUFS, LRA 8.5 |
| 3. The Wrack Mother | Boss | Massed pipes in octaves, frame drums, timpani, low strings, choir; phase 2 a minor third up | -16.1 LUFS, LRA 8.9 |

Previews are at -16 LUFS for listening on a phone (measured with ffmpeg ebur128 on the mp4s); game stems go in at -23.
