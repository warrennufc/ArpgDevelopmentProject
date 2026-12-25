# Drowned Strand: look

How the zone's water, weather, light and grade are built. Layout, route, packs and markers are in [plan.md](plan.md); nothing here changes them.

## Who owns what

`dress_coast.gd` calls three look scripts while `build_zone.gd` builds the zone. Each finds what it needs by landmark, pool name or a lamp's `why`, so a new layout only needs a rebuild.

| Script (`tools/world/levels/`) | Owns |
| --- | --- |
| `coast_water.gd` | Sea and channel surfaces, the swash film on the sand, the skirt and land apron past the bounds, mist sheets |
| `coast_weather.gd` | Rain, splashes on ground and water, spray |
| `coast_light.gd` | Sky, fog, grade, lamps, flames, halos, embers, smoke, grass tint |
| `coast_contact.gd` | Soft shade under props |

Shaders are in `assets/shaders/world/`: `sea_water`, `coast_ground`, `coast_mist`, `coast_rain`, `coast_splash`, `fire_flame`, `fire_glow`, `contact_shade` and the shared `coast_common.gdshaderinc`.

**After a layout change or a merge conflict in `scenes/zones/act1/drowned_strand*`:** do not merge the scene by hand. Take either side and rebuild with the command in [the levels README](../../README.md#building-a-zone).

## Things worth knowing

- **Reflections.** Engine SSR finds almost nothing under the orthographic game camera, so it is off here. The water shader walks its own short mirrored ray (at most 12 depth reads). `VIEW` also fans out from the camera's centre when orthographic; use `eye_dir()`.
- **Every lamp has a visible source.** `coast_light.gd` moves each layout lamp onto the flame, ember or lantern its `why` names, and warns at build time if none matches. The one exception is `SkyFill`, a weak shadowless sky light that keeps form on characters.
- **Contact shade.** SSAO is faint at this camera, so small shade quads ground the props.
- **Flicker** is one looping animation, not a script.
- **Colour.** Orange is only fire and ember, the one green is the Herald's witch-light, shadows are navy and never pure black.

## Budget

Estimated from the code, NOT measured on a GPU (the cloud has none): about 3 to 4 ms at 1080p on an RTX 2060. The water's reflection march and the overlapping mist sheets cost most. Limits kept by `tests/unit/test_drowned_strand_look.gd`: two shadowed lamps in the zone, 1,500 particles per emitter, every emitter culled by its 40 m chunk.
