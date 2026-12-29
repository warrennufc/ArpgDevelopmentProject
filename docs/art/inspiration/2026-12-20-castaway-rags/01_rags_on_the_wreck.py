"""What the sea left: the castaway's rags drying on a galley wreck (hero base outfit reference).
Standalone concept art, photoreal Blender/Cycles. Not a game view, not the game's model pipeline.

Run:
  python 01_rags_on_the_wreck.py -- out.png 40
  python tools/art/inspiration/blender/post.py out.png 01_rags_on_the_wreck.jpg
Env: CAM=wide|low|shoe (02 uses low; shoe is a look-dev close-up), PCT=50 for half-size tests,
     SIMCACHE=dir keeps the cloth results between runs (delete it after changing a garment).
"""
import json, math, os, random, sys
import bpy, bmesh
from mathutils import Vector, noise, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/rags/rags.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 40
CAM = os.environ.get("CAM", "wide")
CACHE = os.environ.get("SIMCACHE", "/tmp/rags_cache")
os.makedirs(CACHE, exist_ok=True)
random.seed(20)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def nz(x, y, s, o=0.0):
    return noise.noise(Vector((x * s, y * s, o)))


def fbm(x, y, s, o=0.0, oct=4):
    t, a, f = 0.0, 1.0, 1.0
    for _ in range(oct):
        t += a * nz(x, y, s * f, o + f)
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


def link_obj(name, mesh):
    o = bpy.data.objects.new(name, mesh)
    sc.collection.objects.link(o)
    return o


# ---------------------------------------------------------------- ground: storm beach running down to the sea
def ground_h(x, y):
    h = 0.25 - 0.045 * y - 0.0015 * max(0.0, y - 8) ** 2
    h += 0.18 * fbm(x, y, 0.08, 1.0) + 0.05 * nz(x, y, 0.5, 3.0)
    # sand banked into the wreck's belly
    d = math.hypot((x - HULL_X) / 5.5, (y - HULL_Y) / 1.2)
    h += 0.2 * (1 - smooth(0.0, 1.0, d))
    return h


HULL_X, HULL_Y = -0.6, 4.35
NX, NY, X0, X1, Y0, Y1 = 260, 300, -16, 16, -4, 34
verts, faces = [], []
for j in range(NY + 1):
    for i in range(NX + 1):
        x = X0 + (X1 - X0) * i / NX
        y = Y0 + (Y1 - Y0) * j / NY
        inner = smooth(0.0, 0.35, min(x - (-2.6), 4.6 - x, y - (-1.2), 3.9 - y))
        verts.append((x, y, ground_h(x, y) - 0.03 * inner))  # sinks under the fine near patch
for j in range(NY):
    for i in range(NX):
        a = j * (NX + 1) + i
        faces.append((a, a + 1, a + NX + 2, a + NX + 1))
me = bpy.data.meshes.new("Beach")
me.from_pydata(verts, [], faces)
for p in me.polygons:
    p.use_smooth = True
beach = link_obj("Beach", me)

# fine sand patch in front of the camera: wind ripples, lumps, and the castaway's bare footprints
PRINTS = []
px, py = 0.25, 2.45
for k in range(9):  # walking away from the shirt toward the camera's right
    d = Vector((0.62, -0.78, 0)).normalized()
    d.rotate(Matrix.Rotation(0.12 * math.sin(k * 0.9), 3, "Z"))
    side = Vector((-d.y, d.x, 0)) * (0.085 if k % 2 else -0.085)
    PRINTS.append((Vector((px, py, 0)) + side, d, k % 2))
    px, py = px + d.x * 0.68, py + d.y * 0.68


def print_depth(x, y):
    dmax = 0.0
    for c, d, right in PRINTS:
        rx, ry = x - c.x, y - c.y
        if rx * rx + ry * ry > 0.05:
            continue
        a = rx * d.x + ry * d.y  # along the foot, + toward toes
        b = rx * -d.y + ry * d.x
        b = -b if right else b
        w = 0.036 + 0.012 * smooth(-0.1, 0.05, a) - 0.008 * smooth(-0.02, 0.06, a) * smooth(0.0, 0.02, b)  # arch on the inside
        e = (a / 0.115) ** 2 + ((b - 0.006 * a / 0.1) / w) ** 2
        dep = 0.0
        if e < 1.0:
            dep = 0.018 * (1 - e) ** 0.4 * (0.8 + 0.4 * smooth(-0.1, -0.06, -a))  # heel and ball press deepest
        for t, (ta, tb, tr) in enumerate(((0.135, -0.018, 0.013), (0.128, 0.006, 0.0095), (0.12, 0.022, 0.009), (0.11, 0.035, 0.008), (0.095, 0.046, 0.007))):
            q = math.hypot(a - ta, b - tb) / tr
            if q < 1:
                dep = max(dep, 0.014 * (1 - q * q) ** 0.5)
        rim = 0.0025 * math.exp(-((math.sqrt(e) - 1.15) / 0.15) ** 2) if e < 2.5 else 0.0
        dmax = max(dmax, dep) - rim * (1 if dep == 0 else 0)
    return dmax


FX0, FX1, FY0, FY1, FH = -2.6, 4.6, -1.2, 3.9, 0.015
PD = []
fnx, fny = int((FX1 - FX0) / FH), int((FY1 - FY0) / FH)
verts, faces = [], []
for j in range(fny + 1):
    for i in range(fnx + 1):
        x, y = FX0 + i * FH, FY0 + j * FH
        edge = smooth(0.0, 0.35, min(x - FX0, FX1 - x, y - FY0, FY1 - y))
        ang = 1.2 + 0.5 * fbm(x, y, 0.3, 24.0)  # ripple crests wander, and only survive in patches
        rip = 0.003 * math.sin((x * math.cos(ang) + y * math.sin(ang)) * 2 * math.pi / (0.07 + 0.02 * nz(x, y, 0.7, 25.0)) + 5.0 * fbm(x, y, 0.8, 21.0))
        rip *= smooth(0.0, 0.45, fbm(x, y, 0.45, 22.0)) * (0.6 + 0.4 * abs(nz(x, y, 3.0, 26.0)))
        lump = 0.004 * fbm(x, y, 9.0, 23.0, 3)
        pd = print_depth(x, y)
        PD.append(max(0.0, pd) / 0.018)
        verts.append((x, y, ground_h(x, y) + 0.002 + edge * (rip + lump - pd)))
for j in range(fny):
    for i in range(fnx):
        a_ = j * (fnx + 1) + i
        faces.append((a_, a_ + 1, a_ + fnx + 2, a_ + fnx + 1))
me = bpy.data.meshes.new("SandNear")
me.from_pydata(verts, [], faces)
for p in me.polygons:
    p.use_smooth = True
sand_near = link_obj("SandNear", me)
pa = me.color_attributes.new("prints", "FLOAT_COLOR", "POINT")
for c, v in zip(pa.data, PD):
    c.color = (v, v, v, 1)

