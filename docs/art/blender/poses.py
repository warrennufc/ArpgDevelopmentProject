"""Pose library for the Emberfall skeleton (Godot humanoid bone names).

Big bones are aimed in armature space (a direction for the bone's Y axis);
fingers curl with a local X rotation. apply(arm_object, "name").
"""
import bpy
from mathutils import Matrix, Vector

GRIP_REST = Vector((0, -1, 0))  # weapon haft axis in rest pose (see build_gear.py)
FINGERS = ("Index", "Middle", "Ring", "Little")

POSES = {
    "apose": {},
    "relaxed": {
        "aim": {
            "LeftUpperArm": (0.28, 0.02, -1), "RightUpperArm": (-0.28, 0.02, -1),
            "LeftLowerArm": (0.12, -0.25, -1), "RightLowerArm": (-0.12, -0.25, -1),
            "LeftHand": (0.05, -0.1, -1), "RightHand": (-0.05, -0.1, -1),
            "Head": (0, -0.05, 1),
        },
        "curl": 0.35, "thumb": 0.2,
    },
    "hero": {  # standing guard, long axe planted (haft through the right fist)
        "aim": {
            "Spine": (0, 0.04, 1), "Chest": (0, 0.02, 1), "Head": (0, -0.08, 1),
            "RightUpperArm": (-0.22, -0.22, -1), "RightLowerArm": (-0.05, -1, -0.32),
            "LeftUpperArm": (0.32, 0.04, -1), "LeftLowerArm": (0.2, -0.32, -1), "LeftHand": (0.12, -0.25, -1),
            "LeftUpperLeg": (0.13, -0.03, -1), "LeftLowerLeg": (0.06, 0.05, -1), "LeftFoot": (0.25, -1, -0.3),
            "RightUpperLeg": (-0.14, 0.06, -1), "RightLowerLeg": (-0.05, 0.08, -1), "RightFoot": (-0.25, -1, -0.3),
        },
        "grip": {"RightHand": (0.35, -1, -0.05)},  # hand direction; the haft is turned to +Z
        "curl": 1.2, "thumb": 0.5, "curl_only": "Right",
    },
    "ranger": {  # longbow held low in the left hand, right hand near the quiver
        "aim": {
            "Spine": (0, 0.03, 1), "Head": (0.12, -0.08, 1),
            "LeftUpperArm": (0.3, -0.18, -1), "LeftLowerArm": (0.12, -1, -0.45),
            "RightUpperArm": (-0.3, 0.05, -1), "RightLowerArm": (-0.15, -0.3, -1), "RightHand": (-0.05, -0.1, -1),
            "LeftUpperLeg": (0.12, -0.08, -1), "LeftLowerLeg": (0.05, 0.06, -1), "LeftFoot": (0.3, -1, -0.3),
            "RightUpperLeg": (-0.12, 0.1, -1), "RightLowerLeg": (-0.04, 0.1, -1), "RightFoot": (-0.3, -1, -0.3),
        },
        "grip": {"LeftHand": (-0.2, -1, -0.15)},
        "curl": 1.2, "thumb": 0.5, "curl_only": "Left",
    },
    "mage": {  # staff planted in the right hand, left hand open with the glyphs lit
        "aim": {
            "Spine": (0, 0.02, 1), "Head": (-0.05, -0.1, 1),
            "RightUpperArm": (-0.22, -0.18, -1), "RightLowerArm": (-0.08, -1, -0.15),
            "LeftUpperArm": (0.45, -0.25, -1), "LeftLowerArm": (0.35, -1, -0.2), "LeftHand": (0.4, -1, 0.1),
            "LeftUpperLeg": (0.08, -0.03, -1), "RightUpperLeg": (-0.08, 0.04, -1),
        },
        "grip": {"RightHand": (0.35, -1, 0.0)},
        "curl": 1.2, "thumb": 0.5, "curl_only": "Right",
    },
    "warrior_shield": {  # targe forward across the body, bearded axe raised
        "aim": {
            "Spine": (0, -0.05, 1), "Chest": (0.05, -0.03, 1), "Head": (0.1, -0.1, 1),
            "LeftUpperArm": (0.35, -0.7, -0.6), "LeftLowerArm": (-0.55, -0.75, 0.2),
            "RightUpperArm": (-0.7, 0.15, -0.35), "RightLowerArm": (-0.15, -0.35, 1),
            "LeftUpperLeg": (0.12, -0.3, -1), "LeftLowerLeg": (0.05, 0.15, -1), "LeftFoot": (0.2, -1, -0.3),
            "RightUpperLeg": (-0.15, 0.25, -1), "RightLowerLeg": (-0.05, 0.2, -1), "RightFoot": (-0.3, -1, -0.3),
        },
        "grip": {"RightHand": ((0.2, -1, 0.1), (0.1, 0.25, 1))},
        "curl": 1.2, "thumb": 0.5,
    },
    "ranger_daggers": {  # low crouch, skeans forward
        "aim": {
            "Spine": (0, -0.2, 1), "Chest": (0, -0.1, 1), "Head": (0, 0.05, 1),
            "RightUpperArm": (-0.4, -0.55, -0.75), "RightLowerArm": (0.05, -1, 0.25),
            "LeftUpperArm": (0.4, -0.45, -0.8), "LeftLowerArm": (0.05, -1, 0.0),
            "LeftUpperLeg": (0.2, -0.45, -1), "LeftLowerLeg": (0.05, 0.35, -1), "LeftFoot": (0.3, -1, -0.2),
            "RightUpperLeg": (-0.18, 0.3, -1), "RightLowerLeg": (-0.05, 0.45, -1), "RightFoot": (-0.3, -1, -0.2),
        },
        "grip": {"RightHand": ((0.25, -1, -0.1), (0.1, -0.3, 1)), "LeftHand": ((-0.25, -1, -0.2), (-0.1, -0.6, 1))},
        "curl": 1.25, "thumb": 0.5, "drop": 0.07,
    },
    "mage_wand": {  # wand pointed forward, focus on the open left palm
        "aim": {
            "Spine": (0, 0.02, 1), "Head": (0.05, -0.12, 1),
            "RightUpperArm": (-0.3, -0.85, -0.25), "RightLowerArm": (-0.05, -1, 0.05),
            "LeftUpperArm": (0.35, -0.3, -1), "LeftLowerArm": (0.15, -1, 0.15),
        },
        "grip": {"RightHand": ((0.0, -0.7, -0.7), (0.0, -1, 0.25)),
                 "LeftHand": ((0.1, -1, 0.05), (0, 0, 1), "palm")},
        "curl": 1.2, "thumb": 0.5, "curl_only": "Right",
    },
    "fist_test": {  # deformation check: bent elbows, fists, knee bend, head turn
        "aim": {
            "LeftUpperArm": (0.45, -0.3, -0.85), "RightUpperArm": (-0.45, -0.6, -0.2),
            "LeftLowerArm": (0.2, -1, 0.3), "RightLowerArm": (-0.1, -0.3, 1),
            "LeftUpperLeg": (0.15, -0.6, -0.8), "LeftLowerLeg": (0.08, 0.35, -1),
            "LeftFoot": (0.1, -1, -0.2),
            "Head": (0.35, -0.1, 1),
        },
        "curl": 1.35, "thumb": 0.6,
    },
}
ORDER = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
         "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
         "RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
         "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]


