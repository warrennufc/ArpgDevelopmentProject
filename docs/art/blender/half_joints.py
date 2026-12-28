"""Add half-joint helper bones to the hero and bake them into every clip.

Usage (bpy venv):
  python -I half_joints.py -- IN.glb OUT.glb

IN.glb is the castaway body or an all-clips glb (castaway_mocap_clips.glb).
* Adds LeftElbowHalf, LeftWristHalf, LeftKneeHalf (and Right) unless the rig
  already has them: each sits on its joint, is parented to the upper bone and
  has the lower bone's rest orientation.
* Moves part of every skinned mesh's joint-ring weight onto the helper
  (tools/art/half_joint_math.split_weights), so body, shirt, breeches and boots
  all bend the same way.
* Adds three shoulder helpers per side (ShoulderHalf, ArmUnrolled, ArmHalfRolled)
  and shares the chest and UpperArm weights out over them, evened out over the
  mesh first (tools/art/shoulder_math). Skin close under a Chest_ garment takes
  the garment's weights there, so it cannot come through the cloth.
* For every action, first shares any big roll of the hand or forearm with
  the bone above it (half_joint_math.spread_roll, hand and weapon unchanged),
  then keys each helper at half the lower bone's rotation on
  every frame (half_joint_math.half_rotation), and the shoulder helpers from the
  UpperArm (shoulder_math.helper_rotations). In the game JointHelpers
  (scripts/art/joint_helpers.gd) sets them all from the final pose instead.
Run it after any clip retarget, last step before the glb goes to Godot.
"""

import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc
from mathutils.kdtree import KDTree

_REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
sys.path.insert(0, os.path.join(_REPO, "tools", "art"))
import half_joint_math as hj  # noqa: E402
import shoulder_math as sh  # noqa: E402

ELBOW = (0.07, 0.12)  # metres from the elbow: the arm's weights are evened out in full, then not at all
ELBOW_PASSES = 3  # more takes the arm's roundness at a hard bend
ALL_HELPERS = {**hj.HELPERS, **sh.HELPERS}


def find_rig():
    rigs = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    if len(rigs) != 1:
        raise SystemExit("expected one armature, found %d" % len(rigs))
    return rigs[0]


def skinned_meshes(rig):
    return [
        o
        for o in bpy.data.objects
        if o.type == "MESH" and any(m.type == "ARMATURE" and m.object == rig for m in o.modifiers)
    ]


def add_bones(rig):
    """Create missing helpers; return the names that were added."""
    missing = [h for h in ALL_HELPERS if h not in rig.data.bones]
    if not missing:
        return []
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    ebs = rig.data.edit_bones
    for name in missing:
        parent, child = ALL_HELPERS[name]
        eb = ebs.new(name)
        eb.head, eb.tail, eb.roll = ebs[child].head, ebs[child].tail, ebs[child].roll
        eb.length = ebs[child].length * 0.5
        eb.parent = ebs[parent]
        eb.use_connect = False
        eb.use_deform = True
    bpy.ops.object.mode_set(mode="OBJECT")
    for name in missing:
        rig.pose.bones[name].rotation_mode = "QUATERNION"
    return missing


def read_group(obj, name):
    w = np.zeros(len(obj.data.vertices))
    vg = obj.vertex_groups.get(name)
    if vg is None:
        return w
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group == vg.index:
                w[v.index] = g.weight
    return w


def write_group(obj, name, w):
    vg = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
    for i, x in enumerate(w):
        if x > 1e-4:
            vg.add([i], float(x), "REPLACE")
        else:
            vg.remove([i])


def reweight(rig, meshes, helpers):
    rest = rig.data
    mw = rig.matrix_world
    for obj in meshes:
        co = np.array([obj.matrix_world @ v.co for v in obj.data.vertices])
        for name in helpers:
            parent, child = hj.HELPERS[name]
            joint = np.array(mw @ rest.bones[child].head_local)
            radius = hj.reach(rest.bones[parent].length, rest.bones[child].length)
            dist = np.linalg.norm(co - joint, axis=1)
            wp, wc = read_group(obj, parent), read_group(obj, child)
            if not (wp + wc).any():
                continue
            wp, wc, wh = hj.split_weights(wp, wc, dist, radius)
            write_group(obj, parent, wp)
            write_group(obj, child, wc)
            write_group(obj, name, wh)


