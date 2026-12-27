"""Keyframe the Alpha combat animations and export one glb per character (script-only Blender).

python animate.py [CLASS] OUT_DIR GAME_ASSET_DIR
  reads  OUT_DIR/base_body.blend, OUT_DIR/<class>_kit.blend (build_body.py OUT 2, build_gear.py OUT <class>)
         and OUT_DIR/<class>_alt.blend (build_weapons.py OUT) for the second weapon setups;
         prefers OUT_DIR/<class>[_alt]_cloth.blend (cloth_bones.py) or _textured.blend (bake_kit.py)
  writes GAME_ASSET_DIR/<class>.glb for warrior, ranger, mage, their *_alt setups and the sluagh

Poses are aimed in armature space (world directions), never raw local
rotations, so they carry over to the detailed body's skeleton through ALIAS.
Character faces -Y, +X is the character's LEFT, Z up.

Every attack is keyed as windup -> contact -> recovery. The contact time of
each action is the moment Godot fires the hit (see data/skills/*.tres); keep
CONTACT below in sync with those files.
"""
import json
import math
import os
import sys

import bpy
from bpy_extras import anim_utils

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mechanics  # noqa: E402
from mathutils import Matrix, Vector


OUT, DEST = sys.argv[-2], sys.argv[-1]

FPS = 60  # sampled at 60 so the game never interpolates linearly across a 33 ms gap
FWD = Vector((0, -1, 0))  # rest-forward; also the haft axis of every held weapon

