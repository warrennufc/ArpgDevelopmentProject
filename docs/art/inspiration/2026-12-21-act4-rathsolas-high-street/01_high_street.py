"""Rathsolas, the Act 4 ruined capital: the High Street climbing to the market square, the market cross,
the tholsel and a merchant's tower house, with the star-glass rising behind. Standalone concept art,
photoreal Blender/Cycles. Not a game view.

Run (Blender as a Python module, `pip install bpy`):
  python 01_high_street.py -- out.png 48
  python ash_post.py out.png 01_the_high_street.jpg
Env: CAM=street|cross, PCT=50 for half-size tests, NORENDER=1 to build only,
     RAYPICK=x,y (pixel at 1600x900) prints the object a camera ray hits there.
Self-contained: no exec, no pickle, no cache files.
"""
import math
import os
import random
import sys

import bpy  # noqa: I001  (bpy must load before bmesh)
import bmesh
from mathutils import Matrix, Vector, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/hs/hs.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "street")
random.seed(1622)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

SLOPE = 0.05  # the street climbs 5% to the north (+y)
SQ_Y0, SQ_Y1, SQ_X = 34.0, 62.0, 13.0  # market square
STREET_X = 4.6  # house fronts on the street
CROSS = Vector((1.6, 47.0, 0))
STAR = Vector((10.0, 118.0, 0))
CATH = Vector((-30.0, 96.0, 0))


# ================================================================ helpers
def nz(x, y, s, o=0.0):
    return noise.noise(Vector((x * s + o, y * s - o * 0.7, o * 0.3)))


def fbm(x, y, s, o=0.0, octaves=4):
    t, a, f = 0.0, 1.0, 1.0
    for _ in range(octaves):
        t += a * nz(x * f, y * f, s, o + f * 3.1)
        a *= 0.5
        f *= 2.03
    return t


