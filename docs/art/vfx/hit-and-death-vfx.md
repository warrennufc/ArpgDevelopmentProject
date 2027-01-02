# Hit and death VFX by damage type (mock-up v0.1)

Issue #14. Look target for the hit sparks and Sluagh death reactions that Gameplay and World & Levels will fire from the `hit_landed` signal. Placeholder 2D mock-up only; the in-engine particles come later on the same signals.

![Hit and death VFX sheet](hit_death_vfx_sheet.png)

Regenerate with `python3 docs/art/vfx/make_hit_death_sheet.py` (Pillow only). It also prints the colour-clash table and exits non-zero if any pair falls below the threshold.

## Rules

- **Same frame, no hit-stop.** The spark, flinch, damage number and sound all start on the contact frame (M, 2026-12-18). Sparks last 4 to 6 frames at 60 fps; crits are about 1.5 times bigger and add a gold number.
- **Shape tells the type before colour does**, so the sheet still reads for colour-blind players:
  - Physical: straight white and gold streaks.
  - Fire: thicker orange streaks with a hot cream core.
  - Frost: pale blue triangular shards.
  - Lightning: jagged white-violet forks.
  - Chaos: dark purple bubbles with a lighter rim and a dark core (M: chaos is dark purple, never green).
- **Readable on both floors.** Every effect is checked on the white test floor and on the Long Dusk navy floor. Chaos is the only dark effect, so its lighter rim (`#7C3EB2`) does the work on navy.

## In the game: the axe

Built for the heavy axe blow (spec 0008 has the numbers, M to review). Learned from studying Diablo 3, with nothing taken from it: an effect is larger than life, at full size in two or three frames, points along the blow, and is gone at once.

- **`HitImpact`**: a bent slash along the swing and seven spikes along the blow. White-hot, ember orange, dark red, in 0.15 s. Hardly any of it points back, and it is drawn only just in front of the struck body, so a hero who strikes away from the camera stays in front of it.
- **`HitSpray`**: few big pieces and many small ones, along the blow.
- **Deaths**: thrown in an arc, down in dust, a short slide. An overkill leaves no body, only pieces.

Each is one mesh from a fixed pool: a blow makes no node.

## Sluagh deaths

Three beats each: impact (the hit spark), break (about 0.15 s), aftermath (lingers about 2 s, then fades). Sluagh never bleed red: physical deaths spray black ichor (`#141018`, with an oily `#2B2440` sheen), drop bone chips and lift a few crows. Red blood (`#5E0B12`) is only for living people.

| Type | Break | Aftermath |
| --- | --- | --- |
| Physical | Ichor spray, bone chips | Ichor pool, bones, crows lift off |
| Fire | Body burns orange from the feet | Ash pile, embers drift up |
| Frost | Body freezes pale blue | Shatters into ice shards |
| Lightning | Body chars, arcs crawl over it | Scorch ring, smoking stubs |
| Chaos | Body unravels in purple rings | Dark purple smoke column, stain |

Overkill (damage well past remaining life) uses a bigger burst; the Gore setting Full / Reduced / Off scales ichor and bone, never the spark.

## Melee chaser read test

Placeholder look for the chaser (Story's proposed name: Drowned Oarsman, awaiting M): a hunched, drowned rower with a long oar. The raised oar is the wind-up tell. On the white floor the silhouette alone reads; on the dusk floor the hostile-green eyes and ground ring carry it.

## Colour clash proof

CIEDE2000 distance between colours that must never be confused in a fight. Threshold 12.

| Pair | ΔE00 |
| --- | --- |
| Telegraph red vs Blood | 28.0 |
| Telegraph red vs Sluagh ichor | 45.0 |
| Telegraph red vs Player ember | 24.7 |
| Blood vs Sluagh ichor | 24.2 |
| Chaos purple vs Hostile green | 101.4 |
| Chaos purple vs Lightning violet | 52.7 |
| Chaos purple vs Sluagh ichor | 23.3 |
| Player ember vs Unique amber-gold | 13.8 |

All pass. Player ember vs unique amber-gold is the closest pair; it stays readable because unique drops also carry the tall light beam and the item frame, and ember only ever glows on the player. If it still confuses in playtests, push unique towards a deeper gold.

## Next

- In-engine `GPUParticles3D` versions of the five sparks, driven by the `HitFeedback` feedback table (#24).
- Chaser death with black ichor on the training floor once #12 lands.
- Fold these colours into `docs/art/art-direction.md` (its skill-effects row still says chaos green from before M's call; fix lands with PR #20's branch).
