"""Kilfarrow, the Act 3 abbey town: arrival at the town gate up the road out of Doirewood, and the market street
inside, running up to the Thorn Abbess's abbey and its barricaded alms gate.
A Norman-Irish walled town (Fethard, Kilmallock) on a rise above the oakwood, stone and limewashed houses under
thatch and stone slates, a market cross, a refuge holding out against the thorn that pours out of the abbey above it.
Standalone concept art, photoreal Blender/Cycles. Not a game view. One self-contained script (no exec, no pickle, no cache).

Run (both pack images come from this one script):
  CAM=gate   python kilfarrow.py -- gate.png 40   && python grade.py gate.png   01_the_gate_of_kilfarrow.jpg
  CAM=street python kilfarrow.py -- street.png 40 && python grade.py street.png 02_the_market_street_to_the_abbey.jpg
Env: CAM=gate|street, PCT=50 for half-size tests, DENS=1.0 scales ground cover, NORENDER=1 to build only,
RAYPICK="u,v" prints the object under a pixel. grade.py takes RAIN, SAT, CA.
"""
import math, os, random, sys, time
T0 = time.time()
_p = print
print = lambda *a, **k: _p(f"[{time.time() - T0:6.1f}s]", *a, **k)
import bpy, bmesh
from mathutils import Vector, Euler, Matrix, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/kil/kil.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 40
CAM = os.environ.get("CAM", "gate")
DENS = float(os.environ.get("DENS", "1.0"))
random.seed(1541)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection


# ================================================================ land: the town gate at the origin facing -y (south, down to Doirewood).
# Outside: rough pasture falling to the wood, a wet ditch under the wall. Inside: a level street rising to the abbey.
def wall_y(x):
    return 0.0012 * x * x + 0.4 * math.sin(x * 0.07)


def road_x(y):
    t = max(0.0, -12.0 - y)
    return 5.0 * (1 - math.cos(t * 0.035)) + 1.8 * math.sin(t * 0.07)


def road_w(y):
    return 1.6 + 0.2 * math.sin(y * 0.37)


def street_half(y):
    # main street 9 m wide, opening into the market place, narrowing again at the abbey's alms gate
    return 4.6 + 9.0 * smooth(15, 21, y) * (1 - smooth(34, 40, y)) - 0.6 * smooth(40, 44, y)


PRECINCT_Y = 46.0


def H_in(x, y):
    return 9.0 + 0.1 * max(y, 0.0) + 3.0 * smooth(PRECINCT_Y, 62, y)


def H(x, y):
    d = y - wall_y(x)
    if d > 0.5:
        h = H_in(x, y) + 0.06 * fbm(x, y, 0.3, 4.0) + 0.02 * nz(x, y, 2.0, 5.0)
        # the street and market place: trodden, a little dished, wheel ruts down the middle
        t = abs(x) - street_half(y)
        if y < PRECINCT_Y + 2:
            h -= 0.12 * (1 - smooth(-1.0, 0.5, t))
            for rx in (-0.8, 0.8):
                h -= 0.05 * (1 - smooth(0.0, 0.22, abs(x - rx))) * (1 - smooth(14, 20, y))
        # rising behind the abbey and away from the street, so the roofs climb
        h += 0.5 * smooth(20, 60, abs(x))
        return h
    s = smooth(-80, -10, d)
    h = 1.0 + 7.2 * s + 0.9 * fbm(x, y, 0.04, 1.0) * (1 - 0.6 * s) + 0.18 * fbm(x, y, 0.35, 2.0) + 0.03 * nz(x, y, 3.0, 3.0)
    h += 0.004 * max(0.0, abs(x) - 40) ** 2 * (1 - s)  # the valley sides
    # the town ditch: a wet fosse under the wall
    h -= 2.6 * (1 - smooth(1.4, 3.6, abs(d + 6.2))) * (1 - smooth(60, 90, abs(x)))
    h += 1.7 * (1 - smooth(2.0, 10.0, math.hypot(x - 10.5, y + 26.5)))  # a grassy knoll by the road: the first place the town shows whole
    h = h + (H_in(x, y) - h) * smooth(-3.2, 0.5, d)
    # the road: a sunken way churned to mud by carts and feet
    if y < -1.5:
        t = abs(x - road_x(y))
        w = road_w(y)
        h -= 0.38 * (1 - smooth(w, w + 1.2, t)) * smooth(-4, -12, y)
        for rx in (-0.75, 0.75):
            h -= 0.07 * (1 - smooth(0.0, 0.25, abs(x - road_x(y) - rx)))
        h += 0.18 * smooth(w + 0.6, w + 1.6, t) * (1 - smooth(w + 1.8, w + 3.5, t))
    return h


# ================================================================ shared helpers and materials, inlined from tools/art/inspiration/blender/scene_kit.py
# Self-contained: no file cache and no code loading (QA/security review on PR 111). Primitives go through prim() below.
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


# ================================================================ materials
def wood(name, dark, light, tar=0.0, scale=(0.6, 24.0, 24.0)):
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
    # per-object tone shift so no two timbers match
    oi = n.new("ShaderNodeObjectInfo")
    hsv = n.new("ShaderNodeHueSaturation")
    vmr = node(n, "ShaderNodeMapRange", **{"To Min": 0.7, "To Max": 1.3})
    l.new(oi.outputs["Random"], vmr.inputs[0])
    l.new(vmr.outputs[0], hsv.inputs["Value"])
    l.new(ramp.outputs[0], hsv.inputs["Color"])
    # weed-slimed, wet foot of each timber near the sand and waterline
    geo = n.new("ShaderNodeNewGeometry")
    sepw = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sepw.inputs[0])
    foot = node(n, "ShaderNodeMapRange", **{"From Min": 1.1, "From Max": 0.1})
    l.new(sepw.outputs["Z"], foot.inputs[0])
    mix = n.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["B"].default_value = (0.03, 0.04, 0.015, 1)
    l.new(foot.outputs[0], mix.inputs["Factor"])
    l.new(hsv.outputs[0], mix.inputs["A"])
    salt = node(n, "ShaderNodeTexNoise", Scale=1.2, Detail=6.0)
    l.new(tc.outputs["Object"], salt.inputs["Vector"])
    saltm = node(n, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 0.75, "To Max": 0.45})
    l.new(salt.outputs["Fac"], saltm.inputs[0])
    smix = n.new("ShaderNodeMix")
    smix.data_type = "RGBA"
    smix.inputs["B"].default_value = (0.32, 0.31, 0.29, 1)
    l.new(saltm.outputs[0], smix.inputs["Factor"])
    l.new(mix.outputs["Result"], smix.inputs["A"])
    barn = node(n, "ShaderNodeTexVoronoi", Scale=60.0)
    l.new(tc.outputs["Object"], barn.inputs["Vector"])
    bm_ = node(n, "ShaderNodeMapRange", **{"From Min": 0.2, "From Max": 0.08})
    l.new(barn.outputs["Distance"], bm_.inputs[0])
    bmask = node(n, "ShaderNodeMath")
    bmask.operation = "MULTIPLY"
    l.new(bm_.outputs[0], bmask.inputs[0])
    l.new(foot.outputs[0], bmask.inputs[1])
    bmix = n.new("ShaderNodeMix")
    bmix.data_type = "RGBA"
    bmix.inputs["B"].default_value = (0.4, 0.39, 0.36, 1)
    l.new(bmask.outputs[0], bmix.inputs["Factor"])
    l.new(smix.outputs["Result"], bmix.inputs["A"])
    l.new(bmix.outputs["Result"], b.inputs["Base Color"])
    rr = node(n, "ShaderNodeMapRange", **{"To Min": 0.65 - tar * 0.35, "To Max": 0.25})
    l.new(foot.outputs[0], rr.inputs[0])
    l.new(rr.outputs[0], b.inputs["Roughness"])
    cracks = node(n, "ShaderNodeTexVoronoi", Scale=2.0)
    cracks.feature = "DISTANCE_TO_EDGE"
    mp2 = n.new("ShaderNodeMapping")
    mp2.inputs["Scale"].default_value = (0.8, 10.0, 10.0)
    l.new(tc.outputs["UV"], mp2.inputs[0])
    l.new(mp2.outputs[0], cracks.inputs["Vector"])
    hadd = node(n, "ShaderNodeMath")
    hadd.operation = "MULTIPLY_ADD"
    hadd.inputs[1].default_value = 1.5
    l.new(cracks.outputs["Distance"], hadd.inputs[0])
    l.new(grain.outputs["Fac"], hadd.inputs[2])
    bump = node(n, "ShaderNodeBump", Strength=0.55, Distance=0.006)
    l.new(hadd.outputs[0], bump.inputs["Height"])
    l.new(bump.outputs[0], b.inputs["Normal"])
    return m


OAK = wood("Oak", (0.05, 0.042, 0.033, 1), (0.27, 0.24, 0.2, 1))
TARRED = wood("TarredOak", (0.014, 0.012, 0.01, 1), (0.075, 0.062, 0.05, 1), tar=1.0)
DRIFT = wood("Driftwood", (0.16, 0.15, 0.135, 1), (0.42, 0.4, 0.36, 1))
PINE = wood("Pine", (0.11, 0.075, 0.045, 1), (0.3, 0.22, 0.14, 1))
IRON = simple_mat("Iron", (0.05, 0.04, 0.035, 1), 0.7, 0.6, bump=0.4, bscale=80, var=0.6)
RUST = simple_mat("Rust", (0.16, 0.07, 0.035, 1), 0.85, 0.0, bump=0.6, bscale=60, var=0.5)
ROPE = simple_mat("Rope", (0.17, 0.14, 0.09, 1), 0.85, bump=0.6, bscale=120, var=0.4)
TARROPE = simple_mat("TarRope", (0.04, 0.032, 0.022, 1), 0.5, bump=0.6, bscale=120)


def barrel(name, loc, rot, scale=1.0, burst=False):
    H_, R = 0.9 * scale, 0.31 * scale
    bm = bmesh.new()
    rings = []
    NSV = 22
    for i in range(13):
        t = i / 12
        z = (t - 0.5) * H_
        r = R * (0.86 + 0.14 * math.sin(math.pi * t))
        ring = []
        for k in range(NSV * 2):
            a = k / (NSV * 2) * 2 * math.pi
            groove = 0.985 if k % 2 == 0 else 1.0  # stave joints
            if burst and k in range(10, 16) and 0.15 < t < 0.85:
                groove = 0.75
            ring.append(bm.verts.new((r * groove * math.cos(a), r * groove * math.sin(a), z)))
        rings.append(ring)
    for i in range(12):
        for k in range(NSV * 2):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % (NSV * 2)], rings[i + 1][(k + 1) % (NSV * 2)], rings[i + 1][k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(OAK)
    o = link_obj(name, me)
    o.location, o.rotation_euler = loc, rot
    for t in (0.1, 0.27, 0.73, 0.9):  # iron and withy hoops
        z = (t - 0.5) * H_
        r = R * (0.86 + 0.14 * math.sin(math.pi * t)) + 0.006
        _last = prim("torus", major_radius=r, minor_radius=0.012 * scale, major_segments=40, minor_segments=6, location=(0, 0, z))
        hp = _last
        hp.data.materials.append(RUST if t in (0.1, 0.9) else IRON)
        hp.parent = o
    return o


def crate(name, loc, rot, size=(0.7, 0.5, 0.45), broken=False):
    sx, sy, sz = size
    parts = []
    for side in range(6):
        if broken and side == 4:
            continue
        for k in range(3):  # three boards per side
            if side < 2:
                w = (sx / 3, 0.02, sz)
                o = (-sx / 2 + sx / 6 + k * sx / 3, (sy / 2 if side == 0 else -sy / 2), 0)
            elif side < 4:
                w = (0.02, sy / 3, sz)
                o = ((sx / 2 if side == 2 else -sx / 2), -sy / 2 + sy / 6 + k * sy / 3, 0)
            else:
                w = (sx, sy / 3, 0.02)
                o = (0, -sy / 2 + sy / 6 + k * sy / 3, (sz / 2 if side == 4 else -sz / 2))
            _last = prim("cube", size=1, location=o)
            bd = _last
            bd.scale = (w[0] * random.uniform(0.96, 1.0), w[1] * random.uniform(0.92, 1.0), w[2] * random.uniform(0.96, 1.0))
            bd.data.materials.append(OAK if random.random() > 0.35 else TARRED)
            parts.append(bd)
    e = bpy.data.objects.new(name, None)
    COL.objects.link(e)
    for p in parts:
        p.parent = e
    e.location, e.rotation_euler = loc, rot
    return e


def sack(name, loc, scale):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=6, use_grid_fill=True)
    for v in bm.verts:
        p = v.co
        r = p.normalized() * 0.5
        q = p.lerp(r, 0.65)
        q.z = q.z * 0.45 if q.z > 0 else q.z * 0.3
        q += Vector((0, 0, 0)) + p * 0.08 * noise.noise(p * 4)
        v.co = Vector((q.x * scale[0], q.y * scale[1], q.z * scale[2]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(SACKCLOTH)
    o = link_obj(name, me)
    ss = o.modifiers.new("S", "SUBSURF")
    ss.levels = 1
    o.location = loc
    o.rotation_euler = (0, 0, random.uniform(0, 6.28))
    return o


SACKCLOTH = simple_mat("Sackcloth", (0.22, 0.18, 0.12, 1), 0.9, bump=0.4, bscale=200, var=0.5)
def grass_clump(name, nblades, hmin, hmax, spread, seed):
    random.seed(seed)
    bm = bmesh.new()
    for b_ in range(nblades):
        a = random.uniform(0, 6.28)
        lean = random.uniform(0.15, 0.6)
        h = random.uniform(hmin, hmax)
        w = random.uniform(0.004, 0.008)
        base = Vector((math.cos(a), math.sin(a), 0)) * random.uniform(0, spread)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        prev = None
        for k in range(7):
            t = k / 6
            p = base + d * lean * h * t ** 1.8 + Vector((0, 0, h * t * (1 - 0.25 * lean * t)))
            ww = w * (1 - t) + 0.0005
            v1, v2 = bm.verts.new(p + side * ww), bm.verts.new(p - side * ww)
            if prev:
                bm.faces.new((prev[0], prev[1], v2, v1))
            prev = (v1, v2)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(GRASS)
    o = link_obj(name, me)
    o.hide_render = True
    o.location = (0, 0, -50)
    return o





def prim(kind, location=(0, 0, 0), rotation=(0, 0, 0), size=1.0, radius=1.0, radius1=1.0, radius2=0.0, depth=2.0, vertices=32,
         segments=32, ring_count=16, subdivisions=2, major_radius=1.0, minor_radius=0.25, major_segments=48, minor_segments=12, fill_type="NGON"):
    """bmesh stand-in for bpy.ops.mesh.primitive_*_add: no operator, no depsgraph update per call (bpy.ops crawls in a big scene)."""
    bm = bmesh.new()
    if kind == "uv_sphere":
        bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=ring_count, radius=radius)
    elif kind == "ico_sphere":
        bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    elif kind == "cone":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=vertices, radius1=radius1, radius2=radius2, depth=depth)
    elif kind == "cylinder":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=vertices, radius1=radius, radius2=radius, depth=depth)
    elif kind == "circle":
        bmesh.ops.create_circle(bm, cap_ends=True, segments=vertices, radius=radius)
    elif kind == "cube":
        bmesh.ops.create_cube(bm, size=size, calc_uvs=True)
    elif kind == "torus":
        rings = []
        for i in range(major_segments):
            a = i / major_segments * 2 * math.pi
            c = Vector((math.cos(a), math.sin(a), 0)) * major_radius
            out = Vector((math.cos(a), math.sin(a), 0))
            rings.append([bm.verts.new(c + (out * math.cos(b_) + Vector((0, 0, math.sin(b_)))) * minor_radius)
                          for b_ in [j / minor_segments * 2 * math.pi for j in range(minor_segments)]])
        for i in range(major_segments):
            for j in range(minor_segments):
                r0, r1 = rings[i], rings[(i + 1) % major_segments]
                bm.faces.new((r0[j], r1[j], r1[(j + 1) % minor_segments], r0[(j + 1) % minor_segments]))
    me = bpy.data.meshes.new(kind)
    bm.to_mesh(me)
    bm.free()
    if kind in ("uv_sphere", "ico_sphere", "torus"):
        for p in me.polygons:
            p.use_smooth = True
    o = link_obj(kind, me)
    o.location = location
    o.rotation_euler = rotation
    return o




def grid_mesh(name, x0, x1, y0, y1, nx, ny, skip=None, zoff=0.0):
    verts, faces = [], []
    for j in range(ny + 1):
        y = y0 + (y1 - y0) * j / ny
        for i in range(nx + 1):
            x = x0 + (x1 - x0) * i / nx
            verts.append((x, y, H(x, y) + zoff))
    for j in range(ny):
        for i in range(nx):
            if skip:
                x, y = x0 + (x1 - x0) * (i + 0.5) / nx, y0 + (y1 - y0) * (j + 0.5) / ny
                if skip(x, y):
                    continue
            a = j * (nx + 1) + i
            faces.append((a, a + 1, a + nx + 2, a + nx + 1))
    return mesh_obj(name, verts, faces)


# fine core patch round both cameras, and a coarse world around it with a hole under the patch
CORE = (-34.0, 34.0, -48.0, 52.0)
print("terrain")
fine = grid_mesh("LandFine", CORE[0], CORE[1], CORE[2], CORE[3], 272, 400)
coarse = grid_mesh("LandCoarse", -320, 320, -320, 420, 320, 370,
                   skip=lambda x, y: CORE[0] + 1.5 < x < CORE[1] - 1.5 and CORE[2] + 1.5 < y < CORE[3] - 1.5)


def masks(o):
    me = o.data
    ar = me.attributes.new("road", "FLOAT", "POINT")
    at = me.attributes.new("town", "FLOAT", "POINT")
    for v in me.vertices:
        x, y = v.co.x, v.co.y
        d = y - wall_y(x)
        r = 0.0
        if y < -1.0:
            r = (1 - smooth(road_w(y) - 0.3, road_w(y) + 0.6, abs(x - road_x(y))))
        if d > 0.5 and y < PRECINCT_Y + 1:
            r = max(r, 1 - smooth(-0.6, 0.6, abs(x) - street_half(y)))
        if abs(x) < 2.2 and -10 < y < 3:
            r = max(r, 1.0)
        ar.data[v.index].value = r
        at.data[v.index].value = smooth(0.0, 2.0, d)


masks(fine)
masks(coarse)


