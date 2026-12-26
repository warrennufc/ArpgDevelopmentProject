"""Rathsolas, the Act 4 ruined capital: the causeway road to the barbican gate, the town wall with its breach,
burning streets, the roofless cathedral and round tower, and the star-glass grown up where the star fell.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_the_road_to_the_gate.py -- out.png 48
  python ash_post.py out.png 01_the_road_to_the_gate.jpg
Env: CAM=gate|breach, PCT=50 for half-size tests, GRASS=count, NORENDER=1 to build only.
"""
import importlib.util, math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, noise

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "..", "..", "..", "..", "tools", "art", "inspiration", "blender", "scene_kit.py")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/rath/rath.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "gate")
CACHE = os.environ.get("SIMCACHE", "/tmp/rath_cache")
os.makedirs(CACHE, exist_ok=True)
random.seed(1601)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

WALL_Y = 40.0  # the town wall runs east-west; the road comes up from the south (-y)
CATH = Vector((-30.0, 100.0, 0))
STAR = Vector((16.0, 150.0, 0))


def _nz(x, y, s, o=0.0):
    return noise.noise(Vector((x * s, y * s, o)))


def _fbm(x, y, s, o=0.0, oct=4):
    t, a, f = 0.0, 1.0, 1.0
    for _ in range(oct):
        t += a * _nz(x, y, s * f, o + f * 1.7)
        a *= 0.5
        f *= 2.03
    return t


def _sm(a, b, v):
    t = max(0.0, min(1.0, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


def wall_y(x):
    return WALL_Y + 1.2 * math.sin(x * 0.035) + 0.004 * x * x * 0.1


def road_x(y):
    return 0.5 * math.sin(y * 0.07) * _sm(-10, 30, y) * 0 + 0.9 * math.sin((y + 8) * 0.06) * (1 - _sm(20, 34, y))


def H(x, y):
    h = 0.55 * _fbm(x, y, 0.025, 3.0) + 0.12 * _fbm(x, y, 0.25, 9.0)
    h += 13.0 * _sm(44, 130, y) * (1 - 0.3 * _sm(60, 140, abs(x)))  # the town on its low hill
    h += 2.8 * (1 - _sm(-25, 24, y))  # the road comes down off a rise towards the fosse
    if y < 36:  # road: worn, cambered, slightly sunk
        d = abs(x - road_x(y))
        h -= 0.18 * (1 - _sm(2.0, 3.4, d))
    # the fosse: a wet ditch outside the wall, crossed by the causeway
    dy = abs(y - (wall_y(x) - 7.0))
    ditch = 2.4 * (1 - _sm(2.0, 4.4, dy))
    ditch *= _sm(2.6, 3.6, abs(x))
    h -= ditch
    # the breach: fallen wall lies in a mound of core rubble and earth across the ditch and into the town
    h += 3.4 * math.exp(-((x - 19.0) / 7.0) ** 2 - ((y - WALL_Y + 1.5) / 6.0) ** 2) * (1 + 0.25 * _nz(x, y, 0.6, 77.0))
    return h


_spec = importlib.util.spec_from_file_location("scene_kit", KIT)
kit = importlib.util.module_from_spec(_spec)
kit.__dict__.update(sc=sc, COL=COL, CACHE=CACHE, H=H)
_spec.loader.exec_module(kit)
globals().update({k_: v_ for k_, v_ in vars(kit).items() if not k_.startswith("__")})
nz, fbm, smooth = _nz, _fbm, _sm

# ================================================================ materials
def stone_world(name, c1, c2, mortar, soot=0.0, render=0.35, moss=0.6, row=0.32, width=0.6):
    """Coursed limestone rubble in world space (so linked duplicates and scaled objects keep one stone size),
    with lime render patches in per-object colours, soot, rain streaks and damp green feet."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    pos = geo.outputs["Position"]
    wob = node(n, "ShaderNodeTexNoise", Scale=1.6, Detail=4.0)
    l.new(pos, wob.inputs["Vector"])
    wv = n.new("ShaderNodeVectorMath")
    wv.operation = "MULTIPLY_ADD"
    wv.inputs[1].default_value = (0.45, 0.45, 0.16)
    l.new(wob.outputs["Color"], wv.inputs[0])
    l.new(pos, wv.inputs[2])
    sw = n.new("ShaderNodeSeparateXYZ")
    l.new(wv.outputs[0], sw.inputs[0])
    ad = n.new("ShaderNodeMath")
    ad.operation = "ADD"
    l.new(sw.outputs["X"], ad.inputs[0])
    l.new(sw.outputs["Y"], ad.inputs[1])
    cv = n.new("ShaderNodeCombineXYZ")
    l.new(ad.outputs[0], cv.inputs["X"])
    l.new(sw.outputs["Z"], cv.inputs["Y"])
    br = node(n, "ShaderNodeTexBrick", Scale=1.0, **{"Mortar Size": 0.045, "Mortar Smooth": 0.7, "Bias": 0.1,
                                                     "Brick Width": width, "Row Height": row})
    br.offset = 0.4
    br.squash = 0.6
    br.squash_frequency = 3
    br.inputs["Color1"].default_value = c1
    br.inputs["Color2"].default_value = c2
    br.inputs["Mortar"].default_value = mortar
    l.new(cv.outputs[0], br.inputs["Vector"])
    gr = node(n, "ShaderNodeTexNoise", Scale=11.0, Detail=10.0)
    l.new(pos, gr.inputs["Vector"])
    gm = n.new("ShaderNodeMix")
    gm.data_type = "RGBA"
    gm.blend_type = "MULTIPLY"
    gm.inputs["Factor"].default_value = 0.55
    pt = node(n, "ShaderNodeTexNoise", Scale=0.35, Detail=5.0, Roughness=0.6)
    l.new(pos, pt.inputs["Vector"])
    ptr = n.new("ShaderNodeValToRGB")
    ptr.color_ramp.elements[0].color = (0.45, 0.45, 0.45, 1)
    ptr.color_ramp.elements[1].color = (1.1, 1.05, 0.95, 1)
    l.new(pt.outputs["Fac"], ptr.inputs[0])
    pm = n.new("ShaderNodeMix")
    pm.data_type = "RGBA"
    pm.blend_type = "MULTIPLY"
    pm.inputs["Factor"].default_value = 1.0
    l.new(br.outputs["Color"], pm.inputs["A"])
    l.new(ptr.outputs[0], pm.inputs["B"])
    l.new(pm.outputs["Result"], gm.inputs["A"])
    l.new(gr.outputs["Color"], gm.inputs["B"])
    cur = gm.outputs["Result"]
    # lime render / limewash remnants, coloured per object (ochre, bone, faded rose, grey)
    oi = n.new("ShaderNodeObjectInfo")
    rr = n.new("ShaderNodeValToRGB")
    rr.color_ramp.interpolation = "CONSTANT"
    cols = [(0.36, 0.3, 0.19, 1), (0.42, 0.4, 0.35, 1), (0.36, 0.25, 0.2, 1), (0.3, 0.3, 0.29, 1)]
    rr.color_ramp.elements[0].color = cols[0]
    rr.color_ramp.elements[1].position = 0.25
    rr.color_ramp.elements[1].color = cols[1]
    for k, c in enumerate(cols[2:]):
        e = rr.color_ramp.elements.new(0.5 + 0.25 * k)
        e.color = c
    l.new(oi.outputs["Random"], rr.inputs[0])
    rn = node(n, "ShaderNodeTexNoise", Scale=0.6, Detail=8.0, Roughness=0.7)
    l.new(pos, rn.inputs["Vector"])
    rm = node(n, "ShaderNodeMapRange", **{"From Min": 0.62 - render * 0.25, "From Max": 0.66 - render * 0.25, "To Max": render * 2.2})
    l.new(rn.outputs["Fac"], rm.inputs[0])
    rmc = node(n, "ShaderNodeMath")
    rmc.operation = "MINIMUM"
    rmc.inputs[1].default_value = 1.0
    l.new(rm.outputs[0], rmc.inputs[0])
    rmix = n.new("ShaderNodeMix")
    rmix.data_type = "RGBA"
    l.new(rmc.outputs[0], rmix.inputs["Factor"])
    l.new(cur, rmix.inputs["A"])
    l.new(rr.outputs[0], rmix.inputs["B"])
    cur = rmix.outputs["Result"]
    # rain streaks
    stm = n.new("ShaderNodeMapping")
    stm.inputs["Scale"].default_value = (2.5, 2.5, 0.12)
    l.new(pos, stm.inputs[0])
    st = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=4.0)
    l.new(stm.outputs[0], st.inputs["Vector"])
    stv = node(n, "ShaderNodeMapRange", **{"From Min": 0.45, "From Max": 0.65, "To Max": 0.7})
    l.new(st.outputs["Fac"], stv.inputs[0])
    smx = n.new("ShaderNodeMix")
    smx.data_type = "RGBA"
    smx.inputs["B"].default_value = (0.025, 0.027, 0.026, 1)
    l.new(stv.outputs[0], smx.inputs["Factor"])
    l.new(cur, smx.inputs["A"])
    cur = smx.outputs["Result"]
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(pos, sep.inputs[0])
    if soot:  # fire-blackened from openings and tops
        sn_ = node(n, "ShaderNodeTexNoise", Scale=0.25, Detail=6.0)
        l.new(pos, sn_.inputs["Vector"])
        smr = node(n, "ShaderNodeMapRange", **{"From Min": 0.45, "From Max": 0.62, "To Max": soot})
        l.new(sn_.outputs["Fac"], smr.inputs[0])
        sx = n.new("ShaderNodeMix")
        sx.data_type = "RGBA"
        sx.inputs["B"].default_value = (0.008, 0.007, 0.006, 1)
        l.new(smr.outputs[0], sx.inputs["Factor"])
        l.new(cur, sx.inputs["A"])
        cur = sx.outputs["Result"]
    # yellow crotal lichen and moss
    ln_ = node(n, "ShaderNodeTexNoise", Scale=2.6, Detail=8.0)
    l.new(pos, ln_.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.72, "To Max": 0.65})
    l.new(ln_.outputs["Fac"], lm.inputs[0])
    lc = n.new("ShaderNodeMix")
    lc.data_type = "RGBA"
    lc.inputs["B"].default_value = (0.3, 0.27, 0.1, 1)
    l.new(lm.outputs[0], lc.inputs["Factor"])
    l.new(cur, lc.inputs["A"])
    cur = lc.outputs["Result"]
    # damp green foot: relative to the ground under it (approx by object origin height)
    oz = n.new("ShaderNodeSeparateXYZ")
    l.new(oi.outputs["Location"], oz.inputs[0])
    rel = node(n, "ShaderNodeMath")
    rel.operation = "SUBTRACT"
    l.new(sep.outputs["Z"], rel.inputs[0])
    l.new(oz.outputs["Z"], rel.inputs[1])
    mn = node(n, "ShaderNodeTexNoise", Scale=1.4, Detail=6.0)
    l.new(pos, mn.inputs["Vector"])
    mra = node(n, "ShaderNodeMath")
    mra.operation = "MULTIPLY_ADD"
    mra.inputs[1].default_value = 2.5
    l.new(mn.outputs["Fac"], mra.inputs[0])
    l.new(rel, mra.inputs[2]) if False else l.new(rel.outputs[0], mra.inputs[2])
    damp = node(n, "ShaderNodeMapRange", **{"From Min": 1.2, "From Max": 3.4, "To Min": moss, "To Max": 0.0})
    l.new(mra.outputs[0], damp.inputs[0])
    dm = n.new("ShaderNodeMix")
    dm.data_type = "RGBA"
    dm.inputs["B"].default_value = (0.035, 0.05, 0.018, 1)
    l.new(damp.outputs[0], dm.inputs["Factor"])
    l.new(cur, dm.inputs["A"])
    l.new(dm.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.82
    b.inputs["Specular IOR Level"].default_value = 0.35
    hs = node(n, "ShaderNodeMath")
    hs.operation = "MULTIPLY_ADD"
    hs.inputs[1].default_value = 0.35
    l.new(gr.outputs["Fac"], hs.inputs[0])
    l.new(br.outputs["Fac"], hs.inputs[2])
    bp = node(n, "ShaderNodeBump", Strength=0.9, Distance=0.06)
    bp.invert = True
    l.new(hs.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


WALLSTONE = stone_world("WallStone", (0.19, 0.185, 0.17, 1), (0.1, 0.097, 0.09, 1), (0.2, 0.19, 0.17, 1), soot=0.0, render=0.12)
TOWNSTONE = stone_world("TownStone", (0.2, 0.185, 0.165, 1), (0.11, 0.1, 0.09, 1), (0.21, 0.2, 0.18, 1), soot=0.8, render=0.2)
CATHSTONE = stone_world("CathStone", (0.17, 0.16, 0.145, 1), (0.08, 0.076, 0.07, 1), (0.19, 0.18, 0.16, 1), soot=0.6, render=0.05, row=0.42, width=0.9)
ASHLAR = stone_world("Ashlar", (0.27, 0.26, 0.24, 1), (0.16, 0.155, 0.145, 1), (0.2, 0.19, 0.17, 1), soot=0.3, render=0.0, row=0.36, width=0.7)
CHAR = simple_mat("Charred", (0.012, 0.01, 0.009, 1), 0.85, bump=0.8, bscale=40, var=0.6)
SLATE = simple_mat("Slate", (0.04, 0.045, 0.05, 1), 0.45, bump=0.4, bscale=25, var=0.5)
LINEN = simple_mat("Linen", (0.2, 0.185, 0.155, 1), 0.9, bump=0.3, bscale=150, var=0.4)
MADDER = simple_mat("Madder", (0.24, 0.045, 0.035, 1), 0.9, bump=0.3, bscale=150, var=0.35)
WOAD = simple_mat("Woad", (0.05, 0.08, 0.15, 1), 0.9, bump=0.3, bscale=150, var=0.35)
SAFFRON = simple_mat("Saffron", (0.38, 0.27, 0.07, 1), 0.9, bump=0.3, bscale=150, var=0.35)
CROW = simple_mat("Crow", (0.01, 0.01, 0.012, 1), 0.65)
WATER = simple_mat("DitchWater", (0.008, 0.011, 0.012, 1), 0.04)
BONE = simple_mat("Bone", (0.42, 0.39, 0.33, 1), 0.7, bump=0.3, bscale=60, var=0.3)

m, n, l = mat("Banner")  # the Black Queen's colours: night-blue wool with a tarnished gilt border
b = n["Principled BSDF"]
tc = n.new("ShaderNodeTexCoord")
sx_ = n.new("ShaderNodeSeparateXYZ")
l.new(tc.outputs["UV"], sx_.inputs[0])
edge = node(n, "ShaderNodeMath")
edge.operation = "PINGPONG"
edge.inputs[1].default_value = 0.5
l.new(sx_.outputs["X"], edge.inputs[0])
em_ = node(n, "ShaderNodeMapRange", **{"From Min": 0.07, "From Max": 0.06})
l.new(edge.outputs[0], em_.inputs[0])
bx = n.new("ShaderNodeMix")
bx.data_type = "RGBA"
bx.inputs["A"].default_value = (0.018, 0.022, 0.05, 1)
bx.inputs["B"].default_value = (0.3, 0.23, 0.09, 1)
l.new(em_.outputs[0], bx.inputs["Factor"])
dirt = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=6.0)
l.new(tc.outputs["UV"], dirt.inputs["Vector"])
dm_ = n.new("ShaderNodeMix")
dm_.data_type = "RGBA"
dm_.blend_type = "MULTIPLY"
dm_.inputs["Factor"].default_value = 0.6
l.new(bx.outputs["Result"], dm_.inputs["A"])
l.new(dirt.outputs["Color"], dm_.inputs["B"])
l.new(dm_.outputs["Result"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.92
b.inputs["Sheen Weight"].default_value = 0.3
BANNER = m


def glow_mat(name, color, strength, base=(0.6, 0.65, 0.7, 1)):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = base
    b.inputs["Roughness"].default_value = 0.22
    b.inputs["Transmission Weight"].default_value = 0.55
    b.inputs["Emission Color"].default_value = color
    fr = n.new("ShaderNodeLayerWeight")
    fr.inputs["Blend"].default_value = 0.35
    mr = node(n, "ShaderNodeMapRange", **{"To Min": strength, "To Max": strength * 0.25})
    l.new(fr.outputs["Facing"], mr.inputs[0])
    l.new(mr.outputs[0], b.inputs["Emission Strength"])
    return m


def starglass_mat(name, vein, strength):
    """Dark, glassy star-glass: glossy black-blue faces, light running in veins and cracks inside."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.025, 0.035, 0.055, 1)
    b.inputs["Roughness"].default_value = 0.12
    b.inputs["Coat Weight"].default_value = 1.0
    b.inputs["Emission Color"].default_value = vein
    tc = n.new("ShaderNodeTexCoord")
    vor = node(n, "ShaderNodeTexVoronoi", Scale=2.2)
    vor.feature = "DISTANCE_TO_EDGE"
    wn = node(n, "ShaderNodeTexNoise", Scale=1.5, Detail=4.0)
    l.new(tc.outputs["Object"], wn.inputs["Vector"])
    vm = n.new("ShaderNodeVectorMath")
    vm.operation = "MULTIPLY_ADD"
    vm.inputs[1].default_value = (0.6, 0.6, 0.6)
    l.new(wn.outputs["Color"], vm.inputs[0])
    l.new(tc.outputs["Object"], vm.inputs[2])
    l.new(vm.outputs[0], vor.inputs["Vector"])
    vr = node(n, "ShaderNodeMapRange", **{"From Min": 0.05, "From Max": 0.0, "To Max": strength})
    l.new(vor.outputs["Distance"], vr.inputs[0])
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Generated"], sep.inputs[0])
    core = node(n, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 0.5, "To Min": strength * 0.35, "To Max": 0.0})
    l.new(sep.outputs["Z"], core.inputs[0])
    ad = node(n, "ShaderNodeMath")
    ad.operation = "ADD"
    l.new(vr.outputs[0], ad.inputs[0])
    l.new(core.outputs[0], ad.inputs[1])
    l.new(ad.outputs[0], b.inputs["Emission Strength"])
    return m


STARGLASS = starglass_mat("StarGlass", (0.72, 0.84, 1.0, 1), 3.5)
STARCHIP = glow_mat("StarChip", (0.75, 0.86, 1.0, 1), 1.2)

m, n, l = mat("Flame")
n.remove(n["Principled BSDF"])
ems = n.new("ShaderNodeEmission")
ems.inputs["Color"].default_value = (1.0, 0.42, 0.1, 1)
tcf = n.new("ShaderNodeTexCoord")
sepf = n.new("ShaderNodeSeparateXYZ")
l.new(tcf.outputs["Generated"], sepf.inputs[0])
fn_ = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=6.0, Distortion=1.5)
l.new(tcf.outputs["Object"], fn_.inputs["Vector"])
up = node(n, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 1.0, "To Min": 0.72, "To Max": 0.2})
l.new(sepf.outputs["Z"], up.inputs[0])
tongue = node(n, "ShaderNodeMath")
tongue.operation = "GREATER_THAN"
l.new(fn_.outputs["Fac"], tongue.inputs[0])
l.new(up.outputs[0], tongue.inputs[1])
tongue.operation = "SUBTRACT"
cl = node(n, "ShaderNodeMapRange", **{"From Min": -0.05, "From Max": 0.15})
l.new(tongue.outputs[0], cl.inputs[0])
# hotter yellow low, deep orange high, never white
fc = n.new("ShaderNodeValToRGB")
fc.color_ramp.elements[0].color = (1.0, 0.5, 0.12, 1)
fc.color_ramp.elements[1].color = (0.8, 0.18, 0.03, 1)
l.new(sepf.outputs["Z"], fc.inputs[0])
l.new(fc.outputs[0], ems.inputs["Color"])
fs_ = node(n, "ShaderNodeMapRange", **{"To Min": 3.0, "To Max": 1.2})
l.new(sepf.outputs["Z"], fs_.inputs[0])
l.new(fs_.outputs[0], ems.inputs["Strength"])
mx_ = n.new("ShaderNodeMixShader")
l.new(cl.outputs[0], mx_.inputs[0])
l.new(n.new("ShaderNodeBsdfTransparent").outputs[0], mx_.inputs[1])
l.new(ems.outputs[0], mx_.inputs[2])
l.new(mx_.outputs[0], n["Material Output"].inputs["Surface"])
FLAME = m