def sm(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


def G(x, y):
    """Ground height: a steady climb north, a slight camber to the kennel down the middle of the street."""
    camber = 0.0
    if y < SQ_Y0:
        camber = -0.06 * max(0.0, 1 - abs(x) / 0.5) + 0.012 * min(abs(x), STREET_X)
    return SLOPE * y + camber + 0.03 * fbm(x, y, 0.3, 4.0)


def mat(name):
    m = bpy.data.materials.new(name)
    return m, m.node_tree.nodes, m.node_tree.links


def node(n, kind, **inputs):
    x = n.new(kind)
    for k, v in inputs.items():
        x.inputs[k].default_value = v
    return x


def sock(nd, name, out=False):
    """The enabled socket called name (Mix nodes have hidden float/vector twins with the same name)."""
    for s in (nd.outputs if out else nd.inputs):
        if s.name == name and s.enabled:
            return s
    raise KeyError(name)


def mixc(n, l, fac, a, b, blend="MIX"):
    m = n.new("ShaderNodeMix")
    m.data_type = "RGBA"
    m.blend_type = blend
    if isinstance(fac, (int, float)):
        m.inputs["Factor"].default_value = fac
    else:
        l.new(fac, m.inputs["Factor"])
    for nm, v in (("A", a), ("B", b)):
        if isinstance(v, tuple):
            sock(m, nm).default_value = v
        else:
            l.new(v, sock(m, nm))
    return sock(m, "Result", True)


def mrange(n, l, src, f0, f1, t0=0.0, t1=1.0, clamp=True):
    r = node(n, "ShaderNodeMapRange", **{"From Min": f0, "From Max": f1, "To Min": t0, "To Max": t1})
    r.clamp = clamp
    l.new(src, r.inputs[0])
    return r.outputs[0]


def math_(n, l, op, a, b=None, c=None):
    m = n.new("ShaderNodeMath")
    m.operation = op
    for k, v in enumerate((a, b, c)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            m.inputs[k].default_value = v
        else:
            l.new(v, m.inputs[k])
    return m.outputs[0]


def obj(name, data, material=None):
    o = bpy.data.objects.new(name, data)
    COL.objects.link(o)
    if material is not None and hasattr(data, "materials") and len(data.materials) == 0:
        data.materials.append(material)
    return o


def from_bm(name, bm, material=None, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    if material is not None:
        me.materials.append(material)
    return obj(name, me)


def inst(name, data, loc, rot=(0, 0, 0), scale=1.0):
    o = obj(name, data)
    o.location = loc
    o.rotation_euler = rot
    o.scale = (scale, scale, scale) if isinstance(scale, (int, float)) else scale
    return o


def add_box(bm, c, s, M=None, bevel=0.0):
    """Box centred at c with full size s, optionally transformed by matrix M (applied after)."""
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=Vector(s), verts=vs)
    bmesh.ops.translate(bm, vec=Vector(c), verts=vs)
    if M is not None:
        bmesh.ops.transform(bm, matrix=M, verts=vs)
    if bevel > 0:
        es = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, affect="EDGES", profile=0.5)
    return vs


def jitter(bm, vs, amt, seed):
    rnd = random.Random(seed)
    for v in vs:
        if v.is_valid:
            v.co += Vector((rnd.uniform(-amt, amt), rnd.uniform(-amt, amt), rnd.uniform(-amt, amt)))


def lathe(name, prof, segs=20, material=None, cap=True):
    """Revolve a list of (r, z) points round Z."""
    bm = bmesh.new()
    rings = []
    for r, z in prof:
        ring = [bm.verts.new((r * math.cos(2 * math.pi * k / segs), r * math.sin(2 * math.pi * k / segs), z)) for k in range(segs)]
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    if cap and prof[0][0] > 0:
        bm.faces.new(list(reversed(rings[0])))
    if cap and prof[-1][0] > 0:
        bm.faces.new(rings[-1])
    return from_bm(name, bm, material, smooth=True)


def frame(p0, udir, n):
    """Local frame for a facade: u along it, w out of it (towards the street), z up."""
    return Matrix(((udir.x, n.x, 0, p0.x), (udir.y, n.y, 0, p0.y), (0, 0, 1, p0.z), (0, 0, 0, 1)))


def stone_hull(bm, c, r, seed, flat=0.6, M=None):
    """A rough convex rubble stone: hull of jittered points on a squashed sphere."""
    rnd = random.Random(seed)
    pts = []
    for k in range(14):
        a, b = rnd.uniform(0, 2 * math.pi), math.acos(rnd.uniform(-1, 1))
        rr = r * rnd.uniform(0.65, 1.0)
        pts.append(Vector((rr * math.sin(b) * math.cos(a) * rnd.uniform(0.8, 1.3), rr * math.sin(b) * math.sin(a), rr * math.cos(b) * flat)))
    vs = [bm.verts.new(c + p) for p in pts]
    try:
        h = bmesh.ops.convex_hull(bm, input=vs)
        for v in h.get("geom_interior", []) + h.get("geom_unused", []):
            if isinstance(v, bmesh.types.BMVert) and v.is_valid:
                bm.verts.remove(v)
    except Exception:
        pass
    if M is not None:
        bmesh.ops.transform(bm, matrix=M, verts=[v for v in vs if v.is_valid])


# ================================================================ materials
def rubble_mat(name, c_lo, c_hi, lime=0.35, soot=0.0, scale=(3.8, 3.8, 7.2), render_cols=None):
    """Uncoursed limestone rubble (Athenry, Fethard, Kilmallock): a 3D Voronoi sliced by each wall gives
    irregular stones of mixed size, pillowed, in lime mortar; lime render and limewash patches in per-object
    colours; soot; rain streaks; yellow crotal lichen; damp green feet."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    pos = geo.outputs["Position"]
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale
    l.new(pos, mp.inputs[0])
    wob = node(n, "ShaderNodeTexNoise", Scale=0.7, Detail=2.0)
    l.new(pos, wob.inputs["Vector"])
    wv = n.new("ShaderNodeVectorMath")
    wv.operation = "MULTIPLY_ADD"
    wv.inputs[1].default_value = (1.1, 1.1, 0.7)
    l.new(sock(wob, "Color", True), wv.inputs[0])
    l.new(mp.outputs[0], wv.inputs[2])
    v1 = node(n, "ShaderNodeTexVoronoi", Scale=1.0, Randomness=1.0)
    v1.voronoi_dimensions = "3D"
    l.new(wv.outputs[0], v1.inputs["Vector"])
    v2 = node(n, "ShaderNodeTexVoronoi", Scale=1.0, Randomness=1.0)
    v2.voronoi_dimensions = "3D"
    v2.feature = "DISTANCE_TO_EDGE"
    l.new(wv.outputs[0], v2.inputs["Vector"])
    edge = v2.outputs["Distance"]
    # per-stone tint: grey limestone, a few warm and a few blue-grey stones
    tint = n.new("ShaderNodeValToRGB")
    cr = tint.color_ramp
    cr.elements[0].color = c_lo
    cr.elements[1].color = c_hi
    e = cr.elements.new(0.55)
    e.color = (c_hi[0] * 0.95, c_hi[1] * 0.85, c_hi[2] * 0.72, 1)
    e = cr.elements.new(0.8)
    e.color = (c_lo[0] * 0.9, c_lo[1] * 0.97, c_lo[2] * 1.12, 1)
    sep = n.new("ShaderNodeSeparateColor")
    l.new(v1.outputs["Color"], sep.inputs[0])
    l.new(sep.outputs[0], tint.inputs[0])
    grain = node(n, "ShaderNodeTexNoise", Scale=14.0, Detail=10.0, Roughness=0.65)
    l.new(pos, grain.inputs["Vector"])
    stone = mixc(n, l, 0.5, tint.outputs[0], sock(grain, "Color", True), "MULTIPLY")
    stone = mixc(n, l, 0.35, stone, tint.outputs[0])
    mort_m = mrange(n, l, edge, 0.015, 0.09)  # 0 in mortar, 1 on stone face (smeared pointing)
    mortar = (0.27, 0.26, 0.23, 1)
    col = mixc(n, l, mort_m, mixc(n, l, 0.4, mortar, sock(grain, "Color", True), "MULTIPLY"), stone)
    # lime render and limewash, per-object colour
    oi = n.new("ShaderNodeObjectInfo")
    rr = n.new("ShaderNodeValToRGB")
    rr.color_ramp.interpolation = "CONSTANT"
    cols = render_cols or [(0.44, 0.34, 0.19, 1), (0.47, 0.44, 0.38, 1), (0.43, 0.28, 0.23, 1), (0.36, 0.36, 0.34, 1), (0.42, 0.38, 0.29, 1)]
    rr.color_ramp.elements[0].color = cols[0]
    rr.color_ramp.elements[1].position = 1.0 / len(cols)
    rr.color_ramp.elements[1].color = cols[1]
    for k, c in enumerate(cols[2:]):
        e = rr.color_ramp.elements.new((k + 2) / len(cols))
        e.color = c
    l.new(oi.outputs["Random"], rr.inputs[0])
    rn = node(n, "ShaderNodeTexNoise", Scale=0.22, Detail=10.0, Roughness=0.68)
    l.new(pos, rn.inputs["Vector"])
    lime_m = mrange(n, l, rn.outputs["Fac"], 0.6 - lime * 0.25, 0.615 - lime * 0.25, 0.0, 1.0)
    lime_m = math_(n, l, "MULTIPLY", lime_m, math_(n, l, "ADD", math_(n, l, "MULTIPLY", mort_m, -0.2), 1.0))
    lime_col = mixc(n, l, 0.18, rr.outputs[0], sock(grain, "Color", True), "MULTIPLY")
    col = mixc(n, l, lime_m, col, lime_col)
    # rain streaks running down from sills and tops
    stm = n.new("ShaderNodeMapping")
    stm.inputs["Scale"].default_value = (3.0, 3.0, 0.1)
    l.new(pos, stm.inputs[0])
    st = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=4.0)
    l.new(stm.outputs[0], st.inputs["Vector"])
    col = mixc(n, l, mrange(n, l, st.outputs["Fac"], 0.5, 0.68, 0.0, 0.55), col, (0.03, 0.032, 0.03, 1))
    if soot:
        sn_ = node(n, "ShaderNodeTexNoise", Scale=0.3, Detail=6.0)
        l.new(pos, sn_.inputs["Vector"])
        col = mixc(n, l, mrange(n, l, sn_.outputs["Fac"], 0.42, 0.6, 0.0, soot), col, (0.012, 0.011, 0.01, 1))
    ln_ = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=8.0)
    l.new(pos, ln_.inputs["Vector"])
    lich = math_(n, l, "MULTIPLY", mrange(n, l, ln_.outputs["Fac"], 0.63, 0.72, 0.0, 0.5), mort_m)
    col = mixc(n, l, lich, col, (0.33, 0.29, 0.09, 1))
    # damp green feet, measured from the sloping street
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(pos, sp.inputs[0])
    rel = math_(n, l, "SUBTRACT", sp.outputs["Z"], math_(n, l, "MULTIPLY", sp.outputs["Y"], SLOPE))
    mn = node(n, "ShaderNodeTexNoise", Scale=1.6, Detail=6.0)
    l.new(pos, mn.inputs["Vector"])
    rel2 = math_(n, l, "ADD", math_(n, l, "MULTIPLY", mn.outputs["Fac"], 1.2), rel)
    damp = mrange(n, l, rel2, 0.7, 1.9, 0.75, 0.0)
    col = mixc(n, l, damp, col, (0.03, 0.045, 0.017, 1))
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.12
    ao.samples = 8
    col = mixc(n, l, math_(n, l, "MULTIPLY", math_(n, l, "SUBTRACT", 1.0, ao.outputs["AO"]), 0.8), col, (0.01, 0.01, 0.01, 1))
    pit = node(n, "ShaderNodeTexNoise", Scale=55.0, Detail=4.0)
    l.new(pos, pit.inputs["Vector"])
    col = mixc(n, l, mrange(n, l, pit.outputs["Fac"], 0.62, 0.72, 0.0, 0.45), col, (0.03, 0.03, 0.028, 1))
    l.new(col, b.inputs["Base Color"])
    l.new(mrange(n, l, sep.outputs[1], 0.0, 1.0, 0.72, 0.95), b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.3
    # pillowed stones, recessed mortar, fine pitting
    pil = mrange(n, l, edge, 0.01, 0.2)
    h = math_(n, l, "MULTIPLY_ADD", grain.outputs["Fac"], 0.35, math_(n, l, "MULTIPLY", pil, math_(n, l, "SUBTRACT", 1.0, math_(n, l, "MULTIPLY", lime_m, 0.7))))
    h = math_(n, l, "SUBTRACT", h, math_(n, l, "MULTIPLY", mrange(n, l, pit.outputs["Fac"], 0.62, 0.72), 0.15))
    bp = node(n, "ShaderNodeBump", Strength=0.3, Distance=0.03)
    l.new(h, bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def ashlar_mat(name, c, soot=0.0, courses=False):
    """Dressed limestone for quoins, surrounds, the cross and the tholsel: tooled faces, fine joints,
    worn arrises, lichen and soot."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    pos = geo.outputs["Position"]
    grain = node(n, "ShaderNodeTexNoise", Scale=22.0, Detail=12.0, Roughness=0.7)
    l.new(pos, grain.inputs["Vector"])
    big = node(n, "ShaderNodeTexNoise", Scale=1.1, Detail=5.0)
    l.new(pos, big.inputs["Vector"])
    base = mixc(n, l, 0.45, c, sock(grain, "Color", True), "MULTIPLY")
    base = mixc(n, l, mrange(n, l, big.outputs["Fac"], 0.35, 0.7, 0.0, 0.5), base, (c[0] * 0.55, c[1] * 0.56, c[2] * 0.6, 1))
    ln_ = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=8.0)
    l.new(pos, ln_.inputs["Vector"])
    base = mixc(n, l, mrange(n, l, ln_.outputs["Fac"], 0.62, 0.7, 0.0, 0.7), base, (0.32, 0.29, 0.1, 1))
    ln2 = node(n, "ShaderNodeTexNoise", Scale=9.0, Detail=6.0)
    l.new(pos, ln2.inputs["Vector"])
    base = mixc(n, l, mrange(n, l, ln2.outputs["Fac"], 0.64, 0.7, 0.0, 0.6), base, (0.36, 0.38, 0.33, 1))
    if soot:
        sn_ = node(n, "ShaderNodeTexNoise", Scale=0.5, Detail=6.0)
        l.new(pos, sn_.inputs["Vector"])
        base = mixc(n, l, mrange(n, l, sn_.outputs["Fac"], 0.45, 0.6, 0.0, soot), base, (0.012, 0.011, 0.01, 1))
    stm = n.new("ShaderNodeMapping")
    stm.inputs["Scale"].default_value = (4.0, 4.0, 0.12)
    l.new(pos, stm.inputs[0])
    st = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=4.0)
    l.new(stm.outputs[0], st.inputs["Vector"])
    base = mixc(n, l, mrange(n, l, st.outputs["Fac"], 0.55, 0.75, 0.0, 0.25), base, (0.03, 0.03, 0.028, 1))
    hgt = grain.outputs["Fac"]
    if courses:  # coursed ashlar: blocks of varied length in level courses, fine lime joints
        sp = n.new("ShaderNodeSeparateXYZ")
        l.new(pos, sp.inputs[0])
        cv = n.new("ShaderNodeCombineXYZ")
        l.new(math_(n, l, "ADD", sp.outputs["X"], sp.outputs["Y"]), cv.inputs["X"])
        l.new(sp.outputs["Z"], cv.inputs["Y"])
        br = node(n, "ShaderNodeTexBrick", Scale=1.0, **{"Mortar Size": 0.012, "Mortar Smooth": 0.3, "Brick Width": 0.78, "Row Height": 0.36, "Bias": 0.0})
        br.offset = 0.37
        br.squash = 0.55
        br.squash_frequency = 3
        br.inputs["Color1"].default_value = (1.0, 1.0, 1.0, 1)
        br.inputs["Color2"].default_value = (0.8, 0.78, 0.74, 1)
        br.inputs["Mortar"].default_value = (0.55, 0.53, 0.5, 1)
        l.new(cv.outputs[0], br.inputs["Vector"])
        base = mixc(n, l, 1.0, base, br.outputs["Color"], "MULTIPLY")
        hgt = math_(n, l, "MULTIPLY_ADD", grain.outputs["Fac"], 0.3, br.outputs["Fac"])
    l.new(base, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.8
    b.inputs["Specular IOR Level"].default_value = 0.3
    bp = node(n, "ShaderNodeBump", Strength=0.35, Distance=0.02)
    if courses:
        bp.invert = True
    l.new(hgt, bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def simple_mat(name, color, rough=0.7, metal=0.0, bump=0.3, bscale=40.0, var=0.4, sheen=0.0):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    tx = node(n, "ShaderNodeTexNoise", Scale=bscale, Detail=8.0)
    l.new(geo.outputs["Position"], tx.inputs["Vector"])
    big = node(n, "ShaderNodeTexNoise", Scale=bscale * 0.08, Detail=4.0)
    l.new(geo.outputs["Position"], big.inputs["Vector"])
    oi = n.new("ShaderNodeObjectInfo")
    vr = mrange(n, l, oi.outputs["Random"], 0.0, 1.0, 1.0 - var * 0.6, 1.0 + var * 0.4)
    c2 = mixc(n, l, var, color, sock(big, "Color", True), "MULTIPLY")
    c3 = n.new("ShaderNodeMix")
    c3.data_type = "RGBA"
    c3.blend_type = "MULTIPLY"
    c3.inputs["Factor"].default_value = 1.0
    l.new(c2, sock(c3, "A"))
    cc = n.new("ShaderNodeCombineColor")
    for k in range(3):
        l.new(vr, cc.inputs[k])
    l.new(cc.outputs[0], sock(c3, "B"))
    l.new(sock(c3, "Result", True), b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Sheen Weight"].default_value = sheen
    if bump:
        bp = node(n, "ShaderNodeBump", Strength=bump, Distance=0.02)
        l.new(tx.outputs["Fac"], bp.inputs["Height"])
        l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def wood_mat(name, dark, light, char=0.0):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 14.0)
    l.new(tc.outputs["Object"], mp.inputs[0])
    wv = node(n, "ShaderNodeTexWave", Scale=3.0, Distortion=6.0, Detail=6.0)
    wv.wave_type = "RINGS"
    l.new(mp.outputs[0], wv.inputs["Vector"])
    nz_ = node(n, "ShaderNodeTexNoise", Scale=30.0, Detail=8.0)
    l.new(tc.outputs["Object"], nz_.inputs["Vector"])
    f = math_(n, l, "MULTIPLY_ADD", wv.outputs["Fac"], 0.5, math_(n, l, "MULTIPLY", nz_.outputs["Fac"], 0.5))
    col = mixc(n, l, f, dark, light)
    if char:
        cn = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=6.0)
        l.new(tc.outputs["Generated"], cn.inputs["Vector"])
        col = mixc(n, l, mrange(n, l, cn.outputs["Fac"], 0.5 - char * 0.3, 0.6 - char * 0.3), col, (0.01, 0.009, 0.008, 1))
    l.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.01)
    l.new(f, bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def charred_mat(name):
    """Alligatored charcoal: black blocks with grey ash in the cracks and a few live ember seams."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (9.0, 9.0, 3.0)
    l.new(geo.outputs["Position"], mp.inputs[0])
    v = node(n, "ShaderNodeTexVoronoi", Scale=1.0)
    v.feature = "DISTANCE_TO_EDGE"
    l.new(mp.outputs[0], v.inputs["Vector"])
    crack = mrange(n, l, v.outputs["Distance"], 0.0, 0.06, 1.0, 0.0)
    nz_ = node(n, "ShaderNodeTexNoise", Scale=12.0, Detail=8.0)
    l.new(geo.outputs["Position"], nz_.inputs["Vector"])
    col = mixc(n, l, crack, (0.012, 0.011, 0.01, 1), (0.16, 0.155, 0.15, 1))
    col = mixc(n, l, 0.4, col, sock(nz_, "Color", True), "MULTIPLY")
    l.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.75
    b.inputs["Specular IOR Level"].default_value = 0.6
    bp = node(n, "ShaderNodeBump", Strength=1.0, Distance=0.02)
    l.new(math_(n, l, "SUBTRACT", 1.0, crack), bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def slate_mat(name):
    """Small random-width Irish slates in diminishing courses, some greener, some rust-stained; moss on the laps."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    br = node(n, "ShaderNodeTexBrick", Scale=1.0, **{"Mortar Size": 0.012, "Brick Width": 0.3, "Row Height": 0.13, "Bias": 0.3})
    br.offset = 0.5
    br.inputs["Color1"].default_value = (0.02, 0.022, 0.025, 1)
    br.inputs["Color2"].default_value = (0.036, 0.039, 0.038, 1)
    br.inputs["Mortar"].default_value = (0.02, 0.02, 0.02, 1)
    l.new(tc.outputs["UV"], br.inputs["Vector"])
    nz_ = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=6.0)
    l.new(tc.outputs["UV"], nz_.inputs["Vector"])
    col = mixc(n, l, mrange(n, l, nz_.outputs["Fac"], 0.55, 0.7, 0.0, 0.7), br.outputs["Color"], (0.06, 0.075, 0.035, 1))
    col = mixc(n, l, mrange(n, l, nz_.outputs["Fac"], 0.38, 0.3, 0.0, 0.5), col, (0.12, 0.075, 0.045, 1))
    l.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.9
    b.inputs["Specular IOR Level"].default_value = 0.25
    bp = node(n, "ShaderNodeBump", Strength=0.8, Distance=0.01)
    l.new(br.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def cobble_mat(name, disp=True):
    """Rounded river cobbles and limestone setts, mud and ash in the joints, puddles in the hollows,
    straw and ash drifts. True displacement on the fine patches, bump on the rest."""
    m, n, l = mat(name)
    m.displacement_method = "BOTH" if disp else "BUMP"
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    pos = geo.outputs["Position"]
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (6.2, 7.4, 6.2)
    l.new(pos, mp.inputs[0])
    wob = node(n, "ShaderNodeTexNoise", Scale=0.6, Detail=2.0)
    l.new(pos, wob.inputs["Vector"])
    wv = n.new("ShaderNodeVectorMath")
    wv.operation = "MULTIPLY_ADD"
    wv.inputs[1].default_value = (0.5, 0.5, 0.0)
    l.new(sock(wob, "Color", True), wv.inputs[0])
    l.new(mp.outputs[0], wv.inputs[2])
    v1 = node(n, "ShaderNodeTexVoronoi", Scale=1.0, Randomness=0.85)
    v1.voronoi_dimensions = "2D"
    l.new(wv.outputs[0], v1.inputs["Vector"])
    v2 = node(n, "ShaderNodeTexVoronoi", Scale=1.0, Randomness=0.85)
    v2.voronoi_dimensions = "2D"
    v2.feature = "DISTANCE_TO_EDGE"
    l.new(wv.outputs[0], v2.inputs["Vector"])
    tint = n.new("ShaderNodeValToRGB")
    cr = tint.color_ramp
    cr.elements[0].color = (0.07, 0.068, 0.065, 1)
    cr.elements[1].color = (0.2, 0.19, 0.17, 1)
    for p, c in ((0.3, (0.12, 0.125, 0.13, 1)), (0.55, (0.17, 0.13, 0.1, 1)), (0.75, (0.1, 0.1, 0.095, 1)), (0.9, (0.22, 0.2, 0.17, 1))):
        e = cr.elements.new(p)
        e.color = c
    sp = n.new("ShaderNodeSeparateColor")
    l.new(v1.outputs["Color"], sp.inputs[0])
    l.new(sp.outputs[0], tint.inputs[0])
    grain = node(n, "ShaderNodeTexNoise", Scale=60.0, Detail=8.0)
    l.new(pos, grain.inputs["Vector"])
    stone = mixc(n, l, 0.4, tint.outputs[0], sock(grain, "Color", True), "MULTIPLY")
    dome = math_(n, l, "SQRT", mrange(n, l, v2.outputs["Distance"], 0.03, 0.32))
    joint = mrange(n, l, v2.outputs["Distance"], 0.02, 0.09)
    mud = (0.035, 0.03, 0.024, 1)
    col = mixc(n, l, joint, mud, stone)
    # puddles in the hollows (noise low), kennel water, ash drifts and straw
    pn = node(n, "ShaderNodeTexNoise", Scale=0.35, Detail=5.0)
    l.new(pos, pn.inputs["Vector"])
    wet = mrange(n, l, pn.outputs["Fac"], 0.36, 0.31)
    spx = n.new("ShaderNodeSeparateXYZ")
    l.new(pos, spx.inputs[0])
    absx = math_(n, l, "ABSOLUTE", spx.outputs["X"])
    kennel = math_(n, l, "MULTIPLY", mrange(n, l, absx, 0.2, 0.1), mrange(n, l, spx.outputs["Y"], SQ_Y0 - 1, SQ_Y0 - 3))
    kennel = math_(n, l, "MULTIPLY", kennel, mrange(n, l, pn.outputs["Fac"], 0.42, 0.5))
    wet = math_(n, l, "MAXIMUM", wet, kennel)
    damp = mrange(n, l, pn.outputs["Fac"], 0.48, 0.34)
    an = node(n, "ShaderNodeTexNoise", Scale=0.5, Detail=8.0, Roughness=0.65)
    l.new(pos, an.inputs["Vector"])
    ash = math_(n, l, "MULTIPLY", mrange(n, l, an.outputs["Fac"], 0.6, 0.7, 0.0, 0.9), math_(n, l, "SUBTRACT", 1.0, wet))
    ash = math_(n, l, "MAXIMUM", ash, math_(n, l, "MULTIPLY", math_(n, l, "SUBTRACT", 1.0, joint), mrange(n, l, an.outputs["Fac"], 0.5, 0.6, 0.0, 0.8)))
    col = mixc(n, l, ash, col, mixc(n, l, 0.5, (0.2, 0.195, 0.19, 1), sock(grain, "Color", True), "MULTIPLY"))
    col = mixc(n, l, math_(n, l, "MULTIPLY", damp, 0.6), col, (0.02, 0.02, 0.02, 1), "MULTIPLY")
    col = mixc(n, l, wet, col, (0.012, 0.014, 0.016, 1))
    l.new(col, b.inputs["Base Color"])
    rough = mrange(n, l, math_(n, l, "MAXIMUM", wet, math_(n, l, "MULTIPLY", damp, 0.6)), 0.0, 1.0, 0.82, 0.12)
    rough = math_(n, l, "MAXIMUM", rough, math_(n, l, "MULTIPLY", ash, 0.95))
    l.new(rough, b.inputs["Roughness"])
    hgt = math_(n, l, "MULTIPLY_ADD", dome, math_(n, l, "SUBTRACT", 1.0, wet), math_(n, l, "MULTIPLY", grain.outputs["Fac"], 0.08))
    hgt = math_(n, l, "MAXIMUM", hgt, math_(n, l, "MULTIPLY", ash, 0.55))
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.02)
    l.new(hgt, bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    dsp = n.new("ShaderNodeDisplacement")
    dsp.inputs["Scale"].default_value = 0.045
    dsp.inputs["Midlevel"].default_value = 0.0
    l.new(hgt, dsp.inputs["Height"])
    l.new(dsp.outputs[0], n["Material Output"].inputs["Displacement"])
    return m


def starglass_mat(name, strength, scale=2.6):
    """Dark glossy star-glass with cold light running in its veins (never white blobs)."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.02, 0.03, 0.05, 1)
    b.inputs["Roughness"].default_value = 0.1
    b.inputs["Coat Weight"].default_value = 1.0
    b.inputs["Emission Color"].default_value = (0.62, 0.78, 1.0, 1)
    tc = n.new("ShaderNodeTexCoord")
    wob = node(n, "ShaderNodeTexNoise", Scale=0.8, Detail=3.0)
    l.new(tc.outputs["Object"], wob.inputs["Vector"])
    wv = n.new("ShaderNodeVectorMath")
    wv.operation = "MULTIPLY_ADD"
    wv.inputs[1].default_value = (0.6, 0.6, 0.6)
    l.new(sock(wob, "Color", True), wv.inputs[0])
    l.new(tc.outputs["Object"], wv.inputs[2])
    v = node(n, "ShaderNodeTexVoronoi", Scale=scale)
    v.voronoi_dimensions = "3D"
    v.feature = "DISTANCE_TO_EDGE"
    l.new(wv.outputs[0], v.inputs["Vector"])
    vein = math_(n, l, "POWER", mrange(n, l, v.outputs["Distance"], 0.025, 0.0), 2.0)
    fr = n.new("ShaderNodeLayerWeight")
    fr.inputs["Blend"].default_value = 0.25
    rim = mrange(n, l, fr.outputs["Facing"], 0.6, 1.0, 0.0, 0.35)
    pul = node(n, "ShaderNodeTexNoise", Scale=0.4, Detail=2.0)
    l.new(tc.outputs["Object"], pul.inputs["Vector"])
    s = math_(n, l, "MULTIPLY", math_(n, l, "ADD", vein, rim), mrange(n, l, pul.outputs["Fac"], 0.35, 0.65, 0.25, 1.0))
    l.new(math_(n, l, "MULTIPLY", s, strength), b.inputs["Emission Strength"])
    return m


def emit_mat(name, color, strength):
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    e = n.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = color
    e.inputs["Strength"].default_value = strength
    l.new(e.outputs[0], n["Material Output"].inputs["Surface"])
    return m


def glass_mat(name, tint):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = tint
    b.inputs["Roughness"].default_value = 0.08
    b.inputs["Transmission Weight"].default_value = 1.0
    return m


def cloth_mat(name, color, dirt=0.6):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    wv = node(n, "ShaderNodeTexWave", Scale=420.0, Distortion=0.4, Detail=1.0)
    l.new(geo.outputs["Position"], wv.inputs["Vector"])
    dn = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=6.0)
    l.new(geo.outputs["Position"], dn.inputs["Vector"])
    col = mixc(n, l, mrange(n, l, dn.outputs["Fac"], 0.4, 0.7, 0.0, dirt), color, (color[0] * 0.3, color[1] * 0.3, color[2] * 0.28, 1))
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sp.inputs[0])
    col = mixc(n, l, mrange(n, l, sp.outputs["Z"], SLOPE * 40 + 0.3, SLOPE * 40 - 0.5, 0.0, 0.0), col, (0.05, 0.045, 0.04, 1))
    l.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.93
    b.inputs["Sheen Weight"].default_value = 0.35
    bp = node(n, "ShaderNodeBump", Strength=0.25, Distance=0.004)
    l.new(wv.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


RUBBLE = rubble_mat("Rubble", (0.09, 0.088, 0.083, 1), (0.25, 0.24, 0.22, 1), lime=0.45)
RUBBLE_BURNT = rubble_mat("RubbleBurnt", (0.08, 0.077, 0.072, 1), (0.22, 0.21, 0.19, 1), lime=0.3, soot=0.85)
TOWER_STONE = rubble_mat("TowerStone", (0.1, 0.1, 0.095, 1), (0.26, 0.25, 0.235, 1), lime=0.15, soot=0.3, scale=(1.7, 1.7, 2.8),
                         render_cols=[(0.36, 0.35, 0.32, 1), (0.3, 0.3, 0.29, 1)])
CATH_STONE = rubble_mat("CathStone", (0.08, 0.08, 0.078, 1), (0.2, 0.2, 0.19, 1), lime=0.05, soot=0.4, scale=(1.2, 1.2, 2.0))
ASHLAR = ashlar_mat("Ashlar", (0.3, 0.29, 0.265, 1), soot=0.3)
ASHLAR_TH = ashlar_mat("AshlarTholsel", (0.33, 0.315, 0.28, 1), soot=0.45, courses=True)
SLATE = slate_mat("Slate")
CHAR = charred_mat("Charred")
OAK = wood_mat("Oak", (0.035, 0.028, 0.022, 1), (0.16, 0.13, 0.1, 1))
OAK_GREY = wood_mat("WeatheredOak", (0.07, 0.065, 0.06, 1), (0.25, 0.235, 0.21, 1))
OAK_SCORCH = wood_mat("ScorchedOak", (0.03, 0.025, 0.02, 1), (0.14, 0.11, 0.085, 1), char=0.7)
LIMEWASH = simple_mat("Limewash", (0.36, 0.33, 0.27, 1), 0.92, bump=0.5, bscale=18, var=0.5)
IRON = simple_mat("Iron", (0.045, 0.04, 0.035, 1), 0.65, 0.7, bump=0.5, bscale=90, var=0.6)
RUST = simple_mat("Rust", (0.17, 0.075, 0.035, 1), 0.85, bump=0.6, bscale=70, var=0.5)
BRONZE = simple_mat("Bronze", (0.2, 0.17, 0.1, 1), 0.45, 0.85, bump=0.4, bscale=40, var=0.6)
VERDI = simple_mat("Verdigris", (0.12, 0.17, 0.15, 1), 0.7, 0.2, bump=0.4, bscale=40, var=0.5)
LINEN = cloth_mat("Linen", (0.36, 0.33, 0.27, 1))
UNDYED = cloth_mat("Undyed", (0.2, 0.17, 0.13, 1))
MADDER = cloth_mat("Madder", (0.3, 0.05, 0.035, 1))
WOAD = cloth_mat("Woad", (0.05, 0.085, 0.17, 1))
SAFFRON = cloth_mat("Saffron", (0.42, 0.29, 0.07, 1))
LICHEN_CL = cloth_mat("LichenDye", (0.22, 0.2, 0.09, 1))
SHROUD = cloth_mat("Shroud", (0.25, 0.225, 0.18, 1), dirt=0.9)
QUEEN = cloth_mat("QueensBlue", (0.02, 0.025, 0.06, 1), dirt=0.4)
GILT = simple_mat("Gilt", (0.3, 0.22, 0.08, 1), 0.4, 0.8, bump=0.3, var=0.5)
SACK = simple_mat("Sacking", (0.2, 0.165, 0.11, 1), 0.92, bump=0.5, bscale=260, var=0.5)
WICKER = wood_mat("Wicker", (0.09, 0.065, 0.04, 1), (0.28, 0.2, 0.12, 1))
HIDE = simple_mat("Hide", (0.17, 0.09, 0.05, 1), 0.6, bump=0.6, bscale=30, var=0.6)
FLEECE = simple_mat("Fleece", (0.3, 0.27, 0.21, 1), 0.95, bump=0.9, bscale=60, var=0.5)
FISH = simple_mat("Herring", (0.25, 0.27, 0.28, 1), 0.25, 0.4, bump=0.2, bscale=200, var=0.5)
TURNIP = simple_mat("Turnip", (0.38, 0.3, 0.3, 1), 0.5, bump=0.3, bscale=30, var=0.6)
ONION = simple_mat("Onion", (0.32, 0.17, 0.06, 1), 0.45, bump=0.3, bscale=30, var=0.5)
CABBAGE = simple_mat("Kale", (0.07, 0.1, 0.045, 1), 0.6, bump=0.8, bscale=40, var=0.6)
APPLE = simple_mat("Apple", (0.25, 0.1, 0.05, 1), 0.4, bump=0.2, var=0.7)
POT = simple_mat("Glaze", (0.17, 0.1, 0.045, 1), 0.3, bump=0.25, bscale=20, var=0.5)
POT_RAW = simple_mat("Earthenware", (0.26, 0.15, 0.09, 1), 0.85, bump=0.3, var=0.5)
BONE = simple_mat("Bone", (0.42, 0.39, 0.33, 1), 0.7, bump=0.3, bscale=60, var=0.3)
FEATHER = simple_mat("Crow", (0.012, 0.012, 0.015, 1), 0.5, bump=0.4, bscale=200, var=0.3, sheen=0.4)
FUR = simple_mat("RatFur", (0.07, 0.06, 0.05, 1), 0.9, bump=0.6, bscale=300, var=0.4, sheen=0.5)
STRAW = simple_mat("Straw", (0.3, 0.24, 0.12, 1), 0.85, bump=0.4, bscale=120, var=0.5)
WAX = simple_mat("Tallow", (0.45, 0.42, 0.33, 1), 0.5, bump=0.2, var=0.3)
PAPER = simple_mat("Vellum", (0.42, 0.38, 0.3, 1), 0.8, bump=0.3, var=0.4)
GLASS = glass_mat("Glass", (0.85, 0.9, 0.88, 1))
STARGLASS = starglass_mat("StarGlass", 0.5, scale=0.22)
SPLINTER = starglass_mat("StarSplinter", 0.35, scale=7.0)
FLAME = emit_mat("CandleFlame", (1.0, 0.55, 0.18, 1), 9.0)
MOTH = emit_mat("MothGlow", (0.75, 0.85, 1.0, 1), 6.0)
EMBER = emit_mat("Ember", (1.0, 0.32, 0.06, 1), 5.0)
COBBLES = cobble_mat("Cobbles")
COBBLES_FAR = cobble_mat("CobblesFar", disp=False)
SPLINTER_GLINT = emit_mat("Glint", (0.8, 0.9, 1.0, 1), 12.0)


# ================================================================ architecture
def opening_inside(op, u, v):
    u0, u1, v0, v1, kind = op[:5]
    if u <= u0 or u >= u1 or v <= v0:
        return False
    hw, cu = (u1 - u0) / 2, (u0 + u1) / 2
    if kind == "rect":
        return v < v1
    rise = hw if kind == "round" else hw * 1.25
    spring = v1 - rise
    if v < spring:
        return True
    h = (v - spring) / rise
    if h >= 1:
        return False
    if kind == "round":
        w = hw * math.sqrt(max(0.0, 1 - h * h))
    else:  # two-centred pointed arch
        w = hw * (math.sqrt(max(0.0, 1 - h * h * 0.9)) - 0.32 * h)
    return abs(u - cu) < w


def facade(name, M, W, top_fn, openings, thick, material, vbase=-1.2, step=0.15, disp=0.025, seed=0):
    """A wall in local frame M (u along, w out, v up from the house floor) with openings cut on a fine grid,
    a ruined or gabled top from top_fn(u), solidified to thickness."""
    bm = bmesh.new()
    nu = max(2, int(round(W / step)))
    vmax = max(top_fn(W * k / 40.0) for k in range(41))
    nv = max(2, int(math.ceil((vmax - vbase) / step)) + 1)
    grid = []
    for i in range(nu + 1):
        u = W * i / nu
        vt = top_fn(u)
        col = []
        for j in range(nv + 1):
            v = min(vbase + j * (vmax - vbase) / nv, vt)
            w = disp * noise.noise(Vector((u * 1.3 + seed, v * 1.3, seed * 0.37))) - 0.01 * max(0.0, 2.0 - v) * 0
            col.append(bm.verts.new(M @ Vector((u, w, v))))
        grid.append(col)
    uvs = {}
    for i in range(nu + 1):
        for j in range(nv + 1):
            uvs[(i, j)] = (W * i / nu, min(vbase + j * (vmax - vbase) / nv, top_fn(W * i / nu)))
    border = {}
    for i in range(nu):
        for j in range(nv):
            uc = W * (i + 0.5) / nu
            vc = vbase + (j + 0.5) * (vmax - vbase) / nv
            for op in openings:
                if opening_inside(op, uc, vc):
                    for key in ((i, j), (i + 1, j), (i, j + 1), (i + 1, j + 1)):
                        border[key] = op
    Minv = M.inverted()
    for (i, j), op in border.items():
        u, v = uvs[(i, j)]
        u0, u1, v0, v1, kind = op[:5]
        cu = (u0 + u1) / 2
        rise = 0.0 if kind == "rect" else ((u1 - u0) / 2 if kind == "round" else (u1 - u0) / 2 * 1.25)
        cv = min(v1 - rise, (v0 + v1) / 2) if kind != "rect" else (v0 + v1) / 2
        du_, dv_ = u - cu, v - cv
        L_ = math.hypot(du_, dv_)
        if L_ < 1e-6:
            continue
        du_, dv_ = du_ / L_, dv_ / L_
        lo, hi = 0.0, L_ + 0.5  # distance along the ray from the centre: inside at lo, outside at hi
        if opening_inside(op, cu + du_ * hi, cv + dv_ * hi):
            continue
        for _ in range(22):
            mid = (lo + hi) / 2
            if opening_inside(op, cu + du_ * mid, cv + dv_ * mid):
                lo = mid
            else:
                hi = mid
        nu_, nv_ = cu + du_ * hi, cv + dv_ * hi
        if abs(nu_ - u) > 0.2 or abs(nv_ - v) > 0.2:
            continue
        lc = Minv @ grid[i][j].co
        grid[i][j].co = M @ Vector((nu_, lc.y, nv_))
    for i in range(nu):
        for j in range(nv):
            a, b, c, d = grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]
            if (c.co - b.co).length < 1e-4 and (d.co - a.co).length < 1e-4:
                continue
            uc = W * (i + 0.5) / nu
            vc = vbase + (j + 0.5) * (vmax - vbase) / nv
            if any(opening_inside(op, uc, vc) for op in openings):
                continue
            try:
                bm.faces.new((a, b, c, d))
            except ValueError:
                pass
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    o = from_bm(name, bm, material)
    mod = o.modifiers.new("Solid", "SOLIDIFY")
    mod.thickness = thick
    mod.offset = 1.0
    mod.use_even_offset = True
    return o


def surrounds(bm, M, openings, thick, seed=0):
    """Dressed stone round each opening: jambs in long and short blocks, lintels or voussoirs, sills,
    hood mouldings with label stops, mullions."""
    rnd = random.Random(seed)
    for op in openings:
        u0, u1, v0, v1, kind = op[:5]
        role = op[5] if len(op) > 5 else "window"
        hw, cu = (u1 - u0) / 2, (u0 + u1) / 2
        depth = thick + 0.06
        wc = -thick / 2 + 0.03
        rise = 0.0 if kind == "rect" else (hw if kind == "round" else hw * 1.25)
        spring = v1 - rise
        v = v0
        k = 0
        while v < spring - 0.05:
            hgt = min(rnd.uniform(0.3, 0.42), spring - v)
            wid = 0.34 if k % 2 == 0 else 0.22
            for side in (-1, 1):
                x = cu + side * (hw + wid / 2)
                add_box(bm, (x, wc, v + hgt / 2), (wid, depth, hgt - 0.012), M, bevel=0.012)
            v += hgt
            k += 1
        if kind == "rect":
            add_box(bm, (cu, wc, v1 + 0.14), (u1 - u0 + 0.5, depth, 0.28), M, bevel=0.012)
            if role == "window":
                add_box(bm, (cu, wc + 0.04, v0 - 0.06), (u1 - u0 + 0.3, depth + 0.08, 0.12), M, bevel=0.01)
                add_box(bm, (cu, 0.07, v1 + 0.34), (u1 - u0 + 0.62, 0.16, 0.12), M, bevel=0.015)
                for side in (-1, 1):
                    add_box(bm, (cu + side * (hw + 0.25), 0.07, v1 + 0.2), (0.12, 0.16, 0.3), M, bevel=0.015)
                if u1 - u0 > 0.75:
                    add_box(bm, (cu, wc + 0.02, (v0 + v1) / 2), (0.13, thick * 0.6, v1 - v0), M, bevel=0.015)
                    if v1 - v0 > 1.3:
                        add_box(bm, (cu, wc + 0.02, v0 + (v1 - v0) * 0.62), (u1 - u0, thick * 0.6, 0.12), M, bevel=0.015)
        else:
            nvs = max(5, int((hw * 3.3) / 0.3))
            for s in range(nvs):
                t0, t1 = s / nvs, (s + 1) / nvs
                pts = []
                for t in (t0, t1):
                    ang = math.pi * t
                    if kind == "round":
                        pu, pv = cu - hw * math.cos(ang), spring + hw * math.sin(ang)
                    else:
                        side = -1 if t < 0.5 else 1
                        h = (1 - abs(1 - 2 * t))
                        w = hw * (math.sqrt(max(0.0, 1 - h * h * 0.9)) - 0.32 * h)
                        pu, pv = cu + side * w, spring + rise * h
                    pts.append(Vector((pu, pv)))
                mid = (pts[0] + pts[1]) / 2
                tan = (pts[1] - pts[0])
                if tan.length < 1e-4:
                    continue
                ang = math.atan2(tan.y, tan.x)
                rad = Vector((-tan.y, tan.x)).normalized()
                if rad.dot(mid - Vector((cu, spring))) < 0:
                    rad = -rad
                c = mid + rad * 0.17
                R = Matrix.Translation((c.x, wc, c.y)) @ Matrix.Rotation(-ang, 4, "Y")
                add_box(bm, (0, 0, 0), (tan.length + 0.005, depth, 0.32), M @ R, bevel=0.01)
            if role == "door" and rnd.random() < 0.6:
                add_box(bm, (cu, 0.08, v1 + 0.42), (u1 - u0 + 0.8, 0.16, 0.12), M, bevel=0.015)


def quoins(bm, M, u, v0, v1, thick, sign, seed):
    rnd = random.Random(seed)
    v, k = v0, 0
    while v < v1 - 0.1:
        h = min(rnd.uniform(0.3, 0.4), v1 - v)
        L = 0.62 if k % 2 == 0 else 0.38
        add_box(bm, (u + sign * (L / 2 - 0.02), -thick / 2 + 0.02, v + h / 2), (L, thick + 0.08, h - 0.015), M, bevel=0.015)
        v += h
        k += 1


def roof_plane(name, a, b, c, d, material, holes=None, res=0.25, sag=0.0, seed=0):
    """Quad roof a-b (eaves) to d-c (ridge). holes(s, t) -> True removes a cell (burned through)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    L_e = (b - a).length
    L_s = (d - a).length
    ns, nt = max(2, int(L_e / res)), max(2, int(L_s / res))
    vs = []
    for i in range(ns + 1):
        row = []
        for j in range(nt + 1):
            s, t = i / ns, j / nt
            p = a.lerp(b, s).lerp(d.lerp(c, s), t)
            p.z -= sag * math.sin(math.pi * s) * math.sin(math.pi * t)
            p.z += 0.02 * noise.noise(Vector((s * 6 + seed, t * 6, seed)))
            row.append(bm.verts.new(p))
        vs.append(row)
    for i in range(ns):
        for j in range(nt):
            s, t = (i + 0.5) / ns, (j + 0.5) / nt
            if holes and holes(s, t):
                continue
            f = bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
            for lp, (ii, jj) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (ii / ns * L_e, jj / nt * L_s)
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    o = from_bm(name, bm, material)
    mod = o.modifiers.new("Solid", "SOLIDIFY")
    mod.thickness = 0.05
    return o


def beam(bm, p0, p1, w, h, M=None, bevel=0.01):
    d = p1 - p0
    L = d.length
    if L < 1e-4:
        return
    q = d.to_track_quat("X", "Z")
    R = Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4()
    add_box(bm, (0, 0, 0), (L, w, h), (M @ R) if M is not None else R, bevel=bevel)


def stepped_merlons(bm, M, u0, u1, v, thick, seed):
    """Irish crow-stepped battlements: two-step merlons about a metre wide, gaps between, a coping under them."""
    add_box(bm, ((u0 + u1) / 2, -thick / 2 + 0.05, v + 0.08), (u1 - u0 + 0.2, thick + 0.25, 0.16), M, bevel=0.02)
    rnd = random.Random(seed)
    u = u0 + 0.1
    while u + 0.9 < u1:
        if rnd.random() > 0.12:
            add_box(bm, (u + 0.45, -thick / 2 + 0.05, v + 0.16 + 0.3), (0.9, thick * 0.9, 0.6), M, bevel=0.02)
            add_box(bm, (u + 0.45, -thick / 2 + 0.05, v + 0.76 + 0.2), (0.5, thick * 0.9, 0.4), M, bevel=0.02)
        u += 1.45


FIRES = []  # (x, y, z, size)
DRESSED = []  # bmeshes that get the ashlar material, merged per building


def window_set(W, storeys, E, rnd, shop=False, ground_door=True):
    """Openings for a town house front: shop arch and door below, mullioned windows above."""
    ops = []
    if ground_door:
        if shop and W > 5.0:
            ops.append((0.6, 2.6, 0.0, 2.55, "pointed", "door"))
            du = rnd.uniform(3.3, W - 1.6)
            ops.append((du, du + 1.0, 0.0, 2.2, rnd.choice(("round", "pointed")), "door"))
        else:
            du = rnd.uniform(0.6, max(0.7, W - 1.8))
            ops.append((du, du + 1.05, 0.0, 2.2, rnd.choice(("round", "pointed")), "door"))
            if W > 3.6:
                wu = 0.5 if du > W / 2 else W - 1.5
                ops.append((wu, wu + 0.6, 1.0, 1.9, "rect"))
    for s in range(1, storeys):
        z = s * 3.0 + 0.85
        if W >= 6.0:
            cols = [W * 0.27, W * 0.73]
        elif W >= 4.2:
            cols = [W * 0.5 + rnd.uniform(-0.4, 0.4)]
        else:
            cols = [W * 0.5]
        for cx in cols:
            wd = rnd.choice((1.05, 1.15, 0.55)) if s < storeys - 1 or True else 0.55
            hh = 1.45 if wd > 0.8 else 1.1
            ops.append((cx - wd / 2, cx + wd / 2, z, z + hh, "rect"))
    return ops


def house(name, F, n, W, D, E, gab, rnd, state="roofed", style="stone", shop=False, chimney=True, crow=False):
    """A late medieval town house, gable to the street: rubble walls with dressed openings and quoins,
    slate roof (whole, burned through, or gone), charred rafters, chimney stack, optional timber cagework front."""
    n = Vector((n.x, n.y, 0)).normalized()
    ud = Vector((-n.y, n.x, 0))
    z0 = G(F.x, F.y) + 0.05
    p0 = Vector((F.x, F.y, z0)) - ud * (W / 2)
    storeys = max(2, int(E / 3.0))
    burnt = state != "roofed"
    smat = RUBBLE_BURNT if burnt else RUBBLE
    seed = rnd.randint(0, 9999)
    gutted = state == "gutted"
    ruin_amp = 1.6 if gutted else 0.0

    def gable_top(u, Wd=W, crow_=crow):
        h = gab * (1 - abs(u - Wd / 2) / (Wd / 2))
        if crow_:
            h = math.floor(h / 0.55) * 0.55
        top = E + max(0.0, h)
        if ruin_amp:
            top -= ruin_amp * (0.6 + 0.6 * nz(u, seed, 0.6, 3.0) + 0.4 * nz(u, seed, 2.0, 5.0)) * sm(0.0, 0.8, min(u, Wd - u))
        return top

    lows = [G(*(p0 + ud * (W * k / 6))[:2]) for k in range(7)]
    vb = min(lows) - z0 - 0.4
    fronts = window_set(W, storeys, E, rnd, shop=shop)
    M = frame(p0, ud, n)
    thick = 0.65
    stone_top = gable_top
    if style == "cage":
        stone_top = lambda u: 3.05  # noqa: E731
        fronts_stone = [op for op in fronts if op[3] < 3.0]
    else:
        fronts_stone = fronts
    facade(name + "_Front", M, W, stone_top, fronts_stone, thick, smat, vbase=vb, seed=seed)
    bmD = bmesh.new()
    surrounds(bmD, M, fronts_stone, thick, seed)
    quoins(bmD, M, 0.0, vb + 0.4, stone_top(0.3) - 0.05, thick, 1, seed)
    quoins(bmD, M, W, vb + 0.4, stone_top(W - 0.3) - 0.05, thick, -1, seed + 1)
    # back wall
    pb = p0 - n * D + ud * W
    Mb = frame(pb, -ud, -n)
    backs = [(W * 0.5 - 0.5, W * 0.5 + 0.5, 3.85, 5.1, "rect")] if storeys > 1 else []
    facade(name + "_Back", Mb, W, gable_top, backs, thick, smat, vbase=vb - 0.5, seed=seed + 3)
    # side (party) walls, with joist sockets showing in gutted shells
    side_top = lambda u: E - (ruin_amp * 0.6 * (0.5 + 0.5 * nz(u, seed, 0.5, 7.0)) if gutted else 0.0)  # noqa: E731
    for sgn, nm in ((1, "_SideL"), (-1, "_SideR")):
        if sgn > 0:
            Ms = frame(p0 - n * D, n, -ud)
        else:
            Ms = frame(p0 + ud * W, -n, ud)
        sockets = []
        if gutted:
            for s in range(1, storeys):
                for k in range(int(D / 0.9)):
                    sockets.append((0.6 + k * 0.9, 0.85 + k * 0.9, s * 3.0 - 0.25, s * 3.0, "rect"))
        facade(name + nm, Ms, D, side_top, sockets, thick, smat, vbase=vb - 0.5, step=0.3, seed=seed + 7 + sgn)
    if chimney:
        cu = rnd.uniform(1.5, D - 1.5)
        Mc = frame(p0 - n * cu + ud * (W - 0.1 if rnd.random() < 0.5 else 0.1), ud, n)
        add_box(bmD, (0, 0, E + gab * 0.5), (1.0, 0.9, gab + 2.2), Mc, bevel=0.02)
        add_box(bmD, (0, 0, E + gab * 0.5 + 1.15 + gab / 2), (1.15, 1.05, 0.12), Mc, bevel=0.01)
    # roof
    rafters = bmesh.new()
    ridge0 = p0 + ud * (W / 2) + Vector((0, 0, E + gab - 0.1))
    eaveL0 = p0 + Vector((0, 0, E - 0.05)) - ud * 0.25 + n * 0.05
    eaveR0 = p0 + ud * (W + 0.25) + Vector((0, 0, E - 0.05)) + n * 0.05
    back = -n * (D + 0.1)
    if state != "gutted":
        holes = None
        if state == "burnt":
            hs = rnd.uniform(0, 100)
            holes = lambda s, t: nz(s * 3, t * 3, 1.0, hs) + 0.4 * (1 - abs(2 * t - 1)) > 0.05  # noqa: E731
        for side, eave in ((0, eaveL0), (1, eaveR0)):
            a, b = eave, eave + back
            d_, c_ = ridge0, ridge0 + back
            if side == 0:
                roof_plane(name + "_RoofL", b, a, d_, c_, SLATE, holes, sag=0.08, seed=seed)
            else:
                roof_plane(name + "_RoofR", a, b, c_, d_, SLATE, holes, sag=0.08, seed=seed + 1)
    if burnt:
        cnt = int(D / 0.55)
        for k in range(cnt):
            if rnd.random() < (0.45 if gutted else 0.25):
                continue
            off = -n * (0.3 + k * 0.55)
            for eave in (eaveL0, eaveR0):
                top = ridge0 + off
                bot = eave + off
                if gutted or rnd.random() < 0.3:
                    top = bot.lerp(top, rnd.uniform(0.25, 0.8))
                    if gutted:
                        bot = bot.lerp(top, 0) + Vector((0, 0, 0))
                beam(rafters, bot, top, 0.1, 0.14)
        beam(rafters, ridge0 + n * 0.1, ridge0 + back * (0.3 if gutted else 0.85), 0.16, 0.2)
        for k in range(rnd.randint(1, 3)):  # floor beams fallen inside
            a = p0 + ud * rnd.uniform(0.5, W - 0.5) - n * rnd.uniform(1, D - 1)
            beam(rafters, a + Vector((0, 0, 0.1)), a + Vector((0, 0, rnd.uniform(1.0, 2.8))) + ud * rnd.uniform(-1.5, 1.5) - n * rnd.uniform(-1, 1), 0.22, 0.22)
    if len(rafters.verts):
        from_bm(name + "_Rafters", rafters, CHAR)
    else:
        rafters.free()
    if style == "cage":  # jettied timber upper storeys: oak frame, limewashed wattle panels
        pj = p0 + n * 0.45 + Vector((0, 0, 0))
        Mj = frame(pj, ud, n)
        uppers = [op for op in fronts if op[3] >= 3.0]
        facade(name + "_Panels", Mj, W, lambda u: gable_top(u, W, False) - 0.0, [op for op in uppers], 0.12, LIMEWASH, vbase=3.0, step=0.15, disp=0.008, seed=seed)
        bmT = bmesh.new()
        top = gable_top(0, W, False)
        beam(bmT, Vector((-0.1, 0.05, 3.0)), Vector((W + 0.1, 0.05, 3.0)), 0.26, 0.3, Mj)
        beam(bmT, Vector((-0.1, 0.05, 6.0)), Vector((W + 0.1, 0.05, 6.0)), 0.2, 0.22, Mj)
        for k in range(int(W / 0.55) + 1):
            u = min(W, k * 0.55)
            if any(op[0] - 0.05 < u < op[1] + 0.05 for op in uppers):
                continue
            beam(bmT, Vector((u, 0.06, 3.1)), Vector((u, 0.06, min(gable_top(u, W, False), E + gab))), 0.14, 0.12, Mj)
        for (ua, ub) in ((0.0, W * 0.25), (W, W * 0.75)):
            beam(bmT, Vector((ua, 0.07, 3.15)), Vector((ub, 0.07, 5.9)), 0.13, 0.11, Mj)
        for k in range(5):  # jetty brackets under the bressumer
            u = W * (k + 0.5) / 5
            beam(bmT, Vector((u, -0.45, 2.3)), Vector((u, 0.0, 2.9)), 0.12, 0.14, Mj)
        for op in uppers:
            beam(bmT, Vector((op[0] - 0.06, 0.08, op[3] + 0.06)), Vector((op[1] + 0.06, 0.08, op[3] + 0.06)), 0.12, 0.12, Mj)
            beam(bmT, Vector((op[0] - 0.06, 0.08, op[2] - 0.06)), Vector((op[1] + 0.06, 0.08, op[2] - 0.06)), 0.12, 0.12, Mj)
            if op[1] - op[0] > 0.8:
                beam(bmT, Vector(((op[0] + op[1]) / 2, 0.05, op[2])), Vector(((op[0] + op[1]) / 2, 0.05, op[3])), 0.08, 0.08, Mj)
            for kk in range(1, 5):  # lattice glazing bars
                uu = op[0] + (op[1] - op[0]) * kk / 5
                beam(bmT, Vector((uu, 0.02, op[2])), Vector((uu, 0.02, op[3])), 0.015, 0.015, Mj, bevel=0)
        beam(bmT, Vector((-0.1, 0.08, top)), Vector((W / 2, 0.08, E + gab + 0.1)), 0.22, 0.12, Mj)
        beam(bmT, Vector((W + 0.1, 0.08, top)), Vector((W / 2, 0.08, E + gab + 0.1)), 0.22, 0.12, Mj)
        from_bm(name + "_Timber", bmT, OAK_SCORCH if burnt else OAK)
    from_bm(name + "_Dressed", bmD, ASHLAR)
    return {"p0": p0, "ud": ud, "n": n, "W": W, "D": D, "E": E, "z0": z0, "fronts": fronts, "M": M, "state": state}


def tower_house(name, F, n, W, D, Hh, rnd):
    """A merchant's tower house on the square corner (after Lynch's Castle, Galway, and the King's Castle,
    Kilmallock): battered base, carved hood-moulded windows, an armorial plaque, a machicolation over the
    door, a corner bartizan, Irish stepped battlements."""
    n = Vector((n.x, n.y, 0)).normalized()
    ud = Vector((-n.y, n.x, 0))
    z0 = G(F.x, F.y) + 0.05
    p0 = Vector((F.x, F.y, z0)) - ud * (W / 2)
    thick = 1.1
    bmD = bmesh.new()
    corners = [(p0, ud, n, W), (p0 + ud * W, -n, ud, D), (p0 + ud * W - n * D, -ud, -n, W), (p0 - n * D, n, -ud, D)]
    for k, (pc, u_, n_, L) in enumerate(corners):
        M = frame(pc, u_, n_)
        ops = []
        if k == 0:
            ops.append((L / 2 - 0.6, L / 2 + 0.6, 0.0, 2.6, "pointed", "door"))
            for s, z in enumerate((4.0, 7.2, 10.4)):
                for cx in ((L * 0.28, L * 0.72) if s > 0 else (L * 0.2, L * 0.8)):
                    w = 1.2 if s > 0 else 0.5
                    ops.append((cx - w / 2, cx + w / 2, z, z + (1.6 if s > 0 else 1.0), "rect"))
        elif k in (1, 3):
            for s, z in enumerate((1.2, 4.2, 7.4, 10.6)):
                w = 0.35 if s == 0 else (0.5 if s < 2 else 1.1)
                ops.append((L / 2 - w / 2, L / 2 + w / 2, z, z + (0.9 if s < 2 else 1.5), "rect"))
        else:
            for z in (4.2, 10.6):
                ops.append((L / 2 - 0.3, L / 2 + 0.3, z, z + 1.0, "rect"))
        facade(f"{name}_W{k}", M, L, lambda u: Hh, ops, thick, TOWER_STONE, vbase=-1.5, step=0.2, seed=k * 31)
        surrounds(bmD, M, ops, thick, k * 7)
        quoins(bmD, M, 0.0, -0.8, Hh, thick, 1, k * 5)
        # string course and corbelled parapet
        add_box(bmD, (L / 2, 0.08, Hh - 0.1), (L + 0.5, 0.36, 0.2), M, bevel=0.02)
        for c in range(int(L / 0.75)):
            add_box(bmD, (0.4 + c * 0.75, 0.12, Hh - 0.45), (0.22, 0.28, 0.4), M, bevel=0.02)
        Mp = frame(pc + n_ * 0.18 + Vector((0, 0, 0)), u_, n_)
        facade(f"{name}_Par{k}", Mp, L, lambda u: Hh + 0.9, [], 0.5, TOWER_STONE, vbase=Hh, step=0.25, seed=k * 13)
        stepped_merlons(bmD, Mp, 0.0, L, Hh + 0.9, 0.5, k * 17)
        # battered base
        add_box(bmD, (L / 2, 0.2, -0.6), (L + 0.5, 0.5, 2.0), M, bevel=0.05)
        if k == 0:
            # armorial plaque between the first-floor windows: a shield, a helm, a mantling frame
            add_box(bmD, (L / 2, 0.05, 5.3), (1.0, 0.12, 1.3), M, bevel=0.03)
            add_box(bmD, (L / 2, 0.12, 5.25), (0.55, 0.1, 0.7), M, bevel=0.08)
            add_box(bmD, (L / 2, 0.12, 5.8), (0.3, 0.1, 0.25), M, bevel=0.06)
            # machicolation box over the door
            add_box(bmD, (L / 2, 0.55, Hh - 0.3), (1.8, 1.0, 1.4), M, bevel=0.03)
            for c in (-0.7, 0.0, 0.7):
                add_box(bmD, (L / 2 + c, 0.55, Hh - 1.2), (0.25, 0.9, 0.5), M, bevel=0.03)
            # carved gargoyle spouts at the parapet
            for c in (0.6, L - 0.6):
                beam(bmD, Vector((c, 0.1, Hh + 0.2)), Vector((c, 0.9, Hh + 0.25)), 0.2, 0.22, M)
    # corner bartizan on the street corner
    cpos = p0 + Vector((0, 0, Hh - 2.6))
    bt = lathe(name + "_Bartizan", [(0.0, -1.3), (0.35, -1.1), (0.75, -0.4), (0.95, 0.0), (0.95, 2.4), (1.05, 2.5), (1.05, 2.65), (0.0, 2.65)], 16, TOWER_STONE)
    bt.location = cpos + ud * 0.15 + n * 0.15
    from_bm(name + "_Dressed", bmD, ASHLAR)
    # roof: a steep slate roof behind the battlements, half burned
    a = p0 + Vector((0, 0, Hh + 0.2)) - n * 0.6 + ud * 0.6
    holes = lambda s, t: nz(s * 3, t * 3, 1.0, 9.0) > 0.18  # noqa: E731
    b = a + ud * (W - 1.2)
    dd = -n * (D - 1.2)
    r0, r1 = a + dd / 2 + Vector((0, 0, 3.2)), b + dd / 2 + Vector((0, 0, 3.2))
    roof_plane(name + "_Roof1", a, b, r1, r0, SLATE, holes, seed=3)
    roof_plane(name + "_Roof2", b + dd, a + dd, r0, r1, SLATE, None, seed=4)
    return p0, ud, n


def tholsel(name, F, n, W, D, E):
    """The tholsel (town hall) at the head of the square: an open arcade of pointed arches below where the
    market was weighed and tolled, the hall above, a bellcote on the gable. Its bell is down."""
    n = Vector((n.x, n.y, 0)).normalized()
    ud = Vector((-n.y, n.x, 0))
    z0 = G(F.x, F.y) + 0.25
    p0 = Vector((F.x, F.y, z0)) - ud * (W / 2)
    M = frame(p0, ud, n)
    thick = 0.8
    narch = 5
    bay = W / narch
    ops = []
    for k in range(narch):
        ops.append((k * bay + 0.55, (k + 1) * bay - 0.55, -0.1, 3.4, "pointed", "door"))
        cx = (k + 0.5) * bay
        ops.append((cx - 0.6, cx + 0.6, 5.0, 6.7, "rect"))
    gab = 4.2
    top = lambda u: E + max(0.0, gab * (1 - abs(u - W / 2) / 3.2)) if abs(u - W / 2) < 3.2 else E  # noqa: E731
    facade(name + "_Front", M, W, top, ops, thick, ASHLAR_TH, vbase=-1.6, step=0.15, seed=4)
    bmD = bmesh.new()
    surrounds(bmD, M, ops, thick, 11)
    add_box(bmD, (W / 2, 0.1, 4.3), (W + 0.4, 0.3, 0.22), M, bevel=0.02)
    add_box(bmD, (W / 2, 0.1, E + 0.05), (W + 0.4, 0.4, 0.2), M, bevel=0.02)
    for k in range(narch + 1):  # piers with plinths
        add_box(bmD, (k * bay, 0.12, 0.2), (1.35, thick + 0.4, 0.5), M, bevel=0.03)
    # bellcote: a pierced gable top with an empty bell opening
    bc = [(W / 2 - 0.5, W / 2 + 0.5, E + gab - 0.2, E + gab + 1.4, "pointed")]
    Mb = frame(p0 + ud * (W / 2 - 1.0) + n * 0.0, ud, n)
    facade(name + "_Bellcote", Mb, 2.0, lambda u: E + gab + 1.55 - abs(u - 1.0) * 0.9, [(0.5, 1.5, E + gab - 0.2, E + gab + 1.35, "pointed")], 0.6, ASHLAR_TH, vbase=E + gab - 1.4, step=0.1)
    del bc
    # back and ends
    facade(name + "_Back", frame(p0 + ud * W - n * D, -ud, -n), W, lambda u: E, [], thick, RUBBLE_BURNT, vbase=-2.0, step=0.3)
    for pc, u_, n_ in ((p0 - n * D, n, -ud), (p0 + ud * W, -n, ud)):
        facade(name + "_End", frame(pc, u_, n_), D, lambda u: E + 2.6 * (1 - abs(u - D / 2) / (D / 2)), [(D / 2 - 0.5, D / 2 + 0.5, 5.0, 6.6, "rect")], thick, ASHLAR_TH, vbase=-2.0, step=0.2)
    # arcade back wall (shop doors to the weigh-house) and an upper floor
    facade(name + "_ArcBack", frame(p0 + ud * W - n * 3.6, -ud, -n), W, lambda u: 4.2, [(k * bay + 1.1, k * bay + 2.2, 0.0, 2.3, "round", "door") for k in range(narch)], 0.5, RUBBLE, vbase=-1.0, step=0.15)
    bmF = bmesh.new()
    add_box(bmF, (W / 2, -1.8, 4.05), (W, 3.6, 0.3), M)
    from_bm(name + "_Floor", bmF, OAK_SCORCH)
    from_bm(name + "_Dressed", bmD, ASHLAR_TH)
    # roof, hipped at the ends, half fallen in
    a = p0 + Vector((0, 0, E)) + n * 0.25 - ud * 0.25
    b = a + ud * (W + 0.5)
    holes = lambda s, t: (nz(s * 4, t * 3, 1.0, 21.0) > 0.12) and 0.2 < s < 0.85  # noqa: E731
    roof_plane(name + "_Roof", a, b, b - n * (D / 2 + 0.25) + Vector((0, 0, 3.4)) - ud * 1.5, a - n * (D / 2 + 0.25) + Vector((0, 0, 3.4)) + ud * 1.5, SLATE, holes, sag=0.15)
    rf = bmesh.new()
    for k in range(int(W / 0.6)):
        s = (k + 0.5) / int(W / 0.6)
        if 0.2 < s < 0.85 and random.random() < 0.7:
            p = a.lerp(b, s)
            top = p - n * (D / 2 + 0.25) + Vector((0, 0, 3.4))
            beam(rf, p, p.lerp(top, random.uniform(0.4, 1.0)), 0.1, 0.14)
    from_bm(name + "_Rafters", rf, CHAR)
    return p0, ud, n, M


def market_cross(c):
    """After the Athenry market cross (15th c.): a stepped octagonal base, a socket stone, a slender
    chamfered shaft and a tabernacle head with niches (the Crucifixion one side, the Virgin the other)."""
    z = G(c.x, c.y)
    steps = [(2.3, 0.34), (1.85, 0.32), (1.4, 0.32), (0.95, 0.3)]
    zc = z - 0.25
    bm = bmesh.new()
    rs = random.Random(9)
    for k, (r, h) in enumerate(steps):
        hh = h + (0.25 if k == 0 else 0)
        rin = steps[k + 1][0] - 0.1 if k + 1 < len(steps) else 0.0
        for sgm in range(8):  # one worn block per side of the octagon, hairline joints between
            a0 = (sgm + 0.5) * math.pi / 4 + 0.006
            a1 = (sgm + 1.5) * math.pi / 4 - 0.006
            ring = [(r, a0), (r, a1), (rin, a1), (rin, a0)]
            bot = [bm.verts.new((c.x + rr_ * math.cos(a), c.y + rr_ * math.sin(a), zc)) for rr_, a in ring]
            dz = rs.uniform(-0.015, 0.015)
            top = [bm.verts.new((c.x + rr_ * math.cos(a), c.y + rr_ * math.sin(a), zc + hh + dz - (0.012 if j < 2 else 0))) for j, (rr_, a) in enumerate(ring)]
            bm.faces.new(list(reversed(bot)))
            bm.faces.new(top)
            for j in range(4):
                bm.faces.new((bot[j], bot[(j + 1) % 4], top[(j + 1) % 4], top[j]))
        zc += hh
    add_box(bm, (c.x, c.y, zc + 0.35), (0.85, 0.85, 0.7), bevel=0.08)
    zc += 0.7
    rr = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.2, radius2=0.16, depth=3.1)
    bmesh.ops.translate(bm, verts=rr["verts"], vec=(c.x, c.y, zc + 1.55))
    zc += 3.1
    add_box(bm, (c.x, c.y, zc + 0.1), (0.5, 0.5, 0.2), bevel=0.03)
    # tabernacle head: a little gabled house of stone with arched niches on each face
    add_box(bm, (c.x, c.y, zc + 0.55), (0.56, 0.44, 0.7), bevel=0.02)
    for a in range(4):
        R = Matrix.Translation((c.x, c.y, zc + 0.5)) @ Matrix.Rotation(a * math.pi / 2, 4, "Z")
        d = 0.28 if a % 2 == 0 else 0.22
        add_box(bm, (0, d, 0.0), (0.14, 0.04, 0.42), R, bevel=0.01)  # the figure in its niche
        add_box(bm, (0, d, 0.29), (0.34, 0.06, 0.06), R, bevel=0.01)  # niche hood
        if a == 0:
            add_box(bm, (0, d + 0.02, 0.08), (0.36, 0.04, 0.06), R, bevel=0.01)  # the arms of the rood
    roof = bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.42, radius2=0.0, depth=0.5)
    bmesh.ops.rotate(bm, verts=roof["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 4, 3, "Z"))
    bmesh.ops.scale(bm, verts=roof["verts"], vec=(1.0, 0.8, 1.0))
    bmesh.ops.translate(bm, verts=roof["verts"], vec=(c.x, c.y, zc + 1.15))
    add_box(bm, (c.x, c.y, zc + 1.48), (0.06, 0.06, 0.25))
    add_box(bm, (c.x, c.y, zc + 1.53), (0.2, 0.06, 0.06))
    o = from_bm("MarketCross", bm, ASHLAR)
    for p in o.data.polygons:
        p.use_smooth = False
    return zc


def crystal(bm, base, d, L, r, rnd, sides=6):
    d = d.normalized()
    q = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    ring0, ring1 = [], []
    tw = rnd.uniform(0, 1)
    for k in range(sides):
        a = 2 * math.pi * (k + tw) / sides
        rr = r * rnd.uniform(0.75, 1.15)
        ring0.append(bm.verts.new(base + q @ Vector((rr * math.cos(a), rr * math.sin(a), -0.5))))
        rr2 = rr * rnd.uniform(0.55, 0.9)
        ring1.append(bm.verts.new(base + q @ Vector((rr2 * math.cos(a), rr2 * math.sin(a), L * rnd.uniform(0.62, 0.8)))))
    tip = bm.verts.new(base + q @ Vector((rnd.uniform(-r, r) * 0.3, rnd.uniform(-r, r) * 0.3, L)))
    for k in range(sides):
        bm.faces.new((ring0[k], ring0[(k + 1) % sides], ring1[(k + 1) % sides], ring1[k]))
        bm.faces.new((ring1[k], ring1[(k + 1) % sides], tip))
    bm.faces.new(list(reversed(ring0)))


def star_glass():
    """The star-glass that grew where the star struck: a huge splayed burst of dark crystals behind the
    tholsel, the landmark of the act, and a creeping field of splinters breaking up through the square."""
    rnd = random.Random(77)
    bm = bmesh.new()
    zc = G(STAR.x, STAR.y) - 6
    for k in range(46):
        a = rnd.uniform(0, 2 * math.pi)
        tilt = rnd.uniform(0.05, 0.75) if k > 5 else rnd.uniform(0.0, 0.2)
        d = Vector((math.sin(tilt) * math.cos(a), math.sin(tilt) * math.sin(a) * 0.7, math.cos(tilt)))
        L = rnd.uniform(18, 58) * (1.0 - tilt * 0.5)
        crystal(bm, STAR + Vector((rnd.uniform(-5, 5), rnd.uniform(-5, 5), zc)), d, L, rnd.uniform(1.2, 3.6) * (L / 40), rnd)
    from_bm("StarGlass", bm, STARGLASS)
    for k in range(6):
        lt = bpy.data.lights.new(f"StarLight{k}", "AREA")
        lt.energy = 1600
        lt.size = 20
        lt.color = (0.62, 0.76, 1.0)
        o = obj(f"StarLight{k}", lt)
        o.visible_volume_scatter = False
        o.visible_camera = False
        o.visible_glossy = False
        a = -math.pi / 2 + (k - 2.5) * 0.35
        o.location = Vector((STAR.x + 30 * math.cos(a), SQ_Y1 + 14, G(0, SQ_Y1) + 26 + k * 2))
        o.rotation_euler = (Vector((CROSS.x, CROSS.y, 0)) - o.location).to_track_quat("-Z", "Y").to_euler()


def splinter_field(cx, cy, count, spread, rnd, scale=1.0):
    bm = bmesh.new()
    pts = []
    for k in range(count):
        x = cx + rnd.gauss(0, spread)
        y = cy + rnd.gauss(0, spread * 0.8)
        z = G(x, y) - 0.08
        n_ = rnd.randint(2, 6)
        for j in range(n_):
            a = rnd.uniform(0, 2 * math.pi)
            tilt = rnd.uniform(0.15, 0.9)
            d = Vector((math.sin(tilt) * math.cos(a), math.sin(tilt) * math.sin(a), math.cos(tilt)))
            L = rnd.uniform(0.25, 1.6) * scale
            crystal(bm, Vector((x, y, z)), d, L, L * rnd.uniform(0.08, 0.14), rnd)
        pts.append((x, y))
    from_bm("Splinters", bm, SPLINTER)
    return pts


def cathedral():
    """Distant: the roofless cathedral (after Kilmallock Collegiate Church and St Canice's) with its squat
    crossing tower, lancets, and the round tower with its conical cap."""
    c = CATH
    z = G(c.x, c.y)
    n = Vector((0, -1, 0))
    ud = Vector((1, 0, 0))
    p0 = Vector((c.x - 8, c.y, z))
    lanc = [(3.0, 4.2, 3.0, 11.0, "pointed"), (6.6, 9.4, 4.0, 13.5, "pointed"), (11.8, 13.0, 3.0, 11.0, "pointed")]
    facade("Cath_West", frame(p0, ud, n), 16.0, lambda u: 15 + 6 * (1 - abs(u - 8) / 8) - (1.6 * max(0, nz(u, 0, 0.8, 2.0)) if u > 10 else 0), lanc, 1.2, CATH_STONE, vbase=-2, step=0.3)
    for sx in (0.0, 16.0):
        facade("Cath_Nave", frame(p0 + ud * sx + Vector((0, 34, 0)) * 0 , Vector((0, 1, 0)) if sx == 0 else Vector((0, 1, 0)), Vector((-1, 0, 0)) if sx == 0 else Vector((1, 0, 0))), 30.0,
               lambda u: 13 - 3 * max(0.0, nz(u, sx, 0.3, 3.0)), [(3 + 5 * k, 4.2 + 5 * k, 4.0, 10.5, "pointed") for k in range(5)], 1.1, CATH_STONE, vbase=-2, step=0.4)
    tw = Vector((c.x + 8, c.y + 30, z))
    for k, (u_, n_) in enumerate(((Vector((1, 0, 0)), Vector((0, -1, 0))), (Vector((0, 1, 0)), Vector((1, 0, 0))), (Vector((-1, 0, 0)), Vector((0, 1, 0))), (Vector((0, -1, 0)), Vector((-1, 0, 0))))):
        pc = tw + {0: Vector((-4, -4, 0)), 1: Vector((4, -4, 0)), 2: Vector((4, 4, 0)), 3: Vector((-4, 4, 0))}[k]
        M = frame(pc, u_, n_)
        facade(f"Cath_Tower{k}", M, 8.0, lambda u: 27.0, [(3.2, 4.8, 21.0, 24.5, "pointed")], 1.2, CATH_STONE, vbase=-2, step=0.4)
        bm = bmesh.new()
        stepped_merlons(bm, M, 0, 8.0, 27.0, 1.2, k)
        from_bm(f"Cath_Bat{k}", bm, ASHLAR)
    rt = lathe("RoundTower", [(3.0, -2), (2.9, 4), (2.6, 24), (2.62, 25.5), (2.9, 25.6), (0.0, 31.5)], 24, CATH_STONE)
    rt.location = (c.x - 16, c.y + 8, z)


# ================================================================ the street and the square
rnd = random.Random(2)
houses = []
# west side of the street, fronts facing east, plots climbing north
y = -16.0
k = 0
while y < SQ_Y0 - 3:
    W = rnd.choice((5.2, 5.8, 6.4, 7.0, 4.6))
    st = rnd.choice(("roofed", "burnt", "gutted", "burnt"))
    style = "cage" if k in (2, 6) else "stone"
    E = rnd.choice((6.0, 6.2, 9.0)) if style == "stone" else 6.0
    h = house(f"W{k}", Vector((-STREET_X - rnd.uniform(0, 0.4), y + W / 2, 0)), Vector((1, 0, 0)), W, 11.0, E, rnd.uniform(3.0, 4.2), rnd,
              state=st, style=style, shop=rnd.random() < 0.6, crow=rnd.random() < 0.3)
    houses.append(h)
    y += W + 0.05
    k += 1
y = -16.0
k = 0
while y < SQ_Y0 - 9:
    W = rnd.choice((5.0, 5.6, 6.2, 6.8))
    st = rnd.choice(("roofed", "burnt", "gutted", "roofed"))
    style = "cage" if k == 3 else "stone"
    E = rnd.choice((6.0, 9.0, 6.4)) if style == "stone" else 6.0
    h = house(f"E{k}", Vector((STREET_X + rnd.uniform(0, 0.4), y + W / 2, 0)), Vector((-1, 0, 0)), W, 11.0, E, rnd.uniform(3.0, 4.2), rnd,
              state=st, style=style, shop=rnd.random() < 0.6, crow=rnd.random() < 0.3)
    houses.append(h)
    y += W + 0.05
    k += 1
# the merchant's tower house on the east corner of the square, its long side to the street
TH_F = Vector((STREET_X + 4.2, SQ_Y0 - 1.0, 0))
tower_house("TowerHouse", Vector((STREET_X + 4.0, SQ_Y0 - 8.2 + 4.0, 0)), Vector((-1, 0, 0)), 8.4, 8.0, 16.5, rnd)
# square: west row and east row, fronts on the square
y = SQ_Y0 - 3.0
k = 0
while y < SQ_Y1 - 2:
    W = rnd.choice((5.4, 6.0, 6.6, 7.2))
    if k == 2:  # the Butter Slip: a narrow covered passage stepping down between two houses
        SLIP_Y = y + 0.9
        y += 1.8
    st = ("burnt", "roofed", "gutted", "burnt", "roofed")[k % 5]
    h = house(f"SW{k}", Vector((-SQ_X - rnd.uniform(0, 0.5), y + W / 2, 0)), Vector((1, 0, 0)), W, 11.0, rnd.choice((6.2, 9.0, 9.2)), rnd.uniform(3.0, 4.0), rnd,
              state=st, style="cage" if k == 3 else "stone", shop=True, crow=k % 2 == 0)
    houses.append(h)
    y += W + 0.05
    k += 1
y = SQ_Y0 + 1.5
k = 0
while y < SQ_Y1 - 2:
    W = rnd.choice((5.4, 6.0, 6.6))
    st = ("gutted", "burnt", "roofed", "burnt")[k % 4]
    h = house(f"SE{k}", Vector((SQ_X + rnd.uniform(0, 0.5), y + W / 2, 0)), Vector((-1, 0, 0)), W, 11.0, rnd.choice((6.2, 9.0)), rnd.uniform(3.0, 4.0), rnd,
              state=st, style="stone", shop=True, crow=k % 2 == 1)
    houses.append(h)
    y += W + 0.05
    k += 1
# the square's south side, either side of the street mouth
for k, (x0, x1) in enumerate(((-SQ_X - 0.5, -STREET_X - 0.4),)):
    W = x1 - x0
    house("SS0", Vector(((x0 + x1) / 2, SQ_Y0 - 0.1, 0)), Vector((0, 1, 0)), W, 7.0, 9.0, 3.6, rnd, state="burnt", shop=True)
TH = tholsel("Tholsel", Vector((-1.0, SQ_Y1 + 0.2, 0)), Vector((0, -1, 0)), 17.0, 9.0, 8.6)
# houses climbing the hill behind the tholsel, and the lanes beyond: skyline only
for k in range(14):
    x = -40 + k * 6.2 + rnd.uniform(-1, 1)
    yy = SQ_Y1 + 14 + rnd.uniform(0, 12)
    if abs(x - STAR.x) < 8:
        continue
    house(f"Hill{k}", Vector((x, yy, 0)), Vector((0, -1, 0)), rnd.uniform(5, 7), 9.0, rnd.choice((6.2, 9.0)), 3.5, rnd,
          state=rnd.choice(("gutted", "burnt", "roofed")), chimney=rnd.random() < 0.5, crow=rnd.random() < 0.4)
cathedral()
star_glass()
CROSS_TOP = market_cross(CROSS)


def ground_patch(name, x0, x1, y0, y1, res, material, sink=0.0):
    bm = bmesh.new()
    nx, ny = int((x1 - x0) / res), int((y1 - y0) / res)
    vs = [[bm.verts.new((x0 + i * res, y0 + j * res, G(x0 + i * res, y0 + j * res) - sink)) for j in range(ny + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
    o = from_bm(name, bm, material, smooth=True)
    return o


FINE = [(-STREET_X - 0.2, STREET_X + 0.2, 7.0, 30.0)] if CAM == "street" else [(-4.0, 9.5, 38.0, 54.0)]
ground_patch("Ground", -70, 70, -30, 170, 0.5, COBBLES_FAR, sink=0.035)
for k, (x0, x1, y0, y1) in enumerate(FINE):
    ground_patch(f"GroundFine{k}", x0, x1, y0, y1, 0.035, COBBLES)

# ================================================================ PROPS (below)
# ---------------------------------------------------------------- prop meshes, built once and instanced
def uv_blob(bm, c, s, seed, rough=0.12, segs=10, rings=7, M=None):
    r = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    vs = r["verts"]
    for v in vs:
        d = noise.noise(v.co * 1.7 + Vector((seed, seed * 0.3, 0)))
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) * (1 + rough * d) + Vector(c)
    if M is not None:
        bmesh.ops.transform(bm, matrix=M, verts=vs)
    return vs


def base_mesh(name, build, material, smooth=True):
    bm = bmesh.new()
    build(bm)
    o = from_bm(name, bm, material, smooth=smooth)
    o.location = (0, 0, -500)
    return o.data


def _cask(bm):
    segs = 18
    prof = [(0.0, 0.0), (0.27, 0.0), (0.3, 0.1), (0.34, 0.4), (0.3, 0.7), (0.27, 0.8), (0.0, 0.8)]
    rings = []
    for r_, z in prof:
        rings.append([bm.verts.new((r_ * math.cos(2 * math.pi * k / segs), r_ * math.sin(2 * math.pi * k / segs), z)) for k in range(segs)])
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))


CASK = base_mesh("Cask", _cask, OAK_GREY)
HOOP = lathe("Hoop", [(0.305, 0.08), (0.315, 0.08), (0.315, 0.14), (0.305, 0.14)], 18, RUST, cap=False)
HOOP.location = (0, 0, -500)
HOOP2 = lathe("Hoop2", [(0.335, 0.33), (0.345, 0.33), (0.345, 0.39), (0.335, 0.39)], 18, RUST, cap=False)
HOOP2.location = (0, 0, -500)
SACK_M = base_mesh("Sack", lambda bm: uv_blob(bm, (0, 0, 0.28), (0.26, 0.22, 0.32), 3, 0.18), SACK)
SACK_FLAT = base_mesh("SackFlat", lambda bm: uv_blob(bm, (0, 0, 0.12), (0.4, 0.28, 0.14), 5, 0.2), SACK)
BASKET = lathe("Basket", [(0.0, 0.0), (0.2, 0.0), (0.26, 0.05), (0.3, 0.3), (0.28, 0.3), (0.24, 0.07), (0.0, 0.05)], 16, WICKER).data
CREEL = lathe("Creel", [(0.0, 0.0), (0.28, 0.0), (0.32, 0.05), (0.35, 0.42), (0.33, 0.42), (0.3, 0.07), (0.0, 0.05)], 14, WICKER).data
JUG = lathe("Jug", [(0.0, 0.0), (0.07, 0.0), (0.1, 0.06), (0.12, 0.16), (0.08, 0.27), (0.05, 0.31), (0.06, 0.34), (0.05, 0.34), (0.0, 0.3)], 14, POT).data
CROCK = lathe("Crock", [(0.0, 0.0), (0.12, 0.0), (0.16, 0.12), (0.14, 0.24), (0.12, 0.26), (0.13, 0.28), (0.0, 0.25)], 14, POT_RAW).data
BUCKET = lathe("Bucket", [(0.0, 0.0), (0.15, 0.0), (0.19, 0.32), (0.18, 0.32), (0.14, 0.02), (0.0, 0.02)], 14, OAK_GREY).data
CANDLE = lathe("Candle", [(0.0, 0.0), (0.025, 0.0), (0.024, 0.11), (0.012, 0.125), (0.0, 0.12)], 8, WAX).data
FLAMEM = base_mesh("Flame", lambda bm: uv_blob(bm, (0, 0, 0.145), (0.009, 0.009, 0.022), 1, 0.05, 6, 5), FLAME)
for nm in ("Cask", "Sack", "SackFlat", "Basket", "Creel", "Jug", "Crock", "Bucket", "Candle", "Flame"):
    bpy.data.objects[nm].location = (0, 0, -500)


def _veg(bm, r, n_, s_):
    rnd_ = random.Random(s_)
    for k in range(n_):
        a, rr = rnd_.uniform(0, 2 * math.pi), rnd_.uniform(0, 0.2)
        uv_blob(bm, (rr * math.cos(a), rr * math.sin(a), 0.2 + (0.2 - rr) * 0.5 + rnd_.uniform(0, 0.05)), (r, r, r * 0.9), k, 0.15, 6, 4)


TURNIPS = base_mesh("Turnips", lambda bm: _veg(bm, 0.05, 22, 1), TURNIP)
ONIONS = base_mesh("Onions", lambda bm: _veg(bm, 0.035, 34, 2), ONION)
APPLES = base_mesh("Apples", lambda bm: _veg(bm, 0.03, 40, 3), APPLE)
KALE = base_mesh("Kale", lambda bm: _veg(bm, 0.07, 9, 4), CABBAGE)


def _fish(bm):
    rnd_ = random.Random(8)
    for k in range(26):
        a, rr = rnd_.uniform(0, 2 * math.pi), rnd_.uniform(0, 0.22)
        R = Matrix.Translation((rr * math.cos(a), rr * math.sin(a), 0.33 + rnd_.uniform(0, 0.08))) @ Matrix.Rotation(rnd_.uniform(0, 6.3), 4, "Z") @ Matrix.Rotation(rnd_.uniform(-0.4, 0.4), 4, "X")
        uv_blob(bm, (0, 0, 0), (0.12, 0.025, 0.018), k, 0.05, 8, 4, R)


HERRING = base_mesh("Herring", _fish, FISH)


def _crow(bm):
    uv_blob(bm, (0, 0, 0.17), (0.17, 0.075, 0.085), 1, 0.05)  # body, tilted forward
    uv_blob(bm, (0.15, 0, 0.27), (0.06, 0.05, 0.055), 2, 0.03)  # head
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.018, radius2=0.0, depth=0.08)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0.23, 0, 0.26)) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Rotation(0.15, 4, "X"), verts=r["verts"])
    for side in (-1, 1):  # folded wings lying along the back, primaries crossing over the tail
        uv_blob(bm, (-0.03, side * 0.06, 0.2), (0.2, 0.025, 0.06), 3 + side, 0.04, M=Matrix.Rotation(-0.25, 4, "Y"))
    uv_blob(bm, (-0.24, 0, 0.13), (0.12, 0.05, 0.012), 6, 0.02, M=Matrix.Rotation(-0.35, 4, "Y"))  # tail
    for side in (-1, 1):
        beam(bm, Vector((0.0, side * 0.03, 0.1)), Vector((0.01, side * 0.03, 0.0)), 0.012, 0.012)


