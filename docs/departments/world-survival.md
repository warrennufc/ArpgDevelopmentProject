# World & Levels department

**Mission:** make each zone of the wasteland feel hostile, readable and worth exploring.

**Owns:** `scenes/world/`, `scripts/world/`, `scripts/survival/`.

**Typical PRs:** zone instances (open or fresh), waypoint travel, minimap and map overlay with unexplored areas, mob placement and act rosters, towns, light and darkness, campfires, food buffs, crafting helpful objects from exploration finds, act hazards.

**Rules:**
- Zones are hand-built and linear; no random layouts.
- Zone difficulty is fixed: monsters never scale to the player's level, so returning to earlier zones is easier.
- No hunger, thirst or healing potions. Recovery comes from life regeneration, food buffs and campfires.
- Survival systems are components that any character can carry, and can be paused for menus and cutscenes.
- One scene per zone so zones load as separate instances.
- Until the combat base is signed off, work on the test floor and systems, not on act content.
