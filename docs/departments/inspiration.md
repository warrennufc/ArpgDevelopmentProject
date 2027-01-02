# Inspiration

**Mission:** feed the Art team (and Story and Design) a steady stream of concept art and storyboard frames that fit Emberfall, so mock-ups, models and scenes start from strong pictures instead of a blank page.

**Owns:** `docs/art/inspiration/` (briefs, drawings and rendered images) and the `dept:inspiration` label.

**Runs:** switched off for now (M, December 2026). When on, once a day between Art runs, so Art picks up each pack on its next run.

**How the images are made:** as lifelike as possible (M, 2026-12-19). Claude writes a prompt-style brief, then builds the scene in **Blender** (free, installed with `pip install bpy`, runs headless in the cloud) and renders it photoreal with **Cycles**: real ocean-wave simulation, displaced terrain, instanced reeds and grass, volumetric mist and fog, physically based materials, overcast sky lighting. Rain, grain and the final grade are added by `tools/art/inspiration/blender/post.py`. Each pack keeps its scene script next to the image so it can be re-rendered or reused. For quick thumbnails or colour keys, SVG or HTML canvas via `tools/art/inspiration/render.cjs` is still fine. No image service, paid or free, is called.

**Separate from the game (M, 2026-12-19):** concept art is standalone illustration, not a game screenshot. Never frame it from the game's isometric camera, never add HUD or game framing, and never render it in Godot or reuse the game's own model pipeline; Blender here is a standalone illustration tool with its own scenes. Choose whatever angle and composition sells the idea best (eye level, low and looming, wide vista, close detail). Art then translates the ideas into the game.

**Grounded in the real place (M, 2026-12-19):** before drawing, read the act's file in [docs/art/inspiration/reference/](../art/inspiration/reference/README.md) (Ireland 1300-1600) and use its phrasing in the briefs. Research anything not covered and add it, with source links, in the same PR.

**Each run produces one pack** for whatever the game needs next, chosen in this order:
1. An open `dept:art` issue or Art PR that asks for reference (a mob, a piece of gear, a prop, a zone mood).
2. The next storyboard beat of the story (the Stranger washing ashore, the first Sluagh fight, the first holy well, each act's town and boss), so Story and Art share one picture of each moment.
3. Otherwise, the next uncovered subject from Story and Design: a class kit, an Act 1 mob family, a town, a skill's VFX, a lighting mood.

A pack is a folder `docs/art/inspiration/YYYY-MM-DD-<subject>/` with `notes.md` (the brief for each image, written like an image prompt, plus what it is for and how it follows the art direction), the drawing sources (`NN_<name>.svg` or `.html`) and the rendered `NN_<name>.jpg`. Format in [docs/art/inspiration/README.md](../art/inspiration/README.md).

**Rules:**
- Follow the art direction in `docs/art/` and M's decisions: stylised painterly, grim cold grey-blue dusk, Irish/Celtic 1300-1600 setting (Dorcha), orange only for the player's ember, fire and beacons, hostile green and telegraph red reserved. One universal body with gear rigged on; Warrior, Ranger and Mage kits.
- Original only. Never copy existing art, characters or another game's look.
- Inspiration is reference, not final art: storyboards, mood frames, silhouettes and colour keys that Art builds on. Nothing here ships in the game.
- No game camera, HUD or engine renders in inspiration images.
- Look at every rendered image before committing it, and redraw anything that reads badly at a glance.
- One to three images per pack (photoreal renders take minutes each on the cloud CPU); JPEG, 1600 px wide at most.
- Keep one open inspiration PR and add each day's pack to it; open a new one only after M merges it or it is a week old. Never more than two open.