CROW = base_mesh("Crow", _crow, FEATHER)


def _rat(bm):
    uv_blob(bm, (0, 0, 0.045), (0.09, 0.04, 0.04), 1, 0.08)
    uv_blob(bm, (0.09, 0, 0.045), (0.05, 0.025, 0.024), 2, 0.05)
    pts = [Vector((-0.08 - 0.03 * k, 0.03 * math.sin(k * 0.6), 0.02 - 0.003 * k)) for k in range(9)]
    for a, b in zip(pts, pts[1:]):
        beam(bm, a, b, 0.008, 0.008, bevel=0)
    for side in (-1, 1):
        uv_blob(bm, (0.07, side * 0.02, 0.07), (0.012, 0.004, 0.014), 3, 0.0, 6, 4)


RAT = base_mesh("Rat", _rat, FUR)


def _grass(bm, seed, n_=26, hmax=0.35):
    rnd_ = random.Random(seed)
    for k in range(n_):
        a = rnd_.uniform(0, 2 * math.pi)
        r0 = rnd_.uniform(0, 0.06)
        base = Vector((r0 * math.cos(a), r0 * math.sin(a), 0))
        h = rnd_.uniform(0.3, 1.0) * hmax
        lean = Vector((math.cos(a), math.sin(a), 0)) * rnd_.uniform(0.05, 0.4) * h
        w = 0.006 + 0.004 * rnd_.random()
        side = Vector((-math.sin(a), math.cos(a), 0)) * w
        v1, v2 = bm.verts.new(base - side), bm.verts.new(base + side)
        mid = base + lean * 0.4 + Vector((0, 0, h * 0.55))
        v3, v4 = bm.verts.new(mid + side * 0.7), bm.verts.new(mid - side * 0.7)
        tip = bm.verts.new(base + lean * 1.2 + Vector((0, 0, h * 0.9)))
        bm.faces.new((v1, v2, v3, v4))
        bm.faces.new((v4, v3, tip))