def ground_material():
    """Pasture outside the walls (winter grass, rush, russet dead bracken), trodden mud and cobble inside, a churned road."""
    m, n, l = mat("Ground")
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    ar = n.new("ShaderNodeAttribute")
    ar.attribute_name = "road"
    at = n.new("ShaderNodeAttribute")
    at.attribute_name = "town"
    big = node(n, "ShaderNodeTexNoise", Scale=0.25, Detail=6.0)
    l.new(tc.outputs["Object"], big.inputs["Vector"])
    fine_ = node(n, "ShaderNodeTexNoise", Scale=7.0, Detail=12.0, Roughness=0.65)
    l.new(tc.outputs["Object"], fine_.inputs["Vector"])
    mx = node(n, "ShaderNodeMath")
    mx.operation = "MULTIPLY_ADD"
    mx.inputs[1].default_value = 0.35
    l.new(fine_.outputs["Fac"], mx.inputs[0])
    l.new(big.outputs["Fac"], mx.inputs[2])
    sub = node(n, "ShaderNodeMath")
    sub.operation = "SUBTRACT"
    sub.inputs[1].default_value = 0.17
    l.new(mx.outputs[0], sub.inputs[0])
    gr = n.new("ShaderNodeValToRGB")
    el = gr.color_ramp.elements
    el[0].position, el[0].color = 0.28, (0.045, 0.06, 0.018, 1)  # dark wet sward
    el[1].position, el[1].color = 0.75, (0.19, 0.15, 0.08, 1)  # straw-dead winter grass
    e = el.new(0.45)
    e.color = (0.085, 0.095, 0.03, 1)
    e = el.new(0.6)
    e.color = (0.12, 0.07, 0.03, 1)  # russet bracken litter
    l.new(sub.outputs[0], gr.inputs[0])
    # town ground: trodden earth, straw, lime-grey cobbles showing in patches
    cob = node(n, "ShaderNodeTexVoronoi", Scale=9.0, Randomness=0.9)
    cob.feature = "DISTANCE_TO_EDGE"
    l.new(tc.outputs["Object"], cob.inputs["Vector"])
    cobc = n.new("ShaderNodeValToRGB")
    cobc.color_ramp.elements[0].color = (0.02, 0.017, 0.013, 1)
    cobc.color_ramp.elements[1].position = 0.12
    cobc.color_ramp.elements[1].color = (0.085, 0.082, 0.076, 1)
    l.new(cob.outputs["Distance"], cobc.inputs[0])
    mud = n.new("ShaderNodeValToRGB")
    mud.color_ramp.elements[0].color = (0.02, 0.016, 0.011, 1)
    mud.color_ramp.elements[1].color = (0.075, 0.058, 0.038, 1)
    l.new(fine_.outputs["Fac"], mud.inputs[0])
    cpat = node(n, "ShaderNodeTexNoise", Scale=0.6, Detail=4.0)
    l.new(tc.outputs["Object"], cpat.inputs["Vector"])
    cpm = node(n, "ShaderNodeMapRange", **{"From Min": 0.48, "From Max": 0.56})
    l.new(cpat.outputs["Fac"], cpm.inputs[0])
    tcol = n.new("ShaderNodeMix")
    tcol.data_type = "RGBA"
    l.new(cpm.outputs[0], tcol.inputs["Factor"])
    l.new(mud.outputs[0], tcol.inputs["A"])
    l.new(cobc.outputs[0], tcol.inputs["B"])
    # inside the walls off the street: grassy yards gone to mud
    tg = n.new("ShaderNodeMix")
    tg.data_type = "RGBA"
    tg.inputs["Factor"].default_value = 0.55
    l.new(gr.outputs[0], tg.inputs["A"])
    l.new(mud.outputs[0], tg.inputs["B"])
    m1 = n.new("ShaderNodeMix")
    m1.data_type = "RGBA"
    l.new(at.outputs["Fac"], m1.inputs["Factor"])
    l.new(gr.outputs[0], m1.inputs["A"])
    l.new(tg.outputs["Result"], m1.inputs["B"])
    # road/street: outside it is mud; inside the walls it is mud and cobble
    rc = n.new("ShaderNodeMix")
    rc.data_type = "RGBA"
    l.new(at.outputs["Fac"], rc.inputs["Factor"])
    l.new(mud.outputs[0], rc.inputs["A"])
    l.new(tcol.outputs["Result"], rc.inputs["B"])
    m2 = n.new("ShaderNodeMix")
    m2.data_type = "RGBA"
    l.new(ar.outputs["Fac"], m2.inputs["Factor"])
    l.new(m1.outputs["Result"], m2.inputs["A"])
    l.new(rc.outputs["Result"], m2.inputs["B"])
    l.new(m2.outputs["Result"], b.inputs["Base Color"])
    # puddles in the ruts: near-mirror where water stands
    pn = node(n, "ShaderNodeTexNoise", Scale=0.7, Detail=3.0)
    l.new(tc.outputs["Object"], pn.inputs["Vector"])
    pud = node(n, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 0.44})
    l.new(pn.outputs["Fac"], pud.inputs[0])
    pm = node(n, "ShaderNodeMath")
    pm.operation = "MULTIPLY"
    l.new(pud.outputs[0], pm.inputs[0])
    l.new(ar.outputs["Fac"], pm.inputs[1])
    rg = node(n, "ShaderNodeMapRange", **{"To Min": 0.8, "To Max": 0.012})
    l.new(pm.outputs[0], rg.inputs[0])
    l.new(rg.outputs[0], b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.3
    hb = node(n, "ShaderNodeMath")
    hb.operation = "MULTIPLY_ADD"
    hb.inputs[1].default_value = 0.6
    l.new(cob.outputs["Distance"], hb.inputs[0])
    l.new(fine_.outputs["Fac"], hb.inputs[2])
    flat = node(n, "ShaderNodeMapRange", **{"To Min": 1.0, "To Max": 0.0})
    l.new(pm.outputs[0], flat.inputs[0])
    hh = node(n, "ShaderNodeMath")
    hh.operation = "MULTIPLY"
    l.new(hb.outputs[0], hh.inputs[0])
    l.new(flat.outputs[0], hh.inputs[1])
    bp = node(n, "ShaderNodeBump", Strength=0.55, Distance=0.04)
    l.new(hh.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


GROUND = ground_material()
fine.data.materials.append(GROUND)
coarse.data.materials.append(GROUND)

# ================================================================ materials and builders for the wood (from the Doirewood pack)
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
THORNBARK = simple_mat("ThornWood", (0.06, 0.03, 0.028, 1), 0.38, bump=0.5, bscale=40, var=0.5)  # dark wine-black thorn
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
BLOOM = emissive("BloomViolet", (0.45, 0.16, 0.85, 1), 0.7)  # thorn blossom glow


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


# ================================================================ stonework, thatch and smoke materials (from the Ballywrack pack)
STONE_TEX = bpy.data.textures.new("Stones", "VORONOI")
STONE_TEX.noise_scale = 0.12
STONE_TEX.distance_metric = "DISTANCE"
STONE_TEX.noise_intensity = 1.0


def stone_material(name, base, lichen, joints=True):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    vor = node(n, "ShaderNodeTexVoronoi", Scale=4.5)
    l.new(tc.outputs["Object"], vor.inputs["Vector"])
    gap = node(n, "ShaderNodeTexVoronoi", Scale=4.5)
    gap.feature = "DISTANCE_TO_EDGE"
    l.new(tc.outputs["Object"], gap.inputs["Vector"])
    gm = node(n, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 0.06 if joints else 0.0001})
    l.new(gap.outputs["Distance"], gm.inputs[0])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = base
    ramp.color_ramp.elements[1].color = tuple(min(1.0, c * 1.9) for c in base[:3]) + (1,)
    l.new(vor.outputs["Color"], ramp.inputs[0])
    dark = n.new("ShaderNodeMix")
    dark.data_type = "RGBA"
    dark.inputs["A"].default_value = (0.01, 0.01, 0.01, 1)
    l.new(gm.outputs[0], dark.inputs["Factor"])
    l.new(ramp.outputs[0], dark.inputs["B"])
    ln_ = node(n, "ShaderNodeTexNoise", Scale=9.0, Detail=8.0)
    l.new(tc.outputs["Object"], ln_.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.55, "From Max": 0.7, "To Max": 0.85})
    l.new(ln_.outputs["Fac"], lm.inputs[0])
    lc = n.new("ShaderNodeMix")
    lc.data_type = "RGBA"
    lc.inputs["B"].default_value = lichen
    l.new(lm.outputs[0], lc.inputs["Factor"])
    l.new(dark.outputs["Result"], lc.inputs["A"])
    l.new(lc.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.65
    hs = node(n, "ShaderNodeMath")
    hs.operation = "ADD"
    l.new(gm.outputs[0], hs.inputs[0])
    l.new(ln_.outputs["Fac"], hs.inputs[1])
    bp = node(n, "ShaderNodeBump", Strength=0.7, Distance=0.04)
    l.new(hs.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m
def rubble_material(name, c1=(0.17, 0.165, 0.155, 1), c2=(0.075, 0.074, 0.07, 1), mortar=(0.14, 0.135, 0.125, 1), wash=None, row=0.24, bw=0.48):
    """Coursed limestone rubble with lime mortar: irregular blocks, rain streaks down from every ledge, damp dark base."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sep.inputs[0])
    # wobble the brick lattice so courses wander and blocks differ in size
    wob = node(n, "ShaderNodeTexNoise", Scale=1.9, Detail=4.0)
    l.new(tc.outputs["Object"], wob.inputs["Vector"])
    wv = n.new("ShaderNodeVectorMath")
    wv.operation = "MULTIPLY_ADD"
    wv.inputs[1].default_value = (0.32, 0.32, 0.12)
    l.new(wob.outputs["Color"], wv.inputs[0])
    l.new(tc.outputs["Object"], wv.inputs[2])
    # bricks run along X and Y walls: use (x+y, z) so every face gets courses
    ad = n.new("ShaderNodeMath")
    ad.operation = "ADD"
    sw = n.new("ShaderNodeSeparateXYZ")
    l.new(wv.outputs[0], sw.inputs[0])
    l.new(sw.outputs["X"], ad.inputs[0])
    l.new(sw.outputs["Y"], ad.inputs[1])
    cv = n.new("ShaderNodeCombineXYZ")
    l.new(ad.outputs[0], cv.inputs["X"])
    l.new(sw.outputs["Z"], cv.inputs["Y"])
    # random rubble: irregular stones, wider than tall, laid in rough courses (voronoi cells on a squashed lattice)
    smap = n.new("ShaderNodeMapping")
    smap.inputs["Scale"].default_value = (1.2 / bw, 1.1 / row, 1.0)
    l.new(cv.outputs[0], smap.inputs[0])
    sv = node(n, "ShaderNodeTexVoronoi", Scale=1.0, Randomness=0.85)
    l.new(smap.outputs[0], sv.inputs["Vector"])
    se = node(n, "ShaderNodeTexVoronoi", Scale=1.0, Randomness=0.85)
    se.feature = "DISTANCE_TO_EDGE"
    l.new(smap.outputs[0], se.inputs["Vector"])
    sramp = n.new("ShaderNodeValToRGB")
    sramp.color_ramp.elements[0].color = c2
    sramp.color_ramp.elements[1].color = c1
    sramp.color_ramp.elements[0].position = 0.1
    sramp.color_ramp.elements[1].position = 0.9
    ssep = n.new("ShaderNodeSeparateColor")
    l.new(sv.outputs["Color"], ssep.inputs[0])
    l.new(ssep.outputs[0], sramp.inputs[0])
    mmask = node(n, "ShaderNodeMapRange", **{"From Min": 0.09, "From Max": 0.045})
    l.new(se.outputs["Distance"], mmask.inputs[0])
    smix = n.new("ShaderNodeMix")
    smix.data_type = "RGBA"
    smix.inputs["B"].default_value = mortar
    l.new(mmask.outputs[0], smix.inputs["Factor"])
    l.new(sramp.outputs[0], smix.inputs["A"])

    pillow = node(n, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 0.16, "To Min": 1.0, "To Max": 0.0})  # stones dome, mortar sinks
    l.new(se.outputs["Distance"], pillow.inputs[0])

    class _BR:  # stand-in for the brick node's outputs below
        outputs = {"Color": smix.outputs["Result"], "Fac": pillow.outputs[0]}
    br = _BR
    # per-block grain
    gr = node(n, "ShaderNodeTexNoise", Scale=14.0, Detail=10.0)
    l.new(tc.outputs["Object"], gr.inputs["Vector"])
    gmul = n.new("ShaderNodeMix")
    gmul.data_type = "RGBA"
    gmul.blend_type = "MULTIPLY"
    gmul.inputs["Factor"].default_value = 0.6
    pt = node(n, "ShaderNodeTexNoise", Scale=0.45, Detail=5.0, Roughness=0.6)
    l.new(tc.outputs["Object"], pt.inputs["Vector"])
    ptr = n.new("ShaderNodeValToRGB")
    ptr.color_ramp.elements[0].color = (0.35, 0.35, 0.35, 1)
    ptr.color_ramp.elements[1].color = (1.0, 0.97, 0.9, 1)
    l.new(pt.outputs["Fac"], ptr.inputs[0])
    pmx = n.new("ShaderNodeMix")
    pmx.data_type = "RGBA"
    pmx.blend_type = "MULTIPLY"
    pmx.inputs["Factor"].default_value = 1.0
    l.new(br.outputs["Color"], pmx.inputs["A"])
    l.new(ptr.outputs[0], pmx.inputs["B"])
    l.new(pmx.outputs["Result"], gmul.inputs["A"])
    l.new(gr.outputs["Color"], gmul.inputs["B"])
    # rain streaks: noise stretched tall
    stm = n.new("ShaderNodeMapping")
    stm.inputs["Scale"].default_value = (3.0, 3.0, 0.15)
    l.new(tc.outputs["Object"], stm.inputs[0])
    st = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=4.0)
    l.new(stm.outputs[0], st.inputs["Vector"])
    stv = node(n, "ShaderNodeMapRange", **{"From Min": 0.42, "From Max": 0.62, "To Max": 0.75})
    l.new(st.outputs["Fac"], stv.inputs[0])
    smx = n.new("ShaderNodeMix")
    smx.data_type = "RGBA"
    smx.inputs["B"].default_value = (0.03, 0.032, 0.03, 1)
    l.new(stv.outputs[0], smx.inputs["Factor"])
    l.new(gmul.outputs["Result"], smx.inputs["A"])
    # lichen and green algae low down, damp at the foot
    lnz = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=8.0)
    l.new(tc.outputs["Object"], lnz.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.58, "From Max": 0.72, "To Max": 0.7})
    l.new(lnz.outputs["Fac"], lm.inputs[0])
    lc = n.new("ShaderNodeMix")
    lc.data_type = "RGBA"
    lc.inputs["B"].default_value = (0.2, 0.2, 0.11, 1)
    l.new(lm.outputs[0], lc.inputs["Factor"])
    l.new(smx.outputs["Result"], lc.inputs["A"])
    damp = node(n, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 3.5, "To Min": 0.75, "To Max": 0.0})
    l.new(sep.outputs["Z"], damp.inputs[0])
    dmx = n.new("ShaderNodeMix")
    dmx.data_type = "RGBA"
    dmx.inputs["B"].default_value = (0.03, 0.04, 0.02, 1)
    l.new(damp.outputs[0], dmx.inputs["Factor"])
    l.new(lc.outputs["Result"], dmx.inputs["A"])
    out = dmx.outputs["Result"]
    if wash is not None:
        # limewash over the rubble: flaking in patches, greying with rain from the eaves down, green-black at the foot
        wn = node(n, "ShaderNodeTexNoise", Scale=0.8, Detail=6.0, Roughness=0.65)
        l.new(tc.outputs["Object"], wn.inputs["Vector"])
        wm = node(n, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.54})
        l.new(wn.outputs["Fac"], wm.inputs[0])
        wc = n.new("ShaderNodeMix")
        wc.data_type = "RGBA"
        wc.blend_type = "MULTIPLY"
        wc.inputs["Factor"].default_value = 0.55
        wc.inputs["A"].default_value = wash
        l.new(gr.outputs["Color"], wc.inputs["B"])
        ws = n.new("ShaderNodeMix")
        ws.data_type = "RGBA"
        ws.inputs["B"].default_value = tuple(c * 0.62 for c in wash[:3]) + (1,)
        l.new(stv.outputs[0], ws.inputs["Factor"])
        l.new(wc.outputs["Result"], ws.inputs["A"])
        wd = n.new("ShaderNodeMix")
        wd.data_type = "RGBA"
        wd.inputs["B"].default_value = (0.035, 0.04, 0.025, 1)
        l.new(damp.outputs[0], wd.inputs["Factor"])
        l.new(ws.outputs["Result"], wd.inputs["A"])
        wf = n.new("ShaderNodeMix")
        wf.data_type = "RGBA"
        l.new(wm.outputs[0], wf.inputs["Factor"])
        l.new(dmx.outputs["Result"], wf.inputs["A"])
        l.new(wd.outputs["Result"], wf.inputs["B"])
        out = wf.outputs["Result"]
    l.new(out, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.75
    hs = node(n, "ShaderNodeMath")
    hs.operation = "MULTIPLY_ADD"
    hs.inputs[1].default_value = 0.3
    l.new(gr.outputs["Fac"], hs.inputs[0])
    l.new(br.outputs["Fac"], hs.inputs[2])
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.04)
    bp.invert = True  # mortar is the recess
    if wash is not None:
        # under sound limewash the joints fill and the face goes soft and lumpy; only the flaked patches show the stones
        lu = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=3.0)
        l.new(tc.outputs["Object"], lu.inputs["Vector"])
        lum = node(n, "ShaderNodeMath")
        lum.operation = "MULTIPLY"
        lum.inputs[1].default_value = -0.3  # inverted bump: negate so lumps stand out
        l.new(lu.outputs["Fac"], lum.inputs[0])
        ghost = node(n, "ShaderNodeMath")  # sound wash hides the joints (stones ghosting through read as crazy paving at this scale)
        ghost.operation = "MULTIPLY_ADD"
        ghost.inputs[1].default_value = 0.0
        l.new(hs.outputs[0], ghost.inputs[0])
        l.new(lum.outputs[0], ghost.inputs[2])
        hm = n.new("ShaderNodeMix")
        hm.data_type = "FLOAT"
        l.new(wm.outputs[0], hm.inputs["Factor"])
        l.new(hs.outputs[0], hm.inputs["A"])
        l.new(ghost.outputs[0], hm.inputs["B"])
        l.new(hm.outputs["Result"], bp.inputs["Height"])
    else:
        l.new(hs.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


TOWERSTONE = rubble_material("TowerStone")


def lumpy(o, strength=0.12, levels=2):
    sm = o.modifiers.new("Sub", "SUBSURF")
    sm.subdivision_type = "SIMPLE"
    sm.levels = sm.render_levels = levels
    d = o.modifiers.new("Stones", "DISPLACE")
    d.texture = STONE_TEX
    d.strength = strength
    d.texture_coords = "GLOBAL"
    d.mid_level = 0.6

THATCH, tn, tl = mat("Thatch")
tb = tn["Principled BSDF"]
ttc = tn.new("ShaderNodeTexCoord")
tmp = tn.new("ShaderNodeMapping")
tmp.inputs["Scale"].default_value = (1.0, 1.0, 14.0)  # straw runs down the slope
tl.new(ttc.outputs["Object"], tmp.inputs[0])
tst = node(tn, "ShaderNodeTexNoise", Scale=6.0, Detail=12.0, Roughness=0.7)
tl.new(tmp.outputs[0], tst.inputs["Vector"])
tramp = tn.new("ShaderNodeValToRGB")
tramp.color_ramp.elements[0].color = (0.05, 0.04, 0.028, 1)  # old rotting thatch
tramp.color_ramp.elements[1].color = (0.26, 0.2, 0.12, 1)  # newer straw patched in
tl.new(tst.outputs["Fac"], tramp.inputs[0])
tmoss = node(tn, "ShaderNodeTexNoise", Scale=1.2, Detail=6.0)
tl.new(ttc.outputs["Object"], tmoss.inputs["Vector"])
tmm = node(tn, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 0.7, "To Max": 0.8})
tl.new(tmoss.outputs["Fac"], tmm.inputs[0])
tmix = tn.new("ShaderNodeMix")
tmix.data_type = "RGBA"
tmix.inputs["B"].default_value = (0.05, 0.065, 0.02, 1)  # moss
tl.new(tmm.outputs[0], tmix.inputs["Factor"])
tl.new(tramp.outputs[0], tmix.inputs["A"])
tl.new(tmix.outputs["Result"], tb.inputs["Base Color"])
tb.inputs["Roughness"].default_value = 0.8
tbp = node(tn, "ShaderNodeBump", Strength=0.9, Distance=0.05)
tl.new(tst.outputs["Fac"], tbp.inputs["Height"])
tl.new(tbp.outputs[0], tb.inputs["Normal"])

GLOW, gn_, gl_ = mat("HearthGlow")
gbb = gn_["Principled BSDF"]
gbb.inputs["Base Color"].default_value = (0, 0, 0, 1)
gbb.inputs["Emission Color"].default_value = (1.0, 0.42, 0.12, 1)
gbb.inputs["Emission Strength"].default_value = 8.0
DOORWOOD = wood("DoorWood", (0.03, 0.025, 0.02, 1), (0.12, 0.1, 0.08, 1))
SMOKE, sn, sl = mat("HearthSmoke")
sn.remove(sn["Principled BSDF"])
vp = sn.new("ShaderNodeVolumePrincipled")
vp.inputs["Color"].default_value = (0.55, 0.55, 0.56, 1)
stc = sn.new("ShaderNodeTexCoord")
sxyz = sn.new("ShaderNodeSeparateXYZ")
sl.new(stc.outputs["Generated"], sxyz.inputs[0])
snz = node(sn, "ShaderNodeTexNoise", Scale=3.0, Detail=6.0, Distortion=2.0)
sl.new(stc.outputs["Object"], snz.inputs["Vector"])
cxy = sn.new("ShaderNodeCombineXYZ")
lx = node(sn, "ShaderNodeMath")
lx.operation = "MULTIPLY_ADD"  # drift downwind with height
lx.inputs[1].default_value = -0.4
lx.inputs[2].default_value = 0.5
sl.new(sxyz.outputs["Z"], lx.inputs[0])
dx_ = node(sn, "ShaderNodeMath")
dx_.operation = "SUBTRACT"
sl.new(sxyz.outputs["X"], dx_.inputs[0])
sl.new(lx.outputs[0], dx_.inputs[1])
dy_ = node(sn, "ShaderNodeMath")
dy_.operation = "SUBTRACT"
dy_.inputs[1].default_value = 0.5
sl.new(sxyz.outputs["Y"], dy_.inputs[0])
sl.new(dx_.outputs[0], cxy.inputs[0])
sl.new(dy_.outputs[0], cxy.inputs[1])
ln2 = node(sn, "ShaderNodeVectorMath")
ln2.operation = "LENGTH"
sl.new(cxy.outputs[0], ln2.inputs[0])
wid = node(sn, "ShaderNodeMapRange", **{"To Min": 0.06, "To Max": 0.4})
sl.new(sxyz.outputs["Z"], wid.inputs[0])
core = node(sn, "ShaderNodeMath")
core.operation = "DIVIDE"
sl.new(ln2.outputs["Value"], core.inputs[0])
sl.new(wid.outputs[0], core.inputs[1])
fall = node(sn, "ShaderNodeMapRange", **{"From Min": 1.0, "From Max": 0.2})
sl.new(core.outputs[0], fall.inputs[0])
dd = node(sn, "ShaderNodeMath")
dd.operation = "MULTIPLY"
sl.new(fall.outputs[0], dd.inputs[0])
sl.new(snz.outputs["Fac"], dd.inputs[1])
fz = node(sn, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 1.0, "To Min": 1.2, "To Max": 0.0})
sl.new(sxyz.outputs["Z"], fz.inputs[0])
dd2 = node(sn, "ShaderNodeMath")
dd2.operation = "MULTIPLY"
sl.new(dd.outputs[0], dd2.inputs[0])
sl.new(fz.outputs[0], dd2.inputs[1])
sl.new(dd2.outputs[0], vp.inputs["Density"])
sl.new(vp.outputs[0], sn["Material Output"].inputs["Volume"])
sl.new(sn.new("ShaderNodeBsdfTransparent").outputs[0], sn["Material Output"].inputs["Surface"])


# ================================================================ more materials: dressed limestone, stone slates, limewash, soot, glass, cloth
WALLSTONE = rubble_material("WallStone")  # grey limestone rubble, lime mortar
WARMSTONE = rubble_material("WarmStone", c1=(0.19, 0.16, 0.13, 1), c2=(0.085, 0.07, 0.06, 1), mortar=(0.15, 0.135, 0.11, 1))
WASH_WHITE = rubble_material("WashWhite", wash=(0.42, 0.41, 0.37, 1))
WASH_OCHRE = rubble_material("WashOchre", wash=(0.4, 0.27, 0.12, 1))
WASH_ROSE = rubble_material("WashRose", wash=(0.38, 0.27, 0.24, 1))
WASH_GREY = rubble_material("WashGrey", wash=(0.26, 0.27, 0.27, 1))
ABBEY = rubble_material("AbbeyStone", c1=(0.15, 0.15, 0.15, 1), c2=(0.06, 0.062, 0.065, 1), mortar=(0.12, 0.12, 0.115, 1), row=0.32, bw=0.62)
WALLMATS = [WALLSTONE, WARMSTONE, WASH_WHITE, WASH_OCHRE, WASH_ROSE, WASH_GREY, WASH_WHITE, WASH_OCHRE, WASH_GREY, WASH_WHITE]
DRESSED = stone_material("Dressed", (0.11, 0.108, 0.1, 1), (0.2, 0.19, 0.11, 1), joints=False)  # cut limestone quoins and surrounds


def slate_material(name):
    """Stone slates in diminishing courses, blue-grey with yellow crotal lichen and moss in the laps."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    br = node(n, "ShaderNodeTexBrick", Scale=1.0, **{"Mortar Size": 0.015, "Brick Width": 0.38, "Row Height": 0.2})
    br.offset = 0.5
    br.inputs["Color1"].default_value = (0.07, 0.075, 0.08, 1)
    br.inputs["Color2"].default_value = (0.035, 0.038, 0.042, 1)
    br.inputs["Mortar"].default_value = (0.01, 0.01, 0.01, 1)
    l.new(tc.outputs["UV"], br.inputs["Vector"])
    ln = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=8.0)
    l.new(tc.outputs["Object"], ln.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.56, "From Max": 0.66, "To Max": 0.8})
    l.new(ln.outputs["Fac"], lm.inputs[0])
    lc = n.new("ShaderNodeMix")
    lc.data_type = "RGBA"
    lc.inputs["B"].default_value = (0.24, 0.2, 0.07, 1)
    l.new(lm.outputs[0], lc.inputs["Factor"])
    l.new(br.outputs["Color"], lc.inputs["A"])
    l.new(lc.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.6
    bp = node(n, "ShaderNodeBump", Strength=0.7, Distance=0.03)
    bp.invert = True
    l.new(br.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


SLATES = slate_material("StoneSlates")
SOOT = simple_mat("Soot", (0.012, 0.01, 0.009, 1), 0.85, bump=0.5, bscale=20, var=0.6)
CHAR = simple_mat("Charred", (0.015, 0.012, 0.01, 1), 0.7, bump=0.8, bscale=30, var=0.7)
DARKGLASS = simple_mat("Glazing", (0.01, 0.011, 0.013, 1), 0.15)
SHUTTER = wood("Shutter", (0.03, 0.03, 0.028, 1), (0.13, 0.12, 0.1, 1))


def leaded(name, strength):
    """Candle-light through diamond quarries of leaded glass: dark cames criss-cross the glow."""
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    tc = n.new("ShaderNodeTexCoord")
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sp.inputs[0])
    outs = []
    for sgn in (1, -1):
        a = n.new("ShaderNodeMath")
        a.operation = "MULTIPLY"
        a.inputs[1].default_value = sgn * 9.0
        l.new(sp.outputs["Z"], a.inputs[0])
        b2 = n.new("ShaderNodeMath")
        b2.operation = "MULTIPLY_ADD"
        b2.inputs[1].default_value = 9.0
        l.new(sp.outputs["X"], b2.inputs[0])
        l.new(a.outputs[0], b2.inputs[2])
        f = n.new("ShaderNodeMath")
        f.operation = "PINGPONG"
        f.inputs[1].default_value = 0.5
        l.new(b2.outputs[0], f.inputs[0])
        s_ = node(n, "ShaderNodeMapRange", **{"From Min": 0.03, "From Max": 0.07})
        l.new(f.outputs[0], s_.inputs[0])
        outs.append(s_)
    mm = n.new("ShaderNodeMath")
    mm.operation = "MULTIPLY"
    l.new(outs[0].outputs[0], mm.inputs[0])
    l.new(outs[1].outputs[0], mm.inputs[1])
    flick = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=2.0)
    l.new(tc.outputs["Object"], flick.inputs["Vector"])
    fr = node(n, "ShaderNodeMapRange", **{"To Min": 0.45, "To Max": 1.2})
    l.new(flick.outputs["Fac"], fr.inputs[0])
    m2 = n.new("ShaderNodeMath")
    m2.operation = "MULTIPLY"
    l.new(mm.outputs[0], m2.inputs[0])
    l.new(fr.outputs[0], m2.inputs[1])
    e = n.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = (1.0, 0.47, 0.16, 1)
    sm = n.new("ShaderNodeMath")
    sm.operation = "MULTIPLY"
    sm.inputs[1].default_value = strength
    l.new(m2.outputs[0], sm.inputs[0])
    l.new(sm.outputs[0], e.inputs["Strength"])
    l.new(e.outputs[0], n["Material Output"].inputs["Surface"])
    return m


