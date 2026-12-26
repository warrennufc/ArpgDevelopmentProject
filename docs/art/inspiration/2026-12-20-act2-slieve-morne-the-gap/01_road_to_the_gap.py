"""Slieve Morne, Act 2: the old drove road climbing out of the bog toward the Gap, where the unlit beacon stands.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_road_to_the_gap.py -- out.png 48
  python tools/art/inspiration/blender/post.py out.png 01_road_to_the_gap.jpg   (sleet streaks, grade, grain)
Env: CAM=wide|cairn, PCT=50 for half-size tests, VEG=1.0 scales vegetation counts, NORENDER=1 builds only.
"""
import math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Euler, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/sm/road.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "wide")
VEG = float(os.environ.get("VEG", "1.0"))
random.seed(1460)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

# ================================================================ helpers
def nz(x, y, s, o=0.0):
    return noise.noise(Vector((x * s, y * s, o)))


def fbm(x, y, s, o=0.0, oct=4):
    t, a, f = 0.0, 1.0, 1.0
    for _ in range(oct):
        t += a * nz(x, y, s * f, o + f * 1.7)
        a *= 0.5
        f *= 2.03
    return t


def smooth(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


def mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, m.node_tree.nodes, m.node_tree.links


def node(n, kind, **inputs):
    x = n.new(kind)
    for k, v in inputs.items():
        x.inputs[k].default_value = v
    return x


def link_obj(name, data, parent=None):
    o = bpy.data.objects.new(name, data)
    COL.objects.link(o)
    if parent:
        o.parent = parent
    return o


def mesh_obj(name, verts, faces, material=None, smooth_shade=True, parent=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    if smooth_shade:
        for p in me.polygons:
            p.use_smooth = True
    if material:
        me.materials.append(material)
    return link_obj(name, me, parent)


def simple_mat(name, color, rough=0.6, metal=0.0, coat=0.0, bump=0.0, bscale=30.0, var=0.0):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = color
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Coat Weight"].default_value = coat
    tc = n.new("ShaderNodeTexCoord")
    tx = node(n, "ShaderNodeTexNoise", Scale=bscale, Detail=8.0)
    l.new(tc.outputs["Object"], tx.inputs["Vector"])
    if var:
        mx = n.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.blend_type = "MULTIPLY"
        mx.inputs["Factor"].default_value = var
        mx.inputs["A"].default_value = color
        l.new(tx.outputs["Color"], mx.inputs["B"])
        l.new(mx.outputs["Result"], b.inputs["Base Color"])
    if bump:
        bp = node(n, "ShaderNodeBump", Strength=bump, Distance=0.01)
        l.new(tx.outputs["Fac"], bp.inputs["Height"])
        l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def tube(name, pts, r0, material, segs=12, seed=0, taper=0.15, parent=None, rough=0.12):
    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.new()
    rings, us, L = [], [], 0.0
    for i, p in enumerate(pts):
        if i:
            L += (p - pts[i - 1]).length
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = t.cross(Vector((0, 0, 1)))
        if a.length < 1e-3:
            a = t.cross(Vector((0, 1, 0)))
        a.normalize()
        b2 = t.cross(a)
        ring = []
        for k in range(segs):
            ang = k / segs * 2 * math.pi
            rr = r0 * (1 + rough * noise.noise(Vector((L * 2.0, ang * 0.6, seed))) - taper * i / max(1, len(pts) - 1))
            ring.append(bm.verts.new(p + (a * math.cos(ang) + b2 * math.sin(ang)) * rr))
        rings.append(ring)
        us.append(L)
    for i in range(len(rings) - 1):
        for k in range(segs):
            f = bm.faces.new((rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]))
            for lp, (uu, vv) in zip(f.loops, ((us[i], k), (us[i], k + 1), (us[i + 1], k + 1), (us[i + 1], k))):
                lp[uv_l].uv = (uu, vv / segs)
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(material)
    return link_obj(name, me, parent)


def sweep(name, pts, w, h, up, material, jag=0.0, seed=0, irregular=0.06, parent=None, bevel=True):
    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.new()
    rings, us, L = [], [], 0.0
    for i, p in enumerate(pts):
        if i:
            L += (p - pts[i - 1]).length
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = t.cross(up)
        if side.length < 1e-4:
            side = t.cross(Vector((0, 1, 0)))
        side.normalize()
        nrm = side.cross(t).normalized()
        k = 1 + irregular * noise.noise(Vector((L * 1.3, seed, 0.5)))
        ww, hh = w * k, h * (2 - k)
        ring = []
        for a, bb in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            q = p + side * a * ww * 0.5 + nrm * bb * hh * 0.5
            if jag and (i == 0 or i == len(pts) - 1):
                q = q + t * (1 if i else -1) * jag * random.uniform(-1, 1)
            ring.append(bm.verts.new(q))
        rings.append(ring)
        us.append(L)
    for i in range(len(rings) - 1):
        for c in range(4):
            f = bm.faces.new((rings[i][c], rings[i][(c + 1) % 4], rings[i + 1][(c + 1) % 4], rings[i + 1][c]))
            for lp, (uu, vv) in zip(f.loops, ((us[i], c), (us[i], c + 1), (us[i + 1], c + 1), (us[i + 1], c))):
                lp[uv_l].uv = (uu, vv * 0.25)
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = link_obj(name, me, parent)
    if bevel:
        bv = o.modifiers.new("Bevel", "BEVEL")
        bv.width = min(w, h) * 0.18
        bv.segments = 2
        bv.limit_method = "ANGLE"
    me.materials.append(material)
    return o


def curve_obj(name, pts, radius, material, parent=None, cyclic=False):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 2
    sp = cu.splines.new("POLY")
    sp.use_cyclic_u = cyclic
    sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts):
        p.co = (q[0], q[1], q[2], 1)
    cu.materials.append(material)
    return link_obj(name, cu, parent)


def catenary(a, b, sag, n=24):
    return [a.lerp(b, i / (n - 1)) - Vector((0, 0, sag * 4 * (i / (n - 1)) * (1 - i / (n - 1)))) for i in range(n)]




def ridged(x, y, s, o=0.0, oct=5):
    t, a, f = 0.0, 1.0, 1.0
    for _ in range(oct):
        t += a * (1 - abs(nz(x, y, s * f, o + f * 2.3)))
        a *= 0.5
        f *= 2.1
    return t


