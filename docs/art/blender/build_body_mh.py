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
# Grounded painted realism (21 Dec redo): a handsome-rugged man in his 30s with natural proportions.
# Only subtle shaping: a slightly firmer brow and cheekbone, a defined (not cleft) chin, a touch of
# squareness to the jaw and a faint bump on the nose bridge. No hollow cheeks, eye bags, laugh lines
# or down-turned mouth (they made the face read odd and old).
FACE_TARGETS = [
    ("eyebrows-trans-forward", 0.08),
    ("l-cheek-bones-incr", 0.18), ("r-cheek-bones-incr", 0.18),
    ("head-square", 0.1),
    ("chin-prominent-incr", 0.15), ("chin-width-incr", 0.12), ("chin-bones-incr", 0.15),
    ("nose-hump-incr", 0.12), ("nose-scale-vert-incr", -0.1),  # a little shorter nose
    ("mouth-angles-down", -0.2), ("mouth-cupidsbow-incr", 0.15),  # negative: corners level, relaxed
    ("neck-scale-horiz-incr", 0.1)]
FACE_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "mh_targets")

# Hero variants (M, 21 Dec: the player picks a male or female hero at the start). EMBER_HERO = a
# JSON file from heroes/ that swaps the macro targets, face shaping and skin/eye colours. There are TWO
# skeletons, one per sex (M chose a female skeleton, 26 Dec, PR 145): every hero's body is fitted onto the
# joints and rest pose of its sex's base (fit_to_base), so within a sex all gear fits, clips, reach and
# grips are the same; the build fails if a bone's rest differs from heroes/skeleton_rest.json (male) or
# heroes/skeleton_rest_female.json. The hero's "height" is not used: the male base stands 1.84 m, the
# female base 1.74 m. "skeleton": "male" | "female" overrides the hero's "sex". Without EMBER_HERO the
# build is the default male hero exactly as before (and writes OUT/skeleton_rest.json).
HERE = os.path.dirname(os.path.abspath(__file__))
SKELETONS = {
    "male": (list(TARGETS), list(FACE_TARGETS), HEIGHT, os.path.join(HERE, "heroes", "skeleton_rest.json")),
    # the female base: a lean, fit young woman (the shieldmaiden E2's build), no face shaping
    "female": ([("macrodetails/caucasian-female-young", 1.0),
                ("macrodetails/universal-female-young-averagemuscle-minweight", 0.5),
                ("macrodetails/universal-female-young-maxmuscle-minweight", 0.5)], [], 1.74,
               os.path.join(HERE, "heroes", "skeleton_rest_female.json")),
}
HERO = json.load(open(os.environ["EMBER_HERO"])) if os.environ.get("EMBER_HERO") else {}
SKEL = HERO.get("skeleton", HERO.get("sex", "male"))
BASE_TARGETS, BASE_FACE_TARGETS, BASE_HEIGHT, REST_REF = SKELETONS[SKEL]
if HERO:
    TARGETS = [tuple(t) for t in HERO["targets"]]
    HEIGHT = BASE_HEIGHT
    if not HERO.get("keep_face", False):
        FACE_TARGETS = []
HERO_FACE = [tuple(t) for t in HERO.get("face", [])]  # MakeHuman targets by category path, e.g. nose/nose-hump-incr
SKIN_MUL = np.array(HERO.get("skin_mul", (1.0, 1.0, 1.0)), dtype=np.float32)  # tint over the painted skin
STUBBLE = HERO.get("stubble", None)  # None = the default (0.12, or 0.45 with a beard)
HAIR_PAINT = HERO.get("hair_paint", (96, 70, 54))  # hairline paint, matches the hair colour
BROW_PAINT = HERO.get("brow_paint", (64, 45, 34))
LIP_TINT = HERO.get("lip_tint", 0.0)  # extra natural rose on the lips (0 = default)
FACE_MARKS = HERO.get("marks", True)  # the chin nick and cheek mole of the default hero
IRIS = HERO.get("iris", (0.46, 0.52, 0.56))  # pale storm grey by default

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


