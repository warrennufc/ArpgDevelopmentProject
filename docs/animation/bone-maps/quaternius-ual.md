# Bone map: Quaternius Universal Animation Library 1 and 2 to the Emberfall humanoid

Both libraries share one T-pose skeleton facing -Y (same joint positions); only the names differ. Maps live in `tools/animation/retarget.py` (`map_ual1`, `map_ual2`). CC0.

| Emberfall | UAL 1 (rigify names) | UAL 2 (Unreal names) |
| --- | --- | --- |
| Hips, Spine, Chest, UpperChest | DEF-hips, DEF-spine.001/.002/.003 | pelvis, spine_01/02/03 |
| Neck, Head | DEF-neck, DEF-head | neck_01, Head |
| Shoulder, UpperArm, LowerArm, Hand | DEF-shoulder, DEF-upper_arm, DEF-forearm, DEF-hand (.L/.R) | clavicle, upperarm, lowerarm, hand (_l/_r) |
| UpperLeg, LowerLeg, Foot, Toes | DEF-thigh, DEF-shin, DEF-foot, DEF-toe | thigh, calf, foot, ball |
| Fingers (Index, Middle, Ring, Little, Thumb x3) | DEF-f_index/f_middle/f_ring/f_pinky/thumb .01-.03 | index/middle/ring/pinky/thumb _01-_03 |

The trunk keeps our own rest pose; limbs and fingers match the source T-pose by bone direction first. Root motion in `_RM` clips and sword lunges stays on the hips for now (Gameplay can move it to `Root`).
