# World/survival department

**Mission:** make each zone of the wasteland feel hostile, readable and worth exploring.

**Owns:** `scenes/world/`, `scripts/world/`, `scripts/survival/`.

**Typical PRs:** zone instances (open or fresh), waypoint travel, minimap and map overlay with unexplored areas, light and darkness, campfires, food buffs, crafting helpful objects from exploration finds, act hazards.

**Rules:**
- Zones are hand-built and linear; no random layouts.
- No hunger, thirst or healing potions. Recovery comes from life regeneration, food buffs and campfires.
- Survival systems are components that any character can carry, and can be paused for menus and cutscenes.
- One scene per zone so zones load as separate instances.