TEX = int(os.environ.get("EMBER_TEX", 4096))  # 4K hero skin (M, 20 Dec: 'a real good texture')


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
    detail normal so paint and relief line up. Original design: a man in his 30s, gently weathered,
    with a single small healed nick on the chin."""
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
    # one small healed nick on the left of the chin (the only scar; 21 Dec redo)
    M["scar_chin"] = [(0.013, cz + 0.006), (0.0105, cz - 0.0005), (0.008, cz - 0.007)]
    # glabella: two short vertical frown lines between the brows
    bz = (L["brow_l"][2] + L["brow_r"][2]) / 2
    M["frown_l"] = [(0.005, bz - 0.002), (0.0058, bz + 0.004), (0.0052, bz + 0.009)]
    M["frown_r"] = [(-0.005, bz - 0.002), (-0.0062, bz + 0.005), (-0.0058, bz + 0.008)]
    return M


def paint_face(base, P, L, joint, mix, rgb, scalp):
    """Face painting, grounded painted realism (21 Dec redo): broad, soft value structure that reads
    at game scale and close up without noise. Gently cooler sockets, a little light on the
    cheekbones, warm sun colour across nose and cheeks, soft folds, natural lips, one small chin scar.
    Everything is low-frequency: fine marks turned to grain in-engine."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    front = smooth(L["head_y"] - 0.02, L["head_y"] - 0.06, y) * smooth(L["chin"][2] - 0.04, L["chin"][2] - 0.01, z)
    front *= 1 - scalp
    M = face_marks(L, joint)
    # eye sockets: soft, slightly cool; a faint warm shadow under the eye (no bags or bruising)
    sock = np.zeros_like(z)
    under = np.zeros_like(z)
    for s, sg in (("l", 1), ("r", -1)):
        e = np.asarray(joint["joint-%s-eye" % s])
        sock = np.maximum(sock, ell(P, e + np.array([0.002 * sg, -0.006, 0.003]), (0.022, 0.02, 0.016), soft=1.0))
        under = np.maximum(under, ell(P, e + np.array([0.002 * sg, -0.01, -0.015]), (0.017, 0.014, 0.007), soft=1.0))
    base = mix(base, rgb(150, 108, 104), 0.14 * sock * front)
    base = mix(base, rgb(150, 104, 96), 0.07 * under * front)
    # cheekbone light (form, not hollows)
    for s, sg in (("l", 1), ("r", -1)):
        c = np.asarray(L["cheek_" + s])
        bone = ell(P, c + np.array([0.012 * sg, 0.002, 0.008]), (0.022, 0.02, 0.012), soft=1.0)
        base = mix(base, rgb(214, 164, 138), 0.12 * bone * front)
    # healthy sun warmth over nose, cheeks and ear rims (soft, broad)
    burn = 0.7 * ell(P, L["nose"], (0.012, 0.016, 0.014), soft=1.0)
    for s in "lr":
        burn = np.maximum(burn, 0.5 * ell(P, L["ear_" + s] + np.array([0, 0.004, 0.012]), (0.01, 0.02, 0.022), soft=1.0))
        burn = np.maximum(burn, 0.6 * ell(P, L["cheek_" + s] + np.array([0, 0, 0.004]), (0.024, 0.02, 0.016), soft=1.0))
    base = mix(base, rgb(184, 104, 88), 0.2 * burn)

    # nasolabial folds only, wide and faint (a man in his 30s, not deep lines)
    def line(key, w, amt, col):
        band = np.exp(-(poly_xz(P, M[key]) / w) ** 2) * front
        return mix(base, col, amt * band)
    for s in "lr":
        base = line("naso_" + s, 0.005, 0.16, rgb(140, 92, 80))
    # lips: one natural colour, the upper lip a touch deeper, soft lower-lip light, soft lip line
    lip_c = np.asarray(L["mouth"])
    upper = ell(P, lip_c + np.array([0, 0.003, 0.0035]), (0.021, 0.01, 0.0035), soft=0.8)
    lower = ell(P, lip_c + np.array([0, 0.002, -0.0055]), (0.02, 0.01, 0.005), soft=0.8)
    base = mix(base, rgb(160, 98, 90), 0.25 * upper)
    base = mix(base, rgb(176, 108, 98), 0.3 * lower)
    if LIP_TINT:
        base = mix(base, rgb(178, 92, 92), LIP_TINT * np.maximum(upper, lower))
    base = mix(base, rgb(206, 146, 134), 0.15 * ell(P, lip_c + np.array([0, -0.002, -0.006]), (0.01, 0.01, 0.002)))
    mline = np.exp(-((z - (lip_c[2] - 0.0005)) / 0.0011) ** 2) * (1 - smooth(0.018, 0.025, np.abs(x))) * front
    base = mix(base, rgb(100, 60, 56), 0.4 * mline)
    for sg in (1, -1):
        base = mix(base, rgb(120, 78, 70), 0.15 * ell(P, lip_c + np.array([0.024 * sg, 0.008, -0.001]), (0.004, 0.01, 0.004)))
    # gentle form shadow under the jaw
    jawl = smooth(L["chin"][2] + 0.005, L["chin"][2] - 0.012, z) * smooth(L["head_y"] + 0.02, L["head_y"] - 0.04, y)
    base = mix(base, rgb(140, 96, 82), 0.12 * jawl)
    if not FACE_MARKS:
        return base
    # one small healed nick on the chin: pale core, faint pink rim
    d = poly_xz(P, M["scar_chin"])
    base = mix(base, rgb(176, 120, 108), 0.1 * np.exp(-(d / 0.0016) ** 2) * front)
    base = mix(base, rgb(204, 162, 148), 0.16 * np.exp(-(d / 0.0007) ** 2) * front)
    # a single small mole on the left cheek (fixed, so the face is always the same face)
    d = np.sqrt((x - 0.036) ** 2 + (z - (L["nose"][2] - 0.008)) ** 2)
    base = mix(base, rgb(120, 78, 62), 0.45 * np.clip(1.5 - d / 0.0013, 0, 1) * front)
    return base


