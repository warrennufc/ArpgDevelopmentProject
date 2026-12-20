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
from key_bow import UP, curl, frame3, hand_axes, turn_about, two_bone  # noqa: E402

FWD = Vector((0, -1, 0))
RIGHT = FWD.cross(UP)  # -X


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=("polearm", "bow"), required=True)
    p.add_argument("--blend", required=True)
    p.add_argument("--clips", required=True)
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--spacing", type=float, default=0.38, help="polearm: metres between the hands")
    p.add_argument("--butt", type=float, default=0.20, help="polearm: main hand's distance from the haft's end")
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


def knuckles_for(side, across, palm, shaft_pt, r):
    """Knuckle point that puts a shaft of radius r (through shaft_pt) in the palm."""
    hand_dir = palm.cross(across) if side == "Right" else across.cross(palm)
    return shaft_pt - palm * (r + grip.PALM) + hand_dir.normalized() * 0.012


def shaft_geometry(weapon):
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, d, _, _ = grip.pca(verts)  # a long weapon: its main axis is the shaft
    t = [(p - centroid).dot(d) for p in verts]
    lo, hi = min(t), max(t)

    def spread(sel):
        pts = [p for p, x in zip(verts, t) if sel(x)]
        return max((((p - centroid) - d * (p - centroid).dot(d)).length for p in pts), default=0.0)

    to_head = d if spread(lambda x: x > hi - 0.35) > spread(lambda x: x < lo + 0.35) else -d
    tt = [(p - centroid).dot(to_head) for p in verts]
    top = max(tt)
    head_pts = [p for p, x in zip(verts, tt) if x > top - 0.35]
    hc = sum(head_pts, Vector()) / len(head_pts)
    blade = (hc - centroid) - to_head * (hc - centroid).dot(to_head)
    return centroid, to_head, blade.normalized(), min(tt)


def polearm(rig, a):
    """Two-handed guard, the stance ARPG heavy-weapon users idle and move in: rear (main)
    hand low at the right hip near the end of the haft, front (off) hand ahead of the
    stomach, the haft rising across the front of the body so the head stands ahead of
    the off shoulder, blade facing forward. Both thumbs point up the haft, knuckles
    forward, like a bat grip.

    The weapon is first re-seated in the main hand the way a hammer grip holds an axe:
    haft along the knuckle line (thumb toward the head), blade in line with the
    knuckles, the hand `--butt` metres from the end of the haft."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    weapon = bpy.data.objects[a.weapon]
    rest = rest_hands(rig)
    r = 0.019
    m0, k0, across0, palm0 = rest["Right"]
    hand_dir0 = palm0.cross(across0).normalized()
    centroid, to_head, blade, t_butt = shaft_geometry(weapon)
    q = centroid + to_head * (t_butt + a.butt)
    seat = k0 - hand_dir0 * 0.012 + palm0 * (r + grip.PALM)
    rot = frame3(across0, hand_dir0) @ frame3(to_head, blade).transposed()
    weapon.matrix_world = Matrix.Translation(seat) @ rot.to_4x4() @ Matrix.Translation(-q) @ weapon.matrix_world
    vl.update()
    for fb in [b for b in pb if any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    grips = grip.close_hand(rig, "Right", ("cyl", seat, across0, r))
    state = {}

    def pose():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        right = fwd.cross(UP)
        p_r = chest + fwd * 0.20 + right * 0.17 - UP * 0.42  # rear hand by the right hip
        s_dir = (fwd * 0.55 + UP * 0.65 - right * 0.52).normalized()  # up, ahead, across to the left
        p_l = p_r + s_dir * a.spacing
        blade_t = (fwd - s_dir * fwd.dot(s_dir)).normalized()
        palm_r = s_dir.cross(blade_t).normalized()
        sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
        place_hand(pb, "Right", rest, s_dir, palm_r, knuckles_for("Right", s_dir, palm_r, p_r, r),
                   sr + right * 0.25 - UP * 0.35 - fwd * 0.25)
        place_hand(pb, "Left", rest, s_dir, -palm_r, knuckles_for("Left", s_dir, -palm_r, p_l, r),
                   sl - right * 0.35 - UP * 0.35 - fwd * 0.05)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        vl.update()
        state.update(p_l=p_l, s=s_dir)

    first = bpy.data.actions[a.clips.split(",")[0]]
    rig.animation_data.action = first
    bpy.context.scene.frame_set(int(first.frame_range[0]))
    vl.update()
    pose()
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    grips.update(grip.close_hand(rig, "Left", ("cyl", state["p_l"], state["s"], r)))
    # one finger pose for both hands, for Godot's grip layer
    old = bpy.data.actions.get("grip_" + a.weapon + "_2h")
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new("grip_" + a.weapon + "_2h")
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in grips.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    # attack clips baked on the old seat no longer match the weapon: drop them
    for x in [x for x in bpy.data.actions if x.name.endswith("_2h") and not x.name.startswith("grip_")]:
        bpy.data.actions.remove(x)
    for clip in a.clips.split(","):
        bake_clip(rig, bpy.data.actions[clip], clip + "_carry", pose)


def bow(rig, a):
    """Archery low ready: body a little side-on, bow arm reaching down and forward almost
    straight, bow upright with a slight cant, arrow nocked and pointing at the ground
    ahead, the draw hand hooked on the string in front of the body. From here the draw
    goes straight up to the anchor."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    bow_grip = {}
    state = {}

    def pose():
        for name, share in (("Spine", 0.3), ("Chest", 0.35), ("UpperChest", 0.35)):
            turn_about(pb, name, math.radians(-20) * share)
        turn_about(pb, "Neck", math.radians(10))
        turn_about(pb, "Head", math.radians(10))
        chest, fwd, right = chest_frame(pb)
        fwd, right = FWD, RIGHT  # the arrow points the way the hero faces
        aim = (fwd - UP * 0.8).normalized()
        sl, sr = pb["LeftUpperArm"].head.copy(), pb["RightUpperArm"].head.copy()
        g = sl + aim * 0.56 + right * 0.08  # bow grip, arm nearly straight
        stave = UP + fwd * 0.8 + right * 0.25
        stave = (stave - aim * stave.dot(aim)).normalized()
        side = aim.cross(stave).normalized()  # the hero's right
        r = 0.016
        # bow hand: knuckles up the stave, palm toward the hero's right
        place_hand(pb, "Left", rest, stave, side, knuckles_for("Left", stave, side, g, r),
                   sl - right * 0.35 - UP * 0.3 - fwd * 0.2)
        # draw hand: hooked on the string at the nock, fingers toward the bow
        nock = g - aim * 0.17
        palm_r = -(aim.cross(stave)).normalized()  # right hand: palm = -(hand_dir x across)
        k_r = nock - aim * 0.035 + stave * 0.012
        place_hand(pb, "Right", rest, stave, palm_r, k_r, sr + right * 0.3 - UP * 0.4 + fwd * 0.05)
        if bow_grip:
            for n, qq in bow_grip.items():
                pb[n].rotation_quaternion = qq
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