GRASSM = simple_mat("WinterGrass", (0.13, 0.12, 0.06, 1), 0.75, bump=0.0, var=0.6)
GREENGRASS = simple_mat("GreenGrass", (0.05, 0.07, 0.025, 1), 0.7, bump=0.0, var=0.5)
GRASS = [base_mesh(f"Grass{k}", lambda bm, k=k: _grass(bm, k), GRASSM if k % 2 else GREENGRASS, smooth=False) for k in range(4)]


def _fern(bm, seed):
    rnd_ = random.Random(seed)
    for k in range(7):
        a = 2 * math.pi * k / 7 + rnd_.uniform(-0.2, 0.2)
        d = Vector((math.cos(a), math.sin(a), 0))
        L = rnd_.uniform(0.18, 0.3)
        side = Vector((-d.y, d.x, 0)) * 0.035
        p0 = Vector((0, 0, 0))
        p1 = d * L * 0.6 + Vector((0, 0, L * 0.35))
        p2 = d * L + Vector((0, 0, L * 0.05))
        vs = [bm.verts.new(p0), bm.verts.new(p1 + side), bm.verts.new(p2), bm.verts.new(p1 - side)]
        bm.faces.new(vs)


FERN = [base_mesh(f"Fern{k}", lambda bm, k=k: _fern(bm, k), GREENGRASS, smooth=False) for k in range(2)]