def brow_masks(P, L, joint):
    """Painted brows: (coverage 0..1, hair-stroke pattern 0..1) per texel. Strokes run up and out at
    the inner end, flatten along the body and turn slightly down at the tail; the edge is broken by
    the strokes so it is soft and hairy rather than a hard shape."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    front = smooth(L["head_y"] - 0.03, L["head_y"] - 0.06, y)
    cover = np.zeros_like(z)
    strokes = np.zeros_like(z)
    for s, sg in (("l", 1), ("r", -1)):
        e = np.asarray(joint["joint-%s-eye" % s])
        ex, ez = abs(e[0]), e[2]
        xi, xo = ex - 0.019, ex + 0.025
        u = x * sg
        t = (u - xi) / (xo - xi)
        tc = np.clip(t, 0, 1)
        zc = ez + 0.0125 + 0.0062 * np.sin(np.pi * 0.77 * tc) - 0.0035 * tc ** 3
        hw = 0.0056 * (1 - tc) + 0.0022 * tc
        ang = np.where(tc < 0.18, 1.25 - 3.5 * tc, 0.62 - 0.75 * tc)  # stroke angle from the x axis
        q = (u - xi) * np.sin(ang) - (z - zc) * np.cos(ang)
        jit = np.sin(u * 900 + (0.0 if s == "l" else 1.3)) * np.sin(z * 700 + u * 300)
        hair = 0.5 + 0.5 * np.sin(q * 2 * np.pi / 0.0021 + 2.0 * jit)
        d = np.abs(z - zc) / hw
        edge = d - 0.3 * (hair - 0.5)
        m = smooth(1.2, 0.5, edge) * smooth(-0.06, 0.06, t) * smooth(1.06, 0.92, t) * front
        sel = m > cover
        cover = np.where(sel, m, cover)
        strokes = np.where(sel, 0.68 + 0.32 * hair, strokes)
    return cover, strokes


def paint_skin(body, joint):
    """Hand-painted-style skin albedo: baked AO + masks around joints and face landmarks."""
    from PIL import Image, ImageFilter
    from scipy.ndimage import map_coordinates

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
    base = mix(base, rgb(160, 96, 88), 0.4 * lips)
    # stubble on jaw, chin and upper lip
    hair = rgb(58, 48, 44)
    jaw = smooth(L["chin"][2] - 0.035, L["chin"][2] - 0.02, z) * (1 - smooth(L["mouth"][2] + 0.012,
                                                                             L["mouth"][2] + 0.03, z))
    jaw *= smooth(L["head_y"] + 0.01, L["head_y"] - 0.03, y) * (1 - lips) * (1 - ell(P, L["nose"], (0.02, 0.03, 0.02)))
    # no moustache: the upper lip stays clean (M, 20 Dec), shading fades out just above the mouth
    lip_top = (1 - smooth(0.04, 0.056, np.abs(x))) * smooth(joint["joint-jaw"][2] + 0.044, joint["joint-jaw"][2] + 0.05, z)
    jaw *= 1 - lip_top
    # clean-shaven castaway (M, 20 Dec): only a faint shadow of stubble, no beard shading
    if STUBBLE is None:  # a hero's own stubble is painted hair by hair, further down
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
    # 21 Dec redo: the painted hairline sits just under the hair shell's edge (build_gear HAIRLINE =
    # 0.052 above the brows) and fades in from about 1 cm below it, so the hair grows out of the skin softly
    top, nape = brow_z + 0.04 + (HERO.get("hairline", 0.026) - 0.026), L["mouth"][2] - 0.005  # follows the cards
    line = top - (top - nape) * smooth(0.9, 2.9, theta) + 0.006 * np.exp(-((theta - 0.6) / 0.2) ** 2)  # temples
    line -= 0.035 * np.exp(-((theta - 1.3) / 0.16) ** 2)  # short sideburns in front of the ears
    if HERO.get("hair") == "crop":  # shows between the thinning short hairs, so it reaches past them
        line += 0.002 - 0.016 * (1 - smooth(1.3, 2.2, theta))
    elif HERO:  # combed-back hair: only a little of it shows, at the front between the first fine strands
        line -= 0.01 * (1 - smooth(1.0, 1.6, theta))
    scalp = smooth(line - 0.006, line + 0.016, z) * (z > L["chin"][2])
    for s in "lr":
        scalp *= 1 - ell(P, L["ear_" + s] + np.array([0, 0, 0.01]), (0.03, 0.035, 0.045), soft=0.5)
    base = mix(base, rgb(*HAIR_PAINT), 0.7 * scalp)
    # brows (21 Dec redo): painted as soft hair strokes rather than cards, so they never read as
    # black blocks. Natural shape: fuller at the inner end, a gentle arch two thirds out, tapering tail.
    brows, bstroke = brow_masks(P, L, joint)
    base = mix(base, rgb(150, 104, 86), 0.25 * np.clip(brows * 1.6, 0, 1))  # skin under the hairs
    base = mix(base, rgb(*BROW_PAINT), 0.82 * brows * bstroke)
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

    def patches(size, seed):
        """Like field, but in the room instead of on the UV sheet (SIZE = metres across a patch), so what it
        paints runs on over a seam. Dirt laid out in UV stopped dead at the wrist, like the cuff of a glove."""
        low = P[covered].min(axis=0) - 2 * size
        cells = np.ceil((P[covered].max(axis=0) + 2 * size - low) / size).astype(int) + 1
        grid = np.random.default_rng(seed).normal(0, 1, cells).astype(np.float32)
        out = np.zeros(P.shape[:2], np.float32)
        out[covered] = map_coordinates(grid, ((P[covered] - low) / size).T, order=3, mode="nearest")
        return out

    if STUBBLE:  # a few days' growth: thick on the chin and jaw, thinning up the cheeks and over the lip,
        # none below the jaw's turn into the neck; broken into single hairs so it never reads as a painted block
        grow = (1 - smooth(cheek - 0.012, cheek + 0.022, z)) * smooth(L["chin"][2] - 0.045, L["chin"][2] - 0.005, z)
        grow *= smooth(L["head_y"] + 0.015, L["head_y"] - 0.03, y)
        lip = (1 - smooth(0.022, 0.034, np.abs(x))) * smooth(mz - 0.002, mz + 0.006, z)  # over the mouth
        grow = np.maximum(grow * (1 - lip), 0.6 * lip * (1 - smooth(mz + 0.012, mz + 0.02, z)))
        grow *= (1 - lips) * (1 - ell(P, L["nose"], (0.02, 0.03, 0.02)))
        hairs = np.clip(field(TEX // 2, 41) * 0.55 + 0.55, 0, 1)
        patch = np.clip(field(TEX // 40, 42) * 0.18 + 0.85, 0.5, 1)
        base = mix(base, rgb(*HERO.get("stubble_paint", (88, 72, 64))), STUBBLE * grow * patch * (0.45 + 0.75 * hairs))
    noise = field(TEX // 8, 7)
    headm = smooth(L["chin"][2] - 0.06, L["chin"][2] - 0.02, z)  # the head keeps clean skin (see below)
    base *= (1 + 0.025 * (1 - 0.9 * headm) * noise)[..., None]
    # castaway weathering (M: realistic): wind- and sunburn on the face, neck and forearms, uneven
    # blotchy tone, freckling, grime ground into hands, feet and shins, dried salt in patches
    sun = smooth(L["chin"][2] - 0.07, L["chin"][2] - 0.01, z) * (1 - scalp)
    # the head keeps clean, readable skin (21 Dec redo): the face covers only ~400 texels of the 4K
    # map and fills the screen in a portrait, so freckles, grain and mesh-curvature speckle turn to
    # coarse noise in-engine; on the head they are dropped or kept very faint
    for s in "lr":
        el, wr = joint["joint-%s-elbow" % s], joint["joint-%s-hand" % s]
        d = np.linalg.norm(P - wr, axis=-1) / max(1e-3, np.linalg.norm(el - wr))
        sun = np.maximum(sun, 0.8 * (1 - smooth(0.7, 1.15, d)))
    blotch = np.clip((field(TEX // 48, 11) * headm + patches(0.016, 11) * (1 - headm)) * 0.5 + 0.5, 0, 1)
    base = mix(base, rgb(168, 96, 74), (0.32 - 0.14 * headm) * sun * (0.6 + 0.4 * blotch))
    freck = np.clip(field(TEX // 3, 12) - 1.6, 0, 1)
    base = mix(base, rgb(132, 82, 62), 0.45 * freck * (0.3 + 0.7 * sun) * (1 - headm))
    base *= (1 + 0.035 * (1 - headm) * field(TEX // 2, 13))[..., None]  # fine skin grain
    grime = np.zeros_like(z)
    for s in "lr":
        grime = np.maximum(grime, ell(P, joint["joint-%s-hand" % s], (0.07, 0.07, 0.07), soft=0.8))
        for f in range(1, 6):
            grime = np.maximum(grime, ell(P, joint["joint-%s-finger-%d-3" % (s, f)], (0.03,) * 3))
        grime = np.maximum(grime, ell(P, joint["joint-%s-ankle" % s], (0.07, 0.09, 0.12), soft=0.7))
        grime = np.maximum(grime, 0.7 * ell(P, joint["joint-%s-knee" % s], (0.06, 0.06, 0.08)))
    dirt = np.clip(patches(0.022, 14) * 0.45 + patches(0.008, 17) * 0.2 + 0.4, 0, 1)
    base = mix(base, rgb(74, 58, 44), 0.42 * grime * dirt)
    salt = np.clip(patches(0.008, 15) - 0.9, 0, 1) * np.clip(field(TEX // 2, 16) + 0.3, 0, 1)
    base = mix(base, rgb(196, 190, 178), 0.22 * salt * (1 - scalp) * (1 - headm))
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
    base *= (1 + 0.1 * (1 - 0.7 * headm) * form)[..., None]
    base = mix(base, rgb(150, 82, 70), 0.18 * (1 - 0.7 * headm) * np.clip(-form, 0, 1))
    ao8 = Image.fromarray((np.clip(ao, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))
    cav = (np.asarray(ao8).astype(np.float32) / 255) ** 1.3
    base = base * (0.5 + 0.5 * cav[..., None]) + rgb(90, 40, 35) * 0.12 * (1 - cav[..., None])
    base[~covered] = rgb(186, 138, 112)
    if HERO:  # hero variant skin tone, kept off the painted hair (hairline, brows)
        keep = np.clip(0.7 * scalp + 0.8 * brows, 0, 1)[..., None]
        base = base * keep + base * SKIN_MUL * (1 - keep)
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
    # 21 Dec redo: the face keeps only faint pores (deep ones read as grain in-engine)
    headm = smooth(L["chin"][2] - 0.06, L["chin"][2] - 0.02, z)
    h -= pores * (0.35 * (1 - headm) + 0.05 * headm + 0.04 * face)
    # skin grain: two fine directional ridge sets crossing (the diamond pattern of real skin)
    u = np.arange(TEX)[None, :] * np.ones((TEX, 1))
    v = np.arange(TEX)[:, None] * np.ones((1, TEX))
    warp = field(TEX // 32, 34) * 6
    grain = 1 - 0.9 * headm
    h += 0.04 * grain * (np.sin((u + v + warp) * 0.9) + np.sin((u - v + warp) * 0.9)) * (0.5 + 0.5 * field(TEX // 64, 36))
    h += 0.12 * grain * field(TEX // 4, 35)
    # expression lines: three across the forehead, crow's feet at the outer eye corners
    ez = L["eye_z"]
    fore = smooth(L["brow_l"][2] + 0.01, L["brow_l"][2] + 0.02, z) * (1 - smooth(L["brow_l"][2] + 0.05,
                                                                              L["brow_l"][2] + 0.06, z))
    fore *= (np.abs(x) < 0.05) * (y < L["head_y"] - 0.06)
    h -= 0.18 * fore * np.clip(np.sin((z - ez) * 2 * np.pi / 0.009) - 0.4, 0, 1)
    for s, sg in (("l", 1), ("r", -1)):
        e = np.asarray(joint["joint-%s-eye" % s])
        corner = ell(P, e + np.array([0.022 * sg, 0.004, 0.0]), (0.009, 0.012, 0.012), soft=0.8)
        ang = np.arctan2(z - e[2], (x - e[0]) * sg)
        h -= 0.2 * corner * np.clip(np.sin(ang * 14) - 0.3, 0, 1)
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
        h -= crease("naso_" + s, 0.0045, 0.7)
    # the one small chin scar: smooth skin along it (pores filled), no raised ridge (it caught the
    # light as a white streak in-engine)
    d = poly_xz(P, M["scar_chin"])
    h = h * (1 - 0.8 * np.exp(-(d / 0.0008) ** 2) * front)
    # brows: the painted hair strokes get a little relief so they catch light like hair
    bc, bs = brow_masks(P, L, joint)
    h += 0.5 * bc * (bs - 0.68)
    # lips: faint vertical lip lines
    lips = ell(P, L["mouth"] + np.array([0, 0.003, 0]), (0.022, 0.012, 0.0105), soft=0.4)
    h -= 0.2 * lips * np.clip(np.sin(x * 2 * np.pi / 0.0018 + 2 * np.sin(z * 700)) - 0.2, 0, 1)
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
    grey = np.array(IRIS, dtype=np.float32)  # default pale storm grey, a breath of blue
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


def morph(V0, F, targets, face_targets, hero_face, height, cubes):
    """The MakeHuman base mesh with targets applied, in Blender metres, feet on the floor, scaled to
    height; returns (vertices, joint helper centres)."""
    V = V0.copy()
    for name, w in targets:
        apply_target(V, name, w)
    for name, w in face_targets:
        apply_face_target(V, name, w)
    for name, w in hero_face:
        apply_target(V, name, w)
    B = np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1) * 0.1  # MakeHuman Y-up decimetres -> Blender Z-up metres
    used = sorted({i for f in F if f[2] == "body" for i in f[0]})
    lo, hi = B[used, 2].min(), B[used, 2].max()
    B[:, 2] -= lo
    B *= height / (hi - lo)
    joint = {g: B[sorted(ix)].mean(0) for g, ix in cubes.items()}
    if STYLISE:
        stylise(B, joint)
        joint = {g: B[sorted(ix)].mean(0) for g, ix in cubes.items()}
    return B, joint


def bone_ends(B, joint, rig):
    def where(spec):
        if spec["strategy"] == "CUBE":
            return joint[spec["cube_name"]]
        return B[spec["vertex_indices"]].mean(0)
    return {mh: (where(spec["head"]), where(spec["tail"])) for mh, spec in rig.items()}


def fit_to_base(B, ends, base_ends, W):
    """Move the hero's body onto its sex's base skeleton (Technical Director, PR 145): each bone
    carries its skin from the hero's own bone onto the base's (turned to the base's direction
    and stretched along the bone to its length; never widened), blended by the MakeHuman weights. So
    the hero keeps their own face, build and surface shape, while every joint, bone length and the
    rest pose are the base's, and all clips, gear fits and reaches stay valid within a sex."""
    n = len(B)
    acc = np.zeros((n, 3))
    tot = np.zeros(n)
    for mh, pairs in W.items():
        if not pairs or mh not in ends:
            continue
        (h, t), (h2, t2) = ends[mh], base_ends[mh]
        u, u2 = t - h, t2 - h2
        L, L2 = np.linalg.norm(u), np.linalg.norm(u2)
        u, u2 = u / L, u2 / L2
        S = np.eye(3) + (L2 / L - 1.0) * np.outer(u, u)
        c, ax = float(u @ u2), np.cross(u, u2)
        sn = np.linalg.norm(ax)
        if sn < 1e-9:
            R = np.eye(3)
        else:
            k = ax / sn
            K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
            R = np.eye(3) + sn * K + (1 - c) * K @ K
        A = R @ S
        idx = np.array([int(i) for i, _ in pairs])
        w = np.array([float(x) for _, x in pairs])
        acc[idx] += w[:, None] * (h2 + (B[idx] - h) @ A.T)
        tot[idx] += w
    out = B.copy()
    has = tot > 1e-6
    out[has] = acc[has] / tot[has, None]
    # verts no weight reaches (MakeHuman helpers) move with the nearest weighted vertex
    hv, wv = np.nonzero(~has)[0], np.nonzero(has)[0]
    for i0 in range(0, len(hv), 512):
        blk = hv[i0:i0 + 512]
        d = ((B[blk, None, :] - B[None, wv, :]) ** 2).sum(2)
        near = wv[d.argmin(1)]
        out[blk] = B[blk] + (out[near] - B[near])
    return out