WINDOW_LIT = leaded("WindowLit", 1.6)
DOOR_LIT = emissive("DoorGlow", (1.0, 0.42, 0.14, 1), 0.9)
CANDLE = emissive("Candle", (1.0, 0.6, 0.28, 1), 7.0)
FLAME = emissive("Flame", (1.0, 0.42, 0.1, 1), 8.0)
EMBER = emissive("Embers", (1.0, 0.3, 0.05, 1), 3.0)
HOSTILE = emissive("SluaghEyes", (0.71, 1.0, 0.23, 1), 6.0)  # #B6FF3A, eyes only
CLOTHS = {
    "woad": simple_mat("Woad", (0.035, 0.05, 0.085, 1), 0.9, bump=0.4, bscale=150, var=0.4),
    "saffron": simple_mat("Saffron", (0.27, 0.2, 0.085, 1), 0.9, bump=0.4, bscale=150, var=0.4),
    "madder": simple_mat("Madder", (0.2, 0.06, 0.04, 1), 0.9, bump=0.4, bscale=150, var=0.4),  # dull brick-red, well off telegraph red
    "undyed": simple_mat("Undyed", (0.25, 0.22, 0.17, 1), 0.92, bump=0.4, bscale=150, var=0.4),
    "brown": simple_mat("Brown", (0.08, 0.055, 0.035, 1), 0.92, bump=0.4, bscale=150, var=0.4),
    "grey": simple_mat("GreyWool", (0.1, 0.1, 0.095, 1), 0.92, bump=0.4, bscale=150, var=0.4),
    "lichen": simple_mat("LichenDye", (0.16, 0.14, 0.06, 1), 0.92, bump=0.4, bscale=150, var=0.4),
}
SKIN = simple_mat("Skin", (0.25, 0.15, 0.11, 1), 0.55, bump=0.2, bscale=80, var=0.2)


# ================================================================ building blocks
def cube_mesh(name, sx, sy, sz, material, base=True, cuts=0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, calc_uvs=True)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz + (sz * 0.5 if base else 0)))
    if cuts:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if material:
        me.materials.append(material)
    return me


def blk(name, loc, size, material, rz=0.0, parent=None, base=True, bevel=0.0):
    o = link_obj(name, cube_mesh(name, size[0], size[1], size[2], material, base), parent)
    o.location = loc
    o.rotation_euler.z = rz
    if bevel:
        bv = o.modifiers.new("B", "BEVEL")
        bv.width = bevel
        bv.segments = 2
    return o


def merlon_mesh():
    """Irish stepped battlement: a merlon with stepped shoulders."""
    bm = bmesh.new()
    for (w, z0, z1) in ((0.95, 0.0, 0.45), (0.62, 0.45, 0.78), (0.3, 0.78, 1.0)):
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, (z0 + z1) / 2)) @ Matrix.Diagonal((w, 0.6, z1 - z0, 1)), calc_uvs=True)
    for v in bm.verts:
        v.co += Vector((0.02 * noise.noise(v.co * 7), 0.02 * noise.noise(v.co * 7 + Vector((3, 0, 0))), 0))
    me = bpy.data.meshes.new("Merlon")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(WALLSTONE)
    return me


MERLON = merlon_mesh()
MERLON_ABBEY = MERLON.copy()
MERLON_ABBEY.materials[0] = ABBEY


def battlement(p0, p1, z, parent=None, every=1.45, mesh=None, skip_ends=0.0):
    d = p1 - p0
    L = d.length
    ang = math.atan2(d.y, d.x)
    n_ = max(1, int((L - 2 * skip_ends) / every))
    for k in range(n_):
        t = (skip_ends + (k + 0.5) * (L - 2 * skip_ends) / n_) / L
        p = p0.lerp(p1, t)
        o = link_obj("Merlon", mesh or MERLON, parent)
        o.location = (p.x, p.y, z)
        o.rotation_euler = (random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), ang)
        s = random.uniform(0.92, 1.05)
        o.scale = (s, 1, s)
        if random.random() < 0.08:  # a few fallen
            o.scale.z = 0.45


def window(parent, p, normal, w, h, lit=False, kind="mullion", frame=True, depth=0.07):
    """A cut-stone window surround, dark or candle-lit glazing, a sill. p is the centre at the wall face (local coords)."""
    nrm = Vector(normal).normalized()
    side = Vector((0, 0, 1)).cross(nrm).normalized()
    rz = math.atan2(nrm.y, nrm.x) - math.pi / 2
    pane = blk("Pane", p + nrm * 0.015, (w, 0.02, h), WINDOW_LIT if lit else DARKGLASS, rz, parent, base=False)
    if kind == "slit":
        pane.scale = (1, 1, 1)
    if frame:
        fw = 0.12 if kind != "slit" else 0.1
        for s in (-1, 1):
            blk("Jamb", p + side * s * (w / 2 + fw / 2) + nrm * depth / 2, (fw, depth, h + 2 * fw), DRESSED, rz, parent, base=False, bevel=0.015)
        blk("Head", p + Vector((0, 0, h / 2 + fw / 2)) + nrm * depth / 2, (w + 2 * fw, depth + 0.02, fw), DRESSED, rz, parent, base=False, bevel=0.015)
        blk("Sill", p - Vector((0, 0, h / 2 + fw / 2)) + nrm * (depth / 2 + 0.03), (w + 2 * fw + 0.08, depth + 0.08, fw * 0.8), DRESSED, rz, parent, base=False, bevel=0.015)
        if kind == "mullion" and w > 0.5:
            blk("Mullion", p + nrm * depth / 2, (0.09, depth, h), DRESSED, rz, parent, base=False, bevel=0.01)
        if kind == "arch":  # a pointed head: a cut stone set diamond-wise over the light
            o = blk("ArchHead", p + Vector((0, 0, h / 2 + fw)) + nrm * depth / 2, (w * 0.75, depth + 0.02, w * 0.75), DRESSED, rz, parent, base=False)
            o.rotation_euler = (0, math.pi / 4, rz)
            o2 = blk("ArchPane", p + Vector((0, 0, h / 2 + fw * 0.6)) + nrm * (depth + 0.012), (w * 0.42, 0.02, w * 0.42), WINDOW_LIT if lit else DARKGLASS, rz, parent, base=False)
            o2.rotation_euler = (0, math.pi / 4, rz)
    if not lit and kind != "slit" and random.random() < 0.5:  # timber shutters, one ajar
        for s in (-1, 1):
            if random.random() < 0.6:
                sh = blk("Shutter", p + side * s * (w / 2 + 0.17 + w / 4) + nrm * 0.09, (w / 2, 0.04, h), SHUTTER, rz + s * random.uniform(0.1, 0.6), parent, base=False)


def door(parent, p, normal, w=1.1, h=2.1, open_=0.0, lit=False, arch=True):
    nrm = Vector(normal).normalized()
    side = Vector((0, 0, 1)).cross(nrm).normalized()
    rz = math.atan2(nrm.y, nrm.x) - math.pi / 2
    c = p + Vector((0, 0, h / 2))
    blk("DoorDark", c + nrm * 0.012, (w, 0.02, h), DOOR_LIT if lit else DARKGLASS, rz, parent, base=False)
    for s in (-1, 1):
        blk("DoorJamb", c + side * s * (w / 2 + 0.1) + nrm * 0.06, (0.2, 0.12, h + 0.2), DRESSED, rz, parent, base=False, bevel=0.02)
    blk("DoorHead", c + Vector((0, 0, h / 2 + 0.15)) + nrm * 0.06, (w + 0.4, 0.14, 0.3 if not arch else 0.42), DRESSED, rz, parent, base=False, bevel=0.02)
    blk("Step", p + nrm * 0.25 - Vector((0, 0, 0.12)), (w + 0.5, 0.5, 0.18), DRESSED, rz, parent, base=True, bevel=0.03)
    leaf = blk("DoorLeaf", p + nrm * 0.04 + side * (-w / 2), (w, 0.06, h), DOORWOOD, rz, parent, base=True)
    # hinge at one jamb: offset the mesh so it swings
    leaf.data.transform(Matrix.Translation((w / 2, 0, 0)))
    leaf.rotation_euler.z = rz - open_
    for k in range(3):  # iron strap hinges
        blk("Strap", Vector((0, 0, 0.35 + k * 0.65)) + Vector((w * 0.45, 0.04, 0)), (w * 0.85, 0.015, 0.05), IRON, 0.0, leaf, base=False)


