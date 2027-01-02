# Climate effects on characters

Status: breath BUILT (PR for thread "Game Design - Add cold breath and climate effects"); everything else PROPOSED until M decides.

M, 2026-12-20: "If the environment is cold, you can see breath coming out of the character's mouth and nose if they're breathing." And: every zone gets a hidden layer that says what kind of zone it is (cold, warm), which sets how the character's breath behaves there.

## The hidden climate layer

- `ClimateProfile` (`scripts/climate/climate_profile.gd`, data in `data/climate/`): temperature in C, relative humidity, wind (m/s), and the zone's reactive weather tag (`frost`, `rain`, `fog`, `none`). Players never see it. The debug HUD shows it for testing.
- `ClimateZone` (`scripts/climate/climate_zone.gd`): put one with no shapes in every zone for its base climate. Add more with Box or Sphere `CollisionShape3D` children for pockets (an ice cave, a hot spring, the warmth around a fire) and a higher `priority`. It is a plain point test: no physics, no rendering.
- `ClimateZone.profile_at(tree, point)` is the one lookup every effect uses.
- Weather can swap a zone's `profile` at runtime; `profile_changed` fires and effects fade over about 1.2 s.
- Looks and sound only (M, 2026-12-20): climate never changes damage, status effects or speed.

### Proposed climate per act (PROPOSED, World is on hold)

| Profile | Temp | Humidity | Weather | Breath shown |
| --- | --- | --- | --- | --- |
| `cold_coast` (Act 1 beach) | 5 C | 0.85 | rain | 81% |
| `frost` (Act 2 mountains) | -6 C | 0.70 | frost | 100% |
| `cave` (Act 2 caves) | 3 C | 0.95 | none | 100% |
| `humid_heat` (Act 3 jungle) | 29 C | 0.90 | none | 0% |
| `ruined_city` (Act 4) | 7 C | 0.70 | fog | 31% |
| `temperate` (test floor) | 14 C | 0.60 | none | 0% |

## Breath (built)

- Real breath condenses below roughly 7-10 C and sooner in damp air. Rule: threshold = 4 C + 8 C x humidity; full strength 8 C below that, smoothstep in between.
- `BreathCycle` is the breathing clock: 14 breaths/min at rest through the nose, up to 42/min when spent, through the mouth above exertion 0.45 (back to the nose below 0.32). Exertion climbs toward the running effort (0.5) in about 2.5 s and recovers in about 7 s, so breathing stays fast after a run or a fight. Attacks and dodges add bursts with `BreathEmitter.add_exertion()`. Out-breath is 58% of a resting breath, 50% when spent.
- `BreathEmitter` sits at the nose tip on a `BoneAttachment3D` on the `Head` bone (on the stand-in capsule, a fixed point). Nose breath leaves through both nostrils 50 degrees down; mouth breath leaves 14 degrees down, faster and bigger. Puffs stay in world space, slow into the air, drift on the zone wind and rise a little. One MultiMesh draw call, at most 96 puffs.
- Look: `assets/shaders/breath_puff.gdshader`, a soft cloud with brush-broken edges and three soft tone bands, cold grey-blue (never orange), lighter on top.
- Sync: `BreathEmitter.cycle.phase` and `chest_fill()` are there for a mocap breathing layer on the chest, so chest and cloud move together.

## Next climate effects (PROPOSED, not built)

1. **Wet hair and cloth in rain**: darker, glossier hair cards and rags, heavier cloth spring settings so the shirt clings, drips off the hem and beard for a while after leaving the rain. Act 1 coast (`rain`).
2. **Frost on gear and hair**: a painted rime layer that creeps over metal edges, beard and eyebrows over about 30 s in `frost`, and thaws near fires.
3. **Shivering and posture**: a mocap cold idle (arms in, shoulders up) chosen instead of the sway in freezing pockets when the hero stands still.
4. **Footprints and ground reaction**: prints in snow and wet sand that fade, splashes in puddles.
5. **Heat shimmer and sweat**: faint skin sheen and slower, heavier breathing (seen, not heard) in `humid_heat`, no breath cloud.
6. **Wind on cloth and hair**: the zone `wind` feeds the cloth rig as a constant force.