# old 17-bone name -> detailed body (Godot SkeletonProfileHumanoid) name
ALIAS = {
    "pelvis": "Hips", "spine": "Spine", "chest": "Chest", "neck": "Neck", "head": "Head",
    "upperarm_l": "LeftUpperArm", "forearm_l": "LeftLowerArm", "hand_l": "LeftHand",
    "upperarm_r": "RightUpperArm", "forearm_r": "RightLowerArm", "hand_r": "RightHand",
    "thigh_l": "LeftUpperLeg", "shin_l": "LeftLowerLeg", "foot_l": "LeftFoot",
    "thigh_r": "RightUpperLeg", "shin_r": "RightLowerLeg", "foot_r": "RightFoot",
}
FINGERS = ("Index", "Middle", "Ring", "Little")
ORDER = ["pelvis", "spine", "chest", "neck", "head",
         "upperarm_l", "forearm_l", "hand_l", "upperarm_r", "forearm_r", "hand_r",
         "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]


# ---------------------------------------------------------------- pose maths
def _frame(a, b):
    a = a.normalized()
    b = (b - a * a.dot(b)).normalized()
    return Matrix((a, b, a.cross(b))).transposed()


def bone(arm, name):
    if name in arm.pose.bones:
        return arm.pose.bones[name]
    return arm.pose.bones[ALIAS[name]]


def set_pose(arm, spec):
    """spec: bone -> (y_dir,) or (y_dir, front_dir); '_root': pelvis offset (m).

    y_dir is where the bone points. front_dir is where the bone's rest-forward
    (-Y, also a held weapon's head) should point, which fixes the twist.
    """
    vl = bpy.context.view_layer
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    vl.update()
    root = Vector(spec.get("_root", (0, 0, 0)))
    for bn in ORDER:
        pb = bone(arm, bn)
        entry = spec.get(bn)
        vl.update()
        cur = pb.matrix.copy()
        if entry is None and not (bn == "pelvis" and root.length):
            continue
        rot = cur.to_3x3().normalized()
        if entry is None:
            new = rot
        elif len(entry) > 1:
            rest = arm.data.bones[pb.name].matrix_local.to_3x3().normalized()
            ref = rest.inverted() @ FWD
            new = _frame(Vector(entry[0]), Vector(entry[1])) @ _frame(Vector((0, 1, 0)), ref).inverted()
        else:
            new = rot.col[1].rotation_difference(Vector(entry[0]).normalized()).to_matrix() @ rot
        m = new.to_4x4()
        m.translation = cur.translation + (root if bn == "pelvis" else Vector())
        pb.matrix = m
        if bn == "chest" and "UpperChest" in arm.pose.bones and entry is not None:
            vl.update()
            up = arm.pose.bones["UpperChest"]
            m2 = new.to_4x4()
            m2.translation = up.matrix.translation
            up.matrix = m2
    vl.update()
    for bn, fix in spec.get("_fix", ()):  # grip corrections (see _grip_fix)
        pb = arm.pose.bones[bn]
        m = (pb.matrix.to_3x3() @ fix).to_4x4()
        m.translation = pb.matrix.translation
        pb.matrix = m
        vl.update()
    _curl(arm, spec.get("_grip", {}))


def _curl(arm, grip):
    """grip: side ('Left'/'Right') -> finger curl in radians (fists hold hafts)."""
    for side, curl in grip.items():
        for f in FINGERS:
            for seg in ("Proximal", "Intermediate", "Distal"):
                name = side + f + seg
                if name in arm.pose.bones:
                    arm.pose.bones[name].rotation_quaternion = Matrix.Rotation(curl, 4, "X").to_quaternion()
        for seg in ("Proximal", "Distal"):
            name = side + "Thumb" + seg
            if name in arm.pose.bones:
                arm.pose.bones[name].rotation_quaternion = Matrix.Rotation(curl * 0.45, 4, "X").to_quaternion()
    bpy.context.view_layer.update()


def merge(*specs):
    out = {}
    for s in specs:
        out.update(s)
    return out


# ---------------------------------------------------------------- pose library
# legs
STAND = {"thigh_l": ((0.06, 0, -1),), "thigh_r": ((-0.06, 0, -1),)}
WIDE = {"thigh_l": ((0.25, -0.05, -1),), "shin_l": ((0.1, 0.02, -1),),
        "thigh_r": ((-0.25, 0.05, -1),), "shin_r": ((-0.1, 0.05, -1),), "_root": (0, 0, -0.04)}
LUNGE = {"thigh_l": ((0.2, -0.55, -1),), "shin_l": ((0.05, 0.12, -1),), "foot_l": ((0.15, -1, -0.3),),
         "thigh_r": ((-0.18, 0.5, -1),), "shin_r": ((-0.05, 0.75, -1),), "foot_r": ((-0.2, -1, -0.6),),
         "_root": (0, -0.08, -0.12)}
DEEP = {"thigh_l": ((0.3, -0.9, -0.8),), "shin_l": ((0.05, 0.3, -1),), "foot_l": ((0.15, -1, -0.2),),
        "thigh_r": ((-0.25, 0.7, -1),), "shin_r": ((-0.05, 1.2, -0.6),), "foot_r": ((-0.2, -1, -0.8),),
        "_root": (0, -0.15, -0.3)}
CROUCH = {"thigh_l": ((0.25, -1, -0.7),), "shin_l": ((0.05, 0.6, -1),),
          "thigh_r": ((-0.25, -1, -0.7),), "shin_r": ((-0.05, 0.6, -1),), "_root": (0, 0.05, -0.33)}
TUCK = {"thigh_l": ((0.2, -1, -0.2),), "shin_l": ((0.05, 0.4, -1),),
        "thigh_r": ((-0.2, -0.6, -0.6),), "shin_r": ((-0.05, 0.9, -0.6),), "_root": (0, 0, -0.1)}
STRIDE = {"thigh_l": ((0.12, -0.6, -1),), "shin_l": ((0.05, 0.6, -1),),
          "thigh_r": ((-0.12, 0.7, -1),), "shin_r": ((-0.05, 1.0, -0.5),), "_root": (0, 0, -0.12)}

# Warrior, two-handed sparth (right hand on the haft, left hand above it)
W_READY = merge(WIDE, {
    "spine": ((0, 0.04, 1),), "chest": ((0, 0.02, 1),), "head": ((0, -0.08, 1),),
    "upperarm_r": ((-0.25, -0.2, -1),), "forearm_r": ((-0.05, -1, -0.3),), "hand_r": ((0.3, -1, -0.05), (0.15, -0.3, 1)),
    "upperarm_l": ((0.15, -0.25, -1),), "forearm_l": ((-0.45, -1, 0.05),), "hand_l": ((-0.6, -0.8, 0.1),),
})
W_WIND = merge(STAND, {
    "spine": ((0, 0.1, 1), (-0.5, -0.8, 0)), "chest": ((0.05, 0.2, 1), (-0.8, -0.5, 0)), "head": ((0, -0.05, 1), (-0.3, -1, 0)),
    "upperarm_r": ((-0.6, 0.35, 0.5),), "forearm_r": ((0.1, 0.2, 1),), "hand_r": ((0.2, 0.5, 0.6), (0.1, 0.9, 0.4)),
    "upperarm_l": ((-0.4, -0.6, -0.1),), "forearm_l": ((-0.6, 0.1, 0.8),), "hand_l": ((-0.2, 0.4, 0.8),),
    "thigh_l": ((0.15, -0.3, -1),), "thigh_r": ((-0.15, 0.25, -1),), "shin_r": ((0, 0.3, -1),), "_root": (0, 0, -0.06),
})
W_CHOP = merge(LUNGE, {
    "spine": ((0, -0.25, 1), (0.4, -0.9, 0)), "chest": ((0, -0.45, 1), (0.55, -0.8, 0)), "head": ((0, -0.4, 1),),
    "upperarm_r": ((0.15, -0.95, -0.35),), "forearm_r": ((0.3, -1, -0.55),), "hand_r": ((0.35, -0.8, -0.6), (0.45, -0.45, -0.8)),
    "upperarm_l": ((0.0, -0.9, -0.5),), "forearm_l": ((-0.25, -0.9, -0.5),), "hand_l": ((-0.1, -0.8, -0.6),),
})
W_OVERHEAD = merge(STAND, {
    "spine": ((0, 0.2, 1),), "chest": ((0, 0.35, 1),), "head": ((0, -0.15, 1),),
    "upperarm_r": ((-0.25, 0.1, 1),), "forearm_r": ((0.15, 0.35, 1),), "hand_r": ((0.1, 0.6, 0.8), (0.05, 1, -0.1)),
    "upperarm_l": ((0.2, 0.05, 1),), "forearm_l": ((-0.2, 0.35, 1),), "hand_l": ((-0.15, 0.6, 0.8),),
    "thigh_l": ((0.12, -0.25, -1),), "thigh_r": ((-0.12, 0.2, -1),), "shin_r": ((0, 0.25, -1),), "_root": (0, 0.03, 0.02),
})
W_SLAM = merge(DEEP, {
    "spine": ((0, -0.6, 1),), "chest": ((0, -0.9, 1),), "head": ((0, -0.7, 1),),
    "upperarm_r": ((0.15, -1, -0.45),), "forearm_r": ((0.15, -1, -0.75),), "hand_r": ((0.05, -0.7, -0.9), (0.0, -0.45, -1)),
    "upperarm_l": ((-0.1, -1, -0.45),), "forearm_l": ((-0.2, -1, -0.7),), "hand_l": ((-0.1, -0.7, -0.9),),
})
W_CROUCH = merge(CROUCH, {
    "spine": ((0, -0.4, 1),), "chest": ((0, -0.5, 1),), "head": ((0, -0.3, 1),),
    "upperarm_r": ((-0.3, 0.4, -1),), "forearm_r": ((0, -0.6, -1),), "hand_r": ((0.2, -1, -0.3), (0.1, 0.5, 1)),
    "upperarm_l": ((0.3, 0.4, -1),), "forearm_l": ((0, -0.3, -1),),
})
W_AIR = merge(TUCK, {
    "spine": ((0, 0.1, 1),), "chest": ((0, 0.15, 1),),
    "upperarm_r": ((-0.25, 0.1, 1),), "forearm_r": ((0.15, 0.35, 1),), "hand_r": ((0.1, 0.6, 0.8), (0.05, 1, -0.1)),
    "upperarm_l": ((0.4, -0.2, 0.6),), "forearm_l": ((0.3, -0.5, 0.5),),
})

# Ranger, bow in the left hand, draws with the right
R_READY = merge(WIDE, {
    "spine": ((0, 0.03, 1),), "head": ((0, -0.08, 1),),
    "upperarm_l": ((0.2, -0.15, -1),), "forearm_l": ((0.05, -0.8, -0.5),), "hand_l": ((0.0, -0.9, -0.3), (0.35, -0.2, 1)),
    "upperarm_r": ((-0.2, 0.05, -1),), "forearm_r": ((-0.1, -0.3, -1),),
})
R_NOCK = merge(WIDE, {
    "spine": ((0, 0, 1), (-0.5, -0.85, 0)), "chest": ((0, 0, 1), (-0.75, -0.65, 0)), "head": ((0, -0.05, 1), (0, -1, 0)),
    "upperarm_l": ((0.15, -1, -0.25),), "forearm_l": ((0.05, -1, -0.15),), "hand_l": ((0, -1, -0.1), (0.3, -0.1, 1)),
    "upperarm_r": ((-0.1, -0.9, -0.5),), "forearm_r": ((0.45, -0.8, 0.1),), "hand_r": ((0.5, -0.8, 0),),
})
R_DRAW = merge(WIDE, {
    "spine": ((0, 0.04, 1), (-0.6, -0.8, 0)), "chest": ((0, 0.05, 1), (-0.9, -0.45, 0)), "head": ((0, -0.03, 1), (0, -1, 0)),
    "upperarm_l": ((0.05, -1, 0.06),), "forearm_l": ((0, -1, 0.06),), "hand_l": ((0, -1, 0.08), (0.1, 0, 1)),
    "upperarm_r": ((-0.25, 0.95, 0.15),), "forearm_r": ((0.7, -0.65, 0.12),), "hand_r": ((0.6, -0.8, 0.05),),
})
R_DEEP = merge(R_DRAW, LUNGE, {
    "spine": ((0, -0.1, 1), (-0.6, -0.8, 0)), "chest": ((0, -0.05, 1), (-0.95, -0.3, 0)),
    "upperarm_r": ((-0.35, 1, 0.2),), "forearm_r": ((0.8, -0.5, 0.15),),
})
# Release: the draw hand only slides back along the jaw past the ear (a real
# loose), the bow arm stays up and settles forward with the string's kick.
R_LOOSE = merge(R_DRAW, {
    "chest": ((0, 0.08, 1), (-0.9, -0.45, 0)), "head": ((0, 0.0, 1), (0, -1, 0)),
    "upperarm_r": ((-0.4, 1, 0.22),), "forearm_r": ((0.95, -0.12, 0.2),), "hand_r": ((0.75, 0.35, 0.1),),
    "upperarm_l": ((0.05, -1, 0.2),), "forearm_l": ((0, -1, 0.25),), "hand_l": ((0, -1, 0.3), (0.1, 0.15, 1)),
})
R_DASH = merge(STRIDE, {
    "spine": ((0, -0.45, 1),), "chest": ((0, -0.6, 1),), "head": ((0, -0.4, 1),),
    "upperarm_l": ((0.3, 0.6, -0.8),), "forearm_l": ((0.1, -0.2, -1),), "hand_l": ((0, -0.3, -1), (0.2, 0.7, 0.6)),
    "upperarm_r": ((-0.3, 0.7, -0.7),), "forearm_r": ((-0.1, 0.5, -1),),
})

# Mage, staff in the right hand, casts from the open left palm
M_READY = merge(STAND, {
    "spine": ((0, 0.03, 1),), "head": ((0, -0.08, 1),),
    "upperarm_r": ((-0.3, -0.2, -1),), "forearm_r": ((-0.1, -1, -0.15),), "hand_r": ((0.1, -1, 0.05), (0.05, -0.1, 1)),
    "upperarm_l": ((0.25, 0.02, -1),), "forearm_l": ((0.12, -0.2, -1),),
})
M_GATHER = merge(WIDE, {
    "spine": ((0, 0.08, 1), (-0.2, -1, 0)), "chest": ((0, 0.12, 1), (-0.3, -1, 0)), "head": ((0, -0.02, 1),),
    "upperarm_r": ((-0.45, 0, 0.6),), "forearm_r": ((-0.05, -0.3, 1),), "hand_r": ((0, -0.3, 1), (0.1, 0.25, 1)),
    "upperarm_l": ((0.35, -0.5, -0.75),), "forearm_l": ((-0.55, -0.8, 0.15),), "hand_l": ((-0.5, -0.6, 0.6),),
})
M_PUSH = merge(LUNGE, {
    "spine": ((0, -0.25, 1), (0.3, -1, 0)), "chest": ((0, -0.35, 1), (0.4, -0.9, 0)), "head": ((0, -0.3, 1),),
    "upperarm_r": ((-0.5, 0.15, 0.4),), "forearm_r": ((-0.1, -0.2, 1),), "hand_r": ((0, -0.2, 1), (0.05, 0.5, 1)),
    "upperarm_l": ((-0.05, -1, 0.05),), "forearm_l": ((-0.05, -1, 0.1),), "hand_l": ((0, -1, 0.5),),
})
M_THRUST_WIND = merge(STAND, {
    "spine": ((0, 0.06, 1), (-0.35, -0.9, 0)), "chest": ((0, 0.1, 1), (-0.5, -0.85, 0)),
    "upperarm_r": ((-0.35, 0.45, -0.75),), "forearm_r": ((0, -0.3, -1),), "hand_r": ((0.05, -1, -0.05), (0.1, -0.5, 0.85)),
    "upperarm_l": ((0.3, -0.3, -1),), "forearm_l": ((-0.2, -0.9, -0.3),),
})
M_THRUST = merge(LUNGE, {
    "spine": ((0, -0.2, 1), (0.25, -1, 0)), "chest": ((0, -0.3, 1), (0.35, -0.95, 0)),
    "upperarm_r": ((-0.05, -1, -0.15),), "forearm_r": ((0.05, -1, 0),), "hand_r": ((0.1, -1, 0.1), (0.05, -1, 0.5)),
    "upperarm_l": ((0.35, 0.2, -1),), "forearm_l": ((0.1, -0.2, -1),),
})
M_BLINK = merge(CROUCH, {
    "spine": ((0, -0.3, 1),), "chest": ((0, -0.35, 1),),
    "upperarm_r": ((-0.4, 0.1, -1),), "forearm_r": ((0, -1, -0.4),), "hand_r": ((0.1, -1, -0.2), (0.05, -0.2, 1)),
    "upperarm_l": ((0.7, -0.2, -0.3),), "forearm_l": ((0.6, -0.6, 0.3),),
})

# Sluagh test enemy (bare body): hunched idle, flinch, stagger, death fall
E_IDLE = merge(WIDE, {
    "spine": ((0, -0.2, 1),), "chest": ((0, -0.35, 1),), "neck": ((0, -0.6, 1),), "head": ((0, -0.3, 1),),
    "upperarm_l": ((0.35, -0.3, -1),), "forearm_l": ((0.15, -0.8, -0.6),), "hand_l": ((0.1, -0.7, -0.8),),
    "upperarm_r": ((-0.35, -0.3, -1),), "forearm_r": ((-0.15, -0.8, -0.6),), "hand_r": ((-0.1, -0.7, -0.8),),
})
E_FLINCH = merge(E_IDLE, {
    "spine": ((0, 0.15, 1),), "chest": ((0, 0.4, 1),), "neck": ((0, 0.4, 1),), "head": ((0, 0.5, 1),),
    "upperarm_l": ((0.6, 0.3, -0.7),), "forearm_l": ((0.5, -0.4, -0.2),),
    "upperarm_r": ((-0.6, 0.3, -0.7),), "forearm_r": ((-0.5, -0.4, -0.2),), "_root": (0, 0.06, -0.02),
})
E_STAGGER = merge(E_FLINCH, {
    "spine": ((0.1, 0.35, 1),), "chest": ((0.15, 0.7, 1),), "head": ((0.2, 0.6, 1),),
    "upperarm_l": ((0.9, 0.4, 0.1),), "upperarm_r": ((-0.9, 0.4, 0.1),),
    "thigh_l": ((0.2, 0.3, -1),), "thigh_r": ((-0.25, -0.25, -1),), "shin_r": ((0, 0.4, -1),), "_root": (0, 0.12, -0.08),
})
E_FALL = merge({
    "pelvis": ((0, 1, 0.35),), "spine": ((0, 1, 0.25),), "chest": ((0.05, 1, 0.15),), "neck": ((0, 1, 0.1),), "head": ((0, 1, -0.05),),
    "upperarm_l": ((1, 0.3, 0.05),), "forearm_l": ((0.8, 0.6, 0.0),), "upperarm_r": ((-1, 0.5, 0.05),), "forearm_r": ((-0.6, 0.8, 0),),
    "thigh_l": ((0.2, -1, 0.15),), "shin_l": ((0.1, -1, -0.1),), "thigh_r": ((-0.2, -1, 0.3),), "shin_r": ((-0.1, -1, 0.0),),
    "_root": (0, 0.45, -0.82),
})

# Second setups (build_weapons.py): Warrior 1H bearded axe + targe on the left forearm,
# Ranger paired skeans, Mage wand + focus on the left palm.
SHIELD_UP = {"upperarm_l": ((0.35, -0.7, -0.6),), "forearm_l": ((-0.55, -0.75, 0.2),)}
WS_READY = merge(WIDE, SHIELD_UP, {
    "spine": ((0, -0.05, 1),), "chest": ((0.05, -0.03, 1),), "head": ((0.1, -0.1, 1),),
    "upperarm_r": ((-0.7, 0.15, -0.35),), "forearm_r": ((-0.15, -0.35, 1),), "hand_r": ((0.2, -1, 0.1), (0.1, 0.25, 1)),
})
WS_WIND = merge(STAND, SHIELD_UP, {
    "spine": ((0, 0.05, 1), (-0.4, -0.9, 0)), "chest": ((0, 0.1, 1), (-0.6, -0.8, 0)),
    "upperarm_r": ((-0.6, 0.45, 0.4),), "forearm_r": ((0, 0.5, 1),), "hand_r": ((0.1, 0.6, 0.8), (0, 1, 0.3)),
    "thigh_l": ((0.15, -0.3, -1),), "thigh_r": ((-0.15, 0.25, -1),), "_root": (0, 0, -0.04),
})
WS_CHOP = merge(LUNGE, {
    "spine": ((0, -0.2, 1), (0.35, -0.9, 0)), "chest": ((0, -0.35, 1), (0.5, -0.85, 0)), "head": ((0, -0.3, 1),),
    "upperarm_r": ((-0.05, -1, -0.2),), "forearm_r": ((0.1, -0.9, -0.5),), "hand_r": ((0.1, -0.8, -0.6), (0.1, -0.5, -0.8)),
    "upperarm_l": ((0.5, -0.2, -0.8),), "forearm_l": ((0.1, -1, 0.2),),
})
WS_OVER = merge(STAND, SHIELD_UP, {
    "spine": ((0, 0.15, 1),), "chest": ((0, 0.3, 1),), "head": ((0, -0.1, 1),),
    "upperarm_r": ((-0.15, 0.1, 1),), "forearm_r": ((0, 0.3, 1),), "hand_r": ((0, 0.5, 0.9), (0, 1, -0.1)),
    "thigh_l": ((0.12, -0.25, -1),), "thigh_r": ((-0.12, 0.2, -1),),
})
WS_SLAM = merge(DEEP, {
    "spine": ((0, -0.6, 1),), "chest": ((0, -0.85, 1),), "head": ((0, -0.6, 1),),
    "upperarm_r": ((0, -1, -0.5),), "forearm_r": ((0, -1, -0.8),), "hand_r": ((0, -0.6, -1), (0, -0.3, -1)),
    "upperarm_l": ((0.9, 0.1, -0.4),), "forearm_l": ((0.6, -0.6, 0.1),),
})
WS_CROUCH = merge(CROUCH, SHIELD_UP, {"spine": ((0, -0.4, 1),), "chest": ((0, -0.5, 1),),
                                      "upperarm_r": ((-0.5, 0.4, -0.8),), "forearm_r": ((0, -0.4, -1),)})
WS_AIR = merge(TUCK, SHIELD_UP, {"upperarm_r": ((-0.15, 0.1, 1),), "forearm_r": ((0, 0.3, 1),),
                                 "hand_r": ((0, 0.5, 0.9), (0, 1, -0.1))})

DAGGERS = {"hand_r": ((0.25, -1, -0.1), (0.1, -0.3, 1)), "hand_l": ((-0.25, -1, -0.2), (-0.1, -0.6, 1))}
RD_READY = merge({
    "spine": ((0, -0.2, 1),), "chest": ((0, -0.1, 1),), "head": ((0, 0.05, 1),),
    "upperarm_r": ((-0.4, -0.55, -0.75),), "forearm_r": ((0.05, -1, 0.25),),
    "upperarm_l": ((0.4, -0.45, -0.8),), "forearm_l": ((0.05, -1, 0.0),),
    "thigh_l": ((0.2, -0.45, -1),), "shin_l": ((0.05, 0.35, -1),), "foot_l": ((0.3, -1, -0.2),),
    "thigh_r": ((-0.18, 0.3, -1),), "shin_r": ((-0.05, 0.45, -1),), "foot_r": ((-0.3, -1, -0.2),),
    "_root": (0, 0, -0.07)}, DAGGERS)
RD_WIND = merge(RD_READY, {
    "chest": ((0, -0.1, 1), (-0.5, -0.85, 0)),
    "upperarm_r": ((-0.8, 0.2, -0.1),), "forearm_r": ((-0.6, -0.5, 0.3),), "hand_r": ((-0.5, -0.8, 0.2), (-0.3, -0.4, 0.9)),
})
RD_SLASH = merge(RD_READY, LUNGE, {
    "spine": ((0, -0.3, 1), (0.3, -0.95, 0)), "chest": ((0, -0.3, 1), (0.55, -0.8, 0)),
    "upperarm_r": ((0.1, -1, -0.1),), "forearm_r": ((0.6, -0.8, 0),), "hand_r": ((0.7, -0.7, 0), (0.7, -0.3, 0.4)),
})
RD_THROW_WIND = merge(RD_READY, {
    "chest": ((0, 0.05, 1), (-0.7, -0.7, 0)), "spine": ((0, 0, 1), (-0.5, -0.85, 0)),
    "upperarm_r": ((-0.4, 0.6, 0.6),), "forearm_r": ((0, 0.2, 1),), "hand_r": ((0, -0.2, 1), (0, 0.6, 0.8)),
    "upperarm_l": ((0.2, -1, 0.1),), "forearm_l": ((0.1, -1, 0.15),),
})
RD_THROW = merge(RD_READY, LUNGE, {
    "spine": ((0, -0.25, 1), (0.4, -0.9, 0)), "chest": ((0, -0.3, 1), (0.6, -0.8, 0)),
    "upperarm_r": ((-0.05, -1, 0.05),), "forearm_r": ((0, -1, 0),), "hand_r": ((0, -1, -0.1), (0, -0.4, -0.9)),
    "upperarm_l": ((0.6, 0.4, -0.6),), "forearm_l": ((0.3, -0.3, -0.9),),
})
RD_DASH = merge(R_DASH, DAGGERS, {"upperarm_l": ((0.3, 0.6, -0.8),), "forearm_l": ((0.1, -0.2, -1),),
                                  "hand_l": ((0, -0.3, -1), (0, -0.6, 0.6)),
                                  "hand_r": ((-0.1, 0.45, -1), (0.1, -0.9, -0.3))})  # wrist in line with the forearm

MW_READY = merge(STAND, {
    "spine": ((0, 0.02, 1),), "head": ((0.05, -0.12, 1),),
    "upperarm_r": ((-0.3, -0.85, -0.25),), "forearm_r": ((-0.05, -1, 0.05),), "hand_r": ((0.0, -0.7, -0.7), (0.0, -1, 0.25)),
    "upperarm_l": ((0.35, -0.3, -1),), "forearm_l": ((0.15, -1, 0.15),), "hand_l": ((0.1, -1, 0.05),),
})
MW_WIND = merge(MW_READY, {
    "chest": ((0, 0.05, 1), (-0.3, -0.95, 0)),
    "upperarm_r": ((-0.5, -0.2, 0.3),), "forearm_r": ((0, -0.2, 1),), "hand_r": ((0, -0.2, 1), (0, 0.3, 1)),
})
MW_FLICK = merge(MW_READY, {
    "chest": ((0, -0.12, 1), (0.25, -0.95, 0)),
    "upperarm_r": ((-0.1, -1, 0),), "forearm_r": ((0, -1, 0.05),), "hand_r": ((0, -1, 0), (0, -1, 0.1)),
})
MW_GATHER = merge(M_GATHER, {"upperarm_r": ((-0.2, -0.7, -0.4),), "forearm_r": ((0.5, -0.8, 0.2),),
                             "hand_r": ((0.6, -0.7, 0.2), (0.6, -0.5, 0.6))})
MW_PUSH = merge(M_PUSH, {"upperarm_r": ((-0.15, -1, 0),), "forearm_r": ((0.05, -1, 0.05),),
                         "hand_r": ((0, -1, 0), (0, -1, 0.15))})


# Strain (M 19 Dec: "stress on the body when swinging"). The hips lead: they
# coil back past the shoulders' wind-up with the weight loaded on the rear leg
# while the eyes stay on the target, then the swing pulls the whole body
# through past the contact into a follow-through it has to recover from.
W_COIL = merge(W_WIND, {
    "pelvis": ((0, 0, 1), (-0.35, -0.94, 0)),
    "spine": ((0, 0.16, 1), (-0.68, -0.73, 0)), "chest": ((0.05, 0.3, 1), (-0.96, -0.28, 0)),
    "head": ((0, -0.05, 1), (-0.1, -1, 0)), "_root": (0, 0.05, -0.1),
})
W_THROUGH = merge(W_CHOP, {
    "pelvis": ((0, 0, 1), (0.32, -0.95, 0)),
    "spine": ((0, -0.35, 1), (0.55, -0.83, 0)), "chest": ((0.05, -0.55, 1), (0.78, -0.62, 0)),
    "upperarm_r": ((0.35, -0.85, -0.5),), "forearm_r": ((0.5, -0.75, -0.6),), "hand_r": ((0.5, -0.6, -0.7), (0.6, -0.3, -0.8)),
    "upperarm_l": ((0.2, -0.85, -0.6),), "forearm_l": ((0.05, -0.85, -0.6),), "_root": (0, -0.12, -0.15),
})
W_STRAIN = merge(W_OVERHEAD, {  # top of the slam: arched back, up on the toes, haft behind the head
    "spine": ((0, 0.3, 1),), "chest": ((0, 0.55, 1),), "head": ((0, -0.1, 1), (0, -1, 0)),
    "upperarm_r": ((-0.25, 0.25, 1),), "forearm_r": ((0.15, 0.6, 0.8),), "hand_r": ((0.1, 0.85, 0.4), (0.05, 0.9, -0.4)),
    "upperarm_l": ((0.2, 0.2, 1),), "forearm_l": ((-0.2, 0.6, 0.8),), "hand_l": ((-0.15, 0.85, 0.4),),
    "_root": (0, 0.05, 0.03),
})
WS_COIL = merge(WS_WIND, {
    "pelvis": ((0, 0, 1), (-0.3, -0.95, 0)),
    "spine": ((0, 0.1, 1), (-0.55, -0.83, 0)), "chest": ((0, 0.16, 1), (-0.8, -0.6, 0)),
    "head": ((0, -0.05, 1), (-0.1, -1, 0)), "_root": (0, 0.04, -0.08),
})
WS_THROUGH = merge(WS_CHOP, {
    "pelvis": ((0, 0, 1), (0.3, -0.95, 0)),
    "chest": ((0, -0.45, 1), (0.72, -0.7, 0)),
    "upperarm_r": ((0.3, -0.9, -0.4),), "forearm_r": ((0.45, -0.75, -0.6),), "_root": (0, -0.1, -0.14),
})
M_GATHER_DEEP = merge(M_GATHER, {  # the spell is pulled in against the body before the push
    "pelvis": ((0, 0, 1), (-0.15, -1, 0)), "chest": ((0, 0.18, 1), (-0.45, -0.9, 0)),
    "upperarm_l": ((0.4, -0.3, -0.85),), "forearm_l": ((-0.6, -0.75, 0.25),), "_root": (0, 0.03, -0.05),
})


# Stand, walk and run, and the Warrior's two-handed swings, come from the
# Animation department's clips (tools/animation, PR 54; M 20 Dec: "holding an
# axe properly", both hands on a two-handed haft, human wrists and joints).
# sample_clips.py caches them; retarget() lays them onto our kits.
MOCAP = {
    # Hold clips built to the weapon hold rules (rules doc section 5, castaway_weapon_holds.glb, PR 54).
    "warrior": {"idle": "idle_carry", "walk": "walk_heavy_carry", "run": "run_heavy_carry",
                "attack_basic": "twohand_cut", "sundering_strike": "twohand_chop"},  # swings: PLACEHOLDER #195
    "warrior_alt": {"idle": "idle_shieldready", "walk": "walk_shieldready", "run": "run_jog_100style_shieldready"},
    "ranger": {"idle": "idle_bowready", "walk": "walk_bowready", "run": "run_jog_100style_bowready"},
    "ranger_alt": {"idle": "idle_daggerready", "walk": "walk_daggerready", "run": "run_jog_100style_daggerready"},
    "mage": {"idle": "idle_staff", "walk": "walk_staff", "run": "run_jog_100style_staff"},
    "mage_alt": {"idle": "idle_wandready", "walk": "walk_wandready", "run": "run_jog_100style_wandready"},
}
CLIP_CACHE = os.path.join(OUT, "clipcache.json")
_CLIPS = {}


def clip(name):
    if not _CLIPS:
        import json
        with open(CLIP_CACHE) as f:
            _CLIPS.update(json.load(f))
    return _CLIPS[name]


LOOPS = ("idle", "walk", "run")


def breathe(base, amount=0.03):
    up = merge(base, {"chest": ((0, base.get("chest", ((0, 0, 1),))[0][1] - amount, 1),) + base.get("chest", ((0, 0, 1),))[1:]})
    return up


# name -> [(time_s, pose)]; contact frames are listed in CONTACT
# PLACEHOLDER (#195): every swing, skill and dodge below (attack_basic, sundering_strike,
# blast_shot, fireball, dodge) predates the hold rules (wrist up to 84 deg) and is rebuilt
# skill by skill within the rules doc's swing zones. Only idle/walk/run (HOLDS) meet them.
ACTIONS = {
    "warrior": {
        "idle": [(0, W_READY), (1.0, breathe(W_READY)), (2.0, W_READY)],
        "attack_basic": [(0, W_READY), (0.18, W_WIND), (0.30, W_COIL), (0.40, W_CHOP), (0.52, W_THROUGH), (0.85, W_READY)],
        "sundering_strike": [(0, W_READY), (0.15, W_OVERHEAD), (0.45, W_STRAIN), (0.55, W_SLAM), (0.80, W_SLAM), (1.10, W_READY)],
        "dodge": [(0, W_READY), (0.10, W_CROUCH), (0.25, W_AIR), (0.45, W_SLAM), (0.60, W_SLAM), (0.80, W_READY)],
    },
    "ranger": {
        "idle": [(0, R_READY), (1.0, breathe(R_READY)), (2.0, R_READY)],
        "attack_basic": [(0, R_READY), (0.12, R_NOCK), (0.27, R_DRAW), (0.35, R_LOOSE), (0.65, R_READY)],
        "blast_shot": [(0, R_READY), (0.12, R_NOCK), (0.33, R_DRAW), (0.47, R_DEEP), (0.55, R_LOOSE), (0.75, R_LOOSE), (1.0, R_READY)],
        "dodge": [(0, R_READY), (0.06, R_DASH), (0.30, R_DASH), (0.45, R_READY)],
    },
    "mage": {
        "idle": [(0, M_READY), (1.0, breathe(M_READY)), (2.0, M_READY)],
        "attack_basic": [(0, M_READY), (0.22, M_THRUST_WIND), (0.32, M_THRUST), (0.45, M_THRUST), (0.70, M_READY)],
        "fireball": [(0, M_READY), (0.15, M_GATHER), (0.45, M_GATHER_DEEP), (0.52, M_PUSH), (0.75, M_PUSH), (1.0, M_READY)],
        "dodge": [(0, M_READY), (0.08, M_BLINK), (0.22, M_BLINK), (0.40, M_READY)],
    },
    "warrior_alt": {
        "idle": [(0, WS_READY), (1.0, breathe(WS_READY)), (2.0, WS_READY)],
        "attack_basic": [(0, WS_READY), (0.12, WS_WIND), (0.22, WS_COIL), (0.30, WS_CHOP), (0.40, WS_THROUGH), (0.60, WS_READY)],
        "sundering_strike": [(0, WS_READY), (0.12, WS_OVER), (0.33, WS_OVER), (0.43, WS_SLAM), (0.70, WS_SLAM), (1.16, WS_READY)],
        "dodge": [(0, WS_READY), (0.10, WS_CROUCH), (0.25, WS_AIR), (0.45, WS_SLAM), (0.60, WS_SLAM), (0.80, WS_READY)],
    },
    "ranger_alt": {
        "idle": [(0, RD_READY), (1.0, breathe(RD_READY)), (2.0, RD_READY)],
        "attack_basic": [(0, RD_READY), (0.10, RD_WIND), (0.18, RD_SLASH), (0.26, RD_SLASH), (0.40, RD_READY)],
        "blast_shot": [(0, RD_READY), (0.30, RD_THROW_WIND), (0.40, RD_THROW_WIND), (0.45, RD_THROW), (0.60, RD_THROW), (0.80, RD_READY)],
        "dodge": [(0, RD_READY), (0.06, RD_DASH), (0.30, RD_DASH), (0.45, RD_READY)],
    },
    "mage_alt": {
        "idle": [(0, MW_READY), (1.0, breathe(MW_READY)), (2.0, MW_READY)],
        "attack_basic": [(0, MW_READY), (0.12, MW_WIND), (0.20, MW_FLICK), (0.28, MW_FLICK), (0.45, MW_READY)],
        "fireball": [(0, MW_READY), (0.15, MW_GATHER), (0.45, MW_GATHER), (0.52, MW_PUSH), (0.75, MW_PUSH), (1.0, MW_READY)],
        "dodge": [(0, MW_READY), (0.08, M_BLINK), (0.22, M_BLINK), (0.40, MW_READY)],
    },
    "sluagh": {
        "idle": [(0, E_IDLE), (0.8, breathe(E_IDLE, -0.06)), (1.6, E_IDLE)],
        "hit_light": [(0, E_IDLE), (0.05, E_FLINCH), (0.35, E_IDLE)],
        "hit_heavy": [(0, E_IDLE), (0.05, E_STAGGER), (0.40, E_STAGGER), (0.85, E_IDLE)],
        "death": [(0, E_IDLE), (0.08, E_STAGGER), (0.55, E_FALL), (2.0, E_FALL)],
    },
}
for _cls, _clips in MOCAP.items():
    for _action, _name in _clips.items():
        ACTIONS[_cls][_action] = "mocap:" + _name
CONTACT = {"attack_basic": {"warrior": 0.50, "ranger": 0.35, "mage": 0.32,
                            "warrior_alt": 0.30, "ranger_alt": 0.18, "mage_alt": 0.20},
           "blast_shot_daggers": 0.45,
           "sundering_strike": 0.43, "blast_shot": 0.55, "fireball": 0.52}


GRIP = {"warrior": {"Right": 1.3, "Left": 1.2}, "ranger": {"Left": 1.3, "Right": 0.7},
        "mage": {"Right": 1.3, "Left": 0.2}, "sluagh": {"Left": 0.8, "Right": 0.8},
        "warrior_alt": {"Right": 1.3, "Left": 1.2}, "ranger_alt": {"Right": 1.3, "Left": 1.3},
        "mage_alt": {"Right": 1.3, "Left": 0.15}}


# Smoothing (M 2026-12-18: "smooth and fluid, no jitter or stutter").
# A pose held across two keys is a dead stop that reads as a stutter, so the
# second key of a hold drifts HOLD_DRIFT of the way toward the next pose and
# the first key overshoots OVERSHOOT past the strike (follow-through).
# Pass-through keys get unclamped auto handles so speed carries through them;
# holds and ends keep clamped handles so nothing wobbles at rest. The head and
# neck trail the body by 33-66 ms (overlapping action); they drive no
# other bone, so weapon contact frames are unchanged.
CLOTH = ("Skirt", "Cape")
HOLD_DRIFT = 0.22
OVERSHOOT = 0.08


def _continuous_quats(arm, prev):
    """Flip quaternions that changed hemisphere, so no key spins the long way."""
    for pb in arm.pose.bones:
        q = pb.rotation_quaternion
        last = prev.get(pb.name)
        if last is not None and q.dot(last) < 0.0:
            pb.rotation_quaternion = -q
        prev[pb.name] = pb.rotation_quaternion.copy()


def _smooth_action(act, arm, keys):
    """Moving holds, follow-through and handle types for one baked action."""
    slot = arm.animation_data.action_slot
    bag = anim_utils.action_get_channelbag_for_slot(act, slot)
    n = len(keys)
    holds = [i for i in range(1, n) if keys[i][1] is keys[i - 1][1]]
    for fc in bag.fcurves:
        pts = fc.keyframe_points
        if len(pts) != n:
            continue
        vals = [p.co[1] for p in pts]
        for i in holds:
            if i + 1 < n:
                pts[i].co[1] = vals[i] + HOLD_DRIFT * (vals[i + 1] - vals[i])
            if i - 2 >= 0:
                pts[i - 1].co[1] = vals[i - 1] + OVERSHOOT * (vals[i - 1] - vals[i - 2])
        for i, p in enumerate(pts):
            p.interpolation = "BEZIER"
            hold = i in holds or (i + 1) in holds
            kind = "AUTO_CLAMPED" if i in (0, n - 1) or hold else "AUTO"
            p.handle_left_type = kind
            p.handle_right_type = kind
        bone_name = fc.data_path.split('"')[1] if '"' in fc.data_path else ""
        lag = mechanics.chain_shift(act.name, bone_name)
        fits = pts[n - 2].co[0] + lag < pts[n - 1].co[0] and pts[1].co[0] + lag > pts[0].co[0]
        if lag and n > 2 and fits:
            for p in list(pts)[1:-1]:
                p.co[0] += lag
                p.handle_left[0] += lag
                p.handle_right[0] += lag
        fc.update()




def _make_cyclic(act, arm):
    """Loops: cycle-aware auto handles, so the last frame flows into the first."""
    bag = anim_utils.action_get_channelbag_for_slot(act, arm.animation_data.action_slot)
    for fc in bag.fcurves:
        if not any(m.type == "CYCLES" for m in fc.modifiers):
            fc.modifiers.new("CYCLES")
        for p in fc.keyframe_points:
            p.handle_left_type = p.handle_right_type = "AUTO"
        fc.update()


def _frame_of(t):
    return 1 + round(t * FPS)


FIX = {}  # class -> [(bone, 3x3 grip correction)], filled by _grip_fix


def _grip_fix(arm, cls):
    """Ranger: turn the bow hand so the stave stands upright across the shot at full draw.

    The bow keeps its modelled offset to the hand from the art pipeline, which leans
    the stave ~50 degrees forward with these hand aims; one fixed correction in the
    hand's own space puts it upright in every pose (like adjusting a real grip).
    """
    if cls != "ranger" or mechanics.BOW not in bpy.data.objects:
        return
    set_pose(arm, merge(R_DRAW, {"_grip": GRIP[cls]}))
    bpy.context.view_layer.update()
    bow = bpy.data.objects[mechanics.BOW]
    pts = [bow.matrix_world @ v.co for v in bow.data.vertices]
    low, high = min(pts, key=lambda p: p.z), max(pts, key=lambda p: p.z)
    axis = (high - low).normalized()
    pb = arm.pose.bones
    shot = (pb["LeftHand"].head - pb["LeftUpperArm"].head).normalized()
    up = Vector((0, 0, 1))
    want = (up - shot * up.dot(shot)).normalized()
    world = axis.rotation_difference(want).to_matrix()
    hand = pb["LeftHand"].matrix.to_3x3()
    FIX[cls] = [("LeftHand", hand.inverted() @ world @ hand)]
    for p in arm.pose.bones:
        p.matrix_basis = Matrix.Identity(4)


def _setup_bow(arm, cls):
    """Ranger: bendable string + Draw shape key, anchored at the deepest draw."""
    if cls != "ranger" or mechanics.BOW not in bpy.data.objects:
        return None
    set_pose(arm, merge(R_DEEP, {"_grip": GRIP[cls], "_fix": FIX.get(cls, ())}))
    bpy.context.view_layer.update()
    pb = arm.pose.bones
    palm = pb["RightHand"].head.lerp(pb["RightMiddleProximal"].head, 0.9)
    rig = mechanics.build_bow(arm, arm.matrix_world @ palm)
    for p in arm.pose.bones:
        p.matrix_basis = Matrix.Identity(4)
    return rig


def _walk(bone_):
    yield bone_
    for child in bone_.children:
        yield from _walk(child)


def _roll_fix(rest_t, data):
    """Per bone: our rest frame expressed in the clip bone's frame (swing + roll)."""
    fix = {}
    for name, rows in data["rest"].items():
        if name not in rest_t or name in ("Root", "LeftEye", "RightEye", "Jaw"):
            continue
        rs, rt = Matrix(rows), rest_t[name]
        swing = rt.col[1].rotation_difference(rs.col[1]).to_matrix()
        fix[name] = rs.inverted() @ (swing @ rt)  # roll-only, in the clip bone's frame
    return fix


# Our kit's name for a weapon -> the clip glb's name (PR 54 castaway_weapon_holds.glb).
SEAT_ALIAS = {"MainHand_Longbow": "OffHand_Bow"}
# PR 54's PLACEHOLDER staff runs butt-first along its +Z; ours runs shard-first, so turn ours end for end.
SEAT_FLIP = {"MainHand_Staff"}


HELD = ("MainHand_", "OffHand_")
SEAT_BOX = {}  # held item -> its art-pipeline bounding box corners (local), the seat reference
SEAT_HEAD = {}  # held item -> +1/-1: which end of its long axis carries the head (the wider end)


def _head_sign(ob):
    """+1 when the wider end (axe head, blade) is at the +end of the long axis, else -1."""
    pts = [v.co for v in ob.data.vertices]
    ext = [max(p[i] for p in pts) - min(p[i] for p in pts) for i in range(3)]
    ax = ext.index(max(ext))
    lo, hi = min(p[ax] for p in pts), max(p[ax] for p in pts)
    band = (hi - lo) * 0.2

    def width(sel):
        if not sel:
            return 0.0
        return max(max(p[i] for p in sel) - min(p[i] for p in sel) for i in range(3) if i != ax)
    top = width([p for p in pts if p[ax] > hi - band])
    bot = width([p for p in pts if p[ax] < lo + band])
    return 1.0 if top >= bot else -1.0


def add_grip_bones(arm):
    """Give every held item its own grip bone (a child of the bone it hangs on).

    A grip bone starts exactly on its parent, so an unkeyed or identity grip
    is the art pipeline's seat and the hand-keyed skills keep their look.
    Retargeted clips key it to the clip's own seat (seat_pose), so the same
    weapon can sit in the hand the way PR 54's grip planner put it. These are
    the grip_main / grip_off sockets of spec 0004. Returns {object: grip bone}.
    """
    held = [ob for ob in bpy.data.objects
            if ob.type == "MESH" and ob.name.startswith(HELD) and ob.parent == arm and ob.parent_type == "BONE"]
    if not held:
        return {}
    keep = {ob.name: ob.matrix_world.copy() for ob in held}
    for ob in held:  # before _setup_bow rebuilds the bow string, which moves the box
        SEAT_BOX[ob.name] = [Vector(c) for c in ob.bound_box]
        SEAT_HEAD[ob.name] = _head_sign(ob)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for parent in sorted({ob.parent_bone for ob in held}):
        name = parent + "Grip"
        if name in eb:
            continue
        p_ = eb[parent]
        g = eb.new(name)
        g.head, g.tail, g.roll = p_.head.copy(), p_.tail.copy(), p_.roll
        g.parent = p_
        g.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")
    out = {}
    for ob in held:
        ob.parent_bone = ob.parent_bone if ob.parent_bone.endswith("Grip") else ob.parent_bone + "Grip"
        bpy.context.view_layer.update()
        ob.matrix_world = keep[ob.name]
        out[ob.name] = ob.parent_bone
    bpy.context.view_layer.update()
    return out


# Hold tuning on top of PR 54's hold clips, picked by M's 8-way swarm (20-21 Dec, five rounds of 8):
# the bow turned string-toward-the-archer with the fist on the stave, and the two-handed axe held out
# from the body at its balance. HOLD_VARIANT=<json> overrides it for the next swarm.
HOLD_TUNE = {
    # WRIST STRAIGHT (M, 21 Dec 15:09: "the wrist angle should be locked in line with the arm", only the
    # fingers angle round a handle). The source holds (PR 54) lock every weapon wrist straight on the arms
    # M approved and carry the 2H axe's old kit extras. mechanics.straight_wrists keeps each listed wrist
    # straight (forearm roll round the forearm's own axis) on this kit's retarget. Seat turns must keep a
    # closed fist: the handle stays within 25 deg of the knuckle line (Design check 25 Dec). "shift" (m, in
    # the hand bone's frame, per item) puts each handle where the source fist holds it, scaled to our
    # ~30% larger kit hands (gripfix: was 2-4 cm out of the fist). straight_tune: swing_cost (1.0 = elbow
    # stays put), move (frame-to-frame smoothness), slack, roll_max, seat_max/seat_cost, "Left"/"Right".
    # 2H axe: the haft shift moves the left fist too ("off_hand", off-hand frame); relax re-rolls it
    # (one offset for all gaits, the run's: standing with the source offset put the thumb base on the haft);
    # relax "move" keeps the re-rolled left hand smooth (one-frame turns under ~1 deg)
    "warrior": {"shift": {"MainHand_Sparth": [-0.0085, 0.0358, 0.009], "off_hand": [-0.0085, -0.0006, -0.0166]},
                "relax": {"swing_cost": 0.3, "swing_move": 3, "swing_range": 60, "Left": {"move": 1.5}},
                "run": {"relax": {"swing_cost": 0.3, "swing_move": 3, "swing_range": 60, "Left": {"move": 4}}},
                # the left fingers close round the haft every frame (curl_fingers): closed fist, M's rule
                "curl": {"Left": {"item": "MainHand_Sparth", "tip": 0.008, "max": 30}}},
    # one-handed axe: arm 10 deg out (M 21 Dec 12:00); carried forward, fist closed (M 26 Dec)
    "warrior_alt": {"open": {"right": {"abduct": 10}},
                  "straight": ["Right"],
                  "straight_tune": {"swing_cost": 1.0, "move": 1.0},
                  "shift": {"MainHand_BeardedAxe": [-0.0314, 0.0275, -0.0042]}},
    # staff: seat pitch only as far as the fist stays closed (haft 15-20 deg off the knuckle line)
    "mage": {"straight": ["Right"],
           "pitch": -26,
           "roll": 12,
           "walk": {"pitch": -25, "roll": 5},
           "run": {"pitch": -15},
           "straight_tune": {"swing_cost": 1.0},
           "shift": {"MainHand_Staff": [-0.0042, 0.0324, 0.0079]}},
    # bow: string toward the archer, fist on the stave, top limb canted out of the face (M: "perfect")
    "ranger": {"spin": 180,
             "slide": -0.03,
             "roll": -20,
             "straight": ["Left"],
             "straight_tune": {"slack": 8, "swing_cost": 0.2},
             "shift": {"MainHand_Longbow": [0.0086, 0.0306, 0.0123]}},
    # skeans: with the source wrists straight the hands sit 33-45 cm apart already (M 21 Dec 12:00: wider)
    "ranger_alt": {"straight": ["Left", "Right"],
                 "run": {"straight_tune": {"swing_range": 10}},
                 "shift": {"MainHand_Skean": [-0.016, 0.0145, -0.0028], "OffHand_Skean": [0.0159, 0.0147, -0.003]}},
    "mage_alt": {"straight": ["Left", "Right"],
               "straight_tune": {"Left": {"swing_cost": 0.3}, "Right": {}},
               "run": {"straight_tune": {"err_cost": 0.2, "swing_cost": 0.5, "roll_max": 85, "Left": {}, "Right": {}}},
               "shift": {"MainHand_Wand": [-0.0103, 0.0016, -0.004]}},
}
HOLD_VARIANT = json.load(open(os.environ["HOLD_VARIANT"])) if os.environ.get("HOLD_VARIANT") else HOLD_TUNE
HOLDS = ("idle", "walk", "run")


def hero_axes(arm):
    """World forward, right, up of the kit from its rest feet (forward = heel to toe)."""
    mw = arm.matrix_world
    b = arm.data.bones
    fwd = (mw @ b["LeftToes"].head_local) - (mw @ b["LeftFoot"].head_local)
    fwd.z = 0
    fwd.normalize()
    up = Vector((0, 0, 1))
    return fwd, fwd.cross(up), up


HEAD_FROM_SHAPE = {"MainHand_Sparth"}
PALM_ALONG_HAND = 0.07  # palm centre from the wrist along the hand bone (m)


def _box(ob):
    return SEAT_BOX.get(ob.name) or [Vector(c) for c in ob.bound_box]


def adjust_frame(frame, ob, pivot, adj, axes):
    """Apply a hold variant to a held item's seat frame (world, bounding-box centre).

    adj keys: spin (deg, about the item's long axis), slide (m, hands move that
    far toward the far end, i.e. the item moves the other way), pitch (deg,
    far end up, about the level axis across the haft), yaw (deg, far end swings forward
    about the hero's up axis), roll (deg, about the hero's forward axis,
    positive tips the top toward the hero's right), all through the grip at
    pivot.
    """
    ext = [max(c[i] for c in _box(ob)) - min(c[i] for c in _box(ob)) for i in range(3)]
    ax = ext.index(max(ext))
    u = Vector((0, 0, 0))
    u[ax] = 1.0
    if adj.get("spin"):
        frame = frame @ Matrix.Rotation(math.radians(adj["spin"]), 4, "XYZ"[ax])
    if ob.name in HEAD_FROM_SHAPE:  # long hafts held at the balance: "far" is ambiguous
        u = u * SEAT_HEAD.get(ob.name, 1.0)
        far = frame.to_3x3() @ u
    else:
        far = frame.to_3x3() @ u
        if (frame.translation + far - pivot).length < (frame.translation - far - pivot).length:
            far = -far
            u = -u
    if adj.get("slide"):
        frame = frame @ Matrix.Translation(-u * adj["slide"])
    fwd, right, up = axes
    rot = Matrix.Identity(4)
    if adj.get("pitch"):
        flat = Vector((far.x, far.y, 0.0))
        tilt_axis = flat.normalized().cross(up) if flat.length > 1e-4 else right
        rot = Matrix.Rotation(math.radians(adj["pitch"]), 4, tilt_axis) @ rot  # head up along its own heading
    if adj.get("yaw"):
        side = 1.0 if far.dot(right) >= 0 else -1.0
        rot = Matrix.Rotation(math.radians(adj["yaw"]) * side, 4, up) @ rot
    if adj.get("roll"):
        rot = Matrix.Rotation(math.radians(adj["roll"]), 4, fwd) @ rot
    if adj.get("turn"):  # about the hero's up axis, positive carries the hero's right toward the front
        rot = Matrix.Rotation(math.radians(adj["turn"]), 4, up) @ rot
    if adj.get("pitch") or adj.get("yaw") or adj.get("roll") or adj.get("turn"):
        frame = Matrix.Translation(pivot) @ rot @ Matrix.Translation(-pivot) @ frame
    return frame


def seat_pose(arm, data, grips, adj=None):
    """Grip-bone matrix_basis that seats each held item as in the clip (hold rules, PR 54).

    The retarget lays our bones on the clip's bones with our own roll, so a
    weapon on its art-pipeline seat can end up tens of degrees off the clip's
    haft angle (measured 20 Dec: sparth -33 deg against the rules' 40-55).
    Each weapon's bounding-box-centre frame is placed in its bone exactly as
    in the clip, mapped through the same roll fix, so the haft angle, the grip
    point on the haft and the captured finger wrap line up. Clips sampled
    without seats leave the grips at identity.
    """
    seats = data.get("seats", {})
    out = {}
    if not seats or not grips:
        return out
    muted = [t for t in arm.animation_data.nla_tracks if not t.mute]
    for t in muted:  # baked tracks would pose the rig under us
        t.mute = True
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    rest_t = {b.name: (arm.matrix_world @ b.matrix_local).to_3x3() for b in arm.data.bones}
    fix = _roll_fix(rest_t, data)
    scale = (arm.matrix_world @ arm.data.bones["Hips"].head_local).z / max(data["rest_hips"][2], 1e-3)
    for name, grip in grips.items():
        ob = bpy.data.objects[name]
        src = seats.get(SEAT_ALIAS.get(name, name))
        parent = grip[:-len("Grip")]
        if src is None or src["bone"] != parent or grip in out:
            continue
        bw = arm.matrix_world @ arm.pose.bones[parent].matrix
        rel = Matrix(src["rel"])
        if name in SEAT_FLIP:
            rel = rel @ Matrix.Rotation(math.pi, 4, "X")
        f_inv = fix[parent].inverted()
        frame = (bw.to_3x3() @ f_inv @ rel.to_3x3()).to_4x4()
        frame.translation = bw.translation + bw.to_3x3() @ (f_inv @ rel.translation) * scale
        if adj and name.startswith(HELD) and not name.endswith("Shard"):
            # Turn in the clip's first posed frame, not at rest, so "pitch up" lifts the head
            # in the hold itself (the hand is rotated very differently in each gait).
            local = bw.inverted() @ frame
            h0 = (Matrix(data["frames"][0]["rot"][parent]) @ fix[parent]).to_4x4()
            pivot = h0.to_3x3() @ Vector((0.0, PALM_ALONG_HAND, 0.0))
            posed = adjust_frame(h0 @ local, ob, pivot, adj, hero_axes(arm))
            frame = bw @ (h0.inverted() @ posed)
        shift = (adj or {}).get("shift")
        if isinstance(shift, dict):
            shift = shift.get(name)
        if shift and name.startswith(HELD) and not name.endswith("Shard"):
            # move the item in the hand's own frame (m) so its handle sits in the fist where the
            # source clip's sat (fist size scaled): our kit hands are ~30% larger than the source
            # body's and the item meshes differ, which left handles 2-4 cm out of the fist
            frame.translation += bw.to_3x3() @ Vector(shift)
        centre = sum(_box(ob), Vector()) / 8
        delta = frame @ Matrix.Translation(-centre) @ ob.matrix_world.inverted()
        pb = arm.pose.bones[grip]
        pb.matrix = arm.matrix_world.inverted() @ delta @ arm.matrix_world @ pb.matrix
        bpy.context.view_layer.update()
        out[grip] = pb.matrix_basis.copy()
        pb.matrix_basis = Matrix.Identity(4)
        print("SEAT", name, "turned", round(math.degrees(delta.to_quaternion().angle), 1), "deg")
    for t in muted:
        t.mute = False
    bpy.context.view_layer.update()
    return out


def key_grips(arm, grips, seats, frames):
    """Hold every grip bone on its seat (identity when the clip has none) across the action."""
    for grip in sorted(set(grips.values())):
        pb = arm.pose.bones[grip]
        pb.rotation_mode = "QUATERNION"
        pb.matrix_basis = seats.get(grip, Matrix.Identity(4))
        for f in (frames[0], frames[-1]):
            pb.keyframe_insert("rotation_quaternion", frame=f)
            pb.keyframe_insert("location", frame=f)
        pb.matrix_basis = Matrix.Identity(4)


def retarget(arm, data):
    """Key the active action from a cached clip (sample_clips.py), every frame.

    Each bone points where the clip's bone points (world space) and keeps our
    rig's own roll relative to it, so held weapons (same rest grip on both
    bodies) sit in the hands at the clip's angles. Hips move by the clip's
    offset scaled to our leg length. Fingers come along, so grips close on
    the haft as captured.
    """
    vl = bpy.context.view_layer
    to_arm = arm.matrix_world.inverted()
    rot_arm = to_arm.to_3x3()
    rest_t = {b.name: (arm.matrix_world @ b.matrix_local).to_3x3() for b in arm.data.bones}
    hips_rest_t = arm.matrix_world @ arm.data.bones["Hips"].head_local
    hips_rest_s = Vector(data["rest_hips"])
    scale = hips_rest_t.z / max(hips_rest_s.z, 1e-3)
    fix = _roll_fix(rest_t, data)
    order = [b.name for root in arm.data.bones if root.parent is None for b in _walk(root)]
    order = [n for n in order if n in fix]
    prev = {}
    frames = []
    for i, fr in enumerate(data["frames"]):
        for pb in arm.pose.bones:
            pb.matrix_basis = Matrix.Identity(4)
        vl.update()
        for name in order:
            pb = arm.pose.bones[name]
            m = (rot_arm @ Matrix(fr["rot"][name]) @ fix[name]).to_4x4()
            if name == "Hips":
                m.translation = to_arm @ (hips_rest_t + (Vector(fr["hips"]) - hips_rest_s) * scale)
            else:
                m.translation = pb.matrix.translation
            pb.matrix = m
            vl.update()
        _continuous_quats(arm, prev)
        f = 1 + i
        for name in order:
            pb = arm.pose.bones[name]
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if name == "Hips":
                pb.keyframe_insert("location", frame=f)
        frames.append(f)
    return frames


def curl_fingers(arm, frames, curl):
    """Close a fist further round its handle, on top of the retargeted clip, every frame.

    curl = {side: degrees} adds that much flexion to each finger joint (thumb untouched).
    curl = {side: {"item": name, "tip": m, "max": deg}} instead curls each finger, frame by
    frame, until the nearest point along its bones is `tip` metres from the item's surface (skin then
    rests on the handle), never more than `max` degrees and never opening the clip's fist.
    """
    from mathutils.bvhtree import BVHTree

    scene = bpy.context.scene
    vl = bpy.context.view_layer
    segs = ("Proximal", "Intermediate", "Distal")
    for side, spec in curl.items():
        fit = isinstance(spec, dict)
        ob = bpy.data.objects[spec["item"]] if fit else None
        tree = BVHTree.FromObject(ob, bpy.context.evaluated_depsgraph_get()) if fit else None
        chains = [[arm.pose.bones.get(side + f + seg) for seg in segs] for f in FINGERS]
        chains = [c for c in chains if all(c)]
        for f in frames:
            scene.frame_set(f)
            base = [[pb.rotation_quaternion.copy() for pb in c] for c in chains]

            def pose(angles):
                for c, b, a in zip(chains, base, angles):
                    rot = Matrix.Rotation(math.radians(a), 4, "X").to_quaternion()
                    for pb, q in zip(c, b):
                        pb.rotation_quaternion = q @ rot
                vl.update()

            if not fit:
                angles = [float(spec)] * len(chains)
            else:
                lo = [0.0] * len(chains)
                hi_max = float(spec.get("max", 30))
                hi = [hi_max] * len(chains)
                to_ob = ob.matrix_world.inverted()
                for _ in range(12):
                    mid = [(a + b) / 2 for a, b in zip(lo, hi)]
                    pose(mid)
                    to_ob = ob.matrix_world.inverted()
                    for k, c in enumerate(chains):
                        d = None
                        joints = [pb.head.lerp(pb.tail, t) for pb in c for t in (0.5, 1.0)]
                        joints.append(c[2].head.lerp(c[2].tail, 1.35))  # the pad runs past the bone end
                        for q in joints:  # along each finger bone, knuckle to fingertip pad
                            at = to_ob @ (arm.matrix_world @ q)
                            loc, normal, _, dist = tree.find_nearest(at)
                            if loc is not None:
                                dist = dist if (at - loc).dot(normal) >= 0 else -dist  # inside: negative
                                d = dist if d is None else min(d, dist)
                        if d is not None and d > spec["tip"]:
                            lo[k] = mid[k]
                        else:
                            hi[k] = mid[k]
                # a finger past the end of the handle never touches it: give it its neighbours' curl
                touched = [a for a in lo if a < hi_max - 0.5]
                angles = [a if a < hi_max - 0.5 else (sum(touched) / len(touched) if touched else 0.0) for a in lo]
            pose(angles)
            for c in chains:
                for pb in c:
                    pb.keyframe_insert("rotation_quaternion", frame=f)
            if os.environ.get("CURL_DEBUG"):
                print("CURL", side, f, " ".join("%.1f" % a for a in angles))


def bake(arm, cls):
    arm.animation_data_create()
    grips = add_grip_bones(arm)
    _grip_fix(arm, cls)
    bow = _setup_bow(arm, cls)
    for name, keys in ACTIONS[cls].items():
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        arm.animation_data.action = act
        if isinstance(keys, str):  # a retargeted clip (MOCAP)
            data = clip(keys.split(":", 1)[1])
            adj = None
            if name in HOLDS and cls in HOLD_VARIANT:  # per-gait overrides: {"run": {...}}
                adj = {k: v for k, v in HOLD_VARIANT[cls].items() if k not in HOLDS}
                adj.update(HOLD_VARIANT[cls].get(name, {}))
            seats = seat_pose(arm, data, grips, adj)
            frames = retarget(arm, data)
            key_grips(arm, grips, seats, frames)
            tracks = list(arm.animation_data.nla_tracks)
            for t_ in tracks:
                t_.mute = True
            reach = None
            fwd, right, up = hero_axes(arm)
            to_arm = arm.matrix_world.inverted().to_3x3()
            if adj and adj.get("reach"):
                f_, r_, u_ = adj["reach"]
                reach = to_arm @ (fwd * f_ + right * r_ + up * u_)
            side_dirs = {"Left": (to_arm @ -right).normalized(), "Right": (to_arm @ right).normalized(),
                         "fwd": (to_arm @ fwd).normalized()}
            mechanics.settle(arm, cls, name, frames, frames[0], frames[-1], legs=False, reach=reach,
                             relax=(adj or {}).get("relax", False),
                             open_=(adj or {}).get("open"), side_dirs=side_dirs,
                             off_flip=bool((adj or {}).get("off_flip")),
                             straight=(adj or {}).get("straight"),
                             straight_tune=(adj or {}).get("straight_tune"),
                             grip_shift=((adj or {}).get("shift") or {}).get(mechanics.TWO_HANDED.get(cls, "")),
                             off_shift=((adj or {}).get("shift") or {}).get("off_hand"))
            if adj and adj.get("curl"):
                curl_fingers(arm, frames, adj["curl"])
            if bow is not None:
                mechanics.key_bow(bow[0], name, {frames[0]: 0.0, frames[-1]: 0.0})
            for t_ in tracks:
                t_.mute = False
            track = arm.animation_data.nla_tracks.new()
            track.name = name
            track.strips.new(name, 1, act)
            arm.animation_data.action = None
            continue
        prev = {}
        # Warm-up: the first set_pose on a fresh action lands a little off the
        # same pose set later (the evaluated parent matrices lag one call), which
        # broke loop seams. Posing once first makes every key repeatable.
        set_pose(arm, merge(keys[0][1], {"_grip": GRIP[cls], "_fix": FIX.get(cls, ())}))
        for t, pose in keys:
            set_pose(arm, merge(pose, {"_grip": GRIP[cls], "_fix": FIX.get(cls, ())}))
            _continuous_quats(arm, prev)
            f = 1 + round(t * FPS)
            for pb in arm.pose.bones:
                if pb.name in ("Root", "LeftEye", "RightEye") or pb.name.startswith(CLOTH):
                    continue  # cloth chains are driven by ClothRig in game, never keyed
                pb.keyframe_insert("rotation_quaternion", frame=f)
                if pb.name == bone(arm, "pelvis").name:
                    pb.keyframe_insert("location", frame=f)
        _smooth_action(act, arm, keys)
        if name in LOOPS:
            _make_cyclic(act, arm)
        # lifelike pass: planted feet and two-handed grip, keyed every frame
        tracks = list(arm.animation_data.nla_tracks)
        for t_ in tracks:
            t_.mute = True
        frames = [_frame_of(t) for t, _ in keys]
        leg = mechanics.chain_shift(name, "LeftFoot")
        leg_keys = [frames[0]] + [f + leg for f in frames[1:-1]] + [frames[-1]]
        mechanics.settle(arm, cls, name, leg_keys, frames[0], frames[-1])
        if bow is not None:
            draw_from = next((_frame_of(t) for t, p in keys if p is R_NOCK), None)
            contact = CONTACT.get(name, {})
            contact = contact.get(cls) if isinstance(contact, dict) else contact
            if draw_from is not None and contact:
                weights = mechanics.bow_weights(arm, *bow, range(frames[0], frames[-1] + 1),
                                                draw_from, _frame_of(contact))
            else:
                weights = {frames[0]: 0.0, frames[-1]: 0.0}
            mechanics.key_bow(bow[0], name, weights)
        for t_ in tracks:
            t_.mute = False
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, act)
        arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)


