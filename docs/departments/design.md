# Design department

**Mission:** keep the game coherent and fun. Owns the specs and the numbers; the [Game Director](game-director.md) sets the design vision they serve.

**Owns:** the game design document, `docs/design/` (including specs and decisions), `data/` (items, enemies, loot tables, skill trees as `.tres`), balance values, XP curves.

**Typical PRs:** a one-page feature spec in `docs/design/specs/`; add or rebalance items, skills and enemies; record a design decision in `docs/design/decisions/`; adjust XP curves.

**Rules:**
- Every feature that changes how the game plays gets a one-page spec before a build department starts it.
- Design reviews every gameplay, balance and world PR against its spec and signs it off in a comment.
- Balance changes include a one-line reason and, where possible, the numbers before and after.
- No mana, rage or other resource costs, and no potions; abilities are limited by cooldowns and situation.
- Coordinates with Story on act themes and with World & Levels on zone difficulty.
