"""Two-handed hold: lock the off hand onto a long weapon's shaft through every clip.

    python tools/animation/two_hand.py --blend hero_grips.blend --weapon MainHand_Sparth \
        --clips run_heavy,walk_heavy,sword_idle,sword_a_heavy --out hero_2h.blend [--glb hero_2h.glb]

Run it after grip.py has seated the weapon in the main hand. Then:
1. Find the shaft through the main hand (PCA of the nearby vertices) and which way the
   head is (the end with the widest cross-section). The off hand goes `--spacing` metres
   down the shaft toward the butt, knuckles along the shaft and palm toward it, with the
   same thumb direction as the main hand.
2. An empty on the weapon marks that hand pose, so it rides with the swing. The off arm
   reaches it with a two-bone IK and the hand copies its transform.
3. For each clip, the constrained arm is baked into "<clip>_2h" (the source clip is left
   alone), and the off hand's fingers are curled onto the shaft with grip.close_hand. The
   two hands' grips are saved together as "grip_<weapon>_2h".
"""
import argparse
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402

ARM = ("UpperArm", "LowerArm", "Hand")


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapon", required=True)
    p.add_argument("--clips", required=True)
    p.add_argument("--spacing", type=float, default=0.30, help="metres between the two grips")
    p.add_argument("--slide", type=float, default=0.0,
                   help="first move the weapon this far through the main hand toward its head, "
                        "so the hand holds further down the shaft")
    p.add_argument("--out", required=True)
    p.add_argument("--glb")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def frame(a, b):
    """Orthonormal 3x3 basis from a primary and a secondary direction."""
    x = a.normalized()
    z = (b - x * b.dot(x)).normalized()
    return Matrix((x, z.cross(x), z)).transposed()