def check_rest(arm_d):
    """Every hero's skeleton must match its sex's base exactly: fail the build otherwise."""
    rest = {b.name: [list(b.head_local), list(b.tail_local), list(b.z_axis)] for b in arm_d.bones}
    if not HERO:
        json.dump(rest, open(os.path.join(OUT, "skeleton_rest.json"), "w"), indent=0)
        return
    if os.environ.get("EMBER_WRITE_REST") == "1":  # only on purpose, when a base itself changes (commit it)
        json.dump(rest, open(REST_REF, "w"), indent=0)
        print("SKELETON CHECK: wrote the new reference %s" % REST_REF)
        return
    if not os.path.exists(REST_REF):
        raise SystemExit("SKELETON CHECK FAILED: no reference %s. If this is a new base on purpose, build once with "
                         "EMBER_WRITE_REST=1 and commit the file." % REST_REF)
    ref = json.load(open(REST_REF))
    bad = []
    for name in sorted(set(ref) | set(rest)):
        if name not in ref or name not in rest:
            bad.append((name, "missing"))
            continue
        d = max(np.abs(np.array(ref[name]) - np.array(rest[name])).max(1))
        if d > 1e-4:
            bad.append((name, "%.5f" % d))
    if bad:
        raise SystemExit("SKELETON CHECK FAILED: hero rest pose differs from %s: %s"
                         % (os.path.basename(REST_REF), bad))
    print("SKELETON CHECK ok: %d bones match the %s rest pose" % (len(rest), SKEL))