m, n, l = mat("Sand")
b = n["Principled BSDF"]
tc = n.new("ShaderNodeTexCoord")
sep = n.new("ShaderNodeSeparateXYZ")
l.new(tc.outputs["Object"], sep.inputs[0])
wetness = node(n, "ShaderNodeMapRange", **{"From Min": 6.0, "From Max": 12.0})  # wetter toward the sea
l.new(sep.outputs["Y"], wetness.inputs[0])
nzs = node(n, "ShaderNodeTexNoise", Scale=1.3, Detail=6.0)
l.new(tc.outputs["Object"], nzs.inputs["Vector"])
wmix = node(n, "ShaderNodeMath")
wmix.operation = "ADD"
l.new(wetness.outputs[0], wmix.inputs[0])
wofs = node(n, "ShaderNodeMath")
wofs.operation = "MULTIPLY_ADD"
wofs.inputs[1].default_value = 0.6
wofs.inputs[2].default_value = -0.3
l.new(nzs.outputs["Fac"], wofs.inputs[0])
l.new(wofs.outputs[0], wmix.inputs[1])
pat = n.new("ShaderNodeAttribute")
pat.attribute_name = "prints"
pmr = node(n, "ShaderNodeMapRange", **{"From Min": 0.15, "From Max": 0.6})
l.new(pat.outputs["Fac"], pmr.inputs[0])
wmix2 = node(n, "ShaderNodeMath")
wmix2.operation = "ADD"
l.new(wmix.outputs[0], wmix2.inputs[0])
l.new(pmr.outputs[0], wmix2.inputs[1])
wclamp = node(n, "ShaderNodeClamp")
l.new(wmix2.outputs[0], wclamp.inputs[0])
col = n.new("ShaderNodeMix")
col.data_type = "RGBA"
col.inputs["A"].default_value = (0.15, 0.137, 0.115, 1)  # rain-damp, cold grey sand
col.inputs["B"].default_value = (0.075, 0.068, 0.058, 1)  # wet
l.new(wclamp.outputs[0], col.inputs["Factor"])
l.new(col.outputs["Result"], b.inputs["Base Color"])
rough = node(n, "ShaderNodeMapRange", **{"To Min": 0.62, "To Max": 0.22})
l.new(wclamp.outputs[0], rough.inputs[0])
l.new(rough.outputs[0], b.inputs["Roughness"])
grit = node(n, "ShaderNodeTexNoise", Scale=220.0, Detail=2.0)
l.new(tc.outputs["Object"], grit.inputs["Vector"])
ripple = node(n, "ShaderNodeTexWave", Scale=1.7, Distortion=6.0, **{"Detail": 3.0})
l.new(tc.outputs["Object"], ripple.inputs["Vector"])
hsum = node(n, "ShaderNodeMath")
hsum.operation = "MULTIPLY_ADD"
hsum.inputs[1].default_value = 0.3
l.new(ripple.outputs["Fac"], hsum.inputs[0])
l.new(grit.outputs["Fac"], hsum.inputs[2])
bump = node(n, "ShaderNodeBump", Strength=0.35, Distance=0.01)
l.new(hsum.outputs[0], bump.inputs["Height"])
l.new(bump.outputs[0], b.inputs["Normal"])
beach.data.materials.append(m)
sand_near.data.materials.append(m)


# ---------------------------------------------------------------- cobbles of the storm beach (grey basalt and granite)
def make_cobble(k):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    sx, sy, sz = 1.0, random.uniform(0.55, 0.9), random.uniform(0.25, 0.5)
    for v in bm.verts:
        p = v.co
        d = 1 + 0.12 * noise.noise(p * 1.7 + Vector((k * 3.1, 0, 0))) + 0.04 * noise.noise(p * 5 + Vector((0, k, 0)))
        v.co = Vector((p.x * sx * d, p.y * sy * d, p.z * sz * d))
        if v.co.z < -0.15 * sz:  # flat underside: they sit, they don't balance
            v.co.z = -0.15 * sz + (v.co.z + 0.15 * sz) * 0.3
    me = bpy.data.meshes.new(f"Cobble{k}")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    return me


cm, cn, cl = mat("Cobble")
cb = cn["Principled BSDF"]
oi = cn.new("ShaderNodeObjectInfo")
cramp = cn.new("ShaderNodeValToRGB")
cramp.color_ramp.elements[0].color = (0.035, 0.037, 0.04, 1)  # wet basalt
cramp.color_ramp.elements[1].color = (0.16, 0.15, 0.14, 1)  # granite
ce = cramp.color_ramp.elements.new(0.6)
ce.color = (0.075, 0.074, 0.072, 1)
cl.new(oi.outputs["Random"], cramp.inputs[0])
ctc = cn.new("ShaderNodeTexCoord")
cspeck = node(cn, "ShaderNodeTexNoise", Scale=60.0, Detail=8.0)
cl.new(ctc.outputs["Object"], cspeck.inputs["Vector"])
cmul = cn.new("ShaderNodeMix")
cmul.data_type = "RGBA"
cmul.blend_type = "MULTIPLY"
cmul.inputs["Factor"].default_value = 0.6
cl.new(cramp.outputs[0], cmul.inputs["A"])
cl.new(cspeck.outputs["Color"], cmul.inputs["B"])
cl.new(cmul.outputs["Result"], cb.inputs["Base Color"])
# wet on the lower half, drier caps where the rain has run off
csep = cn.new("ShaderNodeSeparateXYZ")
cl.new(ctc.outputs["Object"], csep.inputs[0])
cwet = node(cn, "ShaderNodeMapRange", **{"From Min": -0.2, "From Max": 0.4, "To Min": 0.18, "To Max": 0.55})
cl.new(csep.outputs["Z"], cwet.inputs[0])
cl.new(cwet.outputs[0], cb.inputs["Roughness"])
cbump = node(cn, "ShaderNodeBump", Strength=0.25, Distance=0.004)
cl.new(cspeck.outputs["Fac"], cbump.inputs["Height"])
cl.new(cbump.outputs[0], cb.inputs["Normal"])

cobble_meshes = [make_cobble(k) for k in range(10)]
for me in cobble_meshes:
    me.materials.append(cm)
count = 0
for _ in range(30000):
    x = random.uniform(-5.0, 6.0)
    y = random.uniform(-1.5, 9.0)
    drift = max(smooth(0.5, 0.0, abs(y - 3.3 - 0.4 * nz(x, 0, 0.3, 8.0))), 0.7 * smooth(0.6, 0.0, abs(y - 6.5 - 0.6 * nz(x, 0, 0.25, 9.0))))
    dens = smooth(9.0, 2.0, y) * (0.3 + 0.7 * drift) * smooth(-0.6, 0.25, fbm(x, y, 0.45, 7.0))
    if random.random() > dens:
        continue
    s = 0.012 + 0.05 * random.random() ** 2.2
    o = link_obj("Cobble", random.choice(cobble_meshes))
    o.scale = (s, s, s)
    o.rotation_euler = (random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), random.uniform(0, 6.28))
    o.location = (x, y, ground_h(x, y) - s * 0.25)
    count += 1
