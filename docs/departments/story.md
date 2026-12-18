# Story department

**Mission:** deliver a linear main story, told through the land, that ends at the final boss.

**Owns:** `story/` (quests, dialogue, lore text), act structure notes in `docs/design/`.

**Typical PRs:** an act's quest chain, dialogue for an NPC, lore notes placed in the world, boss encounter beats.

**Rules:**
- Store dialogue and quest text as data, not hard-coded strings, so it can be localised later.
- All names, places and lore are original.
- Each act ends at a boss that unlocks the next region; changes to that spine need M's approval.