def prism_house_mesh(name, L, D, wh, pitch, ridge="x", cuts=3):
    """Walls and gables in one closed mesh: a pentagon section extruded along the ridge."""
    t = math.tan(pitch)
    if ridge == "x":
        prof = [(-D / 2, -0.6), (D / 2, -0.6), (D / 2, wh), (0, wh + D / 2 * t), (-D / 2, wh)]
        ends = (-L / 2, L / 2)
        mk = lambda a, s_: (a, s_[0], s_[1])
    else:
        prof = [(-L / 2, -0.6), (L / 2, -0.6), (L / 2, wh), (0, wh + L / 2 * t), (-L / 2, wh)]
        ends = (-D / 2, D / 2)
        mk = lambda a, s_: (s_[0], a, s_[1])
    bm = bmesh.new()
    rings = [[bm.verts.new(mk(e, q)) for q in prof] for e in ends]
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[1])
    for k in range(5):
        bm.faces.new((rings[0][k], rings[0][(k + 1) % 5], rings[1][(k + 1) % 5], rings[1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if cuts:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    for v in bm.verts:  # old walls are never true: a little belly and lean
        v.co += Vector((0.035 * noise.noise(v.co * 0.9 + Vector((L, 0, 0))), 0.035 * noise.noise(v.co * 0.9 + Vector((0, D, 0))), 0.0))
    uvl = bm.loops.layers.uv.new()
    for f in bm.faces:
        for lp in f.loops:
            lp[uvl].uv = (lp.vert.co.x + lp.vert.co.y, lp.vert.co.z)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return me


def roof_mesh(name, L, D, wh, pitch, ridge, kind, oh_e=0.35, oh_g=0.25, seed=0):
    t = math.tan(pitch)
    if ridge == "x":
        A, B = L, D
    else:
        A, B = D, L
    verts, faces = [], []
    NU, NV = max(6, int(A * 2.5)), max(4, int(B * 1.6))
    for side in (-1, 1):
        base = len(verts)
        for j in range(NV + 1):
            v = (B / 2 + oh_e) * j / NV
            for i in range(NU + 1):
                u = -A / 2 - oh_g + (A + 2 * oh_g) * i / NU
                z = wh + (B / 2 - v) * t + 0.12
                if kind == "thatch":
                    z += 0.05 * nz(u, v * side, 1.4, seed) - 0.1 * (1 - (2 * u / A) ** 2) * (1 - v / (B / 2 + oh_e))
                    if v > B / 2:  # thatch eaves roll over and down
                        z -= (v - B / 2) * 0.5
                else:
                    z += 0.02 * nz(u, v * side, 2.0, seed) - 0.05 * (1 - (2 * u / A) ** 2)
                p = (u, side * v, z) if ridge == "x" else (side * v, u, z)
                verts.append(p)
        for j in range(NV):
            for i in range(NU):
                a = base + j * (NU + 1) + i
                f = (a, a + 1, a + NU + 2, a + NU + 1)
                faces.append(f if side > 0 else f[::-1])
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    uv = me.uv_layers.new()
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = ((co.x if ridge == "x" else co.y) * 1.0, (abs(co.y) if ridge == "x" else abs(co.x)) * 1.0 + co.z * 0.0)
    for p in me.polygons:
        p.use_smooth = True
    return me


HOUSES = []


def house(cx, cy, face_dir, L, D, wh, ridge="x", pitch=None, roof="thatch", wall=None, lit=True, jetty=False, seed=0,
          windows=True, ruin=False, chimney=True, smoke=None):
    """A town house: rubble or limewashed walls, steep thatch or stone-slate roof, chimney on a gable, cut-stone surrounds.
    face_dir: unit (x, y) of the street side. Local -Y faces the street."""
    rng = random.Random(seed)
    random.seed(seed)
    pitch = pitch or math.radians(rng.uniform(48, 55) if roof == "thatch" else rng.uniform(42, 50))
    wall = wall or rng.choice(WALLMATS)
    ang = math.atan2(face_dir[1], face_dir[0]) + math.pi / 2
    e = bpy.data.objects.new("House", None)
    COL.objects.link(e)
    # sit on the lowest corner so no wall floats on a slope
    corners = [Vector((cx, cy)) + Vector((sx * L / 2, sy * D / 2)).to_3d().to_2d() for sx in (-1, 1) for sy in (-1, 1)]
    base = min(H(c.x, c.y) for c in corners)
    e.location = (cx, cy, base)
    e.rotation_euler.z = ang
    me = prism_house_mesh("HouseWall", L, D, wh, pitch, ridge)
    if ruin:
        # burnt out: the roof gone, wall-heads broken, soot licking up from every opening
        for v in me.vertices:
            if v.co.z > wh * 0.6:
                v.co.z = min(v.co.z, wh * (0.75 + 0.45 * abs(noise.noise(Vector((v.co.x * 0.6, v.co.y * 0.6, seed))))))
    me.materials.append(wall)
    w = link_obj("HouseWall", me, e)
    bv = w.modifiers.new("B", "BEVEL")
    bv.width = 0.05
    bv.segments = 2
    bv.limit_method = "ANGLE"
    HOUSES.append((cx, cy, ang, L, D, wh, e))
    if not ruin:
        rm = roof_mesh("Roof", L, D, wh, pitch, ridge, roof, seed=seed, oh_g=0.3 if roof == "thatch" else 0.12)
        rm.materials.append(THATCH if roof == "thatch" else SLATES)
        r = link_obj("Roof", rm, e)
        so = r.modifiers.new("Th", "SOLIDIFY")
        so.thickness = 0.4 if roof == "thatch" else 0.07
        so.offset = 1.0
        if roof == "thatch":
            ss = r.modifiers.new("S", "SUBSURF")
            ss.levels = ss.render_levels = 1
            so.thickness = 0.48  # pass 2: the separate ridge roll floated; the thatch itself is thick enough
        else:
            A = (L if ridge == "x" else D) / 2 + 0.12
            top = wh + (D if ridge == "x" else L) / 2 * math.tan(pitch) + 0.2
            pts = [Vector((u, 0, top)) if ridge == "x" else Vector((0, u, top)) for u in [(-A + 2 * A * i / 12) for i in range(13)]]
            tube("RidgeTiles", pts, 0.1, DRESSED, segs=8, parent=e, taper=0.0)
    # chimney on one gable end
    if chimney and not ruin:
        top = wh + (D if ridge == "x" else L) / 2 * math.tan(pitch)
        gx = (L / 2 - 0.5) * rng.choice((-1, 1))
        cpos = Vector((gx, 0, 0)) if ridge == "x" else Vector((0, (D / 2 - 0.5) * rng.choice((-1, 1)), 0))
        c = blk("Chimney", cpos + Vector((0, 0, top - 1.5)), (0.95, 0.8, 3.0), wall if wall in (WALLSTONE, WARMSTONE) else WALLSTONE, 0, e, bevel=0.03)
        blk("ChimneyCap", cpos + Vector((0, 0, top + 1.5)), (1.1, 0.95, 0.12), DRESSED, 0, e, bevel=0.02)
        blk("Flue", cpos + Vector((0, 0, top + 1.52)), (0.45, 0.35, 0.02), SOOT, 0, e)
        if (smoke if smoke is not None else lit):
            _last = prim("cube", size=1)
            smk = _last
            smk.parent = e
            smk.location = cpos + Vector((0, 0, top + 1.5 + 2.6))
            smk.scale = (2.4, 2.4, 5.2)
            smk.data.materials.append(SMOKE)
            smk.visible_shadow = False
    # openings on the street face (local -Y) and the back
    if windows:
        two = wh > 4.3
        fl = -D / 2 if True else 0
        n_win = max(1, int(L / 2.6))
        dpos = rng.uniform(-L / 2 + 1.2, L / 2 - 1.2)
        door(e, Vector((dpos, -D / 2, 0.0)), (0, -1, 0), w=rng.uniform(1.0, 1.25), h=rng.uniform(1.9, 2.2),
             open_=rng.choice((0.0, 0.0, 0.5, 1.2)) if not ruin else 0.0, lit=lit and rng.random() < 0.5)
        for k in range(n_win):
            u = -L / 2 + (k + 0.5) * L / n_win
            if two:
                window(e, Vector((u, -D / 2, wh * 0.72)), (0, -1, 0), rng.uniform(0.5, 0.75), rng.uniform(0.7, 0.95),
                       lit=lit and rng.random() < 0.35, kind=rng.choice(("mullion", "mullion", "slit", "arch")))
            if abs(u - dpos) > 1.4:
                window(e, Vector((u, -D / 2, 1.5)), (0, -1, 0), rng.uniform(0.45, 0.7), rng.uniform(0.6, 0.8),
                       lit=lit and rng.random() < 0.28, kind=rng.choice(("mullion", "slit")))
        for k in range(max(1, n_win - 1)):  # the back, seen from the walls and yards
            u = -L / 2 + (k + 0.5) * L / max(1, n_win - 1)
            window(e, Vector((u, D / 2, wh * 0.6)), (0, 1, 0), 0.5, 0.7, lit=lit and rng.random() < 0.3, kind="slit", frame=rng.random() < 0.5)
    if ruin:
        for k in range(5):  # fallen charred rafters
            a = Vector((rng.uniform(-L / 2, L / 2), rng.uniform(-D / 2, D / 2), rng.uniform(0.0, 0.3)))
            b2 = a + Vector((rng.uniform(-2, 2), rng.uniform(-2, 2), rng.uniform(1.0, wh)))
            tube("Rafter", [a, a.lerp(b2, 0.5), b2], rng.uniform(0.07, 0.11), CHAR, segs=6, parent=e, rough=0.3)
        for k in range(3):  # the stub ends of the floor beams still in the wall
            u = -L / 2 + (k + 1) * L / 4
            tube("Beam", [Vector((u, -D / 2 + 0.2, wh * 0.48)), Vector((u + 0.3, -D / 2 + 1.4, wh * 0.44))], 0.09, CHAR, segs=6, parent=e)
        # soot plumes above the openings
        for k in range(3):
            u = -L / 2 + (k + 0.5) * L / 3
            sp = mesh_obj("Soot", [(u - 0.5, -D / 2 - 0.03, 1.6), (u + 0.5, -D / 2 - 0.03, 1.6), (u + 0.25, -D / 2 - 0.03, wh * 0.95), (u - 0.35, -D / 2 - 0.03, wh * 0.9)],
                          [(0, 1, 2, 3)], SOOT, parent=e)
    if jetty:
        # a timber-framed upper storey jettied out over the street: oak frame, limewashed wattle-and-daub panels
        jz = wh * 0.5
        for k in range(int(L / 0.6) + 1):
            u = -L / 2 + k * L / int(L / 0.6)
            blk("Stud", Vector((u, -D / 2 - 0.5, jz)), (0.14, 0.14, wh - jz), OAK, 0, e)
        for z_ in (jz, jz + (wh - jz) * 0.5, wh - 0.1):
            blk("Rail", Vector((0, -D / 2 - 0.5, z_)), (L + 0.2, 0.16, 0.16), OAK, 0, e)
        panel = blk("Daub", Vector((0, -D / 2 - 0.44, jz)), (L, 0.1, wh - jz), WASH_WHITE, 0, e)
        for k in range(int(L / 1.6)):  # curved braces
            u = -L / 2 + 0.8 + k * 1.6
            o = blk("Brace", Vector((u, -D / 2 - 0.52, jz + (wh - jz) * 0.25)), (0.12, 0.1, (wh - jz) * 0.62), OAK, 0, e, base=False)
            o.rotation_euler = (0, 0.55 * (1 if k % 2 else -1), 0)
        for k in range(int(L / 1.2) + 1):  # joist ends and brackets under the jetty
            u = -L / 2 + k * L / int(L / 1.2)
            blk("Joist", Vector((u, -D / 2 - 0.3, jz - 0.15)), (0.14, 0.75, 0.16), OAK, 0, e)
        window(e, Vector((L * 0.2, -D / 2 - 0.55, jz + (wh - jz) * 0.55)), (0, -1, 0), 0.9, 0.7, lit=lit, kind="mullion", frame=False)
    return e


# ================================================================ the town wall: battered limestone curtain with a wall-walk, Irish stepped merlons
def wall_out(x):
    dy = 0.0024 * x + 0.028 * math.cos(x * 0.07)
    v = Vector((dy, -1.0))
    return v.normalized()


WALL_PROF = [(1.35, -2.5), (0.95, 6.6), (0.4, 6.6), (0.4, 5.9), (-0.9, 5.9), (-0.9, -2.5)]
WZ0 = 9.0


def town_wall(xa, xb, step=0.6):
    prof = []
    for (a, b2) in zip(WALL_PROF, WALL_PROF[1:] + WALL_PROF[:1]):
        L = math.hypot(b2[0] - a[0], b2[1] - a[1])
        n_ = max(1, int(L / 0.5))
        for k in range(n_):
            t = k / n_
            prof.append((a[0] + (b2[0] - a[0]) * t, a[1] + (b2[1] - a[1]) * t))
    bm = bmesh.new()
    rings = []
    nx_ = int(abs(xb - xa) / step)
    for i in range(nx_ + 1):
        x = xa + (xb - xa) * i / nx_
        o = wall_out(x)
        ring = []
        for (s, z) in prof:
            bulge = 0.06 * noise.noise(Vector((x * 0.15, z * 0.2, 7.0))) * (1 if z < 5.8 else 0.3)
            p = Vector((x + o.x * (s + bulge), wall_y(x) + o.y * (s + bulge), z + 0.04 * noise.noise(Vector((x * 0.4, 1.0, 0)))))
            ring.append(bm.verts.new(p))
        rings.append(ring)
    m_ = len(prof)
    for i in range(nx_):
        for k in range(m_):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % m_], rings[i + 1][(k + 1) % m_], rings[i + 1][k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("TownWall")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(WALLSTONE)
    for p in me.polygons:
        p.use_smooth = False
    o = link_obj("TownWall", me)
    o.location.z = WZ0
    # merlons on the parapet
    x = xa + 0.8 * (1 if xb > xa else -1)
    while (x < xb - 0.8) if xb > xa else (x > xb + 0.8):
        if not any(abs(x - tx) < 4.5 for tx in TOWER_X) and random.random() > 0.12:
            ow = wall_out(x)
            p = Vector((x + ow.x * 0.68, wall_y(x) + ow.y * 0.68, 0))
            mo = link_obj("Merlon", MERLON)
            mo.location = (p.x, p.y, WZ0 + 6.58)
            mo.rotation_euler = (random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), math.atan2(-ow.x, ow.y) if False else math.atan2(ow.x, -ow.y))
            if random.random() < 0.07:
                mo.scale.z = 0.4
        x += 1.45 if xb > xa else -1.45
    return o


TOWER_X = [-34.0, 38.0]
print("walls")
town_wall(-110.0, -4.1)
town_wall(4.1, 110.0)
# putlog holes left by the builders' scaffold, in rows; a garderobe chute stain; patches of newer repair
random.seed(17)
for x in [-60 + k * 1.55 for k in range(78)]:
    if abs(x) < 4.6 or any(abs(x - tx) < 4.0 for tx in TOWER_X):
        continue
    ow = wall_out(x)
    for z in (1.9, 3.7, 5.3):
        if random.random() < 0.7:
            so = 1.35 - 0.4 * (z + 2.5) / 9.1 + 0.01
            p = Vector((x + random.uniform(-0.2, 0.2) + ow.x * so, wall_y(x) + ow.y * so, WZ0 + z + random.uniform(-0.08, 0.08)))
            blk("Putlog", p, (0.2, 0.06, 0.2), SOOT, math.atan2(ow.x, -ow.y), base=False)


def quoins(parent, cx, cy, z0, z1, sx, sy, rz=0.0):
    """Cut-stone quoins up every corner, long and short in turn."""
    for k in range(int((z1 - z0) / 0.36)):
        z = z0 + k * 0.36
        long_ = k % 2 == 0
        for (ex, ey) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            lx, ly = (0.62, 0.32) if long_ else (0.32, 0.62)
            p = Vector((ex * (sx / 2 - lx / 2 + 0.03), ey * (sy / 2 - ly / 2 + 0.03), z))
            p.rotate(Euler((0, 0, rz)))
            o = blk("Quoin", Vector((cx, cy, 0)) + p, (lx + random.uniform(-0.05, 0.05), ly, 0.33), DRESSED, rz, parent, bevel=0.02)


def tower(cx, cy, sx, sy, height, rz, mat_=WALLSTONE, slits=True, merlons=True, mesh=None):
    z0 = H(cx, cy) - 2.5
    o = blk("Tower", (cx, cy, z0), (sx, sy, height + 2.5), mat_, rz, bevel=0.04)
    quoins(None, cx, cy, z0 + 2.0, z0 + height + 2.5, sx, sy, rz)
    top = z0 + height + 2.5
    if merlons:
        cs = [Vector((-sx / 2 + 0.32, -sy / 2 + 0.32, 0)), Vector((sx / 2 - 0.32, -sy / 2 + 0.32, 0)),
              Vector((sx / 2 - 0.32, sy / 2 - 0.32, 0)), Vector((-sx / 2 + 0.32, sy / 2 - 0.32, 0))]
        R = Matrix.Rotation(rz, 3, "Z")
        cs = [Vector((cx, cy, 0)) + R @ c for c in cs]
        for a, b2 in zip(cs, cs[1:] + cs[:1]):
            battlement(a, b2, top, every=1.35, mesh=mesh)
    blk("String", (cx, cy, top - 0.15), (sx + 0.2, sy + 0.2, 0.2), DRESSED, rz, bevel=0.02)
    if slits:
        R = Matrix.Rotation(rz, 3, "Z")
        for k in range(int(height / 3.2)):
            z = z0 + 2.5 + 2.0 + k * 3.2
            for (nx_, ny_, w_) in ((0, -1, sx), (1, 0, sy), (-1, 0, sy)):
                nn = R @ Vector((nx_, ny_, 0))
                c = Vector((cx, cy, z)) + nn * ((sy if ny_ else sx) / 2) + (R @ Vector((random.uniform(-0.8, 0.8), 0, 0)) if ny_ else Vector())
                window(None, c, nn, 0.16, 1.0, kind="slit", lit=False, frame=True, depth=0.06)
    return o


for tx in TOWER_X:
    ow = wall_out(tx)
    ang = math.atan2(ow.x, -ow.y)
    tower(tx + ow.x * 2.0, wall_y(tx) + ow.y * 2.0, 6.4, 6.6, 10.5, ang)


# ---------------------------------------------------------------- the town gate: a square gate tower over a pointed-arched passage
def arch_cutter(w, spring, apex, depth, cx, cy, z0, rz=0.0, name="Cutter"):
    prof = [(-w / 2, -0.5), (w / 2, -0.5), (w / 2, spring)]
    R = (w * w / 4 + (apex - spring) ** 2) / w  # radius of the two-centred pointed arch
    for k in range(1, 12):
        t = k / 12
        # right half from spring to apex
        ang = math.acos((R - w) / R) if False else None
        x = w / 2 - (w / 2) * t
        cxr = w / 2 - R
        zz = spring + math.sqrt(max(0.0, R * R - (x - cxr) ** 2))
        prof.append((x, min(zz, apex)))
    prof.append((0, apex))
    for (x, zz) in list(reversed(prof[3:-1])):
        prof.append((-x, zz))
    prof.append((-w / 2, spring))
    bm = bmesh.new()
    a = [bm.verts.new((x, -depth / 2, zz)) for (x, zz) in prof]
    b2 = [bm.verts.new((x, depth / 2, zz)) for (x, zz) in prof]
    bm.faces.new(a[::-1])
    bm.faces.new(b2)
    n_ = len(prof)
    for k in range(n_):
        bm.faces.new((a[k], a[(k + 1) % n_], b2[(k + 1) % n_], b2[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = link_obj(name, me)
    o.location = (cx, cy, z0)
    o.rotation_euler.z = rz
    o.hide_render = True
    o.hide_viewport = True
    return o, prof


def arched_block(name, cx, cy, zb, size, aw, spring, apex, mat_, rz=0.0, zfloor=None):
    o = blk(name, (cx, cy, zb), size, mat_, rz)
    zf = zfloor if zfloor is not None else H(cx, cy)
    cut, prof = arch_cutter(aw, spring, apex, size[1] + 2, cx, cy, zf, rz)
    bo = o.modifiers.new("Arch", "BOOLEAN")
    bo.operation = "DIFFERENCE"
    bo.object = cut
    bo.solver = "EXACT"
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    o.data = me
    return o, prof, zf


def voussoirs(prof, cx, cy, zf, face_y, rz=0.0, parent=None, n_=17, thick=0.5):
    """Cut voussoirs round the arch on one face."""
    R = Matrix.Rotation(rz, 3, "Z")
    pts = [Vector((x, 0, z)) for (x, z) in prof[2:-1]]
    L = sum((b2 - a).length for a, b2 in zip(pts, pts[1:]))
    acc, k, target = 0.0, 0, 0.0
    step = L / n_
    for a, b2 in zip(pts, pts[1:]):
        seg = (b2 - a).length
        while target <= acc + seg and k < n_:
            p = a.lerp(b2, (target - acc) / max(seg, 1e-6))
            d = (b2 - a).normalized()
            c = Vector((cx, cy, zf)) + R @ (p + Vector((0, face_y, 0)) + Vector((d.z, 0, -d.x)) * (-thick / 2))
            o = blk("Voussoir", c, (step * 0.92, 0.22, thick + random.uniform(-0.05, 0.08)), DRESSED, 0, parent, base=False, bevel=0.02)
            o.rotation_euler = Euler((0, -math.atan2(d.z, d.x), rz), "XYZ")
            target += step
            k += 1
        acc += seg


GX, GY = 0.0, 0.6
GW, GD, GH = 8.6, 7.6, 12.5
gz = 9.0
gate, gprof, gzf = arched_block("GateTower", GX, GY, gz - 2.5, (GW, GD, GH + 2.5), 3.5, 3.3, 5.1, WALLSTONE, zfloor=gz - 0.05)
gate.modifiers.new("B", "BEVEL").width = 0.04
quoins(None, GX, GY, gz - 0.3, gz + GH, GW, GD)
voussoirs(gprof, GX, GY, gzf, -GD / 2 - 0.03)
voussoirs(gprof, GX, GY, gzf, GD / 2 + 0.03)
cs = [Vector((GX - GW / 2 + 0.32, GY - GD / 2 + 0.32, 0)), Vector((GX + GW / 2 - 0.32, GY - GD / 2 + 0.32, 0)),
      Vector((GX + GW / 2 - 0.32, GY + GD / 2 - 0.32, 0)), Vector((GX - GW / 2 + 0.32, GY + GD / 2 - 0.32, 0))]
for a, b2 in zip(cs, cs[1:] + cs[:1]):
    battlement(a, b2, gz + GH, every=1.3)
blk("GateString", (GX, GY, gz + GH - 0.18), (GW + 0.22, GD + 0.22, 0.22), DRESSED, bevel=0.02)
blk("GateString2", (GX, GY, gz + 6.6), (GW + 0.14, GD + 0.14, 0.18), DRESSED, bevel=0.02)
# machicolation box over the arch on corbels, a murder-hole for anything that tries the gate
blk("Machicolation", (GX, GY - GD / 2 - 0.45, gz + GH - 2.0), (3.6, 0.95, 1.6), WALLSTONE, bevel=0.03)
for k in range(4):
    blk("Corbel", (GX - 1.5 + k * 1.0, GY - GD / 2 - 0.4, gz + GH - 2.45), (0.32, 0.85, 0.45), DRESSED, bevel=0.03)
for k in range(3):
    o = link_obj("Merlon", MERLON)
    o.location = (GX - 1.2 + k * 1.2, GY - GD / 2 - 0.62, gz + GH - 0.4)
# a worn carved panel over the arch: the town's arms, a lantern on a cross
blk("ArmsPanel", (GX, GY - GD / 2 - 0.06, gz + 7.6), (1.1, 0.16, 1.3), DRESSED, bevel=0.05)
blk("ArmsCross", (GX, GY - GD / 2 - 0.14, gz + 7.75), (0.14, 0.06, 0.95), DRESSED)
blk("ArmsCrossB", (GX, GY - GD / 2 - 0.14, gz + 8.4), (0.6, 0.06, 0.14), DRESSED)
for (x_, z_) in ((-2.6, 3.8), (2.6, 3.8), (-2.6, 9.0), (2.6, 9.0), (0.0, 10.3)):
    window(None, Vector((GX + x_, GY - GD / 2, gz + z_)), (0, -1, 0), 0.16, 1.1, kind="slit", lit=(x_ == 2.6 and z_ == 9.0))
for (x_, z_) in ((-2.2, 8.6), (2.2, 8.6)):
    window(None, Vector((GX + x_, GY + GD / 2, gz + z_)), (0, 1, 0), 0.55, 0.85, kind="mullion", lit=x_ < 0)
# the portcullis hauled up, its spiked foot showing under the arch head; the oak gates swung back
PC_Y = GY - GD / 2 + 1.1
for k in range(8):
    x_ = -1.55 + k * 0.443
    blk("PortBar", (GX + x_, PC_Y, gz + 3.85), (0.09, 0.09, 2.6), IRON)
    _last = prim("cone", vertices=6, radius1=0.07, depth=0.3, location=(GX + x_, PC_Y, gz + 3.72), rotation=(math.pi, 0, 0))
    _last.data.materials.append(IRON)
for k in range(5):
    blk("PortRail", (GX, PC_Y, gz + 4.1 + k * 0.42), (3.4, 0.08, 0.08), IRON)
for s in (-1, 1):
    leaf = blk("GateLeaf", (GX + s * 1.62, GY + 0.4, gz - 0.05), (0.14, 1.75, 3.25), DOORWOOD, s * random.uniform(0.0, 0.12))
    for k in range(5):
        blk("GateStrap", (GX + s * 1.53, GY + 0.4, gz + 0.3 + k * 0.62), (0.03, 1.6, 0.07), IRON)
# a horn lantern hung in the arch, lit: the only warm light on the road
lpos = Vector((GX, GY - GD / 2 + 0.7, gz + 4.15))
tube("LanternChain", [lpos + Vector((0, 0, 0.9)), lpos + Vector((0, 0, 0.25))], 0.012, IRON, segs=5)
blk("LanternCage", lpos, (0.26, 0.26, 0.4), IRON, base=False).display_type = "WIRE"
blk("LanternHorn", lpos, (0.22, 0.22, 0.34), emissive("Horn", (1.0, 0.55, 0.22, 1), 5.0), base=False)
ll = bpy.data.lights.new("GateLantern", "POINT")
ll.energy = 120
ll.color = (1.0, 0.52, 0.2)
ll.shadow_soft_size = 0.15
link_obj("GateLantern", ll).location = lpos - Vector((0, 0.25, 0.1))
ll2 = bpy.data.lights.new("PassageGlow", "POINT")
ll2.energy = 90
ll2.color = (1.0, 0.5, 0.22)
link_obj("PassageGlow", ll2).location = (GX - 1.45, GY + 1.5, gz + 2.55)
tube("TorchBracket", [Vector((GX - 1.75, GY + 1.5, gz + 2.0)), Vector((GX - 1.5, GY + 1.5, gz + 2.3))], 0.025, IRON, segs=5, taper=0)
for k in range(3):
    _last = prim("cone", vertices=8, radius1=0.06 + 0.02 * k, depth=0.35 - 0.05 * k, location=(GX - 1.48 + 0.02 * k, GY + 1.5, gz + 2.5 + 0.03 * k))
    _last.data.materials.append(FLAME)
# a watchman's brazier on the gate roof and a long saffron pennant
BZ = Vector((GX + 2.4, GY - 1.5, gz + GH + 0.1))
tube("BrazierPole", [BZ, BZ + Vector((0, 0, 1.1))], 0.04, IRON, segs=6)
_last = prim("cone", vertices=12, radius1=0.25, radius2=0.45, depth=0.35, location=BZ + Vector((0, 0, 1.25)))
_last.data.materials.append(IRON)
for k in range(5):
    _last = prim("cone", vertices=8, radius1=random.uniform(0.1, 0.18), depth=random.uniform(0.35, 0.7),
                                    location=BZ + Vector((random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), 1.6)))
    _last.data.materials.append(FLAME)
bl = bpy.data.lights.new("Brazier", "POINT")
bl.energy = 500
bl.color = (1.0, 0.45, 0.15)
bl.shadow_soft_size = 0.3
link_obj("Brazier", bl).location = BZ + Vector((0, 0, 1.8))
PP = Vector((GX - 3.2, GY - 2.6, gz + GH))
tube("PennantPole", [PP, PP + Vector((0, 0, 5.0))], 0.05, OAK, segs=6, taper=0.4)
pv, pf = [], []
for i in range(25):
    t = i / 24
    for j in range(3):
        u = j / 2
        w_ = 0.75 * (1 - 0.85 * t)
        pv.append((PP.x + 0.05 + t * 3.6 * 0.82, PP.y + 0.35 * math.sin(t * 7 + u) * t, PP.z + 4.9 - u * w_ - t * t * 1.6 + 0.12 * math.sin(t * 9)))
for i in range(24):
    for j in range(2):
        a = i * 3 + j
        pf.append((a, a + 1, a + 4, a + 3))
pen = mesh_obj("Pennant", pv, pf, CLOTHS["saffron"])
pen.modifiers.new("S", "SOLIDIFY").thickness = 0.01


# ---------------------------------------------------------------- the abbey precinct wall and its alms gate at the head of the market
PY = PRECINCT_Y
for (xa, xb) in ((-70.0, -3.4), (3.4, 70.0)):
    L = abs(xb - xa)
    zc = H_in(0, PY)
    o = blk("PrecinctWall", ((xa + xb) / 2, PY + 0.5, zc - 1.5), (L, 1.1, 5.8), ABBEY)
    blk("PrecinctCope", ((xa + xb) / 2, PY + 0.5, zc + 4.25), (L, 1.3, 0.22), DRESSED)
az = H_in(0, PY)
alms, aprof, azf = arched_block("AlmsGate", 0.0, PY + 0.5, az - 1.0, (7.2, 5.0, 9.0), 3.0, 2.7, 4.2, ABBEY, zfloor=az - 0.12)
quoins(None, 0.0, PY + 0.5, az - 0.3, az + 8.0, 7.2, 5.0)
voussoirs(aprof, 0.0, PY + 0.5, azf, -2.53)
for a, b2 in ((Vector((-3.3, PY - 1.7, 0)), Vector((3.3, PY - 1.7, 0))), (Vector((3.3, PY - 1.7, 0)), Vector((3.3, PY + 2.7, 0))),
              (Vector((-3.3, PY + 2.7, 0)), Vector((-3.3, PY - 1.7, 0)))):
    battlement(a, b2, az + 8.0, every=1.3, mesh=MERLON_ABBEY)
for s in (-1, 1):  # the gates barred shut
    blk("AlmsLeaf", (s * 0.76, PY - 0.6, az - 0.12), (1.52, 0.14, 4.25), DOORWOOD)
blk("AlmsBar", (0, PY - 0.72, az + 1.6), (3.1, 0.12, 0.2), OAK)
# the alms window beside the gate, where the poor were fed; a stone bowl worn into the sill
window(None, Vector((2.1, PY - 2.0, az + 1.3)), (0, -1, 0), 0.5, 0.55, kind="arch", lit=False)
# a niche over the arch with a headless saint
blk("Niche", (0, PY - 2.02, az + 5.6), (0.8, 0.05, 1.4), DARKGLASS)
tube("Saint", [Vector((0, PY - 1.95, az + 5.0)), Vector((0, PY - 1.95, az + 5.95))], 0.17, DRESSED, segs=10, taper=0.3)


# ---------------------------------------------------------------- the abbey church: long nave and chancel, south transept, slender crossing tower
AY = 68.0
abz = H_in(0, AY) - 0.3


def church_block(cx, cy, L, D, wh, ridge, pitch=math.radians(52)):
    e = bpy.data.objects.new("Church", None)
    COL.objects.link(e)
    e.location = (cx, cy, abz)
    me = prism_house_mesh("ChurchWall", L, D, wh, pitch, ridge, cuts=4)
    me.materials.append(ABBEY)
    w = link_obj("ChurchWall", me, e)
    w.modifiers.new("B", "BEVEL").width = 0.05
    rm = roof_mesh("ChurchRoof", L, D, wh, pitch, ridge, "slate", oh_e=0.25, oh_g=0.0)
    rm.materials.append(SLATES)
    r = link_obj("ChurchRoof", rm, e)
    r.modifiers.new("T", "SOLIDIFY").thickness = 0.1
    return e


nave = church_block(-15.0, AY, 28.0, 10.0, 11.0, "x")
chancel = church_block(10.0, AY, 14.0, 8.6, 10.0, "x")
transept = church_block(1.0, AY - 7.5, 8.6, 6.5, 10.5, "y")
for k in range(6):  # tall lancets down the nave's south wall, buttresses between
    x_ = -27 + k * 4.6
    window(nave, Vector((x_ + 15.0, -5.0, 6.0)), (0, -1, 0), 0.55, 3.6, kind="arch", lit=False)
    blk("Buttress", (x_ - 2.3, AY - 5.4, abz - 0.5), (0.9, 1.1, 7.5), ABBEY, bevel=0.04)
    blk("ButtressCap", (x_ - 2.3, AY - 5.6, abz + 7.0), (0.9, 0.7, 0.5), DRESSED, bevel=0.03)
# the transept's great south window: three lights under a pointed head, a sick violet glow behind (the thorn inside)
TW = 2.8
window(transept, Vector((0.0, -3.27, 6.0)), (0, -1, 0), TW, 5.2, kind="arch", lit=False)
for s in (-0.47, 0.47):
    blk("Tracery", (1.0 + s, AY - 7.5 - 3.33, abz + 6.0), (0.12, 0.12, 5.2), DRESSED, base=False)
glowpane = blk("ThornGlow", (1.0, AY - 7.5 - 3.24, abz + 6.0), (TW, 0.02, 5.2), emissive("ThornWindow", (0.4, 0.15, 0.7, 1), 0.35), base=False)
# crossing tower: Franciscan-slender, battered, stepped battlements, twin belfry lights
TX, TY = 1.0, AY
tz0 = abz
tw_ = blk("AbbeyTower", (TX, TY, tz0 - 1), (5.4, 5.4, 32.0), ABBEY, bevel=0.05)
tw_.data = cube_mesh("AbbeyTowerM", 5.4, 5.4, 32.0, ABBEY, cuts=6)
for v in tw_.data.vertices:  # slight batter
    f_ = 1 - 0.06 * (v.co.z / 32.0)
    v.co.x *= f_
    v.co.y *= f_
quoins(None, TX, TY, tz0 + 9, tz0 + 31, 5.2, 5.2)
for z_ in (tz0 + 14.0, tz0 + 22.0, tz0 + 30.6):
    blk("TowerString", (TX, TY, z_), (5.4 * (1 - 0.06 * (z_ - tz0) / 32) + 0.24, 5.4 * (1 - 0.06 * (z_ - tz0) / 32) + 0.24, 0.2), DRESSED)
ttop = tz0 + 31.0
s_ = 5.4 * 0.94 / 2 - 0.3
cs = [Vector((TX - s_, TY - s_, 0)), Vector((TX + s_, TY - s_, 0)), Vector((TX + s_, TY + s_, 0)), Vector((TX - s_, TY + s_, 0))]
for a, b2 in zip(cs, cs[1:] + cs[:1]):
    battlement(a, b2, ttop, every=1.25, mesh=MERLON_ABBEY)
for (nx_, ny_) in ((0, -1), (1, 0), (-1, 0), (0, 1)):
    for k in (-0.55, 0.55):
        c = Vector((TX, TY, tz0 + 26.5)) + Vector((nx_, ny_, 0)) * (5.4 * 0.95 / 2) + Vector((-ny_ * k, nx_ * k, 0))
        window(None, c, (nx_, ny_, 0), 0.4, 1.7, kind="arch", lit=False)
    c = Vector((TX, TY, tz0 + 18.0)) + Vector((nx_, ny_, 0)) * (5.4 * 0.96 / 2)
    window(None, c, (nx_, ny_, 0), 0.15, 0.9, kind="slit")
# the claustral range behind: a long dormitory roof and the kitchen chimney
house(-12.0, AY + 16.0, (0, -1), 26.0, 8.0, 7.5, roof="slate", wall=ABBEY, lit=False, seed=901, windows=False, smoke=False)
house(14.0, AY + 14.0, (0, -1), 12.0, 8.0, 6.5, roof="slate", wall=ABBEY, lit=False, seed=902, windows=False, smoke=False)


# ================================================================ the houses of Kilfarrow: a terrace each side of the street, the market place,
# back-lanes of cabins behind, a tower house on the market and a burnt-out house nobody has cleared
print("houses")
random.seed(23)
SPECIAL = {}
for side in (-1, 1):
    y = 4.2 if side < 0 else 4.6
    k = 0
    while y < PY - 2.5:
        L = random.uniform(5.5, 8.5)
        yc = y + L / 2
        D = random.uniform(6.5, 8.5)
        hs = street_half(yc)
        xc = side * (hs + D / 2 + random.uniform(0.0, 0.35))
        seed = 100 + k + (0 if side < 0 else 50)
        kind = random.random()
        wh = random.uniform(4.6, 6.4)
        ridge = "x" if random.random() < 0.7 else "y"
        roof = "thatch" if random.random() < 0.55 else "slate"
        ruin = side > 0 and 22 < yc < 30
        jetty = (not ruin) and random.random() < 0.22 and ridge == "y"
        if side < 0 and 24 < yc < 32 and "tower" not in SPECIAL:
            # the urban tower house of the town's sovereign, four storeys over the market
            SPECIAL["tower"] = (xc, yc)
            e = house(xc, yc, (-side, 0), 7.0, 7.4, 13.5, ridge="y", roof="slate", wall=WALLSTONE, lit=True, seed=seed)
            for zz in (4.5, 7.8, 11.0):
                for u in (-1.6, 1.6):
                    window(e, Vector((u, -3.7, zz)), (0, -1, 0), 0.5, 0.9, kind="mullion", lit=random.random() < 0.5)
            ang = math.atan2(0, -side) + math.pi / 2
            R = Matrix.Rotation(ang, 3, "Z")
            for (a_, b_) in (((-3.5, -3.7), (3.5, -3.7)), ((-3.5, 3.7), (3.5, 3.7))):
                pa = Vector((xc, yc, 0)) + R @ Vector((a_[0], a_[1], 0))
                pb = Vector((xc, yc, 0)) + R @ Vector((b_[0], b_[1], 0))
                battlement(pa, pb, e.location.z + 13.5, every=1.3)
            quoins(None, xc, yc, e.location.z, e.location.z + 13.5, 7.0, 7.4, ang)
            y += L + 0.2
            k += 1
            continue
        # the street side alternates ridge-on and gable-on so the roofline breaks up
        lit = random.random() < 0.65 and not ruin
        wall_ = (WASH_WHITE if side < 0 else WASH_GREY) if k == 0 else None
        house(xc, yc, (-side, 0), L if ridge == "x" else L, D, wh, ridge=ridge, roof=roof, lit=lit, jetty=jetty, seed=seed, ruin=ruin, wall=wall_,
              smoke=lit and random.random() < 0.45)
        y += L + random.uniform(0.0, 0.6)
        k += 1

# back lanes: cabins and houses filling the town to the walls (the roofscape seen over the wall from the road)
random.seed(29)
placed = []
for k in range(700):
    x = random.uniform(-95, 95)
    if abs(x) < 20 or (abs(x) < street_half(PY / 2) + 12 and False):
        continue
    y = random.uniform(wall_y(x) + 5, PY - 1)
    if y < wall_y(x) + 5 or abs(x) < street_half(y) + 12.5:
        continue
    if any((x - px) ** 2 + (y - py) ** 2 < 70 for (px, py) in placed):
        continue
    placed.append((x, y))
    face = (1 if x < 0 else -1, 0) if random.random() < 0.6 else (0, -1)
    small = random.random() < 0.45
    house(x, y, face, random.uniform(5, 8) if not small else random.uniform(5, 6.5), random.uniform(5.5, 7.5) if not small else 4.5,
          random.uniform(4.5, 6.0) if not small else 2.4, ridge="x", roof="thatch" if (small or random.random() < 0.6) else "slate",
          lit=random.random() < 0.35, seed=300 + k, windows=abs(x) < 45 or random.random() < 0.3,
          smoke=random.random() < 0.06, chimney=not small)
print("houses", len(HOUSES))


# ================================================================ outside the gate: the ditch, the bridge, the road up out of Doirewood
print("outside")
# ditch water: black, still, a skin of fallen leaves and ash at the edges
WATER, wn_, wl_ = mat("DitchWater")
wb = wn_["Principled BSDF"]
wb.inputs["Base Color"].default_value = (0.006, 0.007, 0.006, 1)
wb.inputs["Roughness"].default_value = 0.04
wtc = wn_.new("ShaderNodeTexCoord")
wsc = node(wn_, "ShaderNodeTexNoise", Scale=1.8, Detail=6.0)
wl_.new(wtc.outputs["Object"], wsc.inputs["Vector"])
wsm = node(wn_, "ShaderNodeMapRange", **{"From Min": 0.58, "From Max": 0.66})
wl_.new(wsc.outputs["Fac"], wsm.inputs[0])
wcm = wn_.new("ShaderNodeMix")
wcm.data_type = "RGBA"
wcm.inputs["A"].default_value = (0.006, 0.007, 0.006, 1)
wcm.inputs["B"].default_value = (0.09, 0.05, 0.025, 1)  # leaf scum
wl_.new(wsm.outputs[0], wcm.inputs["Factor"])
wl_.new(wcm.outputs["Result"], wb.inputs["Base Color"])
wrr = node(wn_, "ShaderNodeMapRange", **{"To Min": 0.04, "To Max": 0.8})
wl_.new(wsm.outputs[0], wrr.inputs[0])
wl_.new(wrr.outputs[0], wb.inputs["Roughness"])
dv, df = [], []
NXd = 360
for i in range(NXd + 1):
    x = -100 + 200 * i / NXd
    zc = min(H(x, wall_y(x) - 6.2 + o_) for o_ in (-0.6, 0, 0.6)) + 0.4
    for o_ in (-3.4, 3.4):
        dv.append((x, wall_y(x) - 6.2 + o_, zc))
for i in range(NXd):
    df.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
mesh_obj("Ditch", dv, df, WATER)

# the bridge over the ditch: oak trestles, a plank deck worn pale down the middle, one rail gone
BRIDGE_Y0, BRIDGE_Y1 = -10.6, -2.9
for k in range(int((BRIDGE_Y1 - BRIDGE_Y0) / 0.32)):
    y = BRIDGE_Y0 + k * 0.32
    zd = 8.95 - 0.15 * smooth(BRIDGE_Y1, BRIDGE_Y0, y) + 0.02 * random.uniform(-1, 1)
    o = blk("Plank", (random.uniform(-0.05, 0.05), y, zd), (3.5 + random.uniform(-0.2, 0.2), 0.29, 0.08), OAK, random.uniform(-0.02, 0.02), bevel=0.012)
for x_ in (-1.4, 0.0, 1.4):
    tube("Stringer", [Vector((x_, BRIDGE_Y0 - 0.3, 8.75)), Vector((x_, BRIDGE_Y1 + 0.3, 8.85))], 0.14, TARRED, segs=8, taper=0.0)
for y in (BRIDGE_Y0 + 0.6, (BRIDGE_Y0 + BRIDGE_Y1) / 2, BRIDGE_Y1 - 0.6):
    for x_ in (-1.5, 1.5):
        zb = H(x_, y) - 0.5
        tube("Trestle", [Vector((x_, y, zb)), Vector((x_ * 0.95, y, 8.8))], 0.13, TARRED, segs=8, taper=0.1)
    tube("Crossbrace", [Vector((-1.5, y, H(-1.5, y) + 0.3)), Vector((1.5, y, 8.4))], 0.07, TARRED, segs=6)
for y in [BRIDGE_Y0 + 0.2 + k * 1.9 for k in range(5)]:
    tube("RailPost", [Vector((-1.75, y, 8.9)), Vector((-1.75, y, 10.0))], 0.07, OAK, segs=6)
tube("Rail", [Vector((-1.75, BRIDGE_Y0 + 0.2, 9.9)), Vector((-1.75, BRIDGE_Y1 - 0.3, 9.95))], 0.055, OAK, segs=6, taper=0.0)
tube("RailPostR", [Vector((1.75, BRIDGE_Y0 + 0.2, 8.9)), Vector((1.75, BRIDGE_Y0 + 0.2, 9.95))], 0.07, OAK, segs=6)
tube("RailBroken", [Vector((1.75, BRIDGE_Y0 + 0.2, 9.85)), Vector((1.9, BRIDGE_Y0 + 1.9, 9.2)), Vector((2.0, BRIDGE_Y0 + 2.6, 7.6))], 0.05, OAK, segs=6, taper=0.0)

# chevaux-de-frise: logs bristling with sharpened stakes, dragged aside to let the road through
STAKE = simple_mat("CutWood", (0.22, 0.17, 0.11, 1), 0.85, bump=0.4, bscale=40, var=0.4)
WEATHERED = wood("Weathered", (0.035, 0.03, 0.026, 1), (0.13, 0.115, 0.1, 1))
for (cx_, cy_, a_) in ((-4.2, -14.5, 0.25), (3.0, -16.6, -0.35), (-8.6, -13.2, 0.05), (9.2, -13.6, -0.1)):
    d = Vector((math.cos(a_), math.sin(a_), 0))
    c = Vector((cx_, cy_, H(cx_, cy_) + 0.55))
    tube("ChevalLog", [c - d * 2.2, c + d * 2.2], 0.14, WEATHERED, segs=8)
    for k in range(6):
        p = c + d * (-1.9 + k * 0.76 + random.uniform(-0.1, 0.1))
        for s in (-1, 1):
            nd = Vector((-d.y * s, d.x * s, 0)) * 0.7 + Vector((0, 0, 0.75))
            nd.rotate(Euler((random.uniform(-0.25, 0.25), 0, random.uniform(-0.35, 0.35))))
            tube("Stake", [p - nd * 0.5, p + nd * random.uniform(1.0, 1.4)], 0.065, STAKE, segs=7, taper=0.95)

# the wayside high cross where the road leaves the wood: a ringed cross on a stepped base, its panels worn soft
HCX, HCY = -6.2, -17.5
hz = H(HCX, HCY)
for k, (s_, h_) in enumerate(((2.2, 0.35), (1.6, 0.35), (1.05, 0.45))):
    blk("CrossStep", (HCX, HCY, hz - 0.2 + sum(x[1] for x in ((2.2, 0.35), (1.6, 0.35), (1.05, 0.45))[:k])), (s_, s_, h_), DRESSED, 0.3, bevel=0.04)
cb = hz - 0.2 + 1.15
XSTONE = stone_material("CrossStone", (0.09, 0.088, 0.082, 1), (0.26, 0.22, 0.09, 1), joints=False)
shaft = link_obj("CrossShaft", cube_mesh("CrossShaftM", 0.48, 0.3, 2.3, XSTONE, cuts=5))
shaft.location = (HCX, HCY, cb)
shaft.rotation_euler.z = 0.3
arms = link_obj("CrossArms", cube_mesh("CrossArmsM", 1.5, 0.28, 0.36, XSTONE, cuts=4))
arms.location = (HCX, HCY, cb + 1.75)
arms.rotation_euler.z = 0.3
_last = prim("torus", major_radius=0.45, minor_radius=0.07, major_segments=32, minor_segments=8, location=(HCX, HCY, cb + 1.93), rotation=(math.pi / 2, 0, 0.3))
_last.data.materials.append(XSTONE)
_last = prim("cone", vertices=4, radius1=0.25, depth=0.3, location=(HCX, HCY, cb + 2.45), rotation=(0, 0, 0.3 + math.pi / 4))
_last.data.materials.append(XSTONE)
for o in (shaft, arms):
    for v in o.data.vertices:
        v.co += Vector((0.012, 0.012, 0.012)) * noise.noise(v.co * 9)
# offerings at its foot: a guttered candle stub, a rag, pebbles
blk("CandleStub", (HCX + 0.4, HCY - 0.5, hz + 1.12), (0.05, 0.05, 0.08), DRESSED)

# the gibbet by the ditch: a cage with what the Long Dusk left of a thief, crows waiting
GBX, GBY = -9.5, -11.8
gbz = H(GBX, GBY)
tube("GibbetPost", [Vector((GBX, GBY, gbz - 0.5)), Vector((GBX, GBY, gbz + 4.6))], 0.13, TARRED, segs=8, taper=0.1)
tube("GibbetArm", [Vector((GBX - 0.1, GBY, gbz + 4.4)), Vector((GBX + 1.8, GBY - 0.2, gbz + 4.4))], 0.1, TARRED, segs=8, taper=0.0)
tube("GibbetBrace", [Vector((GBX, GBY, gbz + 3.5)), Vector((GBX + 0.9, GBY - 0.1, gbz + 4.35))], 0.07, TARRED, segs=6, taper=0.0)
CG = Vector((GBX + 1.6, GBY - 0.2, gbz + 2.4))
tube("GibbetChain", [CG + Vector((0, 0, 2.0)), CG + Vector((0, 0, 1.0))], 0.015, RUST, segs=5)
for k in range(8):
    a = k / 8 * 2 * math.pi
    p = Vector((math.cos(a), math.sin(a), 0)) * 0.32
    tube("CageBar", [CG + p * 0.4 + Vector((0, 0, 0.98)), CG + p + Vector((0, 0, 0.6)), CG + p + Vector((0, 0, -0.5)), CG + p * 0.5 + Vector((0, 0, -0.75))], 0.013, RUST, segs=4, taper=0)
for z_ in (0.55, -0.1, -0.5):
    _last = prim("torus", major_radius=0.33, minor_radius=0.014, major_segments=24, minor_segments=4, location=CG + Vector((0, 0, z_)))
    _last.data.materials.append(RUST)
BONE = simple_mat("Bone", (0.24, 0.21, 0.15, 1), 0.6, bump=0.3, bscale=50, var=0.3)
tube("Remains", [CG + Vector((0.05, 0, -0.6)), CG + Vector((0.0, 0.03, 0.1)), CG + Vector((0.06, 0.02, 0.45))], 0.11, CLOTHS["brown"], segs=8, rough=0.4)
_last = prim("uv_sphere", segments=12, ring_count=8, radius=0.1, location=CG + Vector((0.08, 0.03, 0.58)))
_last.data.materials.append(BONE)


# ---------------------------------------------------------------- crows
CROW = simple_mat("Crow", (0.006, 0.006, 0.008, 1), 0.35, bump=0.2, bscale=120)


def crow_mesh(spread=0.0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=1.0, matrix=Matrix.Diagonal((0.15, 0.065, 0.07, 1)))
    bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.045, matrix=Matrix.Translation((0.15, 0, 0.05)))
    bmesh.ops.create_cone(bm, segments=6, radius1=0.016, radius2=0.0, depth=0.06, matrix=Matrix.Translation((0.215, 0, 0.045)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    vs = [bm.verts.new(v) for v in ((-0.1, -0.03, 0.02), (-0.1, 0.03, 0.02), (-0.27, 0.05, 0.0), (-0.27, -0.05, 0.0))]
    bm.faces.new(vs)
    if spread:
        for s in (-1, 1):
            w = [bm.verts.new(v) for v in ((0.06, s * 0.05, 0.04), (-0.08, s * 0.05, 0.04), (-0.12, s * 0.45, 0.08 + spread * 0.1), (0.02, s * 0.5, 0.12 + spread * 0.12))]
            bm.faces.new(w)
    else:
        for s in (-1, 1):
            bmesh.ops.create_cone(bm, segments=4, radius1=0.012, radius2=0.008, depth=0.09, matrix=Matrix.Translation((0.0, s * 0.03, -0.1)))
    me = bpy.data.meshes.new("Crow")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(CROW)
    return me


CROW_SIT = crow_mesh()
CROW_FLY = crow_mesh(1.0)


def crow(p, rz, fly=False, s=1.0):
    o = link_obj("Crow", CROW_FLY if fly else CROW_SIT)
    o.location = p + (Vector((0, 0, 0.1)) if not fly else Vector())
    o.rotation_euler = (0, random.uniform(-0.2, 0.2) if not fly else random.uniform(-0.3, 0.3), rz)
    o.scale = (s, s, s)
    return o


crow(Vector((GBX + 0.9, GBY - 0.1, gbz + 4.5)), 2.6)
crow(Vector((GBX + 1.5, GBY - 0.2, gbz + 4.5)), -0.4)
crow(CG + Vector((0.2, 0.2, 1.0)), 1.2)
for k in range(14):  # a wheel of crows over the abbey tower
    a = random.uniform(0, 6.28)
    r_ = random.uniform(4, 18)
    crow(Vector((TX + r_ * math.cos(a), TY + r_ * math.sin(a), ttop + random.uniform(2, 14))), a + 1.6, fly=True, s=1.3)
for (x_, y_) in ((3.5, 0.6 - 3.0), (-3.0, -3.1)):
    crow(Vector((GX + x_, y_, gz + GH + 1.0)), random.uniform(0, 6))


# ---------------------------------------------------------------- the pyre: Briar Wretches dragged out of the wood and burned below the walls
PX_, PY_ = 7.6, -13.8
pz = H(PX_, PY_)
ASH = simple_mat("Ash", (0.16, 0.155, 0.15, 1), 0.95, bump=0.3, bscale=30, var=0.6)
_last = prim("circle", vertices=40, radius=3.4, fill_type="NGON", location=(PX_, PY_, pz + 0.03))
ash = _last
ash.data.materials.append(ASH)
for v in ash.data.vertices:
    v.co.x *= 1 + 0.25 * noise.noise(v.co * 0.8)
    v.co.y *= 1 + 0.25 * noise.noise(v.co * 0.8 + Vector((4, 0, 0)))
random.seed(81)
for k in range(46):  # a heap of half-burned branches and thorn
    a = random.uniform(0, 6.28)
    r_ = random.uniform(0, 2.0)
    p = Vector((PX_ + r_ * math.cos(a), PY_ + r_ * math.sin(a), pz + random.uniform(0.1, 1.0) * (1 - r_ / 2.4)))
    d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 0.4))).normalized()
    tube("PyreWood", [p - d * random.uniform(0.6, 1.4), p + d * random.uniform(0.6, 1.4)], random.uniform(0.04, 0.12), CHAR if random.random() < 0.8 else OAKBARK, segs=6, rough=0.3)


def wretch(base, rz, slump=0.0, seed=0):
    """A burned Briar Wretch: a dead pilgrim with a cage of bramble bursting from its ribs, charred to the bone."""
    rng = random.Random(seed)
    e = bpy.data.objects.new("Wretch", None)
    COL.objects.link(e)
    e.location = base
    e.rotation_euler = (0, 0, rz)
    pts = [Vector((0, 0, 0.12)), Vector((0.25, 0.0, 0.3)), Vector((0.55, 0.0, 0.42 + slump)), Vector((0.75, 0.0, 0.5 + slump))]
    tube("WTorso", pts, 0.17, CHAR, segs=10, parent=e, rough=0.4)
    _last = prim("uv_sphere", segments=12, ring_count=8, radius=0.11, location=(0.92, 0, 0.55 + slump))
    hd = _last
    hd.parent = e
    hd.data.materials.append(CHAR)
    for s in (-1, 1):
        tube("WArm", [Vector((0.6, s * 0.17, 0.45)), Vector((0.4, s * 0.45, 0.2)), Vector((0.15, s * 0.6, 0.05))], 0.05, CHAR, segs=6, parent=e)
        tube("WLeg", [Vector((0.0, s * 0.1, 0.1)), Vector((-0.45, s * 0.2, 0.1)), Vector((-0.9, s * 0.25, 0.04))], 0.07, CHAR, segs=6, parent=e)
    for k in range(7):  # the bramble cage, burst out of the chest
        a = k / 7 * 2 * math.pi
        c = Vector((0.45, 0, 0.42))
        q = [c + Vector((rng.uniform(-0.1, 0.1), math.cos(a) * 0.15, math.sin(a) * 0.12 + 0.12)),
             c + Vector((rng.uniform(-0.15, 0.15), math.cos(a) * 0.42, abs(math.sin(a)) * 0.45 + 0.25)),
             c + Vector((rng.uniform(-0.3, 0.3), math.cos(a) * 0.55, abs(math.sin(a)) * 0.3 + 0.05))]
        tube("WCage", q, 0.022, THORNBARK, segs=5, parent=e, taper=0.7)
    return e


for k in range(5):
    a = k / 5 * 2 * math.pi + 0.3
    wretch(Vector((PX_ + 1.0 * math.cos(a), PY_ + 1.0 * math.sin(a), pz + 0.55)), a + math.pi + random.uniform(-0.4, 0.4), 0.15 * k % 0.3, k)
for k in range(9):  # embers still glowing deep in the heap
    a = random.uniform(0, 6.28)
    r_ = random.uniform(0, 1.3)
    _last = prim("ico_sphere", subdivisions=1, radius=random.uniform(0.08, 0.2), location=(PX_ + r_ * math.cos(a), PY_ + r_ * math.sin(a), pz + 0.15))
    _last.data.materials.append(EMBER)
pl = bpy.data.lights.new("PyreEmbers", "POINT")
pl.energy = 180
pl.color = (1.0, 0.35, 0.1)
pl.shadow_soft_size = 1.0
link_obj("PyreEmbers", pl).location = (PX_, PY_, pz + 0.5)
_last = prim("cube", size=1)
psm = _last
psm.location = (PX_ + 0.8, PY_ + 1.2, pz + 5)
psm.scale = (2.5, 2.5, 10)
psm.rotation_euler = (0.2, -0.15, 0)
psm.visible_shadow = False
psm.hide_render = True  # pass 2: the column read as a light shaft; the embers carry it


# ---------------------------------------------------------------- a cart that never got in: a broken wheel, its load in the mud
CX_, CY_ = 3.4, -19.8
cz = H(CX_, CY_)
cart = bpy.data.objects.new("Cart", None)
COL.objects.link(cart)
cart.location = (CX_, CY_, cz + 0.55)
cart.rotation_euler = (0.0, -0.28, 0.4)
for k in range(9):
    blk("CartBed", (-1.0 + k * 0.25, 0, 0), (0.23, 1.3, 0.05), DOORWOOD, 0, cart, bevel=0.01)
for s in (-1, 1):
    blk("CartSide", (0, s * 0.65, 0.2), (2.3, 0.05, 0.35), DOORWOOD, 0, cart, bevel=0.01)
    tube("Shaft", [Vector((1.1, s * 0.5, 0.0)), Vector((3.2, s * 0.45, -0.25))], 0.05, DOORWOOD, segs=6, parent=cart, taper=0.3)
_last = prim("cylinder", vertices=24, radius=0.55, depth=0.08, location=(CX_ - 0.2, CY_ + 0.95, cz + 0.45), rotation=(math.pi / 2, 0, 0.4))
_last.data.materials.append(DOORWOOD)
_last = prim("cylinder", vertices=24, radius=0.55, depth=0.08, location=(CX_ + 0.9, CY_ - 0.6, cz + 0.05), rotation=(0.1, 0, 1.1))
whl = _last
whl.data.materials.append(DOORWOOD)
whl.rotation_euler = (0.05, 0.1, 0.6)
whl.location.z = cz + 0.07
for k in range(5):
    sack(f"CartSack{k}", Vector((CX_ + random.uniform(-0.8, 1.6), CY_ + random.uniform(-1.2, 0.6), cz + 0.1)), (0.6, 0.45, 0.5))
barrel("CartBarrel", (CX_ - 1.3, CY_ + 0.7, cz + 0.32), (math.pi / 2, 0, 0.9), 0.85, burst=True)
crate("CartCrate", (CX_ + 0.2, CY_ + 0.1, cz + 0.85), (0, -0.25, 0.5), broken=True)
# scattered turnip-pale roots spilling into the mud
ROOT = simple_mat("Roots", (0.35, 0.3, 0.2, 1), 0.6, bump=0.2, bscale=40, var=0.3)
for k in range(14):
    _last = prim("uv_sphere", segments=10, ring_count=6, radius=random.uniform(0.05, 0.08),
                                         location=(CX_ + random.uniform(0.2, 2.2), CY_ + random.uniform(-1.2, 0.3), cz + 0.04))
    _last.data.materials.append(ROOT)

psm.data.materials.append(SMOKE)


# ================================================================ people of Kilfarrow: cloaked townsfolk and refugees (simple lathe figures, read at distance)
def figure(p, rz, cloak="woad", h=1.7, sit=False, hood=True, lean=0.0, spear=False, leine=True, parent=None):
    """A Gaelic townsman or refugee: bare legs and brogues, a saffron or undyed léine with wide sleeves to the knee,
    a fringed wool brat over the shoulders, open at the front, hood up or head bare. Local +X is forward."""
    rng = random.Random(int(p.x * 100 + p.y * 7 + rz * 13))
    bm = bmesh.new()
    s = h / 1.7
    hip = 0.45 if sit else 0.92
    up = hip - 0.92  # shift of everything above the hips when sitting
    LEG, LEINE, SKN, FACE, BRAT, HAIR = 0, 1, 2, 3, 4, 5

    def lathe(prof, mi, a0=0.0, a1=2 * math.pi, sx=1.0, sy=1.0, closed=True, segs=16, fold=0.0, cx=0.0):
        rings = []
        for (r, z) in prof:
            ring = []
            for k in range(segs + (0 if closed else 1)):
                a = a0 + (a1 - a0) * k / segs
                ff = 1 + fold * math.sin(a * 9 + z * 5 + rng.uniform(0, 0.3)) * max(0.0, 1.2 - z)
                ring.append(bm.verts.new(((cx + r * ff * math.cos(a) * sx) * s, r * ff * math.sin(a) * sy * s, z * s)))
            rings.append(ring)
        n_ = len(rings[0])
        for i in range(len(rings) - 1):
            for k in range(n_ if closed else n_ - 1):
                f = bm.faces.new((rings[i][k], rings[i][(k + 1) % n_], rings[i + 1][(k + 1) % n_], rings[i + 1][k]))
                f.material_index = mi
                f.smooth = True

    def limb(pts, r0, r1, mi):
        pts = [Vector(q) * s for q in pts]
        bm_tube(bm, pts, [r0 + (r1 - r0) * i / (len(pts) - 1) for i in range(len(pts))], 8, mi, cap=True)

    def ball(c, r, mi, sc_=(1, 1, 1)):
        n0 = len(bm.faces)
        bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=r * s,
                                  matrix=Matrix.Translation(Vector(c) * s) @ Matrix.Diagonal((sc_[0], sc_[1], sc_[2], 1)))
        for f in bm.faces[n0:]:
            f.material_index = mi
            f.smooth = True

    for sd in (-1, 1):
        if sit:
            limb([(0.0, sd * 0.1, 0.47), (0.42, sd * 0.13, 0.5), (0.5, sd * 0.13, 0.05)], 0.075, 0.05, LEG)
            ball((0.56, sd * 0.13, 0.04), 0.06, LEG, (1.7, 0.9, 0.7))
        else:
            limb([(0.0, sd * 0.1, 0.92), (0.03, sd * 0.1, 0.5), (0.0, sd * 0.1, 0.07)], 0.075, 0.05, LEG)
            ball((0.06, sd * 0.1, 0.04), 0.06, LEG, (1.7, 0.9, 0.7))
    # léine: knee-length, belted and bloused over the girdle
    if sit:
        lathe([(0.2, 0.42), (0.21, 0.6), (0.17, 0.95 + up + 0.05)], LEINE, sx=1.2, cx=0.12)
    else:
        lathe([(0.27, 0.48), (0.22, 0.75), (0.18, 0.96), (0.2, 1.02)], LEINE, fold=0.05)
    # torso, shoulders wider than deep
    lathe([(0.17, 0.98 + up), (0.19, 1.2 + up), (0.2, 1.36 + up), (0.12, 1.45 + up)], LEINE, sx=0.72, sy=1.15)
    limb([(0.0, 0.0, 1.43 + up), (0.0, 0.0, 1.53 + up)], 0.05, 0.05, SKN)
    ball((0.015, 0.0, 1.62 + up), 0.105, SKN, (1.0, 0.9, 1.12))
    if not hood:
        ball((-0.01, 0.0, 1.66 + up), 0.11, HAIR, (1.0, 0.95, 1.0))  # the glib: hair worn long over the brow
    # arms in wide léine sleeves, hands out
    for sd in (-1, 1):
        if sit:
            limb([(0.0, sd * 0.22, 1.36 + up), (0.12, sd * 0.25, 1.08 + up), (0.36, sd * 0.16, 0.98 + up)], 0.07, 0.055, LEINE)
            ball((0.4, sd * 0.15, 0.97 + up), 0.04, SKN)
        else:
            sw = rng.uniform(-0.1, 0.15)
            limb([(0.0, sd * 0.22, 1.37), (0.04 + sw, sd * 0.26, 1.1), (0.12 + sw, sd * 0.22, 0.88)], 0.075, 0.06, LEINE)
            ball((0.14 + sw, sd * 0.22, 0.85), 0.042, SKN)
    # brat: a heavy wool mantle from the shoulders, open at the front, hem ragged
    hem = 0.25 if sit else 0.62 + rng.uniform(-0.05, 0.08)
    lathe([(0.15, 1.47 + up), (0.27, 1.38 + up), (0.31, 1.1 + up), (0.36, hem + 0.2 * (1 if not sit else 0)), (0.38, hem)],
          BRAT, a0=0.75, a1=2 * math.pi - 0.75, closed=False, sx=0.85, sy=1.15, fold=0.08, segs=18)
    if hood:
        lathe([(0.04, 1.8 + up), (0.12, 1.77 + up), (0.15, 1.65 + up), (0.14, 1.5 + up)], BRAT, a0=0.9, a1=2 * math.pi - 0.9, closed=False, segs=14, cx=-0.01)
        ball((0.06, 0.0, 1.61 + up), 0.085, FACE, (0.6, 0.9, 1.0))  # the face lost in the hood's shadow
    me = bpy.data.meshes.new("Figure")
    bm.to_mesh(me)
    bm.free()
    leine_m = CLOTHS["saffron"] if (leine and rng.random() < 0.55) else CLOTHS["undyed"]
    for m_ in (LEGMAT, leine_m, SKIN, DARKGLASS, CLOTHS[cloak], HAIRMAT):
        me.materials.append(m_)
    o = link_obj("Figure", me, parent)
    o.location = p
    o.rotation_euler = (0, lean, rz)
    if spear:
        tube("Spear", [Vector((0.2, -0.25, 0.0)) * s, Vector((0.24, -0.27, 2.5)) * s], 0.018, OAK, segs=5, parent=o, taper=0)
        _last = prim("cone", vertices=4, radius1=0.03, depth=0.26, location=Vector((0.24, -0.27, 2.63)) * s)
        _last.parent = o
        _last.data.materials.append(IRON)
    return o


LEGMAT = simple_mat("BareLegs", (0.17, 0.1, 0.075, 1), 0.6, bump=0.3, bscale=60, var=0.4)  # weathered skin and mud
HAIRMAT = simple_mat("Hair", (0.03, 0.02, 0.013, 1), 0.5, bump=0.5, bscale=200, var=0.4)


# the watch on the gate and the wall-walk
figure(Vector((GX - 1.6, GY - 2.7, gz + GH)), -math.pi / 2, "grey", spear=True)
figure(Vector((GX + 1.0, GY - 2.8, gz + GH)), -math.pi / 2 + 0.4, "woad", hood=False)
# two Kern coming up the road out of the wood with a pole of hares and a bundle of thorn-cut wood
figure(Vector((road_x(-12.6) - 0.4, -12.6, H(road_x(-12.6) - 0.4, -12.6))), math.pi / 2 - 0.15, "lichen", spear=True, leine=False)
figure(Vector((road_x(-13.8) + 0.5, -13.8, H(road_x(-13.8) + 0.5, -13.8))), math.pi / 2 + 0.1, "brown", leine=False)
figure(Vector((-14.0, wall_y(-14) + 0.1, WZ0 + 5.9)), -math.pi / 2 + 0.2, "brown", spear=True)
# a woman with a creel, come out to the bridge foot to look down the road
figure(Vector((-1.0, -11.6, H(-1.0, -11.6))), -math.pi / 2 - 0.3, "madder")


# ================================================================ the market street inside: the market cross, a well, stalls,
# lanterns on posts, a cooking fire and its huddle, the dead laid out, the alms gate barricaded against the thorn
print("street")
random.seed(97)
MCX, MCY = 2.8, 27.5
mcz = H(MCX, MCY)
for k, (s_, h_) in enumerate(((3.6, 0.3), (2.8, 0.3), (2.0, 0.3), (1.2, 0.45))):
    blk("MarketStep", (MCX, MCY, mcz - 0.15 + k * 0.3), (s_, s_, h_ + 0.15), DRESSED, 0.12, bevel=0.03)
mshaft = link_obj("MarketShaft", cube_mesh("MSh", 0.42, 0.42, 3.6, DRESSED, cuts=4))
mshaft.location = (MCX, MCY, mcz + 1.3)
mshaft.rotation_euler.z = 0.12 + math.pi / 4
blk("MarketHead", (MCX, MCY, mcz + 4.85), (0.62, 0.62, 0.75), DRESSED, 0.12, bevel=0.06)
blk("MarketHeadCap", (MCX, MCY, mcz + 5.6), (0.8, 0.8, 0.14), DRESSED, 0.12, bevel=0.03)
blk("MarketCrossTop", (MCX, MCY, mcz + 5.74), (0.12, 0.12, 0.7), DRESSED, 0.12)
blk("MarketCrossArm", (MCX, MCY, mcz + 6.1), (0.5, 0.12, 0.12), DRESSED, 0.12)
# proclamations and a votive lantern on the cross
plk = blk("Notice", (MCX - 0.24, MCY - 0.05, mcz + 2.5), (0.02, 0.3, 0.4), CLOTHS["undyed"], 0.12)

# a well-head with a windlass
WLX, WLY = -4.2, 33.0
wlz = H(WLX, WLY)
_last = prim("cylinder", vertices=28, radius=0.95, depth=0.9, location=(WLX, WLY, wlz + 0.4))
wl = _last
wl.data.materials.append(WALLSTONE)
_last = prim("cylinder", vertices=28, radius=0.7, depth=0.05, location=(WLX, WLY, wlz + 0.8))
_last.data.materials.append(DARKGLASS)
for s in (-1, 1):
    tube("WellPost", [Vector((WLX + s * 0.9, WLY, wlz + 0.5)), Vector((WLX + s * 0.9, WLY, wlz + 2.0))], 0.07, OAK, segs=6)
tube("Windlass", [Vector((WLX - 1.0, WLY, wlz + 1.8)), Vector((WLX + 1.0, WLY, wlz + 1.8))], 0.08, OAK, segs=8, taper=0)
tube("WellRope", [Vector((WLX, WLY, wlz + 1.75)), Vector((WLX, WLY, wlz + 1.0))], 0.012, ROPE, segs=4)
barrel("WellBucket", (WLX + 0.35, WLY - 1.1, wlz + 0.22), (0, 0, 0.3), 0.5)

AWNING = [CLOTHS["woad"], CLOTHS["undyed"], CLOTHS["saffron"], CLOTHS["madder"], CLOTHS["lichen"], CLOTHS["undyed"]]
GOODS = [simple_mat("Apples", (0.25, 0.07, 0.03, 1), 0.4, bump=0.1, bscale=20, var=0.5),
         simple_mat("Onions", (0.35, 0.2, 0.07, 1), 0.45, bump=0.1, bscale=20, var=0.4),
         simple_mat("Cabbage", (0.08, 0.12, 0.05, 1), 0.5, bump=0.4, bscale=30, var=0.4),
         simple_mat("Fish", (0.2, 0.21, 0.22, 1), 0.25, bump=0.1, bscale=40, var=0.3),
         simple_mat("Fleece", (0.3, 0.27, 0.2, 1), 0.95, bump=0.8, bscale=60, var=0.4)]
BASKET = wood("Wicker", (0.07, 0.05, 0.03, 1), (0.22, 0.16, 0.09, 1), scale=(30.0, 30.0, 30.0))


def stall(cx, cy, rz, cloth, seed):
    rng = random.Random(seed)
    e = bpy.data.objects.new("Stall", None)
    COL.objects.link(e)
    e.location = (cx, cy, H(cx, cy))
    e.rotation_euler.z = rz
    for (x_, y_) in ((-1.2, -0.6), (1.2, -0.6), (-1.2, 0.6), (1.2, 0.6)):
        tube("StallPost", [Vector((x_, y_, -0.1)), Vector((x_, y_, 2.2 if y_ > 0 else 1.9))], 0.05, OAK, segs=6, parent=e, taper=0)
    blk("Trestle", (0, -0.2, 0.75), (2.4, 0.9, 0.06), OAK, 0, e, bevel=0.01)
    for x_ in (-0.9, 0.9):
        blk("TrestleLeg", (x_, -0.2, 0.0), (0.08, 0.7, 0.75), OAK, 0, e)
    # the awning: a cloth sagging between the posts, its front edge hanging
    av, af = [], []
    for j in range(7):
        for i in range(13):
            u, v = -1.35 + 2.7 * i / 12, -0.85 + 1.7 * j / 6
            z = 2.2 - (0.6 - v) * 0.18 - 0.12 * math.sin(math.pi * (i / 12)) * math.sin(math.pi * j / 6) + 0.02 * nz(u, v, 3, seed)
            av.append((u, v, z))
    for j in range(6):
        for i in range(12):
            a = j * 13 + i
            af.append((a, a + 1, a + 14, a + 13))
    aw = mesh_obj("Awning", av, af, cloth, parent=e)
    aw.modifiers.new("S", "SOLIDIFY").thickness = 0.01
    for i in range(13):  # the hanging front valance
        u = -1.35 + 2.7 * i / 12
    mesh_obj("Valance", [(-1.35, -0.85, 1.92), (1.35, -0.85, 1.92), (1.35, -0.88, 1.55), (-1.35, -0.88, 1.6)], [(0, 1, 2, 3)], cloth, parent=e)
    # goods: baskets heaped with produce
    for k in range(rng.randint(3, 5)):
        bx = -0.9 + k * 0.5
        _last = prim("cylinder", vertices=16, radius=0.2, depth=0.16, location=(bx, -0.25, 0.86))
        bk = _last
        bk.parent = e
        bk.data.materials.append(BASKET)
        g = rng.choice(GOODS)
        for q in range(14):
            _last = prim("uv_sphere", segments=8, ring_count=5, radius=rng.uniform(0.035, 0.05),
                                                 location=(bx + rng.uniform(-0.13, 0.13), -0.25 + rng.uniform(-0.13, 0.13), 0.96 + rng.uniform(0, 0.06)))
            gg = _last
            gg.parent = e
            gg.data.materials.append(g)
    for k in range(2):
        sack(f"StallSack{seed}{k}", Vector((cx + rng.uniform(-1.4, 1.4), cy + rng.uniform(0.3, 0.9), H(cx, cy) + 0.2)), (0.5, 0.4, 0.55))
    return e


for k, (x_, y_, a_) in enumerate(((-9.5, 22.5, -math.pi / 2), (-9.8, 27.0, -math.pi / 2 + 0.1), (9.6, 33.5, math.pi / 2 - 0.15),
                                   (-8.8, 37.0, -math.pi / 2 - 0.2), (8.4, 20.5, math.pi / 2), (7.0, 37.5, math.pi / 2 + 0.3))):
    stall(x_, y_, a_, AWNING[k], 500 + k)


HORNLAMP = emissive("HornLamp", (1.0, 0.5, 0.2, 1), 1.6)


def lantern_post(p, h=2.6, lit=True):
    z = H(p.x, p.y)
    tube("LanternPost", [Vector((p.x, p.y, z - 0.3)), Vector((p.x, p.y, z + h))], 0.07, OAK, segs=6, taper=0.1)
    tube("LanternArm", [Vector((p.x, p.y, z + h - 0.15)), Vector((p.x + 0.6, p.y, z + h - 0.1))], 0.04, OAK, segs=5, taper=0)
    lp = Vector((p.x + 0.55, p.y, z + h - 0.55))
    blk("LanternBody", lp, (0.22, 0.22, 0.32), HORNLAMP if lit else DARKGLASS, base=False)
    for (dx, dy) in ((-0.115, -0.115), (0.115, -0.115), (0.115, 0.115), (-0.115, 0.115)):
        blk("LanternFrame", lp + Vector((dx, dy, 0)), (0.03, 0.03, 0.34), IRON, base=False)
    blk("LanternRoof", lp + Vector((0, 0, 0.2)), (0.28, 0.28, 0.08), IRON, base=False)
    if lit:
        lt = bpy.data.lights.new("Lantern", "POINT")
        lt.energy = 55
        lt.color = (1.0, 0.52, 0.22)
        lt.shadow_soft_size = 0.12
        link_obj("Lantern", lt).location = lp - Vector((0, 0, 0.2))


for (x_, y_, lit) in ((-4.0, 6.5, True), (4.0, 12.0, True), (-4.2, 17.0, True), (-12.5, 31.0, True), (12.0, 26.0, True),
                      (4.3, 41.0, False), (-4.4, 42.5, True), (1.5, 20.5, True)):
    lantern_post(Vector((x_, y_, 0)), lit=lit)

# the cooking fire in the market place, refugees from the wood around it under a lean-to of hides
FX, FY = -7.6, 30.0
fz = H(FX, FY)
for k in range(10):
    a = k / 10 * 2 * math.pi
    place_s = 0.18
    _last = prim("ico_sphere", subdivisions=2, radius=0.16, location=(FX + 0.55 * math.cos(a), FY + 0.55 * math.sin(a), fz + 0.06))
    _last.data.materials.append(WALLSTONE)
for k in range(6):
    _last = prim("cone", vertices=8, radius1=random.uniform(0.08, 0.16), depth=random.uniform(0.3, 0.7),
                                    location=(FX + random.uniform(-0.15, 0.15), FY + random.uniform(-0.15, 0.15), fz + 0.3))
    _last.data.materials.append(FLAME)
for k in range(5):
    a = random.uniform(0, 6.28)
    tube("FireLog", [Vector((FX + 0.5 * math.cos(a), FY + 0.5 * math.sin(a), fz + 0.05)), Vector((FX, FY, fz + 0.2))], 0.05, CHAR, segs=6)
tube("Tripod", [Vector((FX - 0.7, FY - 0.5, fz)), Vector((FX, FY, fz + 1.5)), Vector((FX + 0.7, FY - 0.4, fz))], 0.03, OAK, segs=5, taper=0)
tube("Tripod2", [Vector((FX, FY + 0.8, fz)), Vector((FX, FY, fz + 1.5))], 0.03, OAK, segs=5, taper=0)
_last = prim("uv_sphere", segments=16, ring_count=8, radius=0.25, location=(FX, FY, fz + 0.65))
pot = _last
pot.scale.z = 0.8
pot.data.materials.append(IRON)
fl_ = bpy.data.lights.new("CookFire", "POINT")
fl_.energy = 420
fl_.color = (1.0, 0.45, 0.15)
fl_.shadow_soft_size = 0.4
link_obj("CookFire", fl_).location = (FX, FY, fz + 0.6)
HIDE = simple_mat("Hide", (0.12, 0.08, 0.05, 1), 0.7, bump=0.5, bscale=20, var=0.5)
lv = [(-10.8, 27.2, fz + 2.2), (-10.8, 31.8, fz + 2.2), (-8.6, 31.8, fz + 0.0), (-8.6, 27.2, fz + 0.0)]
mesh_obj("LeanTo", lv, [(0, 1, 2, 3)], HIDE).modifiers.new("S", "SOLIDIFY").thickness = 0.02
for y_ in (27.2, 29.5, 31.8):
    tube("LeanPole", [Vector((-8.4, y_, fz - 0.1)), Vector((-10.9, y_, fz + 2.35))], 0.04, OAK, segs=5, taper=0)
for (dx, dy, rz, cl, sit) in ((0.9, 0.4, math.pi + 0.3, "woad", True), (-0.8, 0.7, -0.6, "brown", True), (0.3, -1.0, math.pi / 2, "grey", False),
                              (-1.1, -0.5, 0.3, "lichen", True), (1.4, -0.6, 2.4, "madder", False)):
    figure(Vector((FX + dx, FY + dy, fz)), math.atan2(-dy, -dx) + random.uniform(-0.3, 0.3), cl, sit=sit, h=1.66)
# a child and a dog-sized shape by the well: just a smaller figure
figure(Vector((WLX + 1.2, WLY - 0.6, wlz)), -2.2, "undyed", h=1.1, hood=False)
figure(Vector((-2.0, 15.0, H(-2.0, 15.0))), 1.2, "woad")
figure(Vector((3.2, 23.5, H(3.2, 23.5))), 2.9, "saffron", hood=False, leine=False)
figure(Vector((5.0, 31.2, H(5.0, 31.2))), -2.4, "grey")

# the dead laid out by the burnt house on boards, wrapped in sackcloth, one candle
DX_, DY_ = 6.2, 24.5
for k in range(3):
    y_ = DY_ + k * 0.75
    blk("Bier", (DX_, y_, H(DX_, y_) + 0.02), (1.9, 0.6, 0.05), OAK, 0, bevel=0.01)
    tube("Shroud", [Vector((DX_ - 0.85, y_, H(DX_, y_) + 0.17)), Vector((DX_, y_, H(DX_, y_) + 0.2)), Vector((DX_ + 0.85, y_, H(DX_, y_) + 0.15))],
         0.17, SACKCLOTH, segs=10, taper=0.3, rough=0.25)
blk("DeadCandle", (DX_ - 1.2, DY_ + 0.7, H(DX_, DY_) + 0.0), (0.06, 0.06, 0.2), DRESSED)
_last = prim("cone", vertices=6, radius1=0.02, depth=0.06, location=(DX_ - 1.2, DY_ + 0.7, H(DX_, DY_) + 0.23))
_last.data.materials.append(CANDLE)

# washing strung across a side lane: undyed linen, a saffron léine, a woad brat
for (a_, b_) in (((-13.5, 12.0, 4.0), (-13.8, 18.0, 4.2)), ((13.2, 9.0, 4.3), (13.6, 15.5, 4.1))):
    A = Vector((a_[0], a_[1], H(a_[0], a_[1]) + a_[2]))
    B = Vector((b_[0], b_[1], H(b_[0], b_[1]) + b_[2]))
    pts = catenary(A, B, 0.6)
    curve_obj("Line", pts, 0.008, ROPE)
    for k in range(5):
        t = 0.15 + k * 0.17
        p = pts[int(t * (len(pts) - 1))]
        w_ = random.uniform(0.4, 0.8)
        hh = random.uniform(0.5, 0.9)
        cl = random.choice([CLOTHS["undyed"], CLOTHS["saffron"], CLOTHS["woad"], CLOTHS["undyed"], CLOTHS["grey"]])
        mesh_obj("Washing", [(p.x - 0.02, p.y - w_ / 2, p.z), (p.x - 0.02, p.y + w_ / 2, p.z), (p.x + 0.05, p.y + w_ / 2, p.z - hh), (p.x + 0.02, p.y - w_ / 2, p.z - hh * 0.9)],
                 [(0, 1, 2, 3)], cl)

# street litter: barrels, crates, a handcart, a pile of turves, hurdles
for k in range(64):
    side = random.choice((-1, 1))
    y_ = random.uniform(6, 43)
    x_ = side * (street_half(y_) - random.uniform(0.3, 1.0))
    r_ = random.random()
    if r_ < 0.45:
        barrel("StreetBarrel", (x_, y_, H(x_, y_) + 0.43), (0, 0, random.uniform(0, 6)), random.uniform(0.85, 1.05))
    elif r_ < 0.75:
        crate("StreetCrate", (x_, y_, H(x_, y_) + 0.22), (0, 0, random.uniform(0, 6)))
    else:
        sack(f"StreetSack{k}", Vector((x_, y_, H(x_, y_) + 0.2)), (0.55, 0.42, 0.5))
TURF = simple_mat("Turf", (0.07, 0.045, 0.025, 1), 0.95, bump=0.6, bscale=20, var=0.6)
for k in range(30):  # a stack of turf for the fires
    blk("Turf", (-6.8 + (k % 6) * 0.3 + random.uniform(-0.03, 0.03), 13.5 + (k // 12) * 0.32, H(-6.8, 13.5) + 0.1 + ((k // 6) % 2) * 0.14), (0.28, 0.14, 0.13), TURF, random.uniform(-0.2, 0.2))
for k in range(4):  # wattle hurdles leaned on a wall
    hx, hy = 13.0 + k * 0.1, 15.5 + k * 1.3
    o = blk("Hurdle", (hx, hy, H(hx, hy)), (0.08, 1.2, 1.1), BASKET, 0.0)
    o.rotation_euler = (0.0, -0.25, 0.0)

# ---------------------------------------------------------------- the barricade before the alms gate: carts on their sides, barrels of stone,
# stakes, the thorn already over it. Something gaunt watches from the alms window.
BY = PY - 4.0
for (x_, a_) in ((-2.6, 0.15), (2.4, -0.2)):
    e = bpy.data.objects.new("BarricadeCart", None)
    COL.objects.link(e)
    e.location = (x_, BY, H(x_, BY) + 0.65)
    e.rotation_euler = (math.radians(80), 0, a_)
    for k in range(8):
        blk("CartBedB", (-1.0 + k * 0.27, 0, 0), (0.25, 1.4, 0.05), OAK, 0, e, bevel=0.01)
    _last = prim("cylinder", vertices=24, radius=0.6, depth=0.08, location=(x_ + 0.3, BY - 0.3, H(x_, BY) + 1.3), rotation=(0, math.pi / 2, a_))
    _last.data.materials.append(OAK)
for k in range(9):
    x_ = -4.2 + k * 1.05
    barrel("BarricadeBarrel", (x_, BY - 1.1 + random.uniform(-0.2, 0.2), H(x_, BY) + 0.43), (0, 0, random.uniform(0, 6)), 1.0)
for k in range(16):
    x_ = -4.5 + k * 0.6
    p = Vector((x_, BY - 1.9, H(x_, BY - 1.9)))
    tube("BarricadeStake", [p - Vector((0, -0.4, 0.3)), p + Vector((random.uniform(-0.1, 0.1), -0.9, 1.4))], 0.05, STAKE, segs=6, taper=0.95)
for k in range(10):
    sack(f"EarthSack{k}", Vector((random.uniform(-4, 4), BY - 0.5 + random.uniform(-0.3, 0.3), H(0, BY) + 0.8 + random.uniform(0, 0.4))), (0.55, 0.42, 0.45))
for s in (-1, 1):  # two green points in the dark of the alms window: a Fear Gorta, waiting for the bowl to be filled
    _last = prim("uv_sphere", segments=8, ring_count=4, radius=0.022, location=(2.1 + s * 0.06, PY - 1.96, az + 1.38))
    _last.data.materials.append(HOSTILE)

# more life in the street: a handcart of turf being unloaded, people about their business, crows on the cross and the ridges
HX, HY = -2.6, 19.0
hcz = H(HX, HY)
hc = bpy.data.objects.new("Handcart", None)
COL.objects.link(hc)
hc.location = (HX, HY, hcz + 0.62)
hc.rotation_euler = (0.0, 0.12, 1.25)
for k in range(6):
    blk("HCBed", (-0.6 + k * 0.24, 0, 0), (0.22, 1.0, 0.04), OAK, 0, hc, bevel=0.01)
for s in (-1, 1):
    blk("HCSide", (0, s * 0.5, 0.18), (1.5, 0.04, 0.32), OAK, 0, hc, bevel=0.01)
    tube("HCHandle", [Vector((0.75, s * 0.42, 0.05)), Vector((1.9, s * 0.4, -0.35))], 0.03, OAK, segs=5, parent=hc, taper=0)
    _last = prim("cylinder", vertices=20, radius=0.5, depth=0.06, location=(HX + s * 0.48 * math.cos(1.25 + math.pi / 2), HY + s * 0.48 * math.sin(1.25 + math.pi / 2), hcz + 0.48),
                 rotation=(math.pi / 2, 0, 1.25))
    _last.data.materials.append(OAK)
for k in range(14):
    blk("CartTurf", (HX + random.uniform(-0.4, 0.4), HY + random.uniform(-0.5, 0.5), hcz + 0.68 + random.uniform(0, 0.25)), (0.28, 0.14, 0.13), TURF, random.uniform(0, 3))
figure(Vector((HX + 1.0, HY - 0.6, hcz)), 2.6, "brown", hood=False, lean=0.25)
figure(Vector((1.8, 35.5, H(1.8, 35.5))), -1.9, "woad", hood=True)
figure(Vector((-1.2, 39.0, H(-1.2, 39.0))), 1.4, "grey", spear=True)
figure(Vector((0.8, 39.4, H(0.8, 39.4))), 1.7, "brown", spear=True)
figure(Vector((-5.8, 24.0, H(-5.8, 24.0))), -0.4, "madder", hood=False)
crow(Vector((MCX, MCY, mcz + 6.15)), 0.4)
for (cx, cy, ang, L, D, wh, e) in HOUSES[:30:4]:
    top = e.location.z + wh + D / 2 * 1.1 + 0.5
    crow(Vector((cx + random.uniform(-1, 1), cy, top)), random.uniform(0, 6))


# ================================================================ the thorn: wrist-thick black briar pouring out of the abbey precinct, over its wall
# and down into the market; out of Doirewood across the pasture and up the town wall. Side shoots, leaves, violet blooms.
print("thorn")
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
                bmesh.ops.create_icosphere(bm, subdivisions=1, radius=rr * 2.4, matrix=Matrix.Translation(q + out * rr * 2.0))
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


def thorn(pts, r, seed, shoots=0.35, blooms=0.004):
    rng = random.Random(seed)
    thorn_cable(pts, r, thorn_every=max(0.05, r * 1.6), blooms=blooms, seed=seed)
    for i in range(2, len(pts) - 2):
        if rng.random() < shoots:
            d = (pts[i + 1] - pts[i - 1]).normalized()
            side = d.cross(Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1)))).normalized()
            q = [pts[i]]
            cur = pts[i].copy()
            dd = (d * 0.4 + side).normalized()
            for k in range(rng.randint(3, 7)):
                dd = (dd + Vector((rng.gauss(0, 0.4), rng.gauss(0, 0.4), rng.gauss(-0.1, 0.3)))).normalized()
                cur = cur + dd * r * rng.uniform(3, 6)
                q.append(cur.copy())
            thorn_cable(q, r * 0.45, thorn_every=max(0.04, r), blooms=blooms * 1.5, seed=seed * 31 + i)
    # leaves along it: dark wine-green bramble leaves in threes
    bm = bmesh.new()
    for i in range(1, len(pts)):
        if rng.random() < 0.6:
            p = pts[i].lerp(pts[i - 1], rng.random())
            for k in range(3):
                d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0.2, 0.6))).normalized()
                bm_quad_leaf(bm, p, d, Vector((0, 0, 1)), r * 1.8, r * 2.6, 0, curl=0.15)
    me = finish("ThornLeaves", bm, [BRAMBLELEAF])
    link_obj("ThornLeaves", me)