# ================================================================ terrain: coarse land, a fine cobbled road patch by the camera
def mound(x, y):
    return smooth(0.25, 0.6, math.exp(-((x - 19.0) / 7.0) ** 2 - ((y - WALL_Y + 1.5) / 6.0) ** 2))


PATCH = (-6.5, 6.5, -9.0, 31.0)  # x0, x1, y0, y1 of the fine road patch


def in_patch(x, y, pad=0.0):
    return PATCH[0] + pad < x < PATCH[1] - pad and PATCH[2] + pad < y < PATCH[3] - pad


tv, tf, troad, twet = [], [], [], []
NX, NY = 260, 300
for j in range(NY + 1):
    y = -30 + 260 * (j / NY) ** 1.35
    for i in range(NX + 1):
        u = i / NX * 2 - 1
        x = 160 * u * abs(u) ** 0.6
        z = H(x, y)
        if in_patch(x, y, 0.6):
            z -= 2.6  # sink under the fine patch (see inspiration gotchas)
        tv.append((x, y, z))
        rd = 1 - smooth(2.0, 3.6, abs(x - road_x(y))) if y < 36 else 1 - smooth(3.0, 5.0, abs(x))
        rd = max(rd, 0.35 * mound(x, y))  # a little stone showing through the earth of the mound
        troad.append(rd)
        twet.append(smooth(-0.15, -0.6, z - H(x + 1.5, y) * 0.0 - (H(x, y) if False else z)) * 0)
for j in range(NY):
    for i in range(NX):
        a = j * (NX + 1) + i
        tf.append((a, a + 1, a + NX + 2, a + NX + 1))


