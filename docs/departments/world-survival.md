# World/survival department

**Mission:** make the open world feel alive and dangerous between fights.

**Owns:** `scenes/world/`, `scripts/world/`, `scripts/survival/`.

**Typical PRs:** day/night cycle, weather, temperature, gathering nodes, crafting stations, base-building grid, biome layout.

**Rules:**
- Survival systems are components (like `SurvivalNeeds`) that any character can carry.
- Every system can be paused or turned off, for menus, cutscenes and difficulty settings.
- Keep world scenes streamable: one scene per region chunk, no single giant scene.
