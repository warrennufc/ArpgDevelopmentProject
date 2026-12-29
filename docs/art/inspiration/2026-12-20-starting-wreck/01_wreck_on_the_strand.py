"""The starting area: a Gaelic galley driven up on the Drowned Strand, the castaway's camp in the dunes,
and the way inland to a tower in the fog. Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_wreck_on_the_strand.py -- out.png 48
  RAIN=0.5 SAT=1.0 python tools/art/inspiration/blender/post.py out.png 01_wreck_on_the_strand.jpg
Env: CAM=wide|camp|hull, PCT=50 for half-size tests, SIMCACHE=dir for cloth results.
"""
import json, math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/wreck/wreck.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "wide")
CACHE = os.environ.get("SIMCACHE", "/tmp/wreck_cache")
os.makedirs(CACHE, exist_ok=True)
random.seed(1320)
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


# ================================================================ terrain: sea to the west (-X), strand, dunes rising east (+X)
def path_center(y):  # the trodden way inland, winding up through the dunes toward the tower
    return 7.5 + 0.16 * (y + 14) + 3.0 * math.sin(y * 0.06)


def H(x, y):
    beach = 0.055 * (x + 9.0)
    dune = smooth(3.0, 13.0, x) * (2.8 + 1.6 * fbm(x, y, 0.045, 3.0))
    ridges = smooth(5.0, 16.0, x) * 1.4 * (1 - abs(nz(x, y, 0.09, 4.0)))
    h = beach + dune + ridges + 0.12 * fbm(x, y, 0.35, 5.0) + 0.03 * nz(x, y, 2.0, 6.0)
    # path cut through the dunes
    d = abs(x - path_center(y))
    if y > -24:
        h -= 1.1 * (1 - smooth(0.8, 3.2, d)) * smooth(2.0, 9.0, x)
    # the camp hollow on the near dune
    h -= 0.5 * (1 - smooth(0.0, 3.5, math.hypot(x - CAMP.x, y - CAMP.y)))
    # trough the hull ploughed as it was driven up the strand
    return h


CAMP = Vector((2.6, -5.5, 0))
WRECK = Vector((-2.6, 4.0, 0))


def make_terrain(name, X0, X1, Y0, Y1, NX, NY, py=1.0, px=1.0):
    verts, faces = [], []
    for j in range(NY + 1):
        ty = (j / NY) ** py
        y = Y0 + (Y1 - Y0) * ty
        for i in range(NX + 1):
            tx = i / NX
            x = X0 + (X1 - X0) * tx
            verts.append((x, y, H(x, y)))
    for j in range(NY):
        for i in range(NX):
            a = j * (NX + 1) + i
            faces.append((a, a + 1, a + NX + 2, a + NX + 1))
    return mesh_obj(name, verts, faces)


land = make_terrain("Land", -16, 70, -32, 170, 420, 520, py=1.7)

m, n, l = mat("Sand")
b = n["Principled BSDF"]
tc = n.new("ShaderNodeTexCoord")
geo = n.new("ShaderNodeNewGeometry")
sep = n.new("ShaderNodeSeparateXYZ")
l.new(geo.outputs["Position"], sep.inputs[0])
# wet below the tideline (x < -3 or so), with a ragged edge and wet streaks
tide = node(n, "ShaderNodeMapRange", **{"From Min": -2.0, "From Max": -4.5})
wn_ = node(n, "ShaderNodeTexNoise", Scale=0.4, Detail=6.0)
l.new(tc.outputs["Object"], wn_.inputs["Vector"])
xs = node(n, "ShaderNodeMath")
xs.operation = "MULTIPLY_ADD"
xs.inputs[1].default_value = 3.0
l.new(wn_.outputs["Fac"], xs.inputs[0])
l.new(sep.outputs["X"], xs.inputs[2])
l.new(xs.outputs[0], tide.inputs[0])
# dune tops: drier, paler, with grey-green grass litter
dry = node(n, "ShaderNodeMapRange", **{"From Min": 1.0, "From Max": 3.0})
l.new(sep.outputs["Z"], dry.inputs[0])
c1 = n.new("ShaderNodeMix")
c1.data_type = "RGBA"
c1.inputs["A"].default_value = (0.3, 0.26, 0.19, 1)  # damp strand sand, warm grey
c1.inputs["B"].default_value = (0.46, 0.41, 0.31, 1)  # dry dune sand
l.new(dry.outputs[0], c1.inputs["Factor"])
c2 = n.new("ShaderNodeMix")
c2.data_type = "RGBA"
c2.inputs["B"].default_value = (0.075, 0.07, 0.058, 1)  # wet, dark, mirror-ish
l.new(tide.outputs[0], c2.inputs["Factor"])
l.new(c1.outputs["Result"], c2.inputs["A"])
grit = node(n, "ShaderNodeTexNoise", Scale=90.0, Detail=4.0)
l.new(tc.outputs["Object"], grit.inputs["Vector"])
shellv = node(n, "ShaderNodeTexVoronoi", Scale=55.0)
l.new(tc.outputs["Object"], shellv.inputs["Vector"])
shell = node(n, "ShaderNodeMapRange", **{"From Min": 0.08, "From Max": 0.03, "To Max": 0.7})  # broken shell grit
l.new(shellv.outputs["Distance"], shell.inputs[0])
c3 = n.new("ShaderNodeMix")
c3.data_type = "RGBA"
c3.inputs["B"].default_value = (0.62, 0.6, 0.55, 1)
l.new(shell.outputs[0], c3.inputs["Factor"])
l.new(c2.outputs["Result"], c3.inputs["A"])
c4 = n.new("ShaderNodeMix")
c4.data_type = "RGBA"
c4.blend_type = "MULTIPLY"
c4.inputs["Factor"].default_value = 0.35
l.new(c3.outputs["Result"], c4.inputs["A"])
l.new(grit.outputs["Color"], c4.inputs["B"])
l.new(c4.outputs["Result"], b.inputs["Base Color"])
rgh = node(n, "ShaderNodeMapRange", **{"To Min": 0.8, "To Max": 0.08})
l.new(tide.outputs[0], rgh.inputs[0])
l.new(rgh.outputs[0], b.inputs["Roughness"])
ripple = node(n, "ShaderNodeTexWave", Scale=1.4, Distortion=7.0, **{"Detail": 4.0})
l.new(tc.outputs["Object"], ripple.inputs["Vector"])
hs = node(n, "ShaderNodeMath")
hs.operation = "MULTIPLY_ADD"
hs.inputs[1].default_value = 0.4
l.new(ripple.outputs["Fac"], hs.inputs[0])
l.new(grit.outputs["Fac"], hs.inputs[2])
bp = node(n, "ShaderNodeBump", Strength=0.3, Distance=0.02)
l.new(hs.outputs[0], bp.inputs["Height"])
l.new(bp.outputs[0], b.inputs["Normal"])
land.data.materials.append(m)
SAND = m

# ================================================================ the sea, surf and foam lines
bpy.ops.mesh.primitive_grid_add(x_subdivisions=360, y_subdivisions=500, size=1, location=(-90, 70, 0.02))
sea = bpy.context.object
sea.name = "Sea"
sea.scale = (170, 260, 1)
bpy.ops.object.transform_apply(scale=True)
oc = sea.modifiers.new("Ocean", "OCEAN")
oc.geometry_mode = "DISPLACE"
oc.spatial_size = 40
oc.resolution = 12
oc.wave_scale = 0.9
oc.choppiness = 1.2
oc.wind_velocity = 14
oc.wave_direction = 0.0  # rolling in from the west
oc.wave_alignment = 0.6
oc.use_foam = True
oc.foam_layer_name = "foam"
oc.foam_coverage = 0.12
m, n, l = mat("Sea")
b = n["Principled BSDF"]
b.inputs["Roughness"].default_value = 0.06
b.inputs["IOR"].default_value = 1.333
geo = n.new("ShaderNodeNewGeometry")
sep = n.new("ShaderNodeSeparateXYZ")
l.new(geo.outputs["Position"], sep.inputs[0])
fat = n.new("ShaderNodeAttribute")
fat.attribute_name = "foam"
# surf: broken foam bands parallel to the shore, thickest in the break zone
tc = n.new("ShaderNodeTexCoord")
band = node(n, "ShaderNodeTexWave", Scale=0.09, Distortion=9.0, **{"Detail": 6.0, "Detail Scale": 2.0})
band.bands_direction = "X"
l.new(tc.outputs["Object"], band.inputs["Vector"])
bandr = node(n, "ShaderNodeMapRange", **{"From Min": 0.74, "From Max": 0.95})
l.new(band.outputs["Fac"], bandr.inputs[0])
zone = node(n, "ShaderNodeMapRange", **{"From Min": -40.0, "From Max": -12.0})
l.new(sep.outputs["X"], zone.inputs[0])
lace = node(n, "ShaderNodeTexVoronoi", Scale=1.6)
lace.feature = "DISTANCE_TO_EDGE"
l.new(tc.outputs["Object"], lace.inputs["Vector"])
lacer = node(n, "ShaderNodeMapRange", **{"From Min": 0.12, "From Max": 0.0})
l.new(lace.outputs["Distance"], lacer.inputs[0])
f1 = node(n, "ShaderNodeMath")
f1.operation = "MULTIPLY"
l.new(bandr.outputs[0], f1.inputs[0])
l.new(zone.outputs[0], f1.inputs[1])
f2 = node(n, "ShaderNodeMath")
f2.operation = "MAXIMUM"
l.new(f1.outputs[0], f2.inputs[0])
f3 = node(n, "ShaderNodeMath")
f3.operation = "MULTIPLY"
l.new(fat.outputs["Fac"], f3.inputs[0])
f3.inputs[1].default_value = 0.8
l.new(f3.outputs[0], f2.inputs[1])
f4 = node(n, "ShaderNodeMath")  # lace the foam so it is never a flat slab
f4.operation = "MULTIPLY"
l.new(f2.outputs[0], f4.inputs[0])
lmx = node(n, "ShaderNodeMath")
lmx.operation = "MULTIPLY_ADD"
lmx.inputs[1].default_value = 0.6
lmx.inputs[2].default_value = 0.4
l.new(lacer.outputs[0], lmx.inputs[0])
l.new(lmx.outputs[0], f4.inputs[1])
shore = node(n, "ShaderNodeMapRange", **{"From Min": -11.0, "From Max": -8.6})  # swash foam at the waterline
l.new(sep.outputs["X"], shore.inputs[0])
f5 = node(n, "ShaderNodeMath")
f5.operation = "MAXIMUM"
l.new(f4.outputs[0], f5.inputs[0])
sh2 = node(n, "ShaderNodeMath")
sh2.operation = "MULTIPLY"
l.new(shore.outputs[0], sh2.inputs[0])
l.new(lmx.outputs[0], sh2.inputs[1])
l.new(sh2.outputs[0], f5.inputs[1])
fc = node(n, "ShaderNodeClamp")
l.new(f5.outputs[0], fc.inputs[0])
# deep water is slate-green-blue, shallows over sand go brown-green and clearer
depth = node(n, "ShaderNodeMapRange", **{"From Min": -9.0, "From Max": -30.0})
l.new(sep.outputs["X"], depth.inputs[0])
wcol = n.new("ShaderNodeMix")
wcol.data_type = "RGBA"
wcol.inputs["A"].default_value = (0.06, 0.07, 0.055, 1)
wcol.inputs["B"].default_value = (0.012, 0.03, 0.035, 1)
l.new(depth.outputs[0], wcol.inputs["Factor"])
fmix = n.new("ShaderNodeMix")
fmix.data_type = "RGBA"
fmix.inputs["B"].default_value = (0.72, 0.74, 0.74, 1)
l.new(fc.outputs[0], fmix.inputs["Factor"])
l.new(wcol.outputs["Result"], fmix.inputs["A"])
l.new(fmix.outputs["Result"], b.inputs["Base Color"])
frg = node(n, "ShaderNodeMapRange", **{"To Min": 0.05, "To Max": 0.7})
l.new(fc.outputs[0], frg.inputs[0])
l.new(frg.outputs[0], b.inputs["Roughness"])
trn = node(n, "ShaderNodeMapRange", **{"From Min": -8.0, "From Max": -13.0, "To Min": 0.55, "To Max": 0.0})  # see-through swash
l.new(sep.outputs["X"], trn.inputs[0])
trm = node(n, "ShaderNodeMath")
trm.operation = "MULTIPLY"
l.new(trn.outputs[0], trm.inputs[0])
inv = node(n, "ShaderNodeMath")
inv.operation = "SUBTRACT"
inv.inputs[0].default_value = 1.0
l.new(fc.outputs[0], inv.inputs[1])
l.new(inv.outputs[0], trm.inputs[1])
l.new(trm.outputs[0], b.inputs["Transmission Weight"])
sea.data.materials.append(m)
# only keep the sea west of the waterline
for v in sea.data.vertices:
    if v.co.x > -5:
        v.co.z = -2.0