def gwood(name, dark, light, scale=(0.5, 18.0, 18.0), wet=0.0):
    """Weathered timber: streaky grain, cracks, a per-object tone shift so no two pieces match."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale
    l.new(tc.outputs["UV"], mp.inputs[0])
    grain = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=10.0, Roughness=0.65, Distortion=0.4)
    l.new(mp.outputs[0], grain.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = dark
    ramp.color_ramp.elements[1].color = light
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[1].position = 0.75
    l.new(grain.outputs["Fac"], ramp.inputs[0])
    oi = n.new("ShaderNodeObjectInfo")
    hsv = n.new("ShaderNodeHueSaturation")
    vmr = node(n, "ShaderNodeMapRange", **{"To Min": 0.7, "To Max": 1.3})
    l.new(oi.outputs["Random"], vmr.inputs[0])
    l.new(vmr.outputs[0], hsv.inputs["Value"])
    l.new(ramp.outputs[0], hsv.inputs["Color"])
    l.new(hsv.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.75 - 0.4 * wet
    cracks = node(n, "ShaderNodeTexVoronoi", Scale=2.0)
    cracks.feature = "DISTANCE_TO_EDGE"
    l.new(mp.outputs[0], cracks.inputs["Vector"])
    hadd = node(n, "ShaderNodeMath")
    hadd.operation = "MULTIPLY_ADD"
    hadd.inputs[1].default_value = 1.5
    l.new(cracks.outputs["Distance"], hadd.inputs[0])
    l.new(grain.outputs["Fac"], hadd.inputs[2])
    bump = node(n, "ShaderNodeBump", Strength=0.5, Distance=0.006)
    l.new(hadd.outputs[0], bump.inputs["Height"])
    l.new(bump.outputs[0], b.inputs["Normal"])
    return m


# ================================================================ the land: a glacial valley of blanket bog climbing to a gap
# Camera stands on the drove road near (0, 0). The valley runs north (+Y) up to the Gap at y ~ 1650,
# between two granite summits. Behind the camera the road falls away toward the lowlands and the sea.
GAP_Y = 1650.0


def vc(y):  # valley centre line
    return 40.0 * math.sin(y / 700.0)


def rx(y):  # the drove road, wandering across the valley floor
    return 3.0 * math.sin(y / 25.0) + 12.0 * math.sin(y / 160.0) + vc(y)


def floor_h(y):
    if y < 0:
        return 0.035 * y
    if y < GAP_Y:
        return 0.02 * y + 170.0 * smooth(650.0, GAP_Y, y)
    return floor_h(GAP_Y - 1) - 0.08 * (y - GAP_Y)


def halfw(y):
    if y < 0:
        return 260.0 - 0.15 * y
    return 260.0 - 205.0 * smooth(400.0, GAP_Y, y)


LAKE = Vector((-105.0, 430.0, 0.0))
LAKE_R = 58.0
CUT_X0, CUT_X1, CUT_Y0 = 4.2, 22.0, 3.0


def bank_y(x):  # the face of the turf bank, facing the road and camera
    return 9.0 + 0.7 * math.sin(x * 0.55) + 0.25 * math.sin(x * 2.1)


HUT = Vector((-12.5, 21.5, 0))
CAIRN = Vector((-3.3, 6.6, 0))
CLAMP = Vector((6.2, -0.6, 0))
POOLS = [(-6.5, 12.0, 1.6), (-9.0, 24.0, 2.6), (-3.8, 31.0, 1.2), (8.5, 30.0, 2.0), (-14.0, 7.5, 1.1),
         (13.0, 42.0, 2.8), (-18.0, 38.0, 2.2), (2.6, 46.0, 1.4)]


def H0(x, y, fine=True):
    d = abs(x - vc(y))
    w = halfw(y)
    wall = 440.0 * smooth(w * 0.7, w + 480.0, d) ** 1.5
    rock = smooth(w * 0.8, w + 160.0, d)
    h = floor_h(y) + wall
    h += rock * 75.0 * (ridged(x, y, 0.005, 1.0) - 1.0)
    h += (1 - rock) * smooth(w * 0.45, w * 0.8, d) * 9.0 * (fbm(x, y, 0.01, 8.0) + 0.6)  # moraine banks along the foot
    # the two summits either side of the Gap, and lesser peaks down the valley sides
    for (px, py, amp, sg) in ((-340.0, 1760.0, 330.0, 260.0), (370.0, 1500.0, 380.0, 240.0), (-420.0, 900.0, 160.0, 300.0),
                              (430.0, 700.0, 120.0, 260.0), (520.0, 2300.0, 300.0, 420.0), (-560.0, 2500.0, 260.0, 400.0)):
        r2 = ((x - px) ** 2 + (y - py) ** 2) / (sg * sg)
        h += amp * math.exp(-r2) * (0.85 + 0.25 * ridged(x, y, 0.008, 7.0) / 1.9)
    # the floor: hummocky blanket bog, drumlins of moraine
    h += (1 - rock) * (3.2 * fbm(x, y, 0.012, 2.0) + 1.0 * fbm(x, y, 0.06, 3.0))
    h += rock * (7.0 * (ridged(x, y, 0.03, 12.0, 3) - 1.2) + 2.0 * fbm(x, y, 0.05, 13.0, 2))
    if fine:
        h += 0.22 * fbm(x, y, 0.35, 4.0) + 0.05 * nz(x, y, 2.4, 5.0)
    # corrie lake hollow
    dl = math.hypot(x - LAKE.x, y - LAKE.y)
    h -= 7.0 * (1 - smooth(0.0, LAKE_R * 1.15, dl))
    # the road: a shallow trodden hollow with two ruts
    dr = abs(x - rx(y))
    if y > -400:
        h -= 0.28 * (1 - smooth(0.6, 2.4, dr))
        h -= 0.07 * (1 - smooth(0.0, 0.25, abs(dr - 0.75)))
    return h


def H(x, y, fine=True):
    h = H0(x, y, fine)
    # turf cutting: the cut-over floor is lowered 1.3 m behind a near-vertical bank face
    if CUT_X0 - 1.5 < x < CUT_X1 + 2 and CUT_Y0 - 3 < y < 14:
        by = bank_y(x)
        edge = smooth(CUT_X0 - 1.2, CUT_X0 + 0.3, x) * (1 - smooth(CUT_X1, CUT_X1 + 1.5, x))
        inside = smooth(CUT_Y0 - 2.5, CUT_Y0, y) * (1 - smooth(by - 0.06, by + 0.06, y))
        h -= 1.3 * edge * inside
        h += 0.06 * edge * inside * nz(x, y, 1.5, 9.0)
    for (px, py, pr) in POOLS:
        dp = math.hypot(x - px, (y - py) * 1.3)
        h -= 0.35 * (1 - smooth(pr * 0.6, pr * 1.15, dp))
    return h


def grid(name, X0, X1, Y0, Y1, NX, NY, py=1.0, fine=True, sink=None):
    verts, faces = [], []
    for j in range(NY + 1):
        y = Y0 + (Y1 - Y0) * (j / NY) ** py
        for i in range(NX + 1):
            x = X0 + (X1 - X0) * i / NX
            z = H(x, y, fine)
            if sink and sink[0] < x < sink[1] and sink[2] < y < sink[3]:
                z -= 2.5
            verts.append((x, y, z))
    for j in range(NY):
        for i in range(NX):
            a = j * (NX + 1) + i
            faces.append((a, a + 1, a + NX + 2, a + NX + 1))
    return mesh_obj(name, verts, faces)


NEAR = (-46.0, 46.0, -8.0, 58.0)
near = grid("NearBog", NEAR[0], NEAR[1], NEAR[2], NEAR[3], 700, 500)
mid = grid("Valley", -1500, 1500, -3500, 4200, 900, 1300, py=1.0, fine=False,
           sink=(NEAR[0] + 1.5, NEAR[1] - 1.5, NEAR[2] + 1.5, NEAR[3] - 1.5))
# finer valley floor between the near patch and the lake so the bog keeps its hummocks
midnear = grid("ValleyFloor", -260, 260, 40, 900, 520, 430, py=1.0, fine=True,
               sink=(NEAR[0] + 1.5, NEAR[1] - 1.5, NEAR[2] + 1.5, NEAR[3] - 1.5))
for v in mid.data.vertices:  # tuck the coarse land under the finer floor where they overlap
    if -258 < v.co.x < 258 and 42 < v.co.y < 898:
        v.co.z -= 0.8

# masks painted as vertex colours on the near patch: peat (cut faces, road), snow (lie in hollows), wet
pc = near.data.color_attributes.new("mask", "FLOAT_COLOR", "POINT")
wa = near.data.attributes.new("wet", "FLOAT", "POINT")
for i, v in enumerate(near.data.vertices):
    x, y, z = v.co
    cut = 0.0
    if CUT_X0 - 0.5 < x < CUT_X1 + 0.5 and CUT_Y0 - 1.0 < y < bank_y(x) + 0.3:
        cut = 1.0
    dr = abs(x - rx(y))
    road = 1 - smooth(0.7, 1.6, dr)
    rut = 1 - smooth(0.12, 0.32, abs(dr - 0.75))
    puddle = smooth(0.05, 0.25, fbm(x, y, 0.45, 61.0))
    hollow = H0(x, y) - z if not cut else 0.0
    near_bank = 1.0 if (CUT_X0 - 1.0 < x < CUT_X1 + 1.0 and CUT_Y0 - 1.5 < y < bank_y(x) + 0.8) else 0.0
    snow = smooth(0.42, 0.62, fbm(x, y, 0.09, 21.0) + 0.45 * fbm(x, y, 0.6, 22.0) + 0.004 * y) * (1 - road) * (1 - near_bank)
    wet = max(road * (0.25 + 0.75 * max(rut * 0.7, puddle)), smooth(0.08, 0.3, hollow))
    pc.data[i].color = (cut, road, snow, 1.0)
    wa.data[i].value = wet


def ground_material(name, use_mask):
    """Winter blanket bog: straw moor grass, purple-brown heather, red and green sphagnum, black peat,
    lying snow; on the valley walls, scree and pink-grey granite, snow above the snowline."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sep.inputs[0])
    nsep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], nsep.inputs[0])

    def mix(a, bcol, fac, blend="MIX"):
        x = n.new("ShaderNodeMix")
        x.data_type = "RGBA"
        x.blend_type = blend
        if isinstance(a, tuple):
            x.inputs["A"].default_value = a
        else:
            l.new(a, x.inputs["A"])
        if isinstance(bcol, tuple):
            x.inputs["B"].default_value = bcol
        else:
            l.new(bcol, x.inputs["B"])
        if isinstance(fac, float):
            x.inputs["Factor"].default_value = fac
        else:
            l.new(fac, x.inputs["Factor"])
        return x.outputs["Result"]

    def noise_at(scale, detail=6.0, o=0.0):
        mp = n.new("ShaderNodeMapping")
        mp.inputs["Location"].default_value = (o, o * 1.3, o * 0.7)
        l.new(tc.outputs["Object"], mp.inputs[0])
        t = node(n, "ShaderNodeTexNoise", Scale=scale, Detail=detail, Roughness=0.6)
        l.new(mp.outputs[0], t.inputs["Vector"])
        return t

    def mr(src, a, b_, lo=0.0, hi=1.0):
        x = node(n, "ShaderNodeMapRange", **{"From Min": a, "From Max": b_, "To Min": lo, "To Max": hi})
        l.new(src, x.inputs[0])
        return x.outputs[0]

    # bog floor: patches of straw grass, heather, sphagnum
    n1, n2, n3 = noise_at(0.35, 8, 0.0), noise_at(1.7, 6, 3.0), noise_at(9.0, 4, 7.0)
    straw = mix((0.36, 0.27, 0.13, 1), (0.5, 0.4, 0.21, 1), n3.outputs["Fac"])
    heather = mix((0.10, 0.065, 0.06, 1), (0.17, 0.10, 0.10, 1), n3.outputs["Fac"])
    bog = mix(straw, heather, mr(n1.outputs["Fac"], 0.47, 0.56))
    sph_r = mix((0.24, 0.06, 0.04, 1), (0.33, 0.13, 0.06, 1), n3.outputs["Fac"])
    sph_g = mix((0.13, 0.16, 0.05, 1), (0.25, 0.27, 0.09, 1), n3.outputs["Fac"])
    sph = mix(sph_r, sph_g, mr(n2.outputs["Fac"], 0.45, 0.55))
    bog = mix(bog, sph, mr(n2.outputs["Fac"], 0.62, 0.68))
    # valley walls: scree and granite, pink-grey, lichened
    slope = mr(nsep.outputs["Z"], 0.9, 0.6)
    gran = mix((0.12, 0.115, 0.11, 1), (0.33, 0.3, 0.29, 1), noise_at(0.08, 8, 11.0).outputs["Fac"])
    gran = mix(gran, (0.31, 0.31, 0.24, 1), mr(noise_at(4.0, 4, 13.0).outputs["Fac"], 0.55, 0.7, 0.0, 0.5))
    hill = mix((0.27, 0.2, 0.11, 1), (0.13, 0.085, 0.07, 1), mr(noise_at(0.02, 6, 17.0).outputs["Fac"], 0.42, 0.6))
    upland = mix(hill, gran, slope)
    lowmix = mr(sep.outputs["Z"], 14.0, 40.0)
    base = mix(bog, upland, lowmix)
    base = mix(base, gran, mr(slope, 0.5, 1.0) if False else slope)
    # snow: above a ragged snowline on the flatter faces, streaks in gullies
    snz = noise_at(0.015, 8, 19.0)
    line = n.new("ShaderNodeMath")
    line.operation = "MULTIPLY_ADD"
    line.inputs[1].default_value = 90.0
    l.new(snz.outputs["Fac"], line.inputs[0])
    l.new(sep.outputs["Z"], line.inputs[2])
    snowh = mr(line.outputs[0], 150.0, 175.0)
    flat = mr(nsep.outputs["Z"], 0.62, 0.8)
    smul = n.new("ShaderNodeMath")
    smul.operation = "MULTIPLY"
    l.new(snowh, smul.inputs[0])
    l.new(flat, smul.inputs[1])
    snowtot = smul.outputs[0]
    roughv = None
    wetv = None
    if use_mask:
        at = n.new("ShaderNodeAttribute")
        at.attribute_name = "mask"
        ms = n.new("ShaderNodeSeparateColor")
        l.new(at.outputs["Color"], ms.inputs[0])
        peat = mix((0.035, 0.024, 0.018, 1), (0.075, 0.05, 0.035, 1), noise_at(3.0, 8, 23.0).outputs["Fac"])
        # spade marks: horizontal bands on the bank face
        wav = node(n, "ShaderNodeTexWave", Scale=6.0, Distortion=1.5, **{"Detail": 2.0})
        wav.bands_direction = "Z"
        l.new(tc.outputs["Object"], wav.inputs["Vector"])
        peat = mix(peat, (0.02, 0.014, 0.01, 1), mr(wav.outputs["Fac"], 0.6, 0.9, 0.0, 0.6))
        mud = mix((0.06, 0.048, 0.035, 1), (0.13, 0.11, 0.085, 1), noise_at(2.0, 8, 29.0).outputs["Fac"])
        stones = node(n, "ShaderNodeTexVoronoi", Scale=9.0)
        l.new(tc.outputs["Object"], stones.inputs["Vector"])
        mud = mix(mud, (0.15, 0.14, 0.13, 1), mr(stones.outputs["Distance"], 0.12, 0.05, 0.0, 0.6))
        base = mix(base, mud, ms.outputs["Green"])
        base = mix(base, peat, ms.outputs["Red"])
        snowp = mr(ms.outputs["Blue"], 0.0, 1.0)
        sadd = n.new("ShaderNodeMath")
        sadd.operation = "MAXIMUM"
        l.new(snowtot, sadd.inputs[0])
        l.new(snowp, sadd.inputs[1])
        snowtot = sadd.outputs[0]
        wat = n.new("ShaderNodeAttribute")
        wat.attribute_name = "wet"
        wetv = wat.outputs["Fac"]
    snowc = mix((0.56, 0.59, 0.64, 1), (0.74, 0.76, 0.8, 1), noise_at(5.0, 4, 31.0).outputs["Fac"])
    col = mix(base, snowc, snowtot)
    if wetv is not None:
        col = mix(col, (0.0, 0.0, 0.0, 1), mr(wetv, 0.0, 1.0, 0.0, 0.35), "MULTIPLY")
        rg = mr(wetv, 0.0, 1.0, 0.85, 0.18)
        l.new(rg, b.inputs["Roughness"])
    else:
        b.inputs["Roughness"].default_value = 0.85
    l.new(col, b.inputs["Base Color"])
    bp = node(n, "ShaderNodeBump", Strength=0.35, Distance=0.03)
    l.new(n2.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


near.data.materials.append(ground_material("NearGround", True))
GROUND = ground_material("Ground", False)
mid.data.materials.append(GROUND)
midnear.data.materials.append(GROUND)

# ================================================================ water: the corrie lake and the bog pools
WATER = simple_mat("Water", (0.03, 0.018, 0.008, 1), 0.07, bump=0.05, bscale=4)
WATER.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.333
lake_z = min(H0(LAKE.x + LAKE_R * 1.08 * math.cos(a), LAKE.y + LAKE_R * 1.08 * math.sin(a), False) for a in [k * 0.1 for k in range(63)]) - 0.3
bpy.ops.mesh.primitive_circle_add(vertices=96, radius=LAKE_R * 1.1, fill_type="NGON", location=(LAKE.x, LAKE.y, lake_z))
bpy.context.object.data.materials.append(WATER)
for (px, py, pr) in POOLS:
    z = H0(px, py) - 0.12
    bpy.ops.mesh.primitive_circle_add(vertices=40, radius=pr * 1.05, fill_type="NGON", location=(px, py, z))
    o = bpy.context.object
    o.scale = (1.0, 1 / 1.3, 1.0)
    o.data.materials.append(WATER)

# ================================================================ granite: boulders, erratics, the stones of walls and cairns
def granite_material(name, snowcap=True):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    oi = n.new("ShaderNodeObjectInfo")
    mp = n.new("ShaderNodeMapping")
    l.new(tc.outputs["Object"], mp.inputs[0])
    l.new(oi.outputs["Random"], mp.inputs["Location"])
    speck = node(n, "ShaderNodeTexVoronoi", Scale=140.0)
    l.new(mp.outputs[0], speck.inputs["Vector"])
    g = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=10.0, Roughness=0.7)
    l.new(mp.outputs[0], g.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.1, 0.092, 0.088, 1)
    ramp.color_ramp.elements[1].color = (0.33, 0.3, 0.285, 1)  # pinkish grey Mourne granite
    l.new(g.outputs["Fac"], ramp.inputs[0])
    sp = n.new("ShaderNodeMix")
    sp.data_type = "RGBA"
    sp.inputs["B"].default_value = (0.05, 0.05, 0.05, 1)  # biotite flecks
    smr = node(n, "ShaderNodeMapRange", **{"From Min": 0.12, "From Max": 0.05, "To Max": 0.7})
    l.new(speck.outputs["Distance"], smr.inputs[0])
    l.new(smr.outputs[0], sp.inputs["Factor"])
    l.new(ramp.outputs[0], sp.inputs["A"])
    # lichen: crusts of pale grey-green and mustard, never the hostile green
    lic = node(n, "ShaderNodeTexNoise", Scale=6.0, Detail=8.0)
    l.new(mp.outputs[0], lic.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.63, "From Max": 0.67, "To Max": 0.8})
    l.new(lic.outputs["Fac"], lm.inputs[0])
    lc = n.new("ShaderNodeMix")
    lc.data_type = "RGBA"
    lc.inputs["A"].default_value = (0.42, 0.43, 0.36, 1)
    lc.inputs["B"].default_value = (0.42, 0.36, 0.14, 1)
    l.new(g.outputs["Fac"], lc.inputs["Factor"])
    lmix = n.new("ShaderNodeMix")
    lmix.data_type = "RGBA"
    l.new(lm.outputs[0], lmix.inputs["Factor"])
    l.new(sp.outputs["Result"], lmix.inputs["A"])
    l.new(lc.outputs["Result"], lmix.inputs["B"])
    out = lmix.outputs["Result"]
    # dark wet foot and moss where it meets the bog
    geo = n.new("ShaderNodeNewGeometry")
    nsep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], nsep.inputs[0])
    lsep = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], lsep.inputs[0])
    foot = node(n, "ShaderNodeMapRange", **{"From Min": 0.05, "From Max": -0.25})
    l.new(lsep.outputs["Z"], foot.inputs[0])
    fm = n.new("ShaderNodeMix")
    fm.data_type = "RGBA"
    fm.inputs["B"].default_value = (0.06, 0.07, 0.03, 1)
    l.new(foot.outputs[0], fm.inputs["Factor"])
    l.new(out, fm.inputs["A"])
    out = fm.outputs["Result"]
    if snowcap:
        sn = node(n, "ShaderNodeMapRange", **{"From Min": 0.72, "From Max": 0.86})
        snn = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=4.0)
        l.new(mp.outputs[0], snn.inputs["Vector"])
        add = node(n, "ShaderNodeMath")
        add.operation = "MULTIPLY_ADD"
        add.inputs[1].default_value = 0.35
        l.new(snn.outputs["Fac"], add.inputs[0])
        l.new(nsep.outputs["Z"], add.inputs[2])
        l.new(add.outputs[0], sn.inputs[0])
        sm = n.new("ShaderNodeMix")
        sm.data_type = "RGBA"
        sm.inputs["B"].default_value = (0.66, 0.68, 0.72, 1)
        msn = node(n, "ShaderNodeMath")
        msn.operation = "MULTIPLY"
        l.new(sn.outputs[0], msn.inputs[0])
        l.new(oi.outputs["Random"], msn.inputs[1])  # only some stones hold snow
        msg = node(n, "ShaderNodeMath")
        msg.operation = "GREATER_THAN"
        msg.inputs[1].default_value = 0.35
        l.new(oi.outputs["Random"], msg.inputs[0])
        msn2 = node(n, "ShaderNodeMath")
        msn2.operation = "MULTIPLY"
        l.new(sn.outputs[0], msn2.inputs[0])
        l.new(msg.outputs[0], msn2.inputs[1])
        l.new(msn2.outputs[0], sm.inputs["Factor"])
        l.new(out, sm.inputs["A"])
        out = sm.outputs["Result"]
    l.new(out, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.8
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.02)
    l.new(g.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


GRANITE = granite_material("Granite")
GRANITE_WALL = granite_material("GraniteWall", snowcap=False)


def stone_mesh(name, seed, sx=1.0, sy=0.8, sz=0.6, sub=3, block=0.35, material=None, cutlo=0.55, nplanes=5):
    """A weathered granite stone: rounded block with joint faces, flat-ish bottom, origin at its base."""
    random.seed(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    planes = [Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-0.6, 1))).normalized() for _ in range(nplanes)]
    cut = [random.uniform(cutlo, cutlo + 0.3) for _ in planes]
    for v in bm.verts:
        p = v.co.copy()
        for pl, c in zip(planes, cut):  # joint planes: granite splits into blocks
            d = p.dot(pl)
            if d > c:
                p -= pl * (d - c) * (1 - block * 0.2)
        p *= 1 + 0.18 * (1 - block * 0.5) * noise.noise(p * 1.6 + Vector((seed, 0, 0))) + 0.035 * noise.noise(p * 5 + Vector((0, seed, 0)))
        p.x *= sx
        p.y *= sy
        p.z = (max(p.z, -0.35) + 0.35) * sz
        v.co = p
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    me.materials.append(material or GRANITE)
    return me