def stone_pile(name, cx, cy, r, count, seed, smin=0.08, smax=0.35, mat_=None):
    rnd_ = random.Random(seed)
    bm = bmesh.new()
    placed = []
    for k in range(count * 3):
        if len(placed) >= count:
            break
        a, rr = rnd_.uniform(0, 2 * math.pi), r * math.sqrt(rnd_.random())
        x, y = cx + rr * math.cos(a), cy + rr * math.sin(a)
        s = rnd_.uniform(smin, smax) * (1.0 - 0.5 * rr / r)
        if any((Vector((x, y)) - Vector((px, py))).length < (s + ps) * 0.8 for px, py, ps in placed):
            continue
        hpile = 0.6 * r * (1 - rr / r) ** 1.5
        stone_hull(bm, Vector((x, y, G(x, y) + hpile * 0.6 + s * 0.3)), s, seed * 100 + k, flat=rnd_.uniform(0.5, 0.9),
                   M=None)
        placed.append((x, y, s))
    o = from_bm(name, bm, mat_ or LOOSE)
    return o


LOOSE = ashlar_mat("LooseStone", (0.24, 0.23, 0.21, 1), soot=0.5)


def door_leaf(bm, w, h, arch=False):
    k = 0
    u = -w / 2
    while u < w / 2 - 0.01:
        pw = min(0.18, w / 2 - u)
        hh = h if not arch else h - 0.25 * (abs(u + pw / 2) / (w / 2)) ** 2
        add_box(bm, (u + pw / 2, 0, hh / 2), (pw - 0.008, 0.05, hh), bevel=0.004)
        u += pw
        k += 1


def door_iron(bm, w, h):
    for z in (0.35, h - 0.45):
        add_box(bm, (0, 0.03, z), (w * 0.95, 0.012, 0.05))


# ---------------------------------------------------------------- dressing the house fronts
SHUTTER_COLS = [OAK_GREY, OAK_GREY, wood_mat("RedShutter", (0.08, 0.02, 0.015, 1), (0.25, 0.07, 0.04, 1)),
                wood_mat("BlueShutter", (0.02, 0.03, 0.06, 1), (0.08, 0.11, 0.17, 1)), wood_mat("OchreShutter", (0.1, 0.07, 0.03, 1), (0.32, 0.22, 0.09, 1))]