def path(points, step, seed, wob=0.35):
    """A wandering polyline through control points."""
    out = []
    for a, b2 in zip(points, points[1:]):
        n_ = max(2, int((b2 - a).length / step))
        for k in range(n_):
            t = k / n_
            p = a.lerp(b2, t)
            p += Vector((noise.noise(p * 0.6 + Vector((seed, 0, 0))), noise.noise(p * 0.6 + Vector((0, seed, 0))), 0.5 * noise.noise(p * 0.6 + Vector((0, 0, seed))))) * wob
            out.append(p)
    out.append(points[-1])
    return out


random.seed(131)
# out of the abbey: over the precinct wall either side of the alms gate, down into the market
for k in range(36):
    x0 = random.uniform(-18, 18)
    top = Vector((x0 + random.uniform(-1, 1), PY + 0.5, az + 4.5 + random.uniform(0.0, 0.6)))
    if abs(top.x) < 3.8:
        top.z = az + 8.2 + random.uniform(0, 0.8)  # over the gate's battlements
    start = Vector((x0 + random.uniform(-3, 3), PY + random.uniform(5, 14), az + 1.0))
    fall = Vector((top.x + random.uniform(-1.5, 1.5), PY - random.uniform(0.6, 1.5), H(top.x, PY - 1.5) + random.uniform(0.0, 1.2)))
    reach = random.uniform(1.0, 6.0) * (1.0 if abs(x0) > 3.5 else 0.5)
    end = Vector((fall.x + random.uniform(-3, 3), PY - 2.0 - reach, 0))
    end.z = H(end.x, end.y) + 0.15
    thorn(path([start, top, fall, end], 0.3, k, wob=0.3), random.uniform(0.09, 0.2), 1000 + k, blooms=0.008)