STONES = [stone_mesh(f"Stone{k}", 100 + k, random.uniform(0.8, 1.3), random.uniform(0.6, 1.0), random.uniform(0.45, 0.8)) for k in range(8)]
WALLSTONES = [stone_mesh(f"WallStone{k}", 200 + k, 1.0, random.uniform(0.55, 0.8), random.uniform(0.35, 0.5), sub=2, material=GRANITE_WALL) for k in range(8)]


def hidden_collection(name, objs):
    c = bpy.data.collections.new(name)
    COL.children.link(c)
    for o in objs:
        c.objects.link(o)
        o.location = (0, 0, 0)
    bpy.context.view_layer.layer_collection.children[name].exclude = True
    return c


rock_objs = []
for k, me in enumerate(STONES):
    o = bpy.data.objects.new(f"RockSrc{k}", me)
    o.location = (0, 0, 0)
    rock_objs.append(o)
ROCKS = hidden_collection("Rocks", rock_objs)
COBBLE = simple_mat("Cobble", (0.1, 0.095, 0.09, 1), 0.35, bump=0.5, bscale=40, var=0.6)
PEBBLES = hidden_collection("Pebbles", [bpy.data.objects.new(f"PebSrc{k}", stone_mesh(f"Peb{k}", 250 + k, 1.0, 0.8, 0.5, sub=2, material=COBBLE)) for k in range(6)])