# ================================================================ basalt: columnar outcrops and reef
lich = simple_mat("Basalt", (0.045, 0.045, 0.048, 1), 0.55)


def basalt_material():
    m, n, l = mat("BasaltWeed")
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sep.inputs[0])
    tc = n.new("ShaderNodeTexCoord")
    nzt = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=10.0)
    l.new(tc.outputs["Object"], nzt.inputs["Vector"])
    # bands from the bottom: weed (olive-brown), barnacle white, black lichen, yellow-grey lichen on top
    hgt = node(n, "ShaderNodeMath")
    hgt.operation = "MULTIPLY_ADD"
    hgt.inputs[1].default_value = 0.5
    l.new(nzt.outputs["Fac"], hgt.inputs[0])
    l.new(sep.outputs["Z"], hgt.inputs[2])
    ramp = n.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.05
    cr.elements[0].color = (0.035, 0.03, 0.012, 1)  # bladderwrack
    cr.elements[1].position = 1.6
    cr.elements[1].color = (0.24, 0.22, 0.15, 1)  # crotal lichen grey-yellow
    for pos, col in ((0.45, (0.05, 0.06, 0.02, 1)), (0.75, (0.3, 0.29, 0.26, 1)), (0.95, (0.03, 0.03, 0.032, 1)), (1.3, (0.06, 0.06, 0.062, 1))):
        e = cr.elements.new(pos / 2.0)
        e.color = col
    cr.elements[1].position = 0.8
    mr = node(n, "ShaderNodeMapRange", **{"From Min": -0.2, "From Max": 3.6})
    l.new(hgt.outputs[0], mr.inputs[0])
    l.new(mr.outputs[0], ramp.inputs[0])
    speck = node(n, "ShaderNodeTexVoronoi", Scale=40.0)
    l.new(tc.outputs["Object"], speck.inputs["Vector"])
    sp = node(n, "ShaderNodeMapRange", **{"From Min": 0.12, "From Max": 0.05, "To Max": 0.6})
    l.new(speck.outputs["Distance"], sp.inputs[0])
    mx = n.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.inputs["B"].default_value = (0.38, 0.37, 0.33, 1)
    l.new(sp.outputs[0], mx.inputs["Factor"])
    l.new(ramp.outputs[0], mx.inputs["A"])
    l.new(mx.outputs["Result"], b.inputs["Base Color"])
    wet = node(n, "ShaderNodeMapRange", **{"From Min": 0.2, "From Max": 1.5, "To Min": 0.15, "To Max": 0.7})
    l.new(sep.outputs["Z"], wet.inputs[0])
    l.new(wet.outputs[0], b.inputs["Roughness"])
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.03)
    l.new(nzt.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


BASALT = basalt_material()


def basalt_outcrop(cx, cy, radius, hmax, tilt, seed):
    """A cluster of hexagonal basalt columns, stepped and broken, like the Antrim or Mayo coast."""
    random.seed(seed)
    s = 0.42
    verts, faces = [], []
    for i in range(-int(radius / s) - 1, int(radius / s) + 2):
        for j in range(-int(radius / s) - 1, int(radius / s) + 2):
            x = cx + (i + 0.5 * (j % 2)) * s
            y = cy + j * s * 0.866
            d = math.hypot(x - cx, y - cy) / radius
            if d > 1.0 + 0.2 * nz(x, y, 1.0, seed):
                continue
            top = H(x, y) - 0.2 + hmax * (1 - d ** 1.6) * (0.6 + 0.4 * random.random()) + 0.3 * nz(x, y, 0.8, seed + 1)
            if top < H(x, y) + 0.05:
                continue
            r = s * 0.5 * random.uniform(0.92, 1.0)
            base = len(verts)
            tz = top + (x - cx) * tilt
            for k in range(6):
                a = k / 6 * 2 * math.pi + random.uniform(-0.08, 0.08)
                verts.append((x + r * math.cos(a), y + r * math.sin(a), H(x, y) - 0.6))
            for k in range(6):
                a = k / 6 * 2 * math.pi + random.uniform(-0.08, 0.08)
                verts.append((x + r * math.cos(a) * 0.97, y + r * math.sin(a) * 0.97, tz + random.uniform(-0.04, 0.04)))
            for k in range(6):
                faces.append((base + k, base + (k + 1) % 6, base + 6 + (k + 1) % 6, base + 6 + k))
            faces.append(tuple(base + 6 + k for k in range(6)))
    o = mesh_obj(f"Basalt{seed}", verts, faces, BASALT, smooth_shade=False)
    bv = o.modifiers.new("Bevel", "BEVEL")
    bv.width = 0.025
    bv.segments = 2
    return o


basalt_outcrop(-13.5, 11.0, 4.5, 2.2, 0.06, 11)  # reef running into the surf beyond the stern
basalt_outcrop(-10.0, 24.0, 3.0, 1.5, 0.05, 12)
basalt_outcrop(-7.5, -6.0, 2.2, 0.9, 0.0, 13)  # low ledge near the water, foreground left
basalt_outcrop(-26.0, 62.0, 6.0, 4.5, 0.08, 14)  # headland stacks in the fog
basalt_outcrop(-40.0, 105.0, 5.0, 11.0, 0.04, 15)

# far headland cliff to the north-west, lost in fog
verts, faces = [], []
for j in range(41):
    for i in range(81):
        x, y = -90 + i * 2.0, 120 + j * 2.0
        z = smooth(-75, -55, x) * (11 + 5 * fbm(x, y, 0.05, 40.0)) * smooth(120, 132, y) * smooth(70, 30, x)
        verts.append((x, y, z + 3 * fbm(x, y, 0.3, 41.0)))
for j in range(40):
    for i in range(80):
        a = j * 81 + i
        faces.append((a, a + 1, a + 82, a + 81))
mesh_obj("Headland", verts, faces, BASALT)

# ================================================================ the galley: a clinker-built sea lord's ship, driven up the strand
SHIP = bpy.data.objects.new("Ship", None)
COL.objects.link(SHIP)
SHIP.location = (WRECK.x, WRECK.y, -0.55)
SHIP.rotation_euler = Euler((math.radians(14), math.radians(-6), math.radians(-28)), "XYZ")  # heeled toward the dunes, bow up the beach

LEN, BEAM, DEPTH, NSTRAKE = 17.0, 2.2, 1.6, 10


def half_breadth(s):
    return BEAM * max(0.0, 1 - abs(2 * s - 1) ** 2.3) ** 0.55


def sheer(s):
    return DEPTH + 1.0 * abs(2 * s - 1) ** 3.2


def hull_pt(s, g, side):
    th = g * math.pi / 2
    x = (s - 0.5) * LEN
    y = side * half_breadth(s) * math.sin(th) ** 0.7
    z = sheer(s) * (1 - math.cos(th)) ** 0.85
    return Vector((x, y, z))


HOLE = lambda s, g: (0.56 < s < 0.8 and 0.25 < g < 0.95 and
                     (s - 0.68) ** 2 / 0.012 + (g - 0.6) ** 2 / 0.09 + 0.25 * nz(s, g, 14.0, 2.0) < 1.0)


def strake(k, side):
    g0, g1 = k / NSTRAKE, (k + 1) / NSTRAKE + 0.012
    NS, NG = 90, 4
    verts, faces = [], []
    rows = []
    # broken planks: some strakes stop short where they sprang off the stem
    s_lo = 0.012 + (0.06 * random.random() if random.random() < 0.3 else 0.0)
    s_hi = 0.988 - (0.08 * random.random() if random.random() < 0.3 else 0.0)
    for i in range(NS + 1):
        s = s_lo + (s_hi - s_lo) * i / NS
        row = []
        for j in range(NG + 1):
            gl = j / NG
            g = g0 + (g1 - g0) * gl
            p = hull_pt(s, g, side)
            # clinker: each plank's lower edge stands proud of the one below
            pn = hull_pt(s, min(1, g + 0.01), side) - hull_pt(s, max(0, g - 0.01), side)
            out = Vector((0, side, 0)).cross(Vector((1, 0, 0))).cross(pn) if False else None
            nrm = Vector((0, side * math.cos(g * math.pi / 2), -math.sin(g * math.pi / 2) * 0.6)).normalized()
            p = p + nrm * (0.03 * (1 - gl) + 0.004 * nz(s * 40, g * 10, 1.0, k))
            row.append(len(verts))
            verts.append(tuple(p))
        rows.append((s, row))
    for i in range(NS):
        for j in range(NG):
            s = (rows[i][0] + rows[i + 1][0]) / 2
            g = g0 + (g1 - g0) * (j + 0.5) / NG
            if side == -1 and HOLE(s, g):
                continue
            if side == 1 and 0.62 < s < 0.74 and g > 0.55 + 0.15 * nz(s, 0, 20.0):  # far gunwale stove in
                continue
            a, b_ = rows[i][1][j], rows[i + 1][1][j]
            faces.append((a, b_, rows[i + 1][1][j + 1], rows[i][1][j + 1]) if side > 0 else (a, rows[i][1][j + 1], rows[i + 1][1][j + 1], b_))
    o = mesh_obj(f"Strake{k}{side}", verts, faces, TARRED, parent=SHIP)
    uv = o.data.uv_layers.new(name="UVMap")
    for poly in o.data.polygons:
        for li in poly.loop_indices:
            vi = o.data.loops[li].vertex_index
            uv.data[li].uv = ((vi // (NG + 1)) / NS * LEN, (vi % (NG + 1)) * 0.06)
    so = o.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = 0.03
    return o


random.seed(5)
NEAR_STRAKES = []
for side in (-1, 1):
    for k in range(NSTRAKE):
        o_ = strake(k, side)
        if side == -1 and k >= 6:
            NEAR_STRAKES.append(o_)

# broken plank ends sticking out of the hole, splintered
for q in range(9):
    s = 0.57 + 0.22 * random.random()
    g = 0.35 + 0.5 * random.random()
    p0 = hull_pt(s, g, -1)
    d = Vector((random.uniform(-0.6, 0.6), -random.uniform(0.2, 0.7), random.uniform(-0.5, 0.3))).normalized()
    sweep(f"Splinter{q}", [p0, p0 + d * random.uniform(0.3, 0.9)], 0.22, 0.03, Vector((0, 0, 1)), TARRED, jag=0.1, seed=q, parent=SHIP)

# keel, stem and stern posts rising high, frames inside, thwarts, gunwale, mast step
sweep("Keel", [hull_pt(s, 0, 1) - Vector((0, 0, 0.12)) for s in [0.03 + 0.94 * i / 20 for i in range(21)]], 0.2, 0.26, Vector((0, 0, 1)), TARRED, parent=SHIP)
for end, sgn in ((0.0, -1), (1.0, 1)):
    pts = []
    for i in range(16):
        a = i / 15
        x = sgn * (LEN / 2 - 0.2 + 1.3 * math.sin(a * 1.2))
        z = 0.1 + (sheer(end) + 0.9) * math.sin(a * math.pi / 2)
        pts.append(Vector((x, 0, z)))
    sweep(f"Post{sgn}", pts, 0.16, 0.24, Vector((0, 1, 0)), TARRED, parent=SHIP)
for fi in range(20):
    s = 0.07 + 0.86 * fi / 19
    for side in (-1, 1):
        pts = [hull_pt(s, g, side) - Vector((0, side * 0.05, -0.02)) for g in [i / 12 for i in range(13)]]
        if side == -1 and fi in (11, 12, 13, 14):
            pts = pts[:4] if fi % 2 else pts[:2] + pts[7:] if False else pts[:3]  # frames smashed at the hole
        if len(pts) > 1:
            sweep(f"Frame{fi}{side}", pts, 0.1, 0.09, Vector((1, 0, 0)), OAK, seed=fi * 3 + side, parent=SHIP)
for side in (-1, 1):
    sweep(f"Gunwale{side}", [hull_pt(s, 1.0, side) + Vector((0, side * 0.02, 0.04)) for s in [0.08 + 0.84 * i / 40 for i in range(41)]],
          0.12, 0.1, Vector((0, 0, 1)), OAK, parent=SHIP)
    # oar ports / tholes along the gunwale
    for ti in range(12):
        s = 0.2 + 0.6 * ti / 11
        p = hull_pt(s, 1.0, side) + Vector((0, side * 0.02, 0.12))
        tube(f"Thole{side}{ti}", [p, p + Vector((0, 0, 0.18))], 0.025, OAK, segs=8, parent=SHIP)
for ti in range(9):
    s = 0.22 + 0.56 * ti / 8
    if ti in (3,):
        continue  # one thwart torn out
    a, b2 = hull_pt(s, 0.82, -1), hull_pt(s, 0.82, 1)
    sweep(f"Thwart{ti}", [a + Vector((0, 0.1, 0)), b2 - Vector((0, 0.1, 0))], 0.26, 0.06, Vector((0, 0, 1)), PINE, seed=ti, parent=SHIP)
# the mast: snapped two metres up, the rest lies on the sand with the yard
mast_base = Vector(((0.45 - 0.5) * LEN, 0, 0.25))
tube("MastStump", [mast_base, mast_base + Vector((0.05, 0.03, 2.3))], 0.15, PINE, segs=16, taper=0.05, parent=SHIP)
for k in range(5):  # jagged break
    a = k / 5 * 2 * math.pi
    p = mast_base + Vector((0.05 + 0.1 * math.cos(a), 0.03 + 0.1 * math.sin(a), 2.3))
    sweep(f"MastSplinter{k}", [p, p + Vector((0.02 * math.cos(a), 0.02 * math.sin(a), random.uniform(0.15, 0.45)))], 0.05, 0.04, Vector((1, 0, 0)), PINE, jag=0.05, parent=SHIP)
_bm = bmesh.new()
bmesh.ops.create_uvsphere(_bm, u_segments=6, v_segments=4, radius=0.018)
RIVET_ME = bpy.data.meshes.new("Rivet")
_bm.to_mesh(RIVET_ME)
_bm.free()
RIVET_ME.materials.append(RUST)
# iron rivets (clench nails) in rows down each plank land, rust running below them
for side in (-1, 1):
    for k in range(1, NSTRAKE):
        for i in range(70):
            s = 0.06 + 0.88 * i / 69
            g = k / NSTRAKE
            if side == -1 and HOLE(s, g):
                continue
            if random.random() < 0.15:
                continue
            p = hull_pt(s, g, side)
            nrm = Vector((0, side * math.cos(g * math.pi / 2), -math.sin(g * math.pi / 2) * 0.6)).normalized()
            r = link_obj("Rivet", RIVET_ME, SHIP)
            r.location = p + nrm * 0.045
            if random.random() < 0.12:  # rust streak under the rivet
                st = mesh_obj("Streak", [tuple(p + nrm * 0.036 + Vector((-0.02, 0, 0))), tuple(p + nrm * 0.036 + Vector((0.02, 0, 0))),
                                         tuple(p + nrm * 0.03 + Vector((0.01, 0, -0.35 * random.random() - 0.1))), tuple(p + nrm * 0.03 + Vector((-0.01, 0, -0.3)))],
                              [(0, 1, 2, 3)], RUST, parent=SHIP)

# ================================================================ the fallen mast, yard and sail on the sand, oars, rigging
def to_world(p):
    return SHIP.matrix_world @ p


bpy.context.view_layer.update()
mast_top_w = to_world(mast_base + Vector((0.05, 0.03, 2.3)))
yard_a = to_world(hull_pt(0.36, 1.0, -1)) + Vector((0, 0, 0.12))
yard_b = Vector((WRECK.x + 1.2, WRECK.y - 7.2, 0))
yard_b.z = H(yard_b.x, yard_b.y) + 0.12
yard = tube("Yard", [yard_a.lerp(yard_b, i / 20) for i in range(21)], 0.1, PINE, segs=14, taper=0.3)
m_a = Vector((WRECK.x + 0.4, WRECK.y - 1.6, 0))
m_b = Vector((WRECK.x + 1.6, WRECK.y - 9.8, 0))
m_a.z, m_b.z = H(m_a.x, m_a.y) + 0.9, H(m_b.x, m_b.y) + 0.14
mast = tube("MastFallen", [m_a.lerp(m_b, i / 20) for i in range(21)], 0.14, PINE, segs=16, taper=0.35)
# barrel under the sail so it doesn't lie flat
CLOTH_COLLIDE = [yard, mast] + NEAR_STRAKES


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
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.012 * scale, major_segments=40, minor_segments=6, location=(0, 0, z))
        hp = bpy.context.object
        hp.data.materials.append(RUST if t in (0.1, 0.9) else IRON)
        hp.parent = o
    return o


bl = Vector((WRECK.x - 1.2, WRECK.y - 5.2, 0))
CLOTH_COLLIDE.append(barrel("BarrelUnderSail", (bl.x, bl.y, H(bl.x, bl.y) + 0.2), (math.radians(90), 0, 0.4)))


# ---------------- cloth: built from a flat grid and simulated
def cloth_grid(name, w, h, step, origin, tear=None, rot=0.0):
    nx, ny = int(w / step), int(h / step)
    verts, faces, uvs = [], [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, v = i * step, j * step
            x, y = u * math.cos(rot) - v * math.sin(rot), u * math.sin(rot) + v * math.cos(rot)
            verts.append((origin.x + x, origin.y + y, origin.z + 0.02 * nz(u, v, 2.0, 7.0)))
            uvs.append((u, v))
    for j in range(ny):
        for i in range(nx):
            u, v = (i + 0.5) * step, (j + 0.5) * step
            if tear and tear(u, v):
                continue
            a = j * (nx + 1) + i
            faces.append((a, a + 1, a + nx + 2, a + nx + 1))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            uvl.data[li].uv = uvs[me.loops[li].vertex_index]
    o = link_obj(name, me)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for _ in range(3):  # ragged, not stepped, torn edges
        newp = {}
        for v in bm.verts:
            if v.is_boundary:
                nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
                if len(nb) == 2:
                    newp[v] = v.co * 0.4 + (nb[0].co + nb[1].co) * 0.3
        for v, c in newp.items():
            v.co = c
    bm.to_mesh(me)
    bm.free()
    return o


def simulate(o, frames, mass, tension, bending, colliders, pin=None, ground=True):
    path = os.path.join(CACHE, o.name + ".json")
    if os.path.exists(path):
        with open(path) as fh:
            co = json.load(fh)
        if len(co) == len(o.data.vertices):
            for v, c in zip(o.data.vertices, co):
                v.co = c
            return
    gp = None
    if ground:  # coarse proxy of the beach under the cloth
        c = sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices)
        gv, gf = [], []
        for j in range(41):
            for i in range(41):
                x, y = c.x - 6 + i * 0.3, c.y - 6 + j * 0.3
                gv.append((x, y, H(x, y)))
        for j in range(40):
            for i in range(40):
                a = j * 41 + i
                gf.append((a, a + 1, a + 42, a + 41))
        gp = mesh_obj("GroundProxy", gv, gf)
        colliders = colliders + [gp]
    for c_ in colliders:
        if not any(md.type == "COLLISION" for md in c_.modifiers):
            c_.modifiers.new("Collision", "COLLISION")
            c_.collision.thickness_outer = 0.01
            c_.collision.cloth_friction = 20
    cm_ = o.modifiers.new("Cloth", "CLOTH")
    s = cm_.settings
    if pin:
        vg = o.vertex_groups.new(name="pin")
        vg.add([i for i, v in enumerate(o.data.vertices) if pin(v.co)], 1.0, "REPLACE")
        s.vertex_group_mass = "pin"
    s.quality = 6
    s.mass = mass
    s.tension_stiffness = s.compression_stiffness = tension
    s.shear_stiffness = tension * 0.6
    s.bending_stiffness = bending
    s.air_damping = 2.0
    cm_.collision_settings.distance_min = 0.008
    cm_.collision_settings.use_self_collision = True
    cm_.collision_settings.self_distance_min = 0.006
    cm_.point_cache.frame_end = frames
    sc.frame_start, sc.frame_end = 1, frames
    for f in range(1, frames + 1):
        sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    co = [v.co.copy() for v in o.evaluated_get(dg).data.vertices]
    o.modifiers.remove(cm_)
    for v, c in zip(o.data.vertices, co):
        v.co = c
    with open(path, "w") as fh:
        json.dump([list(c) for c in co], fh)
    sc.frame_set(1)
    if gp:
        bpy.data.objects.remove(gp)


def sail_material():
    """Wool sail: faded oxblood and undyed stripes, patched, stained by salt and tar."""
    m, n, l = mat("Sail")
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    sepu = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["UV"], sepu.inputs[0])
    stripes = node(n, "ShaderNodeMath")
    stripes.operation = "PINGPONG"
    stripes.inputs[1].default_value = 0.55
    l.new(sepu.outputs["X"], stripes.inputs[0])
    st = node(n, "ShaderNodeMapRange", **{"From Min": 0.26, "From Max": 0.29})
    l.new(stripes.outputs[0], st.inputs[0])
    c = n.new("ShaderNodeMix")
    c.data_type = "RGBA"
    c.inputs["A"].default_value = (0.3, 0.27, 0.22, 1)  # undyed wool
    c.inputs["B"].default_value = (0.16, 0.075, 0.06, 1)  # madder, faded oxblood (red, not orange)
    l.new(st.outputs[0], c.inputs["Factor"])
    stain = node(n, "ShaderNodeTexNoise", Scale=1.5, Detail=8.0)
    l.new(tc.outputs["UV"], stain.inputs["Vector"])
    smr = node(n, "ShaderNodeMapRange", **{"From Min": 0.35, "From Max": 0.7, "To Max": 0.85})
    l.new(stain.outputs["Fac"], smr.inputs[0])
    c2 = n.new("ShaderNodeMix")
    c2.data_type = "RGBA"
    c2.blend_type = "MULTIPLY"
    c2.inputs["B"].default_value = (0.25, 0.22, 0.17, 1)
    l.new(smr.outputs[0], c2.inputs["Factor"])
    l.new(c.outputs["Result"], c2.inputs["A"])
    # square patches sewn over old tears
    pv = node(n, "ShaderNodeTexVoronoi", Scale=0.8)
    pv.distance = "CHEBYCHEV"
    l.new(tc.outputs["UV"], pv.inputs["Vector"])
    pr = node(n, "ShaderNodeMapRange", **{"From Min": 0.2, "From Max": 0.19})
    l.new(pv.outputs["Distance"], pr.inputs[0])
    c3 = n.new("ShaderNodeMix")
    c3.data_type = "RGBA"
    c3.inputs["B"].default_value = (0.25, 0.23, 0.2, 1)
    l.new(pr.outputs[0], c3.inputs["Factor"])
    l.new(c2.outputs["Result"], c3.inputs["A"])
    l.new(c3.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    b.inputs["Sheen Weight"].default_value = 0.5
    wv = node(n, "ShaderNodeTexWave", Scale=180.0)
    l.new(tc.outputs["UV"], wv.inputs["Vector"])
    bp = node(n, "ShaderNodeBump", Strength=0.2)
    l.new(wv.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


SAIL = sail_material()
TARPM = simple_mat("TarpUndyed", (0.11, 0.1, 0.085, 1), 0.85, bump=0.3, bscale=40, var=0.5)  # plain undyed cloth, soaked


def sail_tear(u, v):
    if math.hypot(u - 3.6, v - 1.4) < 0.55 + 0.2 * nz(u, v, 3.0):
        return True
    if u > 5.6 - 0.4 * abs(fbm(0, v, 1.5, 3.0)):
        return True
    return abs(u - 1.2 - 0.3 * nz(0, v, 2.0)) < 0.05 and v > 2.4


_yd = (yard_b - yard_a)
_yang = math.atan2(_yd.y, _yd.x)
_perp = Vector((-math.sin(_yang), math.cos(_yang), 0))
_org = yard_a - _perp * 2.4 + Vector((0, 0, 0))
_org.z = yard_a.z + 0.35
sail = cloth_grid("Sail", 6.2, 4.6, 0.07, _org, sail_tear, rot=_yang)
simulate(sail, 90, 0.6, 15, 0.4, CLOTH_COLLIDE)
so = sail.modifiers.new("Solid", "SOLIDIFY")
so.thickness = 0.006
ss = sail.modifiers.new("Sub", "SUBSURF")
ss.levels = ss.render_levels = 1
for p in sail.data.polygons:
    p.use_smooth = True
sail.data.materials.append(SAIL)

# rigging: shrouds from the stump and the stem post, slack lines draped to the sand
bpy.context.view_layer.update()
stem_top = to_world(Vector((LEN / 2 + 0.9, 0, sheer(1.0) + 0.9)))
stern_top = to_world(Vector((-LEN / 2 - 0.9, 0, sheer(0.0) + 0.9)))
for gs in (0.3, 0.6):
    for side in (-1, 1):
        a = to_world(hull_pt(gs, 1.0, side))
        curve_obj("Shroud", catenary(mast_top_w, a, 0.25), 0.012, TARROPE)
curve_obj("Forestay", catenary(mast_top_w, stem_top, 0.6), 0.014, TARROPE)
for k in range(5):  # loose lines across the beach to the yard and the sail
    a = to_world(hull_pt(0.3 + 0.1 * k, 1.0, -1))
    bpt = yard_a.lerp(yard_b, k / 4)
    pts = catenary(a, bpt, 1.5)
    pts = [Vector((p.x, p.y, max(p.z, H(p.x, p.y) + 0.02))) for p in pts]
    curve_obj("Line", pts, 0.011, ROPE)


def oar(name, a, b, blade=True):
    o = tube(name, [a.lerp(b, i / 8) for i in range(9)], 0.04, PINE, segs=10, taper=0.1)
    if blade:
        d = (b - a).normalized()
        side = d.cross(Vector((0, 0, 1))).normalized()
        c = b + d * 0.35
        bm_ = [b, c + d * 0.4, b + side * 0.09, c + side * 0.11 + d * 0.3]
        mesh_obj(name + "Blade", [tuple(b + side * 0.03), tuple(b - side * 0.03), tuple(c + d * 0.4 - side * 0.09),
                                  tuple(c + d * 0.4 + side * 0.09)], [(0, 1, 2, 3)], PINE)
        bl_ = bpy.data.objects[name + "Blade"]
        sl = bl_.modifiers.new("S", "SOLIDIFY")
        sl.thickness = 0.025
    return o


# oars scattered down the debris trail from the hole to the waterline
random.seed(77)
for k in range(9):
    c = Vector((WRECK.x - 3.0 + random.uniform(-3, 3), WRECK.y - 3 + k * 1.2 + random.uniform(-1, 1), 0))
    a = random.uniform(0, math.pi)
    d = Vector((math.cos(a), math.sin(a), 0))
    p0, p1 = c - d * 1.6, c + d * 1.6
    p0.z, p1.z = H(p0.x, p0.y) + 0.04, H(p1.x, p1.y) + 0.04
    if p0.x < -9 and p1.x < -9:
        continue
    oar(f"Oar{k}", p0, p1, blade=random.random() > 0.25)

# ================================================================ cargo spilled from the hole: casks, crates, sacks, a sea chest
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
            bpy.ops.mesh.primitive_cube_add(size=1, location=o)
            bd = bpy.context.object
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
random.seed(99)
debris = []
for k in range(60):
    t = random.random()
    # the trail: from the hole, spreading down toward the water and along the strandline
    base = Vector((WRECK.x + 1.0, WRECK.y - 1.0, 0)).lerp(Vector((-7.5, WRECK.y + 6.0, 0)), t)
    p = base + Vector((random.gauss(0, 1.4), random.gauss(0, 1.8), 0))
    kind = random.random()
    z = H(p.x, p.y)
    if kind < 0.4:
        barrel(f"Cask{k}", (p.x, p.y, z + 0.25 * random.uniform(0.7, 1.0)), (math.radians(90) if random.random() > 0.3 else 0.02, 0, random.uniform(0, 6.28)),
               scale=random.uniform(0.6, 1.0), burst=random.random() < 0.3)
    elif kind < 0.65:
        crate(f"Crate{k}", (p.x, p.y, z + 0.08), (random.uniform(-0.15, 0.15), random.uniform(-0.2, 0.2), random.uniform(0, 6.28)),
              size=(random.uniform(0.5, 0.9), random.uniform(0.4, 0.6), random.uniform(0.3, 0.5)), broken=random.random() < 0.4)
    elif kind < 0.85:
        sack(f"Sack{k}", (p.x, p.y, z + 0.08), (random.uniform(0.5, 0.8), random.uniform(0.35, 0.5), random.uniform(0.3, 0.45)))
    else:  # loose planks and a broken spar
        a = random.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), 0)) * random.uniform(0.8, 2.2)
        sweep(f"Plank{k}", [Vector((p.x, p.y, z + 0.03)), Vector((p.x + d.x, p.y + d.y, H(p.x + d.x, p.y + d.y) + 0.03))], 0.22, 0.03,
              Vector((0, 0, 1)), TARRED, jag=0.15, seed=k)
