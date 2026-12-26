# Sound effect loudness targets

Every sound effect take is normalised to a loudness target, not to a peak. The
measure is the loudest 100 ms window (25 ms hop) of the signal after ITU-R
BS.1770 K-weighting, in LUFS. A sound shorter than 100 ms counts as padded
with silence.

Why 100 ms and not the 400 ms BS.1770 momentary window: hearing integrates a
short sound over roughly 100 to 200 ms. A 400 ms window rates a 60 ms click
about 8 dB quieter than a held tone at the same level, so short sounds (clicks,
grunts, hits) would be normalised too loud. 100 ms is a closer match for game
sound effects. It is still a meter, not an ear: the levels need a listening
check in game (see "Still to check").

The targets live in `SfxLibrary.LOUDNESS_LUFS` (`scripts/audio/sfx_library.gd`)
and `LOUDNESS_LUFS` in `tools/audio/synth_placeholder_sfx.py`, which must
match. `tests/unit/test_sfx_library.gd` measures every take and fails if one is
more than 0.5 dB off its target. It also checks that hits and the enemy wind-up
sit at least 2 dB above swings, dodges, hero efforts and UI.

## Order

Impact comes from sound, flinch and flash (0 ms hit-stop, M 2026-12-18), so the
hero's hits lead and enemy tells sit level with them, so a wind-up is never
masked by the hero's own swing.

| Group | Keys | LUFS (100 ms) |
| --- | --- | --- |
| Hits (base layer) | `hit_heavy` / `hit_medium` / `hit_light` | -14 / -14.5 / -15 |
| Hit layers on top | `hit_kill` / `hit_crit` | -14 / -15 |
| Enemy tells and hits | `chaser_windup`, `chaser_hit`, `dummy_hit` | -15 |
| Enemy voice | `chaser_spot`, `chaser_death` | -17 |
| Hero efforts | `hero_pain` / `hero_grunt` / `hero_breath` | -17 / -18 / -24 |
| Swings and dodges | `axe_swing`, `bow_release`, `staff_cast`, `dodge_dash`, `dodge_blink` / `dodge_leap` | -18 / -17 |
| Interface | `ui_click` / `ui_hover` | -22 / -26 |

Hit weight comes from pitch and tail length (heavier = lower thud, longer
tail), not only from level, which is why the three hit weights are close.

Takes peak at or below -1 dBFS. Hits, enemy hits and hero efforts get a soft
tanh saturation (drive 1.5 to 2) on their body only; the first 6 ms stay clean
so the attack keeps its snap. Layered hits can sum above 0 dBFS; the Master
limiter (-0.5 dB ceiling, PR #39) catches that in game.

## Still to check

- Listen in game through the bus layout once `HitAudio` is wired to
  `HitFeedback`, and against the music once test-floor music is unparked.
- Sync to animation events (#58) once Gameplay's AnimationTree hookup exists.