def ground_material(name, fine=False):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    rd = n.new("ShaderNodeAttribute")
    rd.attribute_name = "road"
    wt = n.new("ShaderNodeAttribute")
    wt.attribute_name = "wet"
    nzz = node(n, "ShaderNodeTexNoise", Scale=0.6, Detail=8.0, Roughness=0.65)
    l.new(geo.outputs["Position"], nzz.inputs["Vector"])
    gr = n.new("ShaderNodeValToRGB")  # verge: winter grass, dead bracken, bare mud
    gr.color_ramp.elements[0].color = (0.05, 0.07, 0.025, 1)
    gr.color_ramp.elements[1].color = (0.16, 0.085, 0.04, 1)
    gr.color_ramp.elements[0].position = 0.42
    gr.color_ramp.elements[1].position = 0.62
    e = gr.color_ramp.elements.new(0.52)
    e.color = (0.07, 0.065, 0.04, 1)
    l.new(nzz.outputs["Fac"], gr.inputs[0])
    vor = node(n, "ShaderNodeTexVoronoi", Scale=5.5)
    l.new(geo.outputs["Position"], vor.inputs["Vector"])
    cob = n.new("ShaderNodeValToRGB")  # cobbles: grey and buff stones, dark mud between
    cob.color_ramp.elements[0].color = (0.05, 0.048, 0.045, 1)
    cob.color_ramp.elements[1].color = (0.2, 0.18, 0.15, 1)
    l.new(vor.outputs["Color"], cob.inputs[0])
    ed = node(n, "ShaderNodeTexVoronoi", Scale=5.5)
    ed.feature = "DISTANCE_TO_EDGE"
    l.new(geo.outputs["Position"], ed.inputs["Vector"])
    edm = node(n, "ShaderNodeMapRange", **{"From Min": 0.02, "From Max": 0.12})
    l.new(ed.outputs["Distance"], edm.inputs[0])
    mud = n.new("ShaderNodeMix")
    mud.data_type = "RGBA"
    mud.inputs["A"].default_value = (0.03, 0.025, 0.02, 1)
    l.new(edm.outputs[0], mud.inputs["Factor"])
    l.new(cob.outputs[0], mud.inputs["B"])
    # mud lying over the cobbles in patches
    mp = node(n, "ShaderNodeTexNoise", Scale=0.35, Detail=6.0)
    l.new(geo.outputs["Position"], mp.inputs["Vector"])
    mpm = node(n, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 0.6})
    l.new(mp.outputs["Fac"], mpm.inputs[0])
    mud2 = n.new("ShaderNodeMix")
    mud2.data_type = "RGBA"
    mud2.inputs["B"].default_value = (0.045, 0.036, 0.027, 1)
    l.new(mpm.outputs[0], mud2.inputs["Factor"])
    l.new(mud.outputs["Result"], mud2.inputs["A"])
    rmix = n.new("ShaderNodeMix")
    rmix.data_type = "RGBA"
    l.new(rd.outputs["Fac"], rmix.inputs["Factor"])
    l.new(gr.outputs[0], rmix.inputs["A"])
    l.new(mud2.outputs["Result"], rmix.inputs["B"])
    wet = n.new("ShaderNodeMix")
    wet.data_type = "RGBA"
    wet.blend_type = "MULTIPLY"
    wet.inputs["B"].default_value = (0.45, 0.45, 0.47, 1)
    l.new(wt.outputs["Fac"], wet.inputs["Factor"])
    l.new(rmix.outputs["Result"], wet.inputs["A"])
    l.new(wet.outputs["Result"], b.inputs["Base Color"])
    rough = node(n, "ShaderNodeMapRange", **{"To Min": 0.95, "To Max": 0.03})
    l.new(wt.outputs["Fac"], rough.inputs[0])
    l.new(rough.outputs[0], b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.3
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.03)
    hm = node(n, "ShaderNodeMath")
    hm.operation = "MULTIPLY"
    l.new(edm.outputs[0], hm.inputs[0])
    l.new(rd.outputs["Fac"], hm.inputs[1])
    l.new(hm.outputs[0], bp.inputs["Height"])
    bsw = node(n, "ShaderNodeMapRange", **{"To Min": 1.0, "To Max": 0.0})
    l.new(wt.outputs["Fac"], bsw.inputs[0])
    l.new(bsw.outputs[0], bp.inputs["Strength"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


GROUND = ground_material("Ground")
terrain = mesh_obj("Terrain", tv, tf, GROUND)
a1 = terrain.data.attributes.new("road", "FLOAT", "POINT")
a2 = terrain.data.attributes.new("wet", "FLOAT", "POINT")
for k in range(len(tv)):
    a1.data[k].value = troad[k]
    a2.data[k].value = 0.0

# fine patch: cobbles with real relief, ruts and standing puddles
pv, pf, prd, pwt = [], [], [], []
ST = 0.06
PNX, PNY = int((PATCH[1] - PATCH[0]) / ST), int((PATCH[3] - PATCH[2]) / ST)
for j in range(PNY + 1):
    y = PATCH[2] + j * ST
    for i in range(PNX + 1):
        x = PATCH[0] + i * ST
        z = H(x, y)
        rx = x - road_x(y)
        rd = 1 - smooth(1.9, 3.3, abs(rx))
        rut = sum(math.exp(-((rx - c) / 0.16) ** 2) for c in (-0.75, 0.75)) * 0.07 * rd
        lost = smooth(0.15, 0.45, nz(x, y, 0.4, 2.0))  # cobbles lost under mud here
        cv_ = 0.0
        if rd > 0.05:
            # voronoi-ish cobbles: rounded tops from a cheap cell noise
            cx, cy = x * 5.5, y * 5.5
            best = 9.0
            for di in (-1, 0, 1):
                for dj in (-1, 0, 1):
                    gx, gy = math.floor(cx) + di, math.floor(cy) + dj
                    r = noise.random_unit_vector if False else None
                    ox = 0.5 + 0.42 * nz(gx, gy, 1.0, 11.0) * 1.6
                    oy = 0.5 + 0.42 * nz(gx, gy, 1.0, 23.0) * 1.6
                    dd = math.hypot(cx - gx - ox, cy - gy - oy)
                    best = min(best, dd)
            cv_ = (0.5 - min(best, 0.6)) * 0.05 * rd * (1 - lost)
        z += cv_ - rut + 0.01 * nz(x, y, 6.0, 4.0)
        pv.append((x, y, z))
        prd.append(rd)
        pud = smooth(0.25, 0.45, nz(x, y, 0.55, 7.0) + rut * 4) * rd
        pwt.append(min(1.0, pud + rd * 0.35))
for j in range(PNY):
    for i in range(PNX):
        a = j * (PNX + 1) + i
        pf.append((a, a + 1, a + PNX + 2, a + PNX + 1))
patch = mesh_obj("RoadPatch", pv, pf, GROUND)
a1 = patch.data.attributes.new("road", "FLOAT", "POINT")
a2 = patch.data.attributes.new("wet", "FLOAT", "POINT")
for k in range(len(pv)):
    a1.data[k].value = prd[k]
    a2.data[k].value = pwt[k]
# puddle water: a plane just above the rut floors where puddles lie
pz = [(x, y, z) for (x, y, z), w in zip(pv, pwt) if w > 0.8]
WATERS = []
for k in range(14):
    if not pz:
        break
    x, y, z = random.choice(pz)
    bpy.ops.mesh.primitive_circle_add(vertices=20, radius=random.uniform(0.35, 0.9), fill_type="NGON", location=(x, y, z + 0.012))
    o = bpy.context.object
    o.scale = (random.uniform(0.8, 1.6), random.uniform(0.6, 1.2), 1)
    o.rotation_euler = (0, 0, random.uniform(0, 3))
    o.data.materials.append(WATER)

# the fosse water
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, WALL_Y - 7.0, -1.25))
fw = bpy.context.object
fw.scale = (320, 7.5, 1)
fw.data.materials.append(WATER)

# ================================================================ rubble: convex-hull slabs and dressed blocks (linked duplicates)
m, n, l = mat("Rubble")  # broken limestone: pale fresh breaks, grey weathered faces, lichen, per-stone tint
b = n["Principled BSDF"]
oi = n.new("ShaderNodeObjectInfo")
rr = n.new("ShaderNodeValToRGB")
rr.color_ramp.elements[0].color = (0.08, 0.078, 0.072, 1)
rr.color_ramp.elements[1].color = (0.3, 0.285, 0.255, 1)
e = rr.color_ramp.elements.new(0.6)
e.color = (0.18, 0.16, 0.13, 1)
l.new(oi.outputs["Random"], rr.inputs[0])
tc = n.new("ShaderNodeTexCoord")
tx = node(n, "ShaderNodeTexNoise", Scale=6.0, Detail=10.0)
l.new(tc.outputs["Object"], tx.inputs["Vector"])
mu = n.new("ShaderNodeMix")
mu.data_type = "RGBA"
mu.blend_type = "MULTIPLY"
mu.inputs["Factor"].default_value = 0.7
l.new(rr.outputs[0], mu.inputs["A"])
l.new(tx.outputs["Color"], mu.inputs["B"])
ln = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=6.0)
l.new(tc.outputs["Object"], ln.inputs["Vector"])
lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.7, "To Max": 0.7})
l.new(ln.outputs["Fac"], lm.inputs[0])
lx = n.new("ShaderNodeMix")
lx.data_type = "RGBA"
lx.inputs["B"].default_value = (0.28, 0.25, 0.1, 1)
l.new(lm.outputs[0], lx.inputs["Factor"])
l.new(mu.outputs["Result"], lx.inputs["A"])
l.new(lx.outputs["Result"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.85
bp = node(n, "ShaderNodeBump", Strength=0.5, Distance=0.02)
l.new(tx.outputs["Fac"], bp.inputs["Height"])
l.new(bp.outputs[0], b.inputs["Normal"])
RUBBLE = m
STONE_MESHES = []
for k in range(10):
    random.seed(400 + k)
    bm = bmesh.new()
    sx, sy, sz = random.uniform(0.7, 1.3), random.uniform(0.6, 1.1), random.uniform(0.35, 0.7)
    for _ in range(16):
        bm.verts.new((random.uniform(-0.5, 0.5) * sx, random.uniform(-0.5, 0.5) * sy, random.uniform(-0.5, 0.5) * sz))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.05, segments=2, affect="EDGES", clamp_overlap=True)
    me = bpy.data.meshes.new(f"Slab{k}")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(RUBBLE)
    STONE_MESHES.append(me)
BLOCK_MESHES = []
for k in range(4):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.04, segments=2, affect="EDGES")
    for v in bm.verts:
        v.co.x *= [0.8, 0.6, 1.0, 0.5][k]
        v.co.y *= [0.4, 0.35, 0.45, 0.3][k]
        v.co.z *= [0.35, 0.3, 0.4, 0.3][k]
        v.co += Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1))) * 0.015
    me = bpy.data.meshes.new(f"Block{k}")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(ASHLAR)
    BLOCK_MESHES.append(me)


def scatter_stone(x, y, s, z=None, blocks=0.25, sink=0.3):
    me = random.choice(BLOCK_MESHES) if random.random() < blocks else random.choice(STONE_MESHES)
    o = link_obj("Rubble", me)
    o.scale = (s * random.uniform(0.8, 1.2), s * random.uniform(0.8, 1.2), s * random.uniform(0.7, 1.1))
    o.rotation_euler = (random.uniform(-0.5, 0.5), random.uniform(-0.5, 0.5), random.uniform(0, 6.28))
    o.location = (x, y, (H(x, y) if z is None else z) + s * 0.25 - s * sink * 0.5)
    return o


# ================================================================ the town wall: battered curtain with jagged ruined tops, mural towers
STONE_TEX = bpy.data.textures.new("Lumps", "VORONOI")
STONE_TEX.noise_scale = 0.35
STONE_TEX.noise_intensity = 1.0


def lumpy(o, strength=0.12, levels=2):
    sm = o.modifiers.new("Sub", "SUBSURF")
    sm.subdivision_type = "SIMPLE"
    sm.levels = sm.render_levels = levels
    d = o.modifiers.new("Lumps", "DISPLACE")
    d.texture = STONE_TEX
    d.strength = strength
    d.texture_coords = "GLOBAL"
    d.mid_level = 0.6


def top_h(x):
    """Wall height: about 9 m, broken back in the breach east of the gate, gnawed along the top."""
    h = 8.2 + 0.4 * nz(x, 0, 0.3, 5.0)
    breach = 1 - smooth(6.5, 9.5, abs(x - 19.0))
    h -= breach * (7.6 + 1.2 * nz(x, 0, 1.3, 8.0))
    edge = breach * (1 - breach) * 4  # broken ends: stepped, jagged, never a smooth ramp
    h += edge * (2.2 * nz(x, 0, 0.9, 18.0) + 1.2 * (math.floor(x * 0.9) % 2 - 0.5))
    h -= 1.6 * smooth(0.25, 0.55, nz(x, 0, 0.08, 13.0))  # older collapses
    return max(0.6, h)


def wall_segment(name, x0, x1, step=0.45, thick=2.4, material=None, rows=14):
    """Battered curtain wall: a profile of many rows per column, so the stone lumps are round, not vertical ribs."""
    verts, faces = [], []
    xs = [x0 + i * step for i in range(int((x1 - x0) / step) + 1)]
    P = rows * 2 + 2
    for x in xs:
        yc = wall_y(x)
        g = min(H(x, yc - thick), H(x, yc), H(x, yc + thick)) - 0.8
        z = g + 0.8 + top_h(x)
        prof = []
        for r in range(rows + 1):  # front face, battered at the foot
            t = r / rows
            zz = g + (z - g) * t
            prof.append((x, yc - thick / 2 - 0.55 * (1 - smooth(0, 0.3, t)), zz))
        for r in range(rows + 1):  # back face, top down
            t = 1 - r / rows
            prof.append((x, yc + thick / 2, g + (z - g) * t))
        verts += prof[:P]
    for i in range(len(xs) - 1):
        a, b_ = i * P, (i + 1) * P
        for c in range(P - 1):
            faces.append((a + c, b_ + c, b_ + c + 1, a + c + 1))
    faces.append(tuple(range(P))[::-1])
    k = (len(xs) - 1) * P
    faces.append(tuple(range(k, k + P)))
    o = mesh_obj(name, verts, faces, material or WALLSTONE, smooth_shade=False)
    lumpy(o, 0.1, 1)
    return o


MERLON = bpy.data.meshes.new("Merlon")
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
for v in bm.verts:
    v.co.x *= 0.95
    v.co.y *= 0.7
    v.co.z = (v.co.z + 0.5) * 1.15
bm.to_mesh(MERLON)
bm.free()
MERLON.materials.append(WALLSTONE)


def crenels_on_wall(x0, x1):
    x = x0
    while x < x1:
        t = top_h(x)
        if t > 7.6 and random.random() > 0.18:
            yc = wall_y(x)
            g = min(H(x, yc - 1.2), H(x, yc), H(x, yc + 1.2))
            o = link_obj("Merlon", MERLON)
            o.location = (x, yc - 0.85, g + t)
            o.rotation_euler = (random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03), random.uniform(-0.04, 0.04))
            o.scale = (1, 1, random.uniform(0.75, 1.1))
        x += 1.9


wall_segment("WallWest", -150, -7.5)
wall_segment("WallEast", 7.5, 150)
crenels_on_wall(-150, -7.5)
crenels_on_wall(7.5, 150)

# breach: a fan of fallen wall into the ditch and the town side
for k in range(2600):
    a = random.uniform(0, 2 * math.pi)
    r = abs(random.gauss(0, 1)) * 6.5
    x = 19.0 + math.cos(a) * r * 1.3
    y = wall_y(x) + math.sin(a) * r * 0.9 - 1.5
    s = random.choice([0.12, 0.2, 0.3, 0.45, 0.7, 1.1]) * random.uniform(0.8, 1.2) * (1.2 - r / 18)
    scatter_stone(x, y, max(0.1, s), blocks=0.3, sink=0.25)
for k in range(260):  # stones fallen along the wall foot and in the shallows
    x = random.uniform(-90, 90)
    if abs(x) < 7:
        continue
    y = wall_y(x) - random.uniform(1.3, 5.0)
    scatter_stone(x, y, random.uniform(0.2, 0.7), blocks=0.3)