# casks bobbing in the surf
for k in range(4):
    p = Vector((-11.5 - random.uniform(0, 6), WRECK.y + random.uniform(-6, 10), 0))
    barrel(f"FloatCask{k}", (p.x, p.y, 0.05), (math.radians(80), random.uniform(-0.3, 0.3), random.uniform(0, 6.28)), scale=0.8)

# ================================================================ marram on the dunes (scattered clumps), wrack, driftwood, gulls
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


m, n, l = mat("Marram")
b = n["Principled BSDF"]
oi = n.new("ShaderNodeObjectInfo")
pi_ = n.new("ShaderNodeParticleInfo")
rr = n.new("ShaderNodeValToRGB")
rr.color_ramp.elements[0].color = (0.24, 0.27, 0.16, 1)  # grey-green living blades
rr.color_ramp.elements[1].color = (0.46, 0.38, 0.22, 1)  # bleached straw
e = rr.color_ramp.elements.new(0.55)
e.color = (0.33, 0.31, 0.2, 1)
l.new(pi_.outputs["Random"], rr.inputs[0])
tcg = n.new("ShaderNodeTexCoord")
sepg = n.new("ShaderNodeSeparateXYZ")
l.new(tcg.outputs["Object"], sepg.inputs[0])
tipm = node(n, "ShaderNodeMapRange", **{"From Min": 0.3, "From Max": 0.9, "To Max": 0.6})
l.new(sepg.outputs["Z"], tipm.inputs[0])
tipc = n.new("ShaderNodeMix")
tipc.data_type = "RGBA"
tipc.inputs["B"].default_value = (0.5, 0.43, 0.3, 1)  # dead tips
l.new(tipm.outputs[0], tipc.inputs["Factor"])
l.new(rr.outputs[0], tipc.inputs["A"])
l.new(tipc.outputs["Result"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.5
tr = n.new("ShaderNodeBsdfTranslucent")
l.new(tipc.outputs["Result"], tr.inputs["Color"])
msh = n.new("ShaderNodeMixShader")
msh.inputs["Fac"].default_value = 0.25
l.new(b.outputs[0], msh.inputs[1])
l.new(tr.outputs[0], msh.inputs[2])
l.new(msh.outputs[0], n["Material Output"].inputs["Surface"])
GRASS = m
clumps = [grass_clump(f"Clump{k}", 26, 0.45, 0.95, 0.12, k) for k in range(5)]
gcol = bpy.data.collections.new("GrassClumps")
COL.children.link(gcol)
for c_ in clumps:
    COL.objects.unlink(c_)
    gcol.objects.link(c_)
    c_.location = (0, 0, 0)
    c_.hide_render = False

# emitter: a dune-only copy of the land near the camera, density by height and off the path
dv, df, dw = [], [], []
NXD, NYD = 220, 260
for j in range(NYD + 1):
    y = -30 + 95 * (j / NYD) ** 1.5
    for i in range(NXD + 1):
        x = -1 + 60 * i / NXD
        dv.append((x, y, H(x, y)))
        on_path = 1 - smooth(0.8, 2.5, abs(x - path_center(y)))
        camp = 1 - smooth(1.5, 3.0, math.hypot(x - CAMP.x, y - CAMP.y))
        dens = smooth(0.75, 1.8, H(x, y)) * (1 - on_path) * (1 - camp) * smooth(-0.4, 0.3, fbm(x, y, 0.25, 30.0))
        dw.append(dens)
for j in range(NYD):
    for i in range(NXD):
        a = j * (NXD + 1) + i
        df.append((a, a + 1, a + NXD + 2, a + NXD + 1))
dunes = mesh_obj("DuneEmitter", dv, df)
vg = dunes.vertex_groups.new(name="dens")
for i, w in enumerate(dw):
    vg.add([i], w, "REPLACE")
psm = dunes.modifiers.new("Grass", "PARTICLE_SYSTEM")
ps = dunes.particle_systems[0]
pset = ps.settings
pset.type = "HAIR"
pset.count = int(os.environ.get("GRASS", "90000"))
pset.hair_length = 1.0
pset.render_type = "COLLECTION"
pset.instance_collection = gcol
pset.use_collection_pick_random = True
pset.particle_size = 1.0
pset.size_random = 0.6
pset.use_rotations = True
pset.rotation_mode = "OB_Z"
pset.phase_factor_random = 2.0
pset.use_emit_random = True
ps.vertex_group_density = "dens"
dunes.show_instancer_for_render = False
bpy.context.view_layer.layer_collection.children[gcol.name].exclude = True

# wrack along the strandline: heaps of kelp and bladderwrack, olive-brown and black, glossy
km = simple_mat("Wrack", (0.045, 0.04, 0.015, 1), 0.3, coat=0.3, bump=0.8, bscale=25, var=0.5)
km2 = simple_mat("Kelp", (0.07, 0.055, 0.02, 1), 0.25, coat=0.4, bump=0.3, bscale=10, var=0.3)
heap_meshes = []
for k in range(8):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    for v in bm.verts:
        p = v.co.copy()
        d = 1 + 0.45 * noise.noise(p * 2.5 + Vector((k * 5.0, 0, 0))) + 0.25 * noise.noise(p * 8 + Vector((0, k, 3)))
        v.co = Vector((p.x * d, p.y * 0.6 * d, max(-0.1, p.z) * 0.28 * d))
    me = bpy.data.meshes.new(f"WrackHeap{k}")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(km)
    heap_meshes.append(me)
random.seed(5)
for k in range(260):
    y = random.uniform(-28, 70)
    x = -4.2 + 0.8 * math.sin(y * 0.2) + random.gauss(0, 0.5)
    sz = random.uniform(0.08, 0.45)
    o = link_obj("Wrack", random.choice(heap_meshes))
    o.scale = (sz, sz * random.uniform(0.6, 1.3), sz)
    o.rotation_euler = (0, 0, random.uniform(0, 6.28))
    o.location = (x, y, H(x, y) - sz * 0.03)
for k in range(70):  # kelp stipes with holdfasts lying loose, as ribbons with width
    y = random.uniform(-25, 40)
    x = -4.5 + random.gauss(0, 1.2)
    a = random.uniform(0, 6.28)
    pts, px, py = [], x, y
    for s in range(14):
        a += random.uniform(-0.4, 0.4)
        px += math.cos(a) * 0.12
        py += math.sin(a) * 0.12
        pts.append(Vector((px, py, H(px, py) + 0.03)))
    curve_obj("Stipe", pts, 0.012, km2)
    hf = pts[0]
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.06, location=hf)
    bpy.context.object.data.materials.append(km2)
    cu = bpy.data.curves.new("Frond", "CURVE")  # the blade: a wide flat ribbon at the far end
    cu.dimensions = "3D"
    cu.extrude = 0.08
    cu.twist_mode = "Z_UP"
    sp = cu.splines.new("POLY")
    fpts = []
    for s in range(10):
        a += random.uniform(-0.3, 0.3)
        px += math.cos(a) * 0.12
        py += math.sin(a) * 0.12
        fpts.append((px, py, H(px, py) + 0.02))
    sp.points.add(len(fpts) - 1)
    for p, q in zip(sp.points, fpts):
        p.co = (*q, 1)
    cu.materials.append(km2)
    link_obj("Frond", cu)

# silvered driftwood logs and roots on the upper beach
random.seed(8)
for k in range(18):
    y = random.uniform(-26, 55)
    x = random.uniform(-2.5, 3.0)
    a = random.uniform(0, 6.28)
    L = random.uniform(1.2, 4.5)
    d = Vector((math.cos(a), math.sin(a), 0))
    pts = []
    for s in range(10):
        p = Vector((x, y, 0)) + d * L * s / 9 + Vector((-d.y, d.x, 0)) * 0.15 * math.sin(s * 0.9 + k)
        p.z = H(p.x, p.y) + 0.06
        pts.append(p)
    tube(f"Drift{k}", pts, random.uniform(0.06, 0.18), DRIFT, segs=10, taper=0.5, rough=0.25)

# pebbles and cobbles in drifts on the upper strand
pm = simple_mat("Pebble", (0.1, 0.1, 0.1, 1), 0.35, bump=0.2, bscale=50, var=0.9)
pmeshes = []
for k in range(8):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        p = v.co.copy()
        d = 1 + 0.15 * noise.noise(p * 2 + Vector((k, 0, 0)))
        v.co = Vector((p.x * d, p.y * 0.75 * d, p.z * 0.45 * d))
    me = bpy.data.meshes.new(f"Peb{k}")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(pm)
    pmeshes.append(me)
random.seed(4)
for k in range(26000):
    y = -16 + 52 * random.random() ** 1.8
    x = random.uniform(-6, 6.5)
    band_ = math.exp(-((x - (-1.0 + 0.6 * math.sin(y * 0.15))) / 0.9) ** 2)
    if random.random() > 0.15 + 0.85 * band_:
        continue
    s = 0.02 + 0.07 * random.random() ** 2.5
    o = link_obj("Peb", random.choice(pmeshes))
    o.scale = (s, s, s)
    o.rotation_euler = (0, 0, random.uniform(0, 6.28))
    o.location = (x, y, H(x, y) - s * 0.2)

# shells: blue-black mussels, pale limpets and cockles, thick on the strandline
MUSSEL = simple_mat("Mussel", (0.02, 0.025, 0.04, 1), 0.25, coat=0.5, bump=0.2, bscale=80)
LIMPET = simple_mat("Limpet", (0.45, 0.42, 0.36, 1), 0.6, bump=0.5, bscale=60, var=0.4)
shell_meshes = []
for k, (mt, sx, sy, sz) in enumerate(((MUSSEL, 1.0, 0.45, 0.25), (LIMPET, 1.0, 0.85, 0.45), (LIMPET, 1.0, 0.95, 0.3))):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sy, max(0.0, v.co.z) * sz))
    me = bpy.data.meshes.new(f"Shell{k}")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mt)
    shell_meshes.append(me)