# ================================================================ plants
def plant_material(name, c0, c1, c2, tip, trans=0.2, rough=0.6):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    pi_ = n.new("ShaderNodeObjectInfo")
    rr = n.new("ShaderNodeValToRGB")
    rr.color_ramp.elements[0].color = c0
    rr.color_ramp.elements[1].color = c1
    e = rr.color_ramp.elements.new(0.5)
    e.color = c2
    vn = node(n, "ShaderNodeTexNoise", Scale=40.0, Detail=2.0)
    tc = n.new("ShaderNodeTexCoord")
    l.new(tc.outputs["Object"], vn.inputs["Vector"])
    add = node(n, "ShaderNodeMath")
    add.operation = "MULTIPLY_ADD"
    add.inputs[1].default_value = 0.5
    l.new(vn.outputs["Fac"], add.inputs[0])
    pinfo = n.new("ShaderNodeParticleInfo")
    l.new(pinfo.outputs["Random"], add.inputs[2])
    fr = node(n, "ShaderNodeMath")
    fr.operation = "FRACT"
    l.new(add.outputs[0], fr.inputs[0])
    l.new(fr.outputs[0], rr.inputs[0])
    sepg = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sepg.inputs[0])
    tipm = node(n, "ShaderNodeMapRange", **{"From Min": 0.15, "From Max": 0.7, "To Max": 0.7})
    l.new(sepg.outputs["Z"], tipm.inputs[0])
    tipc = n.new("ShaderNodeMix")
    tipc.data_type = "RGBA"
    tipc.inputs["B"].default_value = tip
    l.new(tipm.outputs[0], tipc.inputs["Factor"])
    l.new(rr.outputs[0], tipc.inputs["A"])
    l.new(tipc.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    tr = n.new("ShaderNodeBsdfTranslucent")
    l.new(tipc.outputs["Result"], tr.inputs["Color"])
    msh = n.new("ShaderNodeMixShader")
    msh.inputs["Fac"].default_value = trans
    l.new(b.outputs[0], msh.inputs[1])
    l.new(tr.outputs[0], msh.inputs[2])
    l.new(msh.outputs[0], n["Material Output"].inputs["Surface"])
    return m


# winter moor grass (purple moor-grass and deer grass, bleached straw with dead tips)
MOOR = plant_material("MoorGrass", (0.34, 0.25, 0.12, 1), (0.5, 0.41, 0.24, 1), (0.42, 0.3, 0.15, 1), (0.55, 0.48, 0.34, 1))
# ling heather out of flower: wiry stems, dark purple-brown with dull olive shoots
HEATH = plant_material("Heather", (0.09, 0.05, 0.05, 1), (0.16, 0.13, 0.07, 1), (0.13, 0.07, 0.07, 1), (0.2, 0.12, 0.12, 1), 0.08, 0.7)
# soft rush: dull green stems, browning tips
RUSH = plant_material("Rush", (0.1, 0.13, 0.05, 1), (0.17, 0.18, 0.08, 1), (0.13, 0.15, 0.06, 1), (0.3, 0.24, 0.13, 1))
# dead bracken: red-brown, kept dark and dusty so it never reads as ember orange
BRACK = plant_material("Bracken", (0.17, 0.075, 0.04, 1), (0.26, 0.14, 0.07, 1), (0.21, 0.1, 0.05, 1), (0.22, 0.13, 0.08, 1), 0.15, 0.7)


def blades(name, nb, hmin, hmax, spread, wmin, wmax, lean0, lean1, material, seed, segs=6, curl=1.8):
    random.seed(seed)
    bm = bmesh.new()
    for _ in range(nb):
        a = random.uniform(0, 6.28)
        lean = random.uniform(lean0, lean1)
        h = random.uniform(hmin, hmax)
        w = random.uniform(wmin, wmax)
        r = random.uniform(0, spread) ** 0.7 * spread ** 0.3
        base = Vector((math.cos(a) * r, math.sin(a) * r, -0.02))
        d = Vector((math.cos(a + random.uniform(-0.6, 0.6)), math.sin(a + random.uniform(-0.6, 0.6)), 0))
        side = Vector((-d.y, d.x, 0))
        prev = None
        for k in range(segs + 1):
            t = k / segs
            p = base + d * lean * h * t ** curl + Vector((0, 0, h * t * (1 - 0.3 * lean * t)))
            ww = w * (1 - t * 0.9) + 0.0004
            v1, v2 = bm.verts.new(p + side * ww), bm.verts.new(p - side * ww)
            if prev:
                bm.faces.new((prev[0], prev[1], v2, v1))
            prev = (v1, v2)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    return bpy.data.objects.new(name, me)


def heather_bush(name, seed):
    """Ling: a low dome of wiry, branching stems with tiny scale leaves (as thin forked blades)."""
    random.seed(seed)
    bm = bmesh.new()
    R = random.uniform(0.18, 0.32)
    for _ in range(140):
        a = random.uniform(0, 6.28)
        r = R * random.random() ** 0.6
        top = R * 0.9 * (1 - (r / R) ** 2) ** 0.5 + 0.04
        base = Vector((math.cos(a) * r * 0.5, math.sin(a) * r * 0.5, -0.02))
        tipp = Vector((math.cos(a) * r, math.sin(a) * r, top * random.uniform(0.7, 1.1)))
        dirv = (tipp - base)
        side = dirv.cross(Vector((0, 0, 1)))
        if side.length < 1e-4:
            side = Vector((1, 0, 0))
        side.normalize()
        w = random.uniform(0.003, 0.006)
        prev = None
        for k in range(5):
            t = k / 4
            p = base + dirv * t + Vector((0, 0, 0.03 * math.sin(t * 3.1)))
            ww = w * (1.4 - t)
            v1, v2 = bm.verts.new(p + side * ww), bm.verts.new(p - side * ww)
            if prev:
                bm.faces.new((prev[0], prev[1], v2, v1))
            prev = (v1, v2)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(HEATH)
    return bpy.data.objects.new(name, me)


def bracken_frond(name, seed):
    random.seed(seed)
    bm = bmesh.new()
    for f in range(random.randint(3, 5)):
        a = random.uniform(0, 6.28)
        L = random.uniform(0.45, 0.8)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        droop = random.uniform(0.5, 1.0)
        pts = []
        for k in range(9):
            t = k / 8
            pts.append(d * L * 0.8 * t + Vector((0, 0, L * (0.9 * t - droop * 0.75 * t * t))))
        for k in range(1, 9):  # pinnae: little triangles off both sides, curled and broken
            p = pts[k]
            pl = 0.13 * (1 - k / 9) + 0.02
            for s_ in (-1, 1):
                if random.random() < 0.15:
                    continue
                q = p + side * s_ * pl + d * pl * 0.4 - Vector((0, 0, pl * 0.5))
                v0 = bm.verts.new(p)
                v1 = bm.verts.new(p + d * 0.05)
                v2 = bm.verts.new(q)
                bm.faces.new((v0, v1, v2))
        for k in range(8):  # rachis
            p, q = pts[k], pts[k + 1]
            v = [bm.verts.new(p + side * 0.004), bm.verts.new(p - side * 0.004), bm.verts.new(q - side * 0.003), bm.verts.new(q + side * 0.003)]
            bm.faces.new(v)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(BRACK)
    return bpy.data.objects.new(name, me)


TUSSOCKS = hidden_collection("Tussocks", [blades(f"Tus{k}", 95, 0.2, 0.55, 0.09, 0.0028, 0.0055, 0.12, 0.75, MOOR, 300 + k) for k in range(6)])
HEATHERS = hidden_collection("Heathers", [heather_bush(f"Hea{k}", 400 + k) for k in range(6)])
RUSHES = hidden_collection("Rushes", [blades(f"Rus{k}", 55, 0.5, 0.95, 0.09, 0.0025, 0.004, 0.02, 0.25, RUSH, 500 + k, curl=3.0) for k in range(4)])
BRACKENS = hidden_collection("Brackens", [bracken_frond(f"Bra{k}", 600 + k) for k in range(5)])


def add_ps(obj, name, coll, count, weights, size, size_rand=0.5):
    vg = obj.vertex_groups.new(name=name)
    for i, w in enumerate(weights):
        if w > 0.001:
            vg.add([i], min(1.0, w), "REPLACE")
    obj.modifiers.new(name, "PARTICLE_SYSTEM")
    ps = obj.particle_systems[-1]
    st = ps.settings
    st.name = name
    st.type = "HAIR"
    st.count = int(count * VEG)
    st.hair_length = 1.0
    st.render_type = "COLLECTION"
    st.instance_collection = coll
    st.use_collection_pick_random = True
    st.particle_size = size
    st.size_random = size_rand
    st.use_rotations = True
    st.rotation_mode = "OB_Z"
    st.phase_factor_random = 2.0
    st.use_emit_random = True
    st.use_modifier_stack = True
    ps.vertex_group_density = name
    ps.seed = len(obj.particle_systems) * 7
    return ps


def veg_weights(obj, near_patch):
    W = {k: [] for k in ("tus", "hea", "rus", "bra", "rock", "pebble")}
    for v in obj.data.vertices:
        x, y, z = v.co
        road = 1 - smooth(0.8, 1.8, abs(x - rx(y)))
        cut = 1.0 if (CUT_X0 - 0.3 < x < CUT_X1 + 0.3 and CUT_Y0 - 0.8 < y < bank_y(x) + 0.15) else 0.0
        if near_patch and NEAR[0] < x < NEAR[1] and NEAR[2] < y < NEAR[3] and obj.name != "NearBog":
            W["tus"].append(0); W["hea"].append(0); W["rus"].append(0); W["bra"].append(0); W["rock"].append(0); W["pebble"].append(0)
            continue
        pool = 0.0
        for (px, py, pr) in POOLS:
            pool = max(pool, 1 - smooth(pr * 0.9, pr * 1.05, math.hypot(x - px, (y - py) * 1.3)))
        lake = 1 - smooth(LAKE_R * 0.98, LAKE_R * 1.12, math.hypot(x - LAKE.x, y - LAKE.y))
        snow = smooth(0.42, 0.62, fbm(x, y, 0.09, 21.0) + 0.45 * fbm(x, y, 0.6, 22.0) + 0.004 * y)
        hh = H0(x, y, False)
        up = smooth(18.0, 35.0, hh - floor_h(y))  # thins out up the valley walls
        keep = smooth(2.6, 3.3, math.hypot((x - HUT.x) / 1.08, (y - HUT.y) / 0.92)) * smooth(0.9, 1.3, math.hypot(x - CAIRN.x, y - CAIRN.y))
        keep *= 1 - (1 - smooth(1.4, 1.9, abs(x - CLAMP.x) * 0.6 + abs(y - CLAMP.y))) 
        free = (1 - road) * (1 - pool) * (1 - lake) * (1 - up) * keep
        patch = fbm(x, y, 0.3, 40.0)
        wetland = 0.0
        for (px, py, pr) in POOLS:
            dp = math.hypot(x - px, (y - py) * 1.3)
            wetland = max(wetland, smooth(pr * 2.6, pr * 1.05, dp))
        W["tus"].append(free * (1 - cut * 0.9) * (1 - 0.7 * snow) * smooth(-0.35, 0.15, -patch))
        W["hea"].append(free * (1 - cut) * (1 - 0.5 * snow) * smooth(-0.15, 0.25, patch))
        W["rus"].append(free * (1 - cut) * max(wetland, 0.25 * (1 - smooth(2.4, 4.0, abs(x - rx(y))))))
        bank_top = 1.0 if (CUT_X0 < x < CUT_X1 and bank_y(x) + 0.2 < y < bank_y(x) + 2.5) else 0.0
        W["bra"].append(free * max(bank_top, 0.12 * smooth(0.2, 0.5, fbm(x, y, 0.05, 45.0))))
        W["rock"].append((1 - road) * (1 - pool) * (1 - lake) * 0.3 * (1 - up) * smooth(0.3, 0.6, fbm(x, y, 0.02, 50.0) + 0.3 * up))
        W["pebble"].append(max(road * (1 - smooth(0.0, 0.5, abs(abs(x - rx(y)) - 0.75))) * 0.5 + road * 0.08, cut * 0.15))
    return W


Wn = veg_weights(near, False)
add_ps(near, "tus", TUSSOCKS, 200000, Wn["tus"], 1.15, 0.6)
add_ps(near, "hea", HEATHERS, 80000, Wn["hea"], 1.0, 0.5)
add_ps(near, "rus", RUSHES, 14000, Wn["rus"], 1.0, 0.4)
add_ps(near, "bra", BRACKENS, 3000, Wn["bra"], 1.0, 0.4)
add_ps(near, "rock", ROCKS, 700, Wn["rock"], 0.5, 0.8)
add_ps(near, "pebble", PEBBLES, 2500, Wn["pebble"], 0.05, 0.6)
Wm = veg_weights(midnear, True)
add_ps(midnear, "tus", TUSSOCKS, 260000, [w * (1 - smooth(250, 600, v.co.y)) for w, v in zip(Wm["tus"], midnear.data.vertices)], 1.5, 0.6)
add_ps(midnear, "hea", HEATHERS, 120000, [w * (1 - smooth(250, 600, v.co.y)) for w, v in zip(Wm["hea"], midnear.data.vertices)], 1.6, 0.5)
add_ps(midnear, "rus", RUSHES, 20000, [w * (1 - smooth(150, 300, v.co.y)) for w, v in zip(Wm["rus"], midnear.data.vertices)], 1.3, 0.4)
add_ps(midnear, "rock", ROCKS, 6000, Wm["rock"], 1.4, 0.9)

# ================================================================ props: the turf cutting
SOD = simple_mat("TurfSod", (0.075, 0.05, 0.035, 1), 0.9, bump=0.9, bscale=18, var=0.6)
SOD_DRY = simple_mat("TurfDry", (0.21, 0.16, 0.12, 1), 0.95, bump=0.9, bscale=18, var=0.5)
OAKG = gwood("GreyOak", (0.08, 0.07, 0.06, 1), (0.3, 0.27, 0.23, 1))
ASH = gwood("AshHaft", (0.16, 0.12, 0.08, 1), (0.36, 0.29, 0.2, 1), scale=(0.4, 30.0, 30.0))
IRON = simple_mat("Iron", (0.06, 0.055, 0.05, 1), 0.55, 0.85, bump=0.5, bscale=60, var=0.6)
RUST = simple_mat("Rust", (0.13, 0.06, 0.035, 1), 0.85, 0.0, bump=0.7, bscale=50, var=0.5)
WICKER = simple_mat("Wicker", (0.2, 0.15, 0.09, 1), 0.8, bump=1.0, bscale=90, var=0.5)
WOOL = simple_mat("WornWool", (0.22, 0.2, 0.17, 1), 0.95, bump=0.4, bscale=200, var=0.3)
STEEL = simple_mat("WornSteel", (0.32, 0.31, 0.3, 1), 0.38, 1.0, bump=0.4, bscale=70, var=0.55)
MADDER = simple_mat("FadedMadder", (0.13, 0.06, 0.05, 1), 0.95, bump=0.4, bscale=200, var=0.3)
FEATHER = simple_mat("Raven", (0.012, 0.012, 0.016, 1), 0.35, coat=0.3, bump=0.3, bscale=300)


def sod_bm(bm, center, rot, size=(0.3, 0.12, 0.1), seed=0):
    random.seed(seed)
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    M = Euler(rot).to_matrix()
    for v in vs:
        p = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        p += Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))) * 0.012
        v.co = M @ p + center
    return vs


