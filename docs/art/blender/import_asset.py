"""Emberfall asset import: turn a raw generated model (TRELLIS.2 or any image-to-3D glb) into
a game-ready, rigged, painterly glb in one step.

python import_asset.py RAW.glb OUT_DIR --kind mob|prop|gear:<Slot> --name NAME
       [--height 1.84] [--tris 20000] [--yaw auto|0|90|180|270] [--body BODY_BLEND]
       [--no-paint]

Steps (each one logged in OUT_DIR/NAME_report.json):
 1. Import, join all parts, apply transforms.
 2. Clean: weld seam splits, drop floaters (loose parts under 1.5% of the biggest),
    fill small holes, recalculate normals outward.
 3. Orient and size: Z up, facing -Y (humanoids: auto from which way the toes point),
    scaled to --height, feet/base on z=0, centred.
 4. Budget: decimate to --tris (defaults: mob 20k, prop 6k, gear by slot, see
    character-rig-standard.md).
 5. Painterly pass on the base colour texture: flatten generator noise (median), lift the
    darkest values to navy instead of black, gentle saturation lift, palette audit
    (reserved hostile green / telegraph red / player orange usage is reported).
 6. Rig: mob -> autorig.py onto the 56-bone skeleton; gear -> weights copied from the base
    body; prop -> static.
 7. Export OUT_DIR/emberfall_<kind>_<name>.glb. Then run godot_check/check_one.gd on it
    (tools: docs/art/pipeline/import.sh does both).
"""
import argparse
import json
import math
import os
import sys

import bpy
import numpy as np

import bmesh  # noqa: E402

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import autorig  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SLOT_TRIS = {"Head": 2500, "Shoulders": 2500, "Chest": 6000, "Hands": 1500, "Belt": 1500, "Legs": 3500,
             "Feet": 1500, "Back": 3000, "MainHand": 2500, "OffHand": 2500}
NAVY = np.array([0.055, 0.075, 0.13])  # darkest allowed albedo (art direction: navy, not black)
RESERVED = {"hostile_green": (0.22, 0.30), "telegraph_red": (0.98, 0.02), "player_orange": (0.05, 0.10)}


