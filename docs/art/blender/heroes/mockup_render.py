"""Concept mock-up renders of a hero variant (Cycles CPU, headless).

python heroes/mockup_render.py KIT_BLEND HERO_JSON OUT_PREFIX [--samples 64]
Writes OUT_PREFIX_face.png (portrait, 3/4), OUT_PREFIX_side.png (profile) and OUT_PREFIX_body.png
(full figure, relaxed stance).

These are look-development renders for choosing faces and hair (M, 21 Dec: male and female hero
mock-ups), not the in-game look. Over the game build they add: real strand hair grown along the same
lock paths as the game's hair cards (a few strands per card, Principled Hair BSDF), subsurface skin,
portrait lighting and a soft painted finish in post. The mesh, skeleton, rags and face are exactly
what build_body_mh.py + build_gear.py made from the hero file.
"""
import argparse
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
ap = argparse.ArgumentParser()
ap.add_argument("blend")
ap.add_argument("hero")
ap.add_argument("out")
ap.add_argument("--samples", type=int, default=64)
ap.add_argument("--only", default="")  # face,side,body
args = ap.parse_args(argv)
HERO = json.load(open(args.hero))

bpy.ops.wm.open_mainfile(filepath=args.blend)
sc = bpy.context.scene
arm = bpy.data.objects["Skeleton"]
import poses  # noqa: E402

poses.apply(arm, "relaxed")
bpy.context.view_layer.update()

# ---------------------------------------------------------------- skin: a little subsurface
for m in bpy.data.materials:
    if m.name.startswith("Skin") and m.node_tree:
        p = m.node_tree.nodes.get("Principled BSDF")
        if p:
            p.inputs["Subsurface Weight"].default_value = 0.15
            p.inputs["Subsurface Radius"].default_value = (1.0, 0.35, 0.2)
            p.inputs["Subsurface Scale"].default_value = 0.006
            p.inputs["Roughness"].default_value = 0.6
            p.inputs["Coat Weight"].default_value = 0.0
            p.inputs["Coat Roughness"].default_value = 0.35

# ---------------------------------------------------------------- strand hair from the hair cards
col = HERO.get("hair_col", (0.075, 0.046, 0.027))


