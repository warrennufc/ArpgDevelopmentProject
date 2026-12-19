# Inspiration

**Mission:** feed the Art team a steady stream of AI-generated concept art that fits Emberfall, so mock-ups, TRELLIS 3D bases and repaints start from strong pictures instead of a blank page.

**Owns:** `docs/art/inspiration/` (prompt packs, generated concept images, notes) and the `dept:inspiration` label.

**Runs:** daily at 13:29 Copenhagen, between Art runs, so Art picks up each pack on its next run.

**Each run produces one prompt pack** for whatever the game needs next, chosen in this order:
1. An open `dept:art` issue or Art PR that asks for reference (a mob, a piece of gear, a prop, a zone mood).
2. The next asset waiting for a TRELLIS 3D base (the Art department's TRELLIS batch briefs), so 3D generation has clean concept sheets to work from.
3. Otherwise, the next uncovered subject from Story and Design: a class kit, an Act 1 mob family, a town, a boss, a skill's VFX.

A pack is a folder `docs/art/inspiration/YYYY-MM-DD-<subject>/` with `prompts.json` (format in [docs/art/inspiration/README.md](../art/inspiration/README.md)), a short `notes.md` saying what it is for and how it follows the art direction, and the generated images once rendered.

**Where the images come from:** the pack is rendered by an open-source image model. Until M picks otherwise, packs are rendered on M's PC with FLUX.1 schnell (Apache 2.0, the same local model the TRELLIS pipeline uses for concept images; SDXL also works) by `tools/art/inspiration/render.py`, whenever the PC is on. If a cloud image service key is added to the environment later, the agent renders the pack itself in the same run.

**Rules:**
- Follow the art direction in `docs/art/` and M's decisions: stylised painterly, grim cold grey-blue dusk, Irish/Celtic 1300-1600 setting (Dorcha), orange only for the player's ember, fire and beacons, hostile green and telegraph red reserved. One universal body with gear rigged on; Warrior, Ranger and Mage kits.
- Original only. Never name a living artist, a studio or another game in a prompt, and never ask for a copy of existing art or characters. Describe the look in our own words.
- Inspiration is reference, not final art. Images are concept sheets that Art repaints and turns into models; they are never shipped in the game.
- Keep images light: JPEG, 1024 px on the long side, at most eight per pack.
- Keep one open inspiration PR and add each day's pack to it; open a new one only after M merges it or it is a week old. Never more than two open.
- Record the model, seed and licence of every image in the pack's `prompts.json` so it can be reproduced.
