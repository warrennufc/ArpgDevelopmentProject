"""Simple pose library for the Emberfall skeleton (armature-space aiming)."""
import bpy
from mathutils import Matrix, Vector

# bone -> (y direction, optional (rest-world axis, target-world axis) for roll)
GRIP_REST = Vector((0, -1, 0))  # weapon haft axis in rest pose (see build_gear.py)

POSES = {
    "apose": {},
    "hero": {
        "spine": ((0, 0.04, 1),),
        "chest": ((0, 0.02, 1),),
        "head": ((0, -0.08, 1),),
        "upperarm_r": ((-0.22, -0.22, -1),),
        "forearm_r": ((-0.05, -1, -0.32),),
        "hand_r": ((0.35, -1, -0.05), "grip_up"),
        "upperarm_l": ((0.32, 0.04, -1),),
        "forearm_l": ((0.2, -0.32, -1),),
        "hand_l": ((0.12, -0.25, -1),),
        "thigh_l": ((0.13, -0.03, -1),),
        "shin_l": ((0.06, 0.05, -1),),
        "foot_l": ((0.25, -1, -0.3),),
        "thigh_r": ((-0.14, 0.06, -1),),
        "shin_r": ((-0.05, 0.08, -1),),
        "foot_r": ((-0.25, -1, -0.3),),
    },
}
ORDER = ["pelvis", "spine", "chest", "neck", "head",
         "upperarm_l", "forearm_l", "hand_l", "upperarm_r", "forearm_r", "hand_r",
         "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r"]


def _frame(a, b):
    a = a.normalized()
    b = (b - a * a.dot(b)).normalized()
    return Matrix((a, b, a.cross(b))).transposed()


def apply(arm_ob, name):
    spec = POSES[name]
    vl = bpy.context.view_layer
    for bn in ORDER:
        if bn not in spec:
            continue
        pb = arm_ob.pose.bones[bn]
        entry = spec[bn]
        ydir = Vector(entry[0]).normalized()
        vl.update()
        cur = pb.matrix.copy()
        rot = cur.to_3x3().normalized()
        if len(entry) > 1 and entry[1] == "grip_up":
            # bone-local grip axis from rest; want bone Y -> ydir and grip -> +Z
            rest = arm_ob.data.bones[bn].matrix_local.to_3x3().normalized()
            g_local = rest.inverted() @ GRIP_REST
            L = _frame(Vector((0, 1, 0)), g_local)
            T = _frame(ydir, Vector((0, 0, 1)))
            new = T @ L.inverted()
        else:
            new = rot.col[1].rotation_difference(ydir).to_matrix() @ rot
        m = new.to_4x4()
        m.translation = cur.translation
        pb.matrix = m
    vl.update()