def hair_mat(name, melanin, redness, rand=0.12, rough=0.32):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    h = nt.nodes.new("ShaderNodeBsdfHairPrincipled")
    h.parametrization = "MELANIN"  # physically based pigment: natural browns, reds, blondes, black
    h.inputs["Melanin"].default_value = melanin
    h.inputs["Melanin Redness"].default_value = redness
    h.inputs["Roughness"].default_value = rough
    h.inputs["Radial Roughness"].default_value = 0.5
    h.inputs["Coat"].default_value = 0.1
    h.inputs["Random Color"].default_value = rand  # per-strand variation: natural, not a dyed block
    h.inputs["Random Roughness"].default_value = 0.2
    nt.links.new(h.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    return m


HUG_MIN, HUG = 0.006, 0.5


def cards_to_strands(ob, per_card, mat):
    segs = int(ob.get("card_segs", 8))
    nr = segs + 1
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = ev.to_mesh()
    V = np.array([ev.matrix_world @ v.co for v in me.vertices], dtype=np.float32)
    ev.to_mesh_clear()
    n_cards = len(V) // (2 * nr)
    V = V[: n_cards * 2 * nr].reshape(n_cards, nr, 2, 3)
    rng = np.random.default_rng(3)
    # per_card strands across each card, tips cut unevenly; one Curves (hair) object, which Cycles
    # renders natively as thin hair curves
    t = rng.random((n_cards, per_card, 1, 1))
    P = V[:, None, :, 0] * (1 - t) + V[:, None, :, 1] * t  # (cards, strands, nr, 3)
    jit = rng.normal(0, 0.0016, (n_cards, per_card, 1, 3)) * (0.4 + np.arange(nr) / nr)[None, None, :, None]
    P = (P + jit).reshape(-1, nr, 3)
    # the game's cards stack in layers off the scalp; real hair lies closer: pull every point toward
    # the skin, keeping a 6 mm minimum, so the hair hugs the skull instead of standing off like a cap
    from mathutils.bvhtree import BVHTree
    body = bpy.data.objects["Body"]
    bev = body.evaluated_get(dg)
    bme = bev.to_mesh()
    bme.transform(body.matrix_world)
    tree = BVHTree.FromPolygons([v.co.copy() for v in bme.vertices], [list(f.vertices) for f in bme.polygons])
    bev.to_mesh_clear()
    flat = P.reshape(-1, 3)
    for i in range(len(flat)):
        q = Vector(flat[i].tolist())
        loc, nrm, _, d = tree.find_nearest(q)
        if loc is not None and d > HUG_MIN and d < 0.06:
            flat[i] = np.array(loc + (q - loc) * ((HUG_MIN + (d - HUG_MIN) * HUG) / d))
    P = flat.reshape(P.shape)
    # soft hairline: strands rooted near the edge of the scalp shell thin out and get finer, so the
    # hair grows out of the skin instead of starting at a hard line
    edge_d = np.full(len(P), 1.0)
    base = bpy.data.objects.get("Head_HairBase")
    if base is not None:
        from mathutils.kdtree import KDTree
        bev2 = base.evaluated_get(dg)
        m2 = bev2.to_mesh()
        cnt = {}
        for f in m2.polygons:
            for ek in f.edge_keys:
                cnt[ek] = cnt.get(ek, 0) + 1
        bverts = {i for ek, c in cnt.items() if c == 1 for i in ek}
        bpts = [base.matrix_world @ m2.vertices[i].co for i in bverts]
        bev2.to_mesh_clear()
        # only the visible hairline (face side and temples), not the nape edge under the hair
        bpts = [q for q in bpts if q.z > head_z - 0.01]
        if bpts:
            kd = KDTree(len(bpts))
            for i, q in enumerate(bpts):
                kd.insert(q, i)
            kd.balance()
            edge_d = np.array([kd.find(Vector(P[i, 0].tolist()))[2] for i in range(len(P))])
    ramp = np.clip(edge_d / 0.018, 0, 1)
    alive = rng.random(len(P)) < 0.15 + 0.85 * ramp ** 0.8
    P, ramp = P[alive], ramp[alive]
    keep = np.maximum(2, np.round(nr * rng.uniform(0.75, 1.0, len(P)))).astype(int)
    hc = bpy.data.hair_curves.new(ob.name + "_Strands")
    hc.add_curves(keep.tolist())
    pos = np.concatenate([P[i, :keep[i]] for i in range(len(P))]).astype(np.float32)
    rad = np.concatenate([0.00012 * (0.5 + 0.5 * r) * (1.0 - 0.8 * np.arange(k) / (k - 1))
                          for k, r in zip(keep, ramp)]).astype(np.float32)
    hc.attributes["position"].data.foreach_set("vector", pos.ravel())
    ra = hc.attributes.get("radius") or hc.attributes.new("radius", "FLOAT", "POINT")
    ra.data.foreach_set("value", rad)
    hc.materials.append(mat)
    co = bpy.data.objects.new(ob.name + "_Strands", hc)
    sc.collection.objects.link(co)
    ob.hide_render = True
    return co


head_z = (arm.matrix_world @ arm.pose.bones["Head"].head).z
hm = hair_mat("StrandHair", *HERO.get("melanin", (0.75, 0.45)), rand=HERO.get("hair_random", 0.12))
for ob in list(bpy.data.objects):
    if ob.type == "MESH" and ob.name.startswith("Head_HairCards"):
        cards_to_strands(ob, HERO.get("strands_per_card", 24), hm)
    if ob.type == "MESH" and ob.name.startswith("Head_Hair") and "Cards" not in ob.name:
        if ob.name.startswith("Head_HairBase"):  # strands + the painted scalp do it; the shell's cut
            ob.hide_render = True  # edge read as a hard cap line along the hairline
        elif ob.name.startswith("Head_HairTie"):  # the tie: dark, matte
            for m in ob.data.materials:
                if m and m.node_tree and m.node_tree.nodes.get("Principled BSDF"):
                    bp = m.node_tree.nodes["Principled BSDF"]
                    bp.inputs["Base Color"].default_value = (*[c * 0.6 for c in col], 1)
                    bp.inputs["Roughness"].default_value = 0.85
        else:  # the solid volume the game needs under its cards: strands carry the look here
            ob.hide_render = True

# ---------------------------------------------------------------- render setup
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = args.samples
sc.cycles.use_denoising = True
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
w = bpy.data.worlds.new("Dusk")
sc.world = w
w.use_nodes = True
bg = w.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.018, 0.024, 0.04, 1)
bg.inputs[1].default_value = 1.0
for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
    bpy.data.objects.remove(o)


