"""Keyframe the Alpha combat animations and export one glb per character (script-only Blender).

python animate.py OUT_DIR GAME_ASSET_DIR
  reads  OUT_DIR/base_body.blend and OUT_DIR/warrior_heavy.blend (build_body.py OUT 2, build_gear.py)
  writes GAME_ASSET_DIR/{warrior,ranger,mage,sluagh}.glb

Poses are aimed in armature space (world directions), never raw local
rotations, so they carry over to the detailed body's skeleton through ALIAS.
Character faces -Y, +X is the character's LEFT, Z up.

Every attack is keyed as windup -> contact -> recovery. The contact time of
each action is the moment Godot fires the hit (see data/skills/*.tres); keep
CONTACT below in sync with those files.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

import bmesh  # noqa: E402

OUT, DEST = sys.argv[-2], sys.argv[-1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sdf_body as sb  # noqa: E402

FPS = 30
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
R_LOOSE = merge(R_DRAW, {
    "chest": ((0, 0.12, 1), (-0.85, -0.5, 0)), "head": ((0, 0.05, 1), (0, -1, 0)),
    "upperarm_r": ((-0.6, 0.75, 0.15),), "forearm_r": ((-0.5, 0.85, 0.2),), "hand_r": ((-0.6, 0.6, 0.3),),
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


def breathe(base, amount=0.03):
    up = merge(base, {"chest": ((0, base.get("chest", ((0, 0, 1),))[0][1] - amount, 1),) + base.get("chest", ((0, 0, 1),))[1:]})
    return up


# name -> [(time_s, pose)]; contact frames are listed in CONTACT
ACTIONS = {
    "warrior": {
        "idle": [(0, W_READY), (1.0, breathe(W_READY)), (2.0, W_READY)],
        "attack_basic": [(0, W_READY), (0.30, W_WIND), (0.40, W_CHOP), (0.55, W_CHOP), (0.85, W_READY)],
        "sundering_strike": [(0, W_READY), (0.15, W_OVERHEAD), (0.45, W_OVERHEAD), (0.55, W_SLAM), (0.80, W_SLAM), (1.10, W_READY)],
        "dodge": [(0, W_READY), (0.10, W_CROUCH), (0.25, W_AIR), (0.45, W_SLAM), (0.60, W_SLAM), (0.80, W_READY)],
    },
    "ranger": {
        "idle": [(0, R_READY), (1.0, breathe(R_READY)), (2.0, R_READY)],
        "attack_basic": [(0, R_READY), (0.12, R_NOCK), (0.30, R_DRAW), (0.35, R_LOOSE), (0.65, R_READY)],
        "blast_shot": [(0, R_READY), (0.12, R_NOCK), (0.35, R_DRAW), (0.50, R_DEEP), (0.55, R_LOOSE), (0.75, R_LOOSE), (1.0, R_READY)],
        "dodge": [(0, R_READY), (0.06, R_DASH), (0.30, R_DASH), (0.45, R_READY)],
    },
    "mage": {
        "idle": [(0, M_READY), (1.0, breathe(M_READY)), (2.0, M_READY)],
        "attack_basic": [(0, M_READY), (0.22, M_THRUST_WIND), (0.32, M_THRUST), (0.45, M_THRUST), (0.70, M_READY)],
        "fireball": [(0, M_READY), (0.15, M_GATHER), (0.45, M_GATHER), (0.52, M_PUSH), (0.75, M_PUSH), (1.0, M_READY)],
        "dodge": [(0, M_READY), (0.08, M_BLINK), (0.22, M_BLINK), (0.40, M_READY)],
    },
    "sluagh": {
        "idle": [(0, E_IDLE), (0.8, breathe(E_IDLE, -0.06)), (1.6, E_IDLE)],
        "hit_light": [(0, E_IDLE), (0.05, E_FLINCH), (0.35, E_IDLE)],
        "hit_heavy": [(0, E_IDLE), (0.05, E_STAGGER), (0.40, E_STAGGER), (0.85, E_IDLE)],
        "death": [(0, E_IDLE), (0.08, E_STAGGER), (0.55, E_FALL), (2.0, E_FALL)],
    },
}
CONTACT = {"attack_basic": {"warrior": 0.40, "ranger": 0.35, "mage": 0.32},
           "sundering_strike": 0.55, "blast_shot": 0.55, "fireball": 0.52}


GRIP = {"warrior": {"Right": 1.3, "Left": 1.2}, "ranger": {"Left": 1.3, "Right": 0.7},
        "mage": {"Right": 1.3, "Left": 0.2}, "sluagh": {"Left": 0.8, "Right": 0.8}}


def bake(arm, cls):
    arm.animation_data_create()
    for name, keys in ACTIONS[cls].items():
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        arm.animation_data.action = act
        for t, pose in keys:
            set_pose(arm, merge(pose, {"_grip": GRIP[cls]}))
            f = 1 + round(t * FPS)
            for pb in arm.pose.bones:
                if pb.name in ("Root", "LeftEye", "RightEye"):
                    continue
                pb.keyframe_insert("rotation_quaternion", frame=f)
                if pb.name == bone(arm, "pelvis").name:
                    pb.keyframe_insert("location", frame=f)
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


def join(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = name
    return ob


def hold(arm, ob, side, grip):
    """Put grip height (m along +Z) in the palm with the head along rest-forward, bone-parent it."""
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    _, _, wr, fwd, _, _ = sb.arm_frame(side)
    wr = Vector(wr)
    palm = wr + Vector(fwd) * 0.19 * 0.45
    ob.data.transform(Matrix.Translation(palm) @ Matrix.Rotation(math.pi / 2, 4, "X")
                      @ Matrix.Translation((0, 0, -grip)))
    hb = bone(arm, "hand_l" if side > 0 else "hand_r").bone
    ob.parent = arm
    ob.parent_type = "BONE"
    ob.parent_bone = hb.name
    ob.matrix_parent_inverse = (arm.matrix_world @ hb.matrix_local
                                @ Matrix.Translation((0, hb.length, 0))).inverted()


def bow(arm):
    """Recurve of yew: a bent stave with horn tips and a string, ~1.5 m. Belly faces -X before holding."""
    wood = mat("Yew", (0.22, 0.12, 0.05), 0.6)
    pts = []
    for i in range(25):
        t = i / 24 * 2 - 1  # -1..1
        z = 0.74 * t
        x = -0.11 * (1 - t * t) + 0.03 * abs(t) ** 6  # bend back, recurve at the tips
        pts.append((x, 0, z))
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in pts]
    for a, b in zip(vs, vs[1:]):
        bm.edges.new((a, b))
    me = bpy.data.meshes.new("stave")
    bm.to_mesh(me)
    bm.free()
    stave = bpy.data.objects.new("stave", me)
    bpy.context.collection.objects.link(stave)
    sk = stave.modifiers.new("skin", "SKIN")
    for i, sv in enumerate(me.skin_vertices[0].data):
        t = abs(i / 24 * 2 - 1)
        sv.radius = (0.016 * (1 - 0.6 * t), 0.011 * (1 - 0.5 * t))
    stave.modifiers.new("sub", "SUBSURF").levels = 1
    bpy.context.view_layer.objects.active = stave
    for m in list(stave.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    finish(stave, wood)
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.002, depth=1.44, location=(0.035, 0, 0))
    string = bpy.context.object
    finish(string, mat("String", (0.7, 0.65, 0.55), 0.8))
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.02, depth=0.11, location=(-0.11, 0, 0))
    finish(bpy.context.object, mat("Grip", (0.06, 0.045, 0.035), 0.6))
    ob = join([stave, string, bpy.context.object], "MainHand_Bow")
    ob.location.x += 0.11  # grip on the haft axis
    hold(arm, ob, +1, 0.0)
    return ob


def staff(arm):
    """Blackthorn staff with a bronze cage holding an ember shard, 1.7 m."""
    wood = mat("Blackthorn", (0.09, 0.06, 0.045), 0.7)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.02, depth=1.62, location=(0, 0, 0.81))
    haft = bpy.context.object
    finish(haft, wood)
    parts = [haft]
    for k in range(3):
        a = k * 2 * math.pi / 3
        bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.006, location=(0, 0, 1.66),
                                         rotation=(math.pi / 2, 0, a))
        finish(bpy.context.object, mat("Bronze", (0.45, 0.3, 0.14), 0.35, 1.0))
        parts.append(bpy.context.object)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.032, location=(0, 0, 1.66))
    shard = bpy.context.object
    shard.scale.z = 1.6
    finish(shard, mat("EmberShard", (1.0, 0.45, 0.12), 0.3, 0.0, ((1.0, 0.42, 0.1), 30)))
    parts.append(shard)
    ob = join(parts, "MainHand_Staff")
    hold(arm, ob, -1, 0.95)
    return ob


def tint_body(body, base, rough=0.85):
    """Recolour the body's own material (keeps its normal map)."""
    p = body.data.materials[0].node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Subsurface Weight"].default_value = 0.0


