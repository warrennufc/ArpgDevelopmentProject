# Bone map: 100STYLE (Xsens, 28 joints) to the Emberfall humanoid

Used by `tools/animation/retarget_bvh.py`. 100STYLE is CC BY 4.0: credit "The 100STYLE Dataset - Ian Mason".

| Emberfall | 100STYLE | How |
| --- | --- | --- |
| Hips | Hips | Idle-calibrated rotation; height scaled by leg length; forward travel removed |
| Spine | Chest | Idle-calibrated |
| Chest | Chest2 | Idle-calibrated |
| UpperChest | Chest4 | Idle-calibrated (Chest3 folds into Chest4's world rotation) |
| Neck | Neck | Idle-calibrated |
| Head | Head | Idle-calibrated |
| Left/RightShoulder | Left/RightCollar | T-pose direction match |
| Left/RightUpperArm | Left/RightShoulder | T-pose direction match |
| Left/RightLowerArm | Left/RightElbow | T-pose direction match |
| Left/RightHand | Left/RightWrist | T-pose direction match |
| Left/RightUpperLeg | Left/RightHip | T-pose direction match |
| Left/RightLowerLeg | Left/RightKnee | T-pose direction match |
| Left/RightFoot | Left/RightAnkle | T-pose direction match |
| Left/RightToes | Left/RightToe | T-pose direction match |

Fingers, jaw, eyes, cloth bones and `Root` are not in 100STYLE. Fingers keep the grip from the body's own run so weapons stay in the fist; cloth bones are simulated in game.

**Why idle calibration for the trunk:** the Xsens rest skeleton has a straight vertical neck and head, but the real actor's neck leans forward. Matching the rest poses directly made our Warrior run looking at the floor. Instead, the actor's averaged standing idle (`Neutral_ID.bvh`, frames 800 to 1400) is treated as our body's rest pose.

**Capture volume:** 100STYLE runs loop in a small space, so even the straightest second of running curves a little. The script picks the cleanest single cycle and removes the constant sideways lean.
