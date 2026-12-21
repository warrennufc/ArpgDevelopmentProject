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
    base = mix(base, rgb(52, 40, 36), 0.55 * brows)
    # lash line: a soft dark rim along the upper lid (lashes are too small to model at game scale)
    for s in "lr":
        e = joint["joint-%s-eye" % s]
        lid = ell(P, e + np.array([0, -0.011, 0.0045]), (0.014, 0.006, 0.0022), soft=0.8)
        base = mix(base, rgb(40, 30, 28), 0.6 * lid)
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
    h -= pores * (0.35 + 0.65 * face)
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


def eye_texture():
    """Iris and pupil around the forward (+V) pole of the eye sphere: grey-blue iris with radial
    fibres and a warm ring round the pupil, a soft dark limbal ring, a slightly warm sclera that
    turns pink toward the corners, with a few faint veins."""
    from PIL import Image

    h, w = 512, 1024
    rng = np.random.default_rng(5)
    v = (np.arange(h)[::-1] / (h - 1))[:, None] * np.ones((1, w))
    u = np.ones((h, 1)) * (np.arange(w) / w)[None, :]
    d = 1 - v  # 0 at the front pole
    ang = u * 2 * np.pi
    a = np.zeros((h, w, 3), dtype=np.float32)
    sclera = np.array((0.84, 0.8, 0.76))
    pink = np.array((0.78, 0.58, 0.55))
    a[:] = sclera + (pink - sclera) * np.clip((d[..., None] - 0.32) / 0.4, 0, 1)
    for _ in range(14):  # faint veins creeping in from the back of the eye
        a0, wob = rng.uniform(0, 2 * np.pi), rng.uniform(0.02, 0.06)
        dd = np.abs(np.angle(np.exp(1j * (ang - a0 - wob * np.sin(d * 40)))))
        vein = np.exp(-(dd / 0.012) ** 2) * np.clip((d - 0.26) / 0.3, 0, 1)
        a = a * (1 - 0.35 * vein[..., None]) + np.array((0.62, 0.22, 0.2)) * 0.35 * vein[..., None]
    r_iris, r_pupil = 0.17, 0.052
    t = np.clip(d / r_iris, 0, 1)
    fib = sum(np.sin(ang * k + rng.uniform(0, 6.3)) * rng.uniform(0.3, 1.0) for k in (37, 61, 97, 151, 233))
    fib = 0.5 + 0.1 * fib + 0.15 * rng.normal(0, 1, (h, w))
    iris = np.array((0.3, 0.4, 0.46)) * (0.75 + 0.5 * np.clip(fib, 0, 1))[..., None]
    warm = np.exp(-((t - 0.42) / 0.12) ** 2)[..., None]  # amber collarette round the pupil
    iris = iris * (1 - 0.55 * warm) + np.array((0.45, 0.36, 0.22)) * 0.55 * warm
    iris *= (1 - 0.45 * np.clip((t - 0.78) / 0.22, 0, 1))[..., None]  # darkens to the limbal ring
    m = np.clip((r_iris + 0.012 - d) / 0.024, 0, 1)[..., None]  # soft iris edge
    a = a * (1 - m) + iris * m
    p = np.clip((r_pupil + 0.006 - d) / 0.012, 0, 1)[..., None]
    a = a * (1 - p) + np.array((0.015, 0.015, 0.02)) * p
    path = os.path.join(OUT, "eye_albedo.png")
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(path)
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
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=r * 0.98, location=c,
                                             rotation=(math.pi / 2, 0, 0))
        e = bpy.context.object
        e.name = "Body_Eye" + S
        bpy.ops.object.transform_apply(rotation=True)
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
    ep.inputs["Roughness"].default_value = 0.08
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