def main():
    V0, VT, F = read_obj(os.path.join(DATA, "3dobjs", "base.obj"))
    body_f = [f for f in F if f[2] == "body"]
    cubes = {}
    for vi, _, g in F:
        if g and g.startswith("joint-"):
            cubes.setdefault(g, set()).update(vi)
    rig = json.load(open(os.path.join(DATA, "rigs", "standard", "rig.game_engine.json")))
    B, joint = morph(V0, F, TARGETS, FACE_TARGETS, HERO_FACE, HEIGHT, cubes)
    if HERO:  # one skeleton per sex: the body is fitted onto its base's joints
        W0 = json.load(open(os.path.join(DATA, "rigs", "standard", "weights.game_engine.json")))["weights"]
        Bb, jb = morph(V0, F, BASE_TARGETS, BASE_FACE_TARGETS, [], BASE_HEIGHT, cubes)
        base_ends = bone_ends(Bb, jb, rig)
        for _ in range(3):  # vertex-defined bone ends move with the fit: repeat until they settle
            B = fit_to_base(B, bone_ends(B, joint, rig), base_ends, W0)
            joint = {g: B[sorted(ix)].mean(0) for g, ix in cubes.items()}
        BJ, joint_sk = Bb, jb  # the skeleton is built from the base
    else:
        BJ, joint_sk = B, joint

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
    arm_d = bpy.data.armatures.new("Skeleton")
    arm = bpy.data.objects.new("Skeleton", arm_d)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_d.edit_bones

    ends = bone_ends(BJ, joint_sk, rig)
    for mh, spec in rig.items():
        b = eb.new(NAMES[mh])
        b.head, b.tail = ends[mh]
        b.roll = spec.get("roll", 0.0)
    for mh, spec in rig.items():
        if spec.get("parent"):
            eb[NAMES[mh]].parent = eb[NAMES[spec["parent"]]]
            eb[NAMES[mh]].use_connect = spec.get("use_connect", False)
    # Root at the floor, Hips under it (as in v1)
    eb["Root"].head, eb["Root"].tail = (0, 0, 0), (0, 0, 0.2)
    jaw = eb.new("Jaw")
    jaw.head, jaw.tail = joint_sk["joint-jaw"], joint_sk["joint-mouth"]
    jaw.parent = eb["Head"]
    for s, S in (("l", "Left"), ("r", "Right")):
        e = eb.new(S + "Eye")
        c = joint_sk["joint-%s-eye" % s]
        e.head, e.tail = c, c + np.array([0, -0.03, 0])
        e.parent = eb["Head"]
    bpy.ops.object.mode_set(mode="OBJECT")
    for n in ("Root", "Jaw", "LeftEye", "RightEye"):
        arm_d.bones[n].use_deform = n == "Jaw"
    check_rest(arm_d)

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