def read_weights(obj, names):
    """One row per vertex, one column per bone in names."""
    w = np.zeros((len(obj.data.vertices), len(names)))
    column = {obj.vertex_groups[n].index: i for i, n in enumerate(names) if n in obj.vertex_groups}
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group in column:
                w[v.index, column[g.group]] = g.weight
    return w


def welded_edges(obj):
    """Edges between places instead of vertices (a glb splits vertices along UV seams), and each vertex's place."""
    co = np.array([v.co for v in obj.data.vertices])
    _, place = np.unique(np.round(co, 5), axis=0, return_inverse=True)
    place = place.ravel()
    edges = np.sort(place[np.array([e.vertices[:] for e in obj.data.edges])], axis=1)
    return np.unique(edges[edges[:, 0] != edges[:, 1]], axis=0), place


def join_layers(values, co):
    """Average the places within LAYER_GAP of each other: the inside and outside of thick cloth move as one."""
    tree = KDTree(len(co))
    for i, p in enumerate(co):
        tree.insert(p, i)
    tree.balance()
    return np.array([values[[i for _, i, _ in tree.find_range(p, sh.LAYER_GAP)]].mean(axis=0) for p in co])


def even_elbows(rig, body):
    """Even out the bare arm's own weights round the elbow before the helper takes its share. They step from
    ring to ring, which a thinned arm hid and a whole one shows as a dent on the inside of the bend."""
    names = [b.name for b in rig.data.bones]
    w = read_weights(body, names)
    old = w.copy()
    co = np.array([rig.matrix_world.inverted() @ body.matrix_world @ v.co for v in body.data.vertices])
    edges, place = welded_edges(body)
    even = np.zeros((place.max() + 1, len(names)))
    even[place] = w
    even = sh.smooth(even, edges, ELBOW_PASSES)[place]
    for side in sh.SIDES:
        away = np.linalg.norm(co - np.array(rig.data.bones[side + "LowerArm"].head_local), axis=1)
        near = 1.0 - hj.smoothstep((away - ELBOW[0]) / (ELBOW[1] - ELBOW[0]))
        w += (even - w) * near[:, None]
    for i in np.flatnonzero(np.abs(w - old).max(axis=0) > 1e-6):
        write_group(body, names[i], w[:, i])


def shoulder_weights(rig, obj, names):
    """The mesh's weights with both shoulders handed on to the helpers, and how close each vertex is to one."""
    w = read_weights(obj, names)
    co = np.array([rig.matrix_world.inverted() @ obj.matrix_world @ v.co for v in obj.data.vertices])
    edges, place = welded_edges(obj)
    places = np.zeros((place.max() + 1, 3))
    places[place] = co
    nearness = np.zeros(len(w))
    for side in sh.SIDES:
        bone = rig.data.bones[side + "UpperArm"]
        joint = np.array(bone.head_local)
        to_elbow = np.array(rig.data.bones[side + "LowerArm"].head_local) - joint
        near = 1.0 - hj.smoothstep((np.linalg.norm(co - joint, axis=1) - sh.REGION[0]) / (sh.REGION[1] - sh.REGION[0]))
        nearness = np.maximum(nearness, near)
        even = np.zeros((place.max() + 1, len(names)))
        even[place] = w
        w += (join_layers(sh.smooth(even, edges), places)[place] - w) * near[:, None]
        arm = names.index(side + "UpperArm")
        steps = [names.index(side + step) for step in sh.STEPS]
        beyond = [names.index(side + b) for b in ("LowerArm", "ElbowHalf", "Hand", "WristHalf")]
        chest = [i for i in range(len(names)) if i not in (arm, *steps, *beyond)]
        rows = w[:, arm] > 1e-4
        on_chest = w[:, chest].sum(axis=1)
        along = (co - joint) @ to_elbow / (to_elbow @ to_elbow)
        new_chest, *helpers, new_arm = sh.split_arm(on_chest, w[:, arm], along)
        scale = new_chest / np.maximum(on_chest, 1e-9)
        w[np.ix_(rows, chest)] *= scale[rows, None]
        for i, x in zip((*steps, arm), (*helpers, new_arm)):
            w[rows, i] = x[rows]
    return w, nearness