def _aim(arm_ob, bn, ydir):
    pb = arm_ob.pose.bones[bn]
    bpy.context.view_layer.update()
    cur = pb.matrix.copy()
    rot = cur.to_3x3().normalized()
    new = rot.col[1].rotation_difference(Vector(ydir).normalized()).to_matrix() @ rot
    m = new.to_4x4()
    m.translation = cur.translation
    pb.matrix = m


def _frame(a, b):
    a = a.normalized()
    b = (b - a * a.dot(b)).normalized()
    return Matrix((a, b, a.cross(b))).transposed()


def _grip(arm_ob, bn, spec):
    """Aim the hand (bone Y -> ydir) and roll it so a second axis lands on a target.

    spec = ydir                      -> the rest-pose haft axis (GRIP_REST) points up
    spec = (ydir, target)            -> the haft points along target
    spec = (ydir, target, "palm")    -> the palm normal (bone -Z) points along target
    """
    if isinstance(spec[0], (int, float)):
        spec = (spec, (0, 0, 1))
    ydir, target = Vector(spec[0]), Vector(spec[1])
    pb = arm_ob.pose.bones[bn]
    bpy.context.view_layer.update()
    cur = pb.matrix.copy()
    rest = arm_ob.data.bones[bn].matrix_local.to_3x3().normalized()
    g_local = Vector((0, 0, -1)) if len(spec) > 2 else rest.inverted() @ GRIP_REST
    new = _frame(ydir, target) @ _frame(Vector((0, 1, 0)), g_local).inverted()
    m = new.to_4x4()
    m.translation = cur.translation
    pb.matrix = m


def apply(arm_ob, name):
    spec = POSES[name]
    if spec.get("drop"):  # lower the hips for crouches (feet stay near the floor)
        pb = arm_ob.pose.bones["Hips"]
        bpy.context.view_layer.update()
        m = pb.matrix.copy()
        m.translation.z -= spec["drop"]
        pb.matrix = m
    for bn in ORDER:
        if bn in spec.get("aim", {}):
            _aim(arm_ob, bn, spec["aim"][bn])
        if bn in spec.get("grip", {}):
            _grip(arm_ob, bn, spec["grip"][bn])
    curl, thumb = spec.get("curl", 0.0), spec.get("thumb", 0.0)
    for side in (spec["curl_only"],) if "curl_only" in spec else ("Left", "Right"):
        for f in FINGERS:
            for seg in ("Proximal", "Intermediate", "Distal"):
                pb = arm_ob.pose.bones[side + f + seg]
                pb.rotation_mode = "XYZ"
                pb.rotation_euler.x = curl
        for seg in ("Proximal", "Distal"):
            pb = arm_ob.pose.bones[side + "Thumb" + seg]
            pb.rotation_mode = "XYZ"
            pb.rotation_euler.x = thumb
    bpy.context.view_layer.update()