rnd = random.Random(31)
shut_bm = {id(m): bmesh.new() for m in SHUTTER_COLS}
doors_bm = bmesh.new()
iron_bm = bmesh.new()
char_bm = bmesh.new()
oak_bm = bmesh.new()
signs = []
for hk, h in enumerate(houses):
    M, W, burnt, gutted = h["M"], h["W"], h["state"] != "roofed", h["state"] == "gutted"
    for op in h["fronts"]:
        u0, u1, v0, v1, kind = op[:5]
        role = op[5] if len(op) > 5 else "window"
        w = u1 - u0
        if role == "window" and not gutted and rnd.random() < 0.8:
            sb = shut_bm[id(rnd.choice(SHUTTER_COLS))]
            for side in (-1, 1):
                ang = rnd.choice((0.0, 0.3, 1.2, 1.6, 2.2)) * side
                hx = (u0 if side < 0 else u1)
                R = M @ Matrix.Translation((hx, 0.04, v0)) @ Matrix.Rotation(-ang, 4, "Z")
                sw = w / 2 if w > 0.8 else w
                if w <= 0.8 and side > 0:
                    continue
                add_box(sb, (-side * sw / 2, 0.0, (v1 - v0) / 2), (sw - 0.01, 0.035, v1 - v0 - 0.02), R, bevel=0.004)
                add_box(sb, (-side * sw / 2, 0.025, (v1 - v0) * 0.3), (sw * 0.9, 0.02, 0.06), R)
                add_box(sb, (-side * sw / 2, 0.025, (v1 - v0) * 0.75), (sw * 0.9, 0.02, 0.06), R)
        if role == "door":
            if gutted or (burnt and rnd.random() < 0.5):
                # burned door frame and a fallen leaf
                if rnd.random() < 0.6:
                    p = M @ Vector(((u0 + u1) / 2, 1.2, 0))
                    R = Matrix.Translation((p.x, p.y, G(p.x, p.y) + 0.04)) @ Matrix.Rotation(math.pi / 2 - 0.08, 4, "X") @ Matrix.Rotation(rnd.uniform(-0.5, 0.5), 4, "Y")
                    bb = bmesh.new()
                    door_leaf(bb, min(w, 1.1), 2.0)
                    bmesh.ops.transform(bb, matrix=R, verts=bb.verts)
                    me = bpy.data.meshes.new("tmp")
                    bb.to_mesh(me)
                    bb.free()
                    char_bm.from_mesh(me)
                    bpy.data.meshes.remove(me)
            elif w < 1.3:
                ang = rnd.choice((0.0, 0.0, 0.6, 1.4))
                R = M @ Matrix.Translation((u0 + 0.04, -0.25, 0.0)) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Translation((w / 2 - 0.04, 0, 0))
                bb = bmesh.new()
                door_leaf(bb, w - 0.05, v1 - 0.05 if kind == "rect" else v1 - 0.1, arch=kind != "rect")
                door_iron(bb, w - 0.05, v1 - 0.3)
                bmesh.ops.transform(bb, matrix=R, verts=bb.verts)
                me = bpy.data.meshes.new("tmp")
                bb.to_mesh(me)
                bb.free()
                doors_bm.from_mesh(me)
                bpy.data.meshes.remove(me)
            else:
                # shop arch: a lowered stall board on brackets, a pentice of boards over it, goods on the board
                sbw = w - 0.2
                c = (u0 + u1) / 2
                add_box(oak_bm, (c, 0.35, 0.85), (sbw, 0.7, 0.06), M, bevel=0.005)
                for s in (-1, 1):
                    beam(oak_bm, Vector((c + s * sbw * 0.4, 0.02, 0.3)), Vector((c + s * sbw * 0.4, 0.6, 0.83)), 0.05, 0.05, M)
                if not burnt or rnd.random() < 0.5:
                    for kk in range(int((w + 0.8) / 0.22)):
                        uu = u0 - 0.4 + kk * 0.22
                        beam(oak_bm if not burnt else char_bm, Vector((uu, -0.05, v1 + 0.55)), Vector((uu + rnd.uniform(-0.02, 0.02), 1.05, v1 + 0.1 + rnd.uniform(-0.04, 0.04))), 0.2, 0.025, M)
                    for s in (-1, 1):
                        beam(oak_bm, Vector((c + s * (w / 2 + 0.3), 0.0, v1 - 0.4)), Vector((c + s * (w / 2 + 0.3), 0.95, v1 + 0.1)), 0.07, 0.07, M)
                goods = rnd.choice((CROCK, JUG, BASKET, TURNIPS, ONIONS, APPLES))
                for kk in range(rnd.randint(1, 4)):
                    p = M @ Vector((c + rnd.uniform(-sbw / 2.4, sbw / 2.4), 0.35 + rnd.uniform(-0.15, 0.15), 0.88))
                    gd = goods if kk else rnd.choice((CROCK, JUG, BASKET))
                    o = inst("Goods", gd, p, (0, 0, rnd.uniform(0, 6.3)), rnd.uniform(0.85, 1.1))
                    if gd in (TURNIPS, ONIONS, APPLES):
                        o.location.z -= 0.18
                        inst("Goods", BASKET, p, (0, 0, 0), 1.0)
                if rnd.random() < 0.5:  # spilled on the street
                    for kk in range(rnd.randint(3, 9)):
                        p = M @ Vector((c + rnd.uniform(-1.2, 1.2), rnd.uniform(0.6, 2.2), 0))
                        o = inst("Spill", rnd.choice((CROCK, JUG, BUCKET)), (p.x, p.y, G(p.x, p.y) - 0.01), (rnd.choice((0, 1.57, 1.4)), 0, rnd.uniform(0, 6.3)), rnd.uniform(0.8, 1.1))
    # a hanging trade sign on an iron bracket over the street
    if rnd.random() < 0.45 and W > 4.5:
        su = rnd.uniform(0.8, W - 0.8)
        b0 = M @ Vector((su, 0.0, 3.6))
        b1 = M @ Vector((su, 1.15, 3.6))
        beam(iron_bm, b0, b1, 0.03, 0.04)
        beam(iron_bm, M @ Vector((su, 0.0, 3.1)), M @ Vector((su, 0.8, 3.58)), 0.025, 0.025)
        signs.append((M, su))
    # grass, ferns and moss at the wall foot, ferns in the wall face
    for kk in range(int(W / 0.35)):
        if rnd.random() < 0.45:
            continue
        p = M @ Vector((rnd.uniform(0, W), rnd.uniform(0.02, 0.18), 0))
        inst("WallGrass", rnd.choice(GRASS), (p.x, p.y, G(p.x, p.y) - 0.02), (0, 0, rnd.uniform(0, 6.3)), rnd.uniform(0.6, 1.3))
    for kk in range(rnd.randint(0, 4)):
        p = M @ Vector((rnd.uniform(0.3, W - 0.3), 0.05, rnd.uniform(0.6, 5.5)))
        inst("WallFern", rnd.choice(FERN), p, (math.pi / 2 - 0.5, 0, math.atan2(h["n"].y, h["n"].x) - math.pi / 2), rnd.uniform(0.8, 1.5))
    if gutted:  # spill of rubble and charred timber out of the shell
        p = M @ Vector((rnd.uniform(1, W - 1), 0.9, 0))
        stone_pile(f"Rubble{hk}", p.x, p.y, rnd.uniform(1.0, 1.9), 55, hk + 900)
        for kk in range(rnd.randint(1, 3)):
            a = M @ Vector((rnd.uniform(0.5, W - 0.5), rnd.uniform(-0.5, 0.5), 0))
            b = a + Vector((rnd.uniform(-2.0, 2.0), rnd.uniform(-2.0, 2.0), 0))
            beam(char_bm, Vector((a.x, a.y, G(a.x, a.y) + rnd.uniform(0.3, 1.4))), Vector((b.x, b.y, G(b.x, b.y) + 0.1)), 0.2, 0.2)
    if burnt:  # broken slates in the street under a burned roof
        sl = bmesh.new()
        for kk in range(rnd.randint(15, 40)):
            p = M @ Vector((rnd.uniform(0, W), rnd.uniform(0.1, 2.8), 0))
            R = Matrix.Translation((p.x, p.y, G(p.x, p.y) + 0.015)) @ Matrix.Rotation(rnd.uniform(0, 6.3), 4, "Z") @ Matrix.Rotation(rnd.uniform(-0.3, 0.3), 4, "X")
            add_box(sl, (0, 0, 0), (rnd.uniform(0.12, 0.3), rnd.uniform(0.1, 0.2), 0.012), R)
        from_bm(f"Slates{hk}", sl, SLATE)
for m_, bmx in zip(SHUTTER_COLS, shut_bm.values()):
    from_bm("Shutters_" + m_.name, bmx, m_)
from_bm("Doors", doors_bm, OAK)
SIGN_COLS = [MADDER, WOAD, SAFFRON, LINEN, LICHEN_CL]
for k, (M, su) in enumerate(signs):
    bb = bmesh.new()
    add_box(bb, (0, 0, -0.35), (0.04, 0.62, 0.5), bevel=0.01)
    o = from_bm(f"Sign{k}", bb, OAK_GREY)
    p = M @ Vector((su, 0.75, 3.55))
    o.location = p
    o.rotation_euler = (rnd.uniform(-0.1, 0.1), 0, math.atan2(M[1][1], M[0][1]) - math.pi / 2 + rnd.uniform(-0.15, 0.15))
    bb = bmesh.new()
    rr_ = bmesh.ops.create_circle(bb, cap_ends=True, segments=12, radius=0.15)
    bmesh.ops.rotate(bb, verts=rr_["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
    bmesh.ops.translate(bb, verts=rr_["verts"], vec=(0.025, 0, -0.35))
    e = from_bm(f"SignMark{k}", bb, SIGN_COLS[k % len(SIGN_COLS)])
    e.parent = o


# ---------------------------------------------------------------- the square and the street
def cloth_sheet(name, corners, res, material, sag=0.12, tear=0.0, seed=0, hang=0.0):
    """A sheet between four corners (a, b front; d, c back), sagging, optionally torn and with a hanging front valance."""
    a, b, c, d = corners
    bm = bmesh.new()
    nx, ny = max(2, int((b - a).length / res)), max(2, int((d - a).length / res))
    nh = int(hang / res) if hang else 0
    vs = []
    for i in range(nx + 1):
        row = []
        s = i / nx
        for j in range(-nh, ny + 1):
            if j >= 0:
                t = j / ny
                p = a.lerp(b, s).lerp(d.lerp(c, s), t)
                p.z -= sag * math.sin(math.pi * s) * (0.4 + 0.6 * math.sin(math.pi * t))
            else:
                p = a.lerp(b, s) + Vector((0, 0, j * res))
                p += (a - d).normalized() * 0.02 * -j
            p += Vector((0, 0, 0.03 * noise.noise(Vector((s * 5 + seed, j * 0.3, seed)))))
            row.append(bm.verts.new(p))
        vs.append(row)
    for i in range(nx):
        for j in range(len(vs[0]) - 1):
            edge_ = min(j, len(vs[0]) - 2 - j)
            if tear and edge_ < 3 and noise.noise(Vector((i * 0.45 + seed, j * 0.6, 0.5))) > 0.55 - tear * (3 - edge_):
                continue
            bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    o = from_bm(name, bm, material, smooth=True)
    o.modifiers.new("S", "SOLIDIFY").thickness = 0.008
    return o


def stall(name, x, y, ang, rnd_, smashed=False, cloth=None):
    """A market stall: trestle board on legs, four posts, a canvas awning, goods."""
    bm = bmesh.new()
    R = Matrix.Translation((x, y, G(x, y))) @ Matrix.Rotation(ang, 4, "Z")
    W, D = rnd_.uniform(2.2, 2.8), rnd_.uniform(1.0, 1.3)
    tilt = Matrix.Rotation(rnd_.uniform(0.35, 0.8), 4, "Y") if smashed else Matrix.Identity(4)
    T = R @ (Matrix.Translation((0, 0, 0.1)) @ tilt if smashed else Matrix.Identity(4))
    for k in range(5):
        add_box(bm, (-W / 2 + (k + 0.5) * W / 5, 0, 0.86), (W / 5 - 0.01, D, 0.045), T, bevel=0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            if smashed and sx > 0:
                continue
            add_box(bm, (sx * (W / 2 - 0.15), sy * (D / 2 - 0.12), 0.42), (0.06, 0.06, 0.84), T, bevel=0.005)
    posts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            ph = 2.35 if sy < 0 else 2.0
            if smashed and sx > 0 and sy < 0:
                p0, p1 = Vector((sx * W / 2, sy * (D / 2 + 0.3), 0.05)), Vector((sx * W / 2 + 0.4, sy * (D / 2 + 0.3) - 2.0, 0.15))
                beam(bm, p0, p1, 0.07, 0.07, R)
                continue
            beam(bm, Vector((sx * W / 2, sy * (D / 2 + 0.3), 0)), Vector((sx * W / 2, sy * (D / 2 + 0.3), ph)), 0.075, 0.075, R)
            posts.append(R @ Vector((sx * W / 2, sy * (D / 2 + 0.3), ph)))
    beam(bm, Vector((-W / 2, -(D / 2 + 0.3), 2.35)), Vector((W / 2, -(D / 2 + 0.3), 2.35)), 0.06, 0.06, R)
    from_bm(name, bm, OAK_GREY)
    if len(posts) == 4 and cloth is not None:
        # posts order: (-,-), (-,+), (+,-), (+,+) -> front pair (sy<0) is lower edge towards customers
        a, d, b, c = posts[0], posts[1], posts[2], posts[3]
        cloth_sheet(name + "_Awning", (a + Vector((0, 0, 0.02)), b + Vector((0, 0, 0.02)), c, d), 0.08, cloth, sag=0.15, tear=rnd_.uniform(0.0, 0.25), seed=rnd_.uniform(0, 50), hang=0.3)
    elif cloth is not None and False:  # the awning is down, dragged over the board and the street
        p = R @ Vector((0.5, -0.6, 0.0))
        q = R @ Vector((2.4, -1.6, 0.0))
        cloth_sheet(name + "_Down", (Vector((p.x, p.y, G(p.x, p.y) + 0.9)), Vector((q.x, q.y, G(q.x, q.y) + 0.06)), Vector((q.x, q.y, G(q.x, q.y) + 0.04)) + (R.to_3x3() @ Vector((0, 1.5, 0))),
                                             Vector((p.x, p.y, G(p.x, p.y) + 0.88)) + (R.to_3x3() @ Vector((0, 1.3, 0)))), 0.08, cloth, sag=-0.05, tear=0.15, seed=rnd_.uniform(0, 50))
    # goods on and under the board
    top = 0.89
    for k in range(rnd_.randint(3, 7)):
        g = rnd_.choice((BASKET, CREEL, CROCK, JUG, TURNIPS, ONIONS, APPLES, KALE, HERRING))
        lp = Vector((rnd_.uniform(-W / 2 + 0.3, W / 2 - 0.3), rnd_.uniform(-D / 3, D / 3), top))
        if smashed:
            lp = Vector((rnd_.uniform(-W, W), rnd_.uniform(-2.2, 0.5), 0.0))
        p = R @ lp
        z = p.z if not smashed else G(p.x, p.y)
        rot = (0, 0, rnd_.uniform(0, 6.3)) if not smashed else (rnd_.choice((0, 1.5)), 0, rnd_.uniform(0, 6.3))
        if g in (TURNIPS, ONIONS, APPLES, KALE):
            if not smashed:
                inst("Goods", BASKET, (p.x, p.y, z), rot, 1.0)
                inst("Goods", g, (p.x, p.y, z - 0.18), rot, 1.0)
            else:
                for j in range(10):
                    q = p + Vector((rnd_.gauss(0, 0.4), rnd_.gauss(0, 0.4), 0))
                    inst("Loose", g, (q.x, q.y, G(q.x, q.y) - 0.2), (0, 0, rnd_.uniform(0, 6.3)), 0.3)
        elif g == HERRING:
            inst("Goods", CREEL, (p.x, p.y, z), rot, 1.0)
            inst("Goods", HERRING, (p.x, p.y, z - 0.05), rot, 1.0)
        else:
            inst("Goods", g, (p.x, p.y, z), rot, rnd_.uniform(0.9, 1.15))
    for k in range(rnd_.randint(1, 3)):
        p = R @ Vector((rnd_.uniform(-W / 2, W / 2), rnd_.uniform(-0.2, D / 2 + 0.5), 0))
        inst("Under", rnd_.choice((SACK_M, CASK, SACK_FLAT, CREEL)), (p.x, p.y, G(p.x, p.y) - 0.02), (0, 0, rnd_.uniform(0, 6.3)), rnd_.uniform(0.85, 1.1))


def cask(x, y, rot=(0, 0, 0), s=1.0):
    z = G(x, y)
    if abs(rot[0]) > 1.0:
        z += 0.3 * s
    for d in (CASK, HOOP.data, HOOP2.data):
        inst("Cask", d, (x, y, z - 0.01), rot, s)


def shroud(x, y, ang, L=1.75, seed=0, child=False):
    """A shrouded body laid on a door used as a bier."""
    s = 0.62 if child else 1.0
    R = Matrix.Translation((x, y, G(x, y))) @ Matrix.Rotation(ang, 4, "Z")
    bb = bmesh.new()
    door_leaf(bb, 0.75 * s + 0.2, L * s + 0.3)
    bmesh.ops.transform(bb, matrix=R @ Matrix.Translation((0, (L * s + 0.3) / 2, 0.03)) @ Matrix.Rotation(math.pi / 2, 4, "X"), verts=bb.verts)
    from_bm("Bier", bb, OAK_GREY)
    def body(x, y):  # height of the body under the sheet: head, shoulders, chest, hips, legs, feet
        h = 0.0
        for (bx, by, rx, ry, rz) in ((0, 0.78, 0.1, 0.12, 0.17), (0, 0.45, 0.24, 0.16, 0.15), (0, 0.15, 0.2, 0.25, 0.14), (0, -0.2, 0.19, 0.2, 0.13),
                                     (-0.09, -0.55, 0.09, 0.3, 0.1), (0.09, -0.55, 0.09, 0.3, 0.1), (-0.08, -0.85, 0.06, 0.06, 0.15), (0.08, -0.85, 0.06, 0.06, 0.15)):
            d = ((x - bx * s) / (rx * s)) ** 2 + ((y - by * L * s / 1.75) / (ry * s)) ** 2
            if d < 1:
                h = max(h, rz * s * math.sqrt(1 - d))
        return h
    bb = bmesh.new()
    res, X, Y = 0.025, 0.5 * s + 0.12, L * s / 2 + 0.18
    nx, ny = int(2 * X / res), int(2 * Y / res)
    hts = [[body(-X + i * res, -Y + j * res) for j in range(ny + 1)] for i in range(nx + 1)]
    for _ in range(3):  # relax so the sheet drapes between the high points instead of shrink-wrapping
        hts = [[max(hts[i][j], 0.25 * sum(hts[min(max(i + di, 0), nx)][min(max(j + dj, 0), ny)] for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1))) - 0.004) for j in range(ny + 1)] for i in range(nx + 1)]
    vs = []
    for i in range(nx + 1):
        row = []
        for j in range(ny + 1):
            x, y = -X + i * res, -Y + j * res
            over = max(0.0, abs(x) - (0.375 * s + 0.1), abs(y) - ((L * s + 0.3) / 2))
            z = 0.06 + hts[i][j] - over * 2.2 + 0.006 * noise.noise(Vector((x * 9 + seed, y * 9, 0)))
            row.append(bb.verts.new((x, y + 0.15, max(z, -0.02))))
        vs.append(row)
    for i in range(nx):
        for j in range(ny):
            bb.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
    bmesh.ops.transform(bb, matrix=R, verts=bb.verts)
    o = from_bm("Shroud", bb, SHROUD, smooth=True)
    o.modifiers.new("S", "SOLIDIFY").thickness = 0.006


def fire_volume(name, loc, size, strength=14.0, smoke=0.0):
    """A volumetric flame (no cone meshes): noisy emission in a tapering envelope, blackbody colour."""
    bm = bmesh.new()
    add_box(bm, (0, 0, 0), (size, size, size * 2.0))
    o = from_bm(name, bm)
    o.location = loc + Vector((0, 0, size * 0.9))
    m, n, l = mat(name + "Mat")
    n.remove(n["Principled BSDF"])
    vp = n.new("ShaderNodeVolumePrincipled")
    tc = n.new("ShaderNodeTexCoord")
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sp.inputs[0])
    zt = mrange(n, l, sp.outputs["Z"], -1.0, 1.0)  # 0 at the base, 1 at the top
    cxy = n.new("ShaderNodeCombineXYZ")
    l.new(sp.outputs["X"], cxy.inputs["X"])
    l.new(sp.outputs["Y"], cxy.inputs["Y"])
    rad = n.new("ShaderNodeVectorMath")
    rad.operation = "LENGTH"
    l.new(cxy.outputs[0], rad.inputs[0])
    width = math_(n, l, "SUBTRACT", 1.0, math_(n, l, "MULTIPLY", zt, 0.85))
    env = mrange(n, l, math_(n, l, "DIVIDE", rad.outputs["Value"], width), 1.0, 0.1)
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.6, 2.6, 1.3)
    mp.inputs["Location"].default_value = (random.uniform(0, 9), 0, 0)
    l.new(tc.outputs["Object"], mp.inputs[0])
    nz_ = node(n, "ShaderNodeTexNoise", Scale=2.2, Detail=6.0, Roughness=0.6, Distortion=0.6)
    l.new(mp.outputs[0], nz_.inputs["Vector"])
    f = math_(n, l, "MULTIPLY", env, math_(n, l, "MULTIPLY", nz_.outputs["Fac"], 1.9))
    f = mrange(n, l, f, 0.42, 0.9)
    f = math_(n, l, "POWER", f, 1.6)
    l.new(math_(n, l, "MULTIPLY", f, strength), vp.inputs["Blackbody Intensity"])
    vp.inputs["Temperature"].default_value = 1350.0
    if smoke:
        sd = math_(n, l, "MULTIPLY", mrange(n, l, zt, 0.4, 1.0, 0.0, smoke), env)
        l.new(sd, vp.inputs["Density"])
        vp.inputs["Color"].default_value = (0.05, 0.045, 0.04, 1)
    else:
        vp.inputs["Density"].default_value = 0.0
    l.new(vp.outputs[0], n["Material Output"].inputs["Volume"])
    o.data.materials.append(m)
    o.visible_shadow = False
    lt = bpy.data.lights.new(name + "Light", "POINT")
    lt.energy = 900 * size * size * (strength / 14.0)
    lt.color = (1.0, 0.46, 0.16)
    lt.shadow_soft_size = size * 0.4
    lo = obj(name + "Light", lt)
    lo.location = loc + Vector((0, 0, size * 0.6))
    return o


