"""Emberfall base body v2: realistic CC0 anatomy on our 56-bone skeleton (script-only Blender).

python build_body_mh.py OUT_DIR MPFB_DATA_DIR
  MPFB_DATA_DIR = src/mpfb/data of github.com/makehumancommunity/mpfb2 (assets are CC0 1.0).
Writes OUT_DIR/base_body.blend and OUT_DIR/emberfall_base_body.glb.

Why: the v1 body was built from ~170 code primitives and read lumpy (separate muscle
blobs, bulging knees, boxy shoulders). This takes the MakeHuman base mesh (realistic
proportions, edge loops laid out for deformation, its own UVs), shapes it to an adult
male hero with MakeHuman's macro targets, places the skeleton on MakeHuman's joint
helpers and uses its painted game-engine weights. Bones are renamed to Godot's
SkeletonProfileHumanoid names, so the rig standard, gear slots, cloth bones and the
Godot setup all stay the same.
"""
import gzip
import json
import math
import os
import sys

import bpy
import numpy as np

import bmesh  # noqa: E402  (bpy must load first)

OUT, DATA = sys.argv[1], sys.argv[2]
HEIGHT = 1.84  # hero height to the top of the head (m)
# MakeHuman macro targets: adult caucasian male, muscular, lean (weeks adrift: little fat)
TARGETS = [("macrodetails/caucasian-male-young", 1.0),
           ("macrodetails/universal-male-young-averagemuscle-averageweight", 0.2),
           ("macrodetails/universal-male-young-maxmuscle-averageweight", 0.4),
           ("macrodetails/universal-male-young-maxmuscle-minweight", 0.4)]  # lean, worked castaway
# Face sculpt (M, 21 Dec: much more face detail, a unique rugged hero look, original): MakeHuman's own
# CC0 detail targets, copied into mh_targets/ (source: makehumancommunity/makehuman data/targets).
# A weathered seafarer: heavy brow ridge, high cheekbones over hollow cheeks, square jaw and strong
# chin, a nose with a hump (broken once), hooded eyes, deep laugh lines, thick neck.
FACE_TARGETS = [
    ("eyebrows-trans-forward", 0.15), ("eyebrows-angle-down", 0.2),  # brow ridge, stern set
    ("forehead-temple-decr", 0.25),
    ("l-cheek-bones-incr", 0.45), ("r-cheek-bones-incr", 0.45),
    ("l-cheek-volume-decr", 0.25), ("r-cheek-volume-decr", 0.25),  # hollow under the cheekbones
    ("l-cheek-inner-decr", 0.2), ("r-cheek-inner-decr", 0.2),
    ("head-square", 0.2), ("head-age-incr", 0.15),
    ("chin-prominent-incr", 0.4), ("chin-width-incr", 0.2), ("chin-bones-incr", 0.35),
    ("chin-height-incr", 0.15), ("chin-cleft-incr", 0.3),
    ("nose-hump-incr", 0.45), ("nose-width1-incr", 0.2), ("nose-point-width-incr", 0.2),
    ("nose-scale-vert-incr", 0.15), ("nose-flaring-incr", 0.2),
    ("mouth-laugh-lines-in", 0.45), ("mouth-lowerlip-volume-incr", 0.25), ("mouth-cupidsbow-incr", 0.35),
    ("mouth-angles-down", 0.15),
    ("l-eye-bag-incr", 0.3), ("r-eye-bag-incr", 0.3), ("l-eye-eyefold-down", 0.3), ("r-eye-eyefold-down", 0.3),
    ("l-ear-rot-backward", 0.2), ("r-ear-rot-backward", 0.2),
    ("neck-scale-horiz-incr", 0.15)]
FACE_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mh_targets")

# MakeHuman game-engine rig -> Godot humanoid names
NAMES = {"Root": "Root", "pelvis": "Hips", "spine_01": "Spine", "spine_02": "Chest", "spine_03": "UpperChest",
         "neck_01": "Neck", "head": "Head"}
for s, S in (("l", "Left"), ("r", "Right")):
    NAMES.update({
        "clavicle_" + s: S + "Shoulder", "upperarm_" + s: S + "UpperArm", "lowerarm_" + s: S + "LowerArm",
        "hand_" + s: S + "Hand", "thigh_" + s: S + "UpperLeg", "calf_" + s: S + "LowerLeg",
        "foot_" + s: S + "Foot", "ball_" + s: S + "Toes",
        "thumb_01_" + s: S + "ThumbMetacarpal", "thumb_02_" + s: S + "ThumbProximal", "thumb_03_" + s: S + "ThumbDistal"})
    for mh, gd in (("index", "Index"), ("middle", "Middle"), ("ring", "Ring"), ("pinky", "Little")):
        for i, seg in ((1, "Proximal"), (2, "Intermediate"), (3, "Distal")):
            NAMES["%s_0%d_%s" % (mh, i, s)] = S + gd + seg


def read_obj(path):
    V, VT, F = [], [], []
    group = None
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vt "):
            VT.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("g "):
            group = line.split()[1]
        elif line.startswith("f "):
            idx = [p.split("/") for p in line.split()[1:]]
            F.append(([int(p[0]) - 1 for p in idx], [int(p[1]) - 1 for p in idx], group))
    return np.array(V), np.array(VT), F


def apply_target(V, name, w):
    with gzip.open(os.path.join(DATA, "targets", name + ".target.gz"), "rt") as fh:
        for line in fh:
            p = line.split()
            if len(p) == 4 and not line.startswith("#"):
                V[int(p[0])] += w * np.array([float(p[1]), float(p[2]), float(p[3])])


def apply_face_target(V, name, w):
    for line in open(os.path.join(FACE_DIR, name + ".target")):
        p = line.split()
        if len(p) == 4 and not line.startswith("#"):
            V[int(p[0])] += w * np.array([float(p[1]), float(p[2]), float(p[3])])


FACE_SUBDIV = True  # one smoothed subdivision of the face (forehead to throat, ears included)


