"""Emberfall auto-rig: put any humanoid mesh, or any worn item, on our 56-bone skeleton.

Used by import_asset.py; also runnable on its own:
python autorig.py IN.glb OUT.glb BODY_BLEND [--kind mob|gear] [--report report.json]

How it works (no hand placement, no bone heat):
1. Landmarks. The mesh must stand in a rest pose (A or T), facing -Y, feet on z=0, which
   import_asset.py guarantees. A prior skeleton is the base body's joints scaled to the
   mesh's height, arm span and hip width. Each limb joint is then pulled onto the centre
   of the mesh's cross-section around it (slab centroid), the crotch is found with an
   upward ray, hand and toe tips from extreme vertices.
2. Mapping. Every bone is moved by a similarity transform (move, rotate, uniform scale) of
   its body part's chain, so fingers follow the hand, jaw and eyes follow the head.
3. Weights. The base body is posed onto the new joints (each bone stretched to its new
   length), which reshapes the body into the mob's proportions; its painted weights are
   then copied to the mob by nearest face, limited to 4, normalised.
For gear (--kind gear) the item is already modelled over the base body: steps 1-2 are
skipped and the weights are copied straight from the body.
"""
import argparse
import json
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ARMS = ("Shoulder", "UpperArm", "LowerArm", "Hand")
LEGS = ("UpperLeg", "LowerLeg", "Foot", "Toes")
SIDES = (("Left", 1), ("Right", -1))


def v3(a):
    return np.array(a, dtype=float)


def load_body(path):
    """Append the base body's Body mesh and Skeleton from its .blend."""
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n in ("Body", "Skeleton")]
    body = arm = None
    for ob in dst.objects:
        bpy.context.scene.collection.objects.link(ob)
        if ob.type == "ARMATURE":
            arm = ob
        else:
            body = ob
    body.name, arm.name = "ProxyBody", "ProxySkeleton"
    return body, arm


def rest_joints(arm):
    """bone -> (head, tail) in armature space (metres)."""
    return {b.name: (v3(b.head_local), v3(b.tail_local)) for b in arm.data.bones}


