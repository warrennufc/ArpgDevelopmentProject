"""Doirewood, first sight: the Act 3 oak forest seen from the mouth of the cave the pilgrim road comes out of,
and the same road inside the wood at a Kern plashing with a rag tree and holy well.
Atlantic oakwood (temperate rainforest) of crooked sessile oaks, every limb furred with moss and polypody,
holly understorey, boulders under moss, dead bracken, the Long Dusk's thorn growing through all of it.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_doirewood_from_the_cave.py -- out.png 40
  RAIN=0 SAT=1.0 python tools/art/inspiration/blender/post.py out.png 01_doirewood_from_the_cave.jpg
Env: CAM=cave|road, PCT=50 for half-size tests, DENS=1.0 scales ground cover, NORENDER=1 to build only.
"""
import math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Euler, Matrix, noise

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "..", "..", "..", "..", "tools", "art", "inspiration", "blender", "scene_kit.py")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/doire/doire.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 40
CAM = os.environ.get("CAM", "cave")
DENS = float(os.environ.get("DENS", "1.0"))
CACHE = os.environ.get("SIMCACHE", "/tmp/doire_cache")
os.makedirs(CACHE, exist_ok=True)
random.seed(1530)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection


# ================================================================ land: the cave mouth at the origin facing +y, the road
# dropping down a mossy slope into the wooded valley, Kilfarrow's abbey on a rise far up the valley
def road_x(y):
    if y < 2:
        return 0.0
    return 2.2 * math.sin((y - 2) * 0.06) + 3.5 * math.sin(y * 0.021 + 0.4) - 3.5 * math.sin(0.4 + 0.042) + 0.0


def road_w(y):
    return 1.1 + 0.25 * math.sin(y * 0.3)


def H(x, y):
    if y < 1.5:
        return 0.02 * nz(x, y, 3.0, 1.0) - 0.3 * (1 - smooth(1.2, 1.5, y))  # under the cave floor
    # the slope out of the cave, then the rolling valley floor
    yy = y - 1.5
    h = -19.0 * (1 - math.exp(-yy / 20.0)) * smooth(-2.0, 3.0, yy) - 0.015 * yy
    # valley sides rise either way, more to the west (a crag line)
    h += 0.004 * max(0.0, abs(x) - 18) ** 2 * (1 + 0.6 * (x < 0))
    h += 1.6 * fbm(x, y, 0.035, 1.0) * smooth(4, 20, yy) + 0.35 * fbm(x, y, 0.18, 2.0) + 0.05 * nz(x, y, 1.6, 3.0)
    # the rise Kilfarrow stands on
    h += 15.0 * (1 - smooth(10, 50, math.hypot(x - KIL.x, y - KIL.y)))
    # the road: a sunken hollow-way worn by pilgrims' feet and rain, banked both sides
    t = abs(x - road_x(y))
    w = road_w(y)
    sink = 0.55 * smooth(3, 12, yy) * (1 - smooth(30, 80, yy) * 0.5)
    h -= sink * (1 - smooth(w, w + 1.4, t))
    h += 0.25 * smooth(w + 0.8, w + 1.8, t) * (1 - smooth(w + 2.0, w + 4.0, t)) * smooth(3, 10, yy)
    return h


KIL = Vector((-14.0, 235.0, 0))

# security-ok: py-eval offline Blender art tool runs its own committed sibling source; never shipped, no outside input
exec(open(KIT).read())  # helpers and shared materials (needs H, sc, COL, CACHE)

NX, NY, X0, X1, Y0, Y1 = 380, 520, -110, 110, -2, 320
verts, faces = [], []
for j in range(NY + 1):
    y = Y0 + (Y1 - Y0) * (j / NY) ** 1.7
    for i in range(NX + 1):
        u = i / NX * 2 - 1
        x = (X1 * abs(u) ** 1.5) * (1 if u >= 0 else -1)
        verts.append((x, y, H(x, y)))
for j in range(NY):
    for i in range(NX):
        a = j * (NX + 1) + i
        faces.append((a, a + 1, a + NX + 2, a + NX + 1))
land = mesh_obj("Land", verts, faces)
ra = land.data.color_attributes.new("road", "FLOAT_COLOR", "POINT")
for v, c in zip(land.data.vertices, ra.data):
    t = (1 - smooth(road_w(v.co.y) - 0.2, road_w(v.co.y) + 0.5, abs(v.co.x - road_x(v.co.y)))) * smooth(1.0, 3.0, v.co.y)
    c.color = (t, t, t, 1)