print("cobbles", count)


# ---------------------------------------------------------------- galley wreck: oak frames, keel, stem post, clinker strakes
def sweep(name, pts, w, h, up, material, jag=0.0, seed=0, irregular=0.06):
    """Rectangular timber swept along pts; w across 'side', h across the normal. UV u = metres along."""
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
            if jag and (i == 0 or i == len(pts) - 1):  # splintered ends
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
    o = link_obj(name, me)
    bv = o.modifiers.new("Bevel", "BEVEL")
    bv.width = min(w, h) * 0.18
    bv.segments = 2
    bv.limit_method = "ANGLE"
    me.materials.append(material)
    return o


def wood_material():
    m, n, l = mat("Oak")
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.6, 24.0, 24.0)  # grain stretched along the timber
    l.new(tc.outputs["UV"], mp.inputs[0])
    grain = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=10.0, Roughness=0.65, Distortion=0.4)
    l.new(mp.outputs[0], grain.inputs["Vector"])
    cracks = node(n, "ShaderNodeTexVoronoi", Scale=2.0)
    cracks.feature = "DISTANCE_TO_EDGE"
    mp2 = n.new("ShaderNodeMapping")
    mp2.inputs["Scale"].default_value = (0.8, 10.0, 10.0)
    l.new(tc.outputs["UV"], mp2.inputs[0])
    l.new(mp2.outputs[0], cracks.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.045, 0.04, 0.034, 1)
    ramp.color_ramp.elements[1].color = (0.23, 0.215, 0.195, 1)  # sea-silvered oak
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[1].position = 0.75
    l.new(grain.outputs["Fac"], ramp.inputs[0])
    # dark wet, weed-slimed foot of each timber
    sepz = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sepz.inputs[0])
    geo = n.new("ShaderNodeNewGeometry")
    sepw = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sepw.inputs[0])
    foot = node(n, "ShaderNodeMapRange", **{"From Min": 0.55, "From Max": 0.05})
    l.new(sepw.outputs["Z"], foot.inputs[0])
    mix = n.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["B"].default_value = (0.02, 0.022, 0.014, 1)
    l.new(foot.outputs[0], mix.inputs["Factor"])
    l.new(ramp.outputs[0], mix.inputs["A"])
    l.new(mix.outputs["Result"], b.inputs["Base Color"])
    rr = node(n, "ShaderNodeMapRange", **{"To Min": 0.7, "To Max": 0.3})
    l.new(foot.outputs[0], rr.inputs[0])
    l.new(rr.outputs[0], b.inputs["Roughness"])
    hs = node(n, "ShaderNodeMath")
    hs.operation = "MULTIPLY_ADD"
    hs.inputs[2].default_value = 0.0
    l.new(cracks.outputs["Distance"], hs.inputs[0])
    hs.inputs[1].default_value = 1.6
    hadd = node(n, "ShaderNodeMath")
    hadd.operation = "ADD"
    l.new(hs.outputs[0], hadd.inputs[0])
    l.new(grain.outputs["Fac"], hadd.inputs[1])
    bump = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.006)
    l.new(hadd.outputs[0], bump.inputs["Height"])
    l.new(bump.outputs[0], b.inputs["Normal"])
    return m


OAK = wood_material()
RIB_H, RIB_W = 1.95, 1.5


def rib_y(z):  # half-breadth of the hull at height z above the keel
    t = max(0.0, min(1.0, z / RIB_H))
    return RIB_W * math.sqrt(max(0.0, 1 - (1 - t) ** 2.2))


KEEL_Z = -0.25
FRAMES_X = [-4.3, -3.7, -3.1, -2.5, -1.9, -1.3, -0.75, 0.05, 0.85, 1.45, 2.05, 2.6, 3.2]
for k, fx in enumerate(FRAMES_X):
    lean = 0.05 * math.sin(k * 1.7)  # frames sprung by the wreck, not a perfect comb
    for sgn in (-1, 1):
        top = RIB_H * (1.0 if (k + (sgn > 0)) % 3 else random.uniform(0.45, 0.75))  # some arms broken off
        if k in (0, 12) and sgn > 0:
            top *= 0.6
        pts = []
        for s in range(18):
            z = top * s / 17
            pts.append(Vector((fx + lean * z, HULL_Y + sgn * rib_y(z), KEEL_Z + z)))
        sweep(f"Frame{k}{sgn}", pts, 0.15, 0.12, Vector((1, 0, 0)), OAK, jag=0.07 if top < RIB_H else 0.035, seed=k * 2 + sgn)

# keel, half buried, and the tall curved stem post rising out of the sand at the bow
sweep("Keel", [Vector((x, HULL_Y, KEEL_Z - 0.05)) for x in (-5.2, -2.0, 1.0, 4.0)], 0.22, 0.24, Vector((0, 0, 1)), OAK, jag=0.06)
stem = []
for s in range(24):
    a = s / 23 * 1.25
    stem.append(Vector((-5.2 - 1.6 * (1 - math.cos(a)) * 1.3, HULL_Y + 0.08 * s / 23, KEEL_Z + 3.2 * math.sin(a) / math.sin(1.25))))
sweep("Stem", stem, 0.2, 0.16, Vector((0, 1, 0)), OAK, jag=0.08)

def plank_runs(x0, x1, seed):
    """A strake rarely survives whole: split it into sprung pieces with gaps where it broke."""
    cuts = sorted([x0, x1] + [random.uniform(x0 + 0.4, x1 - 0.4) for _ in range(random.randint(0, 2))])
    runs = []
    for a, b in zip(cuts[:-1], cuts[1:]):
        if b - a > 0.35:
            runs.append((a + random.uniform(0.02, 0.12), b - random.uniform(0.02, 0.12)))
    return runs


def plank_pts(a, b, y, z, seed, outward):
    pts = []
    for s in range(17):
        x = a + (b - a) * s / 16
        t = s / 16
        sag = -0.05 * math.sin(math.pi * t) + 0.03 * noise.noise(Vector((x * 0.9, seed, 1.0)))
        spring = outward * 0.06 * (t ** 3 + (1 - t) ** 3) * noise.noise(Vector((seed, x, 2.0)))  # loose ends spring off the frames
        pts.append(Vector((x, y + spring, z + sag)))
    return pts


# far-side clinker strakes (each plank overlaps the one below), torn short and sprung
for r in range(5):
    z0 = 0.15 + r * 0.24
    x0, x1 = -4.6 + random.uniform(-0.2, 0.6), 1.9 - r * 0.45 + random.uniform(-0.3, 0.3)
    for q, (a, b) in enumerate(plank_runs(x0, x1, r)):
        sweep(f"Strake{r}_{q}", plank_pts(a, b, HULL_Y + rib_y(z0) + 0.08 + 0.025 * r, KEEL_Z + z0, 40 + r * 3 + q, 1),
              0.25, 0.028, Vector((0, 1, 0)), OAK, jag=0.12, seed=40 + r * 3 + q, irregular=0.12)