def face_subdivide(body, arm_d):
    """Split every face of the front of the head once with smoothing, so jaw, nose, lips, eyelids and
    ears get rounder silhouettes and room for the sculpt (M, 21 Dec: much more face detail). Vertex
    weights and UVs are interpolated by bmesh; the scalp under the hair is left as it is."""
    me = body.data
    names = [g.name for g in body.vertex_groups]
    hy = arm_d.bones["Head"].head_local.y
    hz = arm_d.bones["Head"].head_local.z
    top = max(v.co.z for v in me.vertices)
    front = set()
    for v in me.vertices:
        if v.groups:
            b = names[max(v.groups, key=lambda x: x.weight).group]
            if b in ("Head", "Jaw") and v.co.y < hy + 0.035 and v.co.z < hz + 0.75 * (top - hz):
                front.add(v.index)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    faces = [f for f in bm.faces if all(v.index in front for v in f.verts)]
    edges = list({e for f in faces for e in f.edges})
    bmesh.ops.subdivide_edges(bm, edges=edges, cuts=1, smooth=0.5, use_grid_fill=True, use_smooth_even=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(me)
    bm.free()


TEX = 4096  # 4K hero skin (M, 20 Dec: 'a real good texture')


def _bake_self(ob, kind, name, float_buf=False, samples=1, emit_mat=None):
    """Bake one pass of OB onto its own UVs; returns (TEX, TEX, 3) floats, row 0 at the bottom."""
    img = bpy.data.images.new(name, TEX, TEX, alpha=False, float_buffer=float_buf)
    img.colorspace_settings.name = "Non-Color"
    m = emit_mat or bpy.data.materials.new("Bake_" + name)
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    m.node_tree.nodes.active = node
    ob.data.materials.clear()
    ob.data.materials.append(m)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.render.bake.use_selected_to_active = False
    sc.render.bake.margin = 8
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type=kind)
    a = np.empty(TEX * TEX * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(TEX, TEX, 4)[..., :3]


def ell(P, c, r, soft=0.6):
    """1 inside an ellipsoid, fading to 0 at (1 + soft) radii."""
    d = np.linalg.norm((P - np.asarray(c)) / np.asarray(r), axis=-1)
    return np.clip((1 + soft - d) / soft, 0, 1)


BEARD = False  # matches build_gear.BEARD: beard shading on the skin only with a beard


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def face_landmarks(V, joint):
    """Surface points on the face, found from the mesh itself (works for any MakeHuman shape)."""
    L = {}
    eye = {s: joint["joint-%s-eye" % s] for s in "lr"}
    ez = (eye["l"][2] + eye["r"][2]) / 2
    head = V[V[:, 2] > ez - 0.13]

    def front(x, z, r=0.006):
        near = head[(np.abs(head[:, 0] - x) < r) & (np.abs(head[:, 2] - z) < r)]
        return near[near[:, 1].argmin()]

    mid = head[np.abs(head[:, 0]) < 0.004]
    band = mid[(mid[:, 2] < ez - 0.01) & (mid[:, 2] > ez - 0.06)]
    L["nose"] = band[band[:, 1].argmin()]
    nz = L["nose"][2]

    def mid_front(z0, z1):
        b = mid[(mid[:, 2] > nz - z1) & (mid[:, 2] < nz - z0)]
        return b[b[:, 1].argmin()]

    L["mouth"] = mid_front(0.015, 0.05)  # front of the lips, below the nose
    L["chin"] = mid_front(0.05, 0.085)
    for s, sg in (("l", 1), ("r", -1)):
        e = eye[s]
        L["brow_" + s] = front(e[0] + 0.004 * sg, e[2] + 0.02)
        L["cheek_" + s] = front(e[0] + 0.012 * sg, e[2] - 0.04, r=0.01)
        ring = head[np.abs(head[:, 2] - (ez - 0.012)) < 0.02]
        side = ring[ring[:, 0] * sg > 0]
        L["ear_" + s] = side[(side[:, 0] * sg).argmax()]
    L["eye_z"] = ez
    L["top"] = V[:, 2].max()
    L["head_y"] = (head[:, 1].min() + head[:, 1].max()) / 2
    return L


def seg_xz(P, a, b):
    """Distance in the front (x, z) plane from every texel's surface point to the segment a-b; a and
    b are (x, z). Used for painted lines and scars on the front of the face."""
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    q = P[..., [0, 2]]
    ab = b - a
    t = np.clip(((q - a) @ ab) / max(1e-9, float(ab @ ab)), 0, 1)
    return np.linalg.norm(q - (a + t[..., None] * ab), axis=-1)


def poly_xz(P, pts):
    """Distance to a polyline of (x, z) points (min over its segments)."""
    return np.min([seg_xz(P, a, b) for a, b in zip(pts, pts[1:])], axis=0)


def face_marks(L, joint):
    """Where the face's lines and scars run, in the front (x, z) plane, shared by the albedo and the
    detail normal so paint and relief line up. Original design: a weathered, sea-worn face with an
    old blade scar cutting down through the left brow onto the cheekbone and a split-lip scar on the
    right of the mouth running to the chin."""
    nz, mz, cz = L["nose"][2], L["mouth"][2], L["chin"][2]
    eye = {s: np.asarray(joint["joint-%s-eye" % s]) for s in "lr"}
    M = {}
    for s, sg in (("l", 1), ("r", -1)):
        # nasolabial fold: from beside the nostril wing, curving down and out past the mouth corner
        M["naso_" + s] = [(0.016 * sg, nz - 0.002), (0.024 * sg, nz - 0.014), (0.029 * sg, mz - 0.002),
                          (0.031 * sg, mz - 0.014)]
        # tear trough / under-eye crease and the lower lid line
        e = eye[s]
        M["trough_" + s] = [(e[0] - 0.012 * sg, e[2] - 0.012), (e[0] + 0.0 * sg, e[2] - 0.017),
                            (e[0] + 0.014 * sg, e[2] - 0.015)]
        # marionette line: short crease below the mouth corner
        M["mar_" + s] = [(0.027 * sg, mz - 0.006), (0.029 * sg, mz - 0.022)]
    el = eye["l"]
    # blade scar: forehead -> through the left brow (breaks it) -> over the lid edge -> cheekbone
    M["scar_brow"] = [(el[0] - 0.006, el[2] + 0.045), (el[0] + 0.0, el[2] + 0.02), (el[0] + 0.004, el[2] + 0.012),
                      (el[0] + 0.01, el[2] - 0.02), (el[0] + 0.014, el[2] - 0.034)]
    # split lip: upper lip right of centre, through the lip line, down onto the chin
    M["scar_lip"] = [(-0.011, mz + 0.012), (-0.009, mz - 0.002), (-0.006, mz - 0.016), (-0.004, cz - 0.004)]
    # glabella: two short vertical frown lines between the brows
    bz = (L["brow_l"][2] + L["brow_r"][2]) / 2
    M["frown_l"] = [(0.005, bz - 0.002), (0.0058, bz + 0.004), (0.0052, bz + 0.009)]
    M["frown_r"] = [(-0.005, bz - 0.002), (-0.0062, bz + 0.005), (-0.0058, bz + 0.008)]
    return M


def paint_face(base, P, L, joint, mix, rgb, scalp):
    """Face painting for reading at game scale and close up: value structure (sockets, under-eye,
    cheekbone light, hollows, nasolabial folds), wind- and salt-burned colour (nose, ears, cheeks),
    lips with a darker upper lip, mouth-corner and lip-line shadow, two healed scars, moles."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    front = smooth(L["head_y"] - 0.02, L["head_y"] - 0.06, y) * smooth(L["chin"][2] - 0.04, L["chin"][2] - 0.01, z)
    front *= 1 - scalp
    M = face_marks(L, joint)
    nz, mz = L["nose"][2], L["mouth"][2]
    # eye sockets: cool, slightly darker all round the eye; upper lid crease a touch deeper
    sock = np.zeros_like(z)
    under = np.zeros_like(z)
    for s, sg in (("l", 1), ("r", -1)):
        e = np.asarray(joint["joint-%s-eye" % s])
        sock = np.maximum(sock, ell(P, e + np.array([0.002 * sg, -0.006, 0.002]), (0.022, 0.02, 0.016), soft=0.9))
        under = np.maximum(under, ell(P, e + np.array([0.002 * sg, -0.01, -0.016]), (0.016, 0.014, 0.0065), soft=0.9))
    base = mix(base, rgb(126, 90, 94), 0.22 * sock * front)
    base = mix(base, rgb(112, 78, 82), 0.18 * under * front)  # tired under-eyes (toned down: read as bruises)
    # cheekbone light and the hollow beneath it (mid-scale form that survives a 15 px face)
    for s, sg in (("l", 1), ("r", -1)):
        c = np.asarray(L["cheek_" + s])
        bone = ell(P, c + np.array([0.012 * sg, 0.002, 0.008]), (0.02, 0.02, 0.01), soft=0.9)
        hollow = ell(P, c + np.array([0.016 * sg, 0.008, -0.022]), (0.016, 0.02, 0.016), soft=0.9)
        base = mix(base, rgb(214, 160, 134), 0.22 * bone * front)
        base = mix(base, rgb(130, 86, 74), 0.24 * hollow * front)
    # wind and salt burn: raw red nose tip and ridge, ear rims, upper cheeks; slightly purple nose tip
    burn = 0.9 * ell(P, L["nose"], (0.012, 0.016, 0.012), soft=0.8)
    burn = np.maximum(burn, 0.6 * ell(P, L["nose"] + np.array([0, 0.008, 0.02]), (0.006, 0.01, 0.018), soft=0.8))
    for s in "lr":
        burn = np.maximum(burn, 0.8 * ell(P, L["ear_" + s] + np.array([0, 0.004, 0.012]), (0.01, 0.02, 0.022), soft=0.7))
        burn = np.maximum(burn, 0.7 * ell(P, L["cheek_" + s] + np.array([0, 0, 0.004]), (0.02, 0.018, 0.012), soft=0.9))
    base = mix(base, rgb(178, 86, 78), 0.34 * burn)
    base = mix(base, rgb(150, 82, 96), 0.12 * ell(P, L["nose"], (0.007, 0.008, 0.007), soft=0.8))
    # lines: nasolabial folds, tear troughs, marionette lines, frown lines (soft dark bands with a light
    # edge on the upper side, like a fold catching light)
    def line(key, w, amt, col=rgb(112, 70, 62), lift=0.0):
        d = poly_xz(P, M[key])
        band = np.exp(-(d / w) ** 2) * front
        out = mix(base, col, amt * band)
        return out
    for s in "lr":
        base = line("naso_" + s, 0.0045, 0.6, rgb(104, 62, 56))
        base = line("trough_" + s, 0.0022, 0.3, rgb(104, 70, 74))
        base = line("mar_" + s, 0.0024, 0.22)
    base = line("frown_l", 0.001, 0.22)
    base = line("frown_r", 0.001, 0.22)
    # forehead lines painted lightly too (the normal map carries most of them)
    ez = L["eye_z"]
    fore = smooth(L["brow_l"][2] + 0.01, L["brow_l"][2] + 0.02, z) * (1 - smooth(L["brow_l"][2] + 0.05,
                                                                              L["brow_l"][2] + 0.06, z))
    fore *= (np.abs(x) < 0.05) * front
    wav = np.clip(np.sin((z - ez) * 2 * np.pi / 0.009 + 0.6 * np.sin(x * 90)) - 0.55, 0, 1)
    base = mix(base, rgb(128, 84, 70), 0.35 * fore * wav)
    # lips: upper lip darker and cooler, lower lip fuller with a soft highlight, dark lip line and corners
    lip_c = np.asarray(L["mouth"])
    upper = ell(P, lip_c + np.array([0, 0.003, 0.0035]), (0.021, 0.01, 0.0035), soft=0.5)
    lower = ell(P, lip_c + np.array([0, 0.002, -0.0055]), (0.02, 0.01, 0.005), soft=0.5)
    base = mix(base, rgb(140, 80, 76), 0.35 * upper)  # lighter: a dark upper lip read as a moustache
    base = mix(base, rgb(170, 98, 92), 0.45 * lower)
    base = mix(base, rgb(206, 140, 130), 0.25 * ell(P, lip_c + np.array([0, -0.002, -0.006]), (0.009, 0.01, 0.0018)))
    mline = np.exp(-((z - (lip_c[2] - 0.0005)) / 0.0011) ** 2) * (np.abs(x) < 0.024) * front
    base = mix(base, rgb(70, 40, 40), 0.6 * mline)
    for sg in (1, -1):
        base = mix(base, rgb(96, 60, 56), 0.4 * ell(P, lip_c + np.array([0.024 * sg, 0.008, -0.001]), (0.004, 0.01, 0.004)))
    # chapped, sun-cracked lips: fine vertical cracks
    crack = np.clip(np.sin(x * 2 * np.pi / 0.0022 + 3 * np.sin(z * 900)) - 0.7, 0, 1)
    base = mix(base, rgb(110, 60, 58), 0.3 * crack * np.maximum(upper, lower))
    # scars: pale, slightly pink raised tissue with a darker rim; the brow scar is wider and older
    # under the jaw line and below the cheekbones the face falls into shadow: gaunt, half-starved
    jawl = smooth(L["chin"][2] + 0.005, L["chin"][2] - 0.012, z) * smooth(L["head_y"] + 0.02, L["head_y"] - 0.04, y)
    base = mix(base, rgb(120, 80, 70), 0.2 * jawl)
    for key, w0, core in (("scar_brow", 0.0014, rgb(206, 170, 158)), ("scar_lip", 0.001, rgb(200, 156, 146))):
        d = poly_xz(P, M[key])
        w = w0 * (0.65 + 0.45 * (0.5 + 0.5 * np.sin(z * 520 + 1.3 * np.sin(z * 1300))))
        rim = np.exp(-(d / (w * 2.2)) ** 2)
        mid = np.exp(-(d / w) ** 2)
        mask = front if key == "scar_brow" else np.maximum(front, ell(P, lip_c, (0.03, 0.03, 0.03)))
        base = mix(base, rgb(150, 92, 86), 0.2 * rim * mask)
        base = mix(base, core, 0.38 * mid * mask)  # softer: at full strength it read as a white streak
    # a few moles and sun spots (fixed, so the face is always the same face)
    for mx, mzz, r, a in ((0.034, nz - 0.006, 0.0016, 0.7), (-0.03, ez + 0.032, 0.0012, 0.55),
                          (0.012, mz - 0.03, 0.0011, 0.5), (-0.041, nz + 0.004, 0.0024, 0.25)):
        d = np.sqrt((x - mx) ** 2 + (z - mzz) ** 2)
        base = mix(base, rgb(92, 58, 46), a * np.clip(1.5 - d / r, 0, 1) * front)
    return base


def paint_skin(body, joint):
    """Hand-painted-style skin albedo: baked AO + masks around joints and face landmarks."""
    from PIL import Image, ImageFilter

    V = np.array([v.co for v in body.data.vertices])
    ao = _bake_self(body, "AO", "ao", samples=48)[..., 0]
    pm = bpy.data.materials.new("PosEmit")
    pm.use_nodes = True
    nt = pm.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(geo.outputs["Position"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], nt.nodes["Material Output"].inputs["Surface"])
    P = _bake_self(body, "EMIT", "pos", float_buf=True, emit_mat=pm)
    covered = np.linalg.norm(P, axis=-1) > 1e-6
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    rgb = lambda *c: np.array(c, dtype=np.float32) / 255.0  # noqa: E731

    def mix(base, col, amt):
        a = amt[..., None]
        return base * (1 - a) + col * a

    L = face_landmarks(V, joint)
    # weathered, sun-and-wind skin: warm mid tone, cooler in the hollows
    base = np.broadcast_to(rgb(186, 138, 112), P.shape).copy()
    flush = np.zeros_like(z)
    for s in "lr":
        for f in range(1, 6):
            for k in range(2, 5):
                flush = np.maximum(flush, 0.8 * ell(P, joint["joint-%s-finger-%d-%d" % (s, f, k)], (0.011,) * 3))
        flush = np.maximum(flush, ell(P, joint["joint-%s-knee" % s] + np.array([0, -0.05, 0]), (0.045, 0.03, 0.05)))
        flush = np.maximum(flush, 0.8 * ell(P, joint["joint-%s-elbow" % s] + np.array([0, 0.035, 0]), (0.03,) * 3))
        flush = np.maximum(flush, 0.6 * ell(P, joint["joint-%s-toe-1-2" % s], (0.03, 0.03, 0.02)))
        flush = np.maximum(flush, 0.55 * ell(P, L["cheek_" + s], (0.022, 0.02, 0.02)))
        flush = np.maximum(flush, 0.5 * ell(P, L["ear_" + s], (0.012, 0.025, 0.035)))
    flush = np.maximum(flush, 0.7 * ell(P, L["nose"], (0.013, 0.014, 0.013)))
    base = mix(base, rgb(194, 108, 96), 0.38 * flush)
    lips = ell(P, L["mouth"] + np.array([0, 0.004, 0]), (0.025, 0.012, 0.011), soft=0.4)
    base = mix(base, rgb(156, 86, 80), 0.7 * lips)
    # stubble on jaw, chin and upper lip
    hair = rgb(58, 48, 44)
    jaw = smooth(L["chin"][2] - 0.035, L["chin"][2] - 0.02, z) * (1 - smooth(L["mouth"][2] + 0.012,
                                                                             L["mouth"][2] + 0.03, z))
    jaw *= smooth(L["head_y"] + 0.01, L["head_y"] - 0.03, y) * (1 - lips) * (1 - ell(P, L["nose"], (0.02, 0.03, 0.02)))
    # no moustache: the upper lip stays clean (M, 20 Dec), shading fades out just above the mouth
    lip_top = (1 - smooth(0.04, 0.056, np.abs(x))) * smooth(joint["joint-jaw"][2] + 0.044, joint["joint-jaw"][2] + 0.05, z)
    jaw *= 1 - lip_top
    # clean-shaven castaway (M, 20 Dec): only a faint shadow of stubble, no beard shading
    base = mix(base, hair, (0.45 if BEARD else 0.12) * jaw)
    # beard shadow: the skin under the beard darkens up to the same rounded cheek line the beard cards
    # use (build_gear.castaway_hair), feathered over 1 cm, so the beard's outer edge blends into the skin
    mz = joint["joint-jaw"][2] + 0.048
    cheek = mz + 0.012 + 0.025 * np.clip((np.abs(x) - 0.03) / 0.04, 0, 1) ** 2
    under = (1 - smooth(cheek - 0.004, cheek + 0.008, z)) * smooth(L["chin"][2] - 0.07, L["chin"][2] - 0.04, z)
    under *= smooth(L["head_y"] + 0.03, L["head_y"] - 0.0, y) * (1 - lips) * (1 - lip_top)
    if BEARD:
        base = mix(base, hair, 0.5 * under)
    # cropped hair: hairline high at the brow, dropping behind the ears to the nape
    theta = np.abs(np.arctan2(x, -(y - L["head_y"])))  # 0 = front, pi = back
    brow_z = L["brow_l"][2]
    top, nape = brow_z + 0.04, L["mouth"][2] - 0.005
    line = top - (top - nape) * smooth(0.9, 2.9, theta) + 0.008 * np.exp(-((theta - 0.6) / 0.2) ** 2)  # temples
    scalp = smooth(line, line + 0.015, z) * (z > L["chin"][2])
    for s in "lr":
        scalp *= 1 - ell(P, L["ear_" + s] + np.array([0, 0, 0.01]), (0.03, 0.035, 0.045), soft=0.5)
    base = mix(base, hair, 0.75 * scalp)
    brows = np.zeros_like(z)
    for s in "lr":
        b, sg = L["brow_" + s], 1 if s == "l" else -1
        brows = np.maximum(brows, ell(P, b + np.array([-0.008 * sg, 0, -0.004]), (0.011, 0.02, 0.0035), soft=1.0))
        brows = np.maximum(brows, ell(P, b + np.array([0.01 * sg, 0.004, -0.006]), (0.012, 0.02, 0.003), soft=1.0))
    # a healed nick through the outer right brow (character, 21 Dec): the brow is broken there
    nick = ell(P, L["brow_r"] + np.array([-0.004, 0, 0.001]), (0.0011, 0.02, 0.011), soft=0.7)
    brows *= 1 - nick
    base = mix(base, rgb(52, 40, 36), 0.55 * brows)
    base = mix(base, rgb(196, 150, 140), 0.3 * nick)
    # lash line: a soft dark rim along the upper lid (lashes are too small to model at game scale)
    for s in "lr":
        e = joint["joint-%s-eye" % s]
        lid = ell(P, e + np.array([0, -0.011, 0.0045]), (0.0145, 0.006, 0.0026), soft=0.8)
        base = mix(base, rgb(36, 27, 25), 0.75 * lid)
        # eye set in the head (21 Dec): lid crease shadow, a soft lower lash line with a warm
        # waterline, and a faint shadow under the brow ridge
        crease = ell(P, e + np.array([0, -0.009, 0.0088]), (0.015, 0.007, 0.0017), soft=1.0)
        base = mix(base, rgb(120, 78, 68), 0.35 * crease)
        low = ell(P, e + np.array([0, -0.011, -0.0045]), (0.012, 0.006, 0.0014), soft=0.9)
        base = mix(base, rgb(110, 62, 58), 0.35 * low)
        brow_sh = ell(P, e + np.array([0, -0.008, 0.0125]), (0.018, 0.009, 0.0045), soft=1.0)
        base = mix(base, rgb(105, 72, 64), 0.16 * brow_sh)
    base = paint_face(base, P, L, joint, mix, rgb, scalp)
    # painterly mottling, then AO cavities pushed warm-red (soft cel shading keeps it readable)
    rng = np.random.default_rng(7)

    def field(cells, seed):
        r = np.random.default_rng(seed).normal(0, 1, (cells, cells)).astype(np.float32)
        return np.asarray(Image.fromarray(r).resize((TEX, TEX), Image.BICUBIC))

    noise = field(TEX // 8, 7)
    base *= (1 + 0.025 * noise)[..., None]
    # castaway weathering (M: realistic): wind- and sunburn on the face, neck and forearms, uneven
    # blotchy tone, freckling, grime ground into hands, feet and shins, dried salt in patches
    sun = smooth(L["chin"][2] - 0.07, L["chin"][2] - 0.01, z) * (1 - scalp)
    for s in "lr":
        el, wr = joint["joint-%s-elbow" % s], joint["joint-%s-hand" % s]
        d = np.linalg.norm(P - wr, axis=-1) / max(1e-3, np.linalg.norm(el - wr))
        sun = np.maximum(sun, 0.8 * (1 - smooth(0.7, 1.15, d)))
    blotch = np.clip(field(TEX // 48, 11) * 0.5 + 0.5, 0, 1)
    base = mix(base, rgb(168, 96, 74), 0.32 * sun * (0.6 + 0.4 * blotch))
    freck = np.clip(field(TEX // 3, 12) - 1.6, 0, 1)
    base = mix(base, rgb(132, 82, 62), 0.45 * freck * (0.3 + 0.7 * sun))
    base *= (1 + 0.035 * field(TEX // 2, 13))[..., None]  # fine skin grain
    grime = np.zeros_like(z)
    for s in "lr":
        grime = np.maximum(grime, ell(P, joint["joint-%s-hand" % s], (0.07, 0.07, 0.07), soft=0.8))
        for f in range(1, 6):
            grime = np.maximum(grime, ell(P, joint["joint-%s-finger-%d-3" % (s, f)], (0.03,) * 3))
        grime = np.maximum(grime, ell(P, joint["joint-%s-ankle" % s], (0.07, 0.09, 0.12), soft=0.7))
        grime = np.maximum(grime, 0.7 * ell(P, joint["joint-%s-knee" % s], (0.06, 0.06, 0.08)))
    dirt = np.clip(field(TEX // 24, 14) * 0.7 + 0.2, 0, 1)
    base = mix(base, rgb(74, 58, 44), 0.42 * grime * dirt)
    salt = np.clip(field(TEX // 20, 15) - 0.9, 0, 1) * np.clip(field(TEX // 2, 16) + 0.3, 0, 1)
    base = mix(base, rgb(196, 190, 178), 0.22 * salt * (1 - scalp))
    # painted form: convex surfaces (shins, knuckles, collarbones, cheekbones, muscle bellies) catch a
    # little light, concave ones (between muscles, under the pecs) go a touch darker and warmer
    cm = bpy.data.materials.new("Curv")
    cm.use_nodes = True
    ct = cm.node_tree
    for n in list(ct.nodes):
        if n.type != "OUTPUT_MATERIAL":
            ct.nodes.remove(n)
    g2 = ct.nodes.new("ShaderNodeNewGeometry")
    e2 = ct.nodes.new("ShaderNodeEmission")
    ct.links.new(g2.outputs["Pointiness"], e2.inputs["Color"])
    ct.links.new(e2.outputs["Emission"], ct.nodes["Material Output"].inputs["Surface"])
    pt = _bake_self(body, "EMIT", "curv", float_buf=True, emit_mat=cm)[..., 0]
    pt = np.where(covered, pt, 0.5).astype(np.float32)
    pt8 = Image.fromarray((np.clip(pt, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))
    pt = np.asarray(pt8).astype(np.float32) / 255
    form = np.clip((pt - 0.5) * 6.0, -1, 1)
    base *= (1 + 0.1 * form)[..., None]
    base = mix(base, rgb(150, 82, 70), 0.18 * np.clip(-form, 0, 1))
    ao8 = Image.fromarray((np.clip(ao, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))
    cav = (np.asarray(ao8).astype(np.float32) / 255) ** 1.3
    base = base * (0.5 + 0.5 * cav[..., None]) + rgb(90, 40, 35) * 0.12 * (1 - cav[..., None])
    base[~covered] = rgb(186, 138, 112)
    out = (np.clip(base, 0, 1) * 255).astype(np.uint8)[::-1]
    path = os.path.join(OUT, "base_body_albedo.png")
    Image.fromarray(out).save(path)
    img = bpy.data.images.load(path)
    img.name = "base_body_albedo"
    img.pack()
    print("LANDMARKS", {k: np.round(v, 3).tolist() for k, v in L.items()})
    nimg = skin_detail_normal(P, covered, L, joint, field)
    return img, nimg


def skin_detail_normal(P, covered, L, joint, field):
    """Tangent-space detail normal map for the skin: pores (denser and deeper on the nose and
    cheeks), fine cross-hatched skin grain, forehead and eye-corner lines, knuckle creases. Height
    is built in texture space and turned into normals by its UV gradient."""
    from PIL import Image

    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    rng = np.random.default_rng(31)
    h = np.zeros(P.shape[:2], np.float32)
    # pores: sparse small pits
    pores = np.clip(field(TEX // 2, 32) - 1.2, 0, 2) + 0.6 * np.clip(field(TEX // 1, 33) - 1.5, 0, 2)
    face = np.zeros_like(z)
    face = np.maximum(face, ell(P, L["nose"], (0.02, 0.03, 0.025)))
    for s in "lr":
        face = np.maximum(face, 0.8 * ell(P, L["cheek_" + s], (0.03, 0.03, 0.03)))
    front = smooth(L["head_y"] - 0.02, L["head_y"] - 0.06, y) * smooth(L["chin"][2] - 0.04, L["chin"][2] - 0.01, z)
    front *= z < L["brow_l"][2] + 0.065
    face = np.maximum(face, 0.6 * front)  # pores over the whole face: forehead, chin and upper lip too
    h -= pores * (0.35 + 0.65 * face)
    # extra dense fine pores on the face only (4K: each pore a couple of texels)
    h -= 0.3 * front * np.clip(field(TEX // 1, 37) - 1.2, 0, 2)
    # skin grain: two fine directional ridge sets crossing (the diamond pattern of real skin)
    u = np.arange(TEX)[None, :] * np.ones((TEX, 1))
    v = np.arange(TEX)[:, None] * np.ones((1, TEX))
    warp = field(TEX // 32, 34) * 6
    h += 0.04 * (np.sin((u + v + warp) * 0.9) + np.sin((u - v + warp) * 0.9)) * (0.5 + 0.5 * field(TEX // 64, 36))
    h += 0.12 * field(TEX // 4, 35)
    # expression lines: three across the forehead, crow's feet at the outer eye corners
    ez = L["eye_z"]
    fore = smooth(L["brow_l"][2] + 0.01, L["brow_l"][2] + 0.02, z) * (1 - smooth(L["brow_l"][2] + 0.05,
                                                                              L["brow_l"][2] + 0.06, z))
    fore *= (np.abs(x) < 0.05) * (y < L["head_y"] - 0.06)
    h -= 0.9 * fore * np.clip(np.sin((z - ez) * 2 * np.pi / 0.009) - 0.4, 0, 1)
    for s, sg in (("l", 1), ("r", -1)):
        e = np.asarray(joint["joint-%s-eye" % s])
        corner = ell(P, e + np.array([0.022 * sg, 0.004, 0.0]), (0.009, 0.012, 0.012), soft=0.8)
        ang = np.arctan2(z - e[2], (x - e[0]) * sg)
        h -= 0.8 * corner * np.clip(np.sin(ang * 14) - 0.3, 0, 1)
        for f in range(1, 6):  # knuckle creases
            for k in range(2, 4):
                kn = ell(P, joint["joint-%s-finger-%d-%d" % (s, f, k)], (0.01, 0.01, 0.01), soft=0.6)
                h -= 0.3 * kn * np.clip(np.sin(np.linalg.norm(P - joint["joint-%s-finger-%d-%d" % (s, f, k)],
                                                          axis=-1) * 2 * np.pi / 0.0025), 0, 1)
    # face creases and scars, from the same marks the albedo paints (paint_face)
    M = face_marks(L, joint)

    def crease(key, w, depth):  # depths tuned at 4K (a line spans twice the texels of 2K, so less slope)
        return 1.7 * depth * np.exp(-(poly_xz(P, M[key]) / w) ** 2) * front
    for s in "lr":
        h -= crease("naso_" + s, 0.0032, 3.0)
        h -= crease("trough_" + s, 0.0016, 1.2)
        h -= crease("mar_" + s, 0.002, 1.0)
        e = np.asarray(joint["joint-%s-eye" % s])  # fine lines under the lower lid
        lid = ell(P, e + np.array([0, -0.01, -0.012]), (0.014, 0.012, 0.006), soft=0.6) * front
        h -= 0.5 * lid * np.clip(np.sin((z - e[2]) * 2 * np.pi / 0.0026 + 2 * np.sin(x * 300)) - 0.5, 0, 1)
    h -= crease("frown_l", 0.0009, 1.0)
    h -= crease("frown_r", 0.0009, 1.0)
    # scars: a raised, shiny-smooth ridge (pores filled) with a sunken edge, and old stitch marks
    # across the brow scar
    for key, w0, hgt in (("scar_brow", 0.0014, 1.5), ("scar_lip", 0.001, 1.0)):
        d = poly_xz(P, M[key])
        w = w0 * (0.65 + 0.45 * (0.5 + 0.5 * np.sin(z * 520 + 1.3 * np.sin(z * 1300))))  # uneven healing
        ridge = np.exp(-(d / w) ** 2)
        edge = np.exp(-((d - 1.8 * w) / (0.7 * w)) ** 2)
        mask = np.maximum(front, ell(P, L["mouth"], (0.03, 0.03, 0.03)))
        h = h * (1 - 0.8 * ridge * mask) + (hgt * ridge - 0.8 * hgt * edge) * mask
    pts = M["scar_brow"]
    for a, b in zip(pts, pts[1:]):
        a, b = np.asarray(a), np.asarray(b)
        n_st = max(1, int(np.linalg.norm(b - a) / 0.006))
        dirv = (b - a) / max(1e-6, np.linalg.norm(b - a))
        perp = np.array([-dirv[1], dirv[0]])
        for k in range(n_st):
            c = a + (b - a) * (k + 0.5) / n_st
            h -= 0.3 * np.exp(-(seg_xz(P, c - perp * 0.002, c + perp * 0.002) / 0.0005) ** 2) * front
    # lips: fine vertical lip lines
    lips = ell(P, L["mouth"] + np.array([0, 0.003, 0]), (0.022, 0.012, 0.0105), soft=0.4)
    h -= 0.6 * lips * np.clip(np.sin(x * 2 * np.pi / 0.0018 + 2 * np.sin(z * 700)) - 0.2, 0, 1)
    h[~covered] = 0
    gy, gx = np.gradient(h)
    strength = 1.1
    n = np.dstack([-gx * strength, -gy * strength, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    out = ((n * 0.5 + 0.5) * 255).astype(np.uint8)[::-1]
    path = os.path.join(OUT, "base_body_normal.png")
    Image.fromarray(out).save(path)
    img = bpy.data.images.load(path)
    img.name = "base_body_normal"
    img.colorspace_settings.name = "Non-Color"
    img.pack()
    del rng
    return img


EYE_TILT = 0.2  # rad the iris pole points down (eye.gdshader's own iris tilt must then be 0)


def eye_texture():
    """Iris and pupil around the forward (+V) pole of the eye sphere (v3, 21 Dec: more detail).
    Pale storm-grey iris with radial fibres, crypts (dark pits), a few amber flecks and a thin warm
    collarette round the pupil, a dark limbal ring, a slightly warm sclera that greys and pinks
    toward the corners with fine branching veins. 2048x1024 so the iris has ~190 px of height."""
    from PIL import Image, ImageFilter

    h, w = 1024, 2048
    rng = np.random.default_rng(5)
    v = (np.arange(h)[::-1] / (h - 1))[:, None] * np.ones((1, w), dtype=np.float32)
    u = np.ones((h, 1), dtype=np.float32) * (np.arange(w, dtype=np.float32) / w)[None, :]
    d = 1 - v  # 0 at the front pole
    ang = u * 2 * np.pi
    sclera = np.array((0.75, 0.71, 0.67), dtype=np.float32)
    pink = np.array((0.74, 0.52, 0.5), dtype=np.float32)
    a = sclera + (pink - sclera) * np.clip((d[..., None] - 0.28) / 0.42, 0, 1)
    a *= (1 - 0.28 * np.clip((d - 0.17) / 0.28, 0, 1))[..., None]  # greys toward the lids and back
    for _ in range(26):  # branching veins creeping in from the back of the eye
        a0, wob, wd = rng.uniform(0, 2 * np.pi), rng.uniform(0.02, 0.08), rng.uniform(0.004, 0.011)
        reach = rng.uniform(0.2, 0.32)
        dd = np.abs(np.angle(np.exp(1j * (ang - a0 - wob * np.sin(d * rng.uniform(25, 60))))))
        vein = np.exp(-(dd / wd) ** 2) * np.clip((d - reach) / 0.25, 0, 1)
        a = a * (1 - 0.4 * vein[..., None]) + np.array((0.6, 0.2, 0.18)) * 0.4 * vein[..., None]
    r_iris, r_pupil = 0.17, 0.043
    t = np.clip(d / r_iris, 0, 1)  # 0 centre .. 1 iris edge
    fib = sum(np.sin(ang * k + rng.uniform(0, 6.3)) * rng.uniform(0.3, 1.0)
              for k in (29, 47, 71, 113, 173, 263, 389))
    streak = np.asarray(Image.fromarray(rng.normal(0, 1, (24, 1400)).astype(np.float32)).resize((w, h), Image.BICUBIC))
    fib = 0.5 + 0.07 * fib + 0.22 * streak + 0.06 * rng.normal(0, 1, (h, w))
    grey = np.array((0.46, 0.52, 0.56), dtype=np.float32)  # pale storm grey, a breath of blue
    iris = grey * (0.62 + 0.6 * np.clip(fib, 0, 1))[..., None]
    crypt = np.zeros((h, w), dtype=np.float32)  # dark pits in a ring between collarette and edge
    for _ in range(38):
        ca, ct = rng.uniform(0, 2 * np.pi), rng.uniform(0.45, 0.85)
        da = np.abs(np.angle(np.exp(1j * (ang - ca))))
        crypt = np.maximum(crypt, np.exp(-(da / rng.uniform(0.02, 0.05)) ** 2 - ((t - ct) / rng.uniform(0.03, 0.07)) ** 2))
    iris *= (1 - 0.45 * crypt)[..., None]
    fleck = np.zeros((h, w), dtype=np.float32)  # a few amber flecks
    for _ in range(9):
        ca, ct = rng.uniform(0, 2 * np.pi), rng.uniform(0.4, 0.75)
        da = np.abs(np.angle(np.exp(1j * (ang - ca))))
        fleck = np.maximum(fleck, np.exp(-(da / 0.035) ** 2 - ((t - ct) / 0.05) ** 2))
    iris = iris * (1 - 0.5 * fleck[..., None]) + np.array((0.55, 0.4, 0.2)) * 0.5 * fleck[..., None]
    warm = np.exp(-((t - 0.4) / 0.08) ** 2)[..., None]  # thin warm collarette round the pupil
    iris = iris * (1 - 0.45 * warm) + np.array((0.5, 0.4, 0.26)) * 0.45 * warm
    iris *= (1 - 0.35 * np.clip((0.38 - t) / 0.08, 0, 1))[..., None]  # darker pupillary zone
    iris *= (1 - 0.7 * np.clip((t - 0.84) / 0.16, 0, 1))[..., None]  # dark limbal ring
    m = np.clip((r_iris + 0.008 - d) / 0.016, 0, 1)[..., None]  # soft iris edge
    a = a * (1 - m) + iris * m
    p = np.clip((r_pupil + 0.005 - d) / 0.01, 0, 1)[..., None]
    a = a * (1 - p) + np.array((0.012, 0.012, 0.016)) * p
    # baked occlusion: the upper lid and the eye corners shade the ball (U = 0.75 points up on the
    # sphere, as measured for eye.gdshader), so the whites never glare and the eye sits in the socket
    hgt = -np.sin(np.pi * d) * np.sin(ang)  # +1 straight up from the iris centre
    side = np.abs(np.sin(np.pi * d) * np.cos(ang))
    occ = 1 - 0.3 * np.clip((hgt + 0.1) / 0.3, 0, 1) - 0.25 * np.clip((side - 0.22) / 0.3, 0, 1)
    a *= occ[..., None]
    img8 = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6))
    path = os.path.join(OUT, "eye_albedo.png")
    img8.save(path)
    img = bpy.data.images.load(path)
    img.name = "eye_albedo"
    img.pack()
    return img


# Stylised hero proportions (M chose this 2026-12-19 for the painted look): a larger head, big
# readable hands and sturdier feet, so the figure reads from the isometric camera like a painted
# adventure hero rather than a realistic body. Scales are blended in smoothly at the neck,
# wrists and ankles; the joint helpers move with the mesh, so the skeleton follows.
# realistic proportions again since 19 Dec evening (M: "authentic and realistic"); EMBER_STYLISE=1 = big head/hands/feet
STYLISE = os.environ.get("EMBER_STYLISE", "0") == "1"
HEAD_SCALE, HAND_SCALE, FOOT_SCALE = 1.22, 1.3, 1.15


def _blend_scale(B, pivot, w, k):
    B[:] = pivot + (B - pivot) * (1.0 + (k - 1.0) * w[:, None])


def stylise(B, joint):
    head = joint["joint-head"]
    w = smooth(head[2] - 0.05, head[2] + 0.025, B[:, 2])
    _blend_scale(B, head, w, HEAD_SCALE)
    for s, sign in (("l", 1.0), ("r", -1.0)):
        wrist, elbow = joint["joint-%s-hand" % s], joint["joint-%s-elbow" % s]
        d = (wrist - elbow) / np.linalg.norm(wrist - elbow)
        t = (B - wrist) @ d
        side = smooth(0.12, 0.2, B[:, 0] * sign)  # only this arm's side of the body
        near = smooth(0.26, 0.21, np.linalg.norm(B - wrist, axis=1))  # the hand, not the thigh beside it
        _blend_scale(B, wrist, smooth(-0.035, 0.015, t) * side * near, HAND_SCALE)
        ankle = joint["joint-%s-ankle" % s]
        floor = np.array([ankle[0], ankle[1], 0.0])
        wf = smooth(ankle[2] + 0.04, ankle[2] - 0.01, B[:, 2]) * smooth(0.0, 0.04, B[:, 0] * sign)
        _blend_scale(B, floor, wf, FOOT_SCALE)


def main():
    V, VT, F = read_obj(os.path.join(DATA, "3dobjs", "base.obj"))
    for name, w in TARGETS:
        apply_target(V, name, w)
    for name, w in FACE_TARGETS:
        apply_face_target(V, name, w)
    B = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1) * 0.1  # MakeHuman Y-up decimetres -> Blender Z-up metres
    body_f = [f for f in F if f[2] == "body"]
    used = sorted({i for f in body_f for i in f[0]})
    lo, hi = B[used, 2].min(), B[used, 2].max()
    B[:, 2] -= lo
    B *= HEIGHT / (hi - lo)
    cubes = {}
    for vi, _, g in F:
        if g and g.startswith("joint-"):
            cubes.setdefault(g, set()).update(vi)
    joint = {g: B[sorted(ix)].mean(0) for g, ix in cubes.items()}
    if STYLISE:
        stylise(B, joint)
        joint = {g: B[sorted(ix)].mean(0) for g, ix in cubes.items()}

    # ---- mesh (all verts so weight indices match; only body faces)
    me = bpy.data.meshes.new("Body")
    me.from_pydata(B.tolist(), [], [f[0] for f in body_f])
    uv = me.uv_layers.new(name="UVMap")
    k = 0
    for f in body_f:
        for t in f[1]:
            uv.data[k].uv = VT[t]
            k += 1
    body = bpy.data.objects.new("Body", me)
    bpy.context.scene.collection.objects.link(body)

    # ---- skeleton on the joint helpers
    rig = json.load(open(os.path.join(DATA, "rigs", "standard", "rig.game_engine.json")))
    arm_d = bpy.data.armatures.new("Skeleton")
    arm = bpy.data.objects.new("Skeleton", arm_d)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_d.edit_bones

    def where(spec):
        if spec["strategy"] == "CUBE":
            return joint[spec["cube_name"]]
        return B[spec["vertex_indices"]].mean(0)

    for mh, spec in rig.items():
        b = eb.new(NAMES[mh])
        b.head, b.tail = where(spec["head"]), where(spec["tail"])
        b.roll = spec.get("roll", 0.0)
    for mh, spec in rig.items():
        if spec.get("parent"):
            eb[NAMES[mh]].parent = eb[NAMES[spec["parent"]]]
            eb[NAMES[mh]].use_connect = spec.get("use_connect", False)
    # Root at the floor, Hips under it (as in v1)
    eb["Root"].head, eb["Root"].tail = (0, 0, 0), (0, 0, 0.2)
    jaw = eb.new("Jaw")
    jaw.head, jaw.tail = joint["joint-jaw"], joint["joint-mouth"]
    jaw.parent = eb["Head"]
    for s, S in (("l", "Left"), ("r", "Right")):
        e = eb.new(S + "Eye")
        c = joint["joint-%s-eye" % s]
        e.head, e.tail = c, c + np.array([0, -0.03, 0])
        e.parent = eb["Head"]
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in ("Root", "Jaw", "LeftEye", "RightEye"):
        arm_d.bones[n].use_deform = n == "Jaw"

    # ---- painted weights from MakeHuman, renamed
    W = json.load(open(os.path.join(DATA, "rigs", "standard", "weights.game_engine.json")))["weights"]
    for mh, pairs in W.items():
        if not pairs:
            continue
        g = body.vertex_groups.get(NAMES[mh]) or body.vertex_groups.new(name=NAMES[mh])
        for vi, w in pairs:
            g.add([int(vi)], float(w), "ADD")
    body.vertex_groups.new(name="Jaw")
    # drop the helper verts, keep body
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    if FACE_SUBDIV:
        face_subdivide(body, arm_d)
    bpy.context.view_layer.objects.active = body
    body.select_set(True)
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    for p in me.polygons:
        p.use_smooth = True
    am = body.modifiers.new("Skeleton", "ARMATURE")
    am.object = arm
    body.parent = arm

    # ---- eyes: spheres in the sockets, parented to the eye bones
    eyes = []
    for s, S in (("l", "Left"), ("r", "Right")):
        hv = sorted({i for f in F if f[2] == "helper-%s-eye" % s for i in f[0]})
        c, r = B[hv].mean(0), (B[hv].max(0) - B[hv].min(0)).max() / 2
        # 21 Dec: denser sphere, the iris pole turned 0.2 rad down so the iris sits in the lid
        # opening instead of under the upper lid (the sockets hold the spheres high), and a cornea
        # bulge over the iris so it catches a wet highlight
        bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=r * 0.98, location=c,
                                             rotation=(math.pi / 2 + EYE_TILT, 0, 0))
        e = bpy.context.object
        e.name = "Body_Eye" + S
        bpy.ops.object.transform_apply(rotation=True)
        from mathutils import Vector
        fwd = Vector((0, -math.cos(EYE_TILT), -math.sin(EYE_TILT)))
        for vv in e.data.vertices:  # local coordinates: the sphere's centre is the origin
            q = vv.co.copy()
            k = q.normalized().dot(fwd)
            if k > 0.86:  # within ~30 deg of the iris centre
                vv.co = q * (1 + 0.06 * ((k - 0.86) / 0.14) ** 1.5)
        e.data.shade_smooth()
        e.parent = arm
        e.parent_type = "BONE"
        e.parent_bone = S + "Eye"
        bb = arm_d.bones[S + "Eye"]
        from mathutils import Matrix
        e.matrix_parent_inverse = (arm.matrix_world @ bb.matrix_local
                                   @ Matrix.Translation((0, bb.length, 0))).inverted()
        eyes.append(e)

    # ---- materials: painted skin albedo and eyes
    albedo, detail = paint_skin(body, joint)
    me.materials.clear()
    m = bpy.data.materials.new("Skin")
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Roughness"].default_value = 0.55
    at = nt.nodes.new("ShaderNodeTexImage")
    at.image = albedo
    nt.links.new(at.outputs["Color"], p.inputs["Base Color"])
    nm_t = nt.nodes.new("ShaderNodeTexImage")
    nm_t.image = detail
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.0
    nt.links.new(nm_t.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
    me.materials.append(m)
    em = bpy.data.materials.new("Eye")
    em.use_nodes = True
    ep = em.node_tree.nodes["Principled BSDF"]
    ep.inputs["Roughness"].default_value = 0.04
    ep.inputs["Specular IOR Level"].default_value = 0.7
    et = em.node_tree.nodes.new("ShaderNodeTexImage")
    et.image = eye_texture()
    em.node_tree.links.new(et.outputs["Color"], ep.inputs["Base Color"])
    for e in eyes:
        e.data.materials.append(em)
    for im in list(bpy.data.images):
        if im.name not in ("base_body_albedo", "base_body_normal", "eye_albedo"):
            bpy.data.images.remove(im)

    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    print("BODY verts", len(me.vertices), "tris", tris, "bones", len(arm_d.bones),
          "deform groups", len(body.vertex_groups))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "base_body.blend"))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_base_body.glb"), export_format="GLB",
                              use_selection=False, export_skins=True, export_apply=False)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    main()