def drum_tower(name, cx, cy, r, h, material, ruined=0.0, loops=(), merlons=True):
    bm = bmesh.new()
    seg, rows = 40, 12
    rings = []
    g = min(H(cx + r * math.cos(k / 8 * 6.28), cy + r * math.sin(k / 8 * 6.28)) for k in range(8)) - 1.0
    for j in range(rows + 1):
        t = j / rows
        z = g + t * (h + 1.0)
        rr = r * (1.12 - 0.12 * smooth(0, 0.35, t))
        ring = []
        for k in range(seg):
            a = k / seg * 2 * math.pi
            zz = z
            if j == rows and ruined:
                zz -= ruined * max(0, nz(math.cos(a) * 3, math.sin(a) * 3, 1.0, cx)) * 3
            ring.append(bm.verts.new((cx + rr * math.cos(a), cy + rr * math.sin(a), zz)))
        rings.append(ring)
    for j in range(rows):
        for k in range(seg):
            bm.faces.new((rings[j][k], rings[j][(k + 1) % seg], rings[j + 1][(k + 1) % seg], rings[j + 1][k]))
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    o = link_obj(name, me)
    # merlons round the top
    top = g + h + 1.0
    nm = int(2 * math.pi * r / 1.9)
    for k in range(nm if merlons else 0):
        if random.random() < 0.15:
            continue
        a = k / nm * 2 * math.pi
        mo = link_obj("Merlon", MERLON)
        mo.location = (cx + (r - 0.35) * math.cos(a), cy + (r - 0.35) * math.sin(a), top)
        mo.rotation_euler = (0, 0, a + math.pi / 2)
    # loops: dark slots set into the face
    for (a, z, hh) in loops:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx + (r * 1.02) * math.cos(a), cy + r * 1.02 * math.sin(a), g + z))
        lp = bpy.context.object
        lp.scale = (0.5, 0.16, hh)
        lp.rotation_euler = (0, 0, a + math.pi / 2)
        lp.data.materials.append(CHAR)
    lumpy(o, 0.09, 2)
    return o, top


GX0, GX1 = -4.9, 4.9
GY = wall_y(0) - 1.6
LOOPS = [(-math.pi / 2 + d, z, 0.75) for d in (-0.5, 0.35) for z in (5.0, 9.5)]
tw1, ttop = drum_tower("GateTowerW", GX0, GY - 2.6, 3.4, 17.0, WALLSTONE, loops=LOOPS)
tw2, _ = drum_tower("GateTowerE", GX1, GY - 2.6, 3.4, 17.0, WALLSTONE, ruined=1.0, loops=LOOPS)

# the gate block between the drums: a box with a round-headed arch cut through it
gz = H(0, GY) - 0.3
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, GY + 0.4, gz + 7.0))
gb = bpy.context.object
gb.scale = (7.0, 5.4, 14.0)
gb.data.materials.append(WALLSTONE)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, GY + 0.4, gz + 2.3))
cut1 = bpy.context.object
cut1.scale = (3.4, 8.0, 4.9)
bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=1.7, depth=8.0, location=(0, GY + 0.4, gz + 4.7), rotation=(math.pi / 2, 0, 0))
cut2 = bpy.context.object
for c in (cut1, cut2):
    md = gb.modifiers.new("Arch", "BOOLEAN")
    md.object = c
    md.operation = "DIFFERENCE"
    c.hide_render = True
    c.hide_viewport = True
bpy.context.view_layer.objects.active = gb
for md in list(gb.modifiers):
    bpy.ops.object.modifier_apply(modifier=md.name)
lumpy(gb, 0.12, 3)
for k in range(5):  # merlons on the gate block, one missing
    if k == 3:
        continue
    mo = link_obj("Merlon", MERLON)
    mo.location = (-3.4 + k * 1.7, GY - 2.0, gz + 14.0)
# dressed voussoirs round the arch
for k in range(13):
    a = math.pi * k / 12
    bo = link_obj("Voussoir", BLOCK_MESHES[0])
    bo.scale = (0.5, 0.9, 0.75)
    bo.location = (1.95 * math.cos(a), GY - 2.32, gz + 4.7 + 1.95 * math.sin(a))
    bo.rotation_euler = (math.pi / 2, a - math.pi / 2, 0)
    bo.rotation_euler = Euler((0, -a + math.pi / 2, 0)).to_matrix().to_euler()
# armorial plaque over the arch: a carved slab with a chipped star
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, GY - 2.45, gz + 8.6))
pl = bpy.context.object
pl.scale = (1.5, 0.25, 1.9)
pl.data.materials.append(ASHLAR)
lumpy(pl, 0.03, 3)

# portcullis jammed half down, bent; one gate leaf torn off on the causeway, the other hanging
for k in range(9):
    x = -1.6 + k * 0.4
    bend = 0.25 * math.exp(-((x - 0.6) / 0.5) ** 2)
    curve_obj("PortBar", [Vector((x, GY - 1.0 + bend * t, gz + 5.6 - 3.1 * t)) for t in (0, 0.5, 1.0)], 0.035, IRON)
for k in range(5):
    z = gz + 2.7 + k * 0.62
    curve_obj("PortRail", [Vector((-1.7, GY - 1.0, z)), Vector((1.7, GY - 1.0, z))], 0.03, IRON)
# fallen leaf
leaf = bpy.data.objects.new("GateLeaf", None)
COL.objects.link(leaf)
for k in range(6):
    p = sweep("LeafPlank", [Vector((0, k * 0.28, 0)), Vector((3.4, k * 0.28, 0))], 0.27, 0.09, Vector((0, 0, 1)), TARRED, seed=k)
    p.parent = leaf
for k in range(3):
    p = sweep("LeafStrap", [Vector((0.4 + k * 1.2, -0.05, 0.07)), Vector((0.4 + k * 1.2, 1.7, 0.07))], 0.1, 0.02, Vector((0, 0, 1)), RUST, seed=9 + k)
    p.parent = leaf
leaf.location = (-1.3, GY - 7.6, H(0, GY - 7.6) + 0.12)
leaf.rotation_euler = (0.08, -0.05, 0.6)

# causeway across the fosse with low parapets
CY0, CY1 = WALL_Y - 12.0, GY - 2.4
for side in (-1, 1):
    pts = [Vector((side * 2.9, CY0 + t * (CY1 - CY0), H(side * 2.9, CY0 + t * (CY1 - CY0)) + 0.1)) for t in (0, 0.33, 0.66, 1)]
    for k in range(len(pts) - 1):
        if side == 1 and k == 1:
            continue  # parapet knocked into the ditch
        p0, p1 = pts[k], pts[k + 1]
        o = sweep("Parapet", [p0 + Vector((0, 0, 0.45)), p1 + Vector((0, 0, 0.45))], 0.55, 0.9, Vector((0, 0, 1)), WALLSTONE, irregular=0.1, seed=k)
        lumpy(o, 0.05, 2)
for k in range(30):
    scatter_stone(random.uniform(3.2, 7), random.uniform(CY0, CY1), random.uniform(0.2, 0.5), z=H(4, WALL_Y - 7) + random.uniform(-0.2, 0.6))


# mural towers along the wall: square, projecting, some roofless and gutted
def square_tower(name, x, w, d, h, ruin=0.0):
    yc = wall_y(x) - d / 2 + 0.5
    g = min(H(x + sx * w / 2, yc + sy * d / 2) for sx in (-1, 1) for sy in (-1, 1)) - 0.8
    bm = bmesh.new()
    rows = 6
    rings = []
    for j in range(rows + 1):
        t = j / rows
        bt = 0.5 * (1 - smooth(0, 0.3, t))
        ring = []
        cs = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        for ci, (sx, sy) in enumerate(cs):
            for q in range(4):  # 4 points per side so the ruined top can be ragged
                nx_ = cs[(ci + 1) % 4]
                u = q / 4
                px = (sx * (1 - u) + nx_[0] * u) * (w / 2 + bt)
                py = (sy * (1 - u) + nx_[1] * u) * (d / 2 + bt)
                z = g + t * (h + 0.8)
                if j == rows and ruin:
                    z -= ruin * max(0.0, nz(px, py, 0.5, x)) * 6
                ring.append(bm.verts.new((x + px, yc + py, z)))
        rings.append(ring)
    nv = len(rings[0])
    for j in range(rows):
        for k in range(nv):
            bm.faces.new((rings[j][k], rings[j][(k + 1) % nv], rings[j + 1][(k + 1) % nv], rings[j + 1][k]))
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(WALLSTONE)
    o = link_obj(name, me)
    lumpy(o, 0.2, 2)
    if not ruin:
        top = g + h + 0.8
        for sx in range(int(w / 1.9) + 1):
            mo = link_obj("Merlon", MERLON)
            mo.location = (x - w / 2 + 0.5 + sx * 1.9, yc - d / 2 + 0.3, top)
        for sy in range(int(d / 1.9) + 1):
            for side in (-1, 1):
                mo = link_obj("Merlon", MERLON)
                mo.location = (x + side * (w / 2 - 0.3), yc - d / 2 + 0.5 + sy * 1.9, top)
                mo.rotation_euler = (0, 0, math.pi / 2)
    for zz in (4.5, 8.5):  # loops
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, yc - d / 2 - 0.62, g + zz))
        lp = bpy.context.object
        lp.scale = (0.16, 0.5, 0.8)
        lp.data.materials.append(CHAR)
    return o


for (x, ruin) in ((-30, 0.0), (-58, 0.8), (-88, 0.0), (-120, 0.5), (40, 0.6), (66, 0.0), (95, 0.9), (126, 0.0)):
    square_tower(f"Mural{x}", x, 7.0, 6.0, 12.5, ruin)

# ================================================================ inside: burned houses along the high street up to the cathedral
def add_box(bm, c, s, rot=0.0):
    mtx = Matrix.Translation(c) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Diagonal((s[0], s[1], s[2], 1))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mtx)


def strip_wall(bm, p0, p1, thick, base, hfn, openings, du=0.45):
    d = p1 - p0
    L = d.length
    ang = math.atan2(d.y, d.x)
    n_ = int(L / du) + 1
    du = L / n_
    for i in range(n_):
        u = (i + 0.5) * du
        c = p0 + d * (u / L)
        top = hfn(u, L)
        if top <= 0.2:
            continue
        spans = [(0.0, top)]
        for (u0, u1, z0, z1) in openings:
            if u0 <= u <= u1:
                new = []
                for (a, b_) in spans:
                    if z1 <= a or z0 >= b_:
                        new.append((a, b_))
                    else:
                        if z0 > a:
                            new.append((a, z0))
                        if z1 < b_:
                            new.append((z1, b_))
                spans = new
        tl, tr = hfn(max(0.0, u - du / 2), L), hfn(min(L, u + du / 2), L)
        for (a, b_) in spans:
            if b_ - a > 0.05:
                if abs(b_ - top) < 1e-6:  # reaches the top: slope it so gables and breaks are not pixel stairs
                    add_prism(bm, c, d / L, du * 1.02, thick, base + a, base + max(a + 0.1, (tl + top) / 2), base + max(a + 0.1, (tr + top) / 2))
                else:
                    add_box(bm, Vector((c.x, c.y, base + (a + b_) / 2)), (du * 1.02, thick, b_ - a), ang)


def add_prism(bm, c, along, w, thick, z0, zl, zr):
    side = Vector((-along.y, along.x, 0)) * thick / 2
    hl = along * w / 2
    pts = [c - hl - side, c + hl - side, c + hl + side, c - hl + side]
    bot = [bm.verts.new((p.x, p.y, z0)) for p in pts]
    top = [bm.verts.new((p.x, p.y, z)) for p, z in zip(pts, (zl, zr, zr, zl))]
    bm.faces.new(bot[::-1])
    bm.faces.new(top)
    for k in range(4):
        bm.faces.new((bot[k], bot[(k + 1) % 4], top[(k + 1) % 4], top[k]))


