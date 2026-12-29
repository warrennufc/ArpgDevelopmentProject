"""The Wrack Mother's lair (Act 1 boss): the dead lighthouse on its basalt point below Ballywrack, its base broken open
by the sea, the flooded cleft where Lady Aoife, the Queen's admiral, nests under the upturned hull of her flagship.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_the_dead_lighthouse.py -- out.png 48
  RAIN=0.3 python tools/art/inspiration/blender/post.py out.png 01_the_dead_lighthouse.jpg
Env: CAM=approach|lair, PCT=50 for half-size tests, NORENDER=1 to build only, DENSITY=0.3 for quick builds.
"""
import math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, Quaternion, noise

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "..", "..", "..", "..", "tools", "art", "inspiration", "blender", "scene_kit.py")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/lair/lair.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "approach")
DENS = float(os.environ.get("DENSITY", "1.0"))
CACHE = os.environ.get("SIMCACHE", "/tmp/lair_cache")
os.makedirs(CACHE, exist_ok=True)
random.seed(1588)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

# ================================================================ land
# Sea to the north and east. The basalt cliff (Ballywrack on top) runs up the west side. A low rock shelf of ledges and
# pools runs out from the cliff foot to the point, where the old lighthouse stands. A sea-cut gully runs from the
# breach in the tower's foot back across the shelf: the flooded way into the lair, and the boss's ground.
WATER = 0.0
T = Vector((2.0, 64.0, 0.0))  # lighthouse centre
BREACH_A = math.radians(-72)  # breach faces south-south-east, back along the gully
TR0, TR1, TWALL, TTOP = 6.9, 6.1, 2.9, 20.0  # outer radius at foot and top, wall thickness, main tower height


def gully_x(y):
    return 6.5 + 2.6 * math.sin(y * 0.07 + 1.0)


def cliff_x(y):
    return -26.0 - 5.0 * math.sin(y * 0.045) + 2.5 * noise.noise(Vector((0.0, y * 0.12, 9.0))) + 2.2 * math.sin(y * 0.21 + 0.5)


def coast_d(x, y):
    """Positive out at sea."""
    north = y - (84.0 + 6.0 * math.sin(x * 0.06))
    east = x - (25.0 + 4.0 * math.sin(y * 0.08)) - max(0.0, 40.0 - y) * 0.35
    return max(north, east)


def H(x, y):
    h = 0.8 + 0.35 * fbm(x, y, 0.06, 1.0) + 0.12 * fbm(x, y, 0.35, 2.0) + 0.035 * nz(x, y, 3.0, 3.0)
    # ledges: soft terraces in the shelf, the bedding of the rock
    q = h * 3.0
    h = (math.floor(q) + smooth(0.55, 0.95, q - math.floor(q))) / 3.0 * 0.7 + h * 0.3
    # rock pools
    p = fbm(x, y, 0.11, 7.0)
    h -= 0.95 * smooth(0.12, 0.32, p)
    # the headland round the tower and the neck back to the cliff
    dT = math.hypot(x - T.x, (y - T.y) * 0.9)
    h += 3.4 * (1 - smooth(8.0, 21.0, dT))
    neck = abs(y - (66.0 + 0.1 * x)) if -30 < x < T.x else 99
    h += 2.0 * (1 - smooth(5.0, 12.0, neck))
    # out to sea
    c = coast_d(x, y)
    if c > 0:
        h -= min(6.0, 0.16 * c ** 1.25)
    # the gully: a flooded cleft cut back from the breach
    if -14 < y < 62:
        g = abs(x - gully_x(y))
        wdt = 2.4 + 1.1 * nz(0, y, 0.15, 4.0)
        m = (1 - smooth(wdt * 0.55, wdt + 1.6, g)) * smooth(-14.0, -4.0, y)
        h = h * (1 - m) + (-0.75 + 0.15 * nz(x, y, 0.6, 5.0)) * m
    # flooded inside the tower and in the breach mouth
    rT = math.hypot(x - T.x, y - T.y)
    if rT < TR0 - TWALL + 0.3:
        h = -0.9
    # the cliff and its scree
    c2 = x - cliff_x(y)
    crag = 23.0 + 3.0 * fbm(x, y, 0.05, 11.0)
    h += crag * (1 - smooth(-5.5, 0.6, c2 + 1.8 * fbm(x, y, 0.25, 12.0)))
    h += 3.6 * (1 - smooth(-1.0, 10.0, c2)) * (0.55 + 0.45 * fbm(x, y, 0.2, 13.0))
    return h


# security-ok: py-eval offline Blender art tool runs its own committed sibling source; never shipped, no outside input
exec(open(KIT).read())  # helpers and shared materials (needs H, sc, COL, CACHE)


def grid_mesh(name, x0, x1, y0, y1, nx, ny, ypow=1.0, material=None):
    v, f = [], []
    for j in range(ny + 1):
        y = y0 + (y1 - y0) * (j / ny) ** ypow
        for i in range(nx + 1):
            x = x0 + (x1 - x0) * i / nx
            v.append((x, y, H(x, y)))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            f.append((a, a + 1, a + nx + 2, a + nx + 1))
    return mesh_obj(name, v, f, material)


def mix_rgb(n, l, fac, a, b, blend="MIX"):
    m_ = n.new("ShaderNodeMix")
    m_.data_type = "RGBA"
    m_.blend_type = blend
    for slot, val in (("Factor", fac), ("A", a), ("B", b)):
        if isinstance(val, (tuple, float, int)):
            m_.inputs[slot].default_value = val
        else:
            l.new(val, m_.inputs[slot])
    return m_.outputs["Result"]


def mrange(n, l, src, a, b, c=0.0, d=1.0):
    r_ = node(n, "ShaderNodeMapRange", **{"From Min": a, "From Max": b, "To Min": c, "To Max": d})
    l.new(src, r_.inputs[0])
    return r_.outputs[0]