# ---------------------------------------------------------------- props
def mat(name, base, rough=0.6, metal=0.0, emit=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit:
        p.inputs["Emission Color"].default_value = (*emit[0], 1)
        p.inputs["Emission Strength"].default_value = emit[1]
    return m


def finish(ob, material):
    ob.data.materials.clear()
    ob.data.materials.append(material)
    for p in ob.data.polygons:
        p.use_smooth = True


def tint_body(body, base, rough=0.85):
    """Recolour the body's own material (keeps its normal map)."""
    nt = body.data.materials[0].node_tree
    p = nt.nodes["Principled BSDF"]
    for link in list(p.inputs["Base Color"].links):
        nt.links.remove(link)  # drop the painted skin albedo
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Subsurface Weight"].default_value = 0.0


def sluagh_eyes():
    glow = mat("HostileEyes", (0.71, 1.0, 0.23), 0.4, 0.0, ((0.71, 1.0, 0.23), 25))
    for name in ("Body_EyeLeft", "Body_EyeRight", "LeftEye", "RightEye"):
        if name in bpy.data.objects:
            finish(bpy.data.objects[name], glow)


# ---------------------------------------------------------------- build
def export(cls, path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_skins=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=True, export_frame_range=False, export_apply=False,
                              export_anim_slide_to_zero=True,  # first key at 0 s: clips move on frame one
                              export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED", cls, path, os.path.getsize(path))


def source_blend(cls):
    """Final kit with cloth bones, else the textured kit, else the procedural one."""
    if cls == "sluagh":
        return "base_body.blend"
    for stage in ("_cloth.blend", "_textured.blend"):  # cloth_bones.py, then bake_kit.py
        if os.path.exists(os.path.join(OUT, cls + stage)):
            return cls + stage
    return cls + ".blend" if cls.endswith("_alt") else cls + "_kit.blend"


def main():
    os.makedirs(DEST, exist_ok=True)
    only = sys.argv[-3] if len(sys.argv) > 3 and sys.argv[-3] in ACTIONS else None
    for cls in [only] if only else ACTIONS:
        src = source_blend(cls)
        bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, src))
        bpy.context.scene.render.fps = FPS
        arm = bpy.data.objects["Skeleton"]
        if cls == "sluagh":
            tint_body(bpy.data.objects["Body"], (0.07, 0.08, 0.1), 0.9)
            sluagh_eyes()
        bake(arm, cls)
        export(cls, os.path.join(DEST, cls + ".glb"))


main()