# great briar arches standing over the precinct wall, black against the sky, bundles of three or four canes twisted together
random.seed(137)
for k in range(16):
    x0 = random.uniform(-20, 20)
    apex = Vector((x0 + random.uniform(-2, 2), PY + random.uniform(-0.5, 2.0), az + random.uniform(6.5, 11.0)))
    start = Vector((x0 + random.uniform(-4, 4), PY + random.uniform(6, 14), az - 0.5))
    land = Vector((x0 + random.uniform(-3, 3), PY - random.uniform(2.5, 6.5), 0))
    land.z = H(land.x, land.y) + 0.1
    spine = []
    for i in range(41):
        t = i / 40
        p = (1 - t) ** 2 * start + 2 * (1 - t) * t * (apex + Vector((0, 0, 3.0))) + t * t * land
        spine.append(p)
    for c in range(random.randint(3, 4)):
        ph = c / 4 * 2 * math.pi
        rr = random.uniform(0.12, 0.22)
        pts = [q + Vector((math.cos(ph + i * 0.35) * rr, 0.0, math.sin(ph + i * 0.35) * rr)) + Vector((noise.noise(q * 0.8 + Vector((c, k, 0))) * 0.25, 0, 0)) for i, q in enumerate(spine)]
        thorn(pts, random.uniform(0.06, 0.11), 2000 + k * 10 + c, shoots=0.3, blooms=0.009)