def sluagh_eyes():
    glow = mat("HostileEyes", (0.71, 1.0, 0.23), 0.4, 0.0, ((0.71, 1.0, 0.23), 25))
    for name in ("LeftEye", "RightEye"):
        if name in bpy.data.objects:
            finish(bpy.data.objects[name], glow)


# ---------------------------------------------------------------- build
def export(cls, path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=False, export_skins=True,
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_force_sampling=True, export_frame_range=False, export_apply=False,
                              export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED", cls, path, os.path.getsize(path))


def main():
    os.makedirs(DEST, exist_ok=True)
    for cls in ("warrior", "ranger", "mage", "sluagh"):
        src = "warrior_heavy.blend" if cls == "warrior" else "base_body.blend"
        bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, src))
        bpy.context.scene.render.fps = FPS
        arm = bpy.data.objects["Skeleton"]
        body = bpy.data.objects["Body"]
        if cls == "ranger":
            tint_body(body, (0.07, 0.065, 0.05))  # undyed Kern wool until the Ranger kit lands
            bow(arm)
        elif cls == "mage":
            tint_body(body, (0.62, 0.58, 0.5))  # pale Solasi robe tone until the Mage kit lands
            staff(arm)
        elif cls == "sluagh":
            tint_body(body, (0.07, 0.08, 0.1), 0.9)
            sluagh_eyes()
        bake(arm, cls)
        export(cls, os.path.join(DEST, cls + ".glb"))


main()