random.seed(12)
for k in range(5000):
    y = -16 + 50 * random.random() ** 1.6
    x = -3.8 + 0.8 * math.sin(y * 0.2) + random.gauss(0, 1.1) if random.random() < 0.7 else random.uniform(-6, 5)
    sz = random.uniform(0.012, 0.03)
    o = link_obj("Shell", random.choice(shell_meshes))
    o.scale = (sz, sz, sz)
    o.rotation_euler = (random.uniform(-0.4, 0.4), random.uniform(-0.4, 0.4), random.uniform(0, 6.28))
    o.location = (x, y, H(x, y) - sz * 0.1)

# gulls: a few over the surf, one on the stem post
gm = simple_mat("Gull", (0.55, 0.56, 0.57, 1), 0.7)
for k in range(7):
    c = Vector((random.uniform(-25, 5), random.uniform(10, 50), random.uniform(5, 14)))
    span = 0.55
    a = random.uniform(0.2, 0.5)
    pts = [(-span, 0, span * math.sin(a) * 0.6), (-span * 0.4, 0.04, span * 0.25), (0, 0.1, 0), (span * 0.4, 0.04, span * 0.25), (span, 0, span * math.sin(a) * 0.6),
           (span * 0.4, -0.08, span * 0.22), (0, -0.12, 0), (-span * 0.4, -0.08, span * 0.22)]
    o = mesh_obj(f"Gull{k}", pts, [(0, 1, 6, 7), (1, 2, 6), (2, 3, 6), (3, 4, 5, 6)], gm, smooth_shade=False)
    o.location = c
    o.rotation_euler = (0, 0, random.uniform(0, 6.28))