for (x_, y_, z_, e_) in ((-8.0, PY + 1.0, az + 7.0, 160), (7.0, PY + 0.5, az + 6.0, 140), (0.0, PY - 2.5, az + 2.0, 60), (-14.0, AY - 6.5, abz + 6.0, 220), (8.0, AY - 6.0, abz + 7.0, 200)):
    vl = bpy.data.lights.new("ThornGlow", "POINT")
    vl.energy = e_
    vl.color = (0.5, 0.2, 0.95)
    vl.shadow_soft_size = 2.0
    link_obj("ThornGlow", vl).location = (x_, y_, z_)
# climbing the church, the tower and the claustral roofs
for k in range(26):
    x0 = random.uniform(-26, 16)
    y0 = AY - 5.2 if x0 < -2 or x0 > 6 else AY - 11.0
    pts = path([Vector((x0, y0 - 0.3, abz)), Vector((x0 + random.uniform(-2, 2), y0 - 0.4, abz + random.uniform(4, 10))),
                Vector((x0 + random.uniform(-3, 3), y0 + random.uniform(0, 3), abz + random.uniform(9, 14)))], 0.4, 50 + k, 0.4)
    thorn(pts, random.uniform(0.1, 0.18), 1100 + k, shoots=0.25, blooms=0.008)
for k in range(6):
    a0 = random.uniform(0, 6.28)
    pts = [Vector((TX + 2.9 * math.cos(a0 + t * 0.35), TY + 2.9 * math.sin(a0 + t * 0.35), abz + t * 0.9)) for t in range(int(random.uniform(12, 26)))]
    thorn(pts, 0.07, 1200 + k, shoots=0.2)
# the houses nearest the precinct are already going under
for (cx, cy, ang, L, D, wh, e) in HOUSES:
    if PY - 12 < cy < PY and abs(cx) < 40 and random.random() < 0.6:
        for k in range(2):
            a = Vector((cx + random.uniform(-L / 2, L / 2), cy + D / 2 + 0.5, e.location.z))
            b2 = Vector((cx + random.uniform(-L / 2, L / 2), cy, e.location.z + wh + 2.5))
            thorn(path([a, a + Vector((0, 0, wh * 0.6)), b2], 0.35, int(cx * 10 + k), 0.3), 0.05, int(abs(cx) * 100 + cy + k), shoots=0.2)
# out of Doirewood across the pasture to the ditch, and up the face of the town wall
for k in range(18):
    side = random.choice((-1, 1))
    x0 = side * random.uniform(9, 40)
    y0 = random.uniform(-40, -22)
    wx = x0 * random.uniform(0.4, 0.9)
    wy = wall_y(wx)
    ow = wall_out(wx)
    pts = path([Vector((x0, y0, H(x0, y0) + 0.2)), Vector((wx + random.uniform(-3, 3), wy - 9.5, H(wx, wy - 9.5) + 0.3)),
                Vector((wx, wy - 6.2, H(wx, wy - 6.2) + 0.5)), Vector((wx + ow.x * 1.35, wy + ow.y * 1.35, WZ0 + 0.3)),
                Vector((wx + random.uniform(-2, 2) + ow.x * 1.15, wall_y(wx) + ow.y * 1.15, WZ0 + random.uniform(2.5, 6.0)))], 0.35, 300 + k, 0.35)
    for p in pts:  # keep it off the road
        if p.y < -2 and abs(p.x - road_x(p.y)) < road_w(p.y) + 0.6:
            p.x = road_x(p.y) + math.copysign(road_w(p.y) + 0.7, p.x - road_x(p.y))
            p.z = H(p.x, p.y) + 0.15
    thorn(pts, random.uniform(0.04, 0.07), 1300 + k)
# up the gate tower's flank
for k in range(3):
    s = random.choice((-1, 1))
    pts = path([Vector((GX + s * (GW / 2 + 0.1), GY - GD / 2 - 0.3, gz - 0.5)), Vector((GX + s * (GW / 2 - 0.8), GY - GD / 2 - 0.12, gz + random.uniform(3, 6)))], 0.3, 700 + k, 0.25)
    thorn(pts, 0.04, 1400 + k)


# ================================================================ Doirewood's edge below the town: crooked mossy oaks, holly, the wood we came out of
print("trees")
OAKS = [grow_tree(100 + k, random.uniform(2.6, 3.8), random.uniform(0.36, 0.52), 1, 4, 40, leaf_size=(0.08, 0.13), ivy=random.choice((0, 0.6, 1.0)))
        for k in range(5)]
HOLLIES = [grow_tree(300 + k, random.uniform(1.4, 2.4), random.uniform(0.06, 0.1), 1, 3, 26, leaf_size=(0.05, 0.075),
                     crook=0.3, flat=0.1, ferns=False, holly=True) for k in range(3)]


def place(name, me, loc, rot_z, s, tilt=0.0):
    o = link_obj(name, me)
    o.location = loc
    o.rotation_euler = (random.uniform(-tilt, tilt), random.uniform(-tilt, tilt), rot_z)
    o.scale = (s, s, s)
    return o


random.seed(141)
TREES = []
tries = 0
while len(TREES) < 900 and tries < 40000:
    tries += 1
    y = random.uniform(-300, -16)
    x = random.uniform(-200, 200)
    edge = -26 - 10 * fbm(x, 0, 0.03, 9.0) - 0.004 * x * x * 0.0  # the wood's edge wanders
    if y > edge + 6 * smooth(10, 40, abs(x - road_x(y))):
        continue
    if abs(x - road_x(y)) < road_w(y) + 2.5 + 8 * smooth(-60, -30, y):
        continue
    if any((x - tx) ** 2 + (y - ty) ** 2 < 13 for (tx, ty) in TREES[-200:]):
        continue
    TREES.append((x, y))
    place("Oak", random.choice(OAKS), (x, y, H(x, y)), random.uniform(0, 6.28), random.uniform(0.9, 1.4), 0.08)
# two old giants framing the road where it leaves the trees
place("OakGiant", OAKS[0], (-12.5, -37.5, H(-12.5, -37.5)), 0.6, 1.8, 0.0)
place("OakGiant", OAKS[2], (18.0, -40.0, H(18.0, -40.0)), 2.4, 1.7, 0.0)
for k in range(120):
    y = random.uniform(-120, -18)
    x = random.uniform(-70, 70)
    if abs(x - road_x(y)) < road_w(y) + 1.2:
        continue
    if y > -24 and abs(x) < 14:
        continue
    place("Holly", random.choice(HOLLIES), (x, y, H(x, y)), random.uniform(0, 6.28), random.uniform(0.9, 1.5), 0.1)
# a lone hawthorn by the well and an old ash over the market
place("MarketThorn", grow_tree(999, 1.7, 0.11, 1, 4, 0, ferns=False, crook=0.85, flat=0.6), (WLX - 2.2, WLY + 1.5, H(WLX - 2.2, WLY + 1.5)), 0.7, 1.3)
print("trees", len(TREES))

# boulders for the pasture
STONES = []
random.seed(12)
for k in range(8):
    bm = bmesh.new()
    sx_, sy_, sz_ = random.uniform(0.9, 1.3), random.uniform(0.7, 1.0), random.uniform(0.45, 0.8)
    for i in range(26):
        d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized() * random.uniform(0.75, 1.0)
        bm.verts.new((d.x * sx_, d.y * sy_, d.z * sz_))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.08, segments=2, affect="EDGES", clamp_overlap=True)
    STONES.append(finish(f"Boulder{k}", bm, [MOSSY_STONE]))
    for p in STONES[-1].polygons:
        p.use_smooth = True
for k in range(140):
    y = random.uniform(-60, -4)
    x = random.uniform(-40, 40)
    if abs(x - road_x(y)) < road_w(y) + 0.4 or (abs(x) < 3 and y > -12):
        continue
    s = random.uniform(0.12, 0.7) * (1.8 if random.random() < 0.06 else 1.0)
    place("Boulder", random.choice(STONES), (x, y, H(x, y) - s * 0.3), random.uniform(0, 6.28), s, 0.3)
for k in range(220):  # stones in the road and street
    y = random.uniform(-45, 44)
    if -11 < y < 0:
        continue
    x = (road_x(y) + random.uniform(-1, 1) * (road_w(y) + 0.6)) if y < 0 else random.uniform(-1, 1) * street_half(y)
    s = random.uniform(0.05, 0.18)
    place("RoadStone", random.choice(STONES), (x, y, H(x, y) - s * 0.4), random.uniform(0, 6.28), s, 0.4)


# ================================================================ ground cover: instanced clumps over density-weighted emitters
m, n, l = mat("Grass")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeParticleInfo")
rr_ = n.new("ShaderNodeValToRGB")
rr_.color_ramp.elements[0].color = (0.05, 0.075, 0.02, 1)
rr_.color_ramp.elements[1].color = (0.24, 0.19, 0.1, 1)  # winter grass gone to straw
e_ = rr_.color_ramp.elements.new(0.45)
e_.color = (0.09, 0.1, 0.03, 1)
l.new(pi_.outputs["Random"], rr_.inputs[0])
l.new(rr_.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.7
b.inputs["Specular IOR Level"].default_value = 0.3
GRASS = m
RUSHMAT = leaf_mat("Rush", [(0.0, (0.04, 0.055, 0.02, 1)), (1.0, (0.12, 0.11, 0.05, 1))], rough=0.5)
DOCK = leaf_mat("Dock", [(0.0, (0.06, 0.07, 0.02, 1)), (0.6, (0.14, 0.06, 0.03, 1)), (1.0, (0.1, 0.11, 0.03, 1))], rough=0.55)
NETTLE = leaf_mat("Nettle", [(0.0, (0.03, 0.05, 0.015, 1)), (1.0, (0.06, 0.08, 0.02, 1))], rough=0.6)
STRAW = leaf_mat("Straw", [(0.0, (0.2, 0.15, 0.07, 1)), (1.0, (0.33, 0.26, 0.13, 1))], rough=0.8)


def clump_asset(name, kind, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    if kind == "fern":
        for k in range(rng.randint(7, 12)):
            a = k / 10 * 2 * math.pi + rng.uniform(-0.3, 0.3)
            d = Vector((math.cos(a), math.sin(a), rng.uniform(0.9, 1.6))).normalized()
            bm_frond(bm, Vector((0, 0, 0)), d, rng.uniform(0.45, 0.8), 0.12, 0.55, 0, 13)
        mats = [FERNMAT]
    elif kind == "bracken":
        for k in range(rng.randint(4, 7)):
            a = rng.uniform(0, 6.28)
            base = Vector((math.cos(a), math.sin(a), 0)) * rng.uniform(0, 0.35)
            d = Vector((math.cos(a), math.sin(a), rng.uniform(0.4, 1.4))).normalized()
            stem_top = base + Vector((0, 0, rng.uniform(0.4, 0.8)))
            bm_tube(bm, [base, stem_top], [0.006, 0.004], 4, 0)
            bm_frond(bm, stem_top, d, rng.uniform(0.5, 0.9), 0.2, 0.9, 0, 11)
        mats = [BRACKEN]
    elif kind == "bramble":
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
    elif kind == "rush":  # soft rush: a tight fountain of dark stems, brown tips
        for k in range(rng.randint(40, 70)):
            a = rng.uniform(0, 6.28)
            base = Vector((math.cos(a), math.sin(a), 0)) * rng.uniform(0, 0.12)
            d = Vector((math.cos(a) * rng.uniform(0.05, 0.35), math.sin(a) * rng.uniform(0.05, 0.35), 1)).normalized()
            hh = rng.uniform(0.5, 0.95)
            pts = [base + d * hh * t + Vector((d.x, d.y, 0)) * hh * 0.3 * t * t for t in (0, 0.35, 0.7, 1.0)]
            bm_tube(bm, pts, [0.004, 0.0035, 0.003, 0.001], 3, 0)
        mats = [RUSHMAT]
    elif kind == "dock":  # broad docks and nettles that crowd every wall foot where people live
        for k in range(rng.randint(6, 10)):
            a = rng.uniform(0, 6.28)
            d = Vector((math.cos(a), math.sin(a), rng.uniform(0.3, 0.9))).normalized()
            bm_quad_leaf(bm, Vector((0, 0, 0.02)), d, Vector((0, 0, 1)), rng.uniform(0.1, 0.16), rng.uniform(0.3, 0.45), 0, curl=0.2)
        for k in range(rng.randint(0, 2)):  # a rusty seed spike
            top = Vector((rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), rng.uniform(0.6, 1.0)))
            bm_tube(bm, [Vector((0, 0, 0)), top], [0.006, 0.003], 4, 1)
            for q in range(12):
                bm_quad_leaf(bm, top * rng.uniform(0.5, 1.0), Vector((rng.gauss(0, 1), rng.gauss(0, 1), 0.3)).normalized(), Vector((0, 0, 1)), 0.03, 0.05, 1)
        mats = [DOCK, BRACKEN]
    elif kind == "nettle":
        for k in range(rng.randint(5, 9)):
            base = Vector((rng.gauss(0, 0.12), rng.gauss(0, 0.12), 0))
            top = base + Vector((rng.gauss(0, 0.06), rng.gauss(0, 0.06), rng.uniform(0.4, 0.8)))
            bm_tube(bm, [base, top], [0.005, 0.003], 4, 0)
            for i in range(6):
                q = base.lerp(top, (i + 1) / 7)
                for s in (-1, 1):
                    a = i * 1.57
                    bm_quad_leaf(bm, q, Vector((math.cos(a) * s, math.sin(a) * s, -0.2)).normalized(), Vector((0, 0, 1)), 0.035, 0.06, 0, 0.1)
        mats = [NETTLE]
    elif kind == "straw":  # loose straw and rushes trodden into the street
        for k in range(30):
            p = Vector((rng.gauss(0, 0.25), rng.gauss(0, 0.25), 0.01))
            d = Vector((rng.gauss(0, 1), rng.gauss(0, 1), 0.0)).normalized()
            L = rng.uniform(0.08, 0.25)
            vs = [bm.verts.new(v) for v in (p, p + d * L, p + d * L + Vector((0, 0, 0.004)), p + Vector((0, 0, 0.004)))]
            bm.faces.new(vs)
        mats = [STRAW]
    me = finish(name, bm, mats)
    o = link_obj(name, me)
    o.location = (0, 0, -60)
    return o


def scatter(name, objs, count, weight, x0, x1, y0, y1, nx=200, ny=200):
    col = bpy.data.collections.new(name + "Set")
    COL.children.link(col)
    for o in objs:
        COL.objects.unlink(o)
        col.objects.link(o)
        o.location = (0, 0, 0)
        o.hide_render = False
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "X"))  # Blender 5.3 hair instances: local Y is up
    dv, df, dw = [], [], []
    for j in range(ny + 1):
        y = y0 + (y1 - y0) * j / ny
        for i in range(nx + 1):
            x = x0 + (x1 - x0) * i / nx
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


def house_clear(x, y, m=0.3):
    for (cx, cy, ang, L, D, wh, e) in HOUSES:
        dx, dy = x - cx, y - cy
        c, s = math.cos(-ang), math.sin(-ang)
        lx, ly = dx * c - dy * s, dx * s + dy * c
        if abs(lx) < L / 2 + m and abs(ly) < D / 2 + m:
            return 0.0
    return 1.0


def outside(x, y):
    return 1 - smooth(-1.5, 0.0, y - wall_y(x))


def off_road(x, y, m=0.3):
    if y < -1:
        return smooth(m, m + 0.8, abs(x - road_x(y)) - road_w(y))
    return smooth(m, m + 0.6, abs(x) - street_half(y)) if y < PY else 1.0


def on_street(x, y):
    return (1 - smooth(-0.5, 0.3, abs(x) - street_half(y))) * smooth(2, 4, y) * (1 - smooth(PY - 3, PY - 1, y))


def wallfoot(x, y):
    d = y - wall_y(x)
    return (1 - smooth(0.0, 1.4, abs(d + 1.7))) + (1 - smooth(0.0, 1.0, abs(d - 1.4)))


print("ground cover")
gx0, gx1, gy0, gy1 = -45, 45, -60, 3
tufts = [grass_clump(f"Grass{k}", 34, 0.12, 0.42, 0.07, 800 + k) for k in range(5)]
scatter("Grass", tufts, 380000, lambda x, y: outside(x, y) * off_road(x, y, 0.0) * (0.55 + 0.45 * smooth(-0.3, 0.3, fbm(x, y, 0.2, 21.0))), gx0, gx1, gy0, gy1, 300, 240)
scatter("Rush", [clump_asset(f"Rush{k}", "rush", 820 + k) for k in range(3)], 9000,
        lambda x, y: outside(x, y) * off_road(x, y, 0.2) * (smooth(0.1, 0.4, fbm(x, y, 0.15, 3.0)) + (1 - smooth(1.0, 3.6, abs(y - wall_y(x) + 6.2)))),
        gx0, gx1, gy0, gy1, 200, 160)
scatter("Bracken", [clump_asset(f"Bracken{k}", "bracken", 500 + k) for k in range(3)], 16000,
        lambda x, y: outside(x, y) * off_road(x, y, 0.8) * smooth(0.05, 0.4, fbm(x, y, 0.08, 9.0)) * (1 - 0.7 * smooth(-30, -10, y)), gx0, gx1, gy0, gy1, 200, 160)
scatter("Bramble", [clump_asset(f"Bramble{k}", "bramble", 600 + k) for k in range(3)], 7000,
        lambda x, y: outside(x, y) * off_road(x, y, 0.5) * (0.4 * smooth(0.2, 0.45, fbm(x, y, 0.2, 13.0)) + 0.8 * wallfoot(x, y)), gx0, gx1, gy0, gy1, 200, 160)