def ground_material():
    m, n, l = mat("ForestFloor")
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    att = n.new("ShaderNodeAttribute")
    att.attribute_name = "road"
    # moss carpet broken by drifts of oak-leaf litter and dark peaty soil
    big = node(n, "ShaderNodeTexNoise", Scale=0.35, Detail=6.0)
    l.new(tc.outputs["Object"], big.inputs["Vector"])
    fine = node(n, "ShaderNodeTexNoise", Scale=6.0, Detail=10.0, Roughness=0.65)
    l.new(tc.outputs["Object"], fine.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = 0.3, (0.05, 0.075, 0.012, 1)  # deep cushion moss
    el[1].position, el[1].color = 0.72, (0.2, 0.09, 0.03, 1)  # russet oak-leaf litter
    e = el.new(0.47)
    e.color = (0.11, 0.14, 0.02, 1)  # sunlit yellow-green moss
    e = el.new(0.6)
    e.color = (0.07, 0.05, 0.025, 1)  # dark wet litter and soil
    mix0 = n.new("ShaderNodeMath")
    mix0.operation = "MULTIPLY_ADD"
    mix0.inputs[1].default_value = 0.35
    l.new(fine.outputs["Fac"], mix0.inputs[0])
    l.new(big.outputs["Fac"], mix0.inputs[2])
    add = node(n, "ShaderNodeMath")
    add.operation = "SUBTRACT"
    add.inputs[1].default_value = 0.17
    l.new(mix0.outputs[0], add.inputs[0])
    l.new(add.outputs[0], ramp.inputs[0])
    # the road: wet trodden peat and grit, stones showing, puddles
    rd = n.new("ShaderNodeMix")
    rd.data_type = "RGBA"
    rcol = n.new("ShaderNodeValToRGB")
    rcol.color_ramp.elements[0].color = (0.035, 0.028, 0.02, 1)
    rcol.color_ramp.elements[1].color = (0.12, 0.1, 0.08, 1)
    l.new(fine.outputs["Fac"], rcol.inputs[0])
    l.new(att.outputs["Fac"], rd.inputs["Factor"])
    l.new(ramp.outputs[0], rd.inputs["A"])
    l.new(rcol.outputs[0], rd.inputs["B"])
    l.new(rd.outputs["Result"], b.inputs["Base Color"])
    pn = node(n, "ShaderNodeTexNoise", Scale=0.9, Detail=3.0)
    l.new(tc.outputs["Object"], pn.inputs["Vector"])
    pud = node(n, "ShaderNodeMapRange", **{"From Min": 0.4, "From Max": 0.36})
    l.new(pn.outputs["Fac"], pud.inputs[0])
    pm = node(n, "ShaderNodeMath")
    pm.operation = "MULTIPLY"
    l.new(pud.outputs[0], pm.inputs[0])
    l.new(att.outputs["Fac"], pm.inputs[1])
    rg = node(n, "ShaderNodeMapRange", **{"To Min": 0.92, "To Max": 0.04})
    l.new(pm.outputs[0], rg.inputs[0])
    l.new(rg.outputs[0], b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.25
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.04)
    l.new(fine.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


land.data.materials.append(ground_material())


# ================================================================ materials for the wood
def moss_bark(name, moss_amt=0.55, lichen=0.3):
    """Oak bark furred with moss on top and to about head height, grey lichen patches higher, damp dark under-sides."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], sep.inputs[0])
    sepp = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sepp.inputs[0])
    # bark: deep vertical fissures
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (9.0, 9.0, 1.6)
    l.new(tc.outputs["Object"], mp.inputs[0])
    bark = node(n, "ShaderNodeTexVoronoi", Scale=4.0, Randomness=1.0)
    bark.feature = "DISTANCE_TO_EDGE"
    l.new(mp.outputs[0], bark.inputs["Vector"])
    bcol = n.new("ShaderNodeValToRGB")
    bcol.color_ramp.elements[0].color = (0.012, 0.01, 0.008, 1)
    bcol.color_ramp.elements[1].position = 0.12
    bcol.color_ramp.elements[1].color = (0.11, 0.1, 0.085, 1)
    l.new(bark.outputs["Distance"], bcol.inputs[0])
    # lichen: pale grey-green crusts
    ln = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=8.0)
    l.new(tc.outputs["Object"], ln.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.64 - lichen * 0.08, "From Max": 0.68 - lichen * 0.08})
    l.new(ln.outputs["Fac"], lm.inputs[0])
    lmix = n.new("ShaderNodeMix")
    lmix.data_type = "RGBA"
    lmix.inputs["B"].default_value = (0.3, 0.32, 0.26, 1)
    l.new(lm.outputs[0], lmix.inputs["Factor"])
    l.new(bcol.outputs[0], lmix.inputs["A"])
    # moss mask: faces up or sideways, low on the tree, broken by noise
    up = node(n, "ShaderNodeMapRange", **{"From Min": -0.35, "From Max": 0.45})
    l.new(sep.outputs["Z"], up.inputs[0])
    low = node(n, "ShaderNodeMapRange", **{"From Min": 6.0, "From Max": 1.0, "To Min": 0.35, "To Max": 1.0})
    l.new(sepp.outputs["Z"], low.inputs[0])
    mn = node(n, "ShaderNodeTexNoise", Scale=1.4, Detail=6.0)
    l.new(tc.outputs["Object"], mn.inputs["Vector"])
    T = 0.35 + 0.35 * moss_amt
    mn2 = node(n, "ShaderNodeMapRange", **{"From Min": T + 0.05, "From Max": T - 0.05})
    l.new(mn.outputs["Fac"], mn2.inputs[0])
    mk = node(n, "ShaderNodeMath")
    mk.operation = "MULTIPLY"
    l.new(up.outputs[0], mk.inputs[0])
    l.new(low.outputs[0], mk.inputs[1])
    mk2 = node(n, "ShaderNodeMath")
    mk2.operation = "MULTIPLY"
    l.new(mk.outputs[0], mk2.inputs[0])
    l.new(mn2.outputs[0], mk2.inputs[1])
    mk3 = node(n, "ShaderNodeMapRange", **{"From Min": 0.15, "From Max": 0.4})
    l.new(mk2.outputs[0], mk3.inputs[0])
    mf = node(n, "ShaderNodeTexNoise", Scale=60.0, Detail=10.0)
    l.new(tc.outputs["Object"], mf.inputs["Vector"])
    mcol = n.new("ShaderNodeValToRGB")
    mcol.color_ramp.elements[0].color = (0.03, 0.06, 0.008, 1)
    mcol.color_ramp.elements[1].color = (0.16, 0.2, 0.03, 1)
    l.new(mf.outputs["Fac"], mcol.inputs[0])
    mm = n.new("ShaderNodeMix")
    mm.data_type = "RGBA"
    l.new(mk3.outputs[0], mm.inputs["Factor"])
    l.new(lmix.outputs["Result"], mm.inputs["A"])
    l.new(mcol.outputs[0], mm.inputs["B"])
    l.new(mm.outputs["Result"], b.inputs["Base Color"])
    rr = node(n, "ShaderNodeMapRange", **{"To Min": 0.75, "To Max": 0.95})
    l.new(mk3.outputs[0], rr.inputs[0])
    l.new(rr.outputs[0], b.inputs["Roughness"])
    b.inputs["Sheen Weight"].default_value = 0.4
    b.inputs["Sheen Tint"].default_value = (0.5, 0.65, 0.3, 1)
    b.inputs["Specular IOR Level"].default_value = 0.3
    # height: bark fissures plus a fuzzy raised moss pelt
    hm = node(n, "ShaderNodeMath")
    hm.operation = "MULTIPLY_ADD"
    l.new(mf.outputs["Fac"], hm.inputs[0])
    l.new(mk3.outputs[0], hm.inputs[1])
    l.new(bark.outputs["Distance"], hm.inputs[2])
    bp = node(n, "ShaderNodeBump", Strength=0.8, Distance=0.02)
    l.new(hm.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def leaf_mat(name, ramp, rough=0.55, trans=0.25, spec=0.4):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    oi = n.new("ShaderNodeObjectInfo")
    tc = n.new("ShaderNodeTexCoord")
    nn = node(n, "ShaderNodeTexNoise", Scale=0.8, Detail=2.0)
    l.new(tc.outputs["Object"], nn.inputs["Vector"])
    ad = node(n, "ShaderNodeMath")
    ad.operation = "ADD"
    l.new(nn.outputs["Fac"], ad.inputs[0])
    l.new(oi.outputs["Random"], ad.inputs[1])
    fr = node(n, "ShaderNodeMath")
    fr.operation = "FRACT"
    l.new(ad.outputs[0], fr.inputs[0])
    cr = n.new("ShaderNodeValToRGB")
    els = cr.color_ramp.elements
    for k, (p, c) in enumerate(ramp):
        e = els[k] if k < 2 else els.new(p)
        e.position, e.color = p, c
    l.new(fr.outputs[0], cr.inputs[0])
    l.new(cr.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Transmission Weight"].default_value = 0.0
    b.inputs["Subsurface Weight"].default_value = trans
    b.inputs["Subsurface Radius"].default_value = (0.05, 0.08, 0.02)
    b.inputs["Specular IOR Level"].default_value = spec
    m.use_backface_culling = False
    return m


OAKBARK = moss_bark("OakMoss", 0.65, 0.35)
HOLLYBARK = moss_bark("HollyBark", 0.3, 0.6)
THORNBARK = simple_mat("ThornWood", (0.035, 0.018, 0.016, 1), 0.55, bump=0.5, bscale=40, var=0.5)  # dark wine-black thorn
OAKLEAF = leaf_mat("OakLeaves", [(0.0, (0.3, 0.12, 0.03, 1)), (1.0, (0.12, 0.14, 0.03, 1)), (0.35, (0.4, 0.2, 0.05, 1)),
                                 (0.65, (0.2, 0.1, 0.03, 1))], rough=0.7, trans=0.4)  # bronze, russet, a little dull olive: late leaves
HOLLYLEAF = leaf_mat("HollyLeaves", [(0.0, (0.008, 0.025, 0.008, 1)), (1.0, (0.025, 0.05, 0.015, 1))], rough=0.28, trans=0.05, spec=0.45)
FERNMAT = leaf_mat("Fern", [(0.0, (0.04, 0.09, 0.012, 1)), (1.0, (0.1, 0.15, 0.02, 1))], rough=0.5)
BRACKEN = leaf_mat("DeadBracken", [(0.0, (0.2, 0.075, 0.02, 1)), (1.0, (0.3, 0.14, 0.05, 1))], rough=0.8, trans=0.1)
BRAMBLELEAF = leaf_mat("BrambleLeaf", [(0.0, (0.04, 0.02, 0.025, 1)), (1.0, (0.06, 0.07, 0.02, 1))], rough=0.5)
IVY = leaf_mat("Ivy", [(0.0, (0.01, 0.022, 0.01, 1)), (1.0, (0.03, 0.045, 0.02, 1))], rough=0.25, trans=0.05, spec=0.6)
MOSSY_STONE = moss_bark("MossyStone", 0.9, 0.5)
BRAMBLECANE = simple_mat("BrambleCane", (0.13, 0.04, 0.045, 1), 0.5, bump=0.3, bscale=60, var=0.4)


def emissive(name, color, strength):
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    e = n.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = color
    e.inputs["Strength"].default_value = strength
    l.new(e.outputs[0], n["Material Output"].inputs["Surface"])
    return m


SPORE = emissive("SporeTeal", (0.15, 0.62, 0.75, 1), 1.4)  # Long Dusk fungus glow: blue-teal, kept clear of hostile green
BLOOM = emissive("BloomViolet", (0.45, 0.16, 0.85, 1), 1.2)  # thorn blossom glow


# ================================================================ geometry builders (write straight into one bmesh per asset)
def bm_tube(bm, pts, radii, segs, mat_idx=0, cap=False):
    rings = []
    prev_a = None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if prev_a is None:
            a = t.cross(Vector((0.13, 0.27, 1)).normalized())
            if a.length < 1e-3:
                a = t.cross(Vector((0, 1, 0)))
        else:
            a = prev_a - t * prev_a.dot(t)  # parallel transport, no twisting
        a.normalize()
        prev_a = a
        b2 = t.cross(a)
        ring = []
        for k in range(segs):
            ang = k / segs * 2 * math.pi
            r = radii[i] * (1 + 0.12 * noise.noise(p * 3.0 + Vector((ang, 0, 0))))
            ring.append(bm.verts.new(p + (a * math.cos(ang) + b2 * math.sin(ang)) * r))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(segs):
            f = bm.faces.new((rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]))
            f.material_index = mat_idx
            f.smooth = True
    if cap:
        f = bm.faces.new(rings[-1])
        f.material_index = mat_idx


def bm_quad_leaf(bm, p, d, up, w, l, mat_idx, curl=0.0):
    """A leaf as a bent two-quad card from p along d."""
    side = d.cross(up)
    if side.length < 1e-4:
        side = d.cross(Vector((1, 0, 0)))
    side = side.normalized() * w * 0.5
    nrm = side.cross(d).normalized()
    m_ = p + d * l * 0.5 + nrm * curl * l
    e = p + d * l
    vs = [bm.verts.new(q) for q in (p, m_ + side, e, m_ - side, m_)]
    for tri in ((0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)):
        f = bm.faces.new([vs[i] for i in tri])
        f.material_index = mat_idx
        f.smooth = True


def bm_frond(bm, base, d, length, width, droop, mat_idx, pinnae=11):
    """A pinnate fern frond: a curved rachis with paired leaflets."""
    side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-3:
        side = Vector((1, 0, 0))
    side.normalize()
    pts = []
    for k in range(pinnae + 1):
        t = k / pinnae
        pts.append(base + d * length * t + Vector((0, 0, -droop * length * t * t)))
    for k in range(1, pinnae):
        t = k / pinnae
        pw = width * math.sin(math.pi * (0.15 + 0.85 * t)) * (1 - 0.6 * t)
        tang = (pts[k + 1] - pts[k - 1]).normalized()
        for s in (-1, 1):
            dd = (side * s * 0.9 + tang * 0.45).normalized()
            dd.z -= 0.25
            bm_quad_leaf(bm, pts[k], dd.normalized(), Vector((0, 0, 1)), pw * 0.45, pw, mat_idx, curl=0.12)


def finish(name, bm, mats, hidden=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m_ in mats:
        me.materials.append(m_)
    return me


def grow_tree(seed, trunk_h, trunk_r, spread, depth_max, leaf_density, leaf_mat_idx=1, leaf_size=(0.05, 0.09),
              crook=0.5, flat=0.45, fern_idx=2, ferns=True, ivy=0.0, holly=False):
    rng = random.Random(seed)
    bm = bmesh.new()
    tips = []

    def branch(p, d, r, length, depth):
        n = max(3, int(length / (0.28 if depth < 2 else 0.18)))
        pts, radii = [p], [r]
        cur = p.copy()
        dd = d.copy()
        for k in range(1, n + 1):
            t = k / n
            # crooked: sessile oaks in Atlantic woods twist and kink, limbs spread low and sideways
            jitter = Vector((noise.noise(cur * 0.9 + Vector((seed, depth, 0))), noise.noise(cur * 0.9 + Vector((0, seed, depth))),
                             noise.noise(cur * 0.9 + Vector((depth, 0, seed))))) * crook
            dd = (dd + jitter * 0.55 + Vector((0, 0, 0.12 - flat * 0.18 * depth))).normalized()
            cur = cur + dd * (length / n)
            pts.append(cur.copy())
            radii.append(max(0.004, r * (1 - 0.55 * t)))
        segs = 12 if depth == 0 else (8 if depth == 1 else (6 if r > 0.025 else 4))
        bm_tube(bm, pts, radii, segs, 0, cap=depth > 0)
        if depth >= depth_max or r < 0.012:
            tips.append((pts[-1], dd))
            for q in pts[len(pts) // 2:]:
                tips.append((q, dd))
            return
        nkids = rng.choice((2, 2, 3, 3, 4)) if depth < 2 else rng.choice((2, 3))
        for c in range(nkids):
            at = rng.uniform(0.45, 1.0) if c else 1.0
            idx = min(len(pts) - 1, int(at * (len(pts) - 1)))
            base = pts[idx]
            ang = rng.uniform(0, 2 * math.pi)
            perp = dd.cross(Vector((math.cos(ang), math.sin(ang), 0.3))).normalized()
            spreadang = rng.uniform(0.4, 1.1)
            nd = (dd * math.cos(spreadang) + perp * math.sin(spreadang)).normalized()
            if depth == 0:
                nd = (nd + Vector((0, 0, 0.3))).normalized()
            branch(base, nd, radii[idx] * rng.uniform(0.55, 0.72), length * rng.uniform(0.62, 0.82), depth + 1)
        # epiphyte ferns (polypody) on the upper side of big limbs
        if ferns and depth <= 1:
            for q in pts[1:-1]:
                if rng.random() < 0.55:
                    for f_ in range(rng.randint(2, 5)):
                        a = rng.uniform(0, 2 * math.pi)
                        fd = Vector((math.cos(a), math.sin(a), rng.uniform(0.3, 0.9))).normalized()
                        bm_frond(bm, q + Vector((0, 0, radii[0] * 0.6)), fd, rng.uniform(0.16, 0.3), 0.04, 0.6, fern_idx, 7)

    lean = Vector((rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), 1)).normalized()
    branch(Vector((0, 0, -0.3)), lean, trunk_r, trunk_h, 0)
    # root flare: buttress roots running into the moss
    for k in range(rng.randint(4, 6)):
        a = k / 5 * 2 * math.pi + rng.uniform(-0.3, 0.3)
        dd = Vector((math.cos(a), math.sin(a), 0))
        pts = [Vector((0, 0, 0.5)) + dd * trunk_r * 0.3, dd * trunk_r * 1.0 + Vector((0, 0, 0.12)), dd * trunk_r * 2.2 + Vector((0, 0, -0.02)),
               dd * trunk_r * 3.6 + Vector((0, 0, -0.12))]
        bm_tube(bm, pts, [trunk_r * 0.55, trunk_r * 0.42, trunk_r * 0.25, trunk_r * 0.1], 8, 0)
    # leaves on the outer twigs
    for (p, d) in tips:
        for k in range(int(leaf_density * rng.uniform(0.5, 1.5))):
            off = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 0.7))) * (0.14 if not holly else 0.2)
            ld = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(-0.2, 0.6))).normalized()
            s = rng.uniform(*leaf_size)
            bm_quad_leaf(bm, p + off, ld, Vector((0, 0, 1)), s * 0.6, s, leaf_mat_idx, curl=0.15)
    # ivy climbing the trunk
    if ivy:
        for k in range(int(260 * ivy)):
            z = rng.uniform(0.1, trunk_h * 0.8)
            a = rng.uniform(0, 2 * math.pi)
            p = lean * z + Vector((math.cos(a), math.sin(a), 0)) * trunk_r * 1.05
            out = Vector((math.cos(a), math.sin(a), 0))
            bm_quad_leaf(bm, p, (out + Vector((0, 0, -0.6))).normalized(), out, 0.06, 0.07, 3, curl=-0.1)
    return finish(f"Tree{seed}", bm, [HOLLYBARK if holly else OAKBARK, HOLLYLEAF if holly else OAKLEAF, FERNMAT, IVY])


print("growing trees")
OAKS = [grow_tree(100 + k, random.uniform(2.4, 3.6), random.uniform(0.34, 0.52), 1, 4, 40, leaf_size=(0.08, 0.13), ivy=random.choice((0, 0, 0.6, 1.0)))
        for k in range(6)]
YOUNG_OAKS = [grow_tree(200 + k, random.uniform(2.2, 3.0), random.uniform(0.1, 0.16), 1, 3, 18, leaf_size=(0.07, 0.11), ferns=False) for k in range(3)]
HOLLIES = [grow_tree(300 + k, random.uniform(1.4, 2.4), random.uniform(0.06, 0.1), 1, 3, 26, leaf_size=(0.05, 0.075),
                     crook=0.3, flat=0.1, ferns=False, holly=True) for k in range(3)]
print("trees done", sum(len(m_.vertices) for m_ in OAKS + YOUNG_OAKS + HOLLIES), "verts")


def place(name, me, loc, rot_z, s, tilt=0.0):
    o = link_obj(name, me)
    o.location = loc
    o.rotation_euler = (random.uniform(-tilt, tilt), random.uniform(-tilt, tilt), rot_z)
    o.scale = (s, s, s)
    return o


def road_dist(x, y):
    return abs(x - road_x(y)) - road_w(y)


def cave_clear(x, y):
    return y < 6 and abs(x) < 9


# the wood: crooked oaks thick on the valley floor, thinning up the slope to the cave, holly in the gaps
random.seed(77)
TREES = []
KEEP_CLEAR = [(road_x(37) + road_w(37) + 0.4, 37.0, 3.0), (road_x(33) + 2.5, 33.0, 3.0), (road_x(41) - road_w(41) - 2.4, 41.0, 2.5)]
tries = 0
while len(TREES) < 1100 and tries < 30000:
    tries += 1
    y = 4 + random.random() ** 1.25 * 300
    x = random.uniform(-100, 100) * (0.35 + 0.65 * smooth(5, 60, y))
    if cave_clear(x, y) or road_dist(x, y) < 1.0:
        continue
    if y < 28 and random.random() < 0.93:  # open mossy slope just below the cave: you see over the canopy
        continue
    if math.hypot(x - KIL.x, y - KIL.y) < 16:  # Kilfarrow's cleared rise
        continue
    if any(math.hypot(x - cx, y - cy) < cr for (cx, cy, cr) in KEEP_CLEAR):
        continue
    sp = 3.2 if y < 80 else 4.5
    if any((x - tx) ** 2 + (y - ty) ** 2 < sp * sp for (tx, ty) in TREES[-300:]):
        continue
    TREES.append((x, y))
    s = random.uniform(0.85, 1.35) * (1.0 + 0.4 * smooth(40, 120, y))
    place("Oak", random.choice(OAKS), (x, y, H(x, y)), random.uniform(0, 6.28), s, 0.08)
for k in range(260):
    y = 14 + random.random() ** 1.4 * 140
    x = random.uniform(-60, 60) * (0.4 + 0.6 * smooth(5, 60, y))
    if cave_clear(x, y) or road_dist(x, y) < 0.8:
        continue
    place("Holly", random.choice(HOLLIES), (x, y, H(x, y)), random.uniform(0, 6.28), random.uniform(0.9, 1.5), 0.1)
for k in range(120):
    y = 8 + random.random() * 90
    x = random.uniform(-40, 40)
    if cave_clear(x, y) or road_dist(x, y) < 1.2:
        continue
    place("YoungOak", random.choice(YOUNG_OAKS), (x, y, H(x, y)), random.uniform(0, 6.28), random.uniform(0.8, 1.2), 0.15)
print("placed", len(TREES), "oaks")

# ================================================================ boulders under moss (glacial erratics and fallen crag)
STONES = []
random.seed(12)
for k in range(10):
    bm = bmesh.new()
    sx_, sy_, sz_ = random.uniform(0.9, 1.3), random.uniform(0.7, 1.0), random.uniform(0.45, 0.8)
    for i in range(26):
        d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized() * random.uniform(0.75, 1.0)
        bm.verts.new((d.x * sx_, d.y * sy_, d.z * sz_))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.08, segments=2, affect="EDGES", clamp_overlap=True)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True)
    for vv in bm.verts:
        vv.co *= 1 + 0.07 * noise.noise(vv.co * 2.5 + Vector((k * 5.0, 0, 0)))
    STONES.append(finish(f"Boulder{k}", bm, [MOSSY_STONE]))
    for p in STONES[-1].polygons:
        p.use_smooth = True
for k in range(320):
    y = 3 + random.random() ** 1.3 * 160
    x = random.uniform(-55, 55) * (0.3 + 0.7 * smooth(3, 50, y))
    if road_dist(x, y) < 0.3 or (y < 2.5):
        continue
    s = random.uniform(0.25, 1.4) * (1.6 if random.random() < 0.08 else 1.0)
    o = place("Boulder", random.choice(STONES), (x, y, H(x, y) - s * 0.25), random.uniform(0, 6.28), s, 0.3)
# stones breaking through the road surface and its banks
for k in range(260):
    y = random.uniform(2.5, 90)
    x = road_x(y) + random.uniform(-1.0, 1.0) * (road_w(y) + 1.0)
    s = random.uniform(0.08, 0.3)
    place("RoadStone", random.choice(STONES), (x, y, H(x, y) - s * 0.35), random.uniform(0, 6.28), s, 0.4)

# ================================================================ fallen trees and rotting logs, with glowing Long Dusk fungus
random.seed(31)
logcount = 0
for k in range(90):
    y = 6 + random.random() * 120
    x = random.uniform(-45, 45) * (0.4 + 0.6 * smooth(5, 50, y))
    if road_dist(x, y) < 1.5 or cave_clear(x, y):
        continue
    a = random.uniform(0, 6.28)
    L = random.uniform(3, 9)
    r = random.uniform(0.12, 0.35)
    d = Vector((math.cos(a), math.sin(a), 0))
    pts = []
    for i in range(9):
        t = i / 8
        q = Vector((x, y, 0)) + d * L * (t - 0.5)
        q.z = H(q.x, q.y) + r * 0.6 + 0.05 * math.sin(t * 7)
        pts.append(q)
    bm = bmesh.new()
    bm_tube(bm, pts, [r * (1 - 0.3 * i / 8) for i in range(9)], 10, 0, cap=True)
    # bracket fungus and spore caps
    for i in range(random.randint(0, 9) if random.random() < 0.45 else 0):
        q = pts[random.randint(1, 7)] + Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(0.2, 0.9))).normalized() * r
        bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=4, radius=random.uniform(0.015, 0.04),
                                  matrix=Matrix.Translation(q) @ Matrix.Diagonal((1, 1, 0.45, 1)))
    me = bpy.data.meshes.new("Log")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(OAKBARK)
    me.materials.append(SPORE)
    # spheres were created after the tube; give them the glow material
    for p in me.polygons:
        p.use_smooth = True
        if p.index >= 10 * 8 + 1:  # tube sides + one cap; everything after is fungus
            p.material_index = 1
    link_obj("Log", me)
    logcount += 1

# ================================================================ ground cover: instanced clumps over a density-weighted emitter
m, n, l = mat("Grass")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeParticleInfo")
rr_ = n.new("ShaderNodeValToRGB")
rr_.color_ramp.elements[0].color = (0.05, 0.08, 0.02, 1)
rr_.color_ramp.elements[1].color = (0.26, 0.2, 0.1, 1)  # woodrush going straw in winter
l.new(pi_.outputs["Random"], rr_.inputs[0])
l.new(rr_.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.6
GRASS = m


def clump_asset(name, kind, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    if kind == "fern":  # broad buckler and hard fern: a shuttlecock of arching fronds
        for k in range(rng.randint(7, 12)):
            a = k / 10 * 2 * math.pi + rng.uniform(-0.3, 0.3)
            d = Vector((math.cos(a), math.sin(a), rng.uniform(0.9, 1.6))).normalized()
            bm_frond(bm, Vector((0, 0, 0)), d, rng.uniform(0.45, 0.8), 0.12, 0.55, 0, 13)
        mats = [FERNMAT]
    elif kind == "bracken":  # last year's bracken: tall, bent, russet
        for k in range(rng.randint(4, 7)):
            a = rng.uniform(0, 6.28)
            base = Vector((math.cos(a), math.sin(a), 0)) * rng.uniform(0, 0.35)
            d = Vector((math.cos(a), math.sin(a), rng.uniform(0.4, 1.4))).normalized()
            stem_top = base + Vector((0, 0, rng.uniform(0.4, 0.8)))
            bm_tube(bm, [base, stem_top], [0.006, 0.004], 4, 0)
            bm_frond(bm, stem_top, d, rng.uniform(0.5, 0.9), 0.2, 0.9, 0, 11)
        mats = [BRACKEN]
    elif kind == "bramble":  # arching bramble canes with leaves, wine-dark
        for k in range(rng.randint(4, 7)):
            a = rng.uniform(0, 6.28)
            d = Vector((math.cos(a), math.sin(a), 0))
            L = rng.uniform(0.8, 1.8)
            hgt = rng.uniform(0.4, 0.9)
            pts = [d * L * t + Vector((0, 0, hgt * math.sin(math.pi * min(1, t * 1.15)))) for t in [i / 10 for i in range(11)]]
            bm_tube(bm, pts, [0.011] * 11, 5, 0)
            for q in pts[2::2]:
                for s in (-1, 1):
                    bm_quad_leaf(bm, q, (d.cross(Vector((0, 0, s))) + Vector((0, 0, -0.3))).normalized(), Vector((0, 0, 1)), 0.07, 0.09, 1, 0.1)
        mats = [BRAMBLECANE, BRAMBLELEAF]
    elif kind == "bilberry":  # low twiggy shrub
        for k in range(30):
            p = Vector((rng.gauss(0, 0.15), rng.gauss(0, 0.15), 0))
            q = p + Vector((rng.gauss(0, 0.08), rng.gauss(0, 0.08), rng.uniform(0.15, 0.35)))
            bm_tube(bm, [p, q], [0.004, 0.002], 3, 0)
            for i in range(4):
                bm_quad_leaf(bm, p.lerp(q, rng.uniform(0.3, 1.0)), Vector((rng.gauss(0, 1), rng.gauss(0, 1), 0.2)).normalized(),
                             Vector((0, 0, 1)), 0.015, 0.025, 1)
        mats = [THORNBARK, FERNMAT]
    else:  # twigs and dropped branches
        for k in range(3):
            a = rng.uniform(0, 6.28)
            d = Vector((math.cos(a), math.sin(a), 0.02))
            bm_tube(bm, [Vector((0, 0, 0.02)), d * 0.5 + Vector((0, 0, 0.03)), d * 0.9 + Vector((0, 0, 0.02))], [0.015, 0.01, 0.006], 5, 0)
        mats = [OAKBARK]
    me = finish(name, bm, mats)
    o = link_obj(name, me)
    o.location = (0, 0, -60)
    return o


def scatter(name, objs, count, weight, ymax=160, xmax=70):
    col = bpy.data.collections.new(name + "Set")
    COL.children.link(col)
    for o in objs:
        COL.objects.unlink(o)
        col.objects.link(o)
        o.location = (0, 0, 0)
        o.hide_render = False
        o.data.transform(Matrix.Rotation(math.radians(90), 4, "Y"))  # local Z -> X, the axis hair instances align
    dv, df, dw = [], [], []
    nx, ny = 240, 300
    for j in range(ny + 1):
        y = 1.6 + (ymax - 1.6) * (j / ny) ** 1.5
        for i in range(nx + 1):
            x = -xmax + 2 * xmax * i / nx
            dv.append((x, y, H(x, y)))
            dw.append(max(0.0, min(1.0, weight(x, y))))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            df.append((a, a + 1, a + nx + 2, a + nx + 1))
    em = mesh_obj(name + "Emitter", dv, df)
    vg = em.vertex_groups.new(name="dens")
    for i, w in enumerate(dw):
        vg.add([i], w, "REPLACE")
    em.modifiers.new(name, "PARTICLE_SYSTEM")
    ps = em.particle_systems[0]
    st = ps.settings
    st.type = "HAIR"
    st.count = int(count * DENS)
    st.hair_length = 1.0
    st.render_type = "COLLECTION"
    st.instance_collection = col
    st.use_collection_pick_random = True
    st.particle_size = 1.0
    st.size_random = 0.5
    st.use_rotations = True
    st.rotation_mode = "OB_Z"
    st.phase_factor_random = 2.0
    st.use_emit_random = True
    ps.vertex_group_density = "dens"
    em.show_instancer_for_render = False
    bpy.context.view_layer.layer_collection.children[col.name].exclude = True
    return em


def near_trees(x, y, r=2.5):
    return 0


def off_road(x, y, m=0.4):
    return smooth(m, m + 0.8, road_dist(x, y)) * (0.0 if cave_clear(x, y) and y < 2.2 else 1.0)


print("ground cover")
ferns = [clump_asset(f"Fern{k}", "fern", 400 + k) for k in range(4)]
scatter("Ferns", ferns, 60000, lambda x, y: off_road(x, y, 0.3) * smooth(-0.2, 0.4, fbm(x, y, 0.15, 5.0)) * (0.5 + 0.5 * smooth(2, 20, y))
        * smooth(4.5, 6.5, y))  # none on the cave lip, where they showed as a row against the sky
brk = [clump_asset(f"Bracken{k}", "bracken", 500 + k) for k in range(3)]
scatter("Bracken", brk, 40000, lambda x, y: off_road(x, y, 0.6) * smooth(0.0, 0.5, fbm(x, y, 0.1, 9.0)) * (1 - 0.6 * smooth(30, 80, y))
        * smooth(4.5, 6.5, y))
bram = [clump_asset(f"Bramble{k}", "bramble", 600 + k) for k in range(3)]
ROADCAM = (road_x(31.0) - 0.5, 31.0)
scatter("Brambles", bram, 22000, lambda x, y: off_road(x, y, 0.1) * smooth(0.1, 0.4, fbm(x, y, 0.2, 13.0))
        * smooth(2.5, 4.5, math.hypot(x - ROADCAM[0], y - ROADCAM[1])))  # no jagged canes in the lens
bil = [clump_asset(f"Bilberry{k}", "bilberry", 700 + k) for k in range(2)]
scatter("Bilberry", bil, 50000, lambda x, y: off_road(x, y, 0.2) * smooth(-0.1, 0.3, -fbm(x, y, 0.25, 17.0)))
tufts = [grass_clump(f"Woodrush{k}", 26, 0.1, 0.32, 0.06, 800 + k) for k in range(4)]
scatter("Woodrush", tufts, 160000, lambda x, y: off_road(x, y, 0.0) * (0.4 + 0.6 * smooth(-0.3, 0.3, fbm(x, y, 0.3, 21.0))), ymax=90, xmax=40)
scatter("MouthFerns", [clump_asset(f"MFern{k}", "fern", 450 + k) for k in range(3)], 0,  # removed in pass 11: read as a regimented row on the lip
        lambda x, y: (0.15 + 0.85 * off_road(x, y, 0.2)) * smooth(0.8, 3.5, y) * smooth(0.0, 0.8, fbm(x, y, 0.7, 31.0) + 0.25), ymax=16, xmax=12)
random.seed(14)
for k in range(140):
    y = random.uniform(2.5, 16)
    x = random.uniform(-10, 10)
    if road_dist(x, y) < 0.2:
        continue
    s = random.uniform(0.1, 0.55)
    place("MouthStone", random.choice(STONES), (x, y, H(x, y) - s * 0.3), random.uniform(0, 6.28), s, 0.4)
twigs = [clump_asset(f"Twigs{k}", "twigs", 900 + k) for k in range(3)]
scatter("Twigs", twigs, 9000, lambda x, y: 0.4 + 0.6 * off_road(x, y, -0.6), ymax=80, xmax=35)


# ================================================================ the Long Dusk's thorn: cables of black briar as thick as a wrist,
# hung with thorns and a few glowing violet blooms, climbing the oaks and lacing over the road edges
def thorn_cable(pts, r, thorn_every=0.12, blooms=0.04, seed=0):
    rng = random.Random(seed)
    bm = bmesh.new()
    bm_tube(bm, pts, [r * (1 - 0.5 * i / (len(pts) - 1)) for i in range(len(pts))], 6, 0)
    L = 0.0
    for i in range(1, len(pts)):
        seg = pts[i] - pts[i - 1]
        L += seg.length
        nsteps = int(seg.length / thorn_every)
        for s in range(nsteps):
            q = pts[i - 1].lerp(pts[i], s / max(1, nsteps))
            out = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
            out = (out - seg.normalized() * out.dot(seg.normalized())).normalized()
            rr = r * (1 - 0.5 * i / len(pts))
            back = -seg.normalized() * 0.4
            tip = q + (out + back).normalized() * rr * rng.uniform(2.8, 4.2)
            b0 = [q + out * rr * 0.8 + seg.normalized().cross(out) * rr * 0.35 * c for c in (-1, 1)] + [q + out * rr * 0.8 + seg.normalized() * rr * 0.5]
            vs = [bm.verts.new(v) for v in b0] + [bm.verts.new(tip)]
            for tri in ((0, 1, 3), (1, 2, 3), (2, 0, 3)):
                f = bm.faces.new([vs[t] for t in tri])
                f.material_index = 0
            if rng.random() < blooms:
                bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rr * 1.6, matrix=Matrix.Translation(q + out * rr * 1.5))
                for f in bm.faces[-20:]:
                    f.material_index = 1
    me = finish("Thorn", bm, [THORNBARK, BLOOM])
    return link_obj("Thorn", me)


def wander(start, d, n, step, lift, seed, ground=True):
    pts = [start.copy()]
    cur = start.copy()
    dd = d.normalized()
    for k in range(n):
        j = Vector((noise.noise(cur * 0.7 + Vector((seed, 0, 0))), noise.noise(cur * 0.7 + Vector((0, seed, 0))), 0.0))
        dd = (dd + j * 0.6).normalized()
        cur = cur + dd * step
        if ground:
            cur.z = H(cur.x, cur.y) + lift * (0.4 + 0.6 * abs(math.sin(k * 0.5 + seed)))
        else:
            cur.z += lift
        pts.append(cur.copy())
    return pts


random.seed(41)
for k in range(34):  # along the road banks, arching and looping (kept off the road at the camera's feet)
    y = random.uniform(8, 80)
    side = random.choice((-1, 1))
    x = road_x(y) + side * (road_w(y) + random.uniform(0.2, 1.6) + (2.5 if 24 < y < 40 else 0.0))
    pts = wander(Vector((x, y, H(x, y))), Vector((random.uniform(-0.3, 0.3), random.choice((-1, 1)), 0)), 20, 0.28, 0.22, k)
    thorn_cable(pts, random.uniform(0.045, 0.07), thorn_every=0.08, seed=k)
for (x, y) in TREES[:160]:  # spiralling up the oak trunks
    if random.random() < 0.35 and y < 90:
        z0 = H(x, y)
        ph = random.uniform(0, 6.28)
        pts = [Vector((x + 0.45 * math.cos(ph + t * 1.1), y + 0.45 * math.sin(ph + t * 1.1), z0 + t * 0.32)) for t in range(14)]
        thorn_cable(pts, 0.022, seed=int(x * 10))

# ================================================================ the Kern plashing across the road: young trees half-cut and laid,
# their crowns woven together, sharpened stakes, a gap left for one man at a time
random.seed(51)
PY = 46.0
px = road_x(PY)
PLASH = Vector((px, PY, H(px, PY)))
STAKE = simple_mat("CutWood", (0.33, 0.25, 0.15, 1), 0.8, bump=0.4, bscale=40, var=0.4)
for k in range(13):
    t = (k - 6) / 6
    if abs(t) < 0.12:  # the gap
        continue
    base = PLASH + Vector((t * 5.5, random.uniform(-0.3, 0.3), 0))
    base.z = H(base.x, base.y)
    a = math.radians(random.uniform(14, 28))
    sgn = 1 if k % 2 else -1
    d = Vector((sgn * math.cos(a), random.uniform(-0.25, 0.25), math.sin(a))).normalized()
    pts = [base + Vector((0, 0, 0.35))] + [base + Vector((0, 0, 0.35)) + d * s for s in (0.6, 1.4, 2.4, 3.4)]
    lay = place("PlashTree", random.choice(YOUNG_OAKS), base + Vector((0, 0, 0.3)), 0.0, random.uniform(0.75, 0.95))
    lay.rotation_euler = (random.uniform(-0.2, 0.2), sgn * math.radians(90 - math.degrees(a)), 0.0)
    stump = tube("PlashStump", [base + Vector((0, 0, -0.2)), base + Vector((0, 0, 0.4))], 0.08, OAKBARK, segs=8)
    # pale fresh cut face showing where it was half-severed
    cut = tube("PlashCut", [base + Vector((0, 0, 0.32)), base + Vector((0, 0, 0.4)) + d * 0.08], 0.06, STAKE, segs=8)
    for s in range(random.randint(2, 4)):
        q = pts[random.randint(2, 4)]
        bd = (d + Vector((random.gauss(0, 0.7), random.gauss(0, 0.7), random.gauss(0, 0.4)))).normalized()
        tube("PlashTwig", [q, q + bd * random.uniform(0.6, 1.4)], 0.02, OAKBARK, segs=5, seed=s)
for k in range(9):  # sharpened stakes leaning toward whoever comes down the road
    t = (k - 4) / 4
    if abs(t) < 0.2:
        continue
    base = PLASH + Vector((t * 4.5, -1.4, 0))
    base.z = H(base.x, base.y)
    top = base + Vector((random.uniform(-0.2, 0.2), -0.9, 1.1))
    o = tube("Stake", [base + Vector((0, 0, -0.3)), base.lerp(top, 0.8), top], random.uniform(0.04, 0.06), STAKE, segs=6, taper=0.9)

# ================================================================ the rag tree and holy well at the roadside, just before the plashing
random.seed(61)
WX = road_x(41) - road_w(41) - 2.4
WY = 41.0
WZ = H(WX, WY)
haw = grow_tree(999, 1.7, 0.11, 1, 4, 0, ferns=False, crook=0.85, flat=0.6)
hawo = place("Hawthorn", haw, (WX, WY, WZ), 0.7, 1.15)
RAGS = [simple_mat(f"Rag{k}", c, 0.9, bump=0.3, bscale=90, var=0.4) for k, c in enumerate(
    [(0.32, 0.2, 0.035, 1), (0.17, 0.035, 0.025, 1), (0.05, 0.07, 0.11, 1), (0.16, 0.14, 0.1, 1), (0.12, 0.1, 0.07, 1), (0.2, 0.06, 0.04, 1)])]
# collect twig points of the hawthorn for tying rags
HM = Matrix.LocRotScale(hawo.location, hawo.rotation_euler.to_quaternion(), hawo.scale)
hv = [HM @ v.co for v in haw.vertices if v.co.z > 0.9]
random.seed(62)
for k in range(70):
    p = random.choice(hv)
    w = random.uniform(0.04, 0.09)
    L = random.uniform(0.25, 0.6)
    sway = Vector((random.uniform(-0.05, 0.05), random.uniform(-0.05, 0.05), 0))
    vs = []
    for i in range(5):
        t = i / 4
        c = Vector((0, 0, -L * t)) + sway * t * t
        vs += [c + Vector((w * 0.5, 0, 0)), c - Vector((w * 0.5, 0, 0))]
    fs = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(4)]
    o = mesh_obj("Rag", vs, fs, random.choice(RAGS))
    o.rotation_euler.z = random.uniform(0, 6.28)
    o.location = p
POOL = simple_mat("WellWater", (0.004, 0.006, 0.006, 1), 0.02)
for k in range(16):
    a = k / 16 * 2 * math.pi
    s = random.uniform(0.16, 0.26)
    place("WellStone", random.choice(STONES), (WX + 1.0 + 0.75 * math.cos(a), WY - 0.4 + 0.75 * math.sin(a), WZ + 0.02), random.uniform(0, 6), s, 0.3)
bpy.ops.mesh.primitive_circle_add(vertices=24, radius=0.65, fill_type="NGON", location=(WX + 1.0, WY - 0.4, WZ - 0.02))
bpy.context.object.data.materials.append(POOL)
# bullaun stone (a boulder with a worn hollow holding rainwater) and a small cross-slab
place("Bullaun", STONES[3], (WX + 2.3, WY + 0.6, WZ - 0.1), 1.0, 0.45, 0.05)
bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.11, depth=0.02, location=(WX + 2.3, WY + 0.6, WZ + 0.27))
bpy.context.object.data.materials.append(POOL)
GREYSTONE = moss_bark("Slab", 0.35, 0.8)
bpy.ops.mesh.primitive_cube_add(size=1, location=(WX + 1.0, WY + 0.75, WZ + 0.55))
slab = bpy.context.object
slab.scale = (0.42, 0.12, 1.2)
slab.rotation_euler = (0.08, 0.06, 0.25)
bm = bmesh.new()
bm.from_mesh(slab.data)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=5, use_grid_fill=True)
for vv in bm.verts:
    vv.co += vv.normal * 0.03 * noise.noise(vv.co * 6.0)
    # incised ring-headed cross on the face
    if vv.co.y < -0.45 and (abs(vv.co.x) < 0.07 and vv.co.z > -0.1 or abs(vv.co.z - 0.25) < 0.05):
        vv.co.y += 0.12
bm.to_mesh(slab.data)
bm.free()
slab.data.materials.append(GREYSTONE)
for p in slab.data.polygons:
    p.use_smooth = True

# the ogham stone by the road at the top of the slope, its edge notched with an old name
OX, OY = road_x(14) + road_w(14) + 1.0, 14.0
bpy.ops.mesh.primitive_cube_add(size=1, location=(OX, OY, H(OX, OY) + 0.85))
og = bpy.context.object
og.scale = (0.38, 0.26, 1.9)
og.rotation_euler = (0.05, -0.07, 0.6)
bm = bmesh.new()
bm.from_mesh(og.data)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=8, use_grid_fill=True)
for vv in bm.verts:
    vv.co += vv.normal * 0.04 * noise.noise(vv.co * 4.0 + Vector((2, 0, 0)))
    # notches along one arris: groups of strokes
    if vv.co.x > 0.42 and vv.co.y > 0.42 and (int((vv.co.z + 0.5) * 40) % 3 == 0) and vv.co.z > -0.25:
        vv.co.x -= 0.04
        vv.co.y -= 0.04
    vv.co.z *= 1 - 0.1 * max(0, vv.co.z)
bm.to_mesh(og.data)
bm.free()
og.data.materials.append(GREYSTONE)
for p in og.data.polygons:
    p.use_smooth = True

# ================================================================ a pilgrim who never made it: brat over a slumped body, staff, scallop
random.seed(71)
DX, DY = road_x(37) + road_w(37) + 0.4, 37.0
DZ = H(DX, DY)
BRAT = simple_mat("PilgrimBrat", (0.1, 0.11, 0.13, 1), 0.92, bump=0.5, bscale=70, var=0.5)  # faded woad wool mantle
BONE = simple_mat("Bone", (0.24, 0.21, 0.15, 1), 0.6, bump=0.3, bscale=50, var=0.3)
# body proxy: sat against a mossy boulder, knees up, head dropped forward
rock = place("PilgrimRock", STONES[5], (DX + 0.55, DY + 0.1, DZ - 0.1), 0.2, 0.7, 0.0)
proxy = []
def capsule(a, b_, r):
    bm = bmesh.new()
    pts = [a.lerp(b_, t / 6) for t in range(7)]
    bm_tube(bm, pts, [r] * 7, 10, 0, cap=True)
    me = finish("Proxy", bm, [BRAT])
    o = link_obj("Proxy", me)
    proxy.append(o)
    return o
base = Vector((DX, DY, DZ))
capsule(base + Vector((0.05, 0, 0.15)), base + Vector((0.28, 0.05, 0.75)), 0.2)  # torso leaning back on the rock
capsule(base + Vector((-0.05, 0.12, 0.12)), base + Vector((-0.45, 0.2, 0.42)), 0.09)  # thigh
capsule(base + Vector((-0.45, 0.2, 0.42)), base + Vector((-0.65, 0.22, 0.05)), 0.07)  # shin
capsule(base + Vector((-0.05, -0.15, 0.12)), base + Vector((-0.5, -0.2, 0.32)), 0.09)
capsule(base + Vector((-0.5, -0.2, 0.32)), base + Vector((-0.72, -0.25, 0.04)), 0.07)
capsule(base + Vector((0.2, 0.03, 0.8)), base + Vector((0.08, 0.02, 0.98)), 0.11)  # head bowed under the hood
brat = cloth_grid("Brat", 1.7, 1.6, 0.035, base + Vector((-0.75, -0.8, 1.25)))
brat.data.materials.append(BRAT)
simulate(brat, 45, 0.4, 12, 0.08, proxy + [rock])
for o in proxy:
    o.hide_render = True
sol = brat.modifiers.new("Th", "SOLIDIFY")
sol.thickness = 0.008
for p in brat.data.polygons:
    p.use_smooth = True
skull = bpy.data.meshes.new("Skull")
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.1)
for vv in bm.verts:
    vv.co.y *= 1.2
    if vv.co.y < -0.05 and vv.co.z < 0.0:
        vv.co.z *= 0.6
bm.to_mesh(skull)
bm.free()
skull.materials.append(BONE)
so = place("Skull", skull, (DX - 0.85, DY + 0.35, H(DX - 0.85, DY + 0.35) - 0.03), 0.4, 1.0)  # a second traveller's, older, in the moss
so.rotation_euler = (0.6, 0.2, 0.4)
tube("Staff", [Vector((DX - 0.5, DY - 0.9, DZ + 0.05)), Vector((DX + 0.4, DY + 1.0, DZ + 0.2))], 0.022, PINE, segs=6)
# scallop badge (pilgrim's token) on the mantle and a dropped satchel
bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.05, radius2=0.0, depth=0.01, location=(DX - 0.75, DY - 0.55, DZ + 0.03))
bpy.context.object.data.materials.append(BONE)
satch = place("Satchel", STONES[1], (DX + 0.6, DY + 0.5, DZ + 0.06), 0.5, 0.16)
satch.data = satch.data.copy()
satch.data.materials[0] = SACKCLOTH
# briar growing through the body
for k in range(4):
    pts = wander(Vector((DX + random.uniform(-0.3, 0.3), DY + random.uniform(-0.5, 0.5), DZ)), Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0)), 10, 0.18, 0.4, 900 + k)
    thorn_cable(pts, 0.012, 0.08, 0.1, seed=900 + k)

# ================================================================ the cave the road comes out of: a tunnel through the crag, wet rock
def rock_material(name):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], sep.inputs[0])
    big = node(n, "ShaderNodeTexNoise", Scale=0.5, Detail=8.0, Roughness=0.6)
    l.new(tc.outputs["Object"], big.inputs["Vector"])
    cr = n.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].color = (0.025, 0.027, 0.03, 1)
    cr.color_ramp.elements[1].color = (0.09, 0.085, 0.075, 1)
    e = cr.color_ramp.elements.new(0.55)
    e.color = (0.07, 0.06, 0.05, 1)
    l.new(big.outputs["Fac"], cr.inputs[0])
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (6.0, 6.0, 0.4)
    l.new(tc.outputs["Object"], mp.inputs[0])
    streak = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=4.0)
    l.new(mp.outputs[0], streak.inputs["Vector"])
    wet = node(n, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.68, "To Min": 0.85, "To Max": 0.45})
    l.new(streak.outputs["Fac"], wet.inputs[0])
    l.new(wet.outputs[0], b.inputs["Roughness"])
    up = node(n, "ShaderNodeMapRange", **{"From Min": 0.35, "From Max": 0.7})
    l.new(sep.outputs["Z"], up.inputs[0])
    mn = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=6.0)
    l.new(tc.outputs["Object"], mn.inputs["Vector"])
    mm_ = node(n, "ShaderNodeMapRange", **{"From Min": 0.42, "From Max": 0.55})
    l.new(mn.outputs["Fac"], mm_.inputs[0])
    mk = node(n, "ShaderNodeMath")
    mk.operation = "MULTIPLY"
    l.new(up.outputs[0], mk.inputs[0])
    l.new(mm_.outputs[0], mk.inputs[1])
    mix = n.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["B"].default_value = (0.06, 0.1, 0.015, 1)
    l.new(mk.outputs[0], mix.inputs["Factor"])
    l.new(cr.outputs[0], mix.inputs["A"])
    l.new(mix.outputs["Result"], b.inputs["Base Color"])
    fine = node(n, "ShaderNodeTexNoise", Scale=14.0, Detail=12.0, Roughness=0.7)
    l.new(tc.outputs["Object"], fine.inputs["Vector"])
    hsum = node(n, "ShaderNodeMath")
    hsum.operation = "MULTIPLY_ADD"
    hsum.inputs[1].default_value = 0.4
    l.new(fine.outputs["Fac"], hsum.inputs[0])
    l.new(big.outputs["Fac"], hsum.inputs[2])
    b.inputs["Specular IOR Level"].default_value = 0.12
    bp = node(n, "ShaderNodeBump", Strength=0.25, Distance=0.06)
    l.new(hsum.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


CAVEROCK = rock_material("CaveRock")


def floor_z(x, y):
    return 0.1 * fbm(x, y, 0.9, 3.0) + 0.04 * nz(x, y, 4.0, 0) - 0.015 * (y + 3)
rv, rf = [], []
NR, NL = 48, 40
for j in range(NL + 1):
    y = -14 + 19.5 * j / NL
    flare = smooth(-1.5, 3.0, y)
    horn = smooth(3.4, 5.5, y) ** 1.8
    for i in range(NR):
        a = i / NR * 2 * math.pi
        rw, rh = 2.5 + 1.1 * flare + 16 * horn, 2.6 + 0.9 * flare + 12 * horn
        rr = 1 + 0.16 * fbm(a * 2.0, y, 0.6, 4.0) + 0.06 * nz(a * 6.0, y * 3.0, 1.0, 9.0) + 0.1 * horn * nz(a * 3, y, 1.0, 5.0)
        x = math.cos(a) * rw * rr
        z = math.sin(a) * rh * rr + 1.2
        if z < 0:
            z = floor_z(x, y)  # the floor: uneven, running down to the mouth
            if y > 1.2:
                z = min(z, H(x, y) - 0.12)  # never a shelf above the slope outside
            if horn > 0.02:
                z = H(x, max(y, 1.5)) - 0.3
        rv.append((x, y, z))
for j in range(NL):
    for i in range(NR):
        a, b_ = j * NR + i, j * NR + (i + 1) % NR
        rf.append((a, a + NR, b_ + NR, b_))
cave = mesh_obj("Cave", rv, rf, CAVEROCK)
GRAVEL = simple_mat("CaveGravel", (0.05, 0.045, 0.04, 1), 0.9, bump=1.0, bscale=18, var=0.9)
cave.data.materials.append(GRAVEL)
for poly in cave.data.polygons:
    if max(cave.data.vertices[i].co.z for i in poly.vertices) < 0.05:
        poly.material_index = 1
# the crag face round the mouth, so light only comes in through the opening
cv, cf = [], []
for j in range(0):
    z = -2 + 40 * j / 40
    for i in range(81):
        x = -45 + 90 * i / 80
        e = (x / 5.9) ** 2 + ((z - 1.5) / 5.4) ** 2
        y = 3.6 + 0.9 * fbm(x, z, 0.12, 7.0) + 0.5 * nz(x, z, 0.7, 8.0)
        cv.append((x, y + 0.4 * smooth(10, 0, abs(x)) * 0, z))
for j in range(40):
    for i in range(80):
        x0 = -45 + 90 * (i + 0.5) / 80
        z0 = -2 + 40 * (j + 0.5) / 40
        if (x0 / 3.5) ** 2 + ((z0 - 1.2) / 3.3) ** 2 < 1.0:
            continue
        a = j * 81 + i
        cf.append((a, a + 1, a + 82, a + 81))

# hart's-tongue ferns and dripping moss at the lip of the cave
random.seed(81)
for k in range(90):
    a = random.uniform(0.15, math.pi - 0.15) if random.random() < 0.7 else random.uniform(math.pi + 0.2, 2 * math.pi - 0.2)
    p = Vector((math.cos(a) * 3.45, random.uniform(2.9, 3.4), math.sin(a) * 3.3 + 1.2))
    if p.z < 1.0:  # the lower ones grow at the foot of the walls, not in a line across the mouth (pass 12)
        sx = random.choice((-1, 1)) * random.uniform(2.2, 3.2)
        sy = random.uniform(-1.5, 3.0)
        p = Vector((sx, sy, floor_z(sx, sy)))
    bm = bmesh.new()
    for f_ in range(random.randint(3, 7)):
        aa = random.uniform(0, 6.28)
        d = Vector((math.cos(aa) * 0.6, random.uniform(0.3, 1.0), -0.4 if p.z > 2 else 0.6)).normalized()
        L = random.uniform(0.25, 0.5)
        bm_quad_leaf(bm, Vector((0, 0, 0)), d, Vector((0, 0, 1)), 0.06, L, 0, curl=0.2)  # strap-shaped fronds
    me = finish("HartsTongue", bm, [FERNMAT])
    o = link_obj("HartsTongue", me)
    o.location = p
for k in range(60):  # drips of moss hanging from the lintel
    a = random.uniform(0.3, math.pi - 0.3)
    p = Vector((math.cos(a) * 3.35, random.uniform(2.8, 3.3), math.sin(a) * 3.2 + 1.2))
    L = random.uniform(0.15, 0.6)
    tube("MossDrip", [p, p + Vector((random.uniform(-0.05, 0.05), 0, -L))], random.uniform(0.02, 0.05), MOSSY_STONE, segs=6, taper=0.9)
# what the traveller left at the mouth: a cairn of pilgrims' stones and a burnt-out rushlight
for k in range(26):
    s = 0.12 * (1 - k / 30)
    a = random.uniform(0, 6.28)
    rr = 0.35 * (1 - k / 26)
    place("Cairn", random.choice(STONES), (2.6 + rr * math.cos(a), 1.2 + rr * math.sin(a), 0.05 + k * 0.035), random.uniform(0, 6), s, 0.5)
cross = tube("CairnCross", [Vector((2.6, 1.2, 0.6)), Vector((2.62, 1.2, 1.4))], 0.025, DRIFT, segs=6)
tube("CairnCrossBar", [Vector((2.4, 1.2, 1.18)), Vector((2.82, 1.2, 1.2))], 0.02, DRIFT, segs=6)
bm = bmesh.new()
random.seed(15)
for k in range(800):
    y = 2.0 - random.random() ** 1.8 * 6.5
    x = random.gauss(0, 1.0)
    if abs(x) > 2.6:
        continue
    zf = floor_z(x, y) + 0.012
    a = random.uniform(0, 6.28)
    bm_quad_leaf(bm, Vector((x, y, zf)), Vector((math.cos(a), math.sin(a), random.uniform(-0.1, 0.15))).normalized(), Vector((0, 0, 1)),
                 0.05, random.uniform(0.07, 0.11), 0, curl=0.04)
LITTER = simple_mat("WetLitter", (0.14, 0.06, 0.022, 1), 0.85, bump=0.2, bscale=40, var=0.5)
LITTER.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.15
link_obj("BlownLeaves", finish("BlownLeaves", bm, [LITTER]))
bpy.ops.mesh.primitive_circle_add(vertices=40, radius=1.0, fill_type="NGON", location=(-1.1, 0.9, -0.02))
pud = bpy.context.object
pud.scale = (0.55, 0.35, 1)
for v in pud.data.vertices:
    v.co *= 1 + 0.25 * noise.noise(v.co * 2.0)
pud.data.materials.append(POOL)
pud.hide_render = True  # read as a black hole on the floor (look-and-fix pass 7)
tube("Rushlight", [Vector((1.4, -0.6, -0.12)), Vector((1.42, -0.6, 0.55))], 0.012, IRON, segs=6)
tube("RushlightClip", [Vector((1.42, -0.6, 0.55)), Vector((1.5, -0.62, 0.62))], 0.008, IRON, segs=5)
for k in range(700):  # loose scree, grit and rockfall and fallen stones on the cave floor
    sx = random.uniform(-2.6, 2.6)
    sy = random.uniform(-6, 2.0)
    big = random.random() < 0.06
    sz = random.uniform(0.25, 0.6) if big else random.uniform(0.015, 0.1) * (1 + 1.5 * (abs(sx) > 1.8))
    if big:
        sx = math.copysign(random.uniform(1.7, 2.6), sx)  # rockfall against the walls
    o = place("Scree", random.choice(STONES), (sx, sy, floor_z(sx, sy) - sz * 0.15), random.uniform(0, 6), sz, 0.12)
    o.scale.z *= 0.6  # lying flat, not standing on edge like teeth
    o.material_slots[0].link = "OBJECT"
    o.material_slots[0].material = CAVEROCK

# ================================================================ Kilfarrow far up the valley: the abbey's slender tower and gables over the trees
ABBEYSTONE = simple_mat("AbbeyStone", (0.085, 0.085, 0.08, 1), 0.85, bump=0.4, bscale=4, var=0.7)
SLATE = simple_mat("Slate", (0.05, 0.055, 0.06, 1), 0.7, bump=0.3, bscale=10, var=0.4)
kz = H(KIL.x, KIL.y)


def box(name, c, s, m_, rz=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c)
    o = bpy.context.object
    o.scale = s
    o.rotation_euler.z = rz
    o.data.materials.append(m_)
    return o


box("Nave", (KIL.x, KIL.y, kz + 4), (8, 30, 8), ABBEYSTONE)
nr = box("NaveRoof", (KIL.x, KIL.y + 3, kz + 9.6), (6.0, 24, 6.0), SLATE)
nr.rotation_euler = (0, math.radians(45), 0)
box("Transept", (KIL.x, KIL.y - 4, kz + 3.5), (22, 7, 7), ABBEYSTONE)
box("Tower", (KIL.x, KIL.y - 4, kz + 9), (7.5, 7.5, 18), ABBEYSTONE)
box("Belfry", (KIL.x, KIL.y - 4, kz + 19.5), (7.0, 7.0, 4.0), ABBEYSTONE)
DARK = simple_mat("Opening", (0.005, 0.005, 0.006, 1), 0.9)
for (dx, dy, sx, sy) in ((2.45, 0, 0.1, 0.8), (-2.45, 0, 0.1, 0.8), (0, 2.45, 0.8, 0.1), (0, -2.45, 0.8, 0.1)):
    for zz in (kz + 26.4, kz + 14, kz + 8):
        box("Loop", (KIL.x + dx * 1.45, KIL.y - 4 + dy * 1.45, zz - 6.5), (sx, sy, 1.6 if zz > kz + 20 else 0.9), DARK)
for i in range(4):
    for j in range(4):
        if i in (0, 3) or j in (0, 3):
            box("Merlon", (KIL.x - 3.0 + i * 2.0, KIL.y - 7.0 + j * 2.0, kz + 22.0), (1.1, 1.1, 1.4 + 0.6 * ((i + j) % 2)), ABBEYSTONE)
random.seed(91)
for k in range(24):  # the town's houses round the abbey
    a = random.uniform(0, 6.28)
    rr = random.uniform(14, 26)
    x, y = KIL.x + rr * math.cos(a), KIL.y + rr * math.sin(a)
    hz = H(x, y)
    w, d = random.uniform(4, 7), random.uniform(6, 10)
    box("House", (x, y, hz + 1.5), (w, d, 3.2), ABBEYSTONE, a)
    rf_ = box("Thatch", (x, y, hz + 3.6), (w * 0.75, d, w * 0.75), simple_mat("Thatch", (0.13, 0.1, 0.06, 1), 0.9, var=0.5), a)
    rf_.rotation_euler = (0, math.radians(45), a)
glow = emissive("Window", (1.0, 0.45, 0.12, 1), 6.0)
box("LitWindow", (KIL.x + 3.78, KIL.y - 4, kz + 12), (0.05, 0.6, 1.4), glow)

hv_, hf_ = [], []
for j in range(9):
    for i in range(121):
        x = -600 + 1200 * i / 120
        y = 380 + 25 * j
        hv_.append((x, y, -10 + (45 + 35 * fbm(x, 0, 0.006, 40.0) + 8 * nz(x, y, 0.03, 41.0)) * math.sin(math.pi * j / 8) ** 0.5))
for j in range(8):
    for i in range(120):
        a = j * 121 + i
        hf_.append((a, a + 1, a + 122, a + 121))
mesh_obj("FarHills", hv_, hf_, simple_mat("FarHill", (0.05, 0.055, 0.05, 1), 0.9, bump=0.2, bscale=0.05, var=0.5))

# ================================================================ a Kern camp's fire down in the wood: smoke rising through the canopy
FX, FY = -9.0, 64.0
fz = H(FX, FY)
fl = bpy.data.lights.new("CampFire", "POINT")
fl.energy = 600
fl.color = (1.0, 0.48, 0.16)
fl.shadow_soft_size = 0.4
link_obj("CampFire", fl).location = (FX, FY, fz + 0.5)
bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.35, depth=0.7, location=(FX, FY, fz + 0.35))
bpy.context.object.data.materials.append(emissive("Flame", (1.0, 0.42, 0.1, 1), 8.0))
bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=3.0, depth=34, location=(FX + 2, FY + 2, fz + 17))
smoke = bpy.context.object
sm, sn, sl = mat("Smoke")
sn.remove(sn["Principled BSDF"])
vp = sn.new("ShaderNodeVolumePrincipled")
vp.inputs["Color"].default_value = (0.6, 0.62, 0.66, 1)
stc = sn.new("ShaderNodeTexCoord")
snz = node(sn, "ShaderNodeTexNoise", Scale=2.5, Detail=6.0)
sl.new(stc.outputs["Object"], snz.inputs["Vector"])
ssep = sn.new("ShaderNodeSeparateXYZ")
sl.new(stc.outputs["Object"], ssep.inputs[0])
rad = node(sn, "ShaderNodeVectorMath")
rad.operation = "LENGTH"
cxy = sn.new("ShaderNodeCombineXYZ")
sl.new(ssep.outputs["X"], cxy.inputs["X"])
sl.new(ssep.outputs["Y"], cxy.inputs["Y"])
sl.new(cxy.outputs[0], rad.inputs[0])
rmr = node(sn, "ShaderNodeMapRange", **{"From Min": 0.2, "From Max": 0.9, "To Min": 1.0, "To Max": 0.0})
zz = node(sn, "ShaderNodeMath")
zz.operation = "MULTIPLY_ADD"
zz.inputs[1].default_value = 0.6
zz.inputs[2].default_value = 0.0
sl.new(ssep.outputs["Z"], zz.inputs[0])
radz = node(sn, "ShaderNodeMath")
radz.operation = "ADD"
sl.new(rad.outputs[1], radz.inputs[0])
sl.new(rmr.outputs[0], radz.inputs[1])
sl.new(rad.outputs[1], rmr.inputs[0])
dm = node(sn, "ShaderNodeMapRange", **{"From Min": 0.45, "From Max": 0.75, "To Min": 0.0, "To Max": 0.6})
sl.new(snz.outputs["Fac"], dm.inputs[0])
dd2 = node(sn, "ShaderNodeMath")
dd2.operation = "MULTIPLY"
sl.new(dm.outputs[0], dd2.inputs[0])
sl.new(rmr.outputs[0], dd2.inputs[1])
sl.new(dd2.outputs[0], vp.inputs["Density"])
sl.new(vp.outputs[0], sn["Material Output"].inputs["Volume"])
smoke.data.materials.append(sm)
smoke.scale = (1, 1, 1)

# ================================================================ sky, valley mist and a low cold sun raking through the canopy
world = bpy.data.worlds.new("Dusk")
sc.world = world
world.use_nodes = True
wnn, wll = world.node_tree.nodes, world.node_tree.links
bg = wnn["Background"]
sky = wnn.new("ShaderNodeTexSky")
sky.sky_type = "MULTIPLE_SCATTERING" if hasattr(sky, "sky_type") and "MULTIPLE_SCATTERING" in [e.identifier for e in sky.bl_rna.properties["sky_type"].enum_items] else sky.sky_type
try:
    sky.sun_elevation = math.radians(3.0)
    sky.sun_rotation = math.radians(70)
    sky.altitude = 200
    sky.air_density = 3.0
    sky.dust_density = 6.0
except Exception:
    pass
skymix = wnn.new("ShaderNodeMix")
skymix.data_type = "RGBA"
skymix.blend_type = "MULTIPLY"
skymix.inputs["Factor"].default_value = 0.7
skymix.inputs["B"].default_value = (0.6, 0.7, 0.85, 1)  # Long Dusk: drained, cooled
wll.new(sky.outputs[0], skymix.inputs["A"])
wll.new(skymix.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "0.35"))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 150, -5))
fog = bpy.context.object
fog.scale = (260, 300, 40)  # mist lies in the valley bottom; the oak crowns stand out of it
fm, fn2, fl2 = mat("Mist")
fn2.remove(fn2["Principled BSDF"])
fv = fn2.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.78, 0.82, 0.86, 1)
fv.inputs["Anisotropy"].default_value = 0.45
ft = fn2.new("ShaderNodeTexCoord")
fs = fn2.new("ShaderNodeSeparateXYZ")
fl2.new(ft.outputs["Object"], fs.inputs[0])
# densest low in the valley bottom, thinning with height
fzz = node(fn2, "ShaderNodeMapRange", **{"From Min": -0.4, "From Max": 0.05, "To Min": 0.03, "To Max": 0.004})
fl2.new(fs.outputs["Z"], fzz.inputs[0])
fnz = node(fn2, "ShaderNodeTexNoise", Scale=4.0, Detail=3.0)
fl2.new(ft.outputs["Object"], fnz.inputs["Vector"])
fnm = node(fn2, "ShaderNodeMapRange", **{"From Min": 0.35, "From Max": 0.7, "To Min": 0.4, "To Max": 1.4})
fl2.new(fnz.outputs["Fac"], fnm.inputs[0])
fmul = node(fn2, "ShaderNodeMath")
fmul.operation = "MULTIPLY"
fl2.new(fzz.outputs[0], fmul.inputs[0])
fl2.new(fnm.outputs[0], fmul.inputs[1])
fsc = node(fn2, "ShaderNodeMath")
fsc.operation = "MULTIPLY"
fsc.inputs[1].default_value = float(os.environ.get("FOG", "0.25"))
fl2.new(fmul.outputs[0], fsc.inputs[0])
fl2.new(fsc.outputs[0], fv.inputs["Density"])
fl2.new(fv.outputs[0], fn2["Material Output"].inputs["Volume"])
fl2.new(fn2.new("ShaderNodeBsdfTransparent").outputs[0], fn2["Material Output"].inputs["Surface"])
fog.data.materials.append(fm)
fog.visible_shadow = False

sun = bpy.data.lights.new("LowSun", "SUN")
sun.energy = float(os.environ.get("SUN", "1.6"))
sun.angle = math.radians(2.5)
sun.color = (0.86, 0.88, 0.95)  # pale, cold: the sun never clears the Dusk
link_obj("LowSun", sun).rotation_euler = (math.radians(80), 0, math.radians(200))

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "road":
    cy0 = 31.0
    co.location = (road_x(cy0) - 0.5, cy0, H(road_x(cy0), cy0) + 1.6)
    target = Vector((road_x(46) + 0.5, 46.0, H(road_x(46), 46) + 1.0))
    cam.lens = 22
else:
    co.location = (0.3, -2.6, 1.7)
    target = Vector((road_x(60) - 3, 60.0, -15.0))
    cam.lens = 18
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
if os.environ.get("SAVEBLEND"):
    bpy.ops.wm.save_as_mainfile(filepath=os.environ["SAVEBLEND"])

r = sc.render
r.engine = "CYCLES"
r.resolution_x, r.resolution_y = 1600, 900
r.resolution_percentage = int(os.environ.get("PCT", "100"))
sc.cycles.device = "CPU"
sc.cycles.samples = SAMPLES
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 6
sc.cycles.transparent_max_bounces = 16
sc.cycles.volume_bounces = 0
sc.cycles.volume_step_rate = float(os.environ.get("VSTEP", "4"))
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.6"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