def house(cx, cy, ang, L=8.0, W=6.0, h=7.0, gable=3.2, ruin=0.5, roof=0.0, seed=0, material=None, storeys=2):
    """A stone town house: gabled ends, door and windows, the top gnawed by fire and collapse."""
    random.seed(seed)
    bm = bmesh.new()
    ca, sa = math.cos(ang), math.sin(ang)
    loc = lambda u, v: Vector((cx + u * ca - v * sa, cy + u * sa + v * ca, 0))
    g = min(H(*loc(su * L / 2, sv * W / 2)[:2]) for su in (-1, 1) for sv in (-1, 1)) - 0.4
    corners = [loc(-L / 2, -W / 2), loc(L / 2, -W / 2), loc(L / 2, W / 2), loc(-L / 2, W / 2)]
    o_seed = seed * 3.1

    def gnaw(u, Lw, top):
        r = ruin * max(0.0, nz(u, o_seed, 0.35, seed) + 0.25) * h * 1.1
        return top - r - (random.random() * 0.25 * ruin)

    for wi in range(4):
        p0, p1 = corners[wi], corners[(wi + 1) % 4]
        end = wi % 2 == 1
        if end:
            hf = lambda u, Lw: gnaw(u, Lw, h + gable * (1 - abs(2 * u / Lw - 1)))
        else:
            hf = lambda u, Lw: gnaw(u, Lw, h)
        ops = []
        Lw = (p1 - p0).length
        if wi == 0:  # street front: door, ground window, upper windows
            ops.append((Lw * 0.3, Lw * 0.3 + 1.1, 0.0, 2.2))
            ops.append((Lw * 0.62, Lw * 0.62 + 0.8, 1.0, 2.0))
            for k in range(storeys - 1):
                for uu in (0.2, 0.5, 0.78):
                    ops.append((Lw * uu, Lw * uu + 0.7, 3.4 + k * 2.9, 4.6 + k * 2.9))
        elif wi == 2:
            ops.append((Lw * 0.45, Lw * 0.45 + 0.7, 3.4, 4.5))
        else:
            ops.append((Lw * 0.45, Lw * 0.45 + 0.6, h + 0.4, h + 1.3))
        inset = (p1 - p0).normalized() * 0.3
        strip_wall(bm, p0 - inset, p1 + inset, 0.65, g, hf, ops)
    me = bpy.data.meshes.new("House")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material or TOWNSTONE)
    o = link_obj("House", me)
    o.location = (0, 0, 0)
    lumpy(o, 0.05, 1)
    # roof: slates on what is left, charred rafters where it burned
    ridge = g + h + gable
    for side in (-1, 1):
        for k in range(int(L / 0.6)):
            u = -L / 2 + 0.3 + k * 0.6
            if random.random() < (0.7 if roof else 0.92) * ruin + 0.25:
                continue
            a_ = loc(u, side * (W / 2 + 0.2))
            a_.z = g + h - 0.1
            b_ = loc(u, 0)
            b_.z = ridge - 0.2
            if random.random() < 0.3:  # snapped, hanging
                b_ = a_.lerp(b_, random.uniform(0.35, 0.7))
                b_.z -= random.uniform(0.4, 1.4)
            sweep("Rafter", [a_, b_], 0.14, 0.18, Vector((0, 0, 1)), CHAR, irregular=0.2, seed=k)
    if roof:
        for side in (-1, 1):
            bm = bmesh.new()
            nu, nv = int(L / 0.35), int(math.hypot(W / 2, gable) / 0.35)
            vs = {}
            for i in range(nu + 1):
                for j in range(nv + 1):
                    u = -L / 2 - 0.3 + (L + 0.6) * i / nu
                    t = j / nv
                    p = loc(u, side * (W / 2 + 0.35) * (1 - t))
                    p.z = g + h - 0.15 + (gable + 0.05) * t + 0.02 * nz(u, t, 3.0, seed)
                    vs[(i, j)] = bm.verts.new(p)
            for i in range(nu):
                for j in range(nv):
                    u = i / nu
                    if nz(u * 4, j / nv * 3, 1.0, seed + side) > 0.55 - roof * 0.6:
                        continue  # burned-through holes
                    bm.faces.new((vs[(i, j)], vs[(i + 1, j)], vs[(i + 1, j + 1)], vs[(i, j + 1)]))
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
            me = bpy.data.meshes.new("Roof")
            bm.to_mesh(me)
            bm.free()
            me.materials.append(SLATE)
            ro = link_obj("Roof", me)
            so = ro.modifiers.new("Solid", "SOLIDIFY")
            so.thickness = 0.08
    # chimney stack on one gable
    if random.random() < 0.7:
        c = loc(-L / 2 + 0.2, 0)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(c.x, c.y, ridge - 0.5 - ruin * 2))
        ch = bpy.context.object
        ch.scale = (1.1, 1.4, 3.2)
        ch.rotation_euler = (0, 0, ang)
        ch.data.materials.append(material or TOWNSTONE)
    # rubble in and around
    for k in range(int(14 * ruin) + 3):
        u, v = random.uniform(-L / 2 - 1.5, L / 2 + 1.5), random.uniform(-W / 2 - 2.5, W / 2)
        p = loc(u, v)
        scatter_stone(p.x, p.y, random.uniform(0.2, 0.55), blocks=0.2)
    return o, g


FIRES = []


def fire(x, y, z, size=1.0, smoke=True):
    for k in range(9):
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.35 * size * random.uniform(0.6, 1.2), depth=1.6 * size * random.uniform(0.5, 1.3),
                                        location=(x + random.uniform(-0.8, 0.8) * size, y + random.uniform(-0.8, 0.8) * size, z + 0.6 * size))
        f = bpy.context.object
        f.rotation_euler = (random.uniform(-0.25, 0.25), random.uniform(-0.25, 0.25), 0)
        f.data.materials.append(FLAME)
        f.visible_shadow = False
    L_ = bpy.data.lights.new("FireLight", "POINT")
    L_.energy = 2600 * size
    L_.color = (1.0, 0.45, 0.16)
    L_.shadow_soft_size = 1.0
    link_obj("FireLight", L_).location = (x, y, z + 1.6 * size)
    FIRES.append((x, y, z, size, smoke))


# the high street climbs north from the gate; houses either side, cross lanes; burned and gutted
HOUSES = []
yy = WALL_Y + 6.0
k = 0
while yy < CATH.y - 18:
    for side in (-1, 1):
        L = random.uniform(7.0, 10.0)
        cx = side * (7.5 + random.uniform(0, 1.2))
        ruin = random.uniform(0.3, 0.9)
        roof = 0.6 if random.random() < 0.3 else 0.0
        st = 3 if random.random() < 0.3 else 2
        h = 3.0 + 2.9 * (st - 1) + 1.0
        o, g = house(cx, yy + random.uniform(-0.5, 0.5), math.pi / 2 * (-side) , L=L, W=random.uniform(6, 7.5), h=h, gable=random.uniform(2.6, 3.6),
                     ruin=ruin, roof=roof, seed=100 + k, storeys=st)
        HOUSES.append((cx, yy, g, h, ruin))
        k += 1
    yy += random.uniform(9.5, 11.5)
# back lanes: more shells east and west, coarser, for the skyline over the wall
for k in range(46):
    cx = random.choice([-1, 1]) * random.uniform(18, 70)
    cy = random.uniform(WALL_Y + 8, 135)
    if abs(cx - CATH.x) < 22 and abs(cy - CATH.y) < 22:
        continue
    if 14 < cx < 42 and cy < 80:
        continue  # keep the breach view open
    st = random.choice([2, 2, 3])
    house(cx, cy, random.choice([0, math.pi / 2]) + random.uniform(-0.1, 0.1), L=random.uniform(7, 11), W=random.uniform(6, 8),
          h=3.0 + 2.9 * (st - 1) + 1.0, gable=3.0, ruin=random.uniform(0.2, 0.9), roof=0.6 if random.random() < 0.35 else 0.0, seed=300 + k, storeys=st)


# merchant tower houses inside the walls (Lynch's Castle, Galway; Rothe House, Kilkenny)
def tower_house(x, y, w, d, h, ruin=0.0, seed=0):
    random.seed(seed)
    bm = bmesh.new()
    corners = [Vector((x - w / 2, y - d / 2, 0)), Vector((x + w / 2, y - d / 2, 0)), Vector((x + w / 2, y + d / 2, 0)), Vector((x - w / 2, y + d / 2, 0))]
    g = min(H(c.x, c.y) for c in corners) - 0.5
    for wi in range(4):
        p0, p1 = corners[wi], corners[(wi + 1) % 4]
        Lw = (p1 - p0).length
        ops = [(Lw * 0.45, Lw * 0.45 + 0.35, z, z + 1.0) for z in (3.5, 7.0, 10.5, 14.0) if z < h - 2]
        ops += [(Lw * 0.2, Lw * 0.2 + 0.9, h - 5.6, h - 4.2)]
        hf = lambda u, Lw: (h + (1.1 if int(u / 1.1) % 2 == 0 else 0.0)) - ruin * max(0, nz(u, wi, 0.4, seed)) * h * 0.6
        inset = (p1 - p0).normalized() * 0.4
        strip_wall(bm, p0 - inset, p1 + inset, 0.9, g, hf, ops, du=0.55)
    me = bpy.data.meshes.new("TowerHouse")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(TOWNSTONE)
    o = link_obj("TowerHouse", me)
    lumpy(o, 0.06, 1)
    return o


tower_house(-14.5, 62.0, 8.0, 7.0, 18.0, ruin=0.0, seed=7)
tower_house(16.0, 78.0, 7.5, 7.0, 16.0, ruin=0.4, seed=8)
tower_house(-38.0, 88.0, 8.0, 7.5, 17.0, ruin=0.2, seed=9)
tower_house(44.0, 58.0, 7.0, 7.0, 15.0, ruin=0.6, seed=10)

# fires: some houses still burn (orange only for fire)
for (cx, cy, g, h, ruin), on in zip(HOUSES, [1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0]):
    if on:
        fire(cx * 0.95, cy, g + 0.8, size=random.uniform(1.0, 1.6))
fire(26.0, 50.0, H(26, 50) + 0.5, 1.8)   # behind the breach
# the cart's load, burned down to embers where it fell: charred sticks, glowing ash, a low warm light
EMBER = glow_mat("Ember", (1.0, 0.32, 0.06, 1), 2.2, base=(0.02, 0.015, 0.01, 1))
for k in range(26):
    a = random.uniform(0, 6.28)
    r_ = random.uniform(0, 0.6)
    p0 = Vector((-2.5 + math.cos(a) * r_, 8.6 + math.sin(a) * r_, 0))
    p0.z = H(p0.x, p0.y) + 0.04
    d_ = Vector((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(0, 0.3))).normalized() * random.uniform(0.3, 0.8)
    tube("Embers", [p0, p0 + d_], random.uniform(0.02, 0.045), EMBER if k % 3 == 0 else CHAR, segs=6, taper=0.4)
el_ = bpy.data.lights.new("EmberLight", "POINT")
el_.energy = 180
el_.color = (1.0, 0.4, 0.12)
el_.shadow_soft_size = 0.6
link_obj("EmberLight", el_).location = (-2.5, 8.6, H(-2.5, 8.6) + 0.5)
fire(-24.0, 70.0, H(-24, 70) + 5.0, 1.4)
fire(52.0, 92.0, H(52, 92) + 3.0, 2.2)

# ================================================================ the cathedral (St Canice's, Kilkenny; Kilmallock collegiate church): roofless nave, crossing tower, round tower
cx, cy = CATH.x, CATH.y
cg = H(cx, cy) - 0.6
bm = bmesh.new()
NL, NW, NH = 36.0, 13.0, 14.0
corners = [Vector((cx - NW / 2, cy - NL / 2, 0)), Vector((cx + NW / 2, cy - NL / 2, 0)), Vector((cx + NW / 2, cy + NL / 2, 0)), Vector((cx - NW / 2, cy + NL / 2, 0))]
for wi in range(4):
    p0, p1 = corners[wi], corners[(wi + 1) % 4]
    Lw = (p1 - p0).length
    if wi == 0:  # west front: tall triple lancet and a door
        ops = [(Lw / 2 - 1.2, Lw / 2 + 1.2, 0, 4.5)] + [(Lw / 2 + o_ - 0.5, Lw / 2 + o_ + 0.5, 6.0, 13.0 + (1.6 if o_ == 0 else 0)) for o_ in (-2.0, 0.0, 2.0)]
        hf = lambda u, Lw: NH + 7.0 * (1 - abs(2 * u / Lw - 1)) - 3.5 * max(0, nz(u, 0, 0.3, 4.0))
    elif wi == 2:
        ops = [(Lw / 2 + o_ - 0.5, Lw / 2 + o_ + 0.5, 4.0, 12.5) for o_ in (-2.6, -1.0, 1.0, 2.6)]
        hf = lambda u, Lw: NH + 7.0 * (1 - abs(2 * u / Lw - 1))
    else:  # side walls: rows of lancets between buttresses, gnawed tops
        ops = [(u0, u0 + 1.0, 4.0, 11.0) for u0 in [2.5 + k * 4.0 for k in range(8)]]
        hf = lambda u, Lw: NH - 4.0 * max(0, nz(u, wi, 0.18, 2.0)) - 1.0 * max(0, nz(u, wi, 0.9, 3.0))
    strip_wall(bm, p0, p1, 1.2, cg, hf, ops, du=0.5)
    if wi in (1, 3):  # buttresses
        for k in range(9):
            q = p0.lerp(p1, (0.6 + k * 4.0) / Lw)
            out = Vector((1 if wi == 1 else -1, 0, 0))
            add_box(bm, Vector((q.x + out.x * 0.9, q.y, cg + 4.5)), (1.4, 1.1, 9.0))
            add_box(bm, Vector((q.x + out.x * 0.6, q.y, cg + 10.5)), (0.8, 1.0, 3.0))