# near-side strakes, low and half buried: enough planking left to read as a hull, not a ribcage
for r, (x0, x1) in enumerate(((-4.4, -1.1), (-4.1, -2.0), (1.3, 3.5))):
    z0 = 0.18 + (r % 2) * 0.22
    for q, (a, b) in enumerate(plank_runs(x0, x1, r + 9)):
        sweep(f"NearStrake{r}_{q}", plank_pts(a, b, HULL_Y - rib_y(z0) - 0.09 - 0.02 * (r % 2), KEEL_Z + z0, 60 + r * 3 + q, -1),
              0.25, 0.028, Vector((0, 1, 0)), OAK, jag=0.12, seed=60 + r * 3 + q, irregular=0.12)


def tube(name, pts, r0, material, segs=14, seed=0):
    """Driftwood pole: irregular round section swept along pts, tapered, closed ends (no pinched poles)."""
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
            rr = r0 * (1 + 0.12 * noise.noise(Vector((L * 2.0, ang * 0.6, seed))) - 0.15 * i / len(pts))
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
    return link_obj(name, me)


# the castaway's drying spar lashed across two near-side frames, and a stringer below it
SPAR_Z, SPAR_R = 1.72, 0.034
near_y = HULL_Y - rib_y(SPAR_Z - KEEL_Z) - 0.1
spar = tube("Spar", [Vector((x, near_y + 0.02 * math.sin(x * 2.0), SPAR_Z + 0.015 * math.sin(x * 2.7 + 1))) for x in [-1.35 + 0.1 * s for s in range(29)]], SPAR_R, OAK, seed=3)
STR_Z = 0.95
str_y = HULL_Y - rib_y(STR_Z - KEEL_Z) - 0.12
stringer = tube("Stringer", [Vector((x, str_y + 0.03 * math.sin(x * 1.3), STR_Z )) for x in [0.6 + 0.1 * s for s in range(28)]], 0.05, OAK, seed=8)

# rope lashings (tarred hemp coils) where spar and stringer meet the frames
rm, rn, rl = mat("Rope")
rb_ = rn["Principled BSDF"]
rb_.inputs["Base Color"].default_value = (0.05, 0.045, 0.035, 1)
rb_.inputs["Roughness"].default_value = 0.6
rwave = node(rn, "ShaderNodeTexWave", Scale=40.0, Distortion=1.0)
rbump = node(rn, "ShaderNodeBump", Strength=0.5)
rl.new(rwave.outputs["Fac"], rbump.inputs["Height"])
rl.new(rbump.outputs[0], rb_.inputs["Normal"])


def lashing(cx, cy, cz, r):
    cu = bpy.data.curves.new("Lash", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = 0.006
    cu.bevel_resolution = 2
    sp = cu.splines.new("POLY")
    pts = []
    for s in range(120):
        a = s / 120 * 6 * 2 * math.pi
        pts.append((cx + (s / 120 - 0.5) * 0.09 + 0.01 * math.sin(a * 0.5), cy + r * math.cos(a), cz + r * math.sin(a)))
    sp.points.add(len(pts) - 1)
    for p, q in zip(sp.points, pts):
        p.co = (*q, 1)
    o = link_obj("Lash", cu)
    cu.materials.append(rm)
    return o


for fx in (-0.75, 0.85):
    lashing(fx + 0.08, near_y, SPAR_Z, SPAR_R + 0.012)
for fx in (0.85, 1.7, 2.55):
    lashing(fx + 0.08, str_y, STR_Z, 0.062)


# ---------------------------------------------------------------- garments: flattened two-layer patterns, cloth-simulated
def build_garment(name, h, inside, is_open, place, tear, seed):
    """inside(u,v) says which pattern cells exist; boundary vertices are shared by front and back
    (a sewn seam) unless is_open(u,v). place(u,v,layer)->world position. tear(u,v,layer)->True deletes the cell."""
    us = [i * h for i in range(int(-2.0 / h), int(2.0 / h) + 1)]
    cells = {}
    for i, u in enumerate(us):
        for j, v in enumerate(us):
            if inside(u + h / 2, v + h / 2):
                cells[(i, j)] = (u, v)
    vid, verts, uvs, faces = {}, [], [], []

    def vert(i, j, layer):
        boundary = any((i - di, j - dj) not in cells for di in (0, 1) for dj in (0, 1))
        u, v = us[i], us[j]
        lay = 0 if (boundary and not is_open(u, v)) else layer
        key = (i, j, lay)
        if key not in vid:
            vid[key] = len(verts)
            verts.append(place(u, v, layer if lay else 0))
            uvs.append((u, v))
        return vid[key]

    for layer in (1, 2):
        for (i, j), (u, v) in cells.items():
            if tear(u + h / 2, v + h / 2, layer):
                continue
            q = (vert(i, j, layer), vert(i + 1, j, layer), vert(i + 1, j + 1, layer), vert(i, j + 1, layer))
            faces.append(q if layer == 1 else q[::-1])
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[me.loops[li].vertex_index]
    o = link_obj(name, me)
    bpy.context.view_layer.objects.active = o
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # drop torn-off islands too small to hang on anything
    seen = set()
    for f in list(bm.faces):
        if f in seen:
            continue
        stack, isl = [f], []
        while stack:
            g = stack.pop()
            if g in seen:
                continue
            seen.add(g)
            isl.append(g)
            for e in g.edges:
                stack.extend(e.link_faces)
        if len(isl) < 30:
            bmesh.ops.delete(bm, geom=isl, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # round off the grid staircase along torn edges: relax boundary verts along the edge, then jitter
    for _ in range(4):
        newp = {}
        for v in bm.verts:
            if v.is_boundary:
                nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
                if len(nb) == 2:
                    newp[v] = v.co * 0.4 + (nb[0].co + nb[1].co) * 0.3
        for v, c in newp.items():
            v.co = c
    for v in bm.verts:
        if v.is_boundary:
            v.co += Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0)) * h * 0.25
    bm.to_mesh(me)
    bm.free()
    return o


