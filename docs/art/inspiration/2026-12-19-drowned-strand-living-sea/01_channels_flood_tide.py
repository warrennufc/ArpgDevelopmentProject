"""The Drowned Strand at flood tide: sea channels braiding between dunes (issue #47).
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_channels_flood_tide.py -- out.png 40
  python tools/art/inspiration/blender/post.py out.png 01_channels_flood_tide.jpg
Env: CAM=wide|low (02 uses low), PCT=50 for half-size tests, FOG=density.
"""
import math, os, random, sys
import bpy
from mathutils import Vector, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/scene/channels.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 40
CAM = os.environ.get("CAM", "wide")
FOG = float(os.environ.get("FOG", "0.011"))
random.seed(19)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


def mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, m.node_tree.nodes, m.node_tree.links


def nz(x, y, s, o=0.0):
    return noise.noise(Vector((x * s, y * s, o)))


def smooth(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


# ---------- channels: a main channel from the camera into the fog, a branch braiding in from the left
def c_main(y):
    return 6.0 * math.sin(y * 0.045) + 3.0 * math.sin(y * 0.12 + 1.0) - 2.0


def w_main(y):
    return 9.0 + 0.07 * max(0.0, y) + 2.0 * nz(0, y, 0.05, 3)


def c_branch(y):
    return c_main(y) - 26.0 + 0.32 * max(0.0, y - 30) + 4.0 * math.sin(y * 0.07)


def w_branch(y):
    return 6.0 + 1.5 * nz(0, y, 0.08, 8)


CHANNELS = [(c_main, w_main, -40, 400), (c_branch, w_branch, -40, 110)]


def dune(x, y):
    ridge = 1.0 - abs(nz(x, y, 0.035, 0.5))  # long dune ridges
    hum = nz(x, y, 0.11, 2.2)
    return 1.2 + 3.6 * ridge ** 2 + 1.1 * hum + 0.35 * nz(x, y, 0.6, 5.1)


def height(x, y):
    h = dune(x, y)
    for c, w, y0, y1 in CHANNELS:
        if y < y0 or y > y1:
            continue
        d = abs(x - c(y))
        hw = w(y) * 0.5
        s = smooth(hw - 2.5, hw + 6.0, d)
        bed = -0.9 - 0.3 * nz(x, y, 0.2, 7)
        h = min(h, bed + (h - bed) * s)
    return h + 0.2 * nz(x, y, 0.7, 11) + 0.04 * nz(x, y, 2.5, 9)


# ---------- terrain mesh
NX, NY, X0, X1, Y0, Y1 = 300, 320, -75, 75, -8, 300
verts, faces = [], []
for j in range(NY + 1):
    y = Y0 + (Y1 - Y0) * (j / NY) ** 1.7
    for i in range(NX + 1):
        x = X0 + (X1 - X0) * i / NX
        verts.append((x, y, height(x, y)))
for j in range(NY):
    for i in range(NX):
        a = j * (NX + 1) + i
        faces.append((a, a + 1, a + NX + 2, a + NX + 1))
me = bpy.data.meshes.new("Terrain")
me.from_pydata(verts, [], faces)
me.update()
for p in me.polygons:
    p.use_smooth = True
terrain = bpy.data.objects.new("Terrain", me)
sc.collection.objects.link(terrain)

# sand: wet and dark at the waterline, foam lace at z~0, matted grey-green marram turf on the crests
m, n, l = mat("Sand")
b = n["Principled BSDF"]
geo = n.new("ShaderNodeNewGeometry")
sep = n.new("ShaderNodeSeparateXYZ")
l.new(geo.outputs["Position"], sep.inputs[0])
wet = n.new("ShaderNodeMapRange")
wet.inputs[1].default_value = 0.05
wet.inputs[2].default_value = 0.9
l.new(sep.outputs["Z"], wet.inputs[0])
dry = n.new("ShaderNodeRGB")
dry.outputs[0].default_value = (0.42, 0.35, 0.23, 1)
wetc = n.new("ShaderNodeRGB")
wetc.outputs[0].default_value = (0.11, 0.095, 0.075, 1)
mc = n.new("ShaderNodeMix")
mc.data_type = "RGBA"
l.new(wet.outputs[0], mc.inputs[0])
l.new(wetc.outputs[0], mc.inputs[6])
l.new(dry.outputs[0], mc.inputs[7])
# turf on the crests
tn = n.new("ShaderNodeTexNoise")
tn.inputs["Scale"].default_value = 0.35
tn.inputs["Detail"].default_value = 6
tz = n.new("ShaderNodeMapRange")
tz.inputs[1].default_value = 1.4
tz.inputs[2].default_value = 3.2
l.new(sep.outputs["Z"], tz.inputs[0])
tm = n.new("ShaderNodeMath")
tm.operation = "MULTIPLY"
l.new(tz.outputs[0], tm.inputs[0])
l.new(tn.outputs["Fac"], tm.inputs[1])
tr = n.new("ShaderNodeMapRange")
tr.inputs[1].default_value = 0.3
tr.inputs[2].default_value = 0.5
l.new(tm.outputs[0], tr.inputs[0])
turf = n.new("ShaderNodeMix")
turf.data_type = "RGBA"
turf.inputs[7].default_value = (0.12, 0.13, 0.085, 1)
l.new(tr.outputs[0], turf.inputs[0])
l.new(mc.outputs[2], turf.inputs[6])
# grain variation
gn = n.new("ShaderNodeTexNoise")
gn.inputs["Scale"].default_value = 30
gm = n.new("ShaderNodeMix")
gm.data_type = "RGBA"
gm.blend_type = "MULTIPLY"
gm.inputs[0].default_value = 0.3
l.new(turf.outputs[2], gm.inputs[6])
l.new(gn.outputs["Color"], gm.inputs[7])
# foam lace band just above the waterline
fz = n.new("ShaderNodeMapRange")
fz.inputs[1].default_value = -0.04
fz.inputs[2].default_value = 0.16
l.new(sep.outputs["Z"], fz.inputs[0])
fb = n.new("ShaderNodeMath")
fb.operation = "PINGPONG"
fb.inputs[1].default_value = 0.5
l.new(fz.outputs[0], fb.inputs[0])
fv = n.new("ShaderNodeTexVoronoi")
fv.feature = "DISTANCE_TO_EDGE"
fv.inputs["Scale"].default_value = 9
fvm = n.new("ShaderNodeMapRange")
fvm.inputs[1].default_value = 0.0
fvm.inputs[2].default_value = 0.06
fvm.inputs[3].default_value = 1.0
fvm.inputs[4].default_value = 0.0
l.new(fv.outputs["Distance"], fvm.inputs[0])
fmul = n.new("ShaderNodeMath")
fmul.operation = "MULTIPLY"
l.new(fb.outputs[0], fmul.inputs[0])
l.new(fvm.outputs[0], fmul.inputs[1])
fmul2 = n.new("ShaderNodeMath")
fmul2.operation = "MULTIPLY"
fmul2.inputs[1].default_value = 2.0
fmul2.use_clamp = True
l.new(fmul.outputs[0], fmul2.inputs[0])
fmix = n.new("ShaderNodeMix")
fmix.data_type = "RGBA"
fmix.inputs[7].default_value = (0.55, 0.57, 0.57, 1)
l.new(fmul2.outputs[0], fmix.inputs[0])
l.new(gm.outputs[2], fmix.inputs[6])
l.new(fmix.outputs[2], b.inputs["Base Color"])
rough = n.new("ShaderNodeMapRange")
rough.inputs[3].default_value = 0.08
rough.inputs[4].default_value = 0.92
l.new(wet.outputs[0], rough.inputs[0])
l.new(rough.outputs[0], b.inputs["Roughness"])
bump = n.new("ShaderNodeBump")
bump.inputs["Strength"].default_value = 0.45
rip = n.new("ShaderNodeTexWave")
rip.inputs["Scale"].default_value = 2.2
rip.inputs["Distortion"].default_value = 10
rip.inputs["Detail"].default_value = 4
fine = n.new("ShaderNodeTexNoise")
fine.inputs["Scale"].default_value = 70
fine.inputs["Detail"].default_value = 6
badd = n.new("ShaderNodeMath")
badd.operation = "MULTIPLY_ADD"
badd.inputs[1].default_value = 0.6
l.new(fine.outputs["Fac"], badd.inputs[0])
l.new(rip.outputs["Fac"], badd.inputs[2])
l.new(badd.outputs[0], bump.inputs["Height"])
l.new(bump.outputs[0], b.inputs["Normal"])
terrain.data.materials.append(m)

# ---------- living sea in the channels: ocean displacement, foam, current streaks, rain rings
bpy.ops.mesh.primitive_grid_add(x_subdivisions=500, y_subdivisions=700, size=1, location=(0, 140, 0))
water = bpy.context.object
water.name = "Sea"
water.scale = (150, 310, 1)
bpy.ops.object.transform_apply(scale=True)
oc = water.modifiers.new("Ocean", "OCEAN")
oc.geometry_mode = "DISPLACE"
oc.spatial_size = 40
oc.resolution = 14
oc.wave_scale = 0.6
oc.choppiness = 1.1
oc.wind_velocity = 9
oc.wave_alignment = 0.7
oc.wave_direction = math.radians(-90)
oc.use_foam = True
oc.foam_layer_name = "foam"
oc.foam_coverage = 0.25
m, n, l = mat("Sea")
b = n["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.02, 0.035, 0.035, 1)
b.inputs["Roughness"].default_value = 0.05
b.inputs["IOR"].default_value = 1.333
# rain rings: voronoi cells, each a ring at a random radius
tc = n.new("ShaderNodeTexCoord")
vr = n.new("ShaderNodeTexVoronoi")
vr.inputs["Scale"].default_value = 15
l.new(tc.outputs["Object"], vr.inputs["Vector"])
rs = n.new("ShaderNodeSeparateColor")
l.new(vr.outputs["Color"], rs.inputs[0])
rad = n.new("ShaderNodeMath")
rad.operation = "SUBTRACT"
l.new(vr.outputs["Distance"], rad.inputs[0])
rmul = n.new("ShaderNodeMath")
rmul.operation = "MULTIPLY"
rmul.inputs[1].default_value = 0.45
l.new(rs.outputs[0], rmul.inputs[0])
l.new(rmul.outputs[0], rad.inputs[1])
ring = n.new("ShaderNodeMath")
ring.operation = "ABSOLUTE"
l.new(rad.outputs[0], ring.inputs[0])
ringm = n.new("ShaderNodeMapRange")
ringm.inputs[1].default_value = 0.0
ringm.inputs[2].default_value = 0.025
ringm.inputs[3].default_value = 1.0
ringm.inputs[4].default_value = 0.0
l.new(ring.outputs[0], ringm.inputs[0])
rb = n.new("ShaderNodeBump")
rb.inputs["Strength"].default_value = 0.12
rb.inputs["Distance"].default_value = 0.02
l.new(ringm.outputs[0], rb.inputs["Height"])
l.new(rb.outputs[0], b.inputs["Normal"])
# foam: ocean foam + current streaks stretched along the channel
at = n.new("ShaderNodeAttribute")
at.attribute_name = "foam"
fr = n.new("ShaderNodeMapRange")
fr.inputs[1].default_value = 0.25
fr.inputs[2].default_value = 0.9
l.new(at.outputs["Fac"], fr.inputs[0])
st = n.new("ShaderNodeTexNoise")
st.inputs["Scale"].default_value = 0.5
st.inputs["Detail"].default_value = 12
st.inputs["Roughness"].default_value = 0.7
sm = n.new("ShaderNodeMapping")
sm.inputs["Scale"].default_value = (1.0, 0.12, 1.0)
l.new(tc.outputs["Object"], sm.inputs[0])
l.new(sm.outputs[0], st.inputs["Vector"])
sr = n.new("ShaderNodeMapRange")
sr.inputs[1].default_value = 0.6
sr.inputs[2].default_value = 0.72
sr.inputs[4].default_value = 0.6
l.new(st.outputs["Fac"], sr.inputs[0])
fmax = n.new("ShaderNodeMath")
fmax.operation = "MAXIMUM"
l.new(fr.outputs[0], fmax.inputs[0])
l.new(sr.outputs[0], fmax.inputs[1])
foam = n.new("ShaderNodeBsdfPrincipled")
foam.inputs["Base Color"].default_value = (0.6, 0.63, 0.63, 1)
foam.inputs["Roughness"].default_value = 0.85
mix = n.new("ShaderNodeMixShader")
l.new(fmax.outputs[0], mix.inputs[0])
l.new(b.outputs[0], mix.inputs[1])
l.new(foam.outputs[0], mix.inputs[2])
l.new(mix.outputs[0], n["Material Output"].inputs["Surface"])
water.data.materials.append(m)


# ---------- surf lapping both banks: lacy foam ribbons traced along each waterline
def waterline(c, w, y, side, level):
    x = c(y)
    for k in range(400):
        x2 = x + side * 0.1
        if height(x2, y) > level:
            return x2
        x = x2
    return None


WY = 34.0  # the fish weir crosses the main channel here
LOW_XY = (waterline(c_main, w_main, WY - 9, 1, 0.0) - 0.9, WY - 9)  # crouched camera for 02, in the shallows

lace_m, n, l = mat("Lace")
b = n["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.66, 0.69, 0.69, 1)
b.inputs["Roughness"].default_value = 0.8
ltc = n.new("ShaderNodeTexCoord")
lv = n.new("ShaderNodeTexVoronoi")
lv.feature = "DISTANCE_TO_EDGE"
lv.inputs["Scale"].default_value = 3.5
l.new(ltc.outputs["Object"], lv.inputs["Vector"])
ln_ = n.new("ShaderNodeTexNoise")
ln_.inputs["Scale"].default_value = 1.2
ln_.inputs["Detail"].default_value = 10
l.new(ltc.outputs["Object"], ln_.inputs["Vector"])
lr = n.new("ShaderNodeMapRange")
lr.inputs[1].default_value = 0.0
lr.inputs[2].default_value = 0.09
lr.inputs[3].default_value = 1.0
lr.inputs[4].default_value = 0.0
l.new(lv.outputs["Distance"], lr.inputs[0])
lg = n.new("ShaderNodeMapRange")
lg.inputs[1].default_value = 0.35
lg.inputs[2].default_value = 0.6
l.new(ln_.outputs["Fac"], lg.inputs[0])
lmx = n.new("ShaderNodeMath")
lmx.operation = "MAXIMUM"
lr_soft = n.new("ShaderNodeMath")  # lace web kept faint so it never reads as a drawn net
lr_soft.operation = "MULTIPLY"
lr_soft.inputs[1].default_value = 0.35
l.new(lr.outputs[0], lr_soft.inputs[0])
l.new(lr_soft.outputs[0], lmx.inputs[0])
l.new(lg.outputs[0], lmx.inputs[1])
# fade with distance from the ribbon's shore edge (uv.y), so foam is solid at the bank and breaks up outward
luv = n.new("ShaderNodeUVMap")
lsep = n.new("ShaderNodeSeparateXYZ")
l.new(luv.outputs[0], lsep.inputs[0])
lfade = n.new("ShaderNodeMapRange")
lfade.inputs[1].default_value = 0.0
lfade.inputs[2].default_value = 1.0
lfade.inputs[3].default_value = 1.0
lfade.inputs[4].default_value = 0.0
l.new(lsep.outputs["Y"], lfade.inputs[0])
lmul = n.new("ShaderNodeMath")
lmul.operation = "MULTIPLY"
l.new(lmx.outputs[0], lmul.inputs[0])
l.new(lfade.outputs[0], lmul.inputs[1])
lth = n.new("ShaderNodeMath")
lth.operation = "GREATER_THAN"
lth.inputs[1].default_value = 0.45
l.new(lmul.outputs[0], lth.inputs[0])
l.new(lth.outputs[0], b.inputs["Alpha"])


def ribbon(name, pts_in, pts_out):
    vs, fs, uvs = [], [], []
    for k, (a, o) in enumerate(zip(pts_in, pts_out)):
        vs += [a, o]
        if k:
            i = 2 * k
            fs.append((i - 2, i - 1, i + 1, i))
    mm = bpy.data.meshes.new(name)
    mm.from_pydata(vs, [], fs)
    uvl = mm.uv_layers.new(name="UVMap")
    for poly in mm.polygons:
        for li in poly.loop_indices:
            vi = mm.loops[li].vertex_index
            uvl.data[li].uv = (vi // 2 * 0.1, vi % 2)
    ob = bpy.data.objects.new(name, mm)
    sc.collection.objects.link(ob)
    mm.materials.append(lace_m)
    return ob


for ci, (c, w, y0, y1) in enumerate(CHANNELS):
    for side in (-1, 1):
        for band, (lev, width, zoff) in enumerate([(0.0, 1.3, 0.07), (0.0, 3.5, 0.05)]):
            pin, pout = [], []
            y = max(y0, -6)
            while y < min(y1, 160):
                xs = waterline(c, w, y, side, lev)
                # lace ribbons read as flat slabs up close; drop them around the crouched camera
                if xs is not None and CAM == "low" and math.hypot(xs - LOW_XY[0], y - LOW_XY[1]) < 12:
                    xs = None
                if xs is not None:
                    off = (0.4 + 1.2 * band) * (0.5 + 0.5 * nz(0, y, 0.3, ci * 10 + band + side))
                    xa = xs + side * 0.15 - side * off * 0.3
                    pin.append((xa, y, zoff))
                    pout.append((xa - side * width, y, zoff))
                y += 0.35 if y < 40 else 0.8
            if len(pin) > 2:
                ribbon(f"Lace{ci}{side}{band}", pin, pout)

# ---------- marram and reeds in clumps (one merged mesh, no uniform carpet)
rv, rf = [], []


def blade(x, y, z, h, lean, yaw, wid):
    segs = 5
    base = len(rv)
    ca, sa = math.cos(yaw), math.sin(yaw)
    for s in range(segs + 1):
        t = s / segs
        w = wid * (1 - t) + 0.001
        fwd = lean * t * t * h
        for sx in (-w, w):
            lx, ly = sx, fwd
            rv.append((x + lx * ca - ly * sa, y + lx * sa + ly * ca, z + t * h))
    for s in range(segs):
        i = base + 2 * s
        rf.append((i, i + 1, i + 3, i + 2))


cam_xy = (c_main(-2) + 13.0, -2.0)
VIEW = math.atan2(55 - cam_xy[1], c_main(55) - 1 - cam_xy[0])


def in_view(x, y, half=0.5):
    a = math.atan2(y - cam_xy[1], x - cam_xy[0]) - VIEW
    a = (a + math.pi) % (2 * math.pi) - math.pi
    return abs(a) < half


for k in range(9000):
    x = random.uniform(-70, 70)
    y = random.uniform(-6, 120) if random.random() < 0.8 else random.uniform(-6, 25)
    z = height(x, y)
    if z < 0.55:
        continue
    near = math.hypot(x - cam_xy[0], y - cam_xy[1])
    if near > 40 and random.random() < min(0.85, near / 140):
        continue
    nb = random.randint(15, 70) if near > 8 else random.randint(40, 110)
    r = random.uniform(0.25, 0.9)
    tall = random.uniform(0.7, 1.4) * (1.5 if random.random() < 0.18 else 1.0)
    if CAM == "wide" and near < 16 and in_view(x, y):
        nb = int(nb * 0.5)
        tall *= 0.3  # keep the near view open down onto the channel
    wind = -0.35 + random.uniform(-0.1, 0.1)
    for _ in range(nb):
        a = random.uniform(0, 6.283)
        rr = r * math.sqrt(random.random())
        bx, by = x + rr * math.cos(a), y + rr * math.sin(a)
        blade(bx, by, height(bx, by) - 0.05, tall * random.uniform(0.6, 1.3), random.uniform(0.05, 0.45),
              random.uniform(0, 6.283) * 0.3 + wind + math.pi * random.choice((0, 0)), random.uniform(0.006, 0.013))
# sparse wind-flattened tufts scattered over the near dune so no slope is bare
for k in range(6000):
    ox, oy = cam_xy if k % 3 else LOW_XY
    x, y = ox + random.uniform(-14, 14), oy + random.uniform(-2, 30)
    if height(x, y) < 0.4:
        continue
    for _ in range(random.randint(4, 14)):
        bx, by = x + random.uniform(-0.15, 0.15), y + random.uniform(-0.15, 0.15)
        blade(bx, by, height(bx, by) - 0.03, random.uniform(0.15, 0.5), random.uniform(0.3, 0.9),
              -0.35 + random.uniform(-0.5, 0.5), random.uniform(0.004, 0.008))
# tall reeds framing the near left and right edges for depth (never across the view)
for k in range(60):
    a = VIEW + random.choice((-1, 1)) * random.uniform(0.55, 1.1)
    dist = random.uniform(1.8, 6.0)
    x, y = cam_xy[0] + dist * math.cos(a), cam_xy[1] + dist * math.sin(a)
    for _ in range(random.randint(20, 50)):
        bx, by = x + random.uniform(-0.4, 0.4), y + random.uniform(-0.4, 0.4)
        blade(bx, by, height(bx, by) - 0.05, random.uniform(1.0, 2.0), random.uniform(0.1, 0.5),
              random.uniform(-0.6, 0.6), random.uniform(0.007, 0.014))
reed_me = bpy.data.meshes.new("Reeds")
reed_me.from_pydata(rv, [], rf)
reed_me.update()
reeds = bpy.data.objects.new("Reeds", reed_me)
sc.collection.objects.link(reeds)
m, n, l = mat("Marram")
b = n["Principled BSDF"]
b.inputs["Roughness"].default_value = 0.5
b.inputs["Specular IOR Level"].default_value = 0.6
pos = n.new("ShaderNodeNewGeometry")
rn = n.new("ShaderNodeTexNoise")
rn.inputs["Scale"].default_value = 0.9
l.new(pos.outputs["Position"], rn.inputs["Vector"])
rcr = n.new("ShaderNodeValToRGB")
rcr.color_ramp.elements[0].color = (0.1, 0.095, 0.055, 1)
rcr.color_ramp.elements[1].color = (0.34, 0.3, 0.17, 1)
l.new(rn.outputs["Fac"], rcr.inputs[0])
l.new(rcr.outputs[0], b.inputs["Base Color"])
b.inputs["Transmission Weight"].default_value = 0.0
reed_me.materials.append(m)
print("reed blades", len(rf) // 5)

# ---------- shared wood
wood, n, l = mat("WetOak")
b = n["Principled BSDF"]
b.inputs["Roughness"].default_value = 0.35
wn_ = n.new("ShaderNodeTexWave")
wn_.inputs["Scale"].default_value = 3
wn_.inputs["Distortion"].default_value = 6
wn_.bands_direction = "Z"
wcr = n.new("ShaderNodeValToRGB")
wcr.color_ramp.elements[0].color = (0.025, 0.02, 0.016, 1)
wcr.color_ramp.elements[1].color = (0.09, 0.075, 0.055, 1)
l.new(wn_.outputs["Fac"], wcr.inputs[0])
l.new(wcr.outputs[0], b.inputs["Base Color"])
wb = n.new("ShaderNodeBump")
wb.inputs["Strength"].default_value = 0.5
l.new(wn_.outputs["Fac"], wb.inputs["Height"])
l.new(wb.outputs[0], b.inputs["Normal"])


def post(x, y, z0, h, r, tilt=(0.0, 0.0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=r, depth=h, location=(x, y, z0 + h / 2))
    o = bpy.context.object
    o.rotation_euler = (tilt[0], tilt[1], random.uniform(0, 6.28))
    d = o.modifiers.new("D", "DISPLACE")
    t = bpy.data.textures.new("pw", "CLOUDS")
    t.noise_scale = 0.15
    d.texture = t
    d.strength = r * 0.35
    o.data.materials.append(wood)
    return o


def bent(points, r):
    cu = bpy.data.curves.new("c", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 2
    sp = cu.splines.new("NURBS")
    sp.points.add(len(points) - 1)
    for p, co in zip(sp.points, points):
        p.co = (*co, 1)
    sp.use_endpoint_u = True
    sp.order_u = 3
    o = bpy.data.objects.new("c", cu)
    sc.collection.objects.link(o)
    cu.materials.append(wood)
    return o


# ---------- fish weir: a broken line of stakes and wattle across the main channel
cx, hw = c_main(WY), w_main(WY) * 0.5 + 3
weir_x = []
x = cx - hw
while x < cx + hw:
    if not (cx + 0.5 < x < cx + 2.6):  # a gap the tide has torn out
        z0 = min(height(x, WY), 0.0) - 0.6
        h = random.uniform(1.6, 2.6) - (0.0 if random.random() > 0.2 else 0.9)
        post(x, WY + random.uniform(-0.15, 0.15), z0, h, random.uniform(0.045, 0.075),
             (random.uniform(-0.18, 0.18), random.uniform(-0.15, 0.15)))
        weir_x.append(x)
    x += random.uniform(0.45, 0.8)
for zz in (0.25, 0.45, 0.62):  # woven wattle rails on the surviving stretch
    for (a0, a1) in [(cx - hw + 0.3, cx + 0.3), (cx + 3.0, cx + hw - 1.5)]:
        if random.random() < 0.85:
            pts = [(a0 + (a1 - a0) * t, WY + 0.08 * math.sin(t * 40), zz + 0.04 * math.sin(t * 23) - 0.15 * t * (a1 > cx))
                   for t in [i / 12 for i in range(13)]]
            bent(pts, 0.018)

# ---------- wrecked galley on the far bank: keel, ribs and a high stem post half sunk in sand
GY = 64.0
gx = c_main(GY) + w_main(GY) * 0.5 + 3.5
gz = height(gx, GY) - 0.35
yaw = math.radians(28)
ca, sa = math.cos(yaw), math.sin(yaw)


def gp(u, v, w):  # galley-local (along, across, up) -> world, with a list toward the channel
    w2 = w - 0.25 * v
    return (gx + u * ca - v * sa, GY + u * sa + v * ca, gz + w2)


bent([gp(u, 0, -0.05 * math.sin(u * 0.4)) for u in range(-7, 8)], 0.11)  # keel
bent([gp(7, 0, 0), gp(8.0, 0, 0.8), gp(8.6, 0, 2.0), gp(8.5, 0, 3.4), gp(8.0, 0, 4.1)], 0.13)  # stem
bent([gp(-7, 0, 0), gp(-7.8, 0, 0.9), gp(-8.2, 0, 2.2)], 0.12)  # broken stern post
for u in [-6, -4.8, -3.6, -2.4, -1.2, 0, 1.2, 2.4, 3.6, 4.8, 6]:
    half = 1.7 * (1 - (u / 8.5) ** 2)
    hgt = 1.5 * (1 - 0.3 * (u / 8) ** 2)
    for side in (-1, 1):
        if random.random() < 0.25:
            continue
        top = hgt * random.uniform(0.55, 1.0)
        bent([gp(u, 0, 0), gp(u, side * half * 0.85, 0.15), gp(u, side * half, top * 0.6), gp(u, side * half * 1.08, top)], 0.06)
for strake in (0.5, 0.9):  # two surviving clinker planks
    bent([gp(u, -1.65 * (1 - (u / 8.5) ** 2), strake) for u in [-5, -3, -1, 1, 3, 5]], 0.05)

# ---------- broken round tower on the headland, lost in fog
tx, ty = c_main(185) - 26, 185
tzb = height(tx, ty) - 1
stone, n, l = mat("Stone")
b = n["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.12, 0.12, 0.115, 1)
b.inputs["Roughness"].default_value = 0.8
bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=3.0, radius2=2.3, depth=21, location=(tx, ty, tzb + 10.5))
tw = bpy.context.object
tw.data.materials.append(stone)
bpy.ops.mesh.primitive_cube_add(size=1, location=(tx + 1.5, ty, tzb + 21.5))
cut = bpy.context.object
cut.location.z = tzb + 20.0
cut.scale = (8, 8, 4)
cut.rotation_euler = (0.55, 0.35, 0)
bo = tw.modifiers.new("Break", "BOOLEAN")
bo.object = cut
bo.operation = "DIFFERENCE"
cut.hide_render = True

# ---------- the Stranger at the waterline, mantle soaked, the ember the only warm light
sx, sy = waterline(c_main, w_main, 24.0, 1, 0.05) + 0.8, 24.0
sz = height(sx, sy)
cloth, n, l = mat("Brat")
b = n["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.05, 0.052, 0.05, 1)
b.inputs["Roughness"].default_value = 0.6
b.inputs["Sheen Weight"].default_value = 0.4
bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.42, radius2=0.16, depth=1.45, location=(sx, sy, sz + 0.72))
fig = bpy.context.object
fig.rotation_euler = (0.08, -0.12, 0)
d = fig.modifiers.new("D", "DISPLACE")
t = bpy.data.textures.new("folds", "STUCCI")
t.noise_scale = 0.12
d.texture = t
d.strength = 0.05
fig.data.materials.append(cloth)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.15, location=(sx - 0.1 * 0.12, sy + 0.03, sz + 1.55))
hood = bpy.context.object
hood.scale = (1, 1.05, 1.25)
hood.data.materials.append(cloth)
emb, n, l = mat("Ember")
b = n["Principled BSDF"]
b.inputs["Emission Color"].default_value = (1.0, 0.42, 0.08, 1)
b.inputs["Emission Strength"].default_value = 60
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.035, location=(sx - 0.25, sy - 0.1, sz + 1.2))
bpy.context.object.data.materials.append(emb)
el = bpy.data.lights.new("EmberLight", "POINT")
el.energy = 25
el.color = (1.0, 0.5, 0.18)
el.shadow_soft_size = 0.05
elo = bpy.data.objects.new("EmberLight", el)
sc.collection.objects.link(elo)
elo.location = (sx - 0.4, sy - 0.2, sz + 1.2)

# ---------- two pairs of Sluagh eyes in the far reeds (hostile green, tiny)
eye, n, l = mat("SluaghEye")
b = n["Principled BSDF"]
b.inputs["Base Color"].default_value = (0, 0, 0, 1)
b.inputs["Emission Color"].default_value = (0.71, 1.0, 0.23, 1)
b.inputs["Emission Strength"].default_value = 12
for (ex, ey, ez) in [(c_main(58) - w_main(58) * 0.5 - 2.5, 58, 1.1), (c_main(70) - w_main(70) * 0.5 - 4.0, 70, 1.3)]:
    ez += max(0.0, height(ex, ey))
    for dx in (-0.07, 0.07):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.025, location=(ex + dx, ey, ez))
        bpy.context.object.data.materials.append(eye)

# ---------- overcast sky, sea fog (a box, never the world), low drifting mist
world = bpy.data.worlds.new("Overcast")
sc.world = world
world.use_nodes = True
wn, wl = world.node_tree.nodes, world.node_tree.links
bg = wn["Background"]
tco = wn.new("ShaderNodeTexCoord")
sepw = wn.new("ShaderNodeSeparateXYZ")
wl.new(tco.outputs["Generated"], sepw.inputs[0])
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.085, 0.095, 0.11, 1)
ramp.color_ramp.elements[1].color = (0.02, 0.024, 0.032, 1)
ramp.color_ramp.elements[0].position = 0.5
ramp.color_ramp.elements[1].position = 0.8
wl.new(sepw.outputs["Z"], ramp.inputs[0])
wl.new(ramp.outputs[0], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 4.0

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 160, 20))
fogbox = bpy.context.object
fogbox.scale = (400, 360, 40)
fm, fn, fl = mat("Fog")
fn.remove(fn["Principled BSDF"])
fv_ = fn.new("ShaderNodeVolumePrincipled")
fv_.inputs["Density"].default_value = FOG
fv_.inputs["Color"].default_value = (0.78, 0.82, 0.86, 1)
fl.new(fv_.outputs[0], fn["Material Output"].inputs["Volume"])
ftr = fn.new("ShaderNodeBsdfTransparent")
fl.new(ftr.outputs[0], fn["Material Output"].inputs["Surface"])
fogbox.data.materials.append(fm)
fogbox.visible_shadow = False

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 120, 1.5))
mist = bpy.context.object
mist.scale = (300, 260, 3)
mm_, mn, ml = mat("Mist")
mn.remove(mn["Principled BSDF"])
mv = mn.new("ShaderNodeVolumePrincipled")
mv.inputs["Color"].default_value = (0.8, 0.84, 0.88, 1)
mtc = mn.new("ShaderNodeTexCoord")
mno = mn.new("ShaderNodeTexNoise")
mno.inputs["Scale"].default_value = 0.03
mno.inputs["Detail"].default_value = 5
mmp = mn.new("ShaderNodeMapping")
mmp.inputs["Scale"].default_value = (1, 1, 4)
ml.new(mtc.outputs["Object"], mmp.inputs[0])
ml.new(mmp.outputs[0], mno.inputs["Vector"])
mcr = mn.new("ShaderNodeMapRange")
mcr.inputs[1].default_value = 0.45
mcr.inputs[2].default_value = 0.7
mcr.inputs[4].default_value = 0.12
ml.new(mno.outputs["Fac"], mcr.inputs[0])
ml.new(mcr.outputs[0], mv.inputs["Density"])
mtr = mn.new("ShaderNodeBsdfTransparent")
ml.new(mtr.outputs[0], mn["Material Output"].inputs["Surface"])
ml.new(mv.outputs[0], mn["Material Output"].inputs["Volume"])
mist.data.materials.append(mm_)
mist.visible_shadow = False

sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 0.5
sun.angle = math.radians(30)
sun.color = (0.8, 0.86, 0.92)
so = bpy.data.objects.new("Sun", sun)
sc.collection.objects.link(so)
so.rotation_euler = (math.radians(60), 0, math.radians(170))

# ---------- cameras
cam = bpy.data.cameras.new("Cam")
co = bpy.data.objects.new("Cam", cam)
sc.collection.objects.link(co)
sc.camera = co
if CAM == "low":
    # crouched on the bank at the weir, lens just above the surf line, looking up-channel at the stakes and wreck
    co.location = (LOW_XY[0], LOW_XY[1], 0.6)  # standing in the shallows
    target = Vector((cx - 3.5, WY + 14, 0.7))
    cam.lens = 30
else:
    co.location = (cam_xy[0], cam_xy[1], height(*cam_xy) + 1.7)
    target = Vector((c_main(50) - 3, 50, -1.0))
    cam.lens = 24
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()

r = sc.render
r.engine = "CYCLES"
r.resolution_x, r.resolution_y = 1600, 900
r.resolution_percentage = int(os.environ.get("PCT", "100"))
sc.cycles.device = "CPU"
sc.cycles.samples = SAMPLES
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 4
sc.cycles.transparent_max_bounces = 16
sc.cycles.volume_bounces = 0
sc.cycles.volume_step_rate = 4
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.25"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
