"""Hand-keyed bow shot on top of the captured idle: nock, draw, anchor, release, recover.

    python tools/animation/key_bow.py --blend hero.blend --out hero_bow.blend [--base idle]

No open library has a CC0 bow draw, so this keys one. The captured idle keeps running
underneath (breathing, weight shift); on top of it:
- the trunk turns side-on (Spine, Chest and UpperChest share the turn, the neck and
  head turn back so the eyes stay on the target),
- both arms are placed with an analytic two-bone IK: the bow arm straight out at
  shoulder height, the draw hand from the string to the jaw with the elbow high and
  behind,
- hand rotations are set from a target knuckle line and palm direction, and the
  fingers key the hook on the string and open on release (the bow hand closes on a
  vertical stave with grip.close_hand).
Writes actions "bow_draw" (nock to anchor, 0.55 s), "bow_hold" (anchor loop) and
"bow_release" (loose and recover). The aim is the hero's forward (-Y).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402

AIM = Vector((0, -1, 0))
UP = Vector((0, 0, 1))
RIGHT = AIM.cross(UP)  # -X: the hero's right
TRUNK = (("Spine", 0.3), ("Chest", 0.35), ("UpperChest", 0.35))
TURN = math.radians(-50)  # left shoulder toward the target


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--base", default="idle", help="clip under the shot; idle_bowready (carry.py) starts the draw from the low ready")
    p.add_argument("--glb")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def ramp(f, a, b):
    return smooth((f - a) / (b - a)) if b > a else float(f >= a)


def frame3(a, b):
    """Right-handed orthonormal frame with x along a and z toward b. If b is (nearly) along
    a, z falls back to any perpendicular, so the result is always a rotation (a degenerate
    frame once produced a mirrored, squashed hand that fooled the wrist checks)."""
    x = a.normalized()
    z = b - x * b.dot(x)
    if z.length < 1e-4:
        z = x.orthogonal()
    z.normalize()
    return Matrix((x, z.cross(x), z)).transposed()


def set_world(pb, name, m):
    pb[name].matrix = m  # the rig sits at the world origin, so armature space = world
    bpy.context.view_layer.update()


def turn_about(pb, name, angle, axis=UP):
    b = pb[name]
    h = b.head.copy()
    m = Matrix.Translation(h) @ Matrix.Rotation(angle, 4, axis) @ Matrix.Translation(-h) @ b.matrix
    set_world(pb, name, m)


def swing(pb, name, new_dir):
    b = pb[name]
    cur = (b.tail - b.head).normalized()
    q = cur.rotation_difference(new_dir.normalized())
    m = q.to_matrix().to_4x4() @ Matrix.Translation(-b.head) @ b.matrix
    m.translation = b.head
    set_world(pb, name, m)


def two_bone(pb, side, wrist, pole, bones=("UpperArm", "LowerArm", "Hand")):
    up, lo = pb[side + bones[0]], pb[side + bones[1]]
    s = up.head.copy()
    l1, l2 = (lo.head - up.head).length, (pb[side + bones[2]].head - lo.head).length
    d = wrist - s
    dist = min(d.length, (l1 + l2) * 0.995)
    u = d.normalized()
    a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(l1 * l1 - a * a, 0.0))
    v = pole - s
    v = (v - u * v.dot(u)).normalized()
    elbow = s + u * a + v * h
    swing(pb, side + bones[0], elbow - s)
    swing(pb, side + bones[1], s + u * dist - pb[side + bones[1]].head)


def hand_axes(pb, side):
    knuck = sum((pb[side + f + "Proximal"].head for f in ("Index", "Middle", "Ring", "Little")), Vector()) / 4
    palm = (pb[side + "MiddleProximal"].matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
    across = (pb[side + "IndexProximal"].head - pb[side + "LittleProximal"].head).normalized()
    return knuck, across, palm


def orient_hand(pb, side, across_t, palm_t, weight):
    hb = pb[side + "Hand"]
    _, across, palm = hand_axes(pb, side)
    rot = frame3(across_t, palm_t) @ frame3(across, palm).transposed()
    q = Quaternion().slerp(rot.to_quaternion(), weight)
    m = q.to_matrix().to_4x4() @ hb.matrix
    m.translation = pb[side + "LowerArm"].tail
    set_world(pb, side + "Hand", m)


def straight_wrist(pb, side, knuckles, weight):
    """Keep the hand on the forearm's line (its rest set relative to the forearm) and let the
    forearm roll the knuckle line toward `knuckles`: the archer's straight wrist."""
    hb = pb[side + "Hand"]
    hb.rotation_quaternion = hb.rotation_quaternion.slerp(Quaternion(), weight)
    bpy.context.view_layer.update()
    fa = pb[side + "LowerArm"]
    f_dir = (fa.tail - fa.head).normalized()
    _, across, _ = hand_axes(pb, side)
    cur = (across - f_dir * across.dot(f_dir)).normalized()
    want = (knuckles - f_dir * knuckles.dot(f_dir)).normalized()
    ang = math.atan2(f_dir.dot(cur.cross(want)), cur.dot(want))
    turn_about(pb, side + "LowerArm", ang * weight, f_dir)