def hand_info(rig, side):
    pb, rw = rig.pose.bones, rig.matrix_world
    knuck = sum((rw @ pb[side + f + "Proximal"].head for f in ("Index", "Middle", "Ring", "Little")), Vector()) / 4
    head = rw @ pb[side + "Hand"].head
    palm_n = (rw.to_3x3() @ pb[side + "MiddleProximal"].matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
    across = (rw @ pb[side + "IndexProximal"].head - rw @ pb[side + "LittleProximal"].head).normalized()
    return knuck, head, (knuck - head).normalized(), palm_n, across


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    vl = bpy.context.view_layer
    rig = bpy.data.objects["mocap_rig"]
    pb = rig.pose.bones
    weapon = bpy.data.objects[a.weapon]
    main_side = "Right" if weapon.parent_bone.startswith("Right") else "Left"
    off = "Left" if main_side == "Right" else "Right"
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()

    # the shaft through the main hand
    k_m, _, _, _, across_m = hand_info(rig, main_side)
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    near = [p for p in verts if (p - k_m).length < 0.06]
    c, d, _, _ = grip.pca(near)
    r = sorted(((p - c) - d * (p - c).dot(d)).length for p in near)[len(near) // 2]

    def spread(sign):  # widest cross-section beyond 25 cm on one side of the hand
        far = [p for p in verts if (p - c).dot(d) * sign > 0.25]
        return max((((p - c) - d * (p - c).dot(d)).length for p in far), default=0.0)

    to_head = d if spread(1) > spread(-1) else -d
    if a.slide:
        weapon.matrix_world = Matrix.Translation(to_head * a.slide) @ weapon.matrix_world
        vl.update()
        verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    room = max((p - c).dot(-to_head) for p in verts)  # shaft left below the main hand
    u = -to_head if room > a.spacing + 0.08 else to_head
    g_off = c + u * a.spacing
    print(f"shaft r={r * 100:.1f} cm, {room:.2f} m below the main hand; off hand goes "
          f"{'down toward the butt' if u.dot(to_head) < 0 else 'up toward the head'}")

    # off-hand pose on the shaft: knuckles along it (thumb the same way as the main hand),
    # palm facing it from the shoulder side
    knuck, head, hand_dir, palm_n, across = hand_info(rig, off)
    sign = 1.0 if across_m.dot(d) > 0 else -1.0
    shoulder = rig.matrix_world @ pb[off + "UpperArm"].head
    to_shaft = g_off - shoulder
    n = (to_shaft - d * to_shaft.dot(d)).normalized()
    rot = frame(d * sign, n) @ frame(across, palm_n).transposed()
    k_new = g_off - n * (r + grip.PALM) + (rot @ hand_dir) * 0.012
    hand_world = rig.matrix_world @ pb[off + "Hand"].matrix
    m = rot.to_4x4() @ Matrix.Translation(-head) @ hand_world
    m.translation = k_new - rot @ (knuck - head)
    target = bpy.data.objects.new(off + "Grip_" + a.weapon, None)
    bpy.context.scene.collection.objects.link(target)
    target.parent = weapon
    target.matrix_world = m
    vl.update()

    ik = pb[off + "LowerArm"].constraints.new("IK")
    ik.target, ik.chain_count, ik.use_tail = target, 2, True
    ct = pb[off + "Hand"].constraints.new("COPY_TRANSFORMS")
    ct.target = target
    vl.update()

    # off-hand fingers onto the shaft (the hand is pinned to the target, so this holds for
    # every frame); merge with the main hand's grip
    shape = ("cyl", g_off, d, r)
    off_grip = grip.close_hand(rig, off, shape)
    both = {}
    src = bpy.data.actions.get("grip_" + a.weapon)
    if src:
        for layer in src.layers:
            for st in layer.strips:
                for bag in st.channelbags:
                    for fc in bag.fcurves:
                        bn = fc.data_path.split('"')[1]
                        both.setdefault(bn, [1, 0, 0, 0])[fc.array_index] = fc.keyframe_points[0].co[1]
    act = bpy.data.actions.new("grip_" + a.weapon + "_2h")
    act.use_fake_user = True
    rig.animation_data.action = act
    for bn, q in list(both.items()) + [(k, list(v)) for k, v in off_grip.items()]:
        pb[bn].rotation_quaternion = q
        pb[bn].keyframe_insert("rotation_quaternion", frame=0, group=bn)
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)

    # bake the constrained off arm into a copy of each clip
    sc = bpy.context.scene
    names = [off + x for x in ARM]
    for clip in a.clips.split(","):
        base = bpy.data.actions[clip]
        rig.animation_data.action = base
        f0, f1 = (int(x) for x in base.frame_range)
        poses = []
        for f in range(f0, f1 + 1):
            sc.frame_set(f)
            poses.append([pb[n].matrix.copy() for n in names])
        new = base.copy()
        new.name = clip + "_2h"
        new.use_fake_user = True
        rig.animation_data.action = new
        for con in (ik, ct):
            con.mute = True
        prev = {}
        for i, f in enumerate(range(f0, f1 + 1)):
            sc.frame_set(f)
            for n, mat in zip(names, poses[i]):
                pb[n].matrix = mat
                vl.update()
                q = pb[n].rotation_quaternion
                if n in prev and q.dot(prev[n]) < 0:  # keep quaternion signs continuous
                    pb[n].rotation_quaternion = -q
                prev[n] = pb[n].rotation_quaternion.copy()
                pb[n].keyframe_insert("rotation_quaternion", frame=f, group=n)
        for con in (ik, ct):
            con.mute = False
        print(f"  {clip}_2h: {f1 - f0 + 1} frames")
    for b, con in ((pb[off + "LowerArm"], ik), (pb[off + "Hand"], ct)):
        b.constraints.remove(con)
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    if a.glb:
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        for o in rig.children_recursive:
            o.select_set(o.type != "EMPTY")
        bpy.ops.export_scene.gltf(filepath=a.glb, export_format="GLB", use_selection=True,
                                  export_animation_mode="ACTIONS", export_force_sampling=True)


if __name__ == "__main__":
    main()
