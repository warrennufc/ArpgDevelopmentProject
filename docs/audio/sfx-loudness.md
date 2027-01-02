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
| Hero efforts | `hero_pain` / `hero_grunt` | -17 / -18 |
| Swings and dodges | `axe_swing`, `bow_release`, `staff_cast`, `dodge_dash`, `dodge_blink` / `dodge_leap` | -18 / -17 |
| Interface | `ui_click` / `ui_hover` | -22 / -26 |

Hit weight comes from pitch and tail length (heavier = lower thud, longer
tail), not only from level, which is why the three hit weights are close.

Takes peak at or below -1 dBFS. Hits, enemy hits and hero efforts get a soft
tanh saturation (drive 1.5 to 2) on their body only; the first 6 ms stay clean
so the attack keeps its snap. Layered hits can sum above 0 dBFS; the Master
limiter (-0.5 dB ceiling, PR #39) catches that in game.

Since 2026-12-27 voices start at full level instead of fading in over 12 ms. Seven
crabs striking at once with an axe hit every 0.83 s now peak at +0.7 dBFS before the
limiter (-0.4 before the change) at the same average level, within 0.2 dB.

## Combat set, fired from animation

The takes in `assets/audio/combat/` have their targets in
`data/audio/combat_sfx.json` (one row per key), measured the same way and checked
by `tests/unit/test_combat_sfx.gd`.

| Group | LUFS (100 ms) | Bus |
| --- | --- | --- |
| `impact_*` (sparth / axe and targe / skean, arrow, wand bolt; the staff bolt is -14.5) | -14 / -14.5 / -15 | Combat |
| `burst_physical` / `hero_blocked` / `hit_crit` / `hero_dodged` | -14 / -15 / -15.5 / -20 | Combat |
| `whoosh_staff`, `cast_staff` / `staff_hum` | -18 / -23 | Combat |
| `dodge_*` (leap land / starts / dash settle) | -17 / -18 / -22 | Combat |
| `whoosh_*` (sparth / axe / targe / skean), `cast_wand`, `bow_release` | -17.5 / -18.5 / -19.5 / -20, -18.5, -18 | Combat |
| `hero_*_death` / `_stagger` / `_flinch` | -16.5 / -17 / -18 | Voice |
| `hero_*_strike`, `hero_*_dodge` | -20 | Voice |
| `land_*`, `body_fall` | -19, -18 | World, Combat |
| `foot_*_run` / `foot_*_walk` / `scuff_*` | -21 / -24 / -25 | World (3 dB down); the hero's play 6 dB lower still, 16 dB near an enemy |
| `cloth_rags_burst` / `_run` / `_walk` | -25 / -33 / -36 | Combat |
| `gear_leather_burst` / `_run` / `_walk` | -25 / -31 / -34 | Combat |
| `gear_mail_burst` / `_run` / `_walk` | -25.5 / -31 / -33.5 | Combat |
| `mob_*_blow` | -13 | Combat |
| `mob_*_tell` | -16.5 | Combat |
| `mob_*_fall` (uisce / crab) | -14.5 / -15.5 | Combat |
| `mob_*_stagger`, `_flinch`, `_death`, `_burst` | -16 / -16.5 / -17 / -17 | Combat |
| `mob_*_hurt`, `mob_*_spot` (crab / uisce) | -18 / -20, -18 / -19 | Combat |
| `mob_oarsman_blow` / `_death` / `_tell` | -14.5 / -16 / -16.5 | Combat |
| `mob_oarsman_spot`, `_hurt` / `_miss` | -19 / -21 | Combat |
| `mob_oarsman_fall` / `_crumble` | -18 / -25 | Combat |
| `mob_uisce_step_*` (hard / soft), `mob_uisce_gear` | -20 / -21, -28 | World |
| `mob_crab_step_*` (hard / soft), `mob_crab_gear` | -25 / -26, -31 | World |

Swings, hits and dodges vary by 1 dB per play instead of the house 2 dB, so chance
never lifts a swing over a hit.

The hero's own voice stays under what causes it: 2.5 dB or more under every hit and
at least 3.5 dB under a creature's blow, take against take. In the mix a death cry is
2.5 to 3 dB under the crab's blow that kills (measured 2026-12-31). An effort is over before its blow lands, so
it never covers the hit.

Armour colours what moves it and never leads it: 5 to 10 dB under his steps at a run, about
14 dB under a swing's whoosh and 7 dB under his fall. The foot owns the first 40 ms of a step; the armour is heard in
the gap after it. Worn all game, it adds 0.3 to 0.5 dB to the average (measured
2026-12-28 in the game's mix, on grass, no enemies).

A creature's blow is the loudest thing it does and leads its own tell by 3.5 dB.
The chaser is a small enemy, so its blow is 1.5 dB under theirs and leads its tell by
2 dB; a miss is 6.5 dB under a blow, so the ear knows which it was.
Its hurt sounds sit 4 to 6 dB under the hero's hit, because they always play on top
of one. Crab steps are quiet one by one because about 17 land each second.

Warnings may use 8 voices at once instead of 4, so a pack never silences its own.
Measured before the limiter with seven creatures attacking 0.1 s apart every
2.15 s: the peak stays at -4.2 dBFS (crab) and -4.8 dBFS (Each-uisce), and the
average level rises 0.6 and 0.8 dB. All seven crabs at once peak at -1.6 dBFS
(2026-12-26, creatures standing still, no music).

The four hit events (#247) always play with something else on the same tick, so each
is set against its partner. The crit's ring is 0.5 to 1.5 dB under every weapon's hit and
sits from 2 kHz up, where the hit is thin. The block is iron and board, over the
attacker's own blow. A dodged blow is a whisk 5 dB or more under any blow that lands
and 1 dB over the chaser's miss. A burst takes the place of the enemy's death cry. A crit or
burst uses 2 voices at most: seven enemies bursting on one tick then peak about as high
before the limiter as seven plain deaths (median 5.4 against 4.2 dB over full scale,
worst 7.1 against 6.7; with 4 voices, measured on an earlier mix, 7.3 and 10.2).

Two bus and distance values changed with this set (audio-mixer review,
2026-12-25). The game camera sits 40 m back, where `HitAudio`'s old 25 m unit size
and 60 m limit cost about 12 dB and made level depend on screen depth. It now loses
about 1 dB. The SFX bus went from 0 to -4 dB, because a simulated fight (8 enemies,
hero at 1.2 attacks per second) then peaked about 6 dB over full scale and leaned
on the Master limiter; it now peaks at +0.2 dB and touches the limiter 4 times in 30 s. Both are still PLACEHOLDER values to set by ear (#103).

One swing through a crowd (2026-12-29). The hero's swing lands on every enemy in its
arc on one tick, usually 4 to 6 of a pack of 8. Each started the weapon's hit and its
own cry at full level: four were 7 dB louder than one (loudest 100 ms) and peaked up
to 1.9 dB over full scale. In three fights of 38 s against a pack kept at 8, measured
before the limiter, the mix went over the limiter's -0.5 dB 26, 24 and 20 times and
peaked at +1.7, +1.5 and +2.7 dBFS. Now each further start of the same sound in a tick
is 4 dB softer and nobody's voice is cut (`HitAudio.play_in_crowd()`): four enemies
are 2.8 dB louder than one, the same three fights never reach the limiter and peak at
-2.0, -1.5 and -2.1 dBFS. The whole fight is 1.6 dB quieter. The 4 dB is PROPOSED,
to set by ear (#103). Recordings and tools: project files `audio/crowd_swing/`.

## Skills and status effects

The 31 sounds `SfxBank` plays for skills and status effects have their targets in
[`data/audio/skill_sfx.json`](../../data/audio/skill_sfx.json), measured the same way
and checked by `tests/unit/test_skill_sfx_levels.gd`. They play on `Combat`, so the
volume setting, the low-life muffle and the music ducking all reach them (#405).

| Role | LUFS (100 ms) |
| --- | --- |
| Hits: Shatter / slam / axe, blast, fire, Overload / bolt / arrow, skean | -13 / -13.5 / -14 / -14.5 / -15 |
| Death to ash, and statuses that hold a body still (Stagger, Freeze, Stun) | -17 |
| Swings, releases and launches | -17.5 to -19 |
| Dodges (Leap's landing / the rest / Blink's leaving, which overlaps its arrival) | -17 / -18 / -21 |
| Marks: Bleed, Chill, Shock, Blind, Wither | -20 |
| Fire loop, then 6 dB down in flight and 8 dB down in Ignite | -20 |
| Drawing the bow, charging the staff | -23 |

They follow the combat set above, so a skill's hit is as loud as a weapon's of the
same weight. A hit leads its own swing or cast by at least 3 dB, and each play varies by 1 dB
at most, so chance never turns that round. Until 2026-12-31 these takes were levelled
by their peak: the axe's swing came out 5 dB louder than its hit, and a Blink 8 dB
louder than it. All levels are PLACEHOLDER until someone listens (#103).

The 15 sounds of the hero's skills are built from CC0 recordings by
`tools/audio/build_skills.py` since 2027-01-02 (#74); statuses and dodges are still
synthesised by `tools/audio/synth_sfx.py`. What tells a light hit from a heavy one is how
low it goes and how long it lasts:

| Hit | Energy under 150 Hz | Time to fall 20 dB | Length of the takes |
| --- | --- | --- | --- |
| Skean | 7 to 12% | 78 to 136 ms | 0.19 to 0.27 s |
| Arrow | 8 to 14% | 77 to 122 ms | 0.23 to 0.33 s |
| Wand or staff bolt | 18 to 23% | 135 to 306 ms | 0.36 to 0.51 s |
| Axe | 33 to 41% | 121 to 184 ms | 0.44 to 0.61 s |
| Blast | 38 to 44% | 192 to 273 ms | 0.60 to 0.82 s |
| Fireball | 33 to 40% | 267 to 359 ms | 0.90 to 1.22 s |
| Slam | 67 to 69% | 266 to 334 ms | 0.98 to 1.32 s |

The synthesised slam had 95% of its energy under 150 Hz and the axe 87%: weight without a
crack. No two takes of a key share a length or their main recording. Impacts start on the
first sample. What swells is loudest where the old takes were, just before the blow or the
shot: the light swing at 99 to 109 ms (96 to 110 before), the heavy one at 218 to 252 ms (210
to 264), the draw at 316 to 346 ms (347 to 373), the staff's hum at 443 to 466 ms (469 to 484).

Takes too spiky for their level under -1 dBFS have their peaks bent: up to 6 dB in the
hits, and in the synthesised Shatter and Overload 3 to 5 dB. Stagger lands on the same tick as the
slam that causes it, so 65 to 500 ms into the slam its 450 to 1900 Hz is turned down for
Stagger's knocks, which lead it there again by about 10 dB (4 dB without).
`fire_loop` is laid out on a ring of 2.55 s: three beds closed by a cross-fade, embers that
wrap around the join. Its 400 ms level moves 1.5 dB in all, as a real fire's does (0.8 dB in
the old one).

One skill on a pack (2027-01-01, #425). Every enemy a skill hit used to start its own
sounds at full level. `SfxBank` now plays one-shots from one shared pool under the crowd
rule above, where everything within 0.1 s is one crowd, because a blast takes some ticks to
cross a pack. Of the fire loop, two burning bodies and two fireballs in flight are heard
at most, each from its own moment of the loop: before, bodies lit together burned in step,
which adds up twice as fast. One-shots also get the pool's distance setting, about 1 dB
down at the game camera, the same as a weapon's hit.

Measured before the limiter: a skill lands on five enemies while a sixth winds up (chaser,
crab or water-horse; hit 0 to 0.4 s into the warning; 24 warnings a row). "Heard" is the
share of the warning that is at least as strong as everything else in two or more
third-octave bands.

| On five enemies | Loudest 100 ms, before / after | Highest peak, before / after | Warning heard (worst), before / after |
| --- | --- | --- | --- |
| Slam with Stagger | -7.1 / -14.2 LUFS | +6.0 / -0.5 dBFS | 77% (60%) / 84% (76%) |
| Blast with Bleed | -8.2 / -15.1 | +6.8 / -0.7 | 83% (71%) / 86% (76%) |
| Fireball with Ignite | -11.6 / -17.3 | +2.1 / -3.5 | 56% (12%) / 77% (58%) |
| Axe swing, unchanged | -17.9 | -2.9 | 82% (72%) |

The least heard of any warning is now 0.28 s, a crab's under a fireball; it was 0.06 s. A
fireball on one enemy leaves 84% (73%). The limits, the 0.1 s and the measure itself are
PROPOSED, and nobody has listened yet (#103). Recordings and tools: project files
`audio/skill_crowd/`.

The same test with the recorded takes (2027-01-02), which reach higher than the
synthesised ones and so cover a little more of a warning:

| On five enemies | Loudest 100 ms | Highest peak | Warning heard (worst) |
| --- | --- | --- | --- |
| Slam with Stagger | -16.7 LUFS | -2.5 dBFS | 77% (56%) |
| Blast with Bleed | -16.9 | -1.4 | 81% (72%) |
| Fireball with Ignite | -18.1 | -3.1 | 76% (54%) |

The least heard is a crab's under a slam or a fireball, 0.26 s.

## Still to check

- Listen in game (#103): the hero's hits reach `HitAudio` from `PlayerAttack`, and
  his steps, cloth, voice and breath follow the clips, so the game can be judged by
  ear now. Nobody has yet.
- Against the music, once test-floor music is unparked.