def part_layers(rig, garment, nearness):
    """Move the inner side of thick cloth a little further in near the shoulder, or it cuts through the
    outer side when the arm swings far. Inner means its normal points at the bones."""
    bones = rig.data.bones
    lines = [(bones["Chest"].head_local, bones["Neck"].head_local)]
    for side in sh.SIDES:
        joint = bones[side + "UpperArm"].head_local
        lines += [(bones["UpperChest"].tail_local, joint), (joint, bones[side + "LowerArm"].head_local)]
    to_rig = rig.matrix_world.inverted() @ garment.matrix_world
    edges, place = welded_edges(garment)
    normals = np.zeros((place.max() + 1, 3))
    np.add.at(normals, place, np.array([v.normal for v in garment.data.vertices]))
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    places = np.zeros((len(normals), 3))
    places[place] = [to_rig @ v.co for v in garment.data.vertices]
    turns = (normals[edges[:, 0]] * normals[edges[:, 1]]).sum(axis=1) < 0.2  # outside meets inside: a hem
    hems = np.unique(edges[turns])
    hem = KDTree(len(hems))
    for i in hems:
        hem.insert(places[i], int(i))
    hem.balance()
    for v in garment.data.vertices:
        if nearness[v.index] <= 0.0:
            continue
        p = to_rig @ v.co
        to_hem = hem.find(p)[2] if len(hems) else sh.HEM[1]
        clear = hj.smoothstep((to_hem - sh.HEM[0]) / (sh.HEM[1] - sh.HEM[0]))
        out = (to_rig.to_3x3() @ Vector(normals[place[v.index]])).normalized()
        feet = []
        for a, b in lines:
            t = min(max((p - a).dot(b - a) / (b - a).length_squared, 0.0), 1.0)
            feet.append(a.lerp(b, t))
        inward = min(feet, key=lambda f: (f - p).length) - p
        facing = max(0.0, out.dot(inward.normalized()))
        v.co = to_rig.inverted() @ (p + out * sh.PART * clear * min(1.0, 2.0 * nearness[v.index]) * hj.smoothstep(facing / 0.4))


def follow_garments(body, weights, garments):
    """Skin close under a garment near the shoulder takes the weights of the cloth over it, and
    is tucked in a little: its triangles are larger than the cloth's, so their middles would show."""
    w, nearness = weights[body]
    to_world = body.matrix_world
    trees = []
    for g in garments:
        co = [g.matrix_world @ v.co for v in g.data.vertices]
        faces = [tuple(p.vertices) for p in g.data.polygons]
        trees.append((BVHTree.FromPolygons(co, faces), co, faces, weights[g][0]))
    for i in np.flatnonzero(nearness > 0.0):
        p = to_world @ body.data.vertices[int(i)].co
        hits = [(t[0].find_nearest(p, sh.COVER_GAP[1]), t) for t in trees]
        hits = [h for h in hits if h[0][0] is not None]
        if not hits:
            continue
        (at, normal, face, gap), (_, co, faces, cloth) = min(hits, key=lambda h: h[0][3])
        corners = faces[face]
        bary = np.array(poly_3d_calc([Vector(co[c]) for c in corners], at))
        # skin beside a hem or collar, not under it, is reached sideways: it keeps its own weights
        beside = ((p - at) - normal * (p - at).dot(normal)).length
        s = nearness[i] * (1.0 - hj.smoothstep((gap - sh.COVER_GAP[0]) / (sh.COVER_GAP[1] - sh.COVER_GAP[0])))
        s *= 1.0 - hj.smoothstep((beside - sh.BESIDE[0]) / (sh.BESIDE[1] - sh.BESIDE[0]))
        w[i] += (bary @ cloth[list(corners)] - w[i]) * s
        # away from the cloth, whose nearest face is its inner side (facing the skin) or, if it is one sheet, its back
        p += normal * (sh.TUCK * s if (p - at).dot(normal) > 0.0 else -sh.TUCK * s)
        body.data.vertices[int(i)].co = to_world.inverted() @ p


