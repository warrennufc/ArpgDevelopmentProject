"""Weapon-ready carry for the upper body over captured locomotion: polearm across the front,
or bow up with the draw hand on the string.

    python tools/animation/carry.py --mode polearm --blend warrior_2h.blend --weapon MainHand_Sparth \
        --clips sword_idle,walk_heavy,run_heavy --out warrior_carry.blend
    python tools/animation/carry.py --mode bow --blend hero_keyed.blend \
        --clips idle,walk,run_jog_100style --out hero_bow_ready.blend

The legs, hips and trunk keep the captured motion; only the arms (and for the bow a part
of the trunk turn) are replaced, in the chest's frame, so the weapon still bobs and
twists with the stride. Writes "<clip>_carry" (polearm) or "<clip>_bowready" (bow).

- polearm: the main hand holds the shaft in front of the belly, the head points up and
  forward across to the main-hand side, the off hand holds lower toward the butt on the
  other side (the off-hand pose on the shaft comes from two_hand.py's grip target).
- bow: the bow arm holds the bow low in front, tipped forward; the draw hand rests on the
  string with the fingers hooked, ready to draw (M, 2026-12-20).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402
from key_bow import UP, curl, frame3, hand_axes, two_bone  # noqa: E402

FWD = Vector((0, -1, 0))
RIGHT = FWD.cross(UP)  # -X


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=("polearm", "bow"), required=True)
    p.add_argument("--blend", required=True)
    p.add_argument("--clips", required=True)
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--spacing", type=float, default=0.32, help="polearm: metres between the hands")
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def chest_frame(pb):
    """Chest position and a yaw-only frame (forward, right) that turns with the UpperChest."""
    m = pb["UpperChest"].matrix
    side = m.to_3x3() @ Vector((1, 0, 0))
    side.z = 0
    side.normalize()
    fwd = side.cross(UP)
    if fwd.dot(FWD) < 0:
        fwd, side = -fwd, -side
    return pb["UpperChest"].head.copy(), fwd, fwd.cross(UP)


def bake_clip(rig, base, name, pose_fn):
    sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
    f0, f1 = (int(x) for x in base.frame_range)
    poses = []
    for f in range(f0, f1 + 1):
        rig.animation_data.action = base
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(f)
        vl.update()
        pose_fn()
        poses.append({b.name: b.matrix_basis.copy() for b in pb})
    act = base.copy()
    act.name = name
    act.use_fake_user = True
    rig.animation_data.action = act
    prev = {}
    for i, p in enumerate(poses):
        sc.frame_set(f0 + i)
        for b in pb:
            b.matrix_basis = p[b.name]
            q = b.rotation_quaternion
            if b.name in prev and q.dot(prev[b.name]) < 0:
                b.rotation_quaternion = -q
            prev[b.name] = b.rotation_quaternion.copy()
            b.keyframe_insert("rotation_quaternion", frame=f0 + i, group=b.name)
    print(f"  {name}: {len(poses)} frames")


def rest_hands(rig):
    """Each hand's rest matrix, knuckle point, knuckle line and palm normal."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    out = {}
    for side in ("Left", "Right"):
        k, across, palm = hand_axes(pb, side)
        out[side] = (pb[side + "Hand"].matrix.copy(), k, across, palm)
    return out


def place_hand(pb, side, rest, across_t, palm_t, knuckle_t, pole):
    """Put a hand with its knuckle line along across_t, palm facing palm_t and knuckles at
    knuckle_t; the arm reaches it with the two-bone IK (elbow toward pole)."""
    m0, k0, across0, palm0 = rest[side]
    rot = frame3(across_t, palm_t) @ frame3(across0, palm0).transposed()
    m = (rot @ m0.to_3x3()).to_4x4()
    m.translation = knuckle_t - rot @ (k0 - m0.translation)
    two_bone(pb, side, m.translation, pole)
    pb[side + "Hand"].matrix = m
    bpy.context.view_layer.update()