me = bpy.data.meshes.new("Cathedral")
bm.to_mesh(me)
bm.free()
me.materials.append(CATHSTONE)
cath = link_obj("Cathedral", me)
lumpy(cath, 0.07, 1)
# crossing tower, rising from the east end of the nave
bm = bmesh.new()
tx, ty = cx, cy + NL / 2 - 5.0
corners = [Vector((tx - 5, ty - 5, 0)), Vector((tx + 5, ty - 5, 0)), Vector((tx + 5, ty + 5, 0)), Vector((tx - 5, ty + 5, 0))]
for wi in range(4):
    p0, p1 = corners[wi], corners[(wi + 1) % 4]
    ops = [(3.0, 4.4, 22.0, 26.5), (5.6, 7.0, 22.0, 26.5), (4.5, 5.5, 15.0, 17.5)]
    hf = lambda u, Lw, wi=wi: 31.0 + (1.2 if int(u / 1.25) % 2 == 0 else 0.0) - (5.5 * max(0, nz(u, 7, 0.4, 1.0)) if wi == 1 else 0.0)
    strip_wall(bm, p0, p1, 1.4, cg, hf, ops, du=0.5)
me = bpy.data.meshes.new("CrossingTower")
bm.to_mesh(me)
bm.free()
me.materials.append(CATHSTONE)
ct = link_obj("CrossingTower", me)
lumpy(ct, 0.07, 1)
# round tower beside the south door
rx_, ry_ = cx + NW / 2 + 7.0, cy - 6.0
rt, rtop = drum_tower("RoundTower", rx_, ry_, 2.4, 29.0, CATHSTONE, merlons=False)
for o in list(COL.objects)[-12:]:
    if o.name.startswith("Merlon") and (Vector(o.location[:2]) - Vector((rx_, ry_))).length < 3:
        bpy.data.objects.remove(o)
bpy.ops.mesh.primitive_cone_add(vertices=40, radius1=2.75, depth=4.2, location=(rx_, ry_, rtop + 2.1))
cap = bpy.context.object
cap.data.materials.append(SLATE)
lumpy(cap, 0.04, 1)
for z in (12.0, 26.0):  # the tower's openings
    for a in (0.0, 1.57, 3.14, 4.71) if z > 20 else (-1.2,):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(rx_ + 2.5 * math.cos(a), ry_ + 2.5 * math.sin(a), H(rx_, ry_) + z))
        w_ = bpy.context.object
        w_.scale = (0.5, 0.25, 1.3)
        w_.rotation_euler = (0, 0, a + 1.57)
        w_.data.materials.append(CHAR)
# graveyard: leaning slabs and a high cross by the cathedral
for k in range(40):
    x = cx + random.uniform(8, 22) * random.choice([-1, 1])
    y = cy + random.uniform(-20, 10)
    o = link_obj("Grave", BLOCK_MESHES[k % 4])
    o.scale = (0.9, 0.25, 2.4)
    o.location = (x, y, H(x, y) + 0.4)
    o.rotation_euler = (random.uniform(-0.25, 0.25), random.uniform(-0.15, 0.15), random.uniform(-0.2, 0.2))

# ================================================================ the star-glass: where the star struck, shards grown up through the town
SHARDS = []
for k in range(5):  # irregular crystals: convex hulls of points strung along a leaning axis
    random.seed(700 + k)
    bm = bmesh.new()
    for i in range(26):
        t = random.uniform(0, 1) ** 0.8
        r = (1 - t) ** 0.7 * random.uniform(0.6, 1.0)
        a = random.uniform(0, 6.28)
        bm.verts.new((r * math.cos(a), r * math.sin(a) * random.uniform(0.6, 1.0), t))
    bm.verts.new((random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), 1.02))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    me = bpy.data.meshes.new(f"Shard{k}")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(STARGLASS)
    SHARDS.append(me)
SHARD = SHARDS[0]

for k in range(26):
    a = random.uniform(0, 2 * math.pi)
    r = abs(random.gauss(0, 1)) * 9
    x, y = STAR.x + math.cos(a) * r, STAR.y + math.sin(a) * r * 0.8
    o = link_obj("StarShard", random.choice(SHARDS))
    s = random.uniform(2.0, 4.2) * (1.6 - r / 25)
    o.scale = (s * 1.7, s * 1.5, s * random.uniform(5, 10) * (1.3 - r / 30))
    lean = 0.25 + r / 25
    o.rotation_euler = (math.sin(a) * lean * -1 + random.uniform(-0.15, 0.15), math.cos(a) * lean + random.uniform(-0.15, 0.15), random.uniform(0, 6.28))
    o.location = (x, y, H(x, y) - 1.0)
SL = bpy.data.lights.new("StarLight", "POINT")
SL.energy = 9e5
SL.color = (0.72, 0.83, 1.0)
SL.shadow_soft_size = 6.0
link_obj("StarLight", SL).location = (STAR.x - 4, STAR.y - 16, H(STAR.x, STAR.y) + 3)
# star-glass splinters strewn up the road: the white glint the Gutter Rats carry
for k in range(14):
    x = random.uniform(-3, 5)
    y = random.uniform(0, 30)
    o = link_obj("StarChip", SHARD)
    s = random.uniform(0.012, 0.035)
    o.scale = (s, s, s * random.uniform(3, 6))
    o.rotation_euler = (random.uniform(0.6, 1.6), 0, random.uniform(0, 6.28))
    o.location = (x, y, H(x, y) + 0.01)
    o.data = SHARD
    o.material_slots[0].link = "OBJECT"
    o.material_slots[0].material = STARCHIP

# ================================================================ the road: what the people who fled left behind
def wheel(name, r=0.62, spokes=10):
    e = bpy.data.objects.new(name, None)
    COL.objects.link(e)
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.055, major_segments=40, minor_segments=8)
    t = bpy.context.object
    t.data.materials.append(OAK)
    t.parent = e
    bpy.ops.mesh.primitive_torus_add(major_radius=r + 0.04, minor_radius=0.025, major_segments=40, minor_segments=6)
    t2 = bpy.context.object
    t2.data.materials.append(RUST)
    t2.parent = e
    for k in range(spokes):
        a = k / spokes * 2 * math.pi
        if k == 3:
            continue  # one spoke gone
        s = tube("Spoke", [Vector((0, 0, 0)) + Vector((math.cos(a), math.sin(a), 0)) * 0.1, Vector((math.cos(a), math.sin(a), 0)) * r], 0.025, OAK, segs=6, taper=0.3)
        s.parent = e
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.12, depth=0.3)
    hb = bpy.context.object
    hb.data.materials.append(OAK)
    hb.parent = e
    return e


# overturned cart on the left verge
CART = Vector((-3.4, 6.5, 0))
cart = bpy.data.objects.new("Cart", None)
COL.objects.link(cart)
for k in range(7):
    p = sweep("CartBed", [Vector((0, k * 0.2, 0)), Vector((2.6, k * 0.2, 0))], 0.19, 0.05, Vector((0, 0, 1)), OAK if k % 3 else PINE, seed=k)
    p.parent = cart
for side in (0, 1):
    for k in range(3):
        p = sweep("CartSide", [Vector((0, side * 1.25, 0.05 + k * 0.2)), Vector((2.6, side * 1.25, 0.05 + k * 0.2))], 0.04, 0.16, Vector((0, 1, 0)), OAK, seed=20 + k)
        p.parent = cart
p = sweep("Shaft", [Vector((2.6, 0.2, 0)), Vector((5.2, 0.35, -0.1))], 0.09, 0.09, Vector((0, 0, 1)), OAK, seed=31)
p.parent = cart
p = sweep("Shaft", [Vector((2.6, 1.0, 0)), Vector((4.1, 0.95, 0.0))], 0.09, 0.09, Vector((0, 0, 1)), OAK, seed=32)  # snapped
p.parent = cart
w1 = wheel("WheelOn")
w1.parent = cart
w1.location = (1.0, -0.1, -0.35)
w1.rotation_euler = (math.pi / 2, 0, 0)
cart.location = (CART.x - 0.6, CART.y - 0.4, H(CART.x, CART.y) + 0.62)
cart.rotation_euler = (0.32, 0.18, 1.1)  # dropped on its axle where the wheel came off
w2 = wheel("WheelOff")  # the other wheel, flat in the road
w2.location = (-1.6, 8.9, H(-1.6, 8.9) + 0.07)
w2.rotation_euler = (0.05, 0.08, 0)
# spill: sacks, a burst cask, a crate, a madder cloak, pots
for (x, y) in ((-2.2, 5.4), (-2.6, 4.6), (-1.7, 6.1), (-3.0, 3.7)):
    sack("Sack", Vector((x, y, H(x, y) + 0.1)), (0.55, 0.38, 0.4))
barrel("Cask", Vector((-1.3, 4.8, H(-1.3, 4.8) + 0.3)), Euler((math.pi / 2, 0, 0.8)), burst=True)
barrel("Cask2", Vector((-4.6, 8.6, H(-4.6, 8.6) + 0.45)), Euler((0.05, 0, 0)))
crate("Crate", Vector((-4.9, 4.4, H(-4.9, 4.4) + 0.24)), Euler((0.0, 0.1, 0.5)), broken=True)
# grain spilled from a slit sack: a pale fan on the mud
for k in range(500):
    a = random.gauss(-0.6, 0.5)
    r = abs(random.gauss(0, 0.45))
    x, y = -2.0 + math.cos(a) * r, 5.0 + math.sin(a) * r
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.012, location=(x, y, H(x, y) + 0.01)) if k < 0 else None
GRAIN = simple_mat("Grain", (0.33, 0.27, 0.15, 1), 0.7)
gbm = bmesh.new()
for k in range(1400):
    a = random.gauss(-0.6, 0.6)
    r = abs(random.gauss(0, 0.5))
    x, y = -2.0 + math.cos(a) * r, 5.0 + math.sin(a) * r
    bmesh.ops.create_icosphere(gbm, subdivisions=1, radius=0.011, matrix=Matrix.Translation((x, y, H(x, y) + 0.008)) @ Matrix.Diagonal((1.0, 0.6, 0.5, 1)))
me = bpy.data.meshes.new("Grain")
gbm.to_mesh(me)
gbm.free()
me.materials.append(GRAIN)
link_obj("Grain", me)


def drape(name, x, y, w, d, material, seed, colliders, rot=0.0):
    o = cloth_grid(name, w, d, 0.05, Vector((x, y, H(x, y) + 0.9)), rot=rot,
                   tear=lambda u, v: nz(u, v, 2.5, seed) > 0.42 and (u < 0.25 or v < 0.2 or u > w - 0.3))
    o.data.materials.append(material)
    simulate(o, 45, 0.2, 12, 0.3, colliders)
    so = o.modifiers.new("Solid", "SOLIDIFY")
    so.thickness = 0.006
    return o


cart_parts = [c for c in cart.children_recursive if c.type == "MESH" and c.name.startswith(("CartBed", "CartSide"))]
SACKS = [o for o in COL.objects if o.name.startswith("Sack")]
drape("MadderCloak", -2.9, 5.2, 1.4, 1.1, MADDER, 3, SACKS[:3])
drape("WoadShawl", 1.3, 11.5, 0.9, 0.7, WOAD, 5, [])
# a torn banner of the Black Queen trodden into the road, its pole snapped
drape("FallenBanner", 1.4, 2.2, 1.1, 2.2, BANNER, 9, [], rot=0.3)
tube("FallenPole", [Vector((0.4, 1.6, H(0.4, 1.6) + 0.04)), Vector((2.9, 2.9, H(2.9, 2.9) + 0.05))], 0.035, OAK, segs=6, taper=0.0)
# a bundle of firewood, a spear with its head rusted, a bucket on its side
fb = bpy.data.objects.new("Faggots", None)
COL.objects.link(fb)
for k in range(22):
    a = random.uniform(0, 6.28)
    r_ = random.uniform(0, 0.16)
    tube("Stick", [Vector((-0.6, math.cos(a) * r_, math.sin(a) * r_ + 0.18)), Vector((0.6 + random.uniform(-0.1, 0.2), math.cos(a) * r_ * 1.1, math.sin(a) * r_ * 1.1 + 0.18))],
         random.uniform(0.012, 0.025), DRIFT if k % 3 else OAK, segs=5, taper=0.3).parent = fb
for u in (-0.3, 0.3):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.2, minor_radius=0.015, location=(u, 0, 0.18), rotation=(0, math.pi / 2, 0))
    bpy.context.object.data.materials.append(ROPE)
    bpy.context.object.parent = fb
fb.location = (-1.6, 1.4, H(-1.6, 1.4) - 0.03)
fb.rotation_euler = (0, 0, 0.9)
tube("Spear", [Vector((3.6, 4.5, H(3.6, 4.5) + 0.03)), Vector((1.7, 7.2, H(1.7, 7.2) + 0.04))], 0.02, OAK, segs=6, taper=0.0)
bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.035, depth=0.32, location=(1.6, 7.36, H(1.7, 7.2) + 0.05), rotation=(math.pi / 2, 0, 0.62 + math.pi))
bpy.context.object.data.materials.append(RUST)
bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.17, depth=0.32, location=(-0.9, 3.4, H(-0.9, 3.4) + 0.16), rotation=(math.pi / 2, 0, 2.0))
bk_ = bpy.context.object
bk_.data.materials.append(OAK)
so_ = bk_.modifiers.new("S", "SOLIDIFY")
so_.thickness = 0.015


