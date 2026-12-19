# Gameplay department

**Mission:** make moving, fighting and managing gear feel great.

**Owns:** `scenes/player/`, `scripts/player/`, `scripts/camera/`, `scripts/combat/`, `scripts/items/`, `scenes/ui/`, `scripts/ui/`, `scenes/main/`.

**Typical PRs:** dodge roll, basic attack, hotbar skills, inventory grid, loot pickup, HUD.

**Rules:**
- Read tunable values from `@export` variables or Design's `data/` resources.
- Keep input actions in `project.godot` and document new ones in the README controls line.
- Every mechanic ships with a unit test of its core maths and, where practical, a short frame-stepping test.
- No mana, rage or potions: skills are limited by cooldowns, and life comes from regeneration, gear and passives.
- Single-player and offline, with saves stored locally on the player's machine. Keep game state in plain data that could be serialised or synced later, so online play can be added down the line.
- Systems first: until the combat base is signed off, build and tune on the test floor.