# ================================================================ the castaway's camp: fire, lean-to, salvage
cz = H(CAMP.x, CAMP.y)
STONE = simple_mat("Hearthstone", (0.12, 0.115, 0.11, 1), 0.6, bump=0.5, bscale=20, var=0.6)
for k in range(11):  # ring of beach stones
    a = k / 11 * 2 * math.pi
    p = Vector((CAMP.x + 0.55 * math.cos(a), CAMP.y + 0.55 * math.sin(a), 0))
    o = link_obj("Hearth", random.choice(pmeshes))
    o.data = o.data.copy()
    o.data.materials[0] = STONE
    s = random.uniform(0.1, 0.16)
    o.scale = (s, s, s * 1.4)
    o.location = (p.x, p.y, H(p.x, p.y) + 0.02)
# logs, crossed, charred at the ends
CHAR = simple_mat("Char", (0.015, 0.013, 0.012, 1), 0.9, bump=0.8, bscale=40)
for k in range(6):
    a = k / 6 * 2 * math.pi + 0.3
    p0 = Vector((CAMP.x + 0.45 * math.cos(a), CAMP.y + 0.45 * math.sin(a), cz + 0.05))
    p1 = Vector((CAMP.x + 0.05 * math.cos(a), CAMP.y + 0.05 * math.sin(a), cz + 0.3))
    tube(f"Log{k}", [p0.lerp(p1, i / 6) for i in range(7)], 0.045, DRIFT if k % 2 else CHAR, segs=8, taper=0.3)