# two shrouded dead on a door laid as a bier, bound with rope: the people who did not get out
def shroud(x, y, ang, L=1.75, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=0.5)
    for v in bm.verts:
        p = v.co
        t = p.x + 0.5
        w = 0.42 * (1 - 0.35 * smooth(0.55, 0.95, t)) * (1 + 0.25 * math.exp(-((t - 0.88) / 0.06) ** 2) * 0)
        v.co = Vector((p.x * L, p.y * 2 * w * (1.0 if t < 0.85 else 0.75), max(-0.12, p.z * 0.5) + 0.02 * nz(p.x * 9, p.y * 9, 1.0, seed)))
        if t > 0.86:
            v.co.z *= 1.25
    me = bpy.data.meshes.new("Shroud")
    bm.to_mesh(me)
    bm.free()
    for pp in me.polygons:
        pp.use_smooth = True
    me.materials.append(LINEN)
    o = link_obj("Shroud", me)
    o.location = (x, y, H(x, y) + 0.24)
    o.rotation_euler = (0, 0, ang)
    for k, u in enumerate((-0.6, -0.15, 0.25, 0.62)):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.25, minor_radius=0.014, major_segments=24, minor_segments=5,
                                         location=(x + math.cos(ang) * u * L * 0.6, y + math.sin(ang) * u * L * 0.6, H(x, y) + 0.24), rotation=(0, math.pi / 2, ang))
        r_ = bpy.context.object
        r_.scale = (0.55, 1, 1)
        r_.data.materials.append(ROPE)
    return o


bier = bpy.data.objects.new("Bier", None)
COL.objects.link(bier)
for k in range(5):
    p = sweep("BierPlank", [Vector((0, k * 0.22, 0)), Vector((2.1, k * 0.22, 0))], 0.21, 0.05, Vector((0, 0, 1)), OAK, seed=40 + k)
    p.parent = bier
bier.location = (3.0, 14.0, H(3.0, 14.0) + 0.04)
bier.rotation_euler = (0, 0, 1.25)
shroud(3.05, 14.6, 1.25 + math.pi / 2 - 1.57 + 1.57, seed=1)
shroud(2.55, 15.1, 1.3, L=1.2, seed=2)  # a child

# pilgrim's staff and scrip, an iron lantern dropped and out
tube("Staff", [Vector((1.6, 3.2, H(1.6, 3.2) + 0.03)), Vector((0.2, 4.6, H(0.2, 4.6) + 0.04))], 0.022, DRIFT, segs=8, taper=0.1)
bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.09, depth=0.22, location=(2.3, 3.0, H(2.3, 3.0) + 0.06), rotation=(1.4, 0, 0.6))
lan = bpy.context.object
lan.data.materials.append(IRON)
sack("Scrip", Vector((1.9, 2.4, H(1.9, 2.4) + 0.06)), (0.3, 0.22, 0.2))

# wayside high cross, leaning, its ring cracked (Moone, Ahenny: described, not copied)
HX, HY = -6.2, 18.0
hc = bpy.data.objects.new("HighCross", None)
COL.objects.link(hc)
for (c, s) in (((0, 0, 0.5), (1.3, 0.8, 1.0)), ((0, 0, 2.3), (0.55, 0.32, 2.8)), ((0, 0, 3.9), (2.0, 0.3, 0.5)), ((0, 0, 4.8), (0.5, 0.3, 1.4))):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c)
    q = bpy.context.object
    q.scale = s
    q.data.materials.append(ASHLAR)
    lumpy(q, 0.025, 3)
    q.parent = hc
bpy.ops.mesh.primitive_torus_add(major_radius=0.82, minor_radius=0.13, major_segments=36, minor_segments=8, location=(0, 0, 3.9), rotation=(math.pi / 2, 0, 0))
q = bpy.context.object
q.data.materials.append(ASHLAR)
q.parent = hc
hc.location = (HX, HY, H(HX, HY) - 0.2)
hc.rotation_euler = (0.08, -0.12, 0.35)

# gibbet with an iron cage, a crow on the arm
GBX, GBY = 6.8, 22.5
gp = tube("GibbetPost", [Vector((GBX, GBY, H(GBX, GBY) - 0.3)), Vector((GBX + 0.05, GBY, H(GBX, GBY) + 5.2))], 0.13, TARRED, segs=8, taper=0.05, rough=0.05)
tube("GibbetArm", [Vector((GBX, GBY, H(GBX, GBY) + 5.0)), Vector((GBX - 1.6, GBY - 0.2, H(GBX, GBY) + 5.05))], 0.09, TARRED, segs=8, taper=0.05, rough=0.05)
tube("GibbetBrace", [Vector((GBX, GBY, H(GBX, GBY) + 4.0)), Vector((GBX - 0.9, GBY - 0.1, H(GBX, GBY) + 5.0))], 0.06, TARRED, segs=6, taper=0.0, rough=0.05)
cz = H(GBX, GBY) + 3.0
curve_obj("Chain", [Vector((GBX - 1.5, GBY - 0.2, H(GBX, GBY) + 5.0)), Vector((GBX - 1.5, GBY - 0.2, cz + 1.0))], 0.02, RUST)
for k in range(10):
    a = k / 10 * 2 * math.pi
    curve_obj("CageBar", [Vector((GBX - 1.5 + 0.3 * math.cos(a) * f, GBY - 0.2 + 0.3 * math.sin(a) * f, cz + zz)) for f, zz in ((0.2, 1.0), (1, 0.75), (1, -0.6), (0.3, -0.85))], 0.012, RUST)
for zz in (0.75, 0.1, -0.6):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.3, minor_radius=0.014, major_segments=24, minor_segments=5, location=(GBX - 1.5, GBY - 0.2, cz + zz))
    bpy.context.object.data.materials.append(RUST)
# bones in the cage
for k in range(5):
    tube("Bone", [Vector((GBX - 1.5 + random.uniform(-0.15, 0.15), GBY - 0.2 + random.uniform(-0.15, 0.15), cz - 0.55 + random.uniform(0, 0.4))) + Vector((0.15 * math.cos(k), 0.15 * math.sin(k), 0.1 * k / 5)) * s_ for s_ in (-1, 1)], 0.018, BONE, segs=6, taper=0.0)


# crows: on the merlons, the cross, the gibbet; a few circling the smoke
def crow(x, y, z, ang, flying=False, s=1.0):
    e = bpy.data.objects.new("Crow", None)
    COL.objects.link(e)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.12, location=(0, 0, 0.12))
    bd = bpy.context.object
    bd.scale = (1.7, 0.85, 0.9)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.065, location=(0.21, 0, 0.21))
    hd = bpy.context.object
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.022, depth=0.09, location=(0.3, 0, 0.2), rotation=(0, math.pi / 2, 0))
    bk = bpy.context.object
    bpy.ops.mesh.primitive_cube_add(size=1, location=(-0.26, 0, 0.12))
    tl = bpy.context.object
    tl.scale = (0.2, 0.09, 0.02)
    tl.rotation_euler = (0, -0.25 if not flying else 0, 0)
    parts = [bd, hd, bk, tl]
    if flying:
        for side in (-1, 1):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(0, side * 0.28, 0.14))
            wg = bpy.context.object
            wg.scale = (0.17, 0.45, 0.01)
            wg.rotation_euler = (side * random.uniform(-0.4, 0.3), 0, 0)
            parts.append(wg)
    for p in parts:
        p.data.materials.append(CROW)
        p.parent = e
    e.location, e.rotation_euler, e.scale = (x, y, z), (0, 0, ang), (s, s, s)
    return e


for k in range(26):  # on the wall top near the gate
    x = random.uniform(-40, 40)
    if abs(x - 19) < 7 or abs(x) < 6:
        continue
    yc = wall_y(x)
    crow(x, yc - 0.9, min(H(x, yc - 1.2), H(x, yc), H(x, yc + 1.2)) + top_h(x) + random.choice([0.0, 1.15]), random.uniform(0, 6.28))
crow(GBX - 1.0, GBY - 0.15, H(GBX, GBY) + 5.12, 2.6)
crow(GBX - 1.5, GBY - 0.2, cz + 1.0, 0.5)
crow(HX + 0.3, HY, H(HX, HY) + 5.5, 1.0)
for k in range(5):
    crow(-1.0 + random.uniform(-1.5, 1.5), 3.0 + random.uniform(0, 8), 0.0, random.uniform(0, 6.28), s=1.0).location.z = H(0, 5) + 0.02
for k in range(9):
    a = random.uniform(0, 6.28)
    crow(STAR.x * 0.3 + math.cos(a) * random.uniform(8, 30), 70 + math.sin(a) * 20, random.uniform(22, 45), a + 1.6, flying=True, s=1.6)


# banners of the Black Queen hung from the gate, rotted and torn
def banner(x, y, z, w, hgt, seed):
    bm = bmesh.new()
    nx_, ny_ = 12, 40
    uvl = bm.loops.layers.uv.new()
    vs = {}
    for j in range(ny_ + 1):
        for i in range(nx_ + 1):
            u, v = i / nx_, j / ny_
            fold = 0.08 * math.sin(u * 14 + seed) * v + 0.03 * nz(u * 4, v * 6, 1.0, seed)
            vs[(i, j)] = bm.verts.new((x + (u - 0.5) * w * (1 - 0.15 * v), y - fold - 0.1 * v * v, z - v * hgt))
    for j in range(ny_):
        for i in range(nx_):
            u, v = (i + 0.5) / nx_, (j + 0.5) / ny_
            if v > 0.55 and nz(u * 5, v * 3, 1.0, seed) + (v - 0.55) * 2.5 > 0.55:
                continue
            f = bm.faces.new((vs[(i, j)], vs[(i + 1, j)], vs[(i + 1, j + 1)], vs[(i, j + 1)]))
            for lp, (a, b_) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (a / nx_, b_ / ny_)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    me = bpy.data.meshes.new("Banner")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(BANNER)
    o = link_obj("Banner", me)
    so = o.modifiers.new("S", "SOLIDIFY")
    so.thickness = 0.01
    tube("BannerPole", [Vector((x - w / 2 - 0.2, y + 0.3, z + 0.05)), Vector((x + w / 2 + 0.2, y - 0.05, z + 0.05))], 0.04, OAK, segs=6, taper=0.0)
    return o


banner(-2.6, GY - 2.75, gz + 13.6, 1.5, 6.5, 1.0)
banner(2.6, GY - 2.75, gz + 13.2, 1.5, 4.0, 4.0)
banner(-4.9, GY - 2.6 - 3.95, ttop - 0.4, 1.2, 5.5, 7.0)

# ================================================================ vegetation: grass, rushes, nettles and docks, dead bracken, ivy curtains on the wall
m, n, l = mat("Grass")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeParticleInfo")
rr_ = n.new("ShaderNodeValToRGB")
rr_.color_ramp.elements[0].color = (0.05, 0.11, 0.025, 1)
rr_.color_ramp.elements[1].color = (0.32, 0.25, 0.13, 1)
e = rr_.color_ramp.elements.new(0.55)
e.color = (0.08, 0.11, 0.03, 1)
l.new(pi_.outputs["Random"], rr_.inputs[0])
l.new(rr_.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.6
GRASS = m
kit.GRASS = GRASS
m, n, l = mat("Bracken")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeParticleInfo")
rr_ = n.new("ShaderNodeValToRGB")
rr_.color_ramp.elements[0].color = (0.13, 0.06, 0.03, 1)
rr_.color_ramp.elements[1].color = (0.27, 0.15, 0.075, 1)
l.new(pi_.outputs["Random"], rr_.inputs[0])
l.new(rr_.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.75
BRACKEN = m
LEAF = simple_mat("DockLeaf", (0.03, 0.06, 0.018, 1), 0.5, var=0.5, bscale=8)
IVY = simple_mat("Ivy", (0.014, 0.03, 0.011, 1), 0.8, var=0.6, bscale=6)
IVY.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.2


def leaf_clump(name, nleaves, lmin, lmax, material, seed, droop=0.4, width=0.35, upright=0.9):
    random.seed(seed)
    bm = bmesh.new()
    for k in range(nleaves):
        a = random.uniform(0, 6.28)
        L = random.uniform(lmin, lmax)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        prev = None
        for s in range(6):
            t = s / 5
            p = d * L * t * 0.7 + Vector((0, 0, L * upright * (t - droop * t * t)))
            w = width * L * math.sin(math.pi * min(1, t * 1.1)) * 0.5 + 0.002
            v1, v2 = bm.verts.new(p + side * w), bm.verts.new(p - side * w)
            if prev:
                bm.faces.new((prev[0], prev[1], v2, v1))
            prev = (v1, v2)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(material)
    o = link_obj(name, me)
    return o


def frond(name, seed):
    random.seed(seed)
    bm = bmesh.new()
    for k in range(5):
        a = random.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0))
        L = random.uniform(0.5, 0.9)
        for s in range(10):
            t = s / 9
            p = d * L * t * 0.8 + Vector((0, 0, L * (0.8 * t - 0.6 * t * t)))
            pl = 0.12 * (1 - t) + 0.02
            for sg in (-1, 1):
                q = p + side * sg * pl
                f = [bm.verts.new(p), bm.verts.new(q + Vector((0, 0, -0.03))), bm.verts.new(p + d * 0.04)]
                bm.faces.new(f)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(BRACKEN)
    return link_obj(name, me)