def light(kind, loc, energy, color, size=1.0, target=(0, 0, 1.2)):
    ld = bpy.data.lights.new(kind, kind)
    ld.energy, ld.color = energy, color
    if kind == "AREA":
        ld.size = size
    ob = bpy.data.objects.new(kind, ld)
    sc.collection.objects.link(ob)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return ob


head = arm.matrix_world @ arm.pose.bones["Head"].head
H = head.z
# warm ember key low from the front-left (the chest ember / a fire), cold moonlit rim behind
light("AREA", (-1.3, -1.9, H + 0.5), 120, (1.0, 0.9, 0.8), size=1.4, target=(0, 0, H))
light("AREA", (1.6, 1.8, H + 0.9), 260, (0.5, 0.66, 1.0), size=0.9, target=(0, 0, H))
light("AREA", (2.0, -1.6, H - 0.2), 45, (0.62, 0.68, 0.82), size=2.5, target=(0, 0, H))
# floor
bpy.ops.mesh.primitive_plane_add(size=30)
fl = bpy.context.object
fm = bpy.data.materials.new("Floor")
fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.03, 0.033, 0.04, 1)
fl.data.materials.append(fm)

cd = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cd)
sc.collection.objects.link(cam)
sc.camera = cam


def shot(name, yaw_deg, tgt, dist, lens, w, h):
    a = math.radians(yaw_deg)
    cd.lens = lens
    t = Vector(tgt)
    cam.location = t + Vector((math.sin(a) * dist, -math.cos(a) * dist, 0.02 * dist))
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = w, h
    path = "%s_%s.png" % (args.out, name)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    paint(path)
    print("WROTE", path)


def paint(path):
    """Soft painted finish: a small Kuwahara filter (flat brush-like patches that keep edges),
    blended back over the render so features stay crisp."""
    from PIL import Image
    from scipy.ndimage import uniform_filter

    im = np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255
    r = 2
    k = 2 * r + 1
    lum = im.mean(2)
    best_m, best_v = None, None
    for dy in (-r, r):
        for dx in (-r, r):
            m = np.stack([uniform_filter(im[..., c], k) for c in range(3)], -1)
            v = uniform_filter(lum * lum, k) - uniform_filter(lum, k) ** 2
            m = np.roll(m, (dy, dx), (0, 1))
            v = np.roll(v, (dy, dx), (0, 1))
            if best_m is None:
                best_m, best_v = m, v
            else:
                sel = v < best_v
                best_m[sel] = m[sel]
                best_v = np.where(sel, v, best_v)
    out = im * 0.7 + best_m * 0.3
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(path)


only = set(filter(None, args.only.split(",")))
if not only or "face" in only:
    shot("face", -28, (0, 0, H + 0.02), 1.05, 85, 900, 1100)
if not only or "side" in only:
    shot("side", -80, (0, 0, H + 0.02), 1.05, 85, 900, 1100)
if not only or "body" in only:
    top = H + 0.25
    shot("body", -22, (0, 0, top / 2 + 0.0), 3.45, 50, 800, 1300)
