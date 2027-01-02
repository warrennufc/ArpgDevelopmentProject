# Emberfall (working title)

An isometric, top-down action RPG that grows into an open-world survival game, with a linear main story that ends at a final boss. Built in **Godot 4.8** with **GDScript**, developed by AI department agents through pull requests and overseen by M.

![Prototype scene](docs/images/prototype.png)

## Status

Milestone 0, groundwork. The prototype has an isometric camera that follows a player you can move, placeholder props, and a life pool with regeneration shown in a debug readout. Everything visual is a placeholder.

## Getting started

1. Install [Godot 4.8](https://godotengine.org/download) (standard build, not .NET).
2. Clone this repository and open `project.godot` in Godot.
3. Press **F5** to run the main scene.

**Controls:** both schemes attack with the left mouse button and dodge with Space (3 s cooldown). F (input action `pick_up`) takes the nearest item within 2 m, held one after another; gold comes by itself; Alt shows the poor items the floor hides.

- *WASD and mouse aim:* WASD or arrow keys move, the hero faces the cursor, left click or hold swings at it. A click on the label of an item within 2 m takes it. Space dodges the way you move, or to the cursor when standing.
- *Click to move:* left click or hold on the ground walks there; on an enemy the hero walks into reach and swings. A click on an item's label walks there and takes it. Space dodges to the cursor.
- *Windows:* I the hero and his bag, K the skill trees, Tab or M the map, Escape closes ([spec 0013](docs/design/specs/0013-the-interface.md)). Ctrl and click on an item in the bag, or dragging it out, drops it. He starts with a bag of sample items.
- *Prototype keys, until there are class and settings screens (#21):* F5 swaps the two schemes; 1, 2 and 3 pick the Warrior's Leap, the Ranger's Dash and the Mage's Blink; 4, 5 and 6 put out one, three or seven chasers; 9 changes the hero between man and woman (#249).

The camera is fixed: no zoom or rotation.

## Running the tests

```bash
GODOT=/path/to/godot tools/ci/run_tests.sh
```

This imports the project, runs every test in `tests/unit/` headlessly, then runs the main scene for 300 frames and fails on any script error. CI runs the same script plus `gdlint` and `gdformat --check` on every pull request.

## Project layout

| Path | What lives there | Owning department |
| --- | --- | --- |
| `scenes/main/` | Entry scene that wires the world together | Gameplay |
| `scenes/player/`, `scripts/player/` | Player character and controls | Gameplay |
| `scripts/camera/` | Isometric camera rig | Gameplay |
| `scenes/ui/`, `scripts/ui/` | HUD and menus | Gameplay |
| `scenes/world/`, `scripts/world/` | Zones, instances, waypoints, map and minimap, props | World & Levels |
| `scripts/survival/` | Light and darkness, food buffs, campfires, exploration crafting (coming) | World & Levels |
| `scripts/combat/`, `scripts/items/` | Health, combat, skills, loot, inventory | Gameplay |
| `data/` | Items, recipes, enemies as `.tres` resources | Design |
| `story/` | Quests, dialogue, lore (coming) | Story |
| `assets/models/`, `assets/textures/`, `assets/fonts/` | Models, textures, fonts | Art |
| `assets/audio/`, `scripts/audio/` | Sound effects, music, audio buses | Audio |
| `tests/` | Test runner and unit tests | QA & Build |
| `tools/ci/`, `tools/git-hooks/`, `.github/` | CI scripts, the security scan and pre-commit hook, workflows | QA & Build |
| `docs/` | Design notes, department charters, images | Design |

## How work happens

All changes arrive as pull requests from eight AI agents (Producer, Design, Story, Gameplay, World & Levels, Art, Audio, QA & Build) and are merged only by M. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a PR. Department charters live in [docs/departments/](docs/departments/), and the operating model in [docs/production/README.md](docs/production/README.md).

The game design document is kept as a living doc; see [docs/design/README.md](docs/design/README.md).

## Originality

Emberfall borrows genre mechanics, never another game's content. No names, characters, art, music, text or level layouts from existing games.