# ---------------------------------------------------------------- shore rock: wet basalt with weed, barnacle and lichen bands by height
def shore_rock(name, base=(0.045, 0.047, 0.052, 1), scale=1.0):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sep.inputs[0])
    z = sep.outputs["Z"]
    tx = node(n, "ShaderNodeTexNoise", Scale=1.6 * scale, Detail=10.0, Roughness=0.62)
    l.new(geo.outputs["Position"], tx.inputs["Vector"])
    fine = node(n, "ShaderNodeTexNoise", Scale=22.0 * scale, Detail=8.0)
    l.new(geo.outputs["Position"], fine.inputs["Vector"])
    vor = node(n, "ShaderNodeTexVoronoi", Scale=3.0 * scale)
    vor.feature = "DISTANCE_TO_EDGE"
    l.new(geo.outputs["Position"], vor.inputs["Vector"])
    rr = n.new("ShaderNodeValToRGB")
    rr.color_ramp.elements[0].color = base
    rr.color_ramp.elements[1].color = tuple(min(1, c * 2.6) for c in base[:3]) + (1,)
    e = rr.color_ramp.elements.new(0.55)
    e.color = (0.07, 0.062, 0.058, 1)  # warmer brown-grey weathering
    l.new(tx.outputs["Fac"], rr.inputs[0])
    col = mix_rgb(n, l, 0.35, rr.outputs[0], fine.outputs["Color"], "MULTIPLY")
    oi = n.new("ShaderNodeObjectInfo")
    ov = n.new("ShaderNodeValToRGB")
    ov.color_ramp.elements[0].color = (0.62, 0.62, 0.66, 1)
    ov.color_ramp.elements[1].color = (1.45, 1.38, 1.3, 1)
    l.new(oi.outputs["Random"], ov.inputs[0])
    col = mix_rgb(n, l, 1.0, col, ov.outputs[0], "MULTIPLY")
    # joints only in patches and thin, or the shelf reads as crazy paving
    cm = node(n, "ShaderNodeTexNoise", Scale=0.35 * scale, Detail=3.0)
    l.new(geo.outputs["Position"], cm.inputs["Vector"])
    cr0 = mrange(n, l, vor.outputs["Distance"], 0.0, 0.012, 1.0, 0.0)
    crm = n.new("ShaderNodeMath")
    crm.operation = "MULTIPLY"
    l.new(cr0, crm.inputs[0])
    l.new(mrange(n, l, cm.outputs["Fac"], 0.5, 0.62, 0.0, 0.7), crm.inputs[1])
    cracks = crm.outputs[0]
    col = mix_rgb(n, l, cracks, col, (0.012, 0.012, 0.013, 1))
    # bands: weed (olive-brown) low, barnacles (salt white-grey) above, black lichen splash zone, grey-yellow crotal high
    bn = node(n, "ShaderNodeTexNoise", Scale=4.0 * scale, Detail=6.0)
    l.new(geo.outputs["Position"], bn.inputs["Vector"])
    zj = n.new("ShaderNodeMath")
    zj.operation = "MULTIPLY_ADD"
    zj.inputs[1].default_value = 0.6
    l.new(bn.outputs["Fac"], zj.inputs[0])
    l.new(z, zj.inputs[2])
    zz = zj.outputs[0]
    weed = n.new("ShaderNodeMath")
    weed.operation = "MULTIPLY"
    l.new(mrange(n, l, zz, 0.75, 0.45), weed.inputs[0])
    l.new(mrange(n, l, fine.outputs["Fac"], 0.35, 0.55), weed.inputs[1])
    col = mix_rgb(n, l, weed.outputs[0], col, (0.05, 0.045, 0.018, 1))
    barn = n.new("ShaderNodeMath")
    barn.operation = "MULTIPLY"
    band = n.new("ShaderNodeMath")
    band.operation = "MINIMUM"
    l.new(mrange(n, l, zz, 0.5, 0.8), band.inputs[0])
    l.new(mrange(n, l, zz, 1.6, 1.25), band.inputs[1])
    l.new(band.outputs[0], barn.inputs[0])
    bspeck = node(n, "ShaderNodeTexNoise", Scale=60.0 * scale, Detail=4.0)
    l.new(geo.outputs["Position"], bspeck.inputs["Vector"])
    l.new(mrange(n, l, bspeck.outputs["Fac"], 0.42, 0.6), barn.inputs[1])
    col = mix_rgb(n, l, barn.outputs[0], col, (0.19, 0.185, 0.17, 1))
    blk = n.new("ShaderNodeMath")
    blk.operation = "MINIMUM"
    l.new(mrange(n, l, zz, 1.4, 1.8), blk.inputs[0])
    l.new(mrange(n, l, zz, 3.2, 2.6), blk.inputs[1])
    col = mix_rgb(n, l, blk.outputs[0], col, (0.012, 0.012, 0.012, 1))
    lich = n.new("ShaderNodeMath")
    lich.operation = "MULTIPLY"
    l.new(mrange(n, l, zz, 2.6, 3.4), lich.inputs[0])
    ln_ = node(n, "ShaderNodeTexNoise", Scale=7.0 * scale, Detail=8.0)
    l.new(geo.outputs["Position"], ln_.inputs["Vector"])
    l.new(mrange(n, l, ln_.outputs["Fac"], 0.55, 0.68, 0.0, 0.8), lich.inputs[1])
    col = mix_rgb(n, l, lich.outputs[0], col, (0.3, 0.29, 0.2, 1))
    l.new(col, b.inputs["Base Color"])
    # wet: glossy near the water, dulling with height
    l.new(mrange(n, l, zz, 0.3, 2.2, 0.12, 0.62), b.inputs["Roughness"])
    hs = n.new("ShaderNodeMath")
    hs.operation = "ADD"
    l.new(tx.outputs["Fac"], hs.inputs[0])
    l.new(cracks, hs.inputs[1])
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.05)
    bp.invert = True
    l.new(hs.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


ROCK = shore_rock("ShoreRock")
BASALT = shore_rock("Basalt", (0.032, 0.034, 0.04, 1), 1.8)

# ---------------------------------------------------------------- terrain: rock shelf, cliff, cliff-top turf
land = grid_mesh("Land", -60, 70, -14, 170, 560, 520, 1.55)
m, n, l = mat("Ground")
b = n["Principled BSDF"]
geo = n.new("ShaderNodeNewGeometry")
sep = n.new("ShaderNodeSeparateXYZ")
l.new(geo.outputs["Position"], sep.inputs[0])
# rock everywhere, turf on flat tops above 2.6 m and on the cliff top
gn = node(n, "ShaderNodeTexNoise", Scale=0.5, Detail=8.0)
l.new(geo.outputs["Position"], gn.inputs["Vector"])
gramp = n.new("ShaderNodeValToRGB")
gramp.color_ramp.elements[0].color = (0.04, 0.075, 0.022, 1)  # salt-burnt winter turf
gramp.color_ramp.elements[1].color = (0.19, 0.15, 0.085, 1)  # dead bent and sea-pink cushions gone brown
e = gramp.color_ramp.elements.new(0.45)
e.color = (0.085, 0.08, 0.045, 1)
l.new(gn.outputs["Fac"], gramp.inputs[0])
flat = n.new("ShaderNodeSeparateXYZ")
l.new(geo.outputs["Normal"], flat.inputs[0])
tm = n.new("ShaderNodeMath")
tm.operation = "MULTIPLY"
l.new(mrange(n, l, flat.outputs["Z"], 0.8, 0.93), tm.inputs[0])
l.new(mrange(n, l, sep.outputs["Z"], 2.8, 3.6), tm.inputs[1])
# use the shore rock shader as the base and blend turf over it
b.inputs["Roughness"].default_value = 0.95
b.inputs["Specular IOR Level"].default_value = 0.2
land.data.materials.append(ROCK)
TURF = m
l.new(gramp.outputs[0], b.inputs["Base Color"])
# turf as a second material on faces that are flat and high
land.data.materials.append(TURF)
for p in land.data.polygons:
    c = p.center
    if p.normal.z > 0.86 and c.z > 3.0 and (c.x < cliff_x(c.y) - 2 or math.hypot(c.x - T.x, c.y - T.y) < 19):
        p.material_index = 1
    p.use_smooth = True

# ---------------------------------------------------------------- the sea: Atlantic swell, foam on the reefs
bpy.ops.mesh.primitive_grid_add(x_subdivisions=360, y_subdivisions=420, size=1, location=(10, 80, WATER))
sea = bpy.context.object
sea.scale = (180, 200, 1)
bpy.ops.object.transform_apply(scale=True)
oc = sea.modifiers.new("Ocean", "OCEAN")
oc.geometry_mode = "DISPLACE"
oc.spatial_size = 30
oc.resolution = 12
oc.wave_scale = 0.35
oc.choppiness = 1.1
oc.wind_velocity = 11
oc.use_foam = True
oc.foam_layer_name = "foam"
oc.foam_coverage = 0.25
wm, wn, wl = mat("Sea")
wb = wn["Principled BSDF"]
wb.inputs["Base Color"].default_value = (0.01, 0.02, 0.022, 1)
wb.inputs["Roughness"].default_value = 0.05
wb.inputs["IOR"].default_value = 1.333
fa = wn.new("ShaderNodeAttribute")
fa.attribute_name = "foam"
fv = mrange(wn, wl, fa.outputs["Fac"], 0.25, 0.9)
fnz = node(wn, "ShaderNodeTexNoise", Scale=9.0, Detail=8.0)
fm_ = wn.new("ShaderNodeMath")
fm_.operation = "MULTIPLY"
wl.new(fv, fm_.inputs[0])
wl.new(mrange(wn, wl, fnz.outputs["Fac"], 0.4, 0.62), fm_.inputs[1])
wl.new(mix_rgb(wn, wl, fm_.outputs[0], (0.01, 0.02, 0.022, 1), (0.5, 0.52, 0.53, 1)), wb.inputs["Base Color"])
wl.new(mrange(wn, wl, fm_.outputs[0], 0.0, 1.0, 0.05, 0.6), wb.inputs["Roughness"])
sea.data.materials.append(wm)
# the Ocean modifier has no vertex group, so the shelf gets its own flat, calm water sheet
oc.use_normals = False
calm = grid_mesh("CalmWater", -30, 32, -14, 90, 2, 2)
for v in calm.data.vertices:
    v.co.z = WATER + 0.02
CALM = simple_mat("CalmWater", (0.006, 0.01, 0.011, 1), 0.03)
CALM.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.333
calm.data.materials.append(CALM)
# rain rings on the calm water
cn, cl = CALM.node_tree.nodes, CALM.node_tree.links
rv = node(cn, "ShaderNodeTexVoronoi", Scale=5.0)
ctc = cn.new("ShaderNodeTexCoord")
cl.new(ctc.outputs["Object"], rv.inputs["Vector"])
ring = mrange(cn, cl, rv.outputs["Distance"], 0.18, 0.24, 0.0, 1.0)
rb = node(cn, "ShaderNodeBump", Strength=0.05, Distance=0.02)
cl.new(ring, rb.inputs["Height"])
cl.new(rb.outputs[0], cn["Principled BSDF"].inputs["Normal"])
# the swell sheet only outside the shelf
for v in sea.data.vertices:
    if coast_d(v.co.x, v.co.y) < -2 and v.co.x > -28:
        v.co.z = WATER - 3.0

# ================================================================ the dead lighthouse
# Hook Head type: a squat, massive round tower of coursed limestone, battered at the foot, walls ~3 m thick, a corbelled
# parapet, and a narrower lantern turret above with the iron fire basket. The basket is cold. The sea has torn open the foot.
TOWERSTONE = None


def tower_stone(name):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    uv = n.new("ShaderNodeUVMap")
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sep.inputs[0])
    wob = node(n, "ShaderNodeTexNoise", Scale=0.9, Detail=3.0)
    l.new(uv.outputs["UV"], wob.inputs["Vector"])
    wv = n.new("ShaderNodeVectorMath")
    wv.operation = "MULTIPLY_ADD"
    wv.inputs[1].default_value = (0.14, 0.09, 0.0)
    l.new(wob.outputs["Color"], wv.inputs[0])
    l.new(uv.outputs["UV"], wv.inputs[2])
    br = node(n, "ShaderNodeTexBrick", Scale=1.0, **{"Mortar Size": 0.035, "Mortar Smooth": 0.5, "Bias": 0.0,
                                                     "Brick Width": 0.7, "Row Height": 0.34})
    br.offset = 0.47
    br.squash = 0.62
    br.squash_frequency = 3
    br.inputs["Color1"].default_value = (0.25, 0.245, 0.225, 1)
    br.inputs["Color2"].default_value = (0.11, 0.11, 0.1, 1)
    br.inputs["Mortar"].default_value = (0.2, 0.195, 0.18, 1)
    l.new(wv.outputs[0], br.inputs["Vector"])
    gr = node(n, "ShaderNodeTexNoise", Scale=11.0, Detail=10.0)
    l.new(geo.outputs["Position"], gr.inputs["Vector"])
    col = mix_rgb(n, l, 0.55, br.outputs["Color"], gr.outputs["Color"], "MULTIPLY")
    pt = node(n, "ShaderNodeTexNoise", Scale=0.35, Detail=5.0, Roughness=0.6)
    l.new(geo.outputs["Position"], pt.inputs["Vector"])
    ptr = n.new("ShaderNodeValToRGB")
    ptr.color_ramp.elements[0].color = (0.45, 0.46, 0.47, 1)
    ptr.color_ramp.elements[1].color = (1.05, 1.0, 0.9, 1)
    l.new(pt.outputs["Fac"], ptr.inputs[0])
    col = mix_rgb(n, l, 1.0, col, ptr.outputs[0], "MULTIPLY")
    # rain and soot streaks
    stm = n.new("ShaderNodeMapping")
    stm.inputs["Scale"].default_value = (2.2, 0.12, 1.0)
    l.new(uv.outputs["UV"], stm.inputs[0])
    st = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=4.0)
    l.new(stm.outputs[0], st.inputs["Vector"])
    col = mix_rgb(n, l, mrange(n, l, st.outputs["Fac"], 0.45, 0.66, 0.0, 0.7), col, (0.03, 0.032, 0.03, 1))
    # rust bleeding from the iron basket down the turret
    rs = mix_rgb(n, l, mrange(n, l, st.outputs["Fac"], 0.6, 0.72, 0.0, 1.0), (0, 0, 0, 1), (1, 1, 1, 1))
    rz = mrange(n, l, sep.outputs["Z"], 18.5, 24.0, 0.0, 0.55)
    rm = n.new("ShaderNodeMath")
    rm.operation = "MULTIPLY"
    l.new(rz, rm.inputs[0])
    sr = n.new("ShaderNodeSeparateColor")
    l.new(rs, sr.inputs[0])
    l.new(sr.outputs[0], rm.inputs[1])
    col = mix_rgb(n, l, rm.outputs[0], col, (0.13, 0.065, 0.03, 1))
    # salt crust, black tar line and green weed at the foot, by height above the water
    zn = node(n, "ShaderNodeTexNoise", Scale=1.5, Detail=4.0)
    l.new(geo.outputs["Position"], zn.inputs["Vector"])
    zj = n.new("ShaderNodeMath")
    zj.operation = "MULTIPLY_ADD"
    zj.inputs[1].default_value = 1.2
    l.new(zn.outputs["Fac"], zj.inputs[0])
    l.new(sep.outputs["Z"], zj.inputs[2])
    col = mix_rgb(n, l, mrange(n, l, zj.outputs[0], 5.0, 3.0, 0.0, 0.8), col, (0.012, 0.013, 0.012, 1))
    col = mix_rgb(n, l, mrange(n, l, zj.outputs[0], 1.8, 1.0, 0.0, 0.9), col, (0.04, 0.05, 0.02, 1))
    lnz = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=8.0)
    l.new(geo.outputs["Position"], lnz.inputs["Vector"])
    col = mix_rgb(n, l, mrange(n, l, lnz.outputs["Fac"], 0.6, 0.72, 0.0, 0.7), col, (0.24, 0.235, 0.15, 1))
    l.new(col, b.inputs["Base Color"])
    l.new(mrange(n, l, sep.outputs["Z"], 0.5, 4.0, 0.25, 0.8), b.inputs["Roughness"])
    hs = n.new("ShaderNodeMath")
    hs.operation = "MULTIPLY_ADD"
    hs.inputs[1].default_value = 0.25
    l.new(gr.outputs["Fac"], hs.inputs[0])
    l.new(br.outputs["Fac"], hs.inputs[2])
    bp = node(n, "ShaderNodeBump", Strength=0.9, Distance=0.06)
    bp.invert = True
    l.new(hs.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


TOWERSTONE = tower_stone("TowerStone")


def round_wall(name, cx, cy, z0, z1, r0, r1, thick, na, nz_, hole=None, jitter=0.05, material=None):
    """A thick round wall as outer and inner shells joined at every edge. hole(a, z) -> True removes that cell."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    O, I = {}, {}
    keep = {}
    for i in range(na):
        a = (i + 0.5) / na * 2 * math.pi
        for k in range(nz_):
            z = z0 + (z1 - z0) * (k + 0.5) / nz_
            keep[(i, k)] = not (hole and hole(a, z))

    def kept(i, k):
        return keep.get((i % na, k), False)

    edge = set()
    for (i, k), kp in keep.items():
        if not kp:
            for di in (0, 1):
                for dk in (0, 1):
                    edge.add(((i + di) % na, k + dk))
    for i in range(na):
        a = i / na * 2 * math.pi
        for k in range(nz_ + 1):
            z = z0 + (z1 - z0) * k / nz_
            t = (z - z0) / (z1 - z0)
            r = r0 + (r1 - r0) * t
            j = jitter * noise.noise(Vector((a * 4.0, z * 0.8, 3.0)))
            dz = 0.0
            if (i, k) in edge:
                j += random.uniform(-0.35, 0.15)
                dz = random.uniform(-0.25, 0.25)
            ca, sa = math.cos(a), math.sin(a)
            O[(i, k)] = bm.verts.new((cx + (r + j) * ca, cy + (r + j) * sa, z + dz))
            ri = r - thick + 0.6 * j
            I[(i, k)] = bm.verts.new((cx + ri * ca, cy + ri * sa, z + dz))

    def face(vs, uvs):
        try:
            f = bm.faces.new(vs)
        except ValueError:
            return
        for lp, uvv in zip(f.loops, uvs):
            lp[uvl].uv = uvv

    def U(i, r):
        return i / na * 2 * math.pi * r

    for i in range(na):
        i2 = (i + 1) % na
        for k in range(nz_):
            if not kept(i, k):
                continue
            za, zb = z0 + (z1 - z0) * k / nz_, z0 + (z1 - z0) * (k + 1) / nz_
            face((O[(i, k)], O[(i2, k)], O[(i2, k + 1)], O[(i, k + 1)]),
                 ((U(i, r0), za), (U(i + 1, r0), za), (U(i + 1, r0), zb), (U(i, r0), zb)))
            face((I[(i, k + 1)], I[(i2, k + 1)], I[(i2, k)], I[(i, k)]),
                 ((U(i, r0), zb), (U(i + 1, r0), zb), (U(i + 1, r0), za), (U(i, r0), za)))
            # sides where the neighbour is gone (or at the top)
            if not kept(i - 1, k):
                face((O[(i, k + 1)], I[(i, k + 1)], I[(i, k)], O[(i, k)]),
                     ((0, zb), (thick, zb), (thick, za), (0, za)))
            if not kept(i + 1, k):
                face((O[(i2, k)], I[(i2, k)], I[(i2, k + 1)], O[(i2, k + 1)]),
                     ((0, za), (thick, za), (thick, zb), (0, zb)))
            if k == nz_ - 1 or not kept(i, k + 1):
                face((O[(i, k + 1)], O[(i2, k + 1)], I[(i2, k + 1)], I[(i, k + 1)]),
                     ((U(i, r0), 0), (U(i + 1, r0), 0), (U(i + 1, r0), thick), (U(i, r0), thick)))
            if k > 0 and not kept(i, k - 1):
                face((I[(i, k)], I[(i2, k)], O[(i2, k)], O[(i, k)]),
                     ((U(i, r0), 0), (U(i + 1, r0), 0), (U(i + 1, r0), thick), (U(i, r0), thick)))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.0001)
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material or TOWERSTONE)
    return link_obj(name, me)


def angdiff(a, b):
    return (a - b + math.pi) % (2 * math.pi) - math.pi


BR_W = math.radians(31)


def breach(a, z):
    d = angdiff(a, BREACH_A) / BR_W
    if abs(d) >= 1:
        return False
    top = 10.0 * (1 - d * d) ** 0.6 + 1.3 * noise.noise(Vector((a * 7.0, 1.0, 2.0))) - 0.6
    return z < top


tower = round_wall("Lighthouse", T.x, T.y, -1.5, TTOP, TR0, TR1, TWALL, 132, 58, breach)
sub = tower.modifiers.new("Rubble", "DISPLACE")
rub_tex = bpy.data.textures.new("RubbleTex", "CLOUDS")
rub_tex.noise_scale = 0.35
sub.texture = rub_tex
sub.strength = 0.06
sub.texture_coords = "GLOBAL"
for p in tower.data.polygons:
    p.use_smooth = False
# corbelled parapet ring: a projecting string course on corbels, then merlons
ring_o = round_wall("Parapet", T.x, T.y, TTOP - 0.1, TTOP + 1.4, TR1 + 0.45, TR1 + 0.4, 0.55, 120, 3,
                    lambda a, z: z > TTOP + 0.6 and int(a / (2 * math.pi) * 40) % 2 == 1)
# a bite out of the parapet on the seaward side where it fell
CORBEL = bpy.data.meshes.new("Corbel")
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    v.co = Vector((v.co.x * 0.5, v.co.y * 0.32, v.co.z * 0.6 + (0.15 if v.co.x > 0 else 0) * (v.co.z < 0)))
bm.to_mesh(CORBEL)
bm.free()
CORBEL.materials.append(TOWERSTONE)
for k in range(40):
    a = (k + 0.25) / 40 * 2 * math.pi
    o = link_obj("Corbel", CORBEL)
    o.location = (T.x + (TR1 + 0.15) * math.cos(a), T.y + (TR1 + 0.15) * math.sin(a), TTOP - 0.55)
    o.rotation_euler = (0, 0, a)
# lantern turret on the roof, offset to the landward side, with its own crenels
TU = Vector((T.x - 1.2, T.y + 0.6, 0))
turret = round_wall("Turret", TU.x, TU.y, TTOP - 0.2, TTOP + 5.4, 3.0, 2.85, 0.8, 72, 14,
                    lambda a, z: (z > TTOP + 4.6 and int(a / (2 * math.pi) * 20) % 2 == 1) or
                    (abs(angdiff(a, math.radians(-60))) < 0.12 and TTOP + 1.0 < z < TTOP + 2.6))
roof = grid_mesh("Roof", T.x - TR1, T.x + TR1, T.y - TR1, T.y + TR1, 2, 2)
for v in roof.data.vertices:
    v.co.z = TTOP - 0.05
roof.data.materials.append(TOWERSTONE)
# loops: tiny deep-set slit windows (dark), climbing the stair
LOOP = simple_mat("Loop", (0.004, 0.004, 0.005, 1), 0.9)
for k in range(9):
    a = BREACH_A + math.radians(-40 + k * 47) + 0.3 * math.sin(k * 2.1)
    if abs(angdiff(a, BREACH_A)) < BR_W + 0.15:
        continue
    z = 9.5 + k * 1.15
    r = TR0 + (TR1 - TR0) * (z + 1.5) / (TTOP + 1.5) + 0.03
    ca, sa = math.cos(a), math.sin(a)
    t_ = Vector((-sa, ca, 0))
    c = Vector((T.x + r * ca, T.y + r * sa, z))
    pts = [c - t_ * 0.11, c + t_ * 0.11, c + t_ * 0.11 + Vector((0, 0, 0.85)), c - t_ * 0.11 + Vector((0, 0, 0.85))]
    mesh_obj("Loop", pts, [(0, 1, 2, 3)], LOOP)
# the doorway high on the landward side (round-tower habit), and the old stair scar
# the fire basket: an iron cage on a spike, cold, full of black ash, a dead crow on the rim
bk = Vector((TU.x, TU.y, TTOP + 5.4))
for k in range(14):
    a = k / 14 * 2 * math.pi
    p0 = bk + Vector((0.55 * math.cos(a), 0.55 * math.sin(a), 0.2))
    p1 = bk + Vector((1.05 * math.cos(a + 0.1), 1.05 * math.sin(a + 0.1), 1.5))
    tube("BasketBar", [p0, p0.lerp(p1, 0.5) + Vector((0, 0, 0.05)), p1], 0.035, RUST, segs=6, seed=k, taper=0.0)
for zz, rr in ((0.2, 0.55), (0.85, 0.8), (1.5, 1.07)):
    curve_obj("BasketHoop", [(bk.x + rr * math.cos(a), bk.y + rr * math.sin(a), bk.z + zz)
                             for a in [i / 30 * 2 * math.pi for i in range(30)]], 0.03, RUST, cyclic=True)
tube("BasketPost", [bk + Vector((0, 0, -0.6)), bk + Vector((0, 0, 0.3))], 0.12, RUST, segs=8)
ASH = simple_mat("ColdAsh", (0.03, 0.03, 0.03, 1), 0.95, bump=0.6, bscale=20, var=0.7)
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.82, location=bk + Vector((0, 0, 0.7)))
ash = bpy.context.object
ash.scale = (1, 1, 0.55)
ash.data.materials.append(ASH)

# ================================================================ geology: basalt columns at the point, slabs and boulders on the shelf
COLS = []
random.seed(21)
for k in range(7):
    bm = bmesh.new()
    sides = random.choice((5, 6, 6, 6, 7))
    r = random.uniform(0.26, 0.34)
    ring_b, ring_t = [], []
    tilt = Vector((random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), 1.0))
    for s in range(sides):
        a = s / sides * 2 * math.pi + random.uniform(-0.15, 0.15)
        rr = r * random.uniform(0.85, 1.1)
        x, y = rr * math.cos(a), rr * math.sin(a)
        ring_b.append(bm.verts.new((x, y, -6.0)))
        ring_t.append(bm.verts.new((x, y, (tilt.x * x + tilt.y * y) * 0.8)))
    for s in range(sides):
        bm.faces.new((ring_b[s], ring_b[(s + 1) % sides], ring_t[(s + 1) % sides], ring_t[s]))
    bm.faces.new(ring_t)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v.co.z > -1 for v in e.verts)], offset=0.03, segments=2,
                    affect="EDGES", clamp_overlap=True)
    for v in bm.verts:
        v.co += Vector((0, 0, 0)) + 0.012 * Vector((noise.noise(v.co * 6 + Vector((k, 0, 0))),) * 3)
    me = bpy.data.meshes.new(f"Column{k}")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(BASALT)
    COLS.append(me)
n_cols = 0
hx = 0.58
for j in range(-60, 60):
    for i in range(-60, 60):
        x = T.x + i * hx + (j % 2) * hx / 2
        y = T.y + j * hx * 0.866
        dT = math.hypot(x - T.x, y - T.y)
        if dT < TR0 + 0.4 or dT > 24 or random.random() > DENS:
            continue
        g = abs(x - gully_x(y)) if y < 62 else 99
        if g < 3.2:
            continue
        patch = fbm(x, y, 0.09, 40.0)
        if patch < -0.05 + 0.25 * smooth(14, 24, dT):
            continue
        h = H(x, y)
        if h < -1.2:
            continue
        o = link_obj("Col", random.choice(COLS))
        step = 0.22 * round(fbm(x, y, 0.7, 41.0) * 5)  # stepped tops, as at a causeway
        o.location = (x, y, max(h, -0.3) + 0.1 + step + random.uniform(-0.05, 0.05))
        o.rotation_euler = (random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), random.uniform(0, 6.28))
        s = random.uniform(0.9, 1.12)
        o.scale = (s, s, 1)
        n_cols += 1
print("columns", n_cols)

STONES = []
random.seed(31)
for k in range(16):
    bm = bmesh.new()
    sx_, sy_, sz_ = random.uniform(0.8, 1.3), random.uniform(0.55, 0.95), random.uniform(0.3, 0.6)
    for i in range(26):
        d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized() * random.uniform(0.7, 1.0)
        bm.verts.new((d.x * sx_, d.y * sy_, d.z * sz_))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.04, segments=2, affect="EDGES", clamp_overlap=True)
    me = bpy.data.meshes.new(f"Boulder{k}")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(ROCK)
    STONES.append(me)
occupied = {}


def free_spot(x, y, r):
    cx_, cy_ = int(x // 2), int(y // 2)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            for (ox, oy, orr) in occupied.get((cx_ + di, cy_ + dj), []):
                if math.hypot(x - ox, y - oy) < 1.75 * max(r, orr):
                    return False
    occupied.setdefault((cx_, cy_), []).append((x, y, r))
    return True


nb = 0
for _ in range(int(2600 * DENS)):
    x, y = random.uniform(-24, 30), random.uniform(-10, 80)
    if coast_d(x, y) > 6 or x < cliff_x(y) + 2:
        continue
    s = random.uniform(0.15, 0.5) ** 1.4 * 3.2
    if not free_spot(x, y, s):
        continue
    h = H(x, y)
    o = link_obj("Boulder", random.choice(STONES))
    o.location = (x, y, h - s * 0.25)
    o.rotation_euler = (random.uniform(-0.25, 0.25), random.uniform(-0.25, 0.25), random.uniform(0, 6.28))
    o.scale = (s, s * random.uniform(0.8, 1.1), s * random.uniform(0.7, 1.0))
    nb += 1
print("boulders", nb)
# rockfall at the cliff foot: big angular blocks
for _ in range(int(220 * DENS)):
    y = random.uniform(-10, 80)
    x = cliff_x(y) + random.uniform(0.5, 9.0)
    s = random.uniform(0.8, 3.0)
    o = link_obj("Fall", random.choice(STONES))
    o.location = (x, y, H(x, y) - s * 0.2)
    o.rotation_euler = (random.uniform(-0.6, 0.6), random.uniform(-0.6, 0.6), random.uniform(0, 6.28))
    o.scale = (s, s, s * 0.8)
# the cliff face: organ-pipe basalt columns (Fair Head), standing in ranks along the foot, broken off at different heights
random.seed(37)
ncc = 0
y = -14.0
while y < 92:
    for rank in range(3):
        x = cliff_x(y) - 2.2 - rank * 0.55 + random.uniform(-0.15, 0.15)
        top = H(x - 3.0, y) - 0.6 - 7.0 * max(0.0, noise.noise(Vector((y * 0.12, rank * 0.3, 7.0)))) - random.uniform(0.0, 2.6) * (1 if random.random() < 0.8 else 3.0)
        base = H(x + 1.5, y) - 1.0
        if top - base < 3:
            continue
        o = link_obj("CliffCol", random.choice(COLS))
        s_ = random.uniform(1.6, 2.4)
        o.location = (x, y, top)
        o.scale = (s_, s_, (top - base) / 6.0 + 0.2)
        o.rotation_euler = (random.uniform(-0.02, 0.02), random.uniform(-0.04, 0.0), random.uniform(0, 6.28))
        ncc += 1
    y += random.uniform(0.75, 1.05)
print("cliff columns", ncc)
# fallen tower masonry: squared blocks heaped in the breach mouth and down the gully
BLOCKS = []
for k in range(6):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.05, segments=2, affect="EDGES")
    for v in bm.verts:
        v.co = Vector((v.co.x * random.uniform(0.9, 1.4), v.co.y * 0.6, v.co.z * 0.45)) + 0.04 * Vector(
            (noise.noise(v.co * 3 + Vector((k, 1, 0))),) * 3)
    me = bpy.data.meshes.new(f"Block{k}")
    bm.to_mesh(me)
    bm.free()
    uvl = me.uv_layers.new()
    for lp in me.loops:
        co = me.vertices[lp.vertex_index].co
        uvl.data[lp.index].uv = (co.x + co.y, co.z)
    me.materials.append(TOWERSTONE)
    BLOCKS.append(me)
random.seed(41)
mouth = Vector((T.x + TR0 * math.cos(BREACH_A), T.y + TR0 * math.sin(BREACH_A), 0))
for k in range(int(170 * max(DENS, 0.5))):
    t = random.random() ** 1.6
    y = mouth.y - t * 22 + random.uniform(-1, 1)
    side = random.choice((-1, 1))
    x = gully_x(y) + side * random.uniform(1.0, 4.5 + 3 * (1 - t))
    if k < 40:
        a = BREACH_A + random.uniform(-0.6, 0.6)
        rr = TR0 + random.uniform(-1.0, 2.0)
        x, y = T.x + rr * math.cos(a), T.y + rr * math.sin(a)
    o = link_obj("Block", random.choice(BLOCKS))
    s = random.uniform(0.6, 1.2)
    o.location = (x, y, max(H(x, y), -0.6) + 0.1 + (0.5 if k < 40 and random.random() < 0.4 else 0))
    o.rotation_euler = (random.uniform(-0.5, 0.5), random.uniform(-0.5, 0.5), random.uniform(0, 6.28))
    o.scale = (s, s, s)

# ================================================================ small things, instanced by particles: cobbles, shells, wrack, mussels, turf
def hull_pebble(name, seed, flat=0.55, matl=None):
    random.seed(seed)
    bm = bmesh.new()
    for i in range(18):
        d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized()
        bm.verts.new((d.x * random.uniform(0.8, 1.2), d.y * random.uniform(0.6, 1.0), d.z * flat))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    o = link_obj(name, me)
    sm = o.modifiers.new("S", "SUBSURF")
    sm.levels = sm.render_levels = 1
    me.materials.append(matl)
    return o


m, n, l = mat("Cobble")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeObjectInfo")
cr = n.new("ShaderNodeValToRGB")
cr.color_ramp.interpolation = "CONSTANT"
for pos, c in ((0.0, (0.04, 0.042, 0.048, 1)), (0.3, (0.16, 0.15, 0.14, 1)), (0.5, (0.09, 0.085, 0.07, 1)),
               (0.68, (0.075, 0.08, 0.075, 1)), (0.82, (0.33, 0.32, 0.3, 1)), (0.93, (0.14, 0.1, 0.085, 1))):
    e = cr.color_ramp.elements.new(pos) if pos > 0 else cr.color_ramp.elements[0]
    e.position = pos
    e.color = c
cr.color_ramp.elements.remove(cr.color_ramp.elements[-1]) if len(cr.color_ramp.elements) > 6 else None
l.new(pi_.outputs["Random"], cr.inputs[0])
cn_ = node(n, "ShaderNodeTexNoise", Scale=30.0, Detail=6.0)
l.new(mix_rgb(n, l, 0.4, cr.outputs[0], cn_.outputs["Color"], "MULTIPLY"), b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.3
COBBLE = m
pcol = bpy.data.collections.new("Pebbles")
COL.children.link(pcol)
for k in range(8):
    o = hull_pebble(f"Peb{k}", 100 + k, random.uniform(0.35, 0.7), COBBLE)
    COL.objects.unlink(o)
    pcol.objects.link(o)
# shells: limpet cones, mussels (blue-black), a few whelks
SHELL = simple_mat("Shell", (0.32, 0.3, 0.26, 1), 0.6, bump=0.3, bscale=80, var=0.5)
MUSSEL = simple_mat("Mussel", (0.012, 0.014, 0.025, 1), 0.2, bump=0.2, bscale=60, var=0.3)
scol = bpy.data.collections.new("Shells")
COL.children.link(scol)
bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=1.0, depth=0.55, location=(0, 0, 0.27))
lim = bpy.context.object
lim.data.materials.append(SHELL)
lim.name = "Limpet"
for k in range(3):
    o = hull_pebble(f"Mussel{k}", 200 + k, 0.35, MUSSEL)
    o.scale = (1.0, 0.45, 0.6)
    COL.objects.unlink(o)
    scol.objects.link(o)
COL.objects.unlink(lim)
scol.objects.link(lim)
# wrack: kelp straps and bladderwrack clumps lying draped on the rock
m, n, l = mat("Wrack")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeObjectInfo")
wr = n.new("ShaderNodeValToRGB")
wr.color_ramp.elements[0].color = (0.035, 0.022, 0.008, 1)  # kelp, near black-brown
wr.color_ramp.elements[1].color = (0.15, 0.11, 0.03, 1)  # dried wrack, ochre
e = wr.color_ramp.elements.new(0.45)
e.color = (0.06, 0.055, 0.015, 1)  # bladderwrack olive
e = wr.color_ramp.elements.new(0.8)
e.color = (0.075, 0.025, 0.02, 1)  # dulse, dark red
l.new(pi_.outputs["Random"], wr.inputs[0])
l.new(wr.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.25
b.inputs["Subsurface Weight"].default_value = 0.0
WRACK = m
wcol = bpy.data.collections.new("WrackClumps")
COL.children.link(wcol)


def wrack_clump(name, seed, n_=9, L=0.9):
    random.seed(seed)
    bm = bmesh.new()
    for s in range(n_):
        a = random.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        ln = L * random.uniform(0.5, 1.3)
        w = random.uniform(0.03, 0.09)
        prev = None
        base = Vector((random.gauss(0, 0.1), random.gauss(0, 0.1), 0))
        for k in range(9):
            t = k / 8
            p = base + d * ln * t + side * 0.12 * math.sin(t * 5 + s) + Vector((0, 0, 0.04 * math.sin(t * 9 + s) + 0.03))
            ww = w * (1 - 0.6 * t) * (1 + 0.3 * math.sin(t * 17 + s))
            tw = math.sin(t * 7 + s) * 0.6
            off = side * ww * math.cos(tw) + Vector((0, 0, ww * math.sin(tw)))
            v1, v2 = bm.verts.new(p + off), bm.verts.new(p - off)
            if prev:
                bm.faces.new((prev[0], prev[1], v2, v1))
            prev = (v1, v2)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(WRACK)
    o = link_obj(name, me)
    COL.objects.unlink(o)
    wcol.objects.link(o)
    return o


for k in range(6):
    wrack_clump(f"Wrack{k}", 300 + k, n_=random.randint(6, 14), L=random.uniform(0.5, 1.4))
# turf: grass tufts and sea-pink cushions on the high ground
m, n, l = mat("Grass")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeObjectInfo")
gr_ = n.new("ShaderNodeValToRGB")
gr_.color_ramp.elements[0].color = (0.05, 0.1, 0.03, 1)
gr_.color_ramp.elements[1].color = (0.3, 0.25, 0.13, 1)
e = gr_.color_ramp.elements.new(0.55)
e.color = (0.1, 0.12, 0.04, 1)
l.new(pi_.outputs["Random"], gr_.inputs[0])
l.new(gr_.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.8
GRASS = m
tcol = bpy.data.collections.new("Turf")
COL.children.link(tcol)
for k in range(4):
    o = grass_clump(f"Tuft{k}", 26, 0.1, 0.35, 0.09, 400 + k)
    COL.objects.unlink(o)
    tcol.objects.link(o)
    o.location = (0, 0, 0)
    o.hide_render = False
THRIFT = simple_mat("Thrift", (0.2, 0.11, 0.13, 1), 0.85, bump=0.5, bscale=90, var=0.4)  # sea-pink, winter-dulled
for k in range(2):
    o = hull_pebble(f"Thrift{k}", 500 + k, 0.5, THRIFT)
    o.scale = (0.12, 0.12, 0.08)
    COL.objects.unlink(o)
    tcol.objects.link(o)

em = grid_mesh("Scatter", -26, 30, -12, 80, 280, 380, 1.3)
groups = {k: em.vertex_groups.new(name=k) for k in ("peb", "shell", "wrack", "turf")}
for v in em.data.vertices:
    x, y, z = v.co
    g = abs(x - gully_x(y)) if y < 62 else 99
    sea_ = coast_d(x, y)
    r = fbm(x, y, 0.4, 60.0)
    inside = math.hypot(x - T.x, y - T.y) < TR0
    if inside or x < cliff_x(y) + 0.5:
        for gname in groups:
            groups[gname].add([v.index], 0.0, "REPLACE")
        continue
    peb = smooth(-0.4, -0.1, z) * (1 - smooth(0.9, 1.4, z)) * smooth(-0.3, 0.3, r + 0.1)
    peb = max(peb, (1 - smooth(1.2, 3.0, g)) * smooth(-0.9, -0.5, z) * 0.7)  # the gully floor is cobbled
    groups["peb"].add([v.index], peb, "REPLACE")
    groups["shell"].add([v.index], smooth(0.2, 0.5, z) * (1 - smooth(1.4, 1.8, z)) * smooth(0.0, 0.4, r), "REPLACE")
    strand = (1 - smooth(0.0, 0.5, abs(z - 0.55 - 0.15 * r))) * smooth(-0.2, 0.2, fbm(x, y, 0.15, 61.0))
    strand = max(strand, (1 - smooth(1.5, 3.0, g)) * smooth(-0.2, 0.5, z) * 0.6 * smooth(-0.2, 0.3, r))  # wrack heaped along the gully lips
    groups["wrack"].add([v.index], strand, "REPLACE")
    groups["turf"].add([v.index], smooth(2.8, 3.4, z) * smooth(-0.3, 0.1, r), "REPLACE")


def hair_ready(coll):
    """With use_rotations on (OB_Z or NOR, Blender 5.3), HAIR instances put the object's local Y along the hair (up)
    and spin round it. Bake each object's transform into its mesh and turn the mesh so its up (Z) becomes Y.
    Without this, wrack and pebbles stand on end like reeds."""
    for o in coll.objects:
        o.data.transform(o.matrix_basis)
        o.location, o.rotation_euler, o.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)
        o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "X"))


def scatter(name, coll, group, count, size, rand):
    hair_ready(coll)
    md = em.modifiers.new(name, "PARTICLE_SYSTEM")
    ps = md.particle_system
    s = ps.settings
    s.type = "HAIR"
    s.count = int(count * DENS)
    s.hair_length = 1.0
    s.render_type = "COLLECTION"
    s.instance_collection = coll
    s.use_collection_pick_random = True
    s.particle_size = size
    s.size_random = rand
    s.use_rotations = True
    s.rotation_mode = "OB_Z"
    s.phase_factor_random = 2.0
    s.use_emit_random = True
    s.use_modifier_stack = True
    ps.vertex_group_density = group
    ps.seed = len(em.particle_systems)
    return ps


scatter("Peb", pcol, "peb", 260000, 0.09, 0.75)
scatter("Shells", scol, "shell", 60000, 0.025, 0.5)
scatter("WrackP", wcol, "wrack", 26000, 0.85, 0.6)
scatter("TurfP", tcol, "turf", 140000, 1.0, 0.6)
em.show_instancer_for_render = False
em.hide_render = False
for cname in (pcol.name, scol.name, wcol.name, tcol.name):
    bpy.context.view_layer.layer_collection.children[cname].exclude = True

# ================================================================ what the sea brought: her fleets' wreckage, dragged into the lair
random.seed(51)


def plank(name, L, w=0.24, t=0.05, bend=0.0, seed=0, matl=None, broken=True):
    bm = bmesh.new()
    n_ = 12
    rows = []
    for i in range(n_ + 1):
        u = i / n_
        x = (u - 0.5) * L
        z = bend * (1 - (2 * u - 1) ** 2)
        ww = w
        if broken and u > 0.85:
            ww = w * (1 - (u - 0.85) / 0.15 * random.uniform(0.2, 0.9))
        ring = [bm.verts.new((x, sy * ww / 2 + (random.uniform(-0.03, 0.03) if broken and u > 0.9 else 0), z + sz * t / 2))
                for sy, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        rows.append(ring)
    for i in range(n_):
        for k in range(4):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % 4], rows[i + 1][(k + 1) % 4], rows[i + 1][k]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    uvl = me.uv_layers.new()
    for lp in me.loops:
        co = me.vertices[lp.vertex_index].co
        uvl.data[lp.index].uv = (co.x, co.y + co.z)
    me.materials.append(matl or OAK)
    return me


PLANKS = [plank(f"Plank{k}", random.uniform(1.6, 4.5), random.uniform(0.16, 0.3), 0.05, random.uniform(0.0, 0.15),
                k, random.choice((OAK, TARRED, DRIFT))) for k in range(8)]


def drop(name, me, x, y, rot_z, lift=0.06, tilt=0.08, scale=1.0):
    o = link_obj(name, me)
    o.location = (x, y, max(H(x, y), WATER - 0.05) + lift)
    o.rotation_euler = (random.uniform(-tilt, tilt), random.uniform(-tilt, tilt), rot_z)
    o.scale = (scale, scale, scale)
    return o


# planks and spars strewn along the gully and the strandline, more toward the lair
for k in range(int(230 * max(DENS, 0.5))):
    y = random.uniform(-8, 58) if k % 3 else random.uniform(30, 58)
    side = random.choice((-1, 1))
    x = gully_x(y) + side * random.uniform(0.0, 9.0) ** 1.2 if random.random() < 0.7 else random.uniform(-20, 24)
    if coast_d(x, y) > 0 or x < cliff_x(y) + 1:
        continue
    drop("Plank", random.choice(PLANKS), x, y, random.uniform(0, 6.28), 0.05, 0.25)
# a galley's ribs standing out of a pool on the shelf, west of the gully: the bones of a ship she broke
RIBX, RIBY = -7.5, 34.0
for k in range(9):
    yk = RIBY - 4.0 + k * 0.95
    span = 2.1 * math.sin(math.pi * (k + 1) / 10) + 0.4
    for sgn in (-1, 1):
        if random.random() < 0.18:
            continue
        top = random.uniform(0.6, 1.0)
        pts = []
        for i in range(7):
            t = i / 6 * top
            pts.append(Vector((RIBX + sgn * span * math.sin(t * 1.4), yk + 0.08 * math.sin(t * 3), H(RIBX, yk) - 0.6 + 2.6 * t)))
        tube("Rib", pts, 0.11, TARRED if k % 2 else OAK, segs=6, seed=k * 2 + sgn, taper=0.35)
tube("Keel", [Vector((RIBX, RIBY - 5.5, H(RIBX, RIBY - 5) - 0.3)), Vector((RIBX + 0.2, RIBY, H(RIBX, RIBY) - 0.25)),
              Vector((RIBX - 0.1, RIBY + 5.5, H(RIBX, RIBY + 5) + 0.1)), Vector((RIBX - 0.3, RIBY + 6.4, H(RIBX, RIBY + 5) + 1.9))],
     0.16, TARRED, segs=8, taper=0.2)
for k in range(10):  # strakes still clinging to the ribs low down
    yk = RIBY - 3.6 + k * 0.8
    o = link_obj("Strake", random.choice(PLANKS))
    o.location = (RIBX + random.choice((-1, 1)) * (1.4 + 0.6 * math.sin(k)), yk, H(RIBX, yk) + 0.15)
    o.rotation_euler = (random.uniform(-0.4, 0.4), random.uniform(0.6, 1.2), math.pi / 2 + random.uniform(-0.2, 0.2))
# the broken mast across the rocks, rigging trailing into the gully
mast_a = Vector((gully_x(24) - 6.5, 22.0, 0))
mast_b = Vector((gully_x(29) + 1.0, 29.5, 0))
mast_a.z = H(mast_a.x, mast_a.y) + 0.28
mast_b.z = max(H(mast_b.x, mast_b.y), WATER) + 0.25
tube("Mast", [mast_a.lerp(mast_b, t) + Vector((0, 0, 0.12 * math.sin(t * 3.1))) for t in (0, 0.33, 0.66, 1)], 0.2, DRIFT, segs=10, taper=0.3)
for k in range(5):
    a = mast_a.lerp(mast_b, 0.2 + 0.15 * k)
    end = Vector((a.x + random.uniform(-2, 3), a.y + random.uniform(-3, 2), 0))
    end.z = max(H(end.x, end.y), WATER - 0.3) + 0.03
    curve_obj("Shroud", catenary(a + Vector((0, 0, 0.15)), end, -0.05, 18), 0.018, TARROPE)
# barrels, crates, a ship's bell, oars, a chest burst open, a lantern: the cargo she hoards
items = [((gully_x(40) - 3.4, 40.5), "barrel"), ((gully_x(41) - 4.1, 41.6), "barrel_b"), ((gully_x(18) + 3.6, 18.0), "barrel"),
         ((-3.0, 12.0), "barrel_b"), ((gully_x(46) + 3.2, 46.0), "crate"), ((gully_x(10) - 3.5, 10.0), "crate_b"),
         ((14.0, 28.0), "barrel"), ((gully_x(50) - 3.0, 50.5), "barrel")]
for (x, y), kind in items:
    h = max(H(x, y), WATER)
    if kind.startswith("barrel"):
        if random.random() < 0.5:
            barrel("Cask", (x, y, h + 0.28), (math.pi / 2, 0, random.uniform(0, 6.28)), random.uniform(0.9, 1.1), burst=kind.endswith("b"))
        else:
            barrel("Cask", (x, y, h + 0.42), (random.uniform(-0.1, 0.1), 0, 0), 1.0, burst=kind.endswith("b"))
    else:
        crate("Crate", (x, y, h + 0.2), (random.uniform(-0.2, 0.2), 0.1, random.uniform(0, 6.28)), broken=kind.endswith("b"))
BRONZE = simple_mat("Bronze", (0.11, 0.13, 0.11, 1), 0.45, 0.8, bump=0.4, bscale=40, var=0.7)  # verdigris-dulled
bx, by = gully_x(36) + 2.6, 36.0
bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.42, radius2=0.22, depth=0.7, location=(bx, by, H(bx, by) + 0.2))
bell = bpy.context.object
bell.rotation_euler = (1.25, 0.2, 0.7)
bell.data.materials.append(BRONZE)
sl = bell.modifiers.new("Sol", "SOLIDIFY")
sl.thickness = 0.04
bpy.ops.object.shade_smooth()
OAR = bpy.data.meshes.new("Oar")
bm = bmesh.new()
pts = [Vector((t * 4.2, 0, 0)) for t in (0, 0.2, 0.5, 0.75, 0.82, 1.0)]
rad = [0.045, 0.05, 0.045, 0.04, 0.035, 0.03]
rings = []
for p, r in zip(pts, rad):
    blade = p.x > 3.2
    w = 0.09 if blade else r
    hgt = 0.02 if blade else r
    rings.append([bm.verts.new(p + Vector((0, w * math.cos(a), hgt * math.sin(a)))) for a in [k / 8 * 6.283 for k in range(8)]])
for i in range(len(rings) - 1):
    for k in range(8):
        bm.faces.new((rings[i][k], rings[i][(k + 1) % 8], rings[i + 1][(k + 1) % 8], rings[i + 1][k]))
bm.to_mesh(OAR)
bm.free()
OAR.materials.append(DRIFT)
for k in range(14):
    y = random.uniform(4, 55)
    x = gully_x(y) + random.choice((-1, 1)) * random.uniform(1.5, 8)
    drop("Oar", OAR, x, y, random.uniform(0, 6.28), 0.05, 0.15, random.uniform(0.8, 1.0))

# ---------------------------------------------------------------- the dead: skulls, ribcages, a drowned gallowglass's rusted helm
BONE = simple_mat("Bone", (0.33, 0.3, 0.24, 1), 0.55, bump=0.5, bscale=40, var=0.5)
SKULL = None


def make_skull():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.1)
    for v in bm.verts:
        p = v.co.copy()
        p.y *= 1.22
        p.x *= 0.88
        if p.z < -0.02:  # flatten the base, pull the face down at the front
            p.z = -0.02 + (p.z + 0.02) * (0.3 if p.y < 0.02 else 0.9)
        for ex in (-0.034, 0.034):  # eye sockets
            d = (p - Vector((ex, 0.105, 0.012))).length
            if d < 0.032:
                p -= Vector((0, 0.06, 0)) * (1 - d / 0.032)
        d = (p - Vector((0, 0.115, -0.03))).length
        if d < 0.02:
            p -= Vector((0, 0.04, 0)) * (1 - d / 0.02)
        v.co = p
    me = bpy.data.meshes.new("Skull")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(BONE)
    return me


SKULL = make_skull()
JAW = bpy.data.meshes.new("Jaw")
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
for v in bm.verts:
    v.co = Vector((v.co.x * 0.15 * (1 - 0.4 * (v.co.y + 0.5)), v.co.y * 0.1, v.co.z * 0.03))
bm.to_mesh(JAW)
bm.free()
JAW.materials.append(BONE)
LONGBONE = bpy.data.meshes.new("LongBone")
bm = bmesh.new()
rings = []
for i in range(7):
    t = i / 6
    r = 0.022 if 0.15 < t < 0.85 else 0.036
    rings.append([bm.verts.new((t * 0.44 - 0.22, r * math.cos(a), r * math.sin(a))) for a in [k / 8 * 6.283 for k in range(8)]])
for i in range(6):
    for k in range(8):
        bm.faces.new((rings[i][k], rings[i][(k + 1) % 8], rings[i + 1][(k + 1) % 8], rings[i + 1][k]))
bm.to_mesh(LONGBONE)
bm.free()
for p in LONGBONE.polygons:
    p.use_smooth = True
LONGBONE.materials.append(BONE)


def bone_pile(cx, cy, nsk, nb_, spread):
    for k in range(nsk):
        x, y = cx + random.gauss(0, spread), cy + random.gauss(0, spread)
        o = drop("Skull", SKULL, x, y, random.uniform(0, 6.28), 0.06, 0.6)
        if random.random() < 0.5:
            drop("Jaw", JAW, x + random.uniform(-0.3, 0.3), y + random.uniform(-0.3, 0.3), random.uniform(0, 6.28), 0.03, 0.3)
    for k in range(nb_):
        x, y = cx + random.gauss(0, spread * 1.3), cy + random.gauss(0, spread * 1.3)
        drop("Bone", LONGBONE, x, y, random.uniform(0, 6.28), 0.03, 0.4, random.uniform(0.7, 1.15))


def ribcage(cx, cy, rz, scale=1.0):
    base = Vector((cx, cy, max(H(cx, cy), WATER) + 0.05))
    R = Matrix.Rotation(rz, 3, "Z")
    tube("Spine", [base + R @ Vector((0, t * 0.55 * scale - 0.25, 0.04)) for t in (0, 0.5, 1)], 0.02, BONE, segs=6, taper=0)
    for k in range(9):
        yk = (k * 0.055 - 0.2) * scale
        for sgn in (-1, 1):
            pts = [base + R @ Vector((sgn * 0.14 * scale * math.sin(t * 2.6), yk + 0.03 * t, 0.04 + 0.16 * scale * math.sin(t * 1.9)))
                   for t in (0, 0.25, 0.5, 0.75, 1.0)]
            tube("Rib", pts, 0.008 * scale, BONE, segs=5, taper=0.4)


random.seed(61)
bone_pile(gully_x(49) - 3.0, 49.0, 7, 16, 0.9)  # at the lair mouth, what she drags in
bone_pile(gully_x(53) + 3.4, 53.0, 5, 12, 0.8)
bone_pile(gully_x(30) - 2.6, 30.0, 2, 5, 0.5)
ribcage(gully_x(47) - 2.2, 47.0, 0.6)
ribcage(gully_x(44) + 2.8, 44.2, 2.2, 1.05)
# a drowned gallowglass slumped against a rock: rusted bascinet, mail gone to red scale, the long axe beside him
gx_, gy_ = gully_x(41) + 3.0, 41.0
gz = max(H(gx_, gy_), WATER)
bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.14, location=(gx_, gy_, gz + 0.52))
helm = bpy.context.object
for v in helm.data.vertices:  # pointed bascinet
    if v.co.z > 0:
        v.co.z *= 1.0 + 0.9 * (v.co.z / 0.14) ** 2
        v.co.x *= 1 - 0.25 * (v.co.z / 0.25)
        v.co.y *= 1 - 0.25 * (v.co.z / 0.25)
helm.rotation_euler = (0.5, -0.3, 0.4)
helm.data.materials.append(RUST)
bpy.ops.object.shade_smooth()
MAIL = simple_mat("RustMail", (0.09, 0.045, 0.025, 1), 0.85, 0.3, bump=1.0, bscale=260, var=0.6)
bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.28, location=(gx_, gy_, gz + 0.22))
torso = bpy.context.object
torso.scale = (1.0, 0.7, 0.85)
torso.rotation_euler = (0.4, 0, 0.4)
torso.data.materials.append(MAIL)
drop("Skull", SKULL, gx_ + 0.05, gy_ - 0.06, 0.4, 0.42, 0.2, 0.95)
tube("AxeHaft", [Vector((gx_ + 0.4, gy_ - 0.5, gz + 0.05)), Vector((gx_ + 0.6, gy_ + 0.6, gz + 0.55)), Vector((gx_ + 0.75, gy_ + 1.3, gz + 1.0))], 0.025, DRIFT, segs=6, taper=0)
bpy.ops.mesh.primitive_cube_add(size=1, location=(gx_ + 0.78, gy_ + 1.32, gz + 1.08))
axe = bpy.context.object
axe.scale = (0.05, 0.32, 0.26)
axe.rotation_euler = (0.5, 0, 0.2)
axe.data.materials.append(RUST)

# ---------------------------------------------------------------- crabs: the brood's cast and broken shells, a few hatch-covers the Shellbacks wore
CHITIN = None


def chitin(name, base, mott):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    tx = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=8.0)
    l.new(geo.outputs["Position"], tx.inputs["Vector"])
    vr = node(n, "ShaderNodeTexVoronoi", Scale=14.0)
    l.new(geo.outputs["Position"], vr.inputs["Vector"])
    c = mix_rgb(n, l, mrange(n, l, tx.outputs["Fac"], 0.4, 0.65), base, mott)
    c = mix_rgb(n, l, mrange(n, l, vr.outputs["Distance"], 0.0, 0.15, 0.6, 0.0), c, (0.32, 0.31, 0.28, 1))  # barnacle-scars
    l.new(c, b.inputs["Base Color"])
    tub = node(n, "ShaderNodeTexVoronoi", Scale=26.0)
    l.new(geo.outputs["Position"], tub.inputs["Vector"])
    tb = mrange(n, l, tub.outputs["Distance"], 0.0, 0.45, 1.0, 0.0)
    fine = node(n, "ShaderNodeTexNoise", Scale=60.0, Detail=6.0)
    l.new(geo.outputs["Position"], fine.inputs["Vector"])
    rough = mrange(n, l, fine.outputs["Fac"], 0.3, 0.7, 0.3, 0.7)
    l.new(rough, b.inputs["Roughness"])
    b.inputs["Coat Weight"].default_value = 0.15
    hs = n.new("ShaderNodeMath")
    hs.operation = "MULTIPLY_ADD"
    hs.inputs[1].default_value = 0.6
    l.new(tb, hs.inputs[0])
    l.new(fine.outputs["Fac"], hs.inputs[2])
    bp = node(n, "ShaderNodeBump", Strength=0.9, Distance=0.04)
    l.new(hs.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


CHITIN = chitin("Chitin", (0.03, 0.03, 0.035, 1), (0.085, 0.04, 0.03, 1))  # slate with maroon mottling
SHELLC = chitin("CrabShell", (0.06, 0.045, 0.03, 1), (0.12, 0.055, 0.035, 1))


def crab_shell(seed):
    random.seed(seed)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=1.0)
    for v in bm.verts:
        p = v.co
        a = math.atan2(p.y, p.x)
        rim = 1.0 + 0.06 * math.sin(a * 9) * (p.y > 0.2)
        v.co = Vector((p.x * 1.3 * rim, p.y * 1.0 * rim, p.z * (0.45 if p.z > 0 else 0.15)))
    me = bpy.data.meshes.new(f"CrabShell{seed}")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(SHELLC)
    return me


SHELLS = [crab_shell(700 + k) for k in range(3)]
for k in range(16):
    y = random.uniform(20, 58)
    x = gully_x(y) + random.choice((-1, 1)) * random.uniform(1.8, 7)
    s = random.uniform(0.18, 0.5)
    o = drop("CrabShell", random.choice(SHELLS), x, y, random.uniform(0, 6.28), 0.02, 0.6 if k % 3 == 0 else 0.15, s)
    if k % 3 == 0:
        o.rotation_euler.x = math.pi  # flipped, belly up
        o.location.z += 0.12 * s
    for leg in range(random.randint(0, 3)):
        a = random.uniform(0, 6.28)
        p0 = Vector((x, y, o.location.z + 0.03))
        p1 = p0 + Vector((math.cos(a) * s * 1.6, math.sin(a) * s * 1.6, 0.03))
        tube("CrabLeg", [p0, p0.lerp(p1, 0.5) + Vector((0, 0, 0.06 * s)), p1], 0.04 * s, SHELLC, segs=5, taper=0.6)
# wreckers' cairn and a cross-slab at the foot of the cliff path, a lantern on a pole, unlit
cx_, cy_ = -18.5, 6.0
for k in range(60):
    t = k / 60
    a = k * 2.4
    r = 1.1 * (1 - t) + 0.12
    o = link_obj("CairnStone", random.choice(STONES))
    s = 0.22 * (1 - t * 0.5)
    o.location = (cx_ + r * math.cos(a), cy_ + r * math.sin(a), H(cx_, cy_) + 1.5 * t + 0.08)
    o.rotation_euler = (random.uniform(-0.4, 0.4), random.uniform(-0.4, 0.4), random.uniform(0, 6))
    o.scale = (s, s, s)
bpy.ops.mesh.primitive_cube_add(size=1, location=(cx_ + 1.6, cy_ - 0.5, H(cx_ + 1.6, cy_ - 0.5) + 0.75))
slab = bpy.context.object
slab.scale = (0.55, 0.15, 1.5)
slab.rotation_euler = (0.06, -0.1, 0.5)
slab.data.materials.append(ROCK)
tube("LanternPole", [Vector((cx_ - 1.4, cy_ + 0.4, H(cx_ - 1.4, cy_ + 0.4) - 0.2)), Vector((cx_ - 1.3, cy_ + 0.45, H(cx_ - 1.4, cy_) + 2.6))], 0.05, DRIFT, segs=6, taper=0.1)
bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.13, depth=0.32, location=(cx_ - 1.0, cy_ + 0.45, H(cx_ - 1.4, cy_) + 2.2))
bpy.context.object.data.materials.append(IRON)

# ---------------------------------------------------------------- the fish weir in the east shallows: two lines of stakes meeting in a V, wattle rotted away
random.seed(71)
STAKE = bpy.data.meshes.new("Stake")
bm = bmesh.new()
bmesh.ops.create_cone(bm, segments=7, radius1=0.07, radius2=0.05, depth=1.0, cap_ends=True)
bm.to_mesh(STAKE)
bm.free()
STAKE.materials.append(DRIFT)
STAKES = []
for (ax, ay), (bx_, by_) in (((18.0, 30.0), (30.0, 52.0)), ((38.0, 34.0), (30.0, 52.0))):
    for k in range(34):
        t = k / 33
        x, y = ax + (bx_ - ax) * t + random.gauss(0, 0.1), ay + (by_ - ay) * t + random.gauss(0, 0.1)
        if random.random() < 0.2:
            continue
        o = link_obj("Stake", STAKE)
        hgt = random.uniform(0.6, 1.9)
        o.scale = (1, 1, hgt)
        o.location = (x, y, max(H(x, y), -4) + hgt / 2 - 0.2)
        o.rotation_euler = (random.uniform(-0.12, 0.12), random.uniform(-0.12, 0.12), 0)
        STAKES.append(o)

# ---------------------------------------------------------------- life: gulls on the stakes and rocks, two grey seals hauled out on the point
GULL_W = simple_mat("GullWhite", (0.6, 0.6, 0.58, 1), 0.6)
GULL_G = simple_mat("GullGrey", (0.17, 0.18, 0.2, 1), 0.6)
BEAK = simple_mat("Beak", (0.45, 0.36, 0.08, 1), 0.4)


def gull(loc, rz, s=1.0):
    e = bpy.data.objects.new("Gull", None)
    COL.objects.link(e)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=0.12)
    bd = bpy.context.object
    bd.scale = (1.6, 0.75, 0.75)
    bd.data.materials.append(GULL_W)
    bd.parent = e
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=0.105, location=(-0.02, 0, 0.05))
    wg = bpy.context.object
    wg.scale = (1.7, 0.8, 0.45)
    wg.data.materials.append(GULL_G)
    wg.parent = e
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.065, location=(0.2, 0, 0.1))
    hd = bpy.context.object
    hd.data.materials.append(GULL_W)
    hd.parent = e
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.016, depth=0.07, location=(0.28, 0, 0.09), rotation=(0, math.pi / 2, 0))
    bk_ = bpy.context.object
    bk_.data.materials.append(BEAK)
    bk_.parent = e
    e.location = loc
    e.rotation_euler = (0, 0, rz)
    e.scale = (s, s, s)


for st in random.sample(STAKES, 9):
    top = st.location + Vector((0, 0, st.scale.z / 2 + 0.08))
    gull(top, random.uniform(0, 6.28))
for k in range(7):
    x, y = random.uniform(-4, 20), random.uniform(40, 76)
    if math.hypot(x - T.x, y - T.y) < TR0 + 1:
        continue
    gull((x, y, max(H(x, y), WATER) + 0.08), random.uniform(0, 6.28), random.uniform(0.95, 1.1))
FLY = simple_mat("Flyer", (0.25, 0.26, 0.27, 1), 0.7)
for k in range(9):  # birds wheeling over the point
    c = Vector((T.x + random.uniform(-25, 20), T.y + random.uniform(-10, 15), random.uniform(18, 34)))
    span = random.uniform(0.55, 0.7)
    flap = random.uniform(-0.2, 0.35)
    pts = [c + Vector((-span, 0.0, flap)), c + Vector((-span * 0.4, 0.05, 0.08)), c, c + Vector((span * 0.4, 0.05, 0.08)), c + Vector((span, 0.0, flap))]
    o = curve_obj("Flyer", pts, 0.035, FLY)
    o.rotation_euler = (0, 0, random.uniform(0, 6.28))
SEAL = chitin("SealCoat", (0.06, 0.062, 0.065, 1), (0.16, 0.16, 0.155, 1))
SEAL.node_tree.nodes["Principled BSDF"].inputs["Coat Weight"].default_value = 0.2
for (x, y, rz) in ((15.5, 58.0, 2.3), (17.0, 61.5, 2.9)):
    z = max(H(x, y), WATER)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.5, location=(x, y, z + 0.28))
    s_ = bpy.context.object
    for v in s_.data.vertices:  # spindle body, thick at the shoulders, tapering to the hind flippers
        t = v.co.x / 0.5
        v.co.x *= 2.0
        v.co.y *= 0.8 * (1.0 - 0.45 * max(0, -t))
        v.co.z *= 0.65 * (1.0 - 0.45 * max(0, -t))
    s_.rotation_euler = (0, -0.08, rz)
    s_.data.materials.append(SEAL)
    bpy.ops.object.shade_smooth()
    hd = Vector((x, y, z)) + Matrix.Rotation(rz, 3, "Z") @ Vector((1.05, 0, 0.52))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.2, location=hd)
    h_ = bpy.context.object
    h_.scale = (1.4, 0.9, 0.85)
    h_.rotation_euler = (0, -0.35, rz)
    h_.data.materials.append(SEAL)
    bpy.ops.object.shade_smooth()

# ================================================================ the Wrack Mother: Lady Aoife under her flagship's upturned hull
BOSS = Vector((gully_x(52) - 0.2, 52.0, 0))
head = Vector((-0.35, -1.0, 0)).normalized()  # she faces out of the lair, back down the gully
side = Vector((-head.y, head.x, 0))
HULL_L, HULL_B, HULL_D, RIM = 15.0, 6.4, 3.0, 1.35
STRAKES = 9
BARNACLE = simple_mat("BarnacleHull", (0.3, 0.29, 0.26, 1), 0.75, bump=0.8, bscale=90, var=0.6)


def hull_mat():
    m, n, l = mat("HullTarred")
    b = n["Principled BSDF"]
    uv = n.new("ShaderNodeUVMap")
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(uv.outputs["UV"], sep.inputs[0])
    grain_m = n.new("ShaderNodeMapping")
    grain_m.inputs["Scale"].default_value = (0.5, 18.0, 1.0)
    l.new(uv.outputs["UV"], grain_m.inputs[0])
    grain = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=10.0)
    l.new(grain_m.outputs[0], grain.inputs["Vector"])
    wood = mix_rgb(n, l, grain.outputs["Fac"], (0.012, 0.01, 0.009, 1), (0.08, 0.065, 0.05, 1))
    # clinker strakes: a dark shadowed lap line at every strake edge, butt joints staggered along each strake,
    # and plank-to-plank tone changes (old tar, newer pine patches, salt-bleached boards)
    sv = n.new("ShaderNodeMath")
    sv.operation = "MULTIPLY"
    sv.inputs[1].default_value = float(STRAKES)
    l.new(sep.outputs["Y"], sv.inputs[0])
    fr = n.new("ShaderNodeMath")
    fr.operation = "FRACT"
    l.new(sv.outputs[0], fr.inputs[0])
    fl = n.new("ShaderNodeMath")
    fl.operation = "FLOOR"
    l.new(sv.outputs[0], fl.inputs[0])
    bu = n.new("ShaderNodeMath")
    bu.operation = "MULTIPLY_ADD"
    bu.inputs[1].default_value = 0.37
    l.new(fl.outputs[0], bu.inputs[0])
    bx_ = n.new("ShaderNodeMath")
    bx_.operation = "MULTIPLY"
    bx_.inputs[1].default_value = 1 / 3.3
    l.new(sep.outputs["X"], bx_.inputs[0])
    l.new(bx_.outputs[0], bu.inputs[2])
    bfr = n.new("ShaderNodeMath")
    bfr.operation = "FRACT"
    l.new(bu.outputs[0], bfr.inputs[0])
    plank_id = n.new("ShaderNodeMath")
    plank_id.operation = "FLOOR"
    l.new(bu.outputs[0], plank_id.inputs[0])
    pidv = n.new("ShaderNodeCombineXYZ")
    l.new(plank_id.outputs[0], pidv.inputs["X"])
    l.new(fl.outputs[0], pidv.inputs["Y"])
    wn_ = n.new("ShaderNodeTexWhiteNoise")
    wn_.noise_dimensions = "3D"
    l.new(pidv.outputs[0], wn_.inputs["Vector"])
    tint = n.new("ShaderNodeValToRGB")
    tint.color_ramp.interpolation = "CONSTANT"
    tint.color_ramp.elements[0].color = (0.8, 0.8, 0.8, 1)
    tint.color_ramp.elements[1].position = 0.8
    tint.color_ramp.elements[1].color = (2.4, 2.1, 1.8, 1)  # a salt-bleached or replaced board
    e_ = tint.color_ramp.elements.new(0.45)
    e_.color = (1.2, 1.1, 1.0, 1)
    l.new(wn_.outputs["Value"], tint.inputs[0])
    wood = mix_rgb(n, l, 1.0, wood, tint.outputs[0], "MULTIPLY")
    lap = mrange(n, l, fr.outputs[0], 0.0, 0.07, 1.0, 0.0)
    butt = mrange(n, l, bfr.outputs[0], 0.0, 0.012, 1.0, 0.0)
    seam = n.new("ShaderNodeMath")
    seam.operation = "MAXIMUM"
    l.new(lap, seam.inputs[0])
    l.new(butt, seam.inputs[1])
    wood = mix_rgb(n, l, seam.outputs[0], wood, (0.004, 0.004, 0.004, 1))
    # barnacle crust and white salt where she breaks the surface, green slime low
    bn = node(n, "ShaderNodeTexNoise", Scale=2.2, Detail=8.0, Roughness=0.7)
    l.new(geo.outputs["Position"], bn.inputs["Vector"])
    pz = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], pz.inputs[0])
    crust = n.new("ShaderNodeMath")
    crust.operation = "MULTIPLY"
    l.new(mrange(n, l, bn.outputs["Fac"], 0.45, 0.6), crust.inputs[0])
    l.new(mrange(n, l, pz.outputs["Z"], 3.3, 1.7), crust.inputs[1])
    speck = node(n, "ShaderNodeTexVoronoi", Scale=40.0)
    l.new(geo.outputs["Position"], speck.inputs["Vector"])
    bc = mix_rgb(n, l, mrange(n, l, speck.outputs["Distance"], 0.1, 0.45), (0.38, 0.37, 0.33, 1), (0.1, 0.1, 0.09, 1))
    col = mix_rgb(n, l, crust.outputs[0], wood, bc)
    col = mix_rgb(n, l, mrange(n, l, pz.outputs["Z"], 1.9, 1.3, 0.0, 0.85), col, (0.035, 0.045, 0.018, 1))
    # the admiral's paint: a faded woad-blue sheer strake, a bone-white painted band
    band = mrange(n, l, sep.outputs["Y"], 0.9, 0.94)
    band2 = mrange(n, l, sep.outputs["Y"], 0.97, 0.95)
    bm_ = n.new("ShaderNodeMath")
    bm_.operation = "MULTIPLY"
    l.new(band, bm_.inputs[0])
    l.new(band2, bm_.inputs[1])
    flake = node(n, "ShaderNodeTexNoise", Scale=8.0, Detail=6.0)
    l.new(geo.outputs["Position"], flake.inputs["Vector"])
    fm2 = n.new("ShaderNodeMath")
    fm2.operation = "MULTIPLY"
    l.new(bm_.outputs[0], fm2.inputs[0])
    l.new(mrange(n, l, flake.outputs["Fac"], 0.4, 0.5), fm2.inputs[1])
    col = mix_rgb(n, l, fm2.outputs[0], col, (0.04, 0.07, 0.12, 1))
    l.new(col, b.inputs["Base Color"])
    l.new(mrange(n, l, crust.outputs[0], 0.0, 1.0, 0.3, 0.8), b.inputs["Roughness"])
    hs = n.new("ShaderNodeMath")
    hs.operation = "ADD"
    l.new(crust.outputs[0], hs.inputs[0])
    l.new(grain.outputs["Fac"], hs.inputs[1])
    hs2 = n.new("ShaderNodeMath")
    hs2.operation = "SUBTRACT"
    l.new(hs.outputs[0], hs2.inputs[0])
    l.new(seam.outputs[0], hs2.inputs[1])
    hs = hs2
    bp = node(n, "ShaderNodeBump", Strength=0.9, Distance=0.06)
    l.new(hs.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


HULLM = hull_mat()
# the hull: clinker strakes lofted bow to stern, keel up, sheer line wavy where planks are stove in
bm = bmesh.new()
uvl = bm.loops.layers.uv.new()
NS, NL = 26, 60
grid = []
random.seed(81)
holes = set()
for _ in range(7):
    ci, cj = random.randint(8, NL - 10), random.randint(2, NS - 3)
    for di in range(-random.randint(1, 3), random.randint(2, 4)):
        for dj in range(-1, random.randint(1, 3)):
            holes.add((ci + di, cj + dj))
for i in range(NL + 1):
    t = i / NL
    u = t * 2 - 1
    half_w = HULL_B / 2 * (1 - abs(u) ** 2.2) ** 0.55
    depth = HULL_D * (1 - abs(u) ** 2.8) ** 0.35
    sheer = 0.6 * u ** 2  # sheer rises to bow and stern
    row = []
    for j in range(NS + 1):
        s = j / NS * 2 - 1  # -1 one gunwale, +1 the other
        strake = math.floor((abs(s)) * STRAKES)
        lap = (abs(s) * STRAKES - strake)
        out = 0.1 * lap  # each strake laps outside the one above
        ang = s * math.pi / 2
        y_ = math.sin(ang) * (half_w + out)
        z_ = math.cos(ang) * (depth + out * 0.5) * (1 - 0.15 * abs(s))
        x_ = u * HULL_L / 2
        z_ += RIM + sheer * (1 - abs(s) * 0.3)
        # the bow and stern draw into posts
        p = BOSS + head * x_ * -1 + side * y_ + Vector((0, 0, z_ + 0.08 * noise.noise(Vector((x_ * 0.5, y_ * 0.5, 5.0)))))
        row.append(bm.verts.new(p))
    grid.append(row)
for i in range(NL):
    for j in range(NS):
        if (i, j) in holes:
            continue
        f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
        for lp, (a_, b_) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
            lp[uvl].uv = (a_ / NL * HULL_L, abs(b_ / NS * 2 - 1))
me = bpy.data.meshes.new("Hull")
bm.to_mesh(me)
bm.free()
hull = link_obj("WrackMotherHull", me)
me.materials.append(HULLM)
for p in me.polygons:
    p.use_smooth = True
so = hull.modifiers.new("Planking", "SOLIDIFY")
so.thickness = 0.07
# keel along the top, curving up into a tall stem at her front (the galley's stem post) and a stern post behind
kp = []
for i in range(0, NL + 1, 4):
    t = i / NL
    u = t * 2 - 1
    depth = HULL_D * (1 - abs(u) ** 2.8) ** 0.35
    kp.append(BOSS + head * (-u * HULL_L / 2) + Vector((0, 0, RIM + depth + 0.6 * u ** 2 + 0.12)))
stem_base = BOSS + head * (HULL_L / 2) + Vector((0, 0, RIM + 0.6))
stem = [stem_base + head * 0.4 * k + Vector((0, 0, 0.9 * k - 0.12 * k * k)) for k in range(5)]
tube("Keel", kp, 0.17, TARRED, segs=8, taper=0.0)
tube("StemPost", stem, 0.18, TARRED, segs=8, taper=0.35)
stern_base = BOSS - head * (HULL_L / 2) + Vector((0, 0, RIM + 0.6))
tube("SternPost", [stern_base - head * 0.35 * k + Vector((0, 0, 0.7 * k)) for k in range(4)], 0.17, TARRED, segs=8, taper=0.3)
# broken oars still in their ports along the gunwales, splayed like extra legs
for sgn in (-1, 1):
    for k in range(6):
        u = -0.6 + k * 0.24
        base = BOSS + head * (-u * HULL_L / 2) + side * sgn * (HULL_B / 2 * (1 - abs(u) ** 2.2) ** 0.55) + Vector((0, 0, RIM + 0.2))
        out = side * sgn * random.uniform(1.4, 2.6) + head * random.uniform(-0.6, 0.6) + Vector((0, 0, random.uniform(-1.3, -0.6)))
        tube("OarStub", [base, base + out * 0.5, base + out], 0.05, DRIFT, segs=6, taper=0.2)
# her body under the hull: a vast crab, slate chitin mottled maroon, walking legs splayed to both sides
bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0, location=BOSS + Vector((0, 0, RIM + 0.2)))
body = bpy.context.object
body.scale = (HULL_B * 0.42, HULL_L * 0.36, 1.1)
body.rotation_euler = (0, 0, math.atan2(head.y, head.x) - math.pi / 2)
body.data.materials.append(CHITIN)
bpy.ops.object.shade_smooth()


def leg(root, out_dir, reach, lift, r0, seed):
    random.seed(seed)
    knee = root + out_dir * reach * 0.45 + Vector((0, 0, lift))
    ankle = root + out_dir * reach * 0.85 + Vector((0, 0, lift * 0.5))
    foot = root + out_dir * reach + Vector((0, 0, 0))
    foot.z = max(H(foot.x, foot.y), WATER - 0.4) - 0.1
    for a, b2, r in ((root, knee, r0), (knee, ankle, r0 * 0.8), (ankle, foot, r0 * 0.55)):
        mid = a.lerp(b2, 0.5) + Vector((0, 0, 0.12 * (b2 - a).length * 0.15))
        tube("LegSeg", [a, a.lerp(mid, 0.5), mid, mid.lerp(b2, 0.5), b2], r, CHITIN, segs=12, seed=seed, taper=0.35)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=r * 0.95, location=b2)
        bpy.context.object.data.materials.append(CHITIN)
        bpy.ops.object.shade_smooth()
    # spines along the upper segment
    for k in range(5):
        p = root.lerp(knee, 0.2 + 0.15 * k) + Vector((0, 0, r0 * 0.8))
        tube("Spine", [p, p + Vector((0, 0, r0 * 0.9)) + out_dir * 0.1], r0 * 0.18, CHITIN, segs=5, taper=0.9)


for sgn in (-1, 1):
    for k in range(4):
        u = -0.35 + k * 0.22
        root = BOSS + head * (u * HULL_L * 0.5) + side * sgn * (HULL_B * 0.38) + Vector((0, 0, RIM + 0.1))
        out = (side * sgn + head * (0.35 * (k - 1.5))).normalized()
        leg(root, out, random.uniform(4.6, 5.4), random.uniform(3.4, 4.2), 0.36, 900 + k + (sgn + 1) * 10)


def claw(root, direction, up, raised, seed, scale=1.0):
    """A cheliped: arm, wrist, then the great hand with a fixed finger and a moving one, toothed, barnacled."""
    random.seed(seed)
    d = direction.normalized()
    elbow = root + d * 2.6 * scale + Vector((0, 0, 1.4 * scale + raised * 0.5))
    wrist = elbow + d * 2.0 * scale + Vector((0, 0, raised * 1.8 - 0.6 * (1 - raised)))
    tube("ClawArm", [root, root.lerp(elbow, 0.5) + Vector((0, 0, 0.3)), elbow], 0.42 * scale, CHITIN, segs=14, seed=seed, taper=0.25)
    tube("ClawFore", [elbow, elbow.lerp(wrist, 0.5) + Vector((0, 0, 0.2)), wrist], 0.38 * scale, CHITIN, segs=14, seed=seed + 1, taper=0.15)
    hand_dir = (d + Vector((0, 0, raised * 0.9 - 0.25))).normalized()
    palm_c = wrist + hand_dir * 1.2 * scale
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16, radius=1.0, location=palm_c)
    palm = bpy.context.object
    palm.scale = (2.2 * scale, 0.75 * scale, 1.0 * scale)
    palm.rotation_mode = "QUATERNION"
    palm.rotation_quaternion = hand_dir.to_track_quat("X", "Z")
    palm.data.materials.append(CHITIN)
    bpy.ops.object.shade_smooth()
    upv = up.normalized()
    tip0 = palm_c + hand_dir * 1.3 * scale
    for which in ("Fixed", "Dactyl"):
        pts = []
        for k in range(7):
            t = k / 6
            if which == "Fixed":
                off = -0.3 + 0.4 * t ** 1.5
                start = tip0 - hand_dir * 0.4 * scale
            else:
                off = 0.35 + (0.15 + 1.1 * raised) * t - 0.45 * t ** 1.5
                start = tip0 - hand_dir * 0.9 * scale
            pts.append(start + hand_dir * 2.3 * scale * t + upv * scale * off)
            off_sign = 1 if which == "Dactyl" else -1
        tube(f"Claw{which}", pts, 0.5 * scale, CHITIN, segs=14, seed=seed + 3, taper=0.85)
        for k in range(1, 6):  # teeth on the inner edges
            p = pts[k]
            inward = upv * (-off_sign)
            tube("Tooth", [p, p + inward * 0.22 * scale * (1 - k / 7)], 0.06 * scale, BONE, segs=5, taper=0.95)


clawroot_l = BOSS + head * (HULL_L * 0.36) - side * 1.8 + Vector((0, 0, RIM + 0.3))
clawroot_r = BOSS + head * (HULL_L * 0.34) + side * 1.9 + Vector((0, 0, RIM + 0.2))
claw(clawroot_l, head * 0.8 - side * 0.7, Vector((0, 0, 1)), 1.0, 950, 1.15)  # raised, open, over the gully
claw(clawroot_r, head * 0.7 + side * 0.75 + Vector((0, 0, -0.15)), Vector((0, 0, 1)), 0.0, 960, 1.0)  # low, dragging in the water
# the face under the bow: eye stalks with Sluagh-green eyes, mouthparts, kelp beard
EYE = simple_mat("SluaghEye", (0, 0, 0, 1), 0.3)
EYE.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (0.714, 1.0, 0.227, 1)  # #B6FF3A
EYE.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 7.0
face = BOSS + head * (HULL_L * 0.42) + Vector((0, 0, RIM + 0.15))
for k, off in enumerate((-0.9, -0.35, 0.35, 0.9)):
    base = face + side * off
    tipp = base + head * 0.55 + side * off * 0.25 + Vector((0, 0, 0.55 + 0.1 * k % 2))
    tube("EyeStalk", [base, base.lerp(tipp, 0.5) + Vector((0, 0, 0.1)), tipp], 0.09, CHITIN, segs=8, taper=0.3)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=0.19, location=tipp)
    bpy.context.object.data.materials.append(EYE)
for k in range(8):  # mouthparts: jointed plates
    p = face + side * (k - 3.5) * 0.22 + Vector((0, 0, -0.25))
    tube("Maxilliped", [p, p + head * 0.35 + Vector((0, 0, -0.5)), p + head * 0.25 + Vector((0, 0, -0.95))], 0.07, CHITIN, segs=6, taper=0.5)
# kelp hanging from the gunwales and a fishing net dragged over the hull
KELP_STRIPS = []
random.seed(91)
for k in range(70):
    u = random.uniform(-0.85, 0.85)
    sgn = random.choice((-1, 1))
    half_w = HULL_B / 2 * (1 - abs(u) ** 2.2) ** 0.55
    top = BOSS + head * (-u * HULL_L / 2) + side * sgn * (half_w + 0.05) + Vector((0, 0, RIM + 0.6 * u ** 2 + random.uniform(0.0, 0.7)))
    ln = random.uniform(0.6, 1.9)
    w = random.uniform(0.05, 0.13)
    pts = []
    sway = side * sgn * random.uniform(0.05, 0.35)
    for i in range(10):
        t = i / 9
        pts.append(top + sway * t + Vector((0, 0, -ln * t)) + head * 0.08 * math.sin(t * 6 + k))
    v_, f_ = [], []
    for i, p in enumerate(pts):
        ww = w * (1 - 0.5 * i / 9)
        v_ += [tuple(p - head * ww), tuple(p + head * ww)]
        if i:
            f_.append((2 * i - 2, 2 * i - 1, 2 * i + 1, 2 * i))
    mesh_obj("HullKelp", v_, f_, WRACK)
NETM = simple_mat("Net", (0.1, 0.09, 0.07, 1), 0.85)


def hull_point(u, s, lift=0.06):
    half_w = HULL_B / 2 * (1 - abs(u) ** 2.2) ** 0.55
    depth = HULL_D * (1 - abs(u) ** 2.8) ** 0.35
    ang = s * math.pi / 2
    y_ = math.sin(ang) * (half_w + lift)
    z_ = math.cos(ang) * (depth + lift) * (1 - 0.15 * abs(s)) + RIM + 0.6 * u ** 2 * (1 - abs(s) * 0.3)
    return BOSS + head * (-u * HULL_L / 2) + side * y_ + Vector((0, 0, z_))


for k in range(14):
    u = -0.15 + k * 0.045
    curve_obj("Net", [hull_point(u + 0.02 * math.sin(s * 5), s, 0.12) for s in [i / 20 * 1.6 - 0.25 for i in range(21)]], 0.012, NETM)
for k in range(12):
    s = -0.25 + k * 0.135
    curve_obj("Net", [hull_point(u, s + 0.02 * math.sin(u * 9), 0.12) for u in [-0.15 + i / 20 * 0.6 for i in range(21)]], 0.012, NETM)
# barnacles on the hull: clustered cones instanced by particles
bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=1.0, radius2=0.45, depth=0.9, location=(0, 0, 0))
barn = bpy.context.object
barn.data.materials.append(BARNACLE)
bcol = bpy.data.collections.new("Barnacles")
COL.children.link(bcol)
COL.objects.unlink(barn)
bcol.objects.link(barn)
hair_ready(bcol)
md = hull.modifiers.new("BarnP", "PARTICLE_SYSTEM")
ps = md.particle_system
s = ps.settings
s.type = "HAIR"
s.count = int(3500 * max(DENS, 0.4))
s.hair_length = 1.0
s.render_type = "COLLECTION"
s.instance_collection = bcol
s.particle_size = 0.05
s.size_random = 0.7
s.use_rotations = True
s.rotation_mode = "NOR"
s.use_emit_random = True
hull.show_instancer_for_render = True
bpy.context.view_layer.layer_collection.children[bcol.name].exclude = True
# her admiral's banner, rotted, on a broken spar lashed at the stern: woad-blue field, bone knotwork
spar0 = stern_base - head * 0.6 + Vector((0, 0, 1.4))
spar1 = spar0 + Vector((0, 0, 3.4)) - head * 0.5 + side * 0.3
tube("BannerSpar", [spar0, spar0.lerp(spar1, 0.5), spar1], 0.07, DRIFT, segs=6, taper=0.3)
BANNER = simple_mat("Banner", (0.035, 0.05, 0.085, 1), 0.85, bump=0.6, bscale=40, var=0.5)
bv, bf = [], []
NBX, NBY = 10, 8
for j in range(NBY + 1):
    for i in range(NBX + 1):
        t, v_ = i / NBX, j / NBY
        p = spar1 - Vector((0, 0, 0.15 + v_ * 1.5)) + side * (t * 1.9) + head * (0.25 * math.sin(t * 4 + v_ * 2)) + Vector((0, 0, -0.35 * t * t))
        bv.append(tuple(p))
for j in range(NBY):
    for i in range(NBX):
        if i > 5 and random.random() < (i - 5) * 0.12:
            continue  # torn, rotted fly end
        a = j * (NBX + 1) + i
        bf.append((a, a + 1, a + NBX + 2, a + NBX + 1))
ban = mesh_obj("Banner", bv, bf, BANNER)
ban.modifiers.new("T", "SOLIDIFY").thickness = 0.01

# knobbly, crusted chitin: every part of her gets a little real displacement, not just a bump map
crust_tex = bpy.data.textures.new("Crust", "CLOUDS")
crust_tex.noise_scale = 0.22
crust_tex.noise_depth = 3
for o in list(COL.objects):
    if o.type == "MESH" and o.data.materials and o.data.materials[0] in (CHITIN,) and o.name != "WrackMotherHull":
        ss_ = o.modifiers.new("Sub", "SUBSURF")
        ss_.levels = ss_.render_levels = 2
        dd = o.modifiers.new("Crust", "DISPLACE")
        dd.texture = crust_tex
        dd.texture_coords = "GLOBAL"
        dd.strength = 0.09
        dd.mid_level = 0.5

# ================================================================ Ballywrack on the cliff top: where you came from, hearths lit
CAB_WALL = shore_rock("CabinWall", (0.09, 0.088, 0.08, 1), 2.0)
THATCH = simple_mat("Thatch", (0.17, 0.13, 0.075, 1), 0.9, bump=0.7, bscale=50, var=0.6)
HEARTH = simple_mat("Hearth", (0, 0, 0, 1), 1.0)
HEARTH.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.42, 0.12, 1)
HEARTH.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 9.0
random.seed(101)
for k, y in enumerate((22.0, 30.0, 37.0, 44.0, 50.0, 57.0, 63.0)):
    x = cliff_x(y) - random.uniform(6.5, 10.0)
    z = H(x, y)
    ang = random.uniform(-0.4, 0.4) + math.pi / 2
    e = bpy.data.objects.new("Cabin", None)
    COL.objects.link(e)
    e.location = (x, y, z - 0.3)
    e.rotation_euler = (0, 0, ang)
    e.scale = (0.72, 0.72, 0.72)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1.2))
    w = bpy.context.object
    w.scale = (6.5, 4.0, 2.4)
    w.data.materials.append(CAB_WALL)
    w.parent = e
    rv_ = [(-3.25, -2.2, 2.35), (3.25, -2.2, 2.35), (3.25, 2.2, 2.35), (-3.25, 2.2, 2.35), (-2.0, 0, 5.1), (2.0, 0, 5.1)]
    mesh_obj("Thatch", rv_, [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)], THATCH, smooth_shade=False, parent=e)
    if k % 2 == 0:  # a lit doorway or window on the seaward face
        mesh_obj("Window", [(1.0, 2.02, 0.9), (1.5, 2.02, 0.9), (1.5, 2.02, 1.5), (1.0, 2.02, 1.5)], [(0, 1, 2, 3)], HEARTH, parent=e)
        mesh_obj("Window", [(1.0, -2.02, 0.9), (1.0, -2.02, 1.5), (1.5, -2.02, 1.5), (1.5, -2.02, 0.9)], [(0, 1, 2, 3)], HEARTH, parent=e)
# the cliff path: a worn ledge zig-zagging down the face, a rope hand-line on stakes
PATH = simple_mat("PathMud", (0.07, 0.06, 0.045, 1), 0.7, bump=0.4, bscale=10, var=0.4)
path_pts = []
zig = [(8.0, 31.0), (18.0, 24.0), (10.0, 17.0), (20.0, 10.0), (12.0, 3.5)]
for (ya, za), (yb, zb) in zip(zig, zig[1:]):
    for i in range(12):
        t = i / 12
        y = ya + (yb - ya) * t
        z = za + (zb - za) * t
        # find x on the cliff face at this height
        x0, x1 = cliff_x(y) - 8, cliff_x(y) + 6
        for _ in range(24):
            xm = (x0 + x1) / 2
            if H(xm, y) > z:
                x0 = xm
            else:
                x1 = xm
        path_pts.append(Vector((x1 + 0.7, y, z + 0.05)))
path_pts.append(Vector((cliff_x(3) + 3, 2.0, H(cliff_x(3) + 3, 2.0) + 0.05)))
sweep("CliffPath", path_pts, 1.3, 0.25, Vector((0, 0, 1)), PATH)
for k, p in enumerate(path_pts[::3]):
    st = p + Vector((0.55, 0, 0))
    tube("PathStake", [st - Vector((0, 0, 0.3)), st + Vector((0, 0, 1.0))], 0.04, DRIFT, segs=5, taper=0)
rope_pts = [p + Vector((0.55, 0, 0.95)) for p in path_pts[::3]]
for a, b2 in zip(rope_pts, rope_pts[1:]):
    curve_obj("HandLine", catenary(a, b2, 0.2, 8), 0.015, ROPE)

# ================================================================ dusk sky, sea haze, rain mist in the gully, cold light
world = bpy.data.worlds.new("Dusk")
sc.world = world
world.use_nodes = True
wnn, wll = world.node_tree.nodes, world.node_tree.links
bg = wnn["Background"]
gtc = wnn.new("ShaderNodeTexCoord")
gsep = wnn.new("ShaderNodeSeparateXYZ")
wll.new(gtc.outputs["Generated"], gsep.inputs[0])
cl_ = wnn.new("ShaderNodeTexNoise")
cl_.inputs["Scale"].default_value = 2.2
cl_.inputs["Detail"].default_value = 12.0
cl_.inputs["Roughness"].default_value = 0.62
cmp = wnn.new("ShaderNodeMapping")
cmp.inputs["Scale"].default_value = (1.4, 1.4, 6.0)
wll.new(gtc.outputs["Generated"], cmp.inputs[0])
wll.new(cmp.outputs[0], cl_.inputs["Vector"])
cramp = wnn.new("ShaderNodeValToRGB")
cramp.color_ramp.elements[0].color = (0.03, 0.038, 0.055, 1)
cramp.color_ramp.elements[1].color = (0.17, 0.18, 0.21, 1)
cramp.color_ramp.elements[0].position = 0.38
cramp.color_ramp.elements[1].position = 0.72
wll.new(cl_.outputs["Fac"], cramp.inputs[0])
# a cold, pale break low in the west-north-west (afterglow behind the cliff and the tower)
gx = wnn.new("ShaderNodeVectorMath")
gx.operation = "DOT_PRODUCT"
gx.inputs[1].default_value = (-0.7, -0.7, 0.0)
nrm = wnn.new("ShaderNodeVectorMath")
nrm.operation = "NORMALIZE"
gtc2 = wnn.new("ShaderNodeTexCoord")
wll.new(gtc2.outputs["Generated"], nrm.inputs[0])
wll.new(nrm.outputs[0], gx.inputs[0])
glow = wnn.new("ShaderNodeMapRange")
glow.inputs[1].default_value = 0.4
glow.inputs[2].default_value = 1.0
glow.inputs[3].default_value = 0.0
glow.inputs[4].default_value = 1.0
wll.new(gx.outputs["Value"], glow.inputs[0])
low = wnn.new("ShaderNodeMapRange")
low.inputs[1].default_value = 0.62
low.inputs[2].default_value = 0.5
wll.new(gsep.outputs["Z"], low.inputs[0])
gm = wnn.new("ShaderNodeMath")
gm.operation = "MULTIPLY"
wll.new(glow.outputs[0], gm.inputs[0])
wll.new(low.outputs[0], gm.inputs[1])
gmix = wnn.new("ShaderNodeMix")
gmix.data_type = "RGBA"
gmix.blend_type = "ADD"
gmix.inputs["B"].default_value = (0.22, 0.22, 0.24, 1)
wll.new(gm.outputs[0], gmix.inputs["Factor"])
wll.new(cramp.outputs[0], gmix.inputs["A"])
hz = wnn.new("ShaderNodeMapRange")
hz.inputs[1].default_value = 0.5
hz.inputs[2].default_value = 0.8
hz.inputs[3].default_value = 1.5
hz.inputs[4].default_value = 0.55
wll.new(gsep.outputs["Z"], hz.inputs[0])
mul = wnn.new("ShaderNodeMix")
mul.data_type = "RGBA"
mul.blend_type = "MULTIPLY"
mul.inputs["Factor"].default_value = 1.0
wll.new(gmix.outputs["Result"], mul.inputs["A"])
cc = wnn.new("ShaderNodeCombineColor")
for k in range(3):
    wll.new(hz.outputs[0], cc.inputs[k])
wll.new(cc.outputs[0], mul.inputs["B"])
wll.new(mul.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "2.3"))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 80, 20))
fog = bpy.context.object
fog.scale = (260, 240, 44)
fm, fn2, fl2 = mat("Haze")
fn2.remove(fn2["Principled BSDF"])
fv_ = fn2.new("ShaderNodeVolumePrincipled")
fv_.inputs["Color"].default_value = (0.74, 0.79, 0.85, 1)
ft = fn2.new("ShaderNodeTexCoord")
fs = fn2.new("ShaderNodeSeparateXYZ")
fl2.new(ft.outputs["Object"], fs.inputs[0])
fzz = node(fn2, "ShaderNodeMapRange", **{"From Min": -0.5, "From Max": -0.3, "To Min": 0.03, "To Max": 0.008})
fl2.new(fs.outputs["Z"], fzz.inputs[0])
fnz2 = node(fn2, "ShaderNodeTexNoise", Scale=6.0, Detail=3.0)
fl2.new(ft.outputs["Object"], fnz2.inputs["Vector"])
fmm = node(fn2, "ShaderNodeMath")
fmm.operation = "MULTIPLY"
fl2.new(fzz.outputs[0], fmm.inputs[0])
fl2.new(mrange(fn2, fl2, fnz2.outputs["Fac"], 0.3, 0.7, 0.5, 1.4), fmm.inputs[1])
fl2.new(fmm.outputs[0], fv_.inputs["Density"])
fl2.new(fv_.outputs[0], fn2["Material Output"].inputs["Volume"])
fl2.new(fn2.new("ShaderNodeBsdfTransparent").outputs[0], fn2["Material Output"].inputs["Surface"])
fog.data.materials.append(fm)
fog.visible_shadow = False

sun = bpy.data.lights.new("Afterglow", "SUN")
sun.energy = float(os.environ.get("SUN", "1.1"))
sun.angle = math.radians(14)
sun.color = (0.8, 0.82, 0.9)
link_obj("Afterglow", sun).rotation_euler = (math.radians(79), 0, math.radians(135))  # low from the south-west, the winter sunset
fill = bpy.data.lights.new("SeaFill", "AREA")  # sky bounce off the sea into the cleft
fill.energy = float(os.environ.get("FILL", "900"))
fill.size = 18
fill.color = (0.62, 0.7, 0.85)
fo = link_obj("SeaFill", fill)
fo.location = BOSS + Vector((10, -22, 9))
fo.rotation_euler = (BOSS + Vector((0, 0, 2)) - fo.location).to_track_quat("-Z", "Y").to_euler()
fo.visible_camera = False

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "lair":
    p = BOSS + head * float(os.environ.get("CAMF", "20.0")) + side * float(os.environ.get("CAMS", "5.0"))
    co.location = (p.x, p.y, max(H(p.x, p.y), WATER) + float(os.environ.get("CAMH", "2.2")))
    target = BOSS + head * 2.0 + side * float(os.environ.get("TGS", "-2.0")) + Vector((0, 0, 5.5))
    cam.lens = 20
else:
    co.location = (10.2, -3.5, H(10.2, -3.5) + 1.65)
    target = Vector((-3.0, 58.0, 9.5))
    cam.lens = 24
co.rotation_euler = (target - Vector(co.location)).to_track_quat("-Z", "Y").to_euler()
fill.energy = fill.energy * 0.45 if CAM == "lair" else 0.0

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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.7"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