clumps = [grass_clump(f"Tuft{k}", 24, 0.15, 0.5, 0.08, k) for k in range(6)]
clumps += [grass_clump(f"Rush{k}", 30, 0.5, 0.95, 0.05, 50 + k) for k in range(2)]
docks = [leaf_clump(f"Dock{k}", 9, 0.25, 0.45, LEAF, 70 + k, droop=0.5, width=0.45) for k in range(2)]
nettles = [leaf_clump(f"Nettle{k}", 26, 0.35, 0.75, LEAF, 80 + k, droop=0.1, width=0.12, upright=1.1) for k in range(2)]
brs = [frond(f"Bracken{k}", 90 + k) for k in range(3)]


def particle_field(name, instances, weights_fn, count, area, res, size=1.0, size_rand=0.5):
    gcol = bpy.data.collections.new(name + "Col")
    COL.children.link(gcol)
    for c_ in instances:
        if c_.name in COL.objects:
            COL.objects.unlink(c_)
        gcol.objects.link(c_)
        c_.location = (0, 0, 0)
        c_.hide_render = False
    x0, x1, y0, y1 = area
    nx_, ny_ = int((x1 - x0) / res), int((y1 - y0) / res)
    dv, df, dw = [], [], []
    for j in range(ny_ + 1):
        y = y0 + (y1 - y0) * j / ny_
        for i in range(nx_ + 1):
            x = x0 + (x1 - x0) * i / nx_
            z = H(x, y) if not in_patch(x, y, 0.6) else pz_at(x, y)
            dv.append((x, y, z))
            dw.append(max(0.0, min(1.0, weights_fn(x, y))))
    for j in range(ny_):
        for i in range(nx_):
            a = j * (nx_ + 1) + i
            df.append((a, a + 1, a + nx_ + 2, a + nx_ + 1))
    em = mesh_obj(name + "Emitter", dv, df)
    vg = em.vertex_groups.new(name="dens")
    for i, w in enumerate(dw):
        vg.add([i], w, "REPLACE")
    em.modifiers.new(name, "PARTICLE_SYSTEM")
    ps = em.particle_systems[0]
    st = ps.settings
    st.type = "HAIR"
    st.count = count
    st.hair_length = 1.0
    st.render_type = "COLLECTION"
    st.instance_collection = gcol
    st.use_collection_pick_random = True
    st.particle_size = size
    st.size_random = size_rand
    st.use_rotations = True
    st.rotation_mode = "OB_Z"
    st.phase_factor_random = 2.0
    st.use_emit_random = True
    ps.vertex_group_density = "dens"
    em.show_instancer_for_render = False
    bpy.context.view_layer.layer_collection.children[gcol.name].exclude = True
    return em


PATCH_GRID = {}


def pz_at(x, y):
    i = int(round((x - PATCH[0]) / ST))
    j = int(round((y - PATCH[2]) / ST))
    i = max(0, min(PNX, i))
    j = max(0, min(PNY, j))
    return pv[j * (PNX + 1) + i][2]


def verge(x, y):
    if y < 36:
        d = abs(x - road_x(y))
        w = smooth(2.4, 3.6, d)
        w *= 1 - 0.85 * (1 - smooth(1.5, 3.0, math.hypot(x - CART.x, y - CART.y)))
    else:
        w = 0.35 * smooth(3.5, 6.0, abs(x))  # grass coming up through the town
    dy = abs(y - (wall_y(x) - 7.0))
    w *= 1 - 0.9 * (1 - smooth(2.2, 3.0, dy))  # none in the ditch water
    w *= 1 - (1 - smooth(1.6, 2.6, abs(y - wall_y(x))))  # none inside the wall
    w *= 1 - 0.8 * mound(x, y)
    return w * smooth(-0.4, 0.2, fbm(x, y, 0.2, 30.0) + 0.35)


GRASS_N = int(os.environ.get("GRASS", "520000"))
particle_field("Grass", clumps, verge, GRASS_N, (-60, 60, -12, 130), 0.5, size=1.0)
particle_field("Weeds", docks + nettles, lambda x, y: verge(x, y) * smooth(0.2, 0.5, nz(x, y, 0.15, 61.0)), GRASS_N // 14, (-40, 40, -12, 60), 0.5, size=1.0, size_rand=0.6)
particle_field("Bracken", brs, lambda x, y: verge(x, y) * smooth(0.2, 0.45, nz(x, y, 0.22, 71.0) + 0.3 * nz(x, y, 0.06, 72.0)), GRASS_N // 10, (-60, 60, -12, 60), 0.5, size=1.0, size_rand=0.5)

# ivy curtains hanging from the wall top and the gate towers
ivy_meshes = [leaf_clump(f"IvyC{k}", 60, 0.1, 0.18, IVY, 120 + k, droop=0.9, width=0.8, upright=0.2) for k in range(3)]
for o in ivy_meshes:
    o.location = (0, 0, -60)
for k in range(220):
    x = random.uniform(-70, 70)
    if abs(x - 19) < 9 or abs(x) < 3.2:
        continue
    yc = wall_y(x)
    tz = min(H(x, yc - 1.2), H(x, yc), H(x, yc + 1.2)) + top_h(x)
    drop = random.uniform(1.5, 6.5) * (1 if nz(x, 0, 0.12, 90.0) > -0.1 else 0.2)
    for s in range(int(drop / 0.35)):
        o = link_obj("Ivy", random.choice(ivy_meshes).data)
        o.location = (x + random.uniform(-0.6, 0.6) + 0.3 * math.sin(s * 0.7 + k), yc - 1.25 - 0.05 * s * 0.1 - s * 0.012, tz - s * 0.33)
        o.rotation_euler = (math.pi / 2 + random.uniform(-0.3, 0.3), random.uniform(-0.5, 0.5), random.uniform(-0.3, 0.3))
        o.scale = (1.6, 1.6, 1.6)
for (tx_, ty_) in ((GX0, GY - 2.6),):
    for s in range(30):
        a = -math.pi / 2 - 0.9 + random.uniform(-0.2, 0.2)
        o = link_obj("Ivy", random.choice(ivy_meshes).data)
        o.location = (tx_ + 3.55 * math.cos(a) + random.uniform(-0.3, 0.3), ty_ + 3.55 * math.sin(a), gz + 2 + s * 0.45)
        o.rotation_euler = (math.pi / 2, 0, a + math.pi / 2)
        o.scale = (1.8, 1.8, 1.8)

# ================================================================ sky, smoke, ash and mist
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
cl_.inputs["Roughness"].default_value = 0.6
cmp = wnn.new("ShaderNodeMapping")
cmp.inputs["Scale"].default_value = (1.0, 1.0, 4.0)
wll.new(gtc.outputs["Generated"], cmp.inputs[0])
wll.new(cmp.outputs[0], cl_.inputs["Vector"])
cramp = wnn.new("ShaderNodeValToRGB")
cramp.color_ramp.elements[0].color = (0.022, 0.027, 0.045, 1)
cramp.color_ramp.elements[1].color = (0.11, 0.125, 0.17, 1)
cramp.color_ramp.elements[0].position = 0.38
cramp.color_ramp.elements[1].position = 0.72
wll.new(cl_.outputs["Fac"], cramp.inputs[0])
hz = wnn.new("ShaderNodeMapRange")
hz.inputs[1].default_value = 0.5
hz.inputs[2].default_value = 0.8
hz.inputs[3].default_value = 1.7
hz.inputs[4].default_value = 0.45
wll.new(gsep.outputs["Z"], hz.inputs[0])
mul = wnn.new("ShaderNodeMix")
mul.data_type = "RGBA"
mul.blend_type = "MULTIPLY"
mul.inputs["Factor"].default_value = 1.0
wll.new(cramp.outputs[0], mul.inputs["A"])
cc = wnn.new("ShaderNodeCombineColor")
for k in range(3):
    wll.new(hz.outputs[0], cc.inputs[k])
wll.new(cc.outputs[0], mul.inputs["B"])
wll.new(mul.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 1.6


def smoke_column(x, y, z, r, hgt, density, color, lean=(0.25, 0.1), name="Smoke"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=r, depth=hgt, location=(x + lean[0] * hgt * 0.5, y + lean[1] * hgt * 0.5, z + hgt / 2))
    o = bpy.context.object
    o.rotation_euler = (-math.atan(lean[1]), math.atan(lean[0]), 0)
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    vp = n.new("ShaderNodeVolumePrincipled")
    vp.inputs["Color"].default_value = color
    tc = n.new("ShaderNodeTexCoord")
    tx = node(n, "ShaderNodeTexNoise", Scale=2.2, Detail=6.0, Roughness=0.6)
    l.new(tc.outputs["Object"], tx.inputs["Vector"])
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sp.inputs[0])
    rad = n.new("ShaderNodeVectorMath")
    rad.operation = "LENGTH"
    cxy = n.new("ShaderNodeCombineXYZ")
    l.new(sp.outputs["X"], cxy.inputs["X"])
    l.new(sp.outputs["Y"], cxy.inputs["Y"])
    l.new(cxy.outputs[0], rad.inputs[0])
    widen = node(n, "ShaderNodeMapRange", **{"From Min": -1.0, "From Max": 1.0, "To Min": 0.45, "To Max": 1.0})
    l.new(sp.outputs["Z"], widen.inputs[0])
    rr2 = node(n, "ShaderNodeMath")
    rr2.operation = "DIVIDE"
    l.new(rad.outputs["Value"], rr2.inputs[0])
    l.new(widen.outputs[0], rr2.inputs[1])
    edge = node(n, "ShaderNodeMapRange", **{"From Min": 1.0, "From Max": 0.4})
    l.new(rr2.outputs[0], edge.inputs[0])
    dd = node(n, "ShaderNodeMath")
    dd.operation = "MULTIPLY"
    l.new(edge.outputs[0], dd.inputs[0])
    tm = node(n, "ShaderNodeMapRange", **{"From Min": 0.4, "From Max": 0.75, "To Max": density})
    l.new(tx.outputs["Fac"], tm.inputs[0])
    l.new(tm.outputs[0], dd.inputs[1])
    l.new(dd.outputs[0], vp.inputs["Density"])
    l.new(vp.outputs[0], n["Material Output"].inputs["Volume"])
    o.data.materials.append(m)
    o.visible_shadow = False
    return o


for (x, y, z, size, smk) in [f_ for f_ in FIRES if f_[4]]:
    smoke_column(x, y, z + 1.5, 2.6 * size, 26, 0.3, (0.06, 0.056, 0.052, 1), lean=(0.12, 0.05))
# the great cold plume over the star-glass, lit from beneath
smoke_column(STAR.x, STAR.y, H(STAR.x, STAR.y) + 6, 14, 110, 0.06, (0.55, 0.6, 0.68, 1), lean=(0.3, 0.05), name="StarPlume")

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 120, 20))
fog = bpy.context.object
fog.scale = (420, 300, 44)
fm, fn2, fl2 = mat("Mist")
fn2.remove(fn2["Principled BSDF"])
fv = fn2.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.7, 0.74, 0.8, 1)
ft = fn2.new("ShaderNodeTexCoord")
fs = fn2.new("ShaderNodeSeparateXYZ")
fl2.new(ft.outputs["Object"], fs.inputs[0])
fzz = node(fn2, "ShaderNodeMapRange", **{"From Min": -0.5, "From Max": -0.25, "To Min": 0.0055, "To Max": 0.0015})
fl2.new(fs.outputs["Z"], fzz.inputs[0])
fl2.new(fzz.outputs[0], fv.inputs["Density"])
fl2.new(fv.outputs[0], fn2["Material Output"].inputs["Volume"])
fog.data.materials.append(fm)
fog.visible_shadow = False

sun = bpy.data.lights.new("Afterglow", "SUN")
sun.energy = 2.0
sun.angle = math.radians(20)
sun.color = (0.72, 0.78, 0.95)
link_obj("Afterglow", sun).rotation_euler = (math.radians(78), 0, math.radians(-58))

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "breach":
    bx_, by_ = 21.0, wall_y(21.0) - 24.0
    co.location = (bx_, by_, H(bx_, by_) + 1.65)
    target = Vector((14.0, 100.0, 13.0))
    cam.lens = 30
else:
    co.location = (0.9, -3.5, pz_at(0.9, -3.5) + 1.62)
    target = Vector((3.0, 40.0, 12.5))
    cam.lens = 24
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
cam.dof.use_dof = False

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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.9"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    print("built", len(bpy.data.objects), "objects")
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