# embers: glowing bed
EMB, en, el = mat("Embers")
eb = en["Principled BSDF"]
eb.inputs["Base Color"].default_value = (0.02, 0.015, 0.01, 1)
evn = node(en, "ShaderNodeTexVoronoi", Scale=30.0)
etc = en.new("ShaderNodeTexCoord")
el.new(etc.outputs["Object"], evn.inputs["Vector"])
emr = node(en, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 0.1, "To Max": 25.0})
el.new(evn.outputs["Distance"], emr.inputs[0])
eb.inputs["Emission Color"].default_value = (1.0, 0.32, 0.06, 1)
el.new(emr.outputs[0], eb.inputs["Emission Strength"])
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.32, location=(CAMP.x, CAMP.y, cz - 0.08))
bed = bpy.context.object
bed.scale = (1, 1, 0.3)
bed.data.materials.append(EMB)
# flames: emissive tongues with a noise-cut alpha, plus a warm light
FL, fn, fl_ = mat("Flame")
fo = fn["Material Output"]
fn.remove(fn["Principled BSDF"])
emi = node(fn, "ShaderNodeEmission", Strength=7.0)
emi.inputs["Color"].default_value = (1.0, 0.36, 0.07, 1)
trp = fn.new("ShaderNodeBsdfTransparent")
ftc = fn.new("ShaderNodeTexCoord")
fns = node(fn, "ShaderNodeTexNoise", Scale=5.0, Detail=6.0)
fmp = fn.new("ShaderNodeMapping")
fmp.inputs["Scale"].default_value = (2.0, 2.0, 0.7)
fl_.new(ftc.outputs["Object"], fmp.inputs[0])
fl_.new(fmp.outputs[0], fns.inputs["Vector"])
fsp = fn.new("ShaderNodeSeparateXYZ")
fl_.new(ftc.outputs["Generated"], fsp.inputs[0])
fz = node(fn, "ShaderNodeMath")
fz.operation = "SUBTRACT"
fl_.new(fns.outputs["Fac"], fz.inputs[0])
fzz = node(fn, "ShaderNodeMath")
fzz.operation = "MULTIPLY"
fzz.inputs[1].default_value = 0.55
fl_.new(fsp.outputs["Z"], fzz.inputs[0])
fl_.new(fzz.outputs[0], fz.inputs[1])
fcut = node(fn, "ShaderNodeMapRange", **{"From Min": 0.2, "From Max": 0.28})
fl_.new(fz.outputs[0], fcut.inputs[0])
fmx = fn.new("ShaderNodeMixShader")
fl_.new(fcut.outputs[0], fmx.inputs["Fac"])
fl_.new(trp.outputs[0], fmx.inputs[1])
fl_.new(emi.outputs[0], fmx.inputs[2])
fl_.new(fmx.outputs[0], fo.inputs["Surface"])
for k in range(6):
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.11 - 0.015 * k, depth=0.5 - 0.06 * k,
                                    location=(CAMP.x + 0.1 * math.cos(k * 2), CAMP.y + 0.1 * math.sin(k * 2), cz + 0.24))
    fo_ = bpy.context.object
    fo_.rotation_euler = (random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), k)
    fo_.data.materials.append(FL)
    fo_.visible_shadow = False