def simulate(o, frames, mass, tension, bending, colliders, wind=0.0, self_col=True, pin=None):
    path = os.path.join(CACHE, o.name + ".json")
    if os.path.exists(path):
        with open(path) as fh:
            co = json.load(fh)
        if len(co) == len(o.data.vertices):
            for v, c in zip(o.data.vertices, co):
                v.co = c
            return
    for c in colliders:
        if not any(md.type == "COLLISION" for md in c.modifiers):
            c.modifiers.new("Collision", "COLLISION")
            c.collision.thickness_outer = 0.006
            c.collision.cloth_friction = 15
    cm_ = o.modifiers.new("Cloth", "CLOTH")
    s = cm_.settings
    if pin:
        vg = o.vertex_groups.new(name="pin")
        uvp = {}
        for poly in o.data.polygons:
            for li in poly.loop_indices:
                uvp[o.data.loops[li].vertex_index] = o.data.uv_layers[0].data[li].uv
        vg.add([i for i, v in enumerate(o.data.vertices) if pin(v.co, uvp.get(i, (9, 9)))], 1.0, "REPLACE")
        s.vertex_group_mass = "pin"
    s.shrink_min = 0.02  # a touch of shrink: wet linen puckers
    s.quality = 8
    s.mass = mass
    s.tension_stiffness = s.compression_stiffness = tension
    s.shear_stiffness = tension * 0.6
    s.bending_stiffness = bending
    s.air_damping = 2.0
    cm_.collision_settings.distance_min = 0.004
    cm_.collision_settings.use_self_collision = self_col
    cm_.collision_settings.self_distance_min = 0.003
    cm_.collision_settings.collision_quality = 3
    cm_.point_cache.frame_end = frames
    sc.frame_start, sc.frame_end = 1, frames
    wf = None
    if wind:
        bpy.ops.object.effector_add(type="WIND", location=(-3, -2, 1.5))
        wf = bpy.context.object
        wf.rotation_euler = (math.radians(80), 0, math.radians(-60))
        wf.field.strength = wind
        wf.field.noise = 1.5
        wf.field.flow = 0.3
    for f in range(1, frames + 1):
        sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg)
    co = [v.co.copy() for v in ev.data.vertices]
    o.modifiers.remove(cm_)
    for v, c in zip(o.data.vertices, co):
        v.co = c
    if wf:
        bpy.data.objects.remove(wf)
    with open(path, "w") as fh:
        json.dump([list(c) for c in co], fh)
    sc.frame_set(1)


# --- the léine-like shirt, its hanging sleeves torn, threaded on the spar through both sleeves
SH = 0.012
SL_HALF, BODY_HALF, LEN = 0.74, 0.29, 1.02


def shirt_inside(u, v):  # u across (cuff to cuff), v down from the shoulder line (negative)
    if v > 0 or v < -LEN:
        return False
    if abs(u) < 0.085 and v > -0.07:  # neck opening
        return False
    if abs(u) <= BODY_HALF:
        return True
    depth = 0.3 + 0.12 * (abs(u) - BODY_HALF) / (SL_HALF - BODY_HALF)  # sleeves widen to the cuff
    return abs(u) <= SL_HALF and v >= -depth


def shirt_open(u, v):
    return v < -LEN + 0.03 or abs(u) > SL_HALF - 0.03 or (abs(u) < 0.11 and v > -0.09)


def shirt_place(u, v, layer):
    # hung vertically from the spar by the collar and one shoulder, then let fall
    side = 1 if layer == 1 else -1  # front faces the camera (-Y)
    return Vector((0.05 + u, near_y - SPAR_R - 0.02 - side * 0.008, SPAR_Z - 0.02 + v + 0.006 * nz(u, v, 6.0, 2.0)))


def shirt_pin(co, uv):  # tied at the back of the collar and at the right shoulder seam
    u, v = uv
    return (abs(u) < 0.13 and v > -0.035) or (0.17 < u < 0.23 and v > -0.03)


def shirt_tear(u, v, layer):
    o = 0.0 if layer == 1 else 9.0
    # ragged hem, with a long torn tongue at the front left
    hem = -LEN + 0.06 + 0.07 * fbm(u, 0, 4.0, o) + 0.05 * abs(nz(u, 0, 14.0, o))
    if layer == 1 and -0.16 < u < -0.09:
        hem = -LEN - 0.01
    if layer == 1 and -0.09 <= u < -0.02:  # the strip torn loose beside the tongue
        hem = -LEN + 0.24
    if v < hem:
        return True
    # cuffs eaten back unevenly; the right sleeve half torn away
    cuff = SL_HALF - 0.04 - 0.05 * abs(fbm(0, v, 6.0, o + 2)) - (0.16 if u > 0 else 0.0) * smooth(-0.1, -0.3, v)
    if abs(u) > cuff:
        return True
    # a rent down the front from the neck, a hole low on the back
    if layer == 1 and abs(u - 0.05 - 0.03 * nz(0, v, 9.0)) < 0.012 and -0.42 < v < -0.07:
        return True
    if layer == 2 and math.hypot(u + 0.12, (v + 0.7) * 1.3) < 0.06 + 0.02 * nz(u, v, 20.0):
        return True
    if nz(u, v, 7.0, o + 5) > 0.55 and v < -0.55:  # a few salt-rot holes low down
        return True
    return False


shirt = build_garment("Shirt", SH, shirt_inside, shirt_open, shirt_place, shirt_tear, 1)

# --- wool trews folded over the stringer, cut off ragged below the knee
TH = 0.014


def trews_inside(u, v):  # u across, v along the legs (waist at -0.5, cuffs at +0.45)
    if v < -0.5 or v > 0.45:
        return False
    if v < -0.18:
        return abs(u) < 0.24
    return abs(u - 0.125) < 0.115 or abs(u + 0.125) < 0.115


def trews_open(u, v):
    return v < -0.48 or v > 0.43


def trews_place(u, v, layer):
    side = 1 if layer == 1 else -1
    return Vector((2.15 + u, str_y - 0.07 - side * 0.008, STR_Z - 0.01 - (v + 0.5) + 0.006 * nz(u, v, 6.0, 5.0)))


def trews_pin(co, uv):  # waistband hitched over the stringer
    u, v = uv
    return v < -0.47 and -0.24 < u < 0.04  # one side of the waistband only: it hangs skewed


def trews_tear(u, v, layer):
    o = 3.0 if layer == 1 else 13.0
    cut = 0.3 - 0.07 * abs(fbm(u, 0, 6.0, o)) - (0.12 if u < 0 else 0.0)  # torn off at the knee
    if v > cut:
        return True
    if layer == 1 and math.hypot(u - 0.13, v - 0.05) < 0.03:  # worn through at the knee
        return True
    return False


trews = build_garment("Trews", TH, trews_inside, trews_open, trews_place, trews_tear, 2)

# collision proxies: the spar, stringer and frames the cloth can touch
simulate(shirt, 90, 0.2, 10, 0.05, [spar], wind=0.8, pin=shirt_pin)
simulate(trews, 80, 0.35, 12, 0.15, [stringer], pin=trews_pin)


def finish_cloth(o, material, thick):
    so = o.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = thick
    so.offset = 0
    ss = o.modifiers.new("Sub", "SUBSURF")
    ss.levels = ss.render_levels = 2
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.materials.append(material)
    # wetness: water drains to the lowest cloth, plus blotches
    ca = o.data.color_attributes.new("wet", "FLOAT_COLOR", "POINT")
    zs = [v.co.z for v in o.data.vertices]
    zlo, zhi = min(zs), max(zs)
    for v, c in zip(o.data.vertices, ca.data):
        t = 1 - (v.co.z - zlo) / max(1e-4, zhi - zlo)
        w = max(0.0, min(1.0, 0.25 + 0.6 * t ** 1.5 + 0.35 * fbm(v.co.x, v.co.z, 5.0, 4.0)))
        c.color = (w, w, w, 1)