def smoke_column(x, y, z, r, hgt, density, lean=(0.25, 0.1), name="Smoke", glow=0.0, spread=1.8):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=r, radius2=r * spread, depth=hgt)
    o = from_bm(name, bm)
    o.location = (x + lean[0] * hgt * 0.5, y + lean[1] * hgt * 0.5, z + hgt / 2)
    o.rotation_euler = (-math.atan(lean[1]), math.atan(lean[0]), 0)
    m, n, l = mat(name + "Mat")
    n.remove(n["Principled BSDF"])
    vp = n.new("ShaderNodeVolumePrincipled")
    vp.inputs["Color"].default_value = (0.07, 0.065, 0.06, 1)
    tc = n.new("ShaderNodeTexCoord")
    tx = node(n, "ShaderNodeTexNoise", Scale=1.1, Detail=8.0, Roughness=0.62, Distortion=0.9)
    l.new(tc.outputs["Object"], tx.inputs["Vector"])
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sp.inputs[0])
    cxy = n.new("ShaderNodeCombineXYZ")
    l.new(sp.outputs["X"], cxy.inputs["X"])
    l.new(sp.outputs["Y"], cxy.inputs["Y"])
    rad = n.new("ShaderNodeVectorMath")
    rad.operation = "LENGTH"
    l.new(cxy.outputs[0], rad.inputs[0])
    wob = math_(n, l, "MULTIPLY_ADD", tx.outputs["Fac"], 1.6, rad.outputs["Value"])
    edge = mrange(n, l, wob, 1.7, 0.9)
    d = math_(n, l, "MULTIPLY", edge, mrange(n, l, tx.outputs["Fac"], 0.47, 0.75, 0.0, density))
    l.new(d, vp.inputs["Density"])
    if glow:  # underlit by the fire: strong orange-red at the base, fading up the column
        vp.inputs["Emission Color"].default_value = (1.0, 0.3, 0.08, 1)
        low = math_(n, l, "POWER", mrange(n, l, sp.outputs["Z"], -1.0, -0.55, 1.0, 0.0), 2.0)
        l.new(math_(n, l, "MULTIPLY", math_(n, l, "MULTIPLY", low, d), glow), vp.inputs["Emission Strength"])
    l.new(vp.outputs[0], n["Material Output"].inputs["Volume"])
    o.data.materials.append(m)
    o.visible_shadow = False
    return o


rnd = random.Random(55)
# Stalls round the square; the Dullahan's coach line runs diagonally across it and smashed what it hit
DUL_A, DUL_B = Vector((-9.0, 37.0)), Vector((10.0, 59.0))
stall_spots = [(-9.6, 40.5, math.pi / 2, MADDER), (-9.8, 46.0, math.pi / 2, UNDYED), (-9.4, 55.5, math.pi / 2, SAFFRON),
               (9.6, 44.0, -math.pi / 2, WOAD), (9.8, 51.0, -math.pi / 2, LINEN), (-5.0, 58.0, 0.0, LICHEN_CL),
               (6.0, 57.5, 0.1, MADDER), (-1.6, 42.0, 2.2, None), (3.8, 52.0, 2.5, None), (2.6, 24.0, -math.pi / 2, UNDYED), (-3.0, 15.5, math.pi / 2, SAFFRON)]
for k, (x, y, a, cl) in enumerate(stall_spots):
    stall(f"Stall{k}", x, y, a, rnd, smashed=cl is None, cloth=cl if cl is not None else rnd.choice((MADDER, WOAD, SAFFRON)))
# the coach's ruts and gouges through the cobbles, scattered setts thrown out of them
rut = bmesh.new()
dvec = (DUL_B - DUL_A)
side_v = Vector((-dvec.y, dvec.x)).normalized()
for k in range(160):
    t = k / 160
    for s in (-0.75, 0.75):
        p = DUL_A.lerp(DUL_B, t) + side_v * (s + 0.04 * math.sin(t * 17))
        q = DUL_A.lerp(DUL_B, t + 1 / 160) + side_v * (s + 0.04 * math.sin((t + 1 / 160) * 17))
        if nz(p.x, p.y, 0.4, 3.0) < -0.35:
            continue
        beam(rut, Vector((p.x, p.y, G(p.x, p.y) + 0.004)), Vector((q.x, q.y, G(q.x, q.y) + 0.004)), 0.11, 0.006, bevel=0)
RUTMUD = simple_mat("RutMud", (0.03, 0.025, 0.02, 1), 0.25, bump=0.6, bscale=25, var=0.4)
from_bm("CoachRuts", rut, RUTMUD)
sett = bmesh.new()
for k in range(140):
    t = rnd.random()
    p = DUL_A.lerp(DUL_B, t) + side_v * rnd.choice((-1, 1)) * rnd.uniform(0.9, 2.6)
    stone_hull(sett, Vector((p.x, p.y, G(p.x, p.y) + 0.04)), rnd.uniform(0.05, 0.09), k, flat=0.7)
from_bm("ThrownSetts", sett, LOOSE)

# casks, sacks and crates piled at the shop fronts and on the street
for k in range(34):
    side = rnd.choice((-1, 1))
    if rnd.random() < 0.6:
        x, y = side * rnd.uniform(STREET_X - 1.3, STREET_X - 0.4), rnd.uniform(9, SQ_Y0 - 2)
    else:
        x, y = side * rnd.uniform(SQ_X - 2.0, SQ_X - 0.6), rnd.uniform(SQ_Y0 + 1, SQ_Y1 - 2)
    r_ = rnd.random()
    if r_ < 0.4:
        cask(x, y, (0, 0, rnd.uniform(0, 6.3)) if rnd.random() < 0.7 else (math.pi / 2, 0, rnd.uniform(0, 6.3)), rnd.uniform(0.9, 1.1))
    elif r_ < 0.8:
        for j in range(rnd.randint(1, 4)):
            inst("Sack", rnd.choice((SACK_M, SACK_FLAT)), (x + rnd.uniform(-0.4, 0.4), y + rnd.uniform(-0.4, 0.4), G(x, y) - 0.02 + (0.25 if j == 3 else 0)), (0, 0, rnd.uniform(0, 6.3)), rnd.uniform(0.85, 1.1))
    else:
        inst("Bucket", rnd.choice((BUCKET, CREEL, BASKET)), (x, y, G(x, y) - 0.01), (0, 0, rnd.uniform(0, 6.3)), 1.0)

# a laundry line across the street between upper windows, linen and a madder léine still pegged on it
for k, (y, z) in enumerate(((23.5, 6.1),)):
    a, b = Vector((-STREET_X + 0.1, y, G(0, y) + z)), Vector((STREET_X - 0.1, y + 0.6, G(0, y) + z - 0.3))
    pts = [a.lerp(b, t) - Vector((0, 0, 0.55 * math.sin(math.pi * t))) for t in [i / 24 for i in range(25)]]
    lb = bmesh.new()
    for p, q in zip(pts, pts[1:]):
        beam(lb, p, q, 0.012, 0.012, bevel=0)
    from_bm(f"Line{k}", lb, SACK)
    for j, t in enumerate((0.18, 0.36, 0.55, 0.75)):
        p = a.lerp(b, t) - Vector((0, 0, 0.55 * math.sin(math.pi * t)))
        w_ = rnd.uniform(0.35, 0.6)
        hh = rnd.uniform(0.4, 0.8)
        d_ = (b - a).normalized() * w_ / 2
        cl = [LINEN, MADDER, UNDYED, SAFFRON][(j + k) % 4]
        cloth_sheet(f"Wash{k}{j}", (p - d_, p + d_, p + d_ - Vector((0, 0.02, hh)), p - d_ - Vector((0, 0.02, hh))), 0.05, cl, sag=0.03, tear=0.05 if j == 2 else 0.0, seed=j * 7 + k)

# the burning house on the west side: fire in its upper floor, smoke pouring out of the windows and up
burning = [h for h in houses if h["state"] != "roofed" and h["p0"].x < 0 and 12 < h["p0"].y < 30]
for h in burning[:1]:
    M = h["M"]
    p = M @ Vector((h["W"] / 2, -1.6, 3.4))
    fire_volume("HouseFire", p + Vector((0, 0, 1.2)), 2.0, strength=16.0, smoke=0.6)
    for op in [op for op in h["fronts"] if op[2] >= 3.0][:2]:  # flames licking out of the upper windows
        fire_volume("WindowFire", M @ Vector(((op[0] + op[1]) / 2, 0.15, op[2] - 0.35)), 0.7, strength=13.0, smoke=0.3)
    fire_volume("HouseFire2", M @ Vector((h["W"] * 0.3, -3.5, 3.2)), 1.3, strength=12.0)
    smoke_column(p.x - 1.5, p.y, p.z + 3.5, 2.2, 30, 0.35, lean=(0.15, 0.25), name="HouseSmoke", glow=7.0, spread=3.0)
# a fire still alive inside a shop on the east side: light spilling out of its arch onto the street
east = [h for h in houses if h["p0"].x > 0 and h["state"] != "gutted" and 10 < h["p0"].y < 30 and any((op[5] if len(op) > 5 else "") == "door" and op[1] - op[0] > 1.3 for op in h["fronts"])]
for h in east[:1]:
    fire_volume("ShopFire", h["M"] @ Vector((1.6, -2.0, 0.1)), 1.0, strength=12.0, smoke=0.4)
lant = bpy.data.lights.new("LanternGlow", "POINT")
lant.energy = 25
lant.color = (1.0, 0.5, 0.2)
lant.shadow_soft_size = 0.1
lp = Vector((STREET_X - 0.6, 27.0, G(0, 27) + 3.2))
obj("LanternGlow", lant).location = lp
lathe("Lantern", [(0.0, -0.18), (0.08, -0.18), (0.09, 0.1), (0.05, 0.16), (0.0, 0.2)], 8, IRON).location = lp
lathe("LanternHorn", [(0.0, -0.16), (0.07, -0.16), (0.075, 0.08), (0.0, 0.08)], 8, emit_mat("Horn", (1.0, 0.55, 0.22, 1), 3.0)).location = lp
# a smouldering heap of stall wreckage in the square, embers through it
heap = Vector((-6.2, 51.0, 0))
hb = bmesh.new()
for k in range(26):
    a = heap + Vector((rnd.gauss(0, 0.7), rnd.gauss(0, 0.6), 0))
    b = a + Vector((rnd.uniform(-1.6, 1.6), rnd.uniform(-1.6, 1.6), 0))
    beam(hb, Vector((a.x, a.y, G(a.x, a.y) + rnd.uniform(0.05, 0.7))), Vector((b.x, b.y, G(b.x, b.y) + 0.05)), rnd.uniform(0.06, 0.14), rnd.uniform(0.05, 0.12))
from_bm("CharredHeap", hb, CHAR)
eb = bmesh.new()
for k in range(140):
    p = heap + Vector((rnd.gauss(0, 0.6), rnd.gauss(0, 0.5), 0))
    stone_hull(eb, Vector((p.x, p.y, G(p.x, p.y) + rnd.uniform(0.0, 0.25))), rnd.uniform(0.015, 0.04), k, flat=0.6)
from_bm("Embers", eb, EMBER)
fire_volume("HeapFire", Vector((heap.x, heap.y, G(heap.x, heap.y))), 0.8, strength=10.0, smoke=0.3)
smoke_column(heap.x, heap.y, G(heap.x, heap.y) + 1.5, 0.9, 24, 0.25, lean=(0.2, 0.3), name="HeapSmoke", glow=5.0, spread=3.0)
# an iron brazier by the tholsel arcade, still burning
bz = Vector((-7.0, SQ_Y1 - 2.0, 0))
lathe("Brazier", [(0.0, 0.55), (0.12, 0.55), (0.32, 0.72), (0.34, 0.95), (0.3, 0.95), (0.28, 0.75), (0.0, 0.62)], 14, IRON).location = (bz.x, bz.y, G(bz.x, bz.y))
bb = bmesh.new()
for a in range(3):
    ang = a * 2 * math.pi / 3
    beam(bb, Vector((0.32 * math.cos(ang), 0.32 * math.sin(ang), 0)), Vector((0.12 * math.cos(ang), 0.12 * math.sin(ang), 0.6)), 0.03, 0.03)
o = from_bm("BrazierLegs", bb, IRON)
o.location = (bz.x, bz.y, G(bz.x, bz.y))
fire_volume("BrazierFire", Vector((bz.x, bz.y, G(bz.x, bz.y) + 0.8)), 0.45, strength=12.0)

# the market cross: votive candles and offerings on the steps, two shrouded dead laid at its foot
for k in range(38):
    a = rnd.uniform(-2.4, 0.3)
    rr = rnd.choice((2.05, 1.62, 1.18)) + rnd.uniform(-0.08, 0.05)
    step_z = {2.05: 0.34 + 0.25, 1.62: 0.66 + 0.25, 1.18: 0.98 + 0.25}
    zz = [v for kk, v in step_z.items() if abs(kk - rr) < 0.2][0]
    x, y = CROSS.x + rr * math.cos(a), CROSS.y + rr * math.sin(a)
    s = rnd.uniform(0.7, 1.4)
    inst("Candle", CANDLE, (x, y, G(CROSS.x, CROSS.y) - 0.25 + zz), (0, 0, 0), s)
    if rnd.random() < 0.55:
        inst("Flame", FLAMEM, (x, y, G(CROSS.x, CROSS.y) - 0.25 + zz + 0.125 * s - 0.125), (0, 0, 0), (1, 1, s))
cl = bpy.data.lights.new("CandleGlow", "POINT")
cl.energy = 55
cl.color = (1.0, 0.5, 0.2)
cl.shadow_soft_size = 1.2
obj("CandleGlow", cl).location = (CROSS.x + 0.9, CROSS.y - 1.4, G(CROSS.x, CROSS.y) + 1.2)
for k, (dx, dy, a, ch) in enumerate(((-2.7, -2.1, 0.9, False), (-1.2, -3.0, 0.5, True))):
    shroud(CROSS.x + dx, CROSS.y + dy, a, seed=k * 3, child=ch)
# rag ribbons tied to the socket stone
for k in range(9):
    a = rnd.uniform(0, 2 * math.pi)
    p = Vector((CROSS.x + 0.44 * math.cos(a), CROSS.y + 0.44 * math.sin(a), G(CROSS.x, CROSS.y) + 1.4 + rnd.uniform(0, 0.4)))
    dd = Vector((math.cos(a), math.sin(a), 0)) * 0.03
    cloth_sheet(f"Rag{k}", (p - Vector((0, 0, 0)) + Vector((-dd.y, dd.x, 0)), p + Vector((dd.y, -dd.x, 0)), p + Vector((dd.y, -dd.x, -0.4)) + dd * 2, p + Vector((-dd.y, dd.x, -0.4)) + dd * 2), 0.03,
                rnd.choice((MADDER, LINEN, WOAD, SAFFRON, UNDYED)), sag=0.0, seed=k)
# a pillory beside the cross, and the town well with its windlass
pb = bmesh.new()
px, py = CROSS.x - 5.0, CROSS.y + 2.5
for s in (-0.9, 0.9):
    beam(pb, Vector((px + s, py, G(px, py) - 0.2)), Vector((px + s, py, G(px, py) + 2.3)), 0.18, 0.18)
add_box(pb, (px, py, G(px, py) + 1.6), (2.1, 0.12, 0.35), bevel=0.01)
add_box(pb, (px, py, G(px, py) + 1.95), (2.1, 0.12, 0.3), bevel=0.01)
from_bm("Pillory", pb, OAK_GREY)
wx, wy = -8.0, 49.0
lathe("Well", [(1.05, -0.3), (1.05, 0.8), (1.12, 0.85), (1.12, 0.95), (0.8, 0.95), (0.8, -0.3)], 24, LOOSE).location = (wx, wy, G(wx, wy))
wb = bmesh.new()
for s in (-1.0, 1.0):
    beam(wb, Vector((wx + s, wy, G(wx, wy) + 0.8)), Vector((wx + s, wy, G(wx, wy) + 2.3)), 0.12, 0.12)
beam(wb, Vector((wx - 1.1, wy, G(wx, wy) + 1.9)), Vector((wx + 1.1, wy, G(wx, wy) + 1.9)), 0.16, 0.16)
beam(wb, Vector((wx - 1.2, wy, G(wx, wy) + 2.3)), Vector((wx, wy, G(wx, wy) + 3.0)), 0.14, 0.1)
beam(wb, Vector((wx + 1.2, wy, G(wx, wy) + 2.3)), Vector((wx, wy, G(wx, wy) + 3.0)), 0.14, 0.1)
from_bm("Windlass", wb, OAK_GREY)
inst("WellBucket", BUCKET, (wx + 1.4, wy - 0.4, G(wx + 1.4, wy - 0.4)), (1.5, 0, 0.6), 1.0)

# the Black Queen's banner hanging from the tholsel hall, night-blue with a tarnished gilt border
TP, TU, TN, TM = TH
for k, u in enumerate((5.5, 11.5)):
    top = TM @ Vector((u, 0.15, 8.3))
    cloth_sheet(f"QueenBanner{k}", (top - TU * 0.6, top + TU * 0.6, top + TU * 0.55 + TN * 0.08 - Vector((0, 0, 3.4)), top - TU * 0.58 + TN * 0.1 - Vector((0, 0, 3.6))), 0.06, QUEEN, sag=0.04,
                tear=0.18 if k else 0.08, seed=k * 11)
    gb = bmesh.new()
    beam(gb, top - TU * 0.7 + TN * 0.02, top + TU * 0.7 + TN * 0.02, 0.05, 0.05)
    from_bm(f"BannerPole{k}", gb, IRON)
# the tholsel's bell, down in the arcade with a crack through its lip
bl = lathe("FallenBell", [(0.0, 1.05), (0.2, 1.05), (0.34, 0.95), (0.38, 0.6), (0.46, 0.2), (0.6, 0.02), (0.6, 0.0), (0.52, 0.02), (0.38, 0.2), (0.3, 0.6), (0.27, 0.95), (0.0, 0.98)], 24, BRONZE)
bp_ = TM @ Vector((12.0, -1.8, 0))
bl.location = (bp_.x, bp_.y, G(bp_.x, bp_.y) + 0.45)
bl.rotation_euler = (1.25, 0.2, 0.6)