def parse():
    ap = argparse.ArgumentParser()
    ap.add_argument("raw")
    ap.add_argument("out_dir")
    ap.add_argument("--kind", default="mob")
    ap.add_argument("--name", default="")
    ap.add_argument("--height", type=float, default=0.0)
    ap.add_argument("--tris", type=int, default=0)
    ap.add_argument("--yaw", default="auto")
    ap.add_argument("--body", default=os.path.join(HERE, "export", "base_body_v2.blend"))
    ap.add_argument("--no-paint", action="store_true")
    ap.add_argument("--placed", action="store_true")  # gear already modelled over the base body
    return ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def import_join(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in bpy.context.scene.objects:
        o.select_set(o.type == "MESH")
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    ob.modifiers.clear()
    for o in list(bpy.context.scene.objects):
        if o is not ob:
            bpy.data.objects.remove(o, do_unlink=True)
    ob.vertex_groups.clear()
    return ob


def clean(ob, rep):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    v0 = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    # loose parts
    parts, seen = [], set()
    for v in bm.verts:
        if v.index in seen:
            continue
        stack, comp = [v], []
        seen.add(v.index)
        while stack:
            x = stack.pop()
            comp.append(x)
            for e in x.link_edges:
                o = e.other_vert(x)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
        parts.append(comp)
    parts.sort(key=len, reverse=True)
    drop = [v for comp in parts[1:] if len(comp) < 0.015 * len(parts[0]) for v in comp]
    bmesh.ops.delete(bm, geom=drop, context="VERTS")
    edges = [e for e in bm.edges if e.is_boundary]
    holes = bmesh.ops.holes_fill(bm, edges=edges, sides=48)
    bmesh.ops.triangulate(bm, faces=holes["faces"])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rep["clean"] = {"verts_in": v0, "floaters_removed": len(parts) - 1 - sum(
        1 for c in parts[1:] if len(c) >= 0.015 * len(parts[0])), "holes_filled": len(holes["faces"]),
        "open_edges_left": sum(1 for e in bm.edges if e.is_boundary)}
    bm.to_mesh(ob.data)
    bm.free()
    for p in ob.data.polygons:
        p.use_smooth = True


def verts(ob):
    return np.array([v.co for v in ob.data.vertices])


def orient_size(ob, kind, yaw, height, rep):
    V = verts(ob)
    ext = V.max(0) - V.min(0)
    # glTF import already gives Z up; if the model lies flat (wider than tall by far) warn only
    if yaw == "auto":
        yaw = 0
        if kind == "mob":
            H = ext[2]
            z0 = V[:, 2].min()
            feet = V[V[:, 2] < z0 + 0.05 * H]
            shins = V[(V[:, 2] > z0 + 0.08 * H) & (V[:, 2] < z0 + 0.2 * H)]
            if len(feet) and len(shins):
                # toes stick out forward of the shins: forward = sign of (feet - shins) in y
                dy = feet[:, 1].mean() - shins[:, 1].mean()
                dx = feet[:, 0].mean() - shins[:, 0].mean()
                fwd = math.degrees(math.atan2(dx, -dy))  # 0 means already facing -Y
                yaw = -round(fwd / 90) * 90
                rep["orient_probe"] = {"feet_minus_shins": [round(float(dx), 3), round(float(dy), 3)]}
    yaw = float(yaw)
    ob.rotation_mode = "XYZ"  # glTF import leaves quaternion mode, which ignores euler
    ob.rotation_euler = (0, 0, math.radians(yaw))
    bpy.ops.object.transform_apply(rotation=True)
    V = verts(ob)
    H = V[:, 2].max() - V[:, 2].min()
    s = height / H if height else 1.0
    ob.scale = (s, s, s)
    bpy.ops.object.transform_apply(scale=True)
    V = verts(ob)
    base = V[V[:, 2] < V[:, 2].min() + 0.1 * (V[:, 2].max() - V[:, 2].min())]
    ob.location = (-base[:, 0].mean() if kind == "prop" else -(V[:, 0].max() + V[:, 0].min()) / 2,
                   -base[:, 1].mean(), -V[:, 2].min())
    bpy.ops.object.transform_apply(location=True)
    V = verts(ob)
    rep["orient"] = {"yaw_deg": yaw, "scale": round(s, 4), "size_m": np.round(V.max(0) - V.min(0), 3).tolist()}


SLOT_BONES = {"Head": ("Head", "Neck"), "Chest": ("Spine", "Chest", "UpperChest"),
              "Shoulders": ("Shoulder", "UpperArm"), "Hands": ("Hand", "Thumb", "Index", "Middle", "Ring", "Little"),
              "Belt": ("Hips", "Spine"), "Legs": ("Hips", "UpperLeg", "LowerLeg"), "Feet": ("Foot", "Toes"),
              "Back": ("Chest", "UpperChest")}


def fit_gear(ob, slot, body_blend, rep, clearance=0.006):
    """Place a worn item on the base body: stretch its box over the slot's body region, then
    push any vertex that sinks into the skin back out to CLEARANCE above it."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree

    body, parm = autorig.load_body(body_blend)
    names = [g.name for g in body.vertex_groups]
    keys = SLOT_BONES.get(slot)
    if not keys:  # MainHand/OffHand: rigid, sized by --height, left to the weapon setup
        bpy.data.objects.remove(body, do_unlink=True)
        bpy.data.objects.remove(parm, do_unlink=True)
        return
    pts = []
    for v in body.data.vertices:
        if v.groups:
            g = max(v.groups, key=lambda g: g.weight)
            if any(k in names[g.group] for k in keys):
                pts.append(body.matrix_world @ v.co)
    P = np.array(pts)
    lo, hi = P.min(0), P.max(0)
    pad = (hi - lo) * 0.04 + clearance
    lo, hi = lo - pad, hi + pad
    V = verts(ob)
    vlo, vhi = V.min(0), V.max(0)
    s = (hi - lo) / np.maximum(vhi - vlo, 1e-6)
    for v in ob.data.vertices:
        v.co = Vector(lo + (np.array(v.co) - vlo) * s)
    dg = bpy.context.evaluated_depsgraph_get()
    bvh = BVHTree.FromObject(body, dg)
    pushed = 0
    for v in ob.data.vertices:
        loc, nrm, _, d = bvh.find_nearest(v.co)
        if loc is None:
            continue
        inside = (v.co - loc).dot(nrm) < clearance
        if inside:
            v.co = loc + nrm * clearance
            pushed += 1
    rep["fit_gear"] = {"slot": slot, "region_m": np.round(hi - lo, 3).tolist(), "pushed_out": pushed}
    bpy.data.objects.remove(body, do_unlink=True)
    bpy.data.objects.remove(parm, do_unlink=True)


def budget(ob, target, rep):
    t0 = tris(ob)
    if t0 > target:
        m = ob.modifiers.new("dec", "DECIMATE")
        m.ratio = target / t0
        m.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=m.name)
    rep["budget"] = {"tris_in": t0, "tris_out": tris(ob), "target": target}


def base_color_images(ob):
    out = []
    for slot in ob.material_slots:
        m = slot.material
        if not m or not m.use_nodes:
            continue
        for n in m.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                link = n.inputs["Base Color"].links
                if link and link[0].from_node.type == "TEX_IMAGE" and link[0].from_node.image:
                    out.append(link[0].from_node.image)
                n.inputs["Metallic"].default_value = 0.0
                for i in ("Metallic", "Roughness"):  # painterly shading reads albedo only
                    for lk in list(n.inputs[i].links):
                        m.node_tree.links.remove(lk)
                n.inputs["Roughness"].default_value = 0.7
    return out


def hue_sat(a):
    mx, mn = a.max(-1), a.min(-1)
    d = mx - mn + 1e-9
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6
    return h, d / (mx + 1e-9), mx


def paint(ob, kind, rep):
    from PIL import Image, ImageFilter

    imgs = base_color_images(ob)
    rep["paint"] = []
    for img in imgs:
        w, h = img.size
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(h, w, 4)
        rgb = px[..., :3]
        # 1) flatten generator speckle into painted patches
        im = Image.fromarray((np.clip(rgb, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))
        im = im.filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.SMOOTH)
        a = (np.asarray(im).astype(np.float32) / 255) ** 2.2
        # 2) gentle saturation lift around the luminance
        lum = (a @ np.array([0.2126, 0.7152, 0.0722]))[..., None]
        a = np.clip(lum + (a - lum) * 1.12, 0, 1)
        # 3) darkest values go navy, never pure black
        k = np.clip(1 - lum / 0.08, 0, 1)
        a = a * (1 - k) + np.maximum(a, NAVY) * k
        # 4) audit reserved signal colours (strong, saturated pixels only)
        hh, ss, vv = hue_sat(a ** (1 / 2.2))
        strong = (ss > 0.6) & (vv > 0.5)
        audit = {}
        for nm, (h0, h1) in RESERVED.items():
            inside = (hh >= h0) & (hh <= h1) if h0 < h1 else (hh >= h0) | (hh <= h1)
            audit[nm] = round(float((strong & inside).mean()) * 100, 2)
        px[..., :3] = a
        img.pixels.foreach_set(px.ravel())
        img.pack()
        warn = [n for n, pct in audit.items() if pct > 0.5 and not (kind == "mob" and n == "hostile_green")]
        rep["paint"].append({"image": img.name, "size": [w, h], "reserved_pct": audit, "warn": warn})


def main():
    a = parse()
    kind, slot = (a.kind.split(":") + [""])[:2]
    name = a.name or os.path.splitext(os.path.basename(a.raw))[0]
    os.makedirs(a.out_dir, exist_ok=True)
    rep = {"source": os.path.basename(a.raw), "kind": a.kind, "name": name}
    ob = import_join(a.raw)
    ob.name = ob.data.name = (slot + "_" + name) if kind == "gear" else name
    clean(ob, rep)
    height = a.height or {"mob": 1.84, "prop": 0.0, "gear": 0.0}[kind]
    orient_size(ob, kind, a.yaw if kind == "mob" else (a.yaw if a.yaw != "auto" else 0), height, rep)
    if kind == "gear" and not a.placed:
        fit_gear(ob, slot, a.body, rep)
    target = a.tris or {"mob": 20000, "prop": 6000}.get(kind) or SLOT_TRIS.get(slot, 3000)
    budget(ob, target, rep)
    if not a.no_paint:
        paint(ob, kind, rep)
    if kind in ("mob", "gear"):
        arm, r = autorig.autorig(ob, a.body, kind)
        rep["rig"] = {k: v for k, v in r.items() if k not in ("far_pts",)}
    out = os.path.join(a.out_dir, "emberfall_%s_%s.glb" % (kind, name.lower()))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_skins=True)
    rep["out"] = os.path.basename(out)
    json.dump(rep, open(os.path.join(a.out_dir, name.lower() + "_report.json"), "w"), indent=1, default=float)
    print("IMPORTED", json.dumps({k: rep[k] for k in ("clean", "orient", "budget") if k in rep}, default=float))


if __name__ == "__main__":
    main()