def curl(pb, side, prox, mid, dist, weight, thumb=None):
    for f in ("Index", "Middle", "Ring", "Little"):
        for seg, ang in zip(("Proximal", "Intermediate", "Distal"), (prox, mid, dist)):
            b = pb[side + f + seg]
            target = Quaternion((1, 0, 0), math.radians(ang))
            b.rotation_quaternion = b.rotation_quaternion.slerp(target, weight)
    if thumb:
        for seg, q in thumb.items():
            b = pb[side + "Thumb" + seg]
            b.rotation_quaternion = b.rotation_quaternion.slerp(q, weight)
    bpy.context.view_layer.update()


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    sc = bpy.context.scene
    vl = bpy.context.view_layer
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    base = bpy.data.actions[a.base]
    b0, b1 = (int(x) for x in base.frame_range)

    # timeline at 60 fps: nock 0-12, draw 12-33 (anchor), hold to 50, loose 50-53, recover to 90
    nock, draw, anchor, loose, done = 0, 12, 33, 50, 90
    bow_grip = {}

    def pose(f):
        rig.animation_data.action = base
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(b0 + f % (b1 - b0))
        vl.update()
        up = ramp(f, nock, draw) * (1 - ramp(f, loose + 8, done))  # whole shot weight
        pull = ramp(f, draw, anchor) * (1 - ramp(f, loose, loose + 3))
        after = ramp(f, loose, loose + 3) * (1 - ramp(f, loose + 10, done))  # snap back past the jaw
        for name, share in TRUNK:
            turn_about(pb, name, TURN * share * up)
        turn_about(pb, "Neck", -TURN * 0.45 * up)
        turn_about(pb, "Head", -TURN * 0.45 * up)
        sl, sr = pb["LeftUpperArm"].head.copy(), pb["RightUpperArm"].head.copy()
        # bow arm: straight at the target, shoulder height
        bow_w = sl + AIM * 0.50 + UP * 0.03 + RIGHT * 0.05
        cur_l = pb["LeftHand"].head.copy()
        two_bone(pb, "Left", cur_l.lerp(bow_w, up), sl + RIGHT * -0.4 + UP * -0.5)
        straight_wrist(pb, "Left", UP, up)
        # draw hand: string at brace height, then the jaw, then a short snap back
        string = bow_w - AIM * 0.14 + RIGHT * 0.02
        jaw = pb["Head"].head + AIM * 0.10 + RIGHT * 0.05 - UP * 0.05
        draw_w = string.lerp(jaw - AIM * 0.0, pull)
        draw_w = draw_w.lerp(jaw - AIM * 0.10 + RIGHT * 0.04, after)
        cur_r = pb["RightHand"].head.copy()
        two_bone(pb, "Right", cur_r.lerp(draw_w, up), sr - AIM * 1.0 + RIGHT * 0.1 - UP * 0.05)
        # an archer's wrists are straight (a cocked draw wrist measured 125-150 deg, 2026-12-20)
        straight_wrist(pb, "Right", UP, up)
        # fingers
        if bow_grip:
            for n, q in bow_grip.items():
                pb[n].rotation_quaternion = pb[n].rotation_quaternion.slerp(q, up)
            vl.update()
        hook = up * (1 - ramp(f, loose, loose + 2))
        curl(pb, "Right", 25, 80, 45, hook,
             {"Proximal": Quaternion((1, 0, 0), math.radians(40)), "Distal": Quaternion((1, 0, 0), math.radians(30))})
        opened = up * ramp(f, loose, loose + 2) * (1 - ramp(f, loose + 12, done))
        curl(pb, "Right", 5, 10, 8, opened)

    # fit the bow hand round a vertical stave once, at full draw
    rig.animation_data.action = base
    pose(anchor)
    knuck, across, palm = hand_axes(pb, "Left")
    r = 0.016
    centre = knuck + palm * (r + grip.PALM) - (knuck - pb["LeftHand"].head).normalized() * 0.012
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    bow_grip.update(grip.close_hand(rig, "Left", ("cyl", centre, UP, r)))

    def bake(name, f0, f1, loop=False):
        poses = []
        for f in range(f0, f1 + 1):
            pose(f)
            poses.append({b.name: b.matrix_basis.copy() for b in pb})
        old = bpy.data.actions.get(name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        rig.animation_data.action = act
        prev = {}
        for i, p in enumerate(poses):
            for b in pb:
                b.matrix_basis = p[b.name]
                q = b.rotation_quaternion
                if b.name in prev and q.dot(prev[b.name]) < 0:
                    b.rotation_quaternion = -q
                prev[b.name] = b.rotation_quaternion.copy()
                b.keyframe_insert("rotation_quaternion", frame=i, group=b.name)
                if b.name == "Hips":
                    b.keyframe_insert("location", frame=i, group=b.name)
        print(f"  {name}: {len(poses)} frames{' (loop)' if loop else ''}")
        return act

    bake("bow_draw", nock, anchor)
    bake("bow_hold", anchor, loose - 1, loop=True)
    bake("bow_release", loose, done)
    bake("bow_shot", nock, done)
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