def polearm(rig, a):
    """Low guard: shaft pointing forward and up in front of the body, head ahead of the
    hero, main hand forward on the shaft, off hand behind it at the belly; both palms
    wrap the shaft from below and the thumbs point at the head."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    weapon = bpy.data.objects[a.weapon]
    rest = rest_hands(rig)
    hand_rest = pb["RightHand"].matrix.copy()
    k, across_r, palm_r = hand_axes(pb, "Right")
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, d, _, _ = grip.pca(verts)  # a long weapon: its main axis is the shaft
    c = centroid + d * (k - centroid).dot(d)  # where the main hand sits on it
    r = 0.019
    far = [p for p in verts if abs((p - c).dot(d)) > 0.25]
    spread = {s: max((((p - c) - d * (p - c).dot(d)).length for p in far if (p - c).dot(d) * s > 0), default=0)
              for s in (1, -1)}
    to_head = d if spread[1] > spread[-1] else -d
    thumb = 1.0 if across_r.dot(to_head) > 0 else -1.0  # knuckle line vs head, kept for both hands
    hr = hand_rest.to_3x3()
    head_l, palm_l, c_l = hr.inverted() @ to_head, hr.inverted() @ palm_r, hand_rest.inverted() @ c

    def pose():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD * 2).normalized()  # a little of the chest's twist, mostly the way we go
        right = fwd.cross(UP)
        s_dir = (fwd * 0.80 + UP * 0.50 + right * 0.20).normalized()
        below = (-UP + s_dir * s_dir.dot(UP)).normalized()  # under the shaft
        main_pt = chest + fwd * 0.40 + right * 0.10 - UP * 0.32
        off_pt = main_pt - s_dir * a.spacing
        # main hand: palm up under the shaft, the weapon follows the hand
        p_main = (-below + right * 0.6)
        p_main = (p_main - s_dir * p_main.dot(s_dir)).normalized()
        rot = frame3(s_dir, p_main) @ frame3(head_l, palm_l).transposed()
        hand = rot.to_4x4()
        hand.translation = main_pt - rot @ c_l
        sr = pb["RightUpperArm"].head.copy()
        two_bone(pb, "Right", hand.translation, sr + right * 0.3 - UP * 0.4 + fwd * 0.05)
        pb["RightHand"].matrix = hand
        vl.update()
        # off hand: from below and the left, knuckles along the shaft, thumb toward the head
        p_off = (-below - right * 0.6)
        p_off = (p_off - s_dir * p_off.dot(s_dir)).normalized()
        m0, k0, across0, palm0 = rest["Left"]
        hand_dir = (k0 - m0.translation).normalized()
        rot_l = frame3(s_dir * thumb, p_off) @ frame3(across0, palm0).transposed()
        k_t = off_pt - p_off * (r + grip.PALM) + (rot_l @ hand_dir) * 0.012
        sl = pb["LeftUpperArm"].head.copy()
        place_hand(pb, "Left", rest, s_dir * thumb, p_off, k_t, sl - right * 0.3 - UP * 0.4 + fwd * 0.05)

    for clip in a.clips.split(","):
        bake_clip(rig, bpy.data.actions[clip], clip + "_carry", pose)


def bow(rig, a):
    """Low ready: bow upright in front of the belly, tipped forward, arrow pointing ahead
    and down; the draw hand hooks the string just in front of the body."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    bow_grip = {}
    state = {}

    def pose():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD * 2).normalized()
        right = fwd.cross(UP)
        aim = (fwd - UP * 0.25).normalized()
        stave = (UP + fwd * 0.45 + right * 0.25)
        stave = (stave - aim * stave.dot(aim)).normalized()
        side = aim.cross(stave).normalized()  # points to the hero's right
        g = chest + fwd * 0.45 - UP * 0.17 - right * 0.04  # bow grip, in front of the stomach
        r = 0.016
        sl, sr = pb["LeftUpperArm"].head.copy(), pb["RightUpperArm"].head.copy()
        # bow hand: knuckles up the stave, palm toward the string side (the hero's right)
        m0, k0, across0, palm0 = rest["Left"]
        hd = (k0 - m0.translation).normalized()
        rot_l = frame3(stave, side) @ frame3(across0, palm0).transposed()
        k_l = g - side * (r + grip.PALM) + (rot_l @ hd) * 0.012
        place_hand(pb, "Left", rest, stave, side, k_l, sl - right * 0.35 - UP * 0.45 + fwd * 0.05)
        # draw hand: fingers hooked on the string, palm toward the bow (the hero's left)
        string = g - aim * 0.16
        k_r = string - aim * 0.035 + stave * 0.01
        place_hand(pb, "Right", rest, stave, -side, k_r, sr + right * 0.35 - UP * 0.45 - fwd * 0.05)
        if bow_grip:
            for n, q in bow_grip.items():
                pb[n].rotation_quaternion = q
            vl.update()
        curl(pb, "Right", 25, 75, 40, 1.0,
             {"Proximal": Quaternion((1, 0, 0), math.radians(40)), "Distal": Quaternion((1, 0, 0), math.radians(30))})
        state.update(centre=g, stave=stave)

    base = bpy.data.actions[a.clips.split(",")[0]]
    rig.animation_data.action = base
    bpy.context.scene.frame_set(int(base.frame_range[0]))
    vl.update()
    pose()
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    bow_grip.update(grip.close_hand(rig, "Left", ("cyl", state["centre"], state["stave"], 0.016)))
    for clip in a.clips.split(","):
        bake_clip(rig, bpy.data.actions[clip], clip + "_bowready", pose)


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    (polearm if a.mode == "polearm" else bow)(rig, a)
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