def fray(o, material, n_threads):
    """Loose threads hanging from the torn edges."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    edge_verts = [v for v in bm.verts if v.is_boundary]
    pts = []
    for v in random.sample(edge_verts, min(n_threads, len(edge_verts))):
        L = random.uniform(0.008, 0.05)
        d = Vector((random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), -1)).normalized()
        a = v.co.copy()
        pts.append([a, a + d * L * 0.5 + Vector((0, 0, 0.003)), a + d * L])
    bm.free()
    cu = bpy.data.curves.new(o.name + "Threads", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = 0.0005
    for ps in pts:
        sp = cu.splines.new("POLY")
        sp.points.add(len(ps) - 1)
        for p, q in zip(sp.points, ps):
            p.co = (*q, 1)
    th = link_obj(o.name + "Threads", cu)
    th.matrix_world = o.matrix_world
    cu.materials.append(material)


def fabric(name, dry, wet, weave_scale, sheen, translucent, fuzz):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    att = n.new("ShaderNodeAttribute")
    att.attribute_name = "wet"
    tc = n.new("ShaderNodeTexCoord")
    stain = node(n, "ShaderNodeTexNoise", Scale=6.0, Detail=8.0, Roughness=0.6)
    l.new(tc.outputs["UV"], stain.inputs["Vector"])
    col = n.new("ShaderNodeMix")
    col.data_type = "RGBA"
    col.inputs["A"].default_value = dry
    col.inputs["B"].default_value = wet
    l.new(att.outputs["Fac"], col.inputs["Factor"])
    # salt tide-lines and grime: a banded ring pattern through the noise
    tide = node(n, "ShaderNodeTexWave", Scale=3.0, Distortion=8.0, **{"Detail": 4.0})
    tide.wave_profile = "SAW"
    l.new(tc.outputs["UV"], tide.inputs["Vector"])
    tmr = node(n, "ShaderNodeMapRange", **{"From Min": 0.9, "From Max": 1.0, "To Max": 0.12})
    l.new(tide.outputs["Fac"], tmr.inputs[0])
    salt = n.new("ShaderNodeMix")
    salt.data_type = "RGBA"
    salt.inputs["B"].default_value = (0.42, 0.41, 0.38, 1)
    l.new(tmr.outputs[0], salt.inputs["Factor"])
    l.new(col.outputs["Result"], salt.inputs["A"])
    grime = n.new("ShaderNodeMix")
    grime.data_type = "RGBA"
    grime.blend_type = "MULTIPLY"
    grm = node(n, "ShaderNodeMapRange", **{"From Min": 0.45, "From Max": 0.75, "To Max": 0.6})
    l.new(stain.outputs["Fac"], grm.inputs[0])
    l.new(grm.outputs[0], grime.inputs["Factor"])
    grime.inputs["B"].default_value = (0.35, 0.3, 0.24, 1)
    l.new(salt.outputs["Result"], grime.inputs["A"])
    # weave: two crossed thread waves at real thread pitch, plus slubs
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (0, 0, 0)
    l.new(tc.outputs["UV"], mp.inputs[0])
    wa = node(n, "ShaderNodeTexWave", Scale=weave_scale, Distortion=0.3)
    wb = node(n, "ShaderNodeTexWave", Scale=weave_scale)
    wb.bands_direction = "Y"
    l.new(mp.outputs[0], wa.inputs["Vector"])
    l.new(mp.outputs[0], wb.inputs["Vector"])
    slub = node(n, "ShaderNodeTexNoise", Scale=40.0, Detail=3.0)
    l.new(tc.outputs["UV"], slub.inputs["Vector"])
    h1 = node(n, "ShaderNodeMath")
    h1.operation = "ADD"
    l.new(wa.outputs["Fac"], h1.inputs[0])
    l.new(wb.outputs["Fac"], h1.inputs[1])
    h2 = node(n, "ShaderNodeMath")
    h2.operation = "MULTIPLY_ADD"
    h2.inputs[1].default_value = 1.5
    l.new(slub.outputs["Fac"], h2.inputs[0])
    l.new(h1.outputs[0], h2.inputs[2])
    bump = node(n, "ShaderNodeBump", Strength=0.25, Distance=0.002)
    l.new(h2.outputs[0], bump.inputs["Height"])
    l.new(grime.outputs["Result"], b.inputs["Base Color"])
    l.new(bump.outputs[0], b.inputs["Normal"])
    rr = node(n, "ShaderNodeMapRange", **{"To Min": 0.85, "To Max": 0.42})
    l.new(att.outputs["Fac"], rr.inputs[0])
    l.new(rr.outputs[0], b.inputs["Roughness"])
    b.inputs["Sheen Weight"].default_value = sheen
    b.inputs["Sheen Roughness"].default_value = fuzz
    if translucent:
        tr = n.new("ShaderNodeBsdfTranslucent")
        l.new(grime.outputs["Result"], tr.inputs["Color"])
        l.new(bump.outputs[0], tr.inputs["Normal"])
        ms = n.new("ShaderNodeMixShader")
        ms.inputs["Fac"].default_value = translucent
        out = n["Material Output"]
        l.new(b.outputs[0], ms.inputs[1])
        l.new(tr.outputs[0], ms.inputs[2])
        l.new(ms.outputs[0], out.inputs["Surface"])
    return m


# undyed linen gone the colour of oatmeal and bone; never saffron (saffron reads as orange, reserved)
LINEN = fabric("Linen", (0.46, 0.43, 0.36, 1), (0.2, 0.185, 0.155, 1), 650.0, 0.2, 0.18, 0.5)
WOOL = fabric("Wool", (0.07, 0.06, 0.05, 1), (0.03, 0.027, 0.024, 1), 260.0, 0.6, 0.0, 0.3)
finish_cloth(shirt, LINEN, 0.0025)
finish_cloth(trews, WOOL, 0.005)
fray(shirt, LINEN, 500)
fray(trews, WOOL, 220)


# ---------------------------------------------------------------- the brogues: single-sole turnshoes, split and soaked
def brogue(name, loc, rot, slump, split, seed):
    """Gaelic single-sole turnshoe: one hide upper, vamp seam over the toe, thong drawn round an ankle collar."""
    L, NR, NS = 0.265, 48, 32
    rings = []
    bm = bmesh.new()
    for i in range(NR + 1):
        t = i / NR  # heel -> toe
        w = 0.074 + 0.03 * smooth(0.1, 0.68, t) - 0.022 * smooth(0.8, 1.0, t)
        h = 0.115 - 0.05 * smooth(0.25, 0.6, t) - 0.03 * smooth(0.75, 1.0, t)
        end = (1 - abs(2 * t - 1) ** 7) ** 0.28  # rounded heel and toe
        ring = []
        for k in range(NS):
            th = k / NS * 2 * math.pi
            c, sn = math.cos(th), math.sin(th)
            y = 0.5 * w * end * math.copysign(abs(c) ** 0.75, c)
            z = 0.5 * h * (1 + math.copysign(abs(sn) ** 0.85, sn))
            z = max(z, 0.0035 * (1 - abs(c)))  # flat sole
            z *= 0.35 + 0.65 * end
            x = (t - 0.5) * L
            # ankle opening: clamp the top down to a smooth collar line (no stair-stepped cut)
            zcut = 0.072 + 0.03 * smooth(0.12, 0.42, t) + 0.006 * math.cos(th * 2)
            cut = t < 0.42 and sn > 0 and z > zcut
            if cut:
                z = zcut
            # empty and slumped: the collar sags inward and the heel counter folds down
            if z > 0.05 and t < 0.5:
                y *= 1 - slump * (z - 0.05) / 0.07
                z -= slump * 0.35 * (z - 0.05)
            p = Vector((x, y, z))
            p += Vector((0.004 * noise.noise(p * 45 + Vector((seed, 0, 0))), 0.004 * noise.noise(p * 45 + Vector((0, seed, 0)))
                         , 0.003 * noise.noise(p * 30 + Vector((0, 0, seed)))))  # creased, shrunk-dry hide
            vv = bm.verts.new(p)
            vv.tag = cut
            ring.append(vv)
        rings.append((t, h, ring))
    faces = []
    for i in range(NR):
        t0, h0, r0 = rings[i]
        t1, h1, r1 = rings[i + 1]
        for k in range(NS):
            f = bm.faces.new((r0[k], r0[(k + 1) % NS], r1[(k + 1) % NS], r1[k]))
            faces.append((f, (t0 + t1) / 2, (h0 + h1) / 2))
    kill = []
    for f, t, h in faces:
        c = f.calc_center_median()
        if all(v.tag for v in f.verts):
            kill.append(f)
        if split and abs(c.y - 0.04) < 0.006 and 0.03 < c.x < 0.09 and c.z > 0.012:  # burst along the outside of the toe
            kill.append(f)
    bmesh.ops.delete(bm, geom=list(set(kill)), context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rim = [v.co.copy() for v in bm.verts if v.is_boundary and v.co.z > 0.035]
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = link_obj(name, me)
    so = o.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = 0.0035
    so.offset = -1
    ss = o.modifiers.new("Sub", "SUBSURF")
    ss.levels = ss.render_levels = 2
    for p in me.polygons:
        p.use_smooth = True
    o.location = loc
    o.rotation_euler = rot
    o.data.materials.append(LEATHER)
    curves = []
    # vamp seam: a raised stitched ridge down the top of the toe
    seam = [Vector(((t - 0.5) * L, 0.0, 0.0)) for t in [0.5 + 0.02 * k for k in range(22)]]
    for q in seam:
        t = q.x / L + 0.5
        h = 0.115 - 0.05 * smooth(0.25, 0.6, t) - 0.03 * smooth(0.75, 1.0, t)
        q.z = h * (0.35 + 0.65 * (1 - abs(2 * t - 1) ** 7) ** 0.28) + 0.001
    curves.append((seam, 0.0016, False))
    if rim:
        c = sum(rim, Vector()) / len(rim)
        rim.sort(key=lambda p: math.atan2(p.y - c.y, p.x - c.x))
        thong = [q + (q - c).normalized() * 0.0025 - Vector((0, 0, 0.007)) for q in rim[::3]]
        curves.append((thong, 0.0019, True))
        # tie ends hanging off the instep
        k0 = max(rim, key=lambda p: p.x)
        if slump > 0.3:
                curves.append(([k0, k0 + Vector((0.02, 0.025, -0.01)), k0 + Vector((0.035, 0.05, -0.05)), k0 + Vector((0.04, 0.06, -0.075))], 0.0018, False))
    for pts, r, cyc in curves:
        cu = bpy.data.curves.new(name + "Thong", "CURVE")
        cu.dimensions = "3D"
        cu.bevel_depth = r
        cu.bevel_resolution = 2
        sp = cu.splines.new("POLY")
        sp.use_cyclic_u = cyc
        sp.points.add(len(pts) - 1)
        for pp, q in zip(sp.points, pts):
            pp.co = (*q, 1)
        t_ = link_obj(name + "Thong", cu)
        t_.location, t_.rotation_euler = loc, rot
        cu.materials.append(THONG)
    return o


lm, ln_, ll = mat("Leather")
lb = ln_["Principled BSDF"]
ltc = ln_.new("ShaderNodeTexCoord")
lnz = node(ln_, "ShaderNodeTexNoise", Scale=30.0, Detail=10.0, Roughness=0.7)
ll.new(ltc.outputs["Object"], lnz.inputs["Vector"])
lramp = ln_.new("ShaderNodeValToRGB")
lramp.color_ramp.elements[0].color = (0.055, 0.038, 0.026, 1)
lramp.color_ramp.elements[1].color = (0.2, 0.165, 0.13, 1)  # scuffed, salt-bloomed
lramp.color_ramp.elements[0].position = 0.5
lramp.color_ramp.elements[1].position = 0.78
ll.new(lnz.outputs["Fac"], lramp.inputs[0])
ll.new(lramp.outputs[0], lb.inputs["Base Color"])
lrr = node(ln_, "ShaderNodeMapRange", **{"To Min": 0.3, "To Max": 0.75})
ll.new(lnz.outputs["Fac"], lrr.inputs[0])
ll.new(lrr.outputs[0], lb.inputs["Roughness"])
lcr = node(ln_, "ShaderNodeTexVoronoi", Scale=90.0)
lcr.feature = "DISTANCE_TO_EDGE"
ll.new(ltc.outputs["Object"], lcr.inputs["Vector"])
lbump = node(ln_, "ShaderNodeBump", Strength=0.3, Distance=0.002)
ll.new(lcr.outputs["Distance"], lbump.inputs["Height"])
ll.new(lbump.outputs[0], lb.inputs["Normal"])
LEATHER = lm
THONG, tn, tl = mat("Thong")
tn["Principled BSDF"].inputs["Base Color"].default_value = (0.11, 0.085, 0.06, 1)
tn["Principled BSDF"].inputs["Roughness"].default_value = 0.55

B1 = (0.95, 1.45)
B2 = (1.3, 1.3)
brogue("BrogueL", (B1[0], B1[1], ground_h(*B1) - 0.004), (0.02, 0, math.radians(118)), 0.45, False, 1.0)
brogue("BrogueR", (B2[0], B2[1], ground_h(*B2) + 0.036), (math.radians(80), 0, math.radians(32)), 0.15, True, 7.0)

# ---------------------------------------------------------------- wrack on the strandline and against the timbers
km, kn, kl = mat("Wrack")
kb = kn["Principled BSDF"]
kb.inputs["Base Color"].default_value = (0.02, 0.018, 0.008, 1)
kb.inputs["Roughness"].default_value = 0.25
kb.inputs["Coat Weight"].default_value = 0.25  # wet sheen on the weed
heap_meshes = []
for k in range(6):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    for v in bm.verts:
        p = v.co.copy()
        d = 1 + 0.35 * noise.noise(p * 2.2 + Vector((k * 5.0, 0, 0))) + 0.18 * noise.noise(p * 7 + Vector((0, k, 3)))
        v.co = Vector((p.x * d, p.y * 0.7 * d, max(-0.1, p.z) * 0.32 * d))
    me = bpy.data.meshes.new(f"Wrack{k}")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(km)
    heap_meshes.append(me)
# strandline heaps where the last tide dropped them, and weed caught round the foot of the timbers
spots = [(random.uniform(-10, 10), 10.6 + random.gauss(0, 0.5), random.uniform(0.15, 0.5)) for _ in range(70)]
for x, y, sz in spots:
    o = link_obj("WrackHeap", random.choice(heap_meshes))
    o.scale = (sz, sz * random.uniform(0.6, 1.2), sz)
    o.rotation_euler = (0, 0, random.uniform(0, 6.28))
    o.location = (x, y, ground_h(x, y) - sz * 0.05)
kd = kn.new("ShaderNodeTexNoise")
kd.inputs["Scale"].default_value = 25.0
kbump = kn.new("ShaderNodeBump")
kbump.inputs["Strength"].default_value = 0.8
kl.new(kd.outputs["Fac"], kbump.inputs["Height"])
kl.new(kbump.outputs[0], kb.inputs["Normal"])

# ---------------------------------------------------------------- the sea beyond, under fog
bpy.ops.mesh.primitive_grid_add(x_subdivisions=300, y_subdivisions=300, size=1, location=(0, 60, -0.62))
sea = bpy.context.object
sea.scale = (160, 92, 1)
bpy.ops.object.transform_apply(scale=True)
oc = sea.modifiers.new("Ocean", "OCEAN")
oc.geometry_mode = "DISPLACE"
oc.spatial_size = 30
oc.resolution = 12
oc.wave_scale = 0.5
oc.choppiness = 1.0
oc.wind_velocity = 10
oc.use_foam = True
oc.foam_layer_name = "foam"
oc.foam_coverage = 0.3
wm, wn, wl = mat("Sea")
wb_ = wn["Principled BSDF"]
wb_.inputs["Base Color"].default_value = (0.018, 0.026, 0.03, 1)
wb_.inputs["Roughness"].default_value = 0.08
fat = wn.new("ShaderNodeAttribute")
fat.attribute_name = "foam"
fmr = node(wn, "ShaderNodeMapRange", **{"From Min": 0.2, "From Max": 0.8})
wl.new(fat.outputs["Fac"], fmr.inputs[0])
fmix = wn.new("ShaderNodeMix")
fmix.data_type = "RGBA"
fmix.inputs["A"].default_value = (0.018, 0.026, 0.03, 1)
fmix.inputs["B"].default_value = (0.5, 0.53, 0.55, 1)
wl.new(fmr.outputs[0], fmix.inputs["Factor"])
wl.new(fmix.outputs["Result"], wb_.inputs["Base Color"])
sea.data.materials.append(wm)

# ---------------------------------------------------------------- overcast sky, sea fog thickening with distance
world = bpy.data.worlds.new("Overcast")
sc.world = world
world.use_nodes = True
wnn, wll = world.node_tree.nodes, world.node_tree.links
bg = wnn["Background"]
tco = wnn.new("ShaderNodeTexCoord")
sepw = wnn.new("ShaderNodeSeparateXYZ")
wll.new(tco.outputs["Generated"], sepw.inputs[0])
ramp = wnn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.1, 0.11, 0.125, 1)
ramp.color_ramp.elements[1].color = (0.03, 0.034, 0.042, 1)
ramp.color_ramp.elements[0].position = 0.5
ramp.color_ramp.elements[1].position = 0.85
wll.new(sepw.outputs["Z"], ramp.inputs[0])
wll.new(ramp.outputs[0], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 4.0

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 95, 15))
fogbox = bpy.context.object
fogbox.scale = (300, 200, 40)
fm, fn, fl = mat("Fog")
fn.remove(fn["Principled BSDF"])
fv = fn.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.78, 0.82, 0.86, 1)
ftc = fn.new("ShaderNodeTexCoord")
fsep = fn.new("ShaderNodeSeparateXYZ")
fl.new(ftc.outputs["Object"], fsep.inputs[0])
# object space: y -0.5..0.5 spans world y -5..195; thin near the wreck, thick over the water
fden = node(fn, "ShaderNodeMapRange", **{"From Min": -0.49, "From Max": -0.4, "To Min": 0.004, "To Max": 0.05})
fl.new(fsep.outputs["Y"], fden.inputs[0])
fl.new(fden.outputs[0], fv.inputs["Density"])
fl.new(fv.outputs[0], fn["Material Output"].inputs["Volume"])
ftr = fn.new("ShaderNodeBsdfTransparent")
fl.new(ftr.outputs[0], fn["Material Output"].inputs["Surface"])
fogbox.data.materials.append(fm)
fogbox.visible_shadow = False

sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 1.1
sun.angle = math.radians(40)
sun.color = (0.82, 0.87, 0.93)
so = bpy.data.objects.new("Sun", sun)
sc.collection.objects.link(so)
so.rotation_euler = (math.radians(62), 0, math.radians(200))  # low behind the wreck, backlighting the linen

# ---------------------------------------------------------------- camera
cam = bpy.data.cameras.new("Cam")
co = bpy.data.objects.new("Cam", cam)
sc.collection.objects.link(co)
sc.camera = co
cam.dof.use_dof = True
if CAM == "shoe":  # look-dev close-up of the brogues
    co.location = (B1[0] + 0.25, B1[1] - 0.55, ground_h(*B1) + 0.4)
    target = Vector((B1[0] + 0.15, B1[1] - 0.05, ground_h(*B1) + 0.03))
    cam.lens = 40
    cam.dof.use_dof = False
elif CAM == "low":
    co.location = (1.95, 0.22, ground_h(1.95, 0.22) + 0.3)
    target = Vector((0.75, 2.0, ground_h(1.95, 0.22) + 0.42))
    cam.lens = 26
    cam.dof.focus_distance = (Vector((B2[0], B2[1], ground_h(*B2) + 0.05)) - co.location).length
    cam.dof.aperture_fstop = 2.8
else:
    co.location = (1.3, -0.9, 0.95)
    target = Vector((1.05, 2.75, 0.62))
    cam.lens = 30
    cam.dof.focus_distance = (Vector((0.05, near_y, 1.2)) - co.location).length
    cam.dof.aperture_fstop = 5.6
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()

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
sc.cycles.volume_step_rate = 4
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.3"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