scatter("Fern", [clump_asset(f"Fern{k}", "fern", 400 + k) for k in range(3)], 9000,
        lambda x, y: outside(x, y) * off_road(x, y, 0.5) * smooth(-24, -34, y), gx0, gx1, -80, -15, 160, 120)
docks = [clump_asset(f"Dock{k}", "dock", 840 + k) for k in range(3)] + [clump_asset(f"Nettle{k}", "nettle", 860 + k) for k in range(3)]
scatter("Docks", docks, 26000, lambda x, y: off_road(x, y, 0.1) * house_clear(x, y, 0.05) * (0.15 + wallfoot(x, y) + (1 - house_clear(x, y, 1.0)) * 0.9),
        -34, 34, -14, PY + 2, 220, 260)
scatter("TownGrass", [grass_clump(f"TGrass{k}", 22, 0.08, 0.3, 0.05, 880 + k) for k in range(3)], 90000,
        lambda x, y: (1 - outside(x, y)) * off_road(x, y, 0.2) * house_clear(x, y, 0.0) * (0.4 + 0.6 * smooth(-0.2, 0.3, fbm(x, y, 0.25, 31.0))),
        -34, 34, 0, PY + 1, 220, 220)
scatter("Straw", [clump_asset(f"Straw{k}", "straw", 900 + k) for k in range(3)], 14000,
        lambda x, y: on_street(x, y) * (0.3 + 0.7 * smooth(0.0, 0.4, fbm(x, y, 0.4, 41.0))) + 0.5 * (1 - smooth(road_w(y), road_w(y) + 1.0, abs(x - road_x(y)))) * (y < -11),
        -16, 16, -45, PY, 160, 360)


# ================================================================ ivy and weeds on the masonry: dark ivy mats down the wall faces, grass and
# valerian along the wall-walk and merlon tops
def ivy_patch(seed, w, h):
    rng = random.Random(seed)
    bm = bmesh.new()
    for k in range(int(w * h * 160)):
        u, v = rng.gauss(0, w * 0.3), rng.uniform(0, h)
        if abs(u) > w * 0.5 * (1.1 - 0.6 * (v / h) ** 2):
            continue
        p = Vector((u, -0.02 - rng.uniform(0, 0.12), -v))
        d = Vector((rng.gauss(0, 0.5), -1.0, rng.gauss(-0.6, 0.4))).normalized()
        bm_quad_leaf(bm, p, d, Vector((0, -1, 0)), rng.uniform(0.05, 0.08), rng.uniform(0.06, 0.09), 0, curl=-0.1)
    for k in range(int(w * 3)):  # the woody stems
        u = rng.uniform(-w * 0.35, w * 0.35)
        pts = [Vector((u + 0.15 * math.sin(t * 2 + k), -0.02, -h * t)) for t in [i / 8 for i in range(9)]]
        bm_tube(bm, pts, [0.02] * 9, 4, 1)
    return finish(f"Ivy{seed}", bm, [IVY, OAKBARK])


IVIES = [ivy_patch(1500 + k, random.uniform(1.5, 3.5), random.uniform(2.5, 6.0)) for k in range(5)]
random.seed(151)
for k in range(110):
    x = random.uniform(-70, 70)
    if abs(x) < 5:
        continue
    ow = wall_out(x)
    o = link_obj("Ivy", random.choice(IVIES))
    o.location = (x + ow.x * 0.98, wall_y(x) + ow.y * 0.98, WZ0 + 6.6)
    o.rotation_euler = (0, 0, math.atan2(ow.x, -ow.y))
    s = random.uniform(0.9, 1.8)
    o.scale = (s, 1, s * random.uniform(0.8, 1.2))
for (x_, z_, w_) in ((-GW / 2 + 0.4, gz + GH - 0.4, 1.0), (GW / 2 - 0.6, gz + 8.0, 0.8)):  # down the gate tower's face
    o = link_obj("Ivy", IVIES[1])
    o.location = (GX + x_, GY - GD / 2 - 0.02, z_)
    o.scale = (w_, 1, w_)
for (cx, cy, ang, L, D, wh, e) in HOUSES[::3]:  # up a few gable ends
    o = link_obj("Ivy", random.choice(IVIES), e)
    o.location = (random.uniform(-L / 3, L / 3), -D / 2 - 0.02, wh * random.uniform(0.6, 1.0))
    o.scale = (random.uniform(0.5, 0.9),) * 3
WALLTUFTS = [grass_clump(f"WallTuft{k}", 18, 0.08, 0.3, 0.05, 1600 + k) for k in range(3)]
for o_ in WALLTUFTS:
    o_.hide_render = False
random.seed(161)
for k in range(700):
    x = random.uniform(-70, 70)
    if abs(x) < 4.2:
        continue
    ow = wall_out(x)
    so = random.choice((0.68, 0.68, -0.2, 0.2))
    zt = WZ0 + (6.6 + (0.95 if random.random() < 0.3 else 0.45) if so > 0.5 else 5.9)
    o = link_obj("WallTuft", random.choice(WALLTUFTS).data)
    o.location = (x + ow.x * so + random.uniform(-0.2, 0.2), wall_y(x) + ow.y * so, zt)
    o.rotation_euler.z = random.uniform(0, 6.28)
    o.scale = (random.uniform(0.8, 1.6),) * 3
# the knoll the gate view stands on: a few big lichened boulders, a dropped cart wheel, rushes; planks lose their plastic sheen
for m_ in (OAK, DOORWOOD):
    m_.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.85
random.seed(171)
for (x_, y_, s_) in ((6.2, -23.4, 0.9), (7.0, -22.6, 0.5), (12.6, -21.5, 1.3), (5.3, -24.6, 0.35), (13.8, -23.0, 0.6)):
    place("KnollStone", random.choice(STONES), (x_, y_, H(x_, y_) - s_ * 0.3), random.uniform(0, 6.28), s_, 0.25)
_last = prim("cylinder", vertices=24, radius=0.52, depth=0.07, location=(8.0, -21.8, H(8.0, -21.8) + 0.06), rotation=(0.08, 0.1, 0.4))
_last.data.materials.append(OAK)
for k in range(10):  # its spokes
    a = k / 10 * 2 * math.pi
    tube("Spoke", [Vector((8.0, -21.8, H(8.0, -21.8) + 0.11)), Vector((8.0 + 0.5 * math.cos(a), -21.8 + 0.5 * math.sin(a), H(8.0, -21.8) + 0.11))], 0.022, OAK, segs=5, taper=0)

# ================================================================ graphical ambience (M's rule, 21 Dec): every light has a visible source,
# warm haze round each lamp and fire, embers riding the heat, moths at the lanterns, drips off the eaves, leaves on the wind
amb = random.Random(4471)
WARM_LIGHTS = [o for o in bpy.data.objects if o.type == "LIGHT" and o.name.split(".")[0] in ("Lantern", "CookFire", "Brazier", "PyreEmbers", "GateLantern", "PassageGlow")]


def haze_material(name, color, density):
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    v = n.new("ShaderNodeVolumePrincipled")
    v.inputs["Color"].default_value = color
    v.inputs["Density"].default_value = density
    v.inputs["Anisotropy"].default_value = 0.35
    # fade to nothing at the rim so no sphere edge shows
    tc = n.new("ShaderNodeTexCoord")
    ln = n.new("ShaderNodeVectorMath")
    ln.operation = "LENGTH"
    l.new(tc.outputs["Object"], ln.inputs[0])
    mr = n.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 1.0
    mr.inputs["From Max"].default_value = 0.15
    l.new(ln.outputs["Value"], mr.inputs["Value"])
    mu = n.new("ShaderNodeMath")
    mu.operation = "MULTIPLY"
    mu.inputs[1].default_value = density
    l.new(mr.outputs["Result"], mu.inputs[0])
    l.new(mu.outputs[0], v.inputs["Density"])
    l.new(v.outputs[0], n["Material Output"].inputs["Volume"])
    return m


LAMPHAZE = haze_material("LampHaze", (1.0, 0.85, 0.7, 1), 0.22)
FIREHAZE = haze_material("FireHaze", (1.0, 0.8, 0.65, 1), 0.12)
for o in WARM_LIGHTS:
    big = o.name.split(".")[0] in ("CookFire", "Brazier", "PyreEmbers")
    rad = (1.8 if o.name.startswith("Brazier") else 3.2) if big else 1.4
    hz = prim("uv_sphere", segments=16, ring_count=8, radius=1.0, location=o.location + Vector((0, 0, 0.6 if big else 0.0)))
    hz.scale = (rad, rad, rad * (1.3 if big else 1.0))
    hz.name = "Haze"
    hz.data.materials.append(FIREHAZE if big else LAMPHAZE)
    hz.visible_shadow = False

# embers: one mesh per fire, tiny octahedra drifting up and leeward (the wind comes off the sea, from -x -y)
SPARK = emissive("Spark", (1.0, 0.42, 0.1, 1), 14.0)


def octa(vs, fs, c, s):
    b = len(vs)
    for d in ((s, 0, 0), (-s, 0, 0), (0, s, 0), (0, -s, 0), (0, 0, s * 1.8), (0, 0, -s * 1.8)):
        vs.append((c[0] + d[0], c[1] + d[1], c[2] + d[2]))
    for (i, j, k) in ((0, 2, 4), (2, 1, 4), (1, 3, 4), (3, 0, 4), (2, 0, 5), (1, 2, 5), (3, 1, 5), (0, 3, 5)):
        fs.append((b + i, b + j, b + k))


def embers(src, n_, height, spread):
    vs, fs = [], []
    for k in range(n_):
        t = amb.random() ** 1.6
        z = t * height
        a = amb.uniform(0, 6.28)
        r_ = spread * (0.2 + t * 1.4) * amb.random()
        c = (src.x + r_ * math.cos(a) + z * 0.35, src.y + r_ * math.sin(a) + z * 0.18, src.z + z)
        octa(vs, fs, c, amb.uniform(0.006, 0.014) * (1.0 - 0.5 * t))
    mesh_obj("Embers", vs, fs, SPARK, smooth_shade=False)


for o in WARM_LIGHTS:
    nm = o.name.split(".")[0]
    if nm == "CookFire":
        embers(o.location, 70, 5.5, 0.6)
    elif nm == "Brazier":
        embers(o.location - Vector((0, 0, 0.2)), 60, 4.5, 0.5)
    elif nm == "PyreEmbers":
        embers(o.location, 45, 4.0, 1.4)
    elif nm == "PassageGlow":
        embers(o.location, 14, 1.2, 0.08)

# moths at the lit lanterns, pale wings that catch the horn light
MOTH = simple_mat("Moth", (0.55, 0.48, 0.38, 1), 0.7)
for o in WARM_LIGHTS:
    if o.name.split(".")[0] not in ("Lantern", "GateLantern"):
        continue
    vs, fs = [], []
    for k in range(amb.randint(5, 9)):
        c = o.location + Vector((amb.uniform(-0.5, 0.5), amb.uniform(-0.5, 0.5), amb.uniform(-0.3, 0.6)))
        a = amb.uniform(0, 6.28)
        w = 0.022
        b = len(vs)
        up = amb.uniform(0.3, 1.0)
        vs += [(c.x, c.y, c.z), (c.x + w * math.cos(a + 1.2), c.y + w * math.sin(a + 1.2), c.z + 0.012 * up),
               (c.x + w * math.cos(a + 1.9), c.y + w * math.sin(a + 1.9), c.z + 0.004),
               (c.x + w * math.cos(a - 1.2), c.y + w * math.sin(a - 1.2), c.z + 0.012 * up),
               (c.x + w * math.cos(a - 1.9), c.y + w * math.sin(a - 1.9), c.z + 0.004)]
        fs += [(b, b + 1, b + 2), (b, b + 4, b + 3)]
    mesh_obj("Moths", vs, fs, MOTH, smooth_shade=False)

# drips off the lantern roofs and the gate arch: stretched water beads
WATERBEAD = simple_mat("WaterBead", (0.8, 0.85, 0.9, 1), 0.02)
WATERBEAD.node_tree.nodes["Principled BSDF"].inputs["Transmission Weight"].default_value = 1.0
WATERBEAD.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.33
drip_src = [o.location + Vector((0.14 * s, 0.14 * t, 0.42)) for o in WARM_LIGHTS if o.name.split(".")[0] == "Lantern" for (s, t) in ((1, 1), (-1, -1))]
drip_src += [Vector((GX + amb.uniform(-1.6, 1.6), GY - 3.9, gz + 4.6)) for _ in range(8)]
for p in drip_src:
    for k in range(amb.randint(1, 3)):
        d = prim("uv_sphere", segments=8, ring_count=6, radius=0.007, location=p - Vector((0, 0, amb.uniform(0.0, 1.8))))
        d.scale.z = amb.uniform(2.5, 5.0)
        d.name = "Drip"
        d.data.materials.append(WATERBEAD)

# leaves on the wind: oak leaves out of Doirewood and a few torn rags of thatch-straw
LEAFFALL = [simple_mat("FallLeaf%d" % i, c, 0.75) for i, c in enumerate(((0.2, 0.1, 0.03, 1), (0.14, 0.09, 0.03, 1), (0.25, 0.15, 0.05, 1), (0.1, 0.08, 0.04, 1)))]
if CAM == "street":
    eye, look = Vector((-1.7, 8.5)), Vector((0.07, 1.0))
else:
    eye, look = Vector((9.6, -25.6)), Vector((-0.33, 1.0))
look.normalize()
buckets = [([], []) for _ in LEAFFALL]
for k in range(240):  # only near the eye, where a leaf reads as a leaf and not a fly against the sky
    d = amb.uniform(1.5, 14.0)
    a = amb.uniform(-0.75, 0.75)
    w = Vector((look.x * math.cos(a) - look.y * math.sin(a), look.x * math.sin(a) + look.y * math.cos(a))) * d + eye
    x_, y_ = w.x, w.y
    z_ = H(x_, y_) + 0.2 + amb.random() ** 2.0 * 3.5
    vs, fs = buckets[amb.randrange(len(LEAFFALL))]
    s = amb.uniform(0.025, 0.05)
    e = Euler((amb.uniform(0, 6.28), amb.uniform(0, 6.28), amb.uniform(0, 6.28)))
    b = len(vs)
    for (u, v) in ((0, -1.0), (0.45, -0.2), (0.0, 1.0), (-0.45, -0.2)):
        q = Vector((u * s, v * s, 0.15 * s * (1 - abs(v)))) 
        q.rotate(e)
        vs.append((x_ + q.x, y_ + q.y, z_ + q.z))
    fs += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
for (vs, fs), m_ in zip(buckets, LEAFFALL):
    mesh_obj("FallingLeaves", vs, fs, m_, smooth_shade=False)

# a visible source for every violet thorn light: clusters of night-blooms opening where the light sits
VBLOOM = emissive("ThornBloomSource", (0.55, 0.25, 1.0, 1), 1.6)
for o in [o for o in bpy.data.objects if o.type == "LIGHT" and o.name.startswith("ThornGlow")]:
    vs, fs = [], []
    for k in range(14):
        c = o.location + Vector((amb.gauss(0, 0.7), amb.gauss(0, 0.5), amb.gauss(0, 0.6)))
        octa(vs, fs, c, amb.uniform(0.012, 0.026))
    mesh_obj("ThornBlooms", vs, fs, VBLOOM, smooth_shade=False)
    o.data.shadow_soft_size = 0.9
print("ambience done", time.time() - T0)


# ================================================================ the Long Dusk sky: a low sun that never clears the murk, torn cloud lit from beneath
world = bpy.data.worlds.new("Dusk")
sc.world = world
world.use_nodes = True
wnn, wll = world.node_tree.nodes, world.node_tree.links
bg = wnn["Background"]
sky = wnn.new("ShaderNodeTexSky")
try:
    sky.sky_type = "MULTIPLE_SCATTERING"
except Exception:
    pass
try:
    sky.sun_elevation = math.radians(2.5)
    sky.sun_rotation = math.radians(250)
    sky.altitude = 200
    sky.air_density = 3.0
    sky.dust_density = 6.0
except Exception:
    pass
skymix = wnn.new("ShaderNodeMix")
skymix.data_type = "RGBA"
skymix.blend_type = "MULTIPLY"
skymix.inputs["Factor"].default_value = 0.7
skymix.inputs["B"].default_value = (0.6, 0.68, 0.85, 1)
wll.new(sky.outputs[0], skymix.inputs["A"])
# clouds: noise projected onto a flat ceiling (direction / z) so they recede in perspective to the horizon
wtc = wnn.new("ShaderNodeTexCoord")
sep = wnn.new("ShaderNodeSeparateXYZ")
wll.new(wtc.outputs["Generated"], sep.inputs[0])
zc = wnn.new("ShaderNodeMath")
zc.operation = "MAXIMUM"
zc.inputs[1].default_value = 0.035
wll.new(sep.outputs["Z"], zc.inputs[0])
proj = wnn.new("ShaderNodeVectorMath")
proj.operation = "DIVIDE"
wll.new(wtc.outputs["Generated"], proj.inputs[0])
cz_ = wnn.new("ShaderNodeCombineXYZ")
for k in "XYZ":
    wll.new(zc.outputs[0], cz_.inputs[k])
wll.new(cz_.outputs[0], proj.inputs[1])
stretch = wnn.new("ShaderNodeMapping")
stretch.inputs["Scale"].default_value = (0.45, 1.2, 1.0)
stretch.inputs["Rotation"].default_value = (0, 0, math.radians(25))
wll.new(proj.outputs[0], stretch.inputs[0])
cn = wnn.new("ShaderNodeTexNoise")
cn.inputs["Scale"].default_value = 0.9
cn.inputs["Detail"].default_value = 9.0
cn.inputs["Roughness"].default_value = 0.62
cn.inputs["Distortion"].default_value = 0.6
wll.new(stretch.outputs[0], cn.inputs["Vector"])
cm = wnn.new("ShaderNodeMapRange")
cm.inputs["From Min"].default_value = 0.42
cm.inputs["From Max"].default_value = 0.68
wll.new(cn.outputs["Fac"], cm.inputs[0])
hz = wnn.new("ShaderNodeMapRange")  # fade clouds into haze at the horizon
hz.inputs["From Min"].default_value = 0.02
hz.inputs["From Max"].default_value = 0.2
wll.new(sep.outputs["Z"], hz.inputs[0])
cmul = wnn.new("ShaderNodeMath")
cmul.operation = "MULTIPLY"
wll.new(cm.outputs[0], cmul.inputs[0])
wll.new(hz.outputs[0], cmul.inputs[1])
# cloud colour: slate-violet, with a dull bruised warmth on the sun side
sx_ = wnn.new("ShaderNodeMapRange")
sx_.inputs["From Min"].default_value = 0.4
sx_.inputs["From Max"].default_value = -0.9
wll.new(sep.outputs["X"], sx_.inputs[0])
ccol = wnn.new("ShaderNodeMix")
ccol.data_type = "RGBA"
ccol.inputs["A"].default_value = (0.06, 0.06, 0.08, 1)
ccol.inputs["B"].default_value = (0.2, 0.13, 0.13, 1)
wll.new(sx_.outputs[0], ccol.inputs["Factor"])
cfin = wnn.new("ShaderNodeMix")
cfin.data_type = "RGBA"
wll.new(cmul.outputs[0], cfin.inputs["Factor"])
wll.new(skymix.outputs["Result"], cfin.inputs["A"])
wll.new(ccol.outputs["Result"], cfin.inputs["B"])
wll.new(cfin.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "0.3"))

# haze: valley mist lying low over the pasture and the ditch, a thin smoke-haze over the town
_last = prim("cube", size=1, location=(0, 40, 10))
fog = _last
fog.scale = (500, 700, 70)
fm, fn2, fl2 = mat("Mist")
fn2.remove(fn2["Principled BSDF"])
fv = fn2.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.75, 0.78, 0.84, 1)
fv.inputs["Anisotropy"].default_value = 0.4
ft = fn2.new("ShaderNodeTexCoord")
fs = fn2.new("ShaderNodeSeparateXYZ")
fl2.new(ft.outputs["Object"], fs.inputs[0])
# object z -0.5..0.5 covers world z -25..45: dense below ~z 6 (the pasture and wood), thin above
fzz = node(fn2, "ShaderNodeMapRange", **{"From Min": -0.33, "From Max": -0.12, "To Min": 0.05, "To Max": 0.012})
fl2.new(fs.outputs["Z"], fzz.inputs[0])
fnz = node(fn2, "ShaderNodeTexNoise", Scale=60.0, Detail=3.0)
fl2.new(ft.outputs["Object"], fnz.inputs["Vector"])
fnm = node(fn2, "ShaderNodeMapRange", **{"From Min": 0.35, "From Max": 0.7, "To Min": 0.3, "To Max": 1.5})
fl2.new(fnz.outputs["Fac"], fnm.inputs[0])
fmul = node(fn2, "ShaderNodeMath")
fmul.operation = "MULTIPLY"
fl2.new(fzz.outputs[0], fmul.inputs[0])
fl2.new(fnm.outputs[0], fmul.inputs[1])
fsc = node(fn2, "ShaderNodeMath")
fsc.operation = "MULTIPLY"
fsc.inputs[1].default_value = float(os.environ.get("FOG", "0.3"))
fl2.new(fmul.outputs[0], fsc.inputs[0])
fl2.new(fsc.outputs[0], fv.inputs["Density"])
fl2.new(fv.outputs[0], fn2["Material Output"].inputs["Volume"])
fl2.new(fn2.new("ShaderNodeBsdfTransparent").outputs[0], fn2["Material Output"].inputs["Surface"])
fog.data.materials.append(fm)
fog.visible_shadow = False

sun = bpy.data.lights.new("LowSun", "SUN")
sun.energy = float(os.environ.get("SUN", "1.4"))
sun.angle = math.radians(3.0)
sun.color = (0.9, 0.86, 0.9)
so_ = link_obj("LowSun", sun)
so_.rotation_euler = Vector((-0.9, -0.38, 0.15)).to_track_quat("Z", "Y").to_euler()  # light travels from the west-south-west, low
fill = bpy.data.lights.new("SkyFill", "SUN")
fill.energy = float(os.environ.get("FILL", "0.7"))
fill.angle = math.radians(60)
fill.color = (0.6, 0.7, 0.95)
link_obj("SkyFill", fill).rotation_euler = Vector((-0.5, -0.8, 0.35)).to_track_quat("Z", "Y").to_euler()

# ================================================================ camera: standalone eye-level illustration, never the game camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
cam.sensor_width = 36
if CAM == "street":
    cx_, cy_ = -1.7, 8.5
    co.location = (cx_, cy_, H(cx_, cy_) + 1.62)
    target = Vector((1.0, 46.0, H_in(0, 46) + 2.6))
    cam.lens = 20
    cam.shift_y = 0.14
else:
    cx_, cy_ = 9.6, -25.6
    co.location = (cx_, cy_, H(cx_, cy_) + 1.65)
    target = Vector((-1.0, 6.0, gz + 3.4))
    cam.lens = 20
    cam.shift_y = 0.09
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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.85"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("RAYPICK"):  # debugging: which object is under a pixel? RAYPICK="u,v" in 0..1 from top-left
    u, v = [float(t) for t in os.environ["RAYPICK"].split(",")]
    for o in bpy.data.objects:
        if o.type == "MESH" and o.data.materials and o.data.materials[0] and o.data.materials[0].name in ("HearthSmoke", "Mist"):
            o.hide_viewport = True
    dg = bpy.context.evaluated_depsgraph_get()
    fr = cam.view_frame(scene=sc)
    tl, tr_, br_, bl_ = fr[3], fr[0], fr[1], fr[2]
    pl = (tl.lerp(tr_, u)).lerp(bl_.lerp(br_, u), v)
    d = (co.matrix_world.to_3x3() @ pl).normalized()
    hit = sc.ray_cast(dg, co.matrix_world.translation, d)
    print("RAYPICK", hit[0], hit[4].name if hit[4] else None, tuple(round(c, 2) for c in hit[1]))
if os.environ.get("NORENDER"):
    print("built", len(bpy.data.objects), "objects")
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