def footing_mesh(name, seed, dry):
    """Five or six sods leaned on end against each other to dry in the wind, one laid across the top."""
    random.seed(seed)
    bm = bmesh.new()
    k = random.randint(4, 6)
    for i in range(k):
        a = i / k * 6.28 + random.uniform(-0.2, 0.2)
        lean = random.uniform(0.35, 0.55)
        c = Vector((math.cos(a) * 0.09, math.sin(a) * 0.09, 0.14))
        sod_bm(bm, c, (lean * math.cos(a + 1.57), lean * math.sin(a + 1.57) * 0 + lean, a), (0.1, 0.12, 0.3), seed * 10 + i)
    sod_bm(bm, Vector((0, 0, 0.33)), (0, 0.1, random.uniform(0, 3)), (0.3, 0.11, 0.09), seed * 10 + 9)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(SOD_DRY if dry else SOD)
    return me


FOOTS = [footing_mesh(f"Footing{k}", 700 + k, k % 2 == 0) for k in range(6)]
random.seed(77)
placed = 0
tries = 0
while placed < 46 and tries < 2000:
    tries += 1
    x = random.uniform(CUT_X0 + 0.6, CUT_X1 - 0.5)
    if random.random() < 0.65:
        y = random.uniform(CUT_Y0 + 0.4, bank_y(x) - 0.6)  # on the cut-over floor, drying
    else:
        y = random.uniform(bank_y(x) + 0.8, bank_y(x) + 5.0)  # on the bank top, older and drier
    o = link_obj(f"Foot{placed}", random.choice(FOOTS))
    o.location = (x, y, H(x, y) - 0.03)
    o.rotation_euler = (random.uniform(-0.08, 0.08), random.uniform(-0.08, 0.08), random.uniform(0, 6.28))
    s = random.uniform(0.85, 1.15)
    o.scale = (s, s, s)
    placed += 1

# a clamp: the season's turf built into a long stack beside the road, sods in courses
bm = bmesh.new()
cx_, cy_ = 6.2, -0.6
for c in range(9):
    L = 3.0 - c * 0.18
    Wd = 1.4 - c * 0.12
    z0 = H(cx_, cy_) + 0.05 + c * 0.11
    nx_ = int(L / 0.3)
    ny_ = int(Wd / 0.13)
    for i in range(nx_):
        for j in range(ny_):
            if 0 < j < ny_ - 1 and 0 < i < nx_ - 1 and c < 8:
                if random.random() < 0.7:
                    continue
            p = Vector((cx_ - L / 2 + (i + 0.5) * L / nx_ + random.uniform(-0.02, 0.02),
                        cy_ - Wd / 2 + (j + 0.5) * Wd / ny_, z0))
            sod_bm(bm, p, (random.uniform(-0.06, 0.06), random.uniform(-0.06, 0.06), random.uniform(-0.1, 0.1)),
                   (0.28, 0.12, 0.1), i * 31 + j * 7 + c)
me = bpy.data.meshes.new("Clamp")
bm.to_mesh(me)
bm.free()
me.materials.append(SOD_DRY)
clamp = link_obj("Clamp", me)
clamp.rotation_euler = (0, 0, 0.35)
clamp.location = (0, 0, 0)
# rotate about its own centre
for v in clamp.data.vertices:
    p = v.co - Vector((cx_, cy_, 0))
    v.co = Euler((0, 0, 0.35)).to_matrix() @ p + Vector((cx_, cy_, 0))
clamp.rotation_euler = (0, 0, 0)

# the bank face as its own finely built strip: a light fibrous scraw on top, dense black peat below with
# the spade's vertical slice marks, a wet seep at the foot
FACE = bpy.data.materials.new("BankFace")
FACE.use_nodes = True
fnn, fll = FACE.node_tree.nodes, FACE.node_tree.links
fb = fnn["Principled BSDF"]
ftc = fnn.new("ShaderNodeTexCoord")
fsep = fnn.new("ShaderNodeSeparateXYZ")
fll.new(ftc.outputs["UV"], fsep.inputs[0])
framp = fnn.new("ShaderNodeValToRGB")
fr_ = framp.color_ramp
fr_.elements[0].color = (0.012, 0.01, 0.008, 1)
fr_.elements[0].position = 0.0
fr_.elements[1].color = (0.13, 0.095, 0.06, 1)
fr_.elements[1].position = 0.95
for pos, c in ((0.12, (0.018, 0.014, 0.011, 1)), (0.5, (0.03, 0.022, 0.016, 1)), (0.8, (0.045, 0.032, 0.022, 1)), (0.87, (0.1, 0.075, 0.05, 1))):
    e = fr_.elements.new(pos)
    e.color = c
fnoise = fnn.new("ShaderNodeTexNoise")
fnoise.inputs["Scale"].default_value = 30.0
fnoise.inputs["Detail"].default_value = 8.0
fll.new(ftc.outputs["Object"], fnoise.inputs["Vector"])
fadd = fnn.new("ShaderNodeMath")
fadd.operation = "MULTIPLY_ADD"
fadd.inputs[1].default_value = 0.08
fll.new(fnoise.outputs["Fac"], fadd.inputs[0])
fll.new(fsep.outputs["Y"], fadd.inputs[2])
fll.new(fadd.outputs[0], framp.inputs[0])
fll.new(framp.outputs[0], fb.inputs["Base Color"])
frg = fnn.new("ShaderNodeMapRange")
frg.inputs[1].default_value = 0.0
frg.inputs[2].default_value = 0.3
frg.inputs[3].default_value = 0.45
frg.inputs[4].default_value = 0.92
fll.new(fsep.outputs["Y"], frg.inputs[0])
fll.new(frg.outputs[0], fb.inputs["Roughness"])
fbn = fnn.new("ShaderNodeTexNoise")
fbn.inputs["Scale"].default_value = 80.0
fbn.inputs["Detail"].default_value = 10.0
fll.new(ftc.outputs["Object"], fbn.inputs["Vector"])
fbump = fnn.new("ShaderNodeBump")
fbump.inputs["Strength"].default_value = 1.0
fbump.inputs["Distance"].default_value = 0.025
fll.new(fbn.outputs["Fac"], fbump.inputs["Height"])
fll.new(fbump.outputs[0], fb.inputs["Normal"])
bm = bmesh.new()
uvl = bm.loops.layers.uv.new()
NXF, NZF = 360, 14
grid_v = []
for i in range(NXF + 1):
    x = CUT_X0 + 0.4 + (CUT_X1 - CUT_X0 - 0.8) * i / NXF
    by = bank_y(x)
    zb = H(x, by - 0.25)
    zt = H0(x, by + 0.25)
    col_ = []
    for k in range(NZF + 1):
        t = k / NZF
        slice_ = 0.012 * abs(math.sin(x * 21.0))  # the sléan's vertical slices
        y = by - 0.05 - 0.08 * (1 - t) + slice_ + 0.05 * nz(x * 1.5, t * 3, 1.0, 77.0) + 0.02 * nz(x * 6, t * 8, 1.0, 78.0) - (0.06 * smooth(0.85, 1.0, t))
        col_.append(bm.verts.new((x, y, zb + (zt - zb) * t + 0.01)))
    grid_v.append(col_)
for i in range(NXF):
    for k in range(NZF):
        f = bm.faces.new((grid_v[i][k], grid_v[i + 1][k], grid_v[i + 1][k + 1], grid_v[i][k + 1]))
        for lp, (u, v) in zip(f.loops, ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))):
            lp[uvl].uv = (u / NXF, v / NZF)
me = bpy.data.meshes.new("BankFace")
bm.to_mesh(me)
bm.free()
for p in me.polygons:
    p.use_smooth = True
me.materials.append(FACE)
link_obj("BankFace", me)

# the sléan: a turf spade left standing in the bank, a narrow iron blade with a side wing
sx_ = 10.5
sy_ = bank_y(sx_) + 0.35
sz_ = H(sx_, sy_)
tube("SleanHaft", [Vector((sx_, sy_, sz_ - 0.25)), Vector((sx_ - 0.08, sy_ + 0.25, sz_ + 1.15))], 0.018, ASH, segs=8, taper=0.1)
bm = bmesh.new()
for (a, b_, c, d) in (((0, 0, 0), (0.13, 0, 0), (0.13, 0, -0.3), (0.02, 0, -0.34)), ((0.13, 0, 0), (0.13, 0.08, 0), (0.13, 0.08, -0.26), (0.13, 0, -0.3))):
    vs = [bm.verts.new(Vector(p)) for p in (a, b_, c, d)]
    bm.faces.new(vs)
me = bpy.data.meshes.new("SleanBlade")
bm.to_mesh(me)
bm.free()
me.materials.append(RUST)
sb = link_obj("SleanBlade", me)
sb.location = (sx_ - 0.06, sy_ - 0.02, sz_ + 0.05)
sb.rotation_euler = (math.radians(-12), 0, math.radians(-15))
sb.modifiers.new("Solid", "SOLIDIFY").thickness = 0.006

# the slide-car: two long shafts dragged by a pony, a frame, two creels heaped with turf, tipped where it was left
SC = Vector((2.9, 3.6, 0))
ang = math.radians(62)
dvec = Vector((math.cos(ang), math.sin(ang), 0))
svec = Vector((-dvec.y, dvec.x, 0))
for s_ in (-0.38, 0.38):
    a = SC + svec * s_ - dvec * 1.6
    b_ = SC + svec * s_ * 0.8 + dvec * 1.6
    a.z = H(a.x, a.y) + 0.03
    b_.z = H(b_.x, b_.y) + 0.55
    tube(f"Shaft{s_}", [a, a.lerp(b_, 0.5) + Vector((0, 0, 0.03)), b_], 0.035, OAKG, segs=8, taper=0.25)
for t in (0.2, 0.42, 0.62):
    a = SC + svec * -0.4 - dvec * 1.6 + dvec * 3.2 * t
    b_ = SC + svec * 0.4 - dvec * 1.6 + dvec * 3.2 * t
    z = H(SC.x, SC.y) + 0.03 + 0.52 * t + 0.05
    tube(f"Rung{t}", [Vector((a.x, a.y, z)), Vector((b_.x, b_.y, z))], 0.022, OAKG, segs=6, taper=0.0)