def reweight_shoulders(rig, meshes):
    names = [b.name for b in rig.data.bones]
    meshes = [o for o in meshes if any(s + "UpperArm" in o.vertex_groups for s in sh.SIDES)]
    weights = {o: shoulder_weights(rig, o, names) for o in meshes}
    garments = [o for o in meshes if o.name.startswith("Chest_")]
    for g in garments:
        part_layers(rig, g, weights[g][1])
    for o in meshes:
        if o.name == "Body" and garments:
            follow_garments(o, weights, garments)
    for o, (w, nearness) in weights.items():
        old = read_weights(o, names)
        new = sh.limit_influences(w)
        rows = np.abs(new - old).max(axis=1) > 1e-6
        for i in np.flatnonzero((new[rows] > 0).any(axis=0) | (old[rows] > 0).any(axis=0)):
            vg = o.vertex_groups.get(names[i]) or o.vertex_groups.new(name=names[i])
            for v in np.flatnonzero(rows):
                if new[v, i] > 1e-4:
                    vg.add([int(v)], float(new[v, i]), "REPLACE")
                elif old[v, i] > 0:
                    vg.remove([int(v)])


def bake(rig):
    ad = rig.animation_data or rig.animation_data_create()
    muted = [(t, t.mute) for t in ad.nla_tracks]
    for t, _ in muted:
        t.mute = True
    keep = ad.action
    scn = bpy.context.scene
    rest_rel = {}
    for parent, child, _ in hj.SPREAD:
        m = rig.data.bones[parent].matrix_local.to_3x3().inverted() @ rig.data.bones[child].matrix_local.to_3x3()
        rest_rel[child] = tuple(m.to_quaternion())
    bones = sorted({b for parent, child, _ in hj.SPREAD for b in (parent, child)} | {c for _, c in ALL_HELPERS.values()})
    neutral = {
        s: sh.neutral_in_bone(np.array(rig.data.bones[s + "UpperArm"].matrix_local.to_3x3()), s) for s in sh.SIDES
    }
    for act in bpy.data.actions:
        ad.action = act
        f0, f1 = (int(round(x)) for x in act.frame_range)
        frames = range(f0, f1 + 1)
        # Read the whole clip first. Keying while reading would feed a new key into the next
        # frame of a sparsely keyed clip, and a still pose would creep (shield_idle, #168).
        tracks = {b: [] for b in bones}
        for f in frames:
            scn.frame_set(f)
            for b in bones:
                tracks[b].append(tuple(rig.pose.bones[b].matrix_basis.to_quaternion()))
        spread = hj.spread_clip(tracks, rest_rel)
        tracks.update(spread)
        for name, (_, child) in hj.HELPERS.items():
            spread[name] = [hj.half_rotation(*q) for q in tracks[child]]
        for side in sh.SIDES:
            poses = [sh.helper_rotations(q, neutral[side]) for q in tracks[side + "UpperArm"]]
            spread.update({side + step: list(quats) for step, quats in zip(sh.STEPS, zip(*poses))})
        for name, quats in spread.items():
            pb = rig.pose.bones[name]
            pb.rotation_mode = "QUATERNION"
            for f, q in zip(frames, quats):
                pb.rotation_quaternion = q
                pb.keyframe_insert("rotation_quaternion", frame=f, group=name)
    ad.action = keep
    for t, m in muted:
        t.mute = m


def main():
    argv = sys.argv[sys.argv.index("--") + 1 :]
    src, dst = argv[0], argv[1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    rig = find_rig()
    meshes = skinned_meshes(rig)
    added = add_bones(rig)
    if added:
        for body in [o for o in meshes if any(m.name.startswith("Skin") for m in o.data.materials if m)]:
            even_elbows(rig, body)
        reweight(rig, meshes, [h for h in added if h in hj.HELPERS])
    if any(h in sh.HELPERS for h in added):
        reweight_shoulders(rig, meshes)
    bake(rig)
    print("half_joints: added %s, reweighted %d meshes, baked %d actions" % (added, len(meshes), len(bpy.data.actions)))
    bpy.ops.object.select_all(action="DESELECT")
    for o in [rig] + [c for c in rig.children_recursive]:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=dst,
        export_format="GLB",
        use_selection=True,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
    )


if __name__ == "__main__":
    main()
