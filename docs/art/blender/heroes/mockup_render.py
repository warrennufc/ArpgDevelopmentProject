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
ap.add_argument("--scale", type=float, default=1.0)  # resolution scale (quick look-dev passes)
args = ap.parse_args(argv)
HERO = json.load(open(args.hero))

bpy.ops.wm.open_mainfile(filepath=args.blend)
sc = bpy.context.scene
arm = bpy.data.objects["Skeleton"]
import poses  # noqa: E402

poses.apply(arm, "relaxed")
bpy.context.view_layer.update()

# ---------------------------------------------------------------- skin: believable, not waxy
# Thin, short-radius subsurface (a wide one turns skin to wax), a broken-up roughness so the face has
# no single plastic sheen, a slightly calmer saturation (the warm key adds plenty of orange), and a
# faint blotchy colour variation (redder cheeks and nose, cooler hollows) that real skin always has.
def skin_look(m):
    nt = m.node_tree
    p = nt.nodes.get("Principled BSDF")
    if not p:
        return
    p.inputs["Subsurface Weight"].default_value = 0.22
    p.inputs["Subsurface Radius"].default_value = (1.0, 0.38, 0.22)
    p.inputs["Subsurface Scale"].default_value = 0.0035
    p.inputs["Coat Weight"].default_value = 0.0
    p.inputs["Specular IOR Level"].default_value = 0.42
    tc = nt.nodes.new("ShaderNodeTexCoord")
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 260.0  # pores / fine sheen break-up (object space, metres)
    nz.inputs["Detail"].default_value = 3.0
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    rr = nt.nodes.new("ShaderNodeMapRange")
    rr.inputs["To Min"].default_value, rr.inputs["To Max"].default_value = 0.5, 0.68
    nt.links.new(nz.outputs["Fac"], rr.inputs["Value"])
    nt.links.new(rr.outputs["Result"], p.inputs["Roughness"])
    src = p.inputs["Base Color"].links[0].from_socket if p.inputs["Base Color"].is_linked else None
    if src is None:
        return
    hs = nt.nodes.new("ShaderNodeHueSaturation")
    hs.inputs["Hue"].default_value = 0.497  # a hair toward rose, away from orange
    hs.inputs["Saturation"].default_value = 0.9
    hs.inputs["Value"].default_value = 0.98
    nt.links.new(src, hs.inputs["Color"])
    bl = nt.nodes.new("ShaderNodeTexNoise")
    bl.inputs["Scale"].default_value = 28.0  # blotches a couple of cm across
    bl.inputs["Detail"].default_value = 2.0
    nt.links.new(tc.outputs["Object"], bl.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.35, 0.65
    ramp.color_ramp.elements[0].color = (0.95, 0.97, 1.0, 1)
    ramp.color_ramp.elements[1].color = (1.04, 0.95, 0.93, 1)
    nt.links.new(bl.outputs["Fac"], ramp.inputs["Fac"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    nt.links.new(hs.outputs["Color"], mix.inputs["A"])
    nt.links.new(ramp.outputs["Color"], mix.inputs["B"])
    nt.links.new(mix.outputs["Result"], p.inputs["Base Color"])


for m in bpy.data.materials:
    if m.name.startswith("Skin") and m.node_tree:
        skin_look(m)


# ---------------------------------------------------------------- eyes: wet, and shaded by the lid
# A bare eyeball lit evenly reads as a stare. Real eyes sit in the shadow of the upper lid and lashes:
# darken the top of the eyeball (rest-space height, stored before the pose deforms it), dim the
# sclera a little and give it a wet, glossy surface.
def eye_look():
    for eo in [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Body_Eye")]:
        me = eo.data
        r = max(v.co.length for v in me.vertices) or 0.012
        if "rest_up" not in me.attributes:
            a = me.attributes.new("rest_up", "FLOAT", "POINT")
            a.data.foreach_set("value", [v.co.z / r for v in me.vertices])
        for m in me.materials:
            if not m or not m.node_tree or m.get("lid_shade"):
                continue
            m["lid_shade"] = 1
            nt = m.node_tree
            p = nt.nodes.get("Principled BSDF")
            if not p or not p.inputs["Base Color"].is_linked:
                continue
            src = p.inputs["Base Color"].links[0].from_socket
            at = nt.nodes.new("ShaderNodeAttribute")
            at.attribute_name = "rest_up"
            ramp = nt.nodes.new("ShaderNodeValToRGB")
            ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.05, 0.6
            ramp.color_ramp.elements[0].color = (0.86, 0.85, 0.84, 1)
            ramp.color_ramp.elements[1].color = (0.42, 0.4, 0.4, 1)
            nt.links.new(at.outputs["Fac"], ramp.inputs["Fac"])
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            nt.links.new(src, mix.inputs["A"])
            nt.links.new(ramp.outputs["Color"], mix.inputs["B"])
            nt.links.new(mix.outputs["Result"], p.inputs["Base Color"])
            p.inputs["Roughness"].default_value = 0.08
            p.inputs["Coat Weight"].default_value = 0.6
            p.inputs["Coat Roughness"].default_value = 0.03


eye_look()

# ---------------------------------------------------------------- strand hair from the hair cards
col = HERO.get("hair_col", (0.075, 0.046, 0.027))


def hair_mat(name, melanin, redness, rand=0.12, rough=0.44):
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
    h.inputs["Coat"].default_value = 0.0
    h.inputs["Random Color"].default_value = rand  # per-strand variation: natural, not a dyed block
    h.inputs["Random Roughness"].default_value = 0.3
    nt.links.new(h.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    return m


NO_HULL = HERO.get("no_hull", False)  # short hair: hug the skin, not the hull (no overhang over the ears)
HUG_MIN, HUG = 0.007, HERO.get("hug", 0.55)  # hug: share of the card stand-off kept (more = fuller)


def cards_to_strands(ob, per_card, mat):
    body_ob = bpy.data.objects["Body"]
    segs = int(ob.get("card_segs", 8))
    nr = segs + 1
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = ev.to_mesh()
    V = np.array([ev.matrix_world @ v.co for v in me.vertices], dtype=np.float32)
    ev.to_mesh_clear()
    n_cards = len(V) // (2 * nr)
    V = V[: n_cards * 2 * nr].reshape(n_cards, nr, 2, 3)
    # a few game cards spike off the head (one segment many times longer than the rest); a
    # strand grown along one reads as a bright loop in the air: leave those cards out
    # A few also fold back on themselves over the crown (a step forward, then a hairpin back) or rise
    # above the skull; strands along those read as bright wire loops in the air.
    st = np.linalg.norm(np.diff(V[:, :, 0], axis=1), axis=2)
    ok = st.max(1) < 2.5 * np.median(st, 1) + 0.01
    E = V[:, :, 0]
    D = np.diff(E, axis=1)
    D = D / np.maximum(np.linalg.norm(D, axis=2, keepdims=True), 1e-9)
    turn = (D[:, 1:] * D[:, :-1]).sum(2)
    on_scalp = E[:, 1:-1, 2] > head_z + 0.06
    skull_top = max((body_ob.matrix_world @ v.co).z for v in body_ob.data.vertices)
    ok &= ~((turn < -0.3) & on_scalp).any(1) & (V[..., 2].max(axis=(1, 2)) < skull_top + 0.018)
    print("strand hair: left out %d of %d game cards (spikes / hairpins)" % ((~ok).sum(), len(V)))
    V = V[ok]
    n_cards = len(V)
    rng = np.random.default_rng(3)
    # per_card strands across each card, tips cut unevenly; one Curves (hair) object, which Cycles
    # renders natively as thin hair curves
    t = rng.random((n_cards, per_card, 1, 1))
    P = V[:, None, :, 0] * (1 - t) + V[:, None, :, 1] * t  # (cards, strands, nr, 3)
    # each card's strands gather toward its centre line toward the tips: locks with a little air
    # between them at the ends, instead of one even sheet (the helmet look)
    C = V.mean(2)[:, None]
    P = P + (C - P) * (0.5 * (np.arange(nr) / (nr - 1)) ** 1.3)[None, None, :, None]
    jit = rng.normal(0, 0.0016, (n_cards, per_card, 1, 3)) * (0.4 + np.arange(nr) / nr)[None, None, :, None]
    P = (P + jit).reshape(-1, nr, 3)
    # the game's cards stack in layers off the scalp; real hair lies closer: pull every point toward
    # the skin, keeping a 7 mm minimum, so the hair hugs the skull instead of standing off like a cap.
    # Behind the face it hugs the convex hull of the head instead of the skin: pulled onto the skin
    # the strands wrapped round each ear and drew a dark ear-shaped lump; real hair bridges the ear.
    import bmesh
    from mathutils.bvhtree import BVHTree
    body = bpy.data.objects["Body"]
    bev = body.evaluated_get(dg)
    bme = bev.to_mesh()
    bme.transform(body.matrix_world)
    tree = BVHTree.FromPolygons([v.co.copy() for v in bme.vertices], [list(f.vertices) for f in bme.polygons])
    hb_ = bmesh.new()
    for v in bme.vertices:
        if v.co.z > head_z - 0.03:
            hb_.verts.new(v.co)
    bmesh.ops.convex_hull(hb_, input=hb_.verts)
    for v in [v for v in hb_.verts if not v.link_faces]:
        hb_.verts.remove(v)
    bmesh.ops.recalc_face_normals(hb_, faces=hb_.faces)
    hull = BVHTree.FromBMesh(hb_)
    hb_.free()
    bev.to_mesh_clear()
    face_y = head_y - 0.035
    flat = P.reshape(-1, 3)
    for i in range(len(flat)):
        q = Vector(flat[i].tolist())
        t_ = hull if q.y > face_y and q.z > head_z - 0.03 and not NO_HULL else tree
        loc, nrm, _, d = t_.find_nearest(q)
        if loc is not None and t_ is hull and (q - loc).dot(nrm) < 0:  # inside the hull: push out
            flat[i] = np.array(loc + nrm * HUG_MIN)
            continue
        if loc is not None and d > HUG_MIN and d < 0.06:
            flat[i] = np.array(loc + (q - loc) * ((HUG_MIN + (d - HUG_MIN) * HUG) / d))
        elif loc is not None and t_ is hull and d >= 0.06:  # a stray card flung off the crown
            flat[i] = np.array(loc + (q - loc) * (0.02 / d))
    P = flat.reshape(P.shape)
    # volume (anti-cap): hair over the top of the head rises off the skull through the middle of each
    # strand, so the outline is a head of hair with body rather than a painted shell
    vol = HERO.get("volume", 0.0)
    if vol > 0:
        hc0 = np.array([0.0, head_y, head_z + 0.08])
        s_ = np.sin(np.pi * np.clip(np.arange(nr) / (nr - 1) * 1.6, 0, 1))[None, :, None]
        out = P - hc0
        out /= np.maximum(np.linalg.norm(out, axis=2, keepdims=True), 1e-6)
        up = np.clip((P[..., 2:3] - (head_z + 0.02)) / 0.06, 0, 1)
        P = P + out * vol * s_ * up * rng.uniform(0.5, 1.3, (len(P), 1, 1))
    # tousle: each lock's tips go their own way (short hair that's been slept rough, not combed flat)
    tou = HERO.get("tousle", 0.0)
    if tou > 0:
        grp = np.repeat(rng.normal(0, 1, (len(P) // per_card + 1, 1, 3)), per_card, axis=0)[:len(P)]
        P = P + grp * tou * ((np.arange(nr) / (nr - 1)) ** 1.5)[None, :, None]
    # flyaways: a few strands lift and wander toward their tips, so the outline is hair, not a shell
    fly = rng.random(len(P)) < 0.012
    wob = rng.normal(0, 0.0025, (len(P), 1, 3)) * (np.arange(nr) / nr)[None, :, None] ** 1.5
    P = P + wob * fly[:, None, None]
    # drop strands that float well off the skull (thin outer cards caught by the rim light read as
    # white wire loops round the head); hair hanging below the head is not tested
    off = np.zeros(len(P), dtype=bool)
    for k in range(len(P)):
        for q in P[k, ::2]:
            if q[2] > head_z - 0.02:
                loc, _n, _i, dd = tree.find_nearest(Vector(q.tolist()))
                if loc is not None and dd > 0.032:
                    off[k] = True
                    break
    print("strand hair: %d strands, %d dropped floating off the skull" % (len(P), off.sum()))
    P = P[~off]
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
    hu = HERO.get("hairline_up", 0.0)
    if hu > 0:  # a higher front hairline (a receding, older man's): the shell's front edge stays where
        # the game cut it, so measure from it and count front roots that close as edge roots
        front = P[:, 0, 1] < head_y - 0.04
        edge_d = np.where(front, np.maximum(0.0, edge_d - hu), edge_d)
    ramp = np.clip(edge_d / HERO.get("edge_soft", 0.026), 0, 1)
    alive = rng.random(len(P)) < 0.06 + 0.94 * ramp ** 0.9
    P, ramp = P[alive], ramp[alive]
    print("strand hair: %d kept after the soft hairline" % len(P))
    # at the hairline the surviving hairs are short and fine (baby hairs), not long strands along it
    keep = np.maximum(2, np.round(nr * rng.uniform(0.75, 1.0, len(P)) * (0.3 + 0.7 * ramp ** 0.7))).astype(int)
    ss = HERO.get("short_sides", 0.0)
    if ss > 0:  # soldier's cut: sides and back cropped close, the top left longer
        side = P[:, 0, 2] < head_z + 0.075
        keep = np.where(side, np.maximum(2, np.round(keep * (1 - ss))), keep).astype(int)
    lm = HERO.get("length_mul", 1.0)
    if lm != 1.0:  # a shorter cut overall
        keep = np.maximum(2, np.round(keep * lm)).astype(int)
    fz = HERO.get("fringe_z")
    if fz is not None:  # brushed up off the brow: no strand reaches down over the forehead; it ends
        # where it would cross below fringe_z (metres above the eyes) in front of the head
        eo = bpy.data.objects.get("Body_EyeLeft")  # the eyeball itself: the shared skeleton's eye bone
        eye_z = ((eo.matrix_world.translation if eo else arm.matrix_world @ arm.pose.bones["LeftEye"].head).z
                 if not eo else sum((eo.matrix_world @ Vector(c)).z for c in eo.bound_box) / 8)  # may sit off it
        edge = eye_z + fz + rng.normal(0, 0.005, (len(P), 1))  # uneven ends, not a cut line
        low = (P[:, :, 2] < edge) & (P[:, :, 1] < head_y - 0.05)
        first = np.where(low.any(1), low.argmax(1), nr)
        gone = first < 2
        keep = np.minimum(keep, first).astype(int)
        P, keep = P[~gone], keep[~gone]
        ramp = ramp[~gone]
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


def tendrils(mat, count):
    """Loose face-framing locks at the temples for tied-back hair: a few wavy strands that slipped
    out of the tie and fall past the cheekbones. Grown on the rest-pose body, parented to Head."""
    from mathutils import Matrix
    from mathutils.bvhtree import BVHTree
    body = bpy.data.objects["Body"]
    me = body.data
    hb = arm.data.bones["Head"]
    eyes = [arm.data.bones[n].head_local for n in ("LeftEye", "RightEye")]
    tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [list(f.vertices) for f in me.polygons])
    rng = np.random.default_rng(21)
    strands = []
    for e in eyes:
        sg = 1 if e.x > 0 else -1
        # temple roots: just in front of the ear, from brow height up to the hairline
        roots = [v.co.copy() for v in me.vertices
                 if 0.055 < v.co.x * sg < 0.08 and e.z + 0.005 < v.co.z < e.z + 0.05
                 and e.y - 0.005 < v.co.y < e.y + 0.045]
        if not roots:
            continue
        lock_n = 3
        for lk in range(lock_n):  # a few locks, each a bundle of strands
            r0 = roots[rng.integers(len(roots))]
            L = rng.uniform(0.07, 0.1)
            phase = rng.uniform(0, 6.3)
            for _ in range(count // (2 * lock_n)):
                q = r0 + Vector(rng.normal(0, 0.003, 3).tolist())
                pts = []
                for i in range(13):
                    t = i / 12
                    loc, nrm, _, d = tree.find_nearest(q)
                    if loc is not None and (q - loc).dot(nrm) < 0.004:
                        q = loc + nrm * 0.004
                    elif loc is not None and d > 0.012:  # falls along the cheek, not out in the air
                        q = loc + (q - loc) * (0.012 / d)
                    pts.append(q.copy())
                    wave = math.sin(phase + t * 9.0) * 0.35
                    d_ = Vector((sg * (0.06 + wave * 0.3), 0.02 + 0.08 * t, -1)).normalized()
                    q = q + d_ * (L / 12) + Vector(rng.normal(0, 0.0007, 3).tolist())
                strands.append(pts)
    if not strands:
        return
    hc = bpy.data.hair_curves.new("Tendrils")
    hc.add_curves([len(st) for st in strands])
    pos = np.array([list(q) for st in strands for q in st], dtype=np.float32)
    rad = np.array([0.0001 * (1 - 0.8 * i / (len(st) - 1)) for st in strands for i in range(len(st))],
                   dtype=np.float32)
    hc.attributes["position"].data.foreach_set("vector", pos.ravel())
    ra = hc.attributes.get("radius") or hc.attributes.new("radius", "FLOAT", "POINT")
    ra.data.foreach_set("value", rad)
    hc.materials.append(mat)
    ob = bpy.data.objects.new("Tendrils", hc)
    sc.collection.objects.link(ob)
    ob.parent = arm
    ob.parent_type = "BONE"
    ob.parent_bone = "Head"
    ob.matrix_parent_inverse = (arm.matrix_world @ hb.matrix_local @ Matrix.Translation((0, hb.length, 0))).inverted()


head_z = (arm.matrix_world @ arm.pose.bones["Head"].head).z
head_y = (arm.matrix_world @ arm.pose.bones["Head"].head).y
hm = hair_mat("StrandHair", *HERO.get("melanin", (0.75, 0.45)), rand=HERO.get("hair_random", 0.12))
for ob in list(bpy.data.objects):
    if ob.type == "MESH" and ob.name.startswith("Head_HairCards"):
        cards_to_strands(ob, HERO.get("strands_per_card", 24), hm)
if HERO.get("tendrils"):
    tendrils(hm, HERO["tendrils"])
for ob in list(bpy.data.objects):
    if ob.type == "MESH" and ob.name.startswith("Head_Hair") and "Cards" not in ob.name:
        if ob.name.startswith("Head_HairBase") and not HERO.get("show_base"):  # strands + painted
            ob.hide_render = True  # scalp do it; the shell's cut edge read as a hard cap line
        elif ob.name.startswith("Head_HairBase"):  # short hair: a dark matte scalp under thin strands
            for m in ob.data.materials:
                if m and m.node_tree and m.node_tree.nodes.get("Principled BSDF"):
                    bp = m.node_tree.nodes["Principled BSDF"]
                    bp.inputs["Base Color"].default_value = (*[c * 0.45 for c in col], 1)
                    bp.inputs["Roughness"].default_value = 0.9
        elif ob.name.startswith("Head_HairTie"):  # the tie: dark, matte
            for m in ob.data.materials:
                if m and m.node_tree and m.node_tree.nodes.get("Principled BSDF"):
                    bp = m.node_tree.nodes["Principled BSDF"]
                    bp.inputs["Base Color"].default_value = (*[c * 0.6 for c in col], 1)
                    bp.inputs["Roughness"].default_value = 0.85
        else:  # the solid volume the game needs under its cards: strands carry the look here
            ob.hide_render = True

# ---------------------------------------------------------------- face hair: stubble, brows, lashes
# Short strands grown on the rest-pose body and parented to the Head bone. Brows and lashes in
# particular take away the bare, staring look a painted-only face has in a close portrait.
def face_hair():
    from mathutils import Matrix
    body = bpy.data.objects["Body"]
    me = body.data
    bones = arm.data.bones
    hb = bones["Head"]
    cy = hb.head_local.y
    eyes = [bones[n].head_local for n in ("LeftEye", "RightEye")]
    jaw = bones.get("Jaw")
    jz = jaw.head_local.z if jaw else hb.head_local.z - 0.06
    mouth_z = jz + 0.048
    rng = np.random.default_rng(11)
    tris = []
    me.calc_loop_triangles()
    for t in me.loop_triangles:
        tris.append([me.vertices[i].co.copy() for i in t.vertices] + [t.normal.copy(), t.area])

    def sample(region, n):  # area-weighted random points on the faces whose centre is in region
        sel = [t for t in tris if region((t[0] + t[1] + t[2]) / 3)]
        if not sel:
            return []
        w = np.array([t[4] for t in sel])
        idx = rng.choice(len(sel), n, p=w / w.sum())
        out = []
        for k in idx:
            a, b, c, nrm, _ = sel[k]
            u, v = rng.random(), rng.random()
            if u + v > 1:
                u, v = 1 - u, 1 - v
            out.append((a + (b - a) * u + (c - a) * v, nrm))
        return out

    strands = []  # (points, root radius)

    def grow(roots, direction, length, segs, radius, lift=0.0004, curl=0.0, flat=0.6):
        for p0, nrm in roots:
            d = direction(p0, nrm)
            d = (d - nrm * d.dot(nrm) * flat).normalized()
            L = rng.uniform(*length)
            pts, q = [], p0 + nrm * lift
            for i in range(segs + 1):
                pts.append(q.copy())
                d = (d + Vector((0, 0, -curl)) + nrm * 0.15 * (1 - i / segs)).normalized()
                q = q + d * (L / segs)
            strands.append((pts, radius))

    kind = HERO.get("beard_strands")
    if kind:
        def cheek(x):
            return mouth_z + 0.012 + 0.028 * min(1.0, max(0.0, (abs(x) - 0.025) / 0.04)) ** 2

        def jawline(c):
            if c.y > cy + 0.005 or abs(c.x) > 0.078 or c.z < jz - 0.06 or c.z > cheek(c.x):
                return False
            lips = (c.x / 0.027) ** 2 + ((c.z - (mouth_z - 0.006)) / 0.011) ** 2 < 1 and c.y < cy - 0.08
            neck = abs(c.x) > 0.05 and c.z < jz - 0.025
            return not lips and not neck
        n = HERO.get("beard_count", 26000)
        L = HERO.get("beard_len", (0.0022, 0.0045))
        grow(sample(jawline, n), lambda p, nr: Vector((p.x * 3, -0.2, -1)), L, 2, 0.00005)
    n_beard = len(strands)
    # brows: many fine, short hairs lying close to the skin in a tapered arch (full and soft at the
    # inner end, a thin tail), hairs combed up at the head of the brow and out along the body, the
    # upper hairs angled down and the lower ones up so they meet in a soft ridge. A loose scatter of
    # strays round the edge keeps the outline soft instead of a drawn-on block.
    def brow_mid(t, e):  # height of the brow's ridge line at t (0 inner end .. 1 tail): arch, then dip
        arch = 0.0058 * math.sin(math.pi * min(1.0, t / 0.68) * 0.5)
        return e.z + 0.0125 + arch - 0.006 * max(0.0, t - 0.68) ** 1.3

    brow_roots = []
    for e in eyes:
        sg = 1 if e.x > 0 else -1

        def brow_half(t):
            return 0.0034 * (1 - 0.72 * t ** 1.2) * (0.75 + 0.25 * min(1.0, t / 0.12))

        def brow(c, e=e, sg=sg, spread=1.0):
            if c.y > cy - 0.05:
                return False
            t = (c.x * sg - 0.012) / 0.046  # 0 inner end .. 1 tail
            if t < -0.02 or t > 1.0:
                return False
            return abs(c.z - brow_mid(t, e)) < brow_half(max(0.0, t)) * spread
        n_b = HERO.get("brow_count", 1000)  # hairs per brow: ~1000 fine hairs reads full, not painted
        core = sample(brow, int(n_b))
        strays = [q for q in sample(lambda c, b=brow: b(c, spread=1.9), int(n_b * 0.5))
                  if not brow(q[0])][: int(n_b * 0.12)]
        brow_roots += [(p, nr, e, sg) for p, nr in core + strays]

    def brow_dir(p, nrm, e, sg):
        t = max(0.0, (p.x * sg - 0.012) / 0.046)
        mid = brow_mid(t, e)
        up = max(0.0, 1 - t * 3.5)  # head of the brow: hairs stand up
        across = (mid - p.z) * 110  # above the ridge comb down, below it comb up
        tail = -0.25 * max(0.0, t - 0.7)
        return Vector((sg * (1 - 0.7 * up), -0.05, 0.15 + 0.9 * up + across + tail))
    for p, nr, e, sg in brow_roots:
        t = max(0.0, (p.x * sg - 0.012) / 0.046)
        L = (0.0045 - 0.0018 * t, 0.0065 - 0.0026 * t)
        grow([(p, nr)], lambda q, n_, e=e, sg=sg: brow_dir(q, n_, e, sg), L, 3,
             0.00003 * rng.uniform(0.7, 1.15), lift=0.0002, flat=0.92)
    n_brow = len(strands)
    # upper lashes: on the lid margin just in front of each eyeball, curling forward and up
    eye_obs = [o for o in bpy.data.objects if o.name.startswith("Body_Eye")]
    for eo in eye_obs:
        side = "LeftEye" if "Left" in eo.name else "RightEye"
        c0 = bones[side].head_local.copy()  # rest pose, like the body vertices
        r = max(v.co.length for v in eo.data.vertices)  # the sphere mesh is centred on its origin
        rim = [(v.co.copy(), v.normal.copy()) for v in me.vertices
               if r * 0.9 < (v.co - c0).length < r + 0.0035 and v.co.z > c0.z + r * 0.05
               and v.co.y < c0.y - r * 0.55]
        if not rim:
            continue
        pick = [rim[k] for k in rng.integers(0, len(rim), HERO.get("lash_count", 170))]
        ll = HERO.get("lash_len", (0.006, 0.0085))
        grow(pick, lambda p, nr: Vector(((p.x - c0.x) * 2.6, -1, 0.35)), ll, 3, 0.00005, lift=0.0002, curl=-0.3)
        low = [(v.co.copy(), v.normal.copy()) for v in me.vertices
               if r * 0.9 < (v.co - c0).length < r + 0.003 and c0.z - r * 0.75 < v.co.z < c0.z - r * 0.35
               and v.co.y < c0.y - r * 0.5]
        if low:
            pick = [low[k] for k in rng.integers(0, len(low), 50)]
            grow(pick, lambda p, nr: Vector(((p.x - c0.x) * 2, -1, -0.5)), (0.002, 0.0035), 2, 0.00003,
                 lift=0.0002, curl=0.2)
    if not strands:
        return
    hc = bpy.data.hair_curves.new("FaceHair")
    hc.add_curves([len(s[0]) for s in strands])
    pos = np.array([list(q) for s in strands for q in s[0]], dtype=np.float32)
    rad = np.array([s[1] * (1 - 0.75 * i / (len(s[0]) - 1)) for s in strands for i in range(len(s[0]))],
                   dtype=np.float32)
    hc.attributes["position"].data.foreach_set("vector", pos.ravel())
    ra = hc.attributes.get("radius") or hc.attributes.new("radius", "FLOAT", "POINT")
    ra.data.foreach_set("value", rad)
    mel = HERO.get("melanin", (0.75, 0.45))
    hc.materials.append(hair_mat("FaceHairMat", min(1.0, mel[0] * 1.05 + 0.05), mel[1], rand=0.2, rough=0.4))
    bmel = HERO.get("brow_melanin", (mel[0] * 0.8, min(1.0, mel[1] * 1.15)))
    hc.materials.append(hair_mat("BrowHairMat", bmel[0], bmel[1], rand=0.35, rough=0.45))
    # brows use the second material (strands are stored brows-after-beard, see n_brow / n_beard)
    mi = hc.attributes.new("material_index", "INT", "CURVE")
    mi.data.foreach_set("value", [1 if n_beard <= k < n_brow else 0 for k in range(len(strands))])
    ob = bpy.data.objects.new("FaceHair", hc)
    sc.collection.objects.link(ob)
    ob.parent = arm
    ob.parent_type = "BONE"
    ob.parent_bone = "Head"
    ob.matrix_parent_inverse = (arm.matrix_world @ hb.matrix_local @ Matrix.Translation((0, hb.length, 0))).inverted()


face_hair()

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
bg.inputs[0].default_value = (0.014, 0.019, 0.032, 1)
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
# heroic portrait lighting (the camera looks from the front-left): a soft warm key high on the far
# side of the face (short lighting: models the cheekbones and jaw, catchlights in both eyes), a dim
# cool fill on the camera side so the near cheek stays readable but in shade, a cool rim at head
# height from behind on the key side (outlines jaw and hair without blowing out the crown), and a
# faint cool kicker behind the camera side to lift the hair off the dark sky.
light("AREA", (0.85, -1.85, H + 0.8), 170, (1.0, 0.85, 0.7), size=1.0, target=(0, 0, H))
light("AREA", (-2.0, -1.4, H + 0.1), 20, (0.74, 0.77, 0.86), size=2.5, target=(0, 0, H))
light("AREA", (1.6, 1.7, H + 0.05), 110, (0.55, 0.7, 1.0), size=1.1, target=(0, 0, H))
light("AREA", (-1.2, 1.8, H + 0.5), 5, (0.7, 0.78, 1.0), size=0.8, target=(0, 0, H))  # fair hair: keep low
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
    sc.render.resolution_x, sc.render.resolution_y = int(w * args.scale), int(h * args.scale)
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
