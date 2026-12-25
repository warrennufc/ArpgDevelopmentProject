"""Posing helpers shared by the keyed clips: turn a bone in place and two-bone IK.

They work on a rig that sits at the world origin, so armature space is world space.
Nothing here knows about weapons or grips. (Moved out of key_bow.py.)
"""
import math

import bpy
from mathutils import Matrix, Vector

UP = Vector((0, 0, 1))
MAX_REACH = 0.995  # share of the limb's full length two_bone uses, so a joint never locks straight


def set_world(pb, name, m):
    pb[name].matrix = m
    bpy.context.view_layer.update()


def turn_about(pb, name, angle, axis=UP):
    """Turn a bone (and everything below it) by `angle` radians about its own head."""
    b = pb[name]
    h = b.head.copy()
    m = Matrix.Translation(h) @ Matrix.Rotation(angle, 4, axis) @ Matrix.Translation(-h) @ b.matrix
    set_world(pb, name, m)


def swing(pb, name, new_dir):
    """Point a bone along `new_dir` by the shortest turn, keeping its roll."""
    b = pb[name]
    cur = (b.tail - b.head).normalized()
    q = cur.rotation_difference(new_dir.normalized())
    m = q.to_matrix().to_4x4() @ Matrix.Translation(-b.head) @ b.matrix
    m.translation = b.head
    set_world(pb, name, m)


def two_bone(pb, side, target, pole, bones=("UpperArm", "LowerArm", "Hand")):
    """Analytic two-bone IK: put the end of a limb on `target`, middle joint bent toward `pole`."""
    up, lo = pb[side + bones[0]], pb[side + bones[1]]
    s = up.head.copy()
    l1, l2 = (lo.head - up.head).length, (pb[side + bones[2]].head - lo.head).length
    d = target - s
    dist = min(d.length, (l1 + l2) * MAX_REACH)
    u = d.normalized()
    a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    v = pole - s
    v = (v - u * v.dot(u)).normalized()
    middle = s + u * a + v * h
    swing(pb, side + bones[0], middle - s)
    swing(pb, side + bones[1], s + u * dist - pb[side + bones[1]].head)