lt = bpy.data.lights.new("Fire", "POINT")
lt.energy = 220
lt.color = (1.0, 0.5, 0.2)
lt.shadow_soft_size = 0.25
lo = link_obj("Fire", lt)
lo.location = (CAMP.x, CAMP.y, cz + 0.45)
# smoke: a leaning column of thin volume, torn by the wind
bpy.ops.mesh.primitive_cube_add(size=1, location=(CAMP.x + 1.2, CAMP.y + 2.0, cz + 3.5))
smk = bpy.context.object
smk.scale = (2.6, 4.5, 6.5)
SM, sn, sl_ = mat("Smoke")
sn.remove(sn["Principled BSDF"])
vp = sn.new("ShaderNodeVolumePrincipled")
vp.inputs["Color"].default_value = (0.5, 0.5, 0.52, 1)
stc = sn.new("ShaderNodeTexCoord")
sxyz = sn.new("ShaderNodeSeparateXYZ")
sl_.new(stc.outputs["Object"], sxyz.inputs[0])
# plume axis bends downwind with height: distance from the leaning line
lean_x = node(sn, "ShaderNodeMath")
lean_x.operation = "MULTIPLY_ADD"
lean_x.inputs[1].default_value = -0.35
sl_.new(sxyz.outputs["Z"], lean_x.inputs[0])
sl_.new(sxyz.outputs["X"], lean_x.inputs[2])
lean_y = node(sn, "ShaderNodeMath")
lean_y.operation = "MULTIPLY_ADD"
lean_y.inputs[1].default_value = -0.55
sl_.new(sxyz.outputs["Z"], lean_y.inputs[0])
sl_.new(sxyz.outputs["Y"], lean_y.inputs[2])
cxy = sn.new("ShaderNodeCombineXYZ")
sl_.new(lean_x.outputs[0], cxy.inputs[0])
sl_.new(lean_y.outputs[0], cxy.inputs[1])
rad = node(sn, "ShaderNodeVectorMath")
rad.operation = "LENGTH"
sl_.new(cxy.outputs[0], rad.inputs[0])
width = node(sn, "ShaderNodeMapRange", **{"From Min": -0.5, "From Max": 0.5, "To Min": 0.05, "To Max": 0.48})
sl_.new(sxyz.outputs["Z"], width.inputs[0])
core = node(sn, "ShaderNodeMath")
core.operation = "DIVIDE"
sl_.new(rad.outputs["Value"], core.inputs[0])
sl_.new(width.outputs[0], core.inputs[1])
fall = node(sn, "ShaderNodeMapRange", **{"From Min": 1.0, "From Max": 0.0})
sl_.new(core.outputs[0], fall.inputs[0])
snz = node(sn, "ShaderNodeTexNoise", Scale=2.5, Detail=8.0, Distortion=3.0)
sl_.new(stc.outputs["Object"], snz.inputs["Vector"])
sden = node(sn, "ShaderNodeMath")
sden.operation = "MULTIPLY"
sl_.new(fall.outputs[0], sden.inputs[0])
sl_.new(snz.outputs["Fac"], sden.inputs[1])
fade = node(sn, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": -0.5, "To Max": 0.9})
sl_.new(sxyz.outputs["Z"], fade.inputs[0])
sd2 = node(sn, "ShaderNodeMath")
sd2.operation = "MULTIPLY"
sl_.new(sden.outputs[0], sd2.inputs[0])
sl_.new(fade.outputs[0], sd2.inputs[1])
sl_.new(sd2.outputs[0], vp.inputs["Density"])
sl_.new(vp.outputs[0], sn["Material Output"].inputs["Volume"])
str_ = sn.new("ShaderNodeBsdfTransparent")
sl_.new(str_.outputs[0], sn["Material Output"].inputs["Surface"])
smk.data.materials.append(SM)
smk.visible_shadow = False

# lean-to: two oars driven into the sand, a ridge pole, a scrap of the sail stretched over and weighted with stones
la, lb = Vector((CAMP.x + 2.3, CAMP.y + 0.4, 0)), Vector((CAMP.x + 2.0, CAMP.y - 1.5, 0))
for p in (la, lb):
    p.z = H(p.x, p.y)
    oar("LeanOar", Vector((p.x, p.y, p.z - 0.3)), Vector((p.x + 0.15, p.y + 0.35, p.z + 1.35)), blade=False)
ridge_a, ridge_b = Vector((la.x + 0.12, la.y + 0.3, la.z + 1.3)), Vector((lb.x + 0.12, lb.y + 0.3, lb.z + 1.3))
ridge = tube("Ridge", [ridge_a.lerp(ridge_b, i / 8) for i in range(9)], 0.04, DRIFT, segs=10)
tarp = cloth_grid("Tarp", 2.6, 2.8, 0.06, Vector((lb.x - 1.2, lb.y - 0.3, lb.z + 1.6)),
                  lambda u, v: math.hypot(u - 2.3, v - 0.4) < 0.25 or (u > 2.5 and v < 0.9), rot=-0.15)
simulate(tarp, 70, 0.4, 15, 0.3, [ridge])
tso = tarp.modifiers.new("Solid", "SOLIDIFY")
tso.thickness = 0.006
tss = tarp.modifiers.new("Sub", "SUBSURF")
tss.levels = tss.render_levels = 1
for p in tarp.data.polygons:
    p.use_smooth = True
tarp.data.materials.append(TARPM)
# salvage at the camp: a sea chest, lid open; a small keg; coiled rope; a cauldron on the stones; a shirt drying on an oar
cpos = Vector((CAMP.x - 1.3, CAMP.y - 0.6, 0))
crate("SeaChest", (cpos.x, cpos.y, H(cpos.x, cpos.y) + 0.2), (0, 0, 0.6), size=(0.8, 0.45, 0.4), broken=True)
bpy.ops.mesh.primitive_cube_add(size=1, location=(cpos.x - 0.1, cpos.y + 0.3, H(cpos.x, cpos.y) + 0.55))
lid = bpy.context.object
lid.scale = (0.82, 0.04, 0.45)
lid.rotation_euler = (math.radians(-18), 0, 0.6)
lid.data.materials.append(OAK)
barrel("CampKeg", (CAMP.x + 1.4, CAMP.y + 0.3, H(CAMP.x + 1.4, CAMP.y + 0.3) + 0.27), (0, 0, 0.3), scale=0.6)
coil = []
for k in range(160):
    a = k / 160 * 2 * math.pi * 7
    r = 0.12 + 0.04 * (k / 160)
    coil.append((CAMP.x + 0.9 + r * math.cos(a), CAMP.y - 0.9 + r * math.sin(a), cz + 0.03 + 0.03 * (k % 23) / 23))
curve_obj("Coil", coil, 0.012, ROPE)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.2, location=(CAMP.x + 0.02, CAMP.y + 0.05, cz + 0.62))
pot = bpy.context.object
pot.scale = (1, 1, 0.8)
pot.data.materials.append(IRON)
for k in range(3):  # the tripod over the fire
    a = k / 3 * 2 * math.pi
    tube("Tripod", [Vector((CAMP.x + 0.75 * math.cos(a), CAMP.y + 0.75 * math.sin(a), cz)), Vector((CAMP.x, CAMP.y, cz + 1.15))], 0.025, DRIFT, segs=8)
curve_obj("PotChain", [(CAMP.x, CAMP.y, cz + 1.12), (CAMP.x + 0.01, CAMP.y + 0.04, cz + 0.8)], 0.008, IRON)

# a torn fishing net, salvaged and drying over a driftwood log by the camp
nl = Vector((CAMP.x - 1.6, CAMP.y - 1.6, 0))
nlog = tube("NetLog", [Vector((nl.x + 1.2 * t - 0.6, nl.y + 0.3 * t, H(nl.x + 1.2 * t - 0.6, nl.y + 0.3 * t) + 0.12)) for t in [i / 8 for i in range(9)]], 0.13, DRIFT, segs=12)
net = cloth_grid("Net", 1.8, 1.4, 0.05, Vector((nl.x - 0.9, nl.y - 0.6, H(nl.x, nl.y) + 0.6)), lambda u, v: math.hypot(u - 1.2, v - 0.9) < 0.22, rot=0.2)
simulate(net, 70, 0.1, 8, 0.02, [nlog])
nw = net.modifiers.new("Knots", "WIREFRAME")
nw.thickness = 0.004
net.data.materials.append(ROPE)

# the way inland: footprints of the castaway from the wreck up to the camp, then on along the path (dark dents)
PRINT = simple_mat("Print", (0.12, 0.1, 0.08, 1), 0.4)
PRINT_ME = bpy.data.meshes.new("PrintMesh")
PRINT_ME.from_pydata([(0.11 * math.cos(a / 10 * 6.283), 0.11 * math.sin(a / 10 * 6.283), 0) for a in range(10)], [], [tuple(range(10))])
PRINT_ME.materials.append(PRINT)
# ================================================================ where you're going: tower house and round tower inland in the fog
TSTONE = simple_mat("TowerStone", (0.15, 0.15, 0.155, 1), 0.8, bump=0.6, bscale=4, var=0.5)
tx, ty = 58.0, 112.0
tz = H(tx, ty)
bpy.ops.mesh.primitive_cube_add(size=1, location=(tx, ty, tz + 9))
th_ = bpy.context.object
th_.scale = (7, 5.5, 18)
th_.data.materials.append(TSTONE)
for k in range(14):  # stepped Irish crenellations
    a = k / 14
    if a < 0.5:
        x, y = tx - 3.5 + 7 * a * 2, ty - 2.75 if k % 2 == 0 else ty + 2.75
    else:
        x, y = (tx - 3.5 if k % 2 == 0 else tx + 3.5), ty - 2.75 + 5.5 * (a - 0.5) * 2
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, tz + 18.6))
    cb = bpy.context.object
    cb.scale = (0.8, 0.8, 1.2)
    cb.data.materials.append(TSTONE)
bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=6.2, radius2=4.6, depth=3, location=(tx, ty, tz + 1.5), rotation=(0, 0, math.pi / 4))
bt = bpy.context.object
bt.scale = (1.15, 0.9, 1)
bt.data.materials.append(TSTONE)  # battered base
for cx_, cy_ in ((-3.6, -2.9), (3.6, 2.9)):  # corner bartizans on corbels
    bpy.ops.mesh.primitive_cube_add(size=1, location=(tx + cx_, ty + cy_, tz + 16.5))
    bz = bpy.context.object
    bz.scale = (1.6, 1.6, 2.6)
    bz.data.materials.append(TSTONE)
bpy.ops.mesh.primitive_cube_add(size=1, location=(tx + 2.0, ty + 1.2, tz + 20.0))
ch = bpy.context.object
ch.scale = (1.0, 1.4, 3.0)
ch.data.materials.append(TSTONE)
LOOP = simple_mat("Loop", (0.01, 0.01, 0.012, 1), 0.9)
for k in range(7):
    bpy.ops.mesh.primitive_plane_add(size=1, location=(tx - 3.52, ty - 2.0 + (k % 3) * 1.8, tz + 4 + k * 2.0), rotation=(0, math.radians(90), 0))
    lp = bpy.context.object
    lp.scale = (0.9, 0.18, 1)
    lp.data.materials.append(LOOP)