def creel(name, loc, rot, fill=True, spill=False):
    bm = bmesh.new()
    rings = []
    for k, (r, z) in enumerate(((0.24, 0.0), (0.3, 0.2), (0.33, 0.42))):
        ring = []
        for i in range(20):
            a = i / 20 * 6.28
            ring.append(bm.verts.new(Vector((math.cos(a) * r * 1.25, math.sin(a) * r * 0.85, z))))
        rings.append(ring)
    bm.faces.new(rings[0][::-1])
    for k in range(2):
        for i in range(20):
            bm.faces.new((rings[k][i], rings[k][(i + 1) % 20], rings[k + 1][(i + 1) % 20], rings[k + 1][i]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(WICKER)
    o = link_obj(name, me)
    o.location = loc
    o.rotation_euler = rot
    o.modifiers.new("Solid", "SOLIDIFY").thickness = 0.02
    if fill:
        bm = bmesh.new()
        for i in range(16):
            sod_bm(bm, Vector((random.uniform(-0.25, 0.25), random.uniform(-0.15, 0.15), 0.35 + random.uniform(0, 0.15))),
                   (random.uniform(-0.6, 0.6), random.uniform(-0.6, 0.6), random.uniform(0, 3)), (0.25, 0.11, 0.09), i + 900)
        me = bpy.data.meshes.new(name + "Turf")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(SOD_DRY)
        t = link_obj(name + "Turf", me, o)
    return o


c1 = SC - dvec * 0.4
creel("Creel1", (c1.x, c1.y, H(c1.x, c1.y) + 0.22), (0.25, 0.0, ang))
c2 = SC + svec * 0.9 + dvec * 0.4
creel("Creel2", (c2.x, c2.y, H(c2.x, c2.y) + 0.1), (1.45, 0.2, ang + 0.6), fill=False)  # knocked off, on its side
bm = bmesh.new()
for i in range(14):  # its turf spilled across the ground
    p = c2 + svec * random.uniform(0.2, 1.1) + dvec * random.uniform(-0.5, 0.5)
    sod_bm(bm, Vector((p.x, p.y, H(p.x, p.y) + 0.03)), (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 3)), (0.27, 0.11, 0.09), 950 + i)
me = bpy.data.meshes.new("SpilledTurf")
bm.to_mesh(me)
bm.free()
me.materials.append(SOD_DRY)
link_obj("SpilledTurf", me)


# ================================================================ the grave cairn of a gallowglass, his sparth planted in it
CAIRNSTONES = [stone_mesh(f"CairnStone{k}", 260 + k, 1.0, random.uniform(0.6, 0.9), random.uniform(0.4, 0.65), sub=3, block=1.0,
                          material=GRANITE_WALL, cutlo=0.35, nplanes=8) for k in range(10)]


def cairn(name, cx, cy, R, Ht, nstones, seed, stones=CAIRNSTONES, scale=0.3):
    random.seed(seed)
    base = H(cx, cy)
    objs = []
    for i in range(nstones):
        t = random.random()
        z = Ht * (1 - math.sqrt(1 - t)) if True else 0
        r = R * (1 - z / Ht) * math.sqrt(random.uniform(0.5, 1.0))
        a = random.uniform(0, 6.28)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        o = link_obj(f"{name}{i}", random.choice(stones))
        o.location = (x, y, base + z - 0.12)
        s = scale * random.uniform(0.6, 1.3) * (1.0 - 0.3 * z / Ht)
        o.scale = (s, s, s)
        o.rotation_euler = (random.uniform(-0.4, 0.4), random.uniform(-0.4, 0.4) + 0.3 * math.cos(a), a)
        objs.append(o)
    return base


cbase = cairn("Cairn", CAIRN.x, CAIRN.y, 1.15, 1.0, 140, 31)
# the sparth: a long ash haft, a broad crescent axe head on a socket with langets
top = Vector((CAIRN.x + 0.12, CAIRN.y + 0.05, cbase + 2.15))
bot = Vector((CAIRN.x, CAIRN.y, cbase + 0.3))
tube("SparthHaft", [bot, bot.lerp(top, 0.5) + Vector((0.01, 0, 0)), top], 0.02, ASH, segs=10, taper=0.1)
bm = bmesh.new()
pts = []
for i in range(17):  # crescent edge, then the back of the head
    t = i / 16
    a = math.radians(-70 + 140 * t)
    pts.append(Vector((0.17 + 0.2 * math.cos(a) * 0.8, 0, 0.26 * math.sin(a))))
for i in range(5):
    t = i / 4
    pts.append(Vector((0.08 - 0.06 * t, 0, 0.09 - 0.18 * t)))
vs = [bm.verts.new(p) for p in pts]
bm.faces.new(vs)
me = bpy.data.meshes.new("SparthHead")
bm.to_mesh(me)
bm.free()
me.materials.append(STEEL)
me.materials.append(RUST)
head = link_obj("SparthHead", me)
head.location = top - Vector((0.01, 0, 0.32))
head.rotation_euler = (0, math.radians(-3), math.radians(-35))
sol = head.modifiers.new("Solid", "SOLIDIFY")
sol.thickness = 0.008
tube("SparthSocket", [top - Vector((0, 0, 0.45)), top + Vector((0, 0, 0.02))], 0.026, RUST, segs=10, taper=0.0)
# a faded madder strip tied under the head, stirring in the wind
bm = bmesh.new()
prev = None
for i in range(12):
    t = i / 11
    p = top - Vector((0, 0, 0.4)) + Vector((0.55 * t, -0.25 * t, -0.35 * t * t)) + Vector((0, 0, 0.03 * math.sin(t * 9)))
    v1 = bm.verts.new(p + Vector((0, 0, 0.035)))
    v2 = bm.verts.new(p - Vector((0, 0, 0.035)))
    if prev:
        bm.faces.new((prev[0], prev[1], v2, v1))
    prev = (v1, v2)
me = bpy.data.meshes.new("Strip")
bm.to_mesh(me)
bm.free()
me.materials.append(MADDER)
st_ = link_obj("Strip", me)
st_.modifiers.new("Solid", "SOLIDIFY").thickness = 0.003
# his bascinet laid on the cairn: a pointed iron cap with a mail aventail, rust-streaked
bm = bmesh.new()
rings = []
for k in range(10):
    t = k / 9
    r = 0.12 * math.sin(math.acos(1 - t)) if t < 1 else 0
    z = 0.2 * t ** 1.4
    ring = [bm.verts.new(Vector((math.cos(i / 20 * 6.28) * r * 1.05, math.sin(i / 20 * 6.28) * r * 0.95 + 0.02 * t, z))) for i in range(20)]
    rings.append(ring)
for k in range(9):
    for i in range(20):
        bm.faces.new((rings[k][i], rings[k][(i + 1) % 20], rings[k + 1][(i + 1) % 20], rings[k + 1][i]))
rings = [[bm.verts.new(Vector((math.cos(i / 20 * 6.28) * 0.125 * (1 + 0.25 * k / 4), math.sin(i / 20 * 6.28) * 0.12 * (1 + 0.25 * k / 4), -0.05 * k))) for i in range(20)] for k in range(5)]
for k in range(4):
    for i in range(20):
        if i in (8, 9, 10, 11, 12):  # the face opening
            continue
        bm.faces.new((rings[k][i], rings[k][(i + 1) % 20], rings[k + 1][(i + 1) % 20], rings[k + 1][i]))
me = bpy.data.meshes.new("Bascinet")
bm.to_mesh(me)
bm.free()
for p in me.polygons:
    p.use_smooth = True
me.materials.append(STEEL)
bas = link_obj("Bascinet", me)
bas.location = (CAIRN.x - 0.35, CAIRN.y - 0.25, cbase + 0.88)
bas.rotation_euler = (math.radians(18), math.radians(-25), math.radians(40))
bas.modifiers.new("Solid", "SOLIDIFY").thickness = 0.004


def raven(name, loc, yaw, perched=True, wings=0.0, s=1.0):
    root = bpy.data.objects.new(name, None)
    COL.objects.link(root)
    root.location = loc
    root.rotation_euler = (0, 0, yaw)
    root.scale = (s, s, s)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * 0.16, v.co.y * 0.07, v.co.z * 0.075))
    me = bpy.data.meshes.new(name + "B")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(FEATHER)
    b_ = link_obj(name + "Body", me, root)
    b_.location = (0, 0, 0.17 if perched else 0)
    b_.rotation_euler = (0, math.radians(-28 if perched else 0), 0)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.05)
    me = bpy.data.meshes.new(name + "H")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(FEATHER)
    h = link_obj(name + "Head", me, root)
    h.location = (0.15, 0, 0.27) if perched else (0.17, 0, 0.02)
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in ((0, 0.018, 0.012), (0, -0.018, 0.012), (0, 0, -0.015), (0.075, 0, -0.006))]
    bm.faces.new((vs[0], vs[1], vs[3]))
    bm.faces.new((vs[1], vs[2], vs[3]))
    bm.faces.new((vs[2], vs[0], vs[3]))
    bm.faces.new((vs[0], vs[2], vs[1]))
    me = bpy.data.meshes.new(name + "K")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(FEATHER)
    bk = link_obj(name + "Beak", me, h)
    bk.location = (0.035, 0, -0.005)
    bm = bmesh.new()  # wedge tail
    vs = [bm.verts.new(Vector(p)) for p in ((-0.1, 0.03, 0.0), (-0.1, -0.03, 0.0), (-0.3, -0.06, -0.01), (-0.3, 0.06, -0.01))]
    bm.faces.new(vs)
    me = bpy.data.meshes.new(name + "T")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(FEATHER)
    t = link_obj(name + "Tail", me, b_)
    t.modifiers.new("S", "SOLIDIFY").thickness = 0.008
    for s_ in (-1, 1):  # folded or spread wings
        bm = bmesh.new()
        span = 0.14 if perched else 0.55
        vs = [bm.verts.new(Vector(p)) for p in ((0.06, 0.03 * s_, 0.03), (-0.1, 0.03 * s_, 0.03), (-0.28 if perched else -0.15, span * s_, 0.02 + wings * 0.15),
                                                (0.0 if perched else 0.02, span * 0.9 * s_, 0.03 + wings * 0.2))]
        bm.faces.new(vs)
        me = bpy.data.meshes.new(name + "W")
        bm.to_mesh(me)
        bm.free()
        me.materials.append(FEATHER)
        w = link_obj(name + f"Wing{s_}", me, b_)
        w.modifiers.new("S", "SOLIDIFY").thickness = 0.01
    if perched:
        for s_ in (-0.025, 0.025):
            tube(name + f"Leg{s_}", [Vector((loc[0], loc[1] + s_, loc[2])), Vector((loc[0] + 0.01, loc[1] + s_, loc[2] + 0.12))], 0.006, FEATHER, segs=5, taper=0.0)
    for ch in root.children:
        if ch.type == "MESH" and ("Body" in ch.name or "Head" in ch.name):
            sub_ = ch.modifiers.new("Sub", "SUBSURF")
            sub_.levels = 1
            sub_.render_levels = 2
    return root


raven("Raven1", (top.x + 0.0, top.y, top.z + 0.02), math.radians(200))
raven("Raven2", (CAIRN.x + 0.5, CAIRN.y - 0.45, cbase + 0.5), math.radians(130))
for k, (x, y, z, yw) in enumerate(((-40, 210, 38, 0.5), (-28, 236, 44, 2.0), (25, 330, 52, 1.0), (10, 120, 24, -0.7))):
    raven(f"Flying{k}", (x, y, H0(x, y, False) + z), yw, perched=False, wings=random.uniform(-1, 1), s=1.8)

# glacial erratics: big granite boulders the ice left on the valley floor, snow on some
random.seed(404)
for k in range(140):
    y = random.uniform(22, 600)
    x = rx(y) + random.choice((-1, 1)) * random.uniform(4, min(6 + y * 0.75, halfw(y) * 0.55))
    if math.hypot(x - HUT.x, y - HUT.y) < 9 or math.hypot(x - LAKE.x, y - LAKE.y) < LAKE_R * 1.2:
        continue
    o = link_obj(f"Erratic{k}", random.choice(STONES))
    s_ = random.uniform(0.8, 2.8) * (1 + y / 400)
    o.scale = (s_, s_ * random.uniform(0.7, 1.1), s_ * random.uniform(0.6, 0.9))
    o.location = (x, y, H(x, y, y < 900) - 0.2 * s_)
    o.rotation_euler = (random.uniform(-0.2, 0.2), random.uniform(-0.2, 0.2), random.uniform(0, 6.3))

# ================================================================ the standing stone by the road, a ring cross pecked into its face
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=8, use_grid_fill=True)
for v in bm.verts:
    p = v.co.copy()
    taper = 1 - 0.35 * (p.z + 0.5)
    p.x *= 0.62 * taper
    p.y *= 0.34 * taper
    p.z = (p.z + 0.5) * 2.5
    p += Vector((0, 0, 0)) + 0.05 * Vector((noise.noise(p * 2), noise.noise(p * 2 + Vector((5, 0, 0))), 0))
    if p.z > 2.3:
        p.z -= 0.15 * (1 - abs(p.x) / 0.5)
    v.co = p
me = bpy.data.meshes.new("StandingStone")
bm.to_mesh(me)
bm.free()
for p in me.polygons:
    p.use_smooth = True