def mesh_verts(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = ob.evaluated_get(dg).to_mesh()
    V = np.array([ob.matrix_world @ v.co for v in me.vertices])
    ob.evaluated_get(dg).to_mesh_clear()
    return V


def slab_centroid(V, J, d, slab, radius, side=0):
    """Centre of the mesh cross-section through J perpendicular to d."""
    d = d / np.linalg.norm(d)
    rel = V - J
    along = rel @ d
    lat = rel - np.outer(along, d)
    m = (np.abs(along) < slab) & (np.linalg.norm(lat, axis=1) < radius)
    if side:
        m &= V[:, 0] * side > 0
    if m.sum() < 8:
        return J
    c = V[m].mean(0)
    return J + (c - J) - ((c - J) @ d) * d  # move sideways only


def find_crotch(V, k=1.0):
    """z where the legs join: the lowest midline vertex (|x| < 2 cm) above knee height.
    Returns None when that is implausible (e.g. a robe or skirt closes the gap)."""
    H = V[:, 2].max()
    mid = V[(np.abs(V[:, 0]) < 0.02 * k) & (V[:, 2] > 0.25 * H)]
    if not len(mid):
        return None
    z = mid[:, 2].min()
    return z if 0.38 * H < z < 0.6 * H else None


def torso_ymid(V, crotch, H, half_w):
    """Mean front/back centre of the torso between the crotch and the shoulders."""
    mids = []
    for f in (0.15, 0.3, 0.45, 0.6):
        z = crotch + f * (0.82 * H - crotch)
        sl = V[(np.abs(V[:, 2] - z) < 0.01 * H) & (np.abs(V[:, 0]) < 0.5 * half_w)]
        if len(sl) > 8:
            mids.append((sl[:, 1].min() + sl[:, 1].max()) / 2)
    return float(np.mean(mids)) if mids else None


def detect(V, bvh, R):
    """Find target joint positions on mesh verts V, given base-body rest joints R."""
    H = V[:, 2].max()
    H0 = R["_top"]
    k = H / H0
    T = {}
    crotch0 = R["_crotch"]
    crotch = find_crotch(V, H / H0) or crotch0 * k
    kleg = crotch / crotch0
    ktorso = (H - crotch) / (H0 - crotch0)
    # widths: torso half-width at the chest, measured as the central run of verts
    zc = R["UpperChest"][0][2] - crotch0
    zc = crotch + zc * ktorso
    sl = V[np.abs(V[:, 2] - zc) < 0.02 * k]
    xs = np.sort(np.abs(sl[:, 0]))
    gaps = np.where(np.diff(xs) > 0.02 * k)[0]
    half_w = xs[gaps[0]] if len(gaps) else xs[-1]
    kw = half_w / R.get("_chest_half_w", half_w)
    # torso depth centre: generated models are not centred like the base body
    ymid = torso_ymid(V, crotch, H, half_w)
    dy = ymid - R.get("_ymid", ymid / kw) * kw if ymid is not None else 0.0

    def torso(p):
        return v3((p[0] * kw, p[1] * kw + dy, crotch + (p[2] - crotch0) * ktorso))

    for b in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"):
        T[b] = torso(R[b][0])
    T["Head_tail"] = torso(R["Head"][1])
    for S, sg in SIDES:
        # legs: z by leg scale, x/y pulled onto the leg's horizontal cross-section
        for b in ("UpperLeg", "LowerLeg", "Foot"):
            p = R[S + b][0]
            q = v3((p[0] * kw, p[1] * kw + dy, p[2] * kleg))
            if b != "UpperLeg":
                q = slab_centroid(V, q, v3((0, 0, 1)), 0.015 * k, 0.12 * k, sg)
            T[S + b] = q
        T[S + "UpperLeg"][2] = crotch + (R[S + "UpperLeg"][0][2] - crotch0) * ktorso
        low = V[(V[:, 2] < 0.06 * k) & (V[:, 0] * sg > 0)]
        tip = low[low[:, 1].argmin()] if len(low) else R[S + "Toes"][1] * k
        T[S + "Toes_tail"] = v3((tip[0], tip[1], R[S + "Toes"][1][2] * kleg))
        T[S + "Foot"][1] = max(T[S + "Foot"][1], tip[1] + 0.6 * (R[S + "Foot"][0][1] - R[S + "Toes"][1][1]) * kw)
        r = (R[S + "Toes"][0] - R[S + "Foot"][0]) / np.linalg.norm(R[S + "Toes"][1] - R[S + "Foot"][0])
        T[S + "Toes"] = T[S + "Foot"] + r * np.linalg.norm(T[S + "Toes_tail"] - T[S + "Foot"])
        # arms: shoulder from the torso, hand tip = farthest vertex out along the arm
        for b in ("Shoulder", "UpperArm"):
            T[S + b] = torso(R[S + b][0])
        sh = T[S + "UpperArm"]
        tip0 = R[S + "MiddleDistal"][1]
        d0 = (tip0 - R[S + "UpperArm"][0]) / np.linalg.norm(tip0 - R[S + "UpperArm"][0])
        side = V[(V[:, 0] * sg > abs(sh[0])) & (V[:, 2] > crotch)]
        if len(side):
            # among verts out past the shoulder, the one farthest from it, near the arm line
            rel = side - sh
            dist = np.linalg.norm(rel, axis=1)
            cosang = (rel @ d0) / np.maximum(dist, 1e-9)
            ok = cosang > 0.85
            tip = side[ok][dist[ok].argmax()] if ok.any() else side[dist.argmax()]
        else:
            tip = sh + d0 * np.linalg.norm(tip0 - R[S + "UpperArm"][0]) * k
        L0 = np.linalg.norm(tip0 - R[S + "UpperArm"][0])
        d = (tip - sh) / np.linalg.norm(tip - sh)
        L = np.linalg.norm(tip - sh)
        f = np.linalg.norm(R[S + "Hand"][0] - R[S + "UpperArm"][0]) / L0
        q = sh + d * L * f
        for _ in range(2):
            q = slab_centroid(V, q, d, 0.015 * k, 0.09 * k, sg)
        T[S + "Hand"] = q
        # elbow: keep the rest arm's bend (map shoulder->wrist), then centre it in the arm
        e = sim(R[S + "UpperArm"][0], R[S + "Hand"][0], sh, q)(R[S + "LowerArm"][0])
        for _ in range(2):
            e = slab_centroid(V, e, e - sh, 0.015 * k, 0.07 * k, sg)
        T[S + "LowerArm"] = e
        T[S + "Hand_tip"] = tip
    T["_k"], T["_kw"] = k, kw
    return T


def sim(a, b, a2, b2):
    """Similarity transform mapping segment a->b onto a2->b2: returns f(p)."""
    u, w = b - a, b2 - a2
    s = np.linalg.norm(w) / max(np.linalg.norm(u), 1e-9)
    Rm = np.array(Vector(u).rotation_difference(Vector(w)).to_matrix())
    return lambda p: a2 + s * (Rm @ (np.asarray(p) - a))


def map_joints(R, T):
    """New (head, tail) for every bone."""
    N = {}
    fT = sim(R["Hips"][0], R["Head"][0], T["Hips"], T["Head"])  # whole torso
    chain = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
    for i, b in enumerate(chain):
        tail = T[chain[i + 1]] if i + 1 < len(chain) else T["Head_tail"]
        N[b] = (T[b], tail)
    fH = sim(R["Head"][0], R["Head"][1], *N["Head"])
    for b in ("Jaw", "LeftEye", "RightEye"):
        N[b] = (fH(R[b][0]), fH(R[b][1]))
    N["Root"] = (v3((0, 0, 0)), v3((0, 0, R["Root"][1][2] * T["_k"])))
    for S, _ in SIDES:
        N[S + "Shoulder"] = (fT(R[S + "Shoulder"][0]), T[S + "UpperArm"])
        N[S + "UpperArm"] = (T[S + "UpperArm"], T[S + "LowerArm"])
        N[S + "LowerArm"] = (T[S + "LowerArm"], T[S + "Hand"])
        # hand: aligned with the forearm direction, sized by the measured hand length
        f = sim(R[S + "Hand"][0], R[S + "MiddleDistal"][1], T[S + "Hand"], T[S + "Hand_tip"])
        for b in R:
            if b.startswith(S) and any(x in b for x in ("Thumb", "Index", "Middle", "Ring", "Little")):
                N[b] = (f(R[b][0]), f(R[b][1]))
        N[S + "Hand"] = (T[S + "Hand"], f(R[S + "Hand"][1]))
        N[S + "UpperLeg"] = (T[S + "UpperLeg"], T[S + "LowerLeg"])
        N[S + "LowerLeg"] = (T[S + "LowerLeg"], T[S + "Foot"])
        N[S + "Foot"] = (T[S + "Foot"], T[S + "Toes"])
        N[S + "Toes"] = (T[S + "Toes"], T[S + "Toes_tail"])
    for b in R:
        if b not in N and not b.startswith("_"):
            N[b] = R[b]  # extra bones (cloth chains) keep their rest place
    return N


def pose_proxy(arm, N, girth=None, uniform=(), no_rotate=()):
    """Pose the proxy skeleton so every bone spans its new head->tail.

    Bones stretch along their length; across they scale by girth[bone] when given (torso:
    the measured chest width ratio, since short spine bones say little about body width),
    else by the same factor as the length."""
    girth = girth or {}
    for b in arm.data.bones:
        b.inherit_scale = "NONE"
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    order = sorted(arm.pose.bones, key=lambda pb: len(pb.parent_recursive))
    for pb in order:
        if pb.name not in N:
            continue
        rest = pb.bone.matrix_local
        h, t = N[pb.name]
        u = Vector(pb.bone.tail_local) - Vector(pb.bone.head_local)
        w = Vector(t) - Vector(h)
        s = w.length / max(u.length, 1e-9)
        # no_rotate: bones whose direction is a rig convention (spine, head), not anatomy
        delta = Matrix() if pb.name in no_rotate else u.rotation_difference(w).to_matrix().to_4x4()
        rot = delta @ rest.to_3x3().to_4x4()
        g = girth.get(pb.name, s)
        if pb.name in uniform:  # e.g. the head: its bone length says little about its size
            s = g
        pb.matrix = Matrix.Translation(Vector(h)) @ rot @ Matrix.Diagonal((g, s, g, 1))
        bpy.context.view_layer.update()
    bpy.ops.object.mode_set(mode="OBJECT")


def _transfer(src, dst, mapping, max_dist=None):
    """Weights src -> a copy of dst's mesh by one mapping; returns (V, G) weight matrix."""
    tmp = dst.copy()
    tmp.data = dst.data.copy()
    tmp.modifiers.clear()
    bpy.context.scene.collection.objects.link(tmp)
    names = [g.name for g in src.vertex_groups]
    tmp.vertex_groups.clear()
    for n in names:
        tmp.vertex_groups.new(name=n)
    m = tmp.modifiers.new("wt", "DATA_TRANSFER")
    m.object = src
    m.use_vert_data = True
    m.data_types_verts = {"VGROUP_WEIGHTS"}
    m.vert_mapping = mapping
    m.layers_vgroup_select_src = "ALL"
    m.layers_vgroup_select_dst = "NAME"
    if max_dist:
        m.use_max_distance = True
        m.max_distance = max_dist
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = tmp
    tmp.select_set(True)
    bpy.ops.object.modifier_apply(modifier=m.name)
    W = np.zeros((len(tmp.data.vertices), len(names)), dtype=np.float32)
    for v in tmp.data.vertices:
        for g in v.groups:
            W[v.index, g.group] = g.weight
    me = tmp.data
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.meshes.remove(me)
    return W, names


def transfer_weights(src, dst, near=None, close=0.015, proj_max=0.06, zone=None):
    """Copy every vertex group from src to dst, then smooth, limit 4 and normalise.

    near: per-vertex distance from dst to src. Where the fit is close (< close) the nearest
    face is reliable; elsewhere (armpits, crotch, loose fits) weights are taken along the
    vertex normal so a vertex on the inner arm does not pick up the chest. Anything still
    unweighted falls back to nearest.
    """
    Wn, names = _transfer(src, dst, "POLYINTERP_NEAREST")
    if near is not None:
        Wp, _ = _transfer(src, dst, "POLYINTERP_VNORPROJ", proj_max)
        use_p = (near >= close) & (Wp.sum(1) > 1e-4)
        if zone is not None:  # only armpits/crotch: face and hands keep nearest
            use_p &= zone
        Wn[use_p] = Wp[use_p]
    for n in names:
        if n not in dst.vertex_groups:
            dst.vertex_groups.new(name=n)
    gi = [dst.vertex_groups[n].index for n in names]
    for j, n in enumerate(names):
        g = dst.vertex_groups[n]
        nz = np.nonzero(Wn[:, j] > 1e-4)[0]
        for vi in nz:
            g.add([int(vi)], float(Wn[vi, j]), "REPLACE")
    del gi
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = dst
    dst.select_set(True)
    dst.vertex_groups.active_index = 0
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_smooth(group_select_mode="ALL", factor=0.5, repeat=2)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)