# star-glass splinters breaking up through the top of the square and creeping down towards the cross
sp_pts = splinter_field(2.5, SQ_Y1 - 4.0, 16, 2.6, rnd, scale=1.1)
sp_pts += splinter_field(1.8, 52.5, 7, 1.2, rnd, scale=0.7)
sp_pts += splinter_field(4.6, 43.2, 3, 0.4, rnd, scale=0.35)
hv = bmesh.new()
for (x, y) in sp_pts:  # heaved setts round each splinter cluster
    for k in range(6):
        a = rnd.uniform(0, 2 * math.pi)
        rr = rnd.uniform(0.2, 0.6)
        stone_hull(hv, Vector((x + rr * math.cos(a), y + rr * math.sin(a), G(x, y) + 0.05)), rnd.uniform(0.05, 0.09), k, flat=0.7)
from_bm("HeavedSetts", hv, LOOSE)
mb = bmesh.new()
for (x, y) in sp_pts[:20]:  # lantern moths drawn to the shards
    for k in range(rnd.randint(0, 3)):
        uv_blob(mb, (x + rnd.gauss(0, 0.5), y + rnd.gauss(0, 0.5), G(x, y) + rnd.uniform(0.3, 2.0)), (0.008, 0.008, 0.005), k, 0.0, 6, 4)
from_bm("LanternMoths", mb, MOTH)

# Gutter Rats pouring out of a rubble heap, white glints of splinter in their backs
for (cx, cy) in ((-STREET_X + 1.4, 20.0), (SQ_X - 2.0, 58.0), (-SQ_X + 2.4, 38.5)):
    for k in range(rnd.randint(5, 9)):
        x, y = cx + rnd.gauss(0, 0.8), cy + rnd.gauss(0, 0.8)
        a = rnd.uniform(0, 6.3)
        inst("Rat", RAT, (x, y, G(x, y) + 0.0), (0, 0, a), rnd.uniform(0.85, 1.2))
        gb = bmesh.new()
        uv_blob(gb, (0, 0, 0), (0.006, 0.006, 0.012), k, 0.0, 6, 4)
        o = from_bm("RatGlint", gb, SPLINTER_GLINT)
        o.location = (x - 0.02 * math.cos(a), y - 0.02 * math.sin(a), G(x, y) + 0.09)

# crows perched on the cross, the stalls, the ridges and the dead
for (x, y, z, a) in ((CROSS.x + 0.05, CROSS.y, G(CROSS.x, CROSS.y) + CROSS_TOP - G(CROSS.x, CROSS.y) + 1.22, 2.6),
                     (CROSS.x - 2.6, CROSS.y - 2.0, G(CROSS.x, CROSS.y) + 0.36, 0.4),
                     (-9.6, 42.9, G(-9.6, 42.9) + 2.37, -0.3), (9.4, 42.3, G(9.4, 42.3) + 2.37, 3.0), (-1.0, 37.0, G(-1, 37), 1.2), (-0.5, 36.4, G(-0.5, 36.4), 2.4)):
    inst("Crow", CROW, (x, y, z), (0, 0, a), rnd.uniform(0.95, 1.15))

# the Solasi alchemist's satchel, spilled on the steps: crucible, alembic, a lens, papers, star-glass vials
sx_, sy_ = CROSS.x + 2.6, CROSS.y - 2.3
inst("Satchel", SACK_FLAT, (sx_, sy_, G(sx_, sy_) - 0.02), (0, 0, 0.7), (0.7, 0.8, 0.9))
lathe("Crucible", [(0.0, 0.0), (0.05, 0.0), (0.07, 0.09), (0.065, 0.09), (0.045, 0.01), (0.0, 0.01)], 12, POT_RAW).location = (sx_ + 0.35, sy_ - 0.15, G(sx_, sy_))
al = lathe("Alembic", [(0.0, 0.0), (0.06, 0.0), (0.09, 0.07), (0.08, 0.14), (0.03, 0.19), (0.02, 0.26), (0.0, 0.27)], 16, GLASS)
al.location = (sx_ - 0.3, sy_ - 0.25, G(sx_, sy_) + 0.06)
al.rotation_euler = (1.4, 0, 2.2)
ln = lathe("Lens", [(0.0, -0.006), (0.05, -0.002), (0.05, 0.002), (0.0, 0.006)], 20, GLASS)
ln.location = (sx_ + 0.15, sy_ - 0.45, G(sx_, sy_) + 0.01)
for k in range(5):
    v = lathe(f"Vial{k}", [(0.0, 0.0), (0.012, 0.0), (0.012, 0.07), (0.006, 0.08), (0.006, 0.095), (0.0, 0.095)], 10, SPLINTER if k % 2 else GLASS)
    v.location = (sx_ + rnd.uniform(-0.5, 0.5), sy_ + rnd.uniform(-0.6, 0.0), G(sx_, sy_) + 0.012)
    v.rotation_euler = (1.57, 0, rnd.uniform(0, 6.3))
pp = bmesh.new()
for k in range(7):
    R = Matrix.Translation((sx_ + rnd.uniform(-0.9, 0.4), sy_ + rnd.uniform(-0.9, 0.2), G(sx_, sy_) + 0.012 + k * 0.001)) @ Matrix.Rotation(rnd.uniform(0, 6.3), 4, "Z") @ Matrix.Rotation(rnd.uniform(-0.1, 0.1), 4, "X")
    add_box(pp, (0, 0, 0), (0.2, 0.28, 0.002), R)
from_bm("Papers", pp, PAPER)

# a handcart left in the street, one wheel off, its load of fleeces and hides tipped
cx_, cy_ = -2.2, 19.0
cb = bmesh.new()
Rc = Matrix.Translation((cx_, cy_, G(cx_, cy_) + 0.42)) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(-0.22, 4, "Y")
for k in range(6):
    add_box(cb, (0, -0.55 + k * 0.22, 0.0), (1.6, 0.2, 0.05), Rc, bevel=0.005)
for s in (-1, 1):
    add_box(cb, (0, s * 0.68, 0.18), (1.6, 0.06, 0.32), Rc, bevel=0.005)
    beam(cb, Vector((0.8, s * 0.4, 0)), Vector((2.4, s * 0.45, 0.0)), 0.07, 0.07, Rc)
beam(cb, Vector((0.0, -0.8, -0.18)), Vector((0.0, 0.8, -0.18)), 0.08, 0.08, Rc)
from_bm("Handcart", cb, OAK_GREY)


def wheel(name, r=0.5, spokes=8):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=24, radius1=r, radius2=r, depth=0.07)
    r2 = bmesh.ops.create_cone(bm, cap_ends=False, segments=24, radius1=r - 0.06, radius2=r - 0.06, depth=0.07)
    bmesh.ops.reverse_faces(bm, faces=list({f for v in r2["verts"] for f in v.link_faces}))
    for k in range(spokes):
        a = 2 * math.pi * k / spokes
        beam(bm, Vector((0, 0, 0)), Vector((r * math.cos(a), r * math.sin(a), 0)), 0.035, 0.035)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.08, radius2=0.08, depth=0.2)
    return from_bm(name, bm, OAK_GREY)


w1 = wheel("CartWheel1")
w1.location = (cx_ + 0.3, cy_ + 0.9, G(cx_, cy_) + 0.48)
w1.rotation_euler = (math.pi / 2, 0, 0.5)
w2 = wheel("CartWheel2")
w2.location = (cx_ - 0.9, cy_ - 0.6, G(cx_, cy_) + 0.04)
w2.rotation_euler = (0.05, 0.08, 0.3)
for k in range(4):
    inst("Fleece", base_mesh(f"FleeceM{k}", lambda bm, k=k: uv_blob(bm, (0, 0, 0.1), (0.5, 0.35, 0.12), k, 0.3, 12, 8), FLEECE), (cx_ - 0.4 + rnd.uniform(-0.8, 0.8), cy_ - 0.8 + rnd.uniform(-0.6, 0.4), G(cx_, cy_) - 0.02), (0, 0, rnd.uniform(0, 6.3)), 1.0)
cloth_sheet("Hide", (Vector((cx_ + 0.2, cy_ - 1.2, G(cx_, cy_) + 0.75)), Vector((cx_ + 1.2, cy_ - 0.6, G(cx_, cy_) + 0.6)), Vector((cx_ + 1.6, cy_ - 1.6, G(cx_, cy_) + 0.03)), Vector((cx_ + 0.4, cy_ - 2.0, G(cx_, cy_) + 0.02))), 0.06, HIDE, sag=-0.1, seed=4)

# the near street: a fallen trade sign, a cask rolled into the kennel, turnips spilled from a split basket
fs = bmesh.new()
add_box(fs, (0, 0, 0), (0.62, 0.5, 0.04), Matrix.Translation((-1.3, 12.2, G(-1.3, 12.2) + 0.03)) @ Matrix.Rotation(0.6, 4, "Z") @ Matrix.Rotation(0.05, 4, "X"), bevel=0.01)
from_bm("FallenSign", fs, OAK_GREY)
cl_ = bmesh.new()
rr_ = bmesh.ops.create_circle(cl_, cap_ends=True, segments=12, radius=0.15)
bmesh.ops.translate(cl_, verts=rr_["verts"], vec=(-1.3, 12.2, G(-1.3, 12.2) + 0.052))
from_bm("FallenSignMark", cl_, MADDER)
cask(-2.9, 14.6, (math.pi / 2, 0, 0.3), 1.0)
inst("SplitBasket", BASKET, (1.6, 11.4, G(1.6, 11.4) + 0.15), (1.7, 0, 2.2), 1.0)
for k in range(24):
    x, y = 1.2 + rnd.gauss(0, 0.45), 11.0 + rnd.gauss(0, 0.5)
    inst("Turnip", TURNIPS if k % 3 else ONIONS, (x, y, G(x, y) - 0.205), (0, 0, rnd.uniform(0, 6.3)), 0.3)
for k in range(5):
    x, y = -0.8 + rnd.uniform(-2, 3), 10.5 + rnd.uniform(-1.5, 4)
    inst("Crock", rnd.choice((CROCK, JUG)), (x, y, G(x, y) + 0.08), (1.57, 0, rnd.uniform(0, 6.3)), 1.0)
inst("Crow", CROW, (1.0, 12.0, G(1.0, 12.0) - 0.0), (0, 0, 2.1), 1.05)
inst("Crow", CROW, (2.2, 14.5, G(2.2, 14.5)), (0, 0, -0.6), 1.0)
# grass and weeds between the setts along the house feet and in the square's corners, straw everywhere
for k in range(2600):
    if rnd.random() < 0.5:
        x, y = rnd.uniform(-STREET_X, STREET_X), rnd.uniform(6, SQ_Y0)
        if abs(abs(x) - STREET_X) > 0.6 and rnd.random() < 0.85:
            continue
    else:
        x, y = rnd.uniform(-SQ_X, SQ_X), rnd.uniform(SQ_Y0, SQ_Y1)
        if min(abs(abs(x) - SQ_X), abs(y - SQ_Y1)) > 1.2 and rnd.random() < 0.92:
            continue
    inst("Weed", rnd.choice(GRASS), (x, y, G(x, y) - 0.015), (0, 0, rnd.uniform(0, 6.3)), rnd.uniform(0.4, 1.0))
st = bmesh.new()
for k in range(1500):
    if rnd.random() < 0.5:
        x, y = rnd.uniform(-STREET_X, STREET_X), rnd.uniform(8, SQ_Y0)
    else:
        x, y = rnd.uniform(-SQ_X, SQ_X), rnd.uniform(SQ_Y0, SQ_Y1)
    a = rnd.uniform(0, 6.3)
    L = rnd.uniform(0.08, 0.22)
    beam(st, Vector((x, y, G(x, y) + 0.012)), Vector((x + L * math.cos(a), y + L * math.sin(a), G(x, y) + 0.012)), 0.004, 0.003, bevel=0)
from_bm("Straw", st, STRAW)
frng = random.Random(404)
burners = [h for h in houses if h["state"] != "roofed" and 8.0 < h["p0"].y < 64.0 and abs(h["p0"].x) < 20]
frng.shuffle(burners)
for k, h in enumerate(burners[:7]):
    M, W, D = h["M"], h["W"], h["D"]
    for z_ in (1.4, 4.4):  # a fire on each floor lights the inside walls, which show through every opening
        lt = bpy.data.lights.new(f"Burn{k}_{z_}", "POINT")
        lt.energy = frng.uniform(1800, 4200) * (1.0 if z_ > 2 else 0.6)
        lt.color = (1.0, frng.uniform(0.2, 0.28), 0.06)
        lt.shadow_soft_size = 1.2
        lo = obj(f"Burn{k}_{z_}", lt)
        lo.location = M @ Vector((W * frng.uniform(0.3, 0.7), -frng.uniform(1.5, 3.0), z_))
    eb2 = bmesh.new()  # embers glowing on the floor inside
    for j in range(60):
        p_ = M @ Vector((frng.uniform(0.6, W - 0.6), -frng.uniform(0.8, D - 0.8), 0))
        stone_hull(eb2, Vector((p_.x, p_.y, h["z0"] + frng.uniform(-0.05, 0.2))), frng.uniform(0.03, 0.08), j, flat=0.5)
    from_bm(f"BurnEmbers{k}", eb2, EMBER)
    if k < 4:
        top = M @ Vector((W / 2, -D / 2, h["E"] + 1.0))
        smoke_column(top.x, top.y, top.z, 2.6, 30, 0.45, lean=(frng.uniform(-0.1, 0.25), 0.3), name=f"BurnSmoke{k}", glow=9.0, spread=3.6)
from_bm("CharredTimber", char_bm, CHAR)
from_bm("OakBoards", oak_bm, OAK)
from_bm("IronWork", iron_bm, IRON)


# ================================================================ sky, haze, light
world = bpy.data.worlds.new("Dusk")
sc.world = world
wn, wl = world.node_tree.nodes, world.node_tree.links
bg = wn["Background"]
tc = wn.new("ShaderNodeTexCoord")
sp = wn.new("ShaderNodeSeparateXYZ")
wl.new(tc.outputs["Generated"], sp.inputs[0])
# a cloud deck seen in perspective: project the view ray onto a plane above the town
zc = wn.new("ShaderNodeMath")
zc.operation = "ADD"
zc.inputs[1].default_value = 0.06
wl.new(sp.outputs["Z"], zc.inputs[0])
cx_ = wn.new("ShaderNodeMath")
cx_.operation = "DIVIDE"
wl.new(sp.outputs["X"], cx_.inputs[0])
wl.new(zc.outputs[0], cx_.inputs[1])
cy_ = wn.new("ShaderNodeMath")
cy_.operation = "DIVIDE"
wl.new(sp.outputs["Y"], cy_.inputs[0])
wl.new(zc.outputs[0], cy_.inputs[1])
cv = wn.new("ShaderNodeCombineXYZ")
wl.new(cx_.outputs[0], cv.inputs["X"])
wl.new(cy_.outputs[0], cv.inputs["Y"])
cl = wn.new("ShaderNodeTexNoise")
cl.inputs["Scale"].default_value = 0.55
cl.inputs["Detail"].default_value = 14.0
cl.inputs["Roughness"].default_value = 0.62
cl.inputs["Distortion"].default_value = 0.35
wl.new(cv.outputs[0], cl.inputs["Vector"])
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.36
ramp.color_ramp.elements[0].color = (0.016, 0.018, 0.028, 1)
ramp.color_ramp.elements[1].position = 0.7
ramp.color_ramp.elements[1].color = (0.085, 0.09, 0.115, 1)
e = ramp.color_ramp.elements.new(0.55)
e.color = (0.05, 0.048, 0.055, 1)
wl.new(cl.outputs["Fac"], ramp.inputs[0])
# cold afterglow low in the west, the star-glass's cold light in the north, smoke-brown overhead
hz = wn.new("ShaderNodeMapRange")
hz.inputs[1].default_value = 0.0
hz.inputs[2].default_value = 0.35
hz.inputs[3].default_value = 2.4
hz.inputs[4].default_value = 0.7
wl.new(sp.outputs["Z"], hz.inputs[0])
west = wn.new("ShaderNodeMapRange")
west.inputs[1].default_value = -0.2
west.inputs[2].default_value = -1.0
west.inputs[3].default_value = 1.0
west.inputs[4].default_value = 2.2
wl.new(sp.outputs["X"], west.inputs[0])
mulw = wn.new("ShaderNodeMath")
mulw.operation = "MULTIPLY"
wl.new(hz.outputs[0], mulw.inputs[0])
wl.new(west.outputs[0], mulw.inputs[1])
mx = wn.new("ShaderNodeMix")
mx.data_type = "RGBA"
mx.blend_type = "MULTIPLY"
mx.inputs["Factor"].default_value = 1.0
wl.new(ramp.outputs[0], [s_ for s_ in mx.inputs if s_.name == "A" and s_.enabled][0])
cc = wn.new("ShaderNodeCombineColor")
for k_ in range(3):
    wl.new(mulw.outputs[0], cc.inputs[k_])
wl.new(cc.outputs[0], [s_ for s_ in mx.inputs if s_.name == "B" and s_.enabled][0])
wl.new([s_ for s_ in mx.outputs if s_.name == "Result" and s_.enabled][0], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "1.1"))

bm_ = bmesh.new()
add_box(bm_, (0, 70, 25), (240, 260, 50))
haze = from_bm("Haze", bm_)
hm, hn, hl = mat("Haze")
hn.remove(hn["Principled BSDF"])
hv = hn.new("ShaderNodeVolumePrincipled")
hv.inputs["Color"].default_value = (0.62, 0.66, 0.74, 1)
hg = hn.new("ShaderNodeNewGeometry")
hs = hn.new("ShaderNodeSeparateXYZ")
hl.new(hg.outputs["Position"], hs.inputs[0])
hzr = node(hn, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 40.0, "To Min": 0.0035, "To Max": 0.0008})
hl.new(hs.outputs["Z"], hzr.inputs[0])
hl.new(hzr.outputs[0], hv.inputs["Density"])
hl.new(hv.outputs[0], hn["Material Output"].inputs["Volume"])
haze.data.materials.append(hm)
haze.visible_shadow = False

sun = bpy.data.lights.new("Afterglow", "SUN")
sun.energy = 1.6
sun.angle = math.radians(12)
sun.color = (0.74, 0.79, 0.95)
so = obj("Afterglow", sun)
so.rotation_euler = (math.radians(82), 0, math.radians(-75))

# ================================================================ camera and render
cam = bpy.data.cameras.new("Cam")
co = obj("Cam", cam)
sc.camera = co
if CAM == "wall":
    co.location = (2.5, 20.0, G(0, 20) + 1.7)
    target = Vector((-4.6, 22.0, G(0, 20) + 2.4))
    cam.lens = 30
elif CAM == "cross":
    co.location = (7.4, 39.6, G(7.4, 39.6) + 1.35)
    target = Vector((-0.2, 52.0, G(0, 52) + 3.6))
    cam.lens = 27
else:
    co.location = (0.9, 8.0, G(0.9, 8.0) + 1.62)
    target = Vector((1.0, 48.0, G(1.0, 48.0) + 6.2))
    cam.lens = 23
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
cam.clip_end = 600

r = sc.render
r.engine = "CYCLES"
r.resolution_x, r.resolution_y = 1600, 900
r.resolution_percentage = int(os.environ.get("PCT", "100"))
sc.cycles.device = "CPU"
sc.cycles.samples = SAMPLES
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 6
sc.cycles.diffuse_bounces = 3
sc.cycles.glossy_bounces = 2
sc.cycles.transparent_max_bounces = 8
sc.cycles.volume_bounces = 0
sc.cycles.volume_step_rate = 4
sc.cycles.use_light_tree = True
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "1.5"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
print("built", len(bpy.data.objects), "objects")
if os.environ.get("RAYPICK"):
    px, py = (float(v) for v in os.environ["RAYPICK"].split(","))
    dg = bpy.context.evaluated_depsgraph_get()
    haze.hide_set(True)
    fr = [co.matrix_world @ v for v in cam.view_frame(scene=sc)]
    tr, br_, bl, tl = fr
    u, v = px / 1600, py / 900
    p = tl.lerp(tr, u).lerp(bl.lerp(br_, u), v)
    hit = sc.ray_cast(dg, co.location, (p - co.location).normalized())
    print("RAYPICK", hit[0], hit[4].name if hit[4] else None, tuple(round(c, 2) for c in hit[1]))
    sys.exit(0)
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
