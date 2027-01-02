# Held weapons, band 2

One common model for every weapon line that had none ([catalogue](../../../design/gear/weapons.md), issue #160). The
two-handed axe has its own script. Everything is drawn from numbers in this folder; no outside asset is used.

| Script | Builds into `assets/models/weapons/` |
| --- | --- |
| `build_warrior.py OUT_DIR` | `woodcutters_axe`, `hide_targe` |
| `build_ranger.py OUT_DIR` | `ash_bow`, `bone_skean` (one model for both hands) |
| `build_mage.py OUT_DIR` | `ash_staff`, `ash_wand`, `horn_lantern` |
| `forge.py` | shared by the three: shapes, paint, sockets, export, the 2,000 triangle limit |

Each takes under a minute and needs `bpy`, `numpy` and `scipy`. Then copy the glb, run `../unpack_textures.py` on it and
import. `tests/unit/test_weapon_models.gd` holds the sizes, sockets and budgets.

**Frame (Godot axes).** The butt is at the origin, the handle runs along +Y and the edge, or whatever leads, looks along +Z,
as on the two-handed axe. The targe's origin is the middle of its board, its face looks along +Z and the hand is towards +Y.
The lantern's is the middle of its base.

**The bow bends** by two blend shapes: for a draw P from 0 to 1, `draw_half` = 1 - |2P - 1| and `draw_full` = max(0, 2P - 1).
The string keeps its length, and the string hand goes P x 48 cm straight back from `grip_off`.

**Seats.** `seats.json` has each weapon's place in its bone's frame (origin and three axes), measured on the soldier in the
approved holds. PLACEHOLDER until Animation wires these models to the holds (#160): nothing in the game gives or shows them yet.

Known faults of the holds with these models, for Animation:

- Shieldmaiden: her fist closes 6 cm short of the targe's bar, and targe, bow, skeans and lantern reach into her body.
- Soldier: the targe's arm strap goes 2 cm into his chest at rest (4 in mail); the staff's foot passes through the hauberk's
  skirt at rest; the lantern tips over in the run; the left skean passes through the right fist in the run.