me.materials.append(GRANITE_WALL)
ss = link_obj("StandingStone", me)
ss.location = (-1.8, 22.0, H(-1.8, 22.0) - 0.3)
ss.rotation_euler = (math.radians(4), math.radians(-6), math.radians(25))
sub = ss.modifiers.new("Sub", "SUBSURF")
sub.levels = 1
sub.render_levels = 2

# ================================================================ the booley hut: a herders' summer hut of drystone and sod, someone sheltering in it
hbase = H0(HUT.x, HUT.y) - 0.1
door_ang = math.atan2(-HUT.y, -HUT.x) + 0.25  # door turned toward the road
random.seed(55)
for c in range(6):
    z = hbase + c * 0.19
    for ring_r in (2.35, 2.75):
        nst = int(2 * math.pi * ring_r / 0.42)
        for i in range(nst):
            a = i / nst * 6.28 + c * 0.17
            da = (a - door_ang + math.pi) % (2 * math.pi) - math.pi
            if abs(da) < 0.24:
                continue
            tumble = 0.0
            if c >= 4 and -2.6 < da < -1.6:  # a slumped stretch of wall
                continue
            o = link_obj(f"Hut{c}_{ring_r}_{i}", random.choice(WALLSTONES))
            rj = ring_r + random.uniform(-0.06, 0.06)
            o.location = (HUT.x + math.cos(a) * rj * 1.08, HUT.y + math.sin(a) * rj * 0.92, z + random.uniform(-0.05, 0.05))
            s = random.uniform(0.2, 0.36)
            o.scale = (s * random.uniform(0.55, 1.0), s * random.uniform(0.8, 1.2), s * random.uniform(0.8, 1.5))
            o.rotation_euler = (random.uniform(-0.25, 0.25), random.uniform(-0.25, 0.25), a + 1.57 + random.uniform(-0.6, 0.6))
# lintel and door jambs
for s_ in (-1, 1):
    a = door_ang + s_ * 0.28
    o = link_obj(f"Jamb{s_}", WALLSTONES[s_ % 3])
    o.location = (HUT.x + math.cos(a) * 2.55 * 1.08, HUT.y + math.sin(a) * 2.55 * 0.92, hbase)
    o.scale = (0.32, 0.32, 2.6)
    o.rotation_euler = (0, 0, a)
lint = link_obj("Lintel", WALLSTONES[5])
lint.location = (HUT.x + math.cos(door_ang) * 2.55 * 1.08, HUT.y + math.sin(door_ang) * 2.55 * 0.92, hbase + 1.12)
lint.scale = (1.1, 0.45, 0.35)
lint.rotation_euler = (0, 0, door_ang + 1.57)
# roof: rafters to a ridge, sods and old heather thatch on the back half, the front fallen in
apex = Vector((HUT.x, HUT.y, hbase + 2.35))
for i in range(14):
    a = i / 14 * 6.28
    foot = Vector((HUT.x + math.cos(a) * 2.5, HUT.y + math.sin(a) * 2.2, hbase + 1.1))
    da = (a - door_ang + math.pi) % (2 * math.pi) - math.pi
    if abs(da) < 0.9:
        mid_ = foot.lerp(apex, 0.55) + Vector((0, 0, -0.35))  # broken rafters sagging into the hut
        tube(f"Rafter{i}", [foot, mid_], 0.035, OAKG, segs=6, taper=0.2)
    else:
        tube(f"Rafter{i}", [foot, foot.lerp(apex, 0.5) + Vector((0, 0, 0.1)), apex], 0.035, OAKG, segs=6, taper=0.2)
bm = bmesh.new()
rows = []
for k in range(9):
    t = k / 8
    row = []
    for i in range(41):
        a = door_ang + 1.0 + i / 40 * (2 * math.pi - 2.0)
        r = 1 - t
        p = Vector((HUT.x + math.cos(a) * 2.75 * r, HUT.y + math.sin(a) * 2.45 * r, hbase + 1.12 + 1.3 * t ** 0.85))
        p += Vector((0, 0, 0.06 * noise.noise(p * 1.7)))
        row.append(bm.verts.new(p))
    rows.append(row)
for k in range(8):
    for i in range(40):
        if k == 7 and 17 < i < 23:
            continue  # smoke hole at the ridge
        bm.faces.new((rows[k][i], rows[k][i + 1], rows[k + 1][i + 1], rows[k + 1][i]))
me = bpy.data.meshes.new("Thatch")
bm.to_mesh(me)
bm.free()
for p in me.polygons:
    p.use_smooth = True
THATCH = simple_mat("SodThatch", (0.14, 0.1, 0.06, 1), 0.95, bump=1.2, bscale=40, var=0.7)
me.materials.append(THATCH)
th = link_obj("Thatch", me)
th.modifiers.new("Solid", "SOLIDIFY").thickness = 0.18
thps = th.modifiers.new("Hair", "PARTICLE_SYSTEM")
ps = th.particle_systems[-1]
ps.settings.type = "HAIR"
ps.settings.count = 1800
ps.settings.render_type = "COLLECTION"
ps.settings.instance_collection = TUSSOCKS
ps.settings.use_collection_pick_random = True
ps.settings.particle_size = 0.6
ps.settings.size_random = 0.5
ps.settings.use_rotations = True
ps.settings.rotation_mode = "NOR"
ps.settings.phase_factor_random = 2.0
# the fire inside: low peat flames on a hearth stone; light spills out of the door and the broken roof
FLAME = bpy.data.materials.new("Flame")
FLAME.use_nodes = True
fn_ = FLAME.node_tree.nodes
fl_ = FLAME.node_tree.links
fn_.remove(fn_["Principled BSDF"])
em = fn_.new("ShaderNodeEmission")
em.inputs["Color"].default_value = (1.0, 0.36, 0.08, 1)
em.inputs["Strength"].default_value = 6.0
fl_.new(em.outputs[0], fn_["Material Output"].inputs["Surface"])
for k in range(5):
    a = k * 1.3
    bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.08, radius2=0.0, depth=random.uniform(0.25, 0.45),
                                    location=(HUT.x + 0.3 * math.cos(a) * 0.4, HUT.y + 0.3 * math.sin(a) * 0.4, hbase + 0.2))
    o = bpy.context.object
    o.rotation_euler = (random.uniform(-0.25, 0.25), random.uniform(-0.25, 0.25), 0)
    o.data.materials.append(FLAME)
    o.visible_shadow = False
fire = bpy.data.lights.new("HutFire", "POINT")
fire.energy = 110
fire.color = (1.0, 0.5, 0.2)
fire.shadow_soft_size = 0.3
link_obj("HutFire", fire).location = (HUT.x, HUT.y, hbase + 0.45)
# smoke leaking from the ridge hole, torn east by the wind
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=1.0, depth=2.0, location=(HUT.x + 2.4, HUT.y + 1.2, hbase + 6.2))
smoke = bpy.context.object
smoke.scale = (1.6, 1.6, 4.5)
smoke.rotation_euler = (0, math.radians(32), math.radians(15))
sm, sn, sl = mat("Smoke")
sn.remove(sn["Principled BSDF"])
sv = sn.new("ShaderNodeVolumePrincipled")
sv.inputs["Color"].default_value = (0.42, 0.42, 0.42, 1)
stc = sn.new("ShaderNodeTexCoord")
ssp = sn.new("ShaderNodeSeparateXYZ")
sl.new(stc.outputs["Object"], ssp.inputs[0])
rad = node(sn, "ShaderNodeVectorMath")
rad.operation = "LENGTH"
cmb = sn.new("ShaderNodeCombineXYZ")
sl.new(ssp.outputs["X"], cmb.inputs[0])
sl.new(ssp.outputs["Y"], cmb.inputs[1])
sl.new(cmb.outputs[0], rad.inputs[0])
zr = node(sn, "ShaderNodeMapRange", **{"From Min": -1.0, "From Max": 1.0, "To Min": 0.25, "To Max": 1.0})
sl.new(ssp.outputs["Z"], zr.inputs[0])
rr_ = node(sn, "ShaderNodeMath")
rr_.operation = "DIVIDE"
sl.new(rad.outputs["Value"], rr_.inputs[0])
sl.new(zr.outputs[0], rr_.inputs[1])
core = node(sn, "ShaderNodeMapRange", **{"From Min": 1.0, "From Max": 0.0, "To Min": 0.0, "To Max": 1.0})
sl.new(rr_.outputs[0], core.inputs[0])
snz = node(sn, "ShaderNodeTexNoise", Scale=3.5, Detail=6.0, Distortion=1.5)
sl.new(stc.outputs["Object"], snz.inputs["Vector"])
snm = node(sn, "ShaderNodeMapRange", **{"From Min": 0.45, "From Max": 0.75})
sl.new(snz.outputs["Fac"], snm.inputs[0])
fade = node(sn, "ShaderNodeMapRange", **{"From Min": -0.5, "From Max": 0.5, "To Min": 0.35, "To Max": 0.0})
sl.new(ssp.outputs["Z"], fade.inputs[0])
m1 = node(sn, "ShaderNodeMath")
m1.operation = "MULTIPLY"
sl.new(core.outputs[0], m1.inputs[0])
sl.new(snm.outputs[0], m1.inputs[1])
m2 = node(sn, "ShaderNodeMath")
m2.operation = "MULTIPLY"
sl.new(m1.outputs[0], m2.inputs[0])
sl.new(fade.outputs[0], m2.inputs[1])
sl.new(m2.outputs[0], sv.inputs["Density"])
sl.new(sv.outputs[0], sn["Material Output"].inputs["Volume"])
str_ = sn.new("ShaderNodeBsdfTransparent")
sl.new(str_.outputs[0], sn["Material Output"].inputs["Surface"])
smoke.data.materials.append(sm)
smoke.visible_shadow = False
# the old booley enclosure: a tumbled ring of field stones round the hut, and a creel and a pot at the door
random.seed(91)
for i in range(70):
    a = i / 70 * 6.28
    if 0.2 < (a - door_ang) % 6.28 < 0.8 or random.random() < 0.2:
        continue
    r = 7.5 + random.uniform(-0.3, 0.3)
    x, y = HUT.x + 1.0 + math.cos(a) * r, HUT.y + math.sin(a) * r * 0.85
    o = link_obj(f"Encl{i}", random.choice(WALLSTONES))
    o.location = (x, y, H(x, y) - 0.08)
    s = random.uniform(0.22, 0.4)
    o.scale = (s, s, s)
    o.rotation_euler = (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), a)
dp_ = Vector((HUT.x + math.cos(door_ang) * 3.4, HUT.y + math.sin(door_ang) * 3.4, 0))
creel("DoorCreel", (dp_.x + 0.6, dp_.y - 0.3, H(dp_.x + 0.6, dp_.y - 0.3)), (0, 0, 0.4))

# ================================================================ the road onward: a trodden ribbon up the valley, cairns marking it in snow
bm = bmesh.new()
prev = None
y = NEAR[3] - 4.0
ROAD = simple_mat("Road", (0.08, 0.065, 0.05, 1), 0.6, bump=0.8, bscale=6, var=0.6)
while y < 650:
    xc = rx(y)
    w = 1.15
    zl = H(xc - w, y, y < 900) + 0.06
    zr = H(xc + w, y, y < 900) + 0.06
    off = 0.0 if y < 900 else 0.5
    v1 = bm.verts.new((xc - w, y, zl + off))
    v2 = bm.verts.new((xc + w, y, zr + off))
    if prev:
        bm.faces.new((prev[0], prev[1], v2, v1))
    prev = (v1, v2)
    y += 0.8 if y < 200 else (3.0 if y < 900 else 8.0)
me = bpy.data.meshes.new("RoadOnward")
bm.to_mesh(me)
bm.free()
me.materials.append(ROAD)
link_obj("RoadOnward", me)

bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.7, radius2=0.12, depth=1.4)
for v in bm.verts:
    v.co += 0.12 * Vector((noise.noise(v.co * 3), noise.noise(v.co * 3 + Vector((4, 0, 0))), noise.noise(v.co * 3 + Vector((0, 9, 0)))))
    v.co.z += 0.7
me = bpy.data.meshes.new("RoadCairn")
bm.to_mesh(me)
bm.free()
me.materials.append(GRANITE)
y = 70.0
k = 0
while y < GAP_Y:
    x = rx(y) + 2.4 * (1 if k % 2 else -1)
    o = link_obj(f"RoadCairn{k}", me)
    o.location = (x, y, H(x, y, y < 900) - 0.15 + (0.5 if y >= 900 else 0))
    s = 1.0 + 0.6 * smooth(200, 1600, y)
    o.scale = (s, s, s)
    o.rotation_euler = (0, 0, random.uniform(0, 6))
    y += 55.0 + random.uniform(-10, 10)
    k += 1

# ================================================================ the beacon on the Gap: a round tower, its iron cresset cold and dark
BEA = Vector((rx(GAP_Y) + 18.0, GAP_Y + 10.0, 0))
bz = H(BEA.x, BEA.y, False) - 2.0
bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=6.0, depth=34, location=(BEA.x, BEA.y, bz + 17))
tw = bpy.context.object
tw.data.materials.append(GRANITE_WALL)
for v in tw.data.vertices:
    if v.co.z > 0:
        v.co.x *= 0.8
        v.co.y *= 0.8
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=5.6, depth=1.6, location=(BEA.x, BEA.y, bz + 34.5))
bpy.context.object.data.materials.append(GRANITE_WALL)
for i in range(10):  # cresset: iron hoops of a fire basket, cold
    a = i / 10 * 6.28
    tube(f"Cresset{i}", [Vector((BEA.x + math.cos(a) * 1.8, BEA.y + math.sin(a) * 1.8, bz + 35.2)),
                         Vector((BEA.x + math.cos(a) * 3.4, BEA.y + math.sin(a) * 3.4, bz + 40.0))], 0.2, IRON, segs=6, taper=0.0)
# a tumbled curtain wall on the saddle beside it
for i in range(60):
    x = BEA.x - 40 + i * 1.4
    y = BEA.y + 6 + 3 * math.sin(i * 0.3)
    o = link_obj(f"GapWall{i}", random.choice(WALLSTONES))
    hh = 2.6 * (0.4 + 0.6 * abs(math.sin(i * 0.21)))
    o.location = (x, y, H(x, y, False) - 0.5)
    o.scale = (2.2, 2.0, hh * 2.4)

# ================================================================ sky, low cloud and haze
world = bpy.data.worlds.new("Winter")
sc.world = world
world.use_nodes = True
wn, wl = world.node_tree.nodes, world.node_tree.links
bg = wn["Background"]
wtc = wn.new("ShaderNodeTexCoord")
wsep = wn.new("ShaderNodeSeparateXYZ")
wl.new(wtc.outputs["Generated"], wsep.inputs[0])
wmp = wn.new("ShaderNodeMapping")
wmp.inputs["Scale"].default_value = (1.0, 1.0, 5.0)
wl.new(wtc.outputs["Generated"], wmp.inputs[0])
cl = wn.new("ShaderNodeTexNoise")
cl.inputs["Scale"].default_value = 2.6
cl.inputs["Detail"].default_value = 10.0
cl.inputs["Roughness"].default_value = 0.62
wl.new(wmp.outputs[0], cl.inputs["Vector"])
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.05, 0.055, 0.065, 1)
ramp.color_ramp.elements[1].color = (0.34, 0.35, 0.37, 1)
ramp.color_ramp.elements[0].position = 0.4
ramp.color_ramp.elements[1].position = 0.68
wl.new(cl.outputs["Fac"], ramp.inputs[0])
# a pale break low in the south-west where the sun sits behind thin cloud
dirn = wn.new("ShaderNodeVectorMath")
dirn.operation = "DOT_PRODUCT"
dirn.inputs[1].default_value = (-0.6, -0.72, 0.25)
wl.new(wtc.outputs["Generated"], dirn.inputs[0])
glow = wn.new("ShaderNodeMapRange")
glow.inputs[1].default_value = 0.6
glow.inputs[2].default_value = 1.0
glow.inputs[3].default_value = 0.0
glow.inputs[4].default_value = 1.0
wl.new(dirn.outputs["Value"], glow.inputs[0])
gm = wn.new("ShaderNodeMix")
gm.data_type = "RGBA"
gm.blend_type = "ADD"
gm.inputs["B"].default_value = (0.55, 0.5, 0.44, 1)
wl.new(glow.outputs[0], gm.inputs["Factor"])
wl.new(ramp.outputs[0], gm.inputs["A"])
hz = wn.new("ShaderNodeMapRange")
hz.inputs[1].default_value = 0.5
hz.inputs[2].default_value = 0.85
hz.inputs[3].default_value = 1.35
hz.inputs[4].default_value = 0.55
wl.new(wsep.outputs["Z"], hz.inputs[0])
wmul = wn.new("ShaderNodeMix")
wmul.data_type = "RGBA"
wmul.blend_type = "MULTIPLY"
wmul.inputs["Factor"].default_value = 1.0
wl.new(gm.outputs["Result"], wmul.inputs["A"])
cmb = wn.new("ShaderNodeCombineColor")
for i in range(3):
    wl.new(hz.outputs[0], cmb.inputs[i])
wl.new(cmb.outputs[0], wmul.inputs["B"])
tint = wn.new("ShaderNodeMix")
tint.data_type = "RGBA"
tint.blend_type = "MULTIPLY"
tint.inputs["Factor"].default_value = 1.0
tint.inputs["B"].default_value = (0.9, 0.95, 1.05, 1)
wl.new(wmul.outputs["Result"], tint.inputs["A"])
wl.new(tint.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "2.4"))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 1200, 300))
fogbox = bpy.context.object
fogbox.scale = (3200, 2600, 700)
fm, fn, fl = mat("Haze")
fn.remove(fn["Principled BSDF"])
fv = fn.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.82, 0.85, 0.9, 1)
fgeo = fn.new("ShaderNodeNewGeometry")
fsp = fn.new("ShaderNodeSeparateXYZ")
fl.new(fgeo.outputs["Position"], fsp.inputs[0])
# distance haze grows up the valley; a low cloud deck clings round the summits above ~230 m
fy = node(fn, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 1800.0, "To Min": 0.0001, "To Max": 0.0007})
fl.new(fsp.outputs["Y"], fy.inputs[0])
fz = node(fn, "ShaderNodeMapRange", **{"From Min": 520.0, "From Max": 640.0, "To Min": 0.0, "To Max": 0.01})
fl.new(fsp.outputs["Z"], fz.inputs[0])
fnz = node(fn, "ShaderNodeTexNoise", Scale=0.012, Detail=8.0)
fl.new(fgeo.outputs["Position"], fnz.inputs["Vector"])
fnm = node(fn, "ShaderNodeMapRange", **{"From Min": 0.35, "From Max": 0.65, "To Min": 0.1, "To Max": 1.4})
fl.new(fnz.outputs["Fac"], fnm.inputs[0])
fzc = node(fn, "ShaderNodeMath")
fzc.operation = "MULTIPLY"
fl.new(fz.outputs[0], fzc.inputs[0])
fl.new(fnm.outputs[0], fzc.inputs[1])
# a wisp of valley mist lying low over the bog beyond the hut
fmist = node(fn, "ShaderNodeMapRange", **{"From Min": 6.0, "From Max": 0.0, "To Min": 0.0, "To Max": 0.006})
zrel = node(fn, "ShaderNodeMath")
zrel.operation = "MULTIPLY_ADD"
zrel.inputs[1].default_value = -0.02
fl.new(fsp.outputs["Y"], zrel.inputs[1]) if False else None
zsub = node(fn, "ShaderNodeMath")
zsub.operation = "SUBTRACT"
fl.new(fsp.outputs["Z"], zsub.inputs[0])
ymul = node(fn, "ShaderNodeMath")
ymul.operation = "MULTIPLY"
ymul.inputs[1].default_value = 0.02
fl.new(fsp.outputs["Y"], ymul.inputs[0])
fl.new(ymul.outputs[0], zsub.inputs[1])
fl.new(zsub.outputs[0], fmist.inputs[0])
fmy = node(fn, "ShaderNodeMapRange", **{"From Min": 60.0, "From Max": 160.0, "To Min": 0.0, "To Max": 1.0})
fl.new(fsp.outputs["Y"], fmy.inputs[0])
fmm = node(fn, "ShaderNodeMath")
fmm.operation = "MULTIPLY"
fl.new(fmist.outputs[0], fmm.inputs[0])
fl.new(fmy.outputs[0], fmm.inputs[1])
fmm2 = node(fn, "ShaderNodeMath")
fmm2.operation = "MULTIPLY"
fl.new(fmm.outputs[0], fmm2.inputs[0])
fl.new(fnm.outputs[0], fmm2.inputs[1])
a1 = node(fn, "ShaderNodeMath")
a1.operation = "ADD"
fl.new(fy.outputs[0], a1.inputs[0])
fl.new(fzc.outputs[0], a1.inputs[1])
a2 = node(fn, "ShaderNodeMath")
a2.operation = "ADD"
fl.new(a1.outputs[0], a2.inputs[0])
fl.new(fmm2.outputs[0], a2.inputs[1])
hz_scale = node(fn, "ShaderNodeMath")
hz_scale.operation = "MULTIPLY"
hz_scale.inputs[1].default_value = float(os.environ.get("FOG", "1.0"))
fl.new(a2.outputs[0], hz_scale.inputs[0])
fl.new(hz_scale.outputs[0], fv.inputs["Density"])
fl.new(fv.outputs[0], fn["Material Output"].inputs["Volume"])
ftr = fn.new("ShaderNodeBsdfTransparent")
fl.new(ftr.outputs[0], fn["Material Output"].inputs["Surface"])
fogbox.data.materials.append(fm)
fogbox.visible_shadow = False

sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = float(os.environ.get("SUN", "2.2"))
sun.angle = math.radians(6)
sun.color = (1.0, 0.94, 0.86)
so_ = link_obj("Sun", sun)
so_.rotation_euler = (math.radians(74), 0, math.radians(-22))  # low in the south-west, behind the camera's left shoulder

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "cairn":  # the heart of the place up close: the grave cairn, the sparth and the raven, the hut's glow behind
    co.location = (-0.9, 2.2, H(-0.9, 2.2) + 1.15)
    target = Vector((CAIRN.x - 0.4, CAIRN.y + 0.4, cbase + 0.95))
    cam.lens = 32
    focus = (Vector((CAIRN.x, CAIRN.y, cbase + 0.9)) - co.location).length
    fstop = 4.0
else:
    co.location = (0.9, -3.5, H(0.9, -3.5) + 1.7)
    target = Vector((rx(300.0) - 6.0, 300.0, H(rx(300), 300.0, False) + 3.0))
    cam.lens = 24
    focus = 14.0
    fstop = 11.0
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
cam.dof.use_dof = True
cam.dof.focus_distance = focus
cam.dof.aperture_fstop = fstop
cam.clip_end = 12000

r = sc.render
r.engine = "CYCLES"
r.resolution_x, r.resolution_y = 1600, 900
r.resolution_percentage = int(os.environ.get("PCT", "100"))
sc.cycles.device = "CPU"
sc.cycles.samples = SAMPLES
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 6
sc.cycles.transparent_max_bounces = 24
sc.cycles.volume_bounces = 0
sc.cycles.volume_step_rate = float(os.environ.get("VSTEP", "8"))
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.0"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