def build_skeleton(proxy_arm, N, name="Skeleton"):
    """A copy of the base skeleton with bones moved to N (rolls carried by the same rotation)."""
    arm = proxy_arm.copy()
    arm.data = proxy_arm.data.copy()
    arm.name = arm.data.name = name
    bpy.context.scene.collection.objects.link(arm)
    for pb in arm.pose.bones:
        pb.matrix_basis = Matrix()
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for eb in arm.data.edit_bones:
        if eb.name not in N:
            continue
        z = Vector(eb.z_axis)
        u = Vector(eb.tail) - Vector(eb.head)
        h, t = N[eb.name]
        w = Vector(t) - Vector(h)
        eb.head, eb.tail = Vector(h), Vector(t)
        eb.align_roll(u.rotation_difference(w) @ z)
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in arm.data.bones:
        b.inherit_scale = "FULL"
    return arm


def autorig(mesh, body_blend, kind="mob"):
    """Rig MESH onto the 56-bone skeleton. Returns (armature, report dict)."""
    body, parm = load_body(body_blend)
    R = rest_joints(parm)
    Vb = mesh_verts(body)
    zc = R["UpperChest"][0][2]
    sl = np.sort(np.abs(Vb[np.abs(Vb[:, 2] - zc) < 0.02][:, 0]))
    g = np.where(np.diff(sl) > 0.02)[0]
    R["_chest_half_w"] = sl[g[0]] if len(g) else sl[-1]
    R["_top"] = Vb[:, 2].max()
    R["_crotch"] = find_crotch(Vb)
    R["_ymid"] = torso_ymid(Vb, R["_crotch"], R["_top"], R["_chest_half_w"])
    report = {"kind": kind}
    # weld UV/normal seam splits (glTF stores them as separate verts) so seams can't tear
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(mesh.data)
    bm.free()
    if kind == "gear":
        transfer_weights(body, mesh)
        arm = build_skeleton(parm, {})
    else:
        V = mesh_verts(mesh)
        dg = bpy.context.evaluated_depsgraph_get()
        bvh = BVHTree.FromObject(mesh, dg)
        T = detect(V, bvh, R)
        N = map_joints({k: v for k, v in R.items() if not k.startswith("_")}, T)
        torso = ("Hips", "Spine", "Chest", "UpperChest", "Neck", "LeftShoulder", "RightShoulder")
        pose_proxy(parm, N, {b: T["_kw"] for b in torso})
        # bake the posed proxy into a plain mesh, then copy its weights
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(body.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        shaped = bpy.data.objects.new("ProxyShaped", me)
        bpy.context.scene.collection.objects.link(shaped)
        shaped.matrix_world = body.matrix_world
        for gname in [g.name for g in body.vertex_groups]:
            if gname not in shaped.vertex_groups:
                shaped.vertex_groups.new(name=gname)
        # fit quality: how far the mob's surface is from the reshaped body
        sb = BVHTree.FromObject(shaped, bpy.context.evaluated_depsgraph_get())
        dist = np.array([(sb.find_nearest(Vector(p))[3] or 0.0) for p in V])
        dst_v = np.array([(mesh.matrix_world @ v.co) for v in mesh.data.vertices])
        near = np.array([(sb.find_nearest(Vector(p))[3] or 0.0) for p in dst_v])
        far = V[dist > np.percentile(dist, 95)]
        report["far_pts"] = np.round(far[::max(1, len(far) // 12)], 2).tolist()
        report["fit_cm"] = {"mean": round(float(dist.mean()) * 100, 2),
                            "p95": round(float(np.percentile(dist, 95)) * 100, 2)}
        if "--keep-proxy" in sys.argv:
            shaped.data = shaped.data.copy()
            keep = shaped.copy()
            keep.name = "DebugProxy"
            bpy.context.scene.collection.objects.link(keep)
        zone = (dst_v[:, 2] > T["LeftLowerLeg"][2]) & (dst_v[:, 2] < T["Neck"][2])
        transfer_weights(shaped, mesh, near, close=0.015 * T["_k"], proj_max=0.06 * T["_k"], zone=zone)
        arm = build_skeleton(parm, N)
        report["joints"] = {k: np.round(v[0], 4).tolist() for k, v in N.items()
                            if any(x in k for x in ARMS + LEGS + ("Hips", "Neck", "Head"))
                            and "Thumb" not in k}
        bpy.data.objects.remove(shaped, do_unlink=True)
    bpy.data.objects.remove(body, do_unlink=True)
    bpy.data.objects.remove(parm, do_unlink=True)
    mesh.parent = arm
    mod = mesh.modifiers.new("Skeleton", "ARMATURE")
    mod.object = arm
    unweighted = 0
    for v in mesh.data.vertices:
        if not any(g.weight > 1e-4 for g in v.groups):
            unweighted += 1
    report["unweighted_verts"] = unweighted
    report["bones"] = len(arm.data.bones)
    return arm, report


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("inp")
    ap.add_argument("out")
    ap.add_argument("body_blend")
    ap.add_argument("--kind", default="mob")
    ap.add_argument("--report", default="")
    ap.add_argument("--keep-proxy", action="store_true")  # debug: keep the reshaped body
    a = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=a.inp)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    arm, rep = autorig(mesh, a.body_blend, a.kind)
    print("AUTORIG", json.dumps({k: v for k, v in rep.items() if k != "joints"}))
    if a.report:
        json.dump(rep, open(a.report, "w"), indent=1)
    bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", export_skins=True)


if __name__ == "__main__":
    main()