WIN = simple_mat("Window", (0.0, 0.0, 0.0, 1), 1.0)
wb = WIN.node_tree.nodes["Principled BSDF"]
wb.inputs["Emission Color"].default_value = (1.0, 0.5, 0.18, 1)  # a fire inside: someone is there
wb.inputs["Emission Strength"].default_value = 40.0
bpy.ops.mesh.primitive_plane_add(size=1, location=(tx - 3.52, ty - 1.0, tz + 11), rotation=(0, math.radians(90), 0))
wnd = bpy.context.object
wnd.scale = (0.9, 0.35, 1)
wnd.data.materials.append(WIN)
# bawn wall
for k in range(20):
    a = k / 20 * 2 * math.pi
    bpy.ops.mesh.primitive_cube_add(size=1, location=(tx + 9 * math.cos(a), ty + 8 * math.sin(a), H(tx + 9 * math.cos(a), ty + 8 * math.sin(a)) + 1.5))
    wl_ = bpy.context.object
    wl_.scale = (3.0, 0.7, 3.0 * random.uniform(0.6, 1.0))
    wl_.rotation_euler = (0, 0, a + math.pi / 2)
    wl_.data.materials.append(TSTONE)
# round tower on the next rise, cap broken
rx, ry = 92.0, 150.0
rz = H(rx, ry)
bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=2.6, radius2=2.1, depth=26, location=(rx, ry, rz + 13))
bpy.context.object.data.materials.append(TSTONE)
bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=2.3, radius2=0.6, depth=4, location=(rx, ry, rz + 27.5))
bpy.context.object.data.materials.append(TSTONE)

# where the path leaves the strand: a wind-bent hawthorn hung with rags (a rag tree) and a cairn
HAW = wood("Hawthorn", (0.04, 0.035, 0.03, 1), (0.12, 0.1, 0.085, 1), scale=(0.6, 10.0, 10.0))
RAGS = [simple_mat(f"Rag{k}", c, 0.85) for k, c in enumerate(((0.32, 0.3, 0.26, 1), (0.2, 0.06, 0.05, 1), (0.1, 0.12, 0.17, 1), (0.25, 0.23, 0.17, 1)))]
rt = Vector((path_center(-1.0) - 2.2, -1.0, 0))
rt.z = H(rt.x, rt.y) - 0.1
random.seed(31)


def branch(p, d, L, r, depth):
    pts = [p]
    q = p.copy()
    for i in range(6):
        d = (d + Vector((random.uniform(-0.12, 0.12) + 0.1, random.uniform(-0.12, 0.12) + 0.05, random.uniform(-0.05, 0.08)))).normalized()  # bent by the west wind
        q = q + d * L / 6
        pts.append(q.copy())
    tube("Haw", pts, r, HAW, segs=8, taper=0.6, rough=0.25)
    if depth > 0:
        for k in range(3 if depth > 1 else 4):
            i = random.randint(2, 5)
            nd = (d + Vector((random.uniform(-0.8, 0.8), random.uniform(-0.8, 0.8), random.uniform(0.1, 0.6)))).normalized()
            branch(pts[i], nd, L * 0.6, r * 0.55, depth - 1)
    else:
        for k in range(3):  # rags tied to the twigs
            a = pts[-1 - k]
            w = random.uniform(0.04, 0.08)
            ln = random.uniform(0.15, 0.35)
            mesh_obj("Rag", [tuple(a), tuple(a + Vector((w, 0, 0))), tuple(a + Vector((w * 0.6 + 0.08, 0.03, -ln))), tuple(a + Vector((0.08, 0.02, -ln * 0.9)))],
                     [(0, 1, 2, 3)], random.choice(RAGS), smooth_shade=False)


branch(rt, Vector((0.3, 0.12, 1)).normalized(), 2.2, 0.14, 3)
CSTONE = simple_mat("CairnStone", (0.2, 0.19, 0.175, 1), 0.7, bump=0.5, bscale=15, var=0.6)
for k in range(40):  # cairn of flat beach stones, stacked to a point
    a = random.uniform(0, 6.28)
    rr_ = 0.42 * (1 - k / 40) * random.random() ** 0.5
    o = link_obj("Cairn", random.choice(pmeshes))
    o.data = o.data.copy()
    o.data.materials[0] = CSTONE
    sz = random.uniform(0.24, 0.34) * (1 - k / 60)
    o.scale = (sz, sz * 0.8, sz * 0.75)
    o.location = (rt.x + 1.3 + rr_ * math.cos(a), rt.y - 0.8 + rr_ * math.sin(a), H(rt.x + 1.3, rt.y - 0.8) + 0.02 + k * 0.022)
    o.rotation_euler = (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), a)

# ================================================================ sky and fog
world = bpy.data.worlds.new("Overcast")
sc.world = world
world.use_nodes = True
wnn, wll = world.node_tree.nodes, world.node_tree.links
bg = wnn["Background"]
wtc = wnn.new("ShaderNodeTexCoord")
wsep = wnn.new("ShaderNodeSeparateXYZ")
wll.new(wtc.outputs["Generated"], wsep.inputs[0])
cloud = wnn.new("ShaderNodeTexNoise")
cloud.inputs["Scale"].default_value = 3.0
cloud.inputs["Detail"].default_value = 8.0
wmp = wnn.new("ShaderNodeMapping")
wmp.inputs["Scale"].default_value = (1.0, 1.0, 4.0)
wll.new(wtc.outputs["Generated"], wmp.inputs[0])
wll.new(wmp.outputs[0], cloud.inputs["Vector"])
ramp = wnn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.06, 0.065, 0.075, 1)
ramp.color_ramp.elements[1].color = (0.3, 0.3, 0.3, 1)
ramp.color_ramp.elements[0].position = 0.38
ramp.color_ramp.elements[1].position = 0.7
wll.new(cloud.outputs["Fac"], ramp.inputs[0])
hz = wnn.new("ShaderNodeMapRange")  # brighter low on the horizon, darker overhead
hz.inputs[1].default_value = 0.5
hz.inputs[2].default_value = 0.8
hz.inputs[3].default_value = 1.4
hz.inputs[4].default_value = 0.6
wll.new(wsep.outputs["Z"], hz.inputs[0])
wmul = wnn.new("ShaderNodeMix")
wmul.data_type = "RGBA"
wmul.blend_type = "MULTIPLY"
wmul.inputs["Factor"].default_value = 1.0
wll.new(ramp.outputs[0], wmul.inputs["A"])
cmb = wnn.new("ShaderNodeCombineColor")
wll.new(hz.outputs[0], cmb.inputs[0])
wll.new(hz.outputs[0], cmb.inputs[1])
wll.new(hz.outputs[0], cmb.inputs[2])
wll.new(cmb.outputs[0], wmul.inputs["B"])
wll.new(wmul.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 3.0

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 80, 20))
fogbox = bpy.context.object
fogbox.scale = (400, 260, 44)
fm, fn, fl = mat("Fog")
fn.remove(fn["Principled BSDF"])
fv = fn.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.8, 0.83, 0.86, 1)
ftc = fn.new("ShaderNodeTexCoord")
fsp = fn.new("ShaderNodeSeparateXYZ")
fl.new(ftc.outputs["Object"], fsp.inputs[0])
# world y from -50: light haze at the camp, thick beyond the wreck; denser low
fy = node(fn, "ShaderNodeMapRange", **{"From Min": -0.35, "From Max": 0.0, "To Min": 0.003, "To Max": 0.014})
fl.new(fsp.outputs["Y"], fy.inputs[0])
fzl = node(fn, "ShaderNodeMapRange", **{"From Min": -0.5, "From Max": -0.2, "To Min": 1.6, "To Max": 0.6})
fl.new(fsp.outputs["Z"], fzl.inputs[0])
fnz = node(fn, "ShaderNodeTexNoise", Scale=6.0, Detail=4.0)
fl.new(ftc.outputs["Object"], fnz.inputs["Vector"])
fnm = node(fn, "ShaderNodeMapRange", **{"To Min": 0.5, "To Max": 1.5})
fl.new(fnz.outputs["Fac"], fnm.inputs[0])
fd1 = node(fn, "ShaderNodeMath")
fd1.operation = "MULTIPLY"
fl.new(fy.outputs[0], fd1.inputs[0])
fl.new(fzl.outputs[0], fd1.inputs[1])
fd2 = node(fn, "ShaderNodeMath")
fd2.operation = "MULTIPLY"
fl.new(fd1.outputs[0], fd2.inputs[0])
fl.new(fnm.outputs[0], fd2.inputs[1])
fl.new(fd2.outputs[0], fv.inputs["Density"])
fl.new(fv.outputs[0], fn["Material Output"].inputs["Volume"])
ftr = fn.new("ShaderNodeBsdfTransparent")
fl.new(ftr.outputs[0], fn["Material Output"].inputs["Surface"])
fogbox.data.materials.append(fm)
fogbox.visible_shadow = False

sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 1.4
sun.angle = math.radians(30)
sun.color = (0.86, 0.9, 0.96)
so_ = link_obj("Sun", sun)
so_.rotation_euler = (math.radians(66), 0, math.radians(235))  # low in the south-west over the sea, behind the wreck

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "camp":
    co.location = (CAMP.x + 2.5, CAMP.y - 4.0, H(CAMP.x + 2.5, CAMP.y - 4.0) + 1.0)
    target = Vector((CAMP.x - 1.5, CAMP.y + 3, cz + 0.5))
    cam.lens = 30
elif CAM == "inland":  # from the wreck, looking where you are going: the path up through the dunes to the tower
    co.location = (CAMP.x - 2.6, CAMP.y - 3.2, H(CAMP.x - 2.6, CAMP.y - 3.2) + 1.7)
    target = Vector((path_center(26.0) - 2.0, 26.0, H(path_center(26.0), 26.0) - 1.0))
    cam.lens = 24
elif CAM == "hull":
    co.location = (WRECK.x + 5, WRECK.y - 9, H(WRECK.x + 5, WRECK.y - 9) + 1.6)
    target = Vector((WRECK.x, WRECK.y, 1.2))
    cam.lens = 28
else:
    co.location = (CAMP.x + 1.6, CAMP.y - 4.6, H(CAMP.x + 1.6, CAMP.y - 4.6) + 1.6)
    target = Vector((WRECK.x + 0.8, WRECK.y + 0.5, 0.9))
    cam.lens = 24
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
cam.dof.use_dof = True
cam.dof.focus_distance = (Vector((WRECK.x, WRECK.y, 1.0)) - co.location).length
cam.dof.aperture_fstop = 11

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
sc.cycles.volume_step_rate = 4
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.2"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
