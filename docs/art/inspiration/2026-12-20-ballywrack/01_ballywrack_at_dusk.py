"""Ballywrack at dusk: the Act 1 wreckers' and wrack-gatherers' town on a sea inlet, its tower house with the
beacon lit, a clachan of roped-thatch cabins, dry-stone walls, lazy beds, turf ricks, currachs.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_ballywrack_at_dusk.py -- out.png 48
  RAIN=0.35 SAT=1.0 python tools/art/inspiration/blender/post.py out.png 01_ballywrack_at_dusk.jpg
Env: CAM=track|harbour, PCT=50 for half-size tests, GRASS=count.
"""
import math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Euler, noise

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "..", "..", "..", "..", "tools", "art", "inspiration", "blender", "scene_kit.py")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/bally/bally.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "track")
CACHE = os.environ.get("SIMCACHE", "/tmp/bally_cache")
os.makedirs(CACHE, exist_ok=True)
random.seed(1450)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection


# ================================================================ land: inlet to the north-west, the town on the slope, the tower on a knoll
TOWER = Vector((-6.0, 46.0, 0))


def inlet_dist(x, y):
    """Signed-ish distance into the inlet: the sea arm comes in from the north-west."""
    cx = -22.0 + 0.35 * (y - 30) + 4.0 * math.sin(y * 0.05)
    return x - cx  # negative = water side


def H(x, y):
    d = inlet_dist(x, y)
    h = 0.07 * d + 0.0012 * max(0.0, d) ** 2
    h = max(h, -3.0)
    h += 0.5 * fbm(x, y, 0.04, 1.0) + 0.12 * fbm(x, y, 0.3, 2.0) + 0.03 * nz(x, y, 2.0, 3.0)
    # the tower knoll, rocky, standing into the inlet
    k = math.hypot(x - TOWER.x, y - TOWER.y)
    h += 4.5 * (1 - smooth(4.0, 16.0, k))
    # lazy beds: spade ridges in the small fields east of the track
    if 6 < x < 30 and -6 < y < 26 and d > 4:
        h += 0.11 * math.sin((x * 0.2 + y * 0.98) * 2 * math.pi / 1.4) * smooth(6, 8, x) * smooth(30, 27, x)
    # the track: worn and slightly sunken
    t = abs(x - track_x(y))
    h -= 0.18 * (1 - smooth(0.9, 2.2, t))
    return h


def track_x(y):
    return 3.0 + 3.5 * math.sin(y * 0.045 + 0.6) - 0.12 * y


# security-ok: py-eval offline Blender art tool runs its own committed sibling source; never shipped, no outside input
exec(open(KIT).read())  # helpers and shared materials (needs H, sc, COL, CACHE)

verts, faces = [], []
NX, NY, X0, X1, Y0, Y1 = 420, 460, -60, 60, -14, 140
for j in range(NY + 1):
    y = Y0 + (Y1 - Y0) * (j / NY) ** 1.6
    for i in range(NX + 1):
        x = X0 + (X1 - X0) * i / NX
        verts.append((x, y, H(x, y)))
for j in range(NY):
    for i in range(NX):
        a = j * (NX + 1) + i
        faces.append((a, a + 1, a + NX + 2, a + NX + 1))
land = mesh_obj("Land", verts, faces)

# ground material: rough winter grass and heather, bare peaty mud on the track, wet stone and weed at the shore
m, n, l = mat("Ground")
b = n["Principled BSDF"]
geo = n.new("ShaderNodeNewGeometry")
sep = n.new("ShaderNodeSeparateXYZ")
l.new(geo.outputs["Position"], sep.inputs[0])
tc = n.new("ShaderNodeTexCoord")
att = n.new("ShaderNodeAttribute")
att.attribute_name = "track"
gn = node(n, "ShaderNodeTexNoise", Scale=0.6, Detail=8.0)
l.new(tc.outputs["Object"], gn.inputs["Vector"])
gramp = n.new("ShaderNodeValToRGB")
gramp.color_ramp.elements[0].color = (0.045, 0.085, 0.022, 1)  # dulled winter grass
gramp.color_ramp.elements[1].color = (0.2, 0.16, 0.09, 1)  # dead bracken and bent
e = gramp.color_ramp.elements.new(0.5)
e.color = (0.11, 0.09, 0.06, 1)  # heather, brown-purple-grey
l.new(gn.outputs["Fac"], gramp.inputs[0])
mud = n.new("ShaderNodeMix")
mud.data_type = "RGBA"
mud.inputs["B"].default_value = (0.045, 0.035, 0.025, 1)  # peaty mud
l.new(att.outputs["Fac"], mud.inputs["Factor"])
l.new(gramp.outputs[0], mud.inputs["A"])
shore = node(n, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": -0.2})
l.new(sep.outputs["Z"], shore.inputs[0])
shc = n.new("ShaderNodeMix")
shc.data_type = "RGBA"
shc.inputs["B"].default_value = (0.035, 0.032, 0.022, 1)  # wet weed-covered shore stones
l.new(shore.outputs[0], shc.inputs["Factor"])
l.new(mud.outputs["Result"], shc.inputs["A"])
l.new(shc.outputs["Result"], b.inputs["Base Color"])
# puddles in the track: mirror-flat where the noise dips
pn = node(n, "ShaderNodeTexNoise", Scale=1.1, Detail=3.0)
l.new(tc.outputs["Object"], pn.inputs["Vector"])
pud = node(n, "ShaderNodeMapRange", **{"From Min": 0.44, "From Max": 0.4})
l.new(pn.outputs["Fac"], pud.inputs[0])
pmask = node(n, "ShaderNodeMath")
pmask.operation = "MULTIPLY"
l.new(pud.outputs[0], pmask.inputs[0])
l.new(att.outputs["Fac"], pmask.inputs[1])
wet = node(n, "ShaderNodeMath")
wet.operation = "MAXIMUM"
l.new(pmask.outputs[0], wet.inputs[0])
l.new(shore.outputs[0], wet.inputs[1])
rg = node(n, "ShaderNodeMapRange", **{"To Min": 0.95, "To Max": 0.03})
l.new(wet.outputs[0], rg.inputs[0])
l.new(rg.outputs[0], b.inputs["Roughness"])
gb = node(n, "ShaderNodeTexNoise", Scale=12.0, Detail=10.0)
l.new(tc.outputs["Object"], gb.inputs["Vector"])
bmul = node(n, "ShaderNodeMath")
bmul.operation = "MULTIPLY"
l.new(gb.outputs["Fac"], bmul.inputs[0])
inv = node(n, "ShaderNodeMath")
inv.operation = "SUBTRACT"
inv.inputs[0].default_value = 1.0
l.new(pmask.outputs[0], inv.inputs[1])
l.new(inv.outputs[0], bmul.inputs[1])
bp = node(n, "ShaderNodeBump", Strength=0.5, Distance=0.03)
l.new(bmul.outputs[0], bp.inputs["Height"])
l.new(bp.outputs[0], b.inputs["Normal"])
b.inputs["Specular IOR Level"].default_value = 0.3  # matte turf; puddles still mirror via roughness
land.data.materials.append(m)
ta = land.data.color_attributes.new("track", "FLOAT_COLOR", "POINT")
for v, c in zip(land.data.vertices, ta.data):
    t = 1 - smooth(0.8, 2.0, abs(v.co.x - track_x(v.co.y)))
    # trodden yards round each cabin door are added after the cabins are placed
    c.color = (t, t, t, 1)
TRACK_ATTR = ta

# ================================================================ the inlet: calm grey water, kelp-dark shallows
bpy.ops.mesh.primitive_grid_add(x_subdivisions=300, y_subdivisions=400, size=1, location=(-60, 70, -0.15))
sea = bpy.context.object
sea.scale = (90, 190, 1)
bpy.ops.object.transform_apply(scale=True)
oc = sea.modifiers.new("Ocean", "OCEAN")
oc.geometry_mode = "DISPLACE"
oc.spatial_size = 20
oc.resolution = 11
oc.wave_scale = 0.18
oc.choppiness = 0.8
oc.wind_velocity = 6
wm, wn, wl = mat("Inlet")
wb = wn["Principled BSDF"]
wb.inputs["Base Color"].default_value = (0.012, 0.022, 0.025, 1)
wb.inputs["Roughness"].default_value = 0.04
wb.inputs["IOR"].default_value = 1.333
rv = node(wn, "ShaderNodeTexVoronoi", Scale=6.0)  # rain rings
wtc = wn.new("ShaderNodeTexCoord")
wl.new(wtc.outputs["Object"], rv.inputs["Vector"])
rr = node(wn, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 0.05, "To Min": 1.0, "To Max": 0.0})
rsub = node(wn, "ShaderNodeMath")
rsub.operation = "ABSOLUTE"
rs2 = node(wn, "ShaderNodeMath")
rs2.operation = "SUBTRACT"
rs2.inputs[1].default_value = 0.3
wl.new(rv.outputs["Distance"], rs2.inputs[0])
wl.new(rs2.outputs[0], rsub.inputs[0])
wl.new(rsub.outputs[0], rr.inputs[0])
rb = node(wn, "ShaderNodeBump", Strength=0.08, Distance=0.02)
wl.new(rr.outputs[0], rb.inputs["Height"])
wl.new(rb.outputs[0], wb.inputs["Normal"])
sea.data.materials.append(wm)
for v in sea.data.vertices:
    if inlet_dist(v.co.x, v.co.y) > 6:
        v.co.z = -4

# ================================================================ stonework: a displace-textured dry-stone wall material and geometry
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


FIELDSTONE = stone_material("FieldStone", (0.085, 0.084, 0.08, 1), (0.27, 0.25, 0.13, 1), joints=False)  # grey limestone with crotal


def rubble_material(name):
    """Coursed limestone rubble with lime mortar: irregular blocks, rain streaks down from every ledge, damp dark base."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sep.inputs[0])
    # wobble the brick lattice so courses wander and blocks differ in size
    wob = node(n, "ShaderNodeTexNoise", Scale=1.3, Detail=3.0)
    l.new(tc.outputs["Object"], wob.inputs["Vector"])
    wv = n.new("ShaderNodeVectorMath")
    wv.operation = "MULTIPLY_ADD"
    wv.inputs[1].default_value = (0.18, 0.18, 0.1)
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
    br = node(n, "ShaderNodeTexBrick", Scale=1.0, **{"Mortar Size": 0.05, "Mortar Smooth": 0.6, "Bias": 0.0,
                                                     "Brick Width": 0.62, "Row Height": 0.3})
    br.offset = 0.45
    br.squash = 0.7
    br.squash_frequency = 3
    br.inputs["Color1"].default_value = (0.22, 0.21, 0.195, 1)
    br.inputs["Color2"].default_value = (0.05, 0.05, 0.048, 1)
    br.inputs["Mortar"].default_value = (0.17, 0.165, 0.15, 1)  # weathered lime
    l.new(cv.outputs[0], br.inputs["Vector"])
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
    l.new(dmx.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.75
    hs = node(n, "ShaderNodeMath")
    hs.operation = "MULTIPLY_ADD"
    hs.inputs[1].default_value = 0.3
    l.new(gr.outputs["Fac"], hs.inputs[0])
    l.new(br.outputs["Fac"], hs.inputs[2])
    bp = node(n, "ShaderNodeBump", Strength=0.8, Distance=0.05)
    bp.invert = True  # mortar is the recess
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


def dry_wall(name, pts, height=1.1, width=0.65):
    """Courses of rounded fieldstones, battered inward, with a cope of upright stones."""
    L = 0.0
    seg = []
    for a, b2 in zip(pts[:-1], pts[1:]):
        seg.append((a, b2, L))
        L += (b2 - a).length
    def at(t):
        for a, b2, l0 in seg:
            ln = (b2 - a).length
            if t <= l0 + ln:
                return a.lerp(b2, (t - l0) / max(ln, 1e-6)), (b2 - a).normalized()
        a, b2, _ = seg[-1]
        return b2, (b2 - a).normalized()
    rows = int(height / 0.22)
    for r in range(rows + 1):
        t = random.uniform(0, 0.2)
        frac = r / rows
        w = width * (1 - 0.35 * frac)
        while t < L:
            s_ = random.uniform(0.16, 0.3) * (1.15 - 0.4 * frac)
            p, d = at(t)
            side = Vector((-d.y, d.x, 0))
            for face in (-1, 1):
                o = link_obj("WallStone", random.choice(STONE_MESHES))
                if r == rows:  # cope: stones set on edge
                    o.scale = (s_ * 0.6, s_ * 0.9, s_ * 1.3)
                    o.location = (p.x, p.y, H(p.x, p.y) + height + 0.1)
                    o.rotation_euler = (random.uniform(-0.2, 0.2), random.uniform(-0.3, 0.3), math.atan2(d.y, d.x) + math.pi / 2)
                    break
                o.scale = (s_ * random.uniform(0.75, 1.0), s_ * random.uniform(0.7, 1.0), s_ * random.uniform(0.6, 0.9))
                q = p + side * face * w * 0.3
                o.location = (q.x, q.y, H(p.x, p.y) + 0.05 + r * 0.22 + random.uniform(-0.03, 0.03))
                o.rotation_euler = (random.uniform(-0.35, 0.35), random.uniform(-0.35, 0.35), math.atan2(d.y, d.x) + random.uniform(-0.8, 0.8))
            t += s_ * random.uniform(1.75, 2.1)


# fieldstones, reused for roof weights, the shore and the cairns
STONE_MESHES = []
random.seed(11)
for k in range(16):
    # a field-gathered stone: a convex hull of jittered points, flattened into a slab, edges knocked round a little
    bm = bmesh.new()
    sx_, sy_, sz_ = random.uniform(0.8, 1.3), random.uniform(0.55, 0.9), random.uniform(0.35, 0.65)
    for i in range(22):
        d = Vector((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized()
        d *= random.uniform(0.75, 1.0)
        bm.verts.new((d.x * sx_, d.y * sy_, d.z * sz_))
    bmesh.ops.convex_hull(bm, input=bm.verts[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.06, segments=2, affect="EDGES", clamp_overlap=True)
    for vv in bm.verts:
        vv.co *= 1 + 0.05 * noise.noise(vv.co * 3.0 + Vector((k * 5.0, 0, 0)))
    me = bpy.data.meshes.new(f"Fieldstone{k}")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(FIELDSTONE)
    STONE_MESHES.append(me)

# field walls: a tangle of small enclosures east of the track, one along the shore
random.seed(3)
for k, (a, b2) in enumerate((((6, -8), (8, 30)), ((8, 30), (32, 32)), ((14, -6), (16, 28)), ((22, -4), (24, 30)), ((6, 6), (30, 8)),
                             ((7, 18), (31, 20)), ((-2, 20), (-14, 34)), ((-9, -10), (-12, 14)))):
    pa, pb = Vector((a[0], a[1], 0)), Vector((b2[0], b2[1], 0))
    pts = [pa.lerp(pb, i / 30) + Vector((0.6 * nz(i, k, 0.3), 0.6 * nz(k, i, 0.3), 0)) for i in range(31)]
    if k == 4:  # a gap where the track crosses
        pts = pts[3:]
    dry_wall(f"Wall{k}", pts)

# ================================================================ cabins: rubble-stone walls, hipped thatch held down by rope nets and stones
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


def cabin(cx, cy, ang, L=7.0, W=4.4, wall_h=2.05, lit=True, seed=0):
    random.seed(seed)
    e = bpy.data.objects.new("Cabin", None)
    COL.objects.link(e)
    base = H(cx, cy) - 0.15
    e.location = (cx, cy, base)
    e.rotation_euler = (0, 0, ang)
    # walls: a thick rounded-corner ring, with a door gap in the front (-Y) and a small window
    ring, rad, T = [], 0.6, 0.6
    for k in range(64):
        a = k / 64 * 2 * math.pi
        x, y = math.cos(a), math.sin(a)
        sx = (L / 2 - rad) * (1 if x > 0 else -1) + rad * x
        sy = (W / 2 - rad) * (1 if y > 0 else -1) + rad * y
        ring.append((sx, sy))
    v, f = [], []
    n_ = len(ring)
    for k, (x, y) in enumerate(ring):
        d = Vector((x, y, 0)).normalized()
        for z in (-0.6, wall_h):
            v.append((x, y, z))
            v.append((x - d.x * T, y - d.y * T, z))
    for k in range(n_):
        a0, a1 = k * 4, ((k + 1) % n_) * 4
        mid = Vector(ring[k]) + Vector(ring[(k + 1) % n_])
        if abs(mid.x / 2 - 0.6) < 0.5 and mid.y < 0:  # doorway
            continue
        f += [(a0, a1, a1 + 2, a0 + 2), (a0 + 3, a1 + 3, a1 + 1, a0 + 1), (a0 + 2, a1 + 2, a1 + 3, a0 + 3)]
    w = mesh_obj("CabinWall", v, f, FIELDSTONE, parent=e)
    w.data.update()
    so = w.modifiers.new("Fix", "WELD")
    lumpy(w, 0.04, 3)
    # thatch: hipped roof, eaves overhanging, ridge sagging, thick rounded edges
    th, oh = 2.3, 0.35
    rv_, rf = [], []
    NXr, NYr = 24, 14
    for j in range(NYr + 1):
        for i in range(NXr + 1):
            u, vv = i / NXr * 2 - 1, j / NYr * 2 - 1
            x = u * (L / 2 + oh)
            y = vv * (W / 2 + oh)
            hip = max(abs(u) * (L / 2 + oh) - (L / 2 - W / 2), 0) / (W / 2 + oh)
            z = wall_h - 0.15 + th * (1 - max(abs(vv), hip)) - 0.15 * math.cos(u * math.pi / 2) * 0  # hipped
            z -= 0.12 * (1 - u * u)  # ridge sags in the middle
            z += 0.06 * nz(x, y, 1.5, seed)
            rv_.append((x * (1 - 0.02 * nz(x, y, 1.0, seed + 1)), y, z))
    for j in range(NYr):
        for i in range(NXr):
            a = j * (NXr + 1) + i
            rf.append((a, a + 1, a + NXr + 2, a + NXr + 1))
    r = mesh_obj("Thatch", rv_, rf, THATCH, parent=e)
    so = r.modifiers.new("Thick", "SOLIDIFY")
    so.thickness = 0.35
    ss = r.modifiers.new("Sub", "SUBSURF")
    ss.levels = ss.render_levels = 1
    # sugan rope net over the thatch, hanging stones along both eaves
    for k in range(9):
        x = -L / 2 + 0.4 + k * (L - 0.8) / 8
        pts = []
        for j in range(21):
            vv = j / 20 * 2 - 1
            y = vv * (W / 2 + oh)
            hip = max(abs(x) / (L / 2 + oh) * (L / 2 + oh) - (L / 2 - W / 2), 0) / (W / 2 + oh)
            z = wall_h - 0.15 + th * (1 - max(abs(vv), hip)) - 0.12 * (1 - (x / (L / 2 + oh)) ** 2) + 0.03
            pts.append(Vector((x, y, z)))
        pts = [Vector((x, -(W / 2 + oh + 0.05), pts[0].z - 0.6))] + pts + [Vector((x, W / 2 + oh + 0.05, pts[-1].z - 0.6))]
        curve_obj("Sugan", pts, 0.014, ROPE, parent=e)
        for end in (pts[0], pts[-1]):
            o = link_obj("RoofStone", random.choice(STONE_MESHES), e)
            s = random.uniform(0.13, 0.18)
            o.scale = (s, s, s * 1.2)
            o.location = end - Vector((0, 0, 0.1))
    for k in range(3):  # longitudinal ropes
        frac = 0.25 + 0.25 * k
        pts = []
        for i in range(25):
            u = i / 24 * 2 - 1
            x = u * (L / 2 + oh) * 0.9
            for side in (1,):
                vv = frac
                hip = max(abs(u) * (L / 2 + oh) - (L / 2 - W / 2), 0) / (W / 2 + oh)
                z = wall_h - 0.15 + th * (1 - max(vv, hip)) - 0.12 * (1 - u * u) + 0.03
                pts.append(Vector((x, -vv * (W / 2 + oh), z)))
        curve_obj("SuganL", pts, 0.013, ROPE, parent=e)
    # door: a half-open plank door, hearth glow inside, a warm light spilling out
    door = sweep("Door", [Vector((0.15, -W / 2 + 0.2, 0.0)), Vector((0.15, -W / 2 + 0.2, 1.7))], 0.85, 0.06, Vector((1, 0, 0)), DOORWOOD, parent=e)
    door.rotation_euler = (0, 0, -1.7)
    if lit:
        wx_ = -L / 4
        mesh_obj("Window", [(wx_ - 0.22, -W / 2 - 0.09, 1.0), (wx_ + 0.22, -W / 2 - 0.09, 1.0), (wx_ + 0.2, -W / 2 - 0.09, 1.45), (wx_ - 0.2, -W / 2 - 0.09, 1.45)],
                 [(0, 1, 2, 3)], GLOW, parent=e)
        mesh_obj("HearthGlow", [(-0.2, -W / 2 + 0.75, 0.0), (1.4, -W / 2 + 0.75, 0.0), (1.4, -W / 2 + 0.75, 1.6), (-0.2, -W / 2 + 0.75, 1.6)],
                 [(0, 1, 2, 3)], GLOW, parent=e)
        lt = bpy.data.lights.new("Hearth", "POINT")
        lt.energy = 160
        lt.color = (1.0, 0.5, 0.22)
        lt.shadow_soft_size = 0.4
        lo = link_obj("Hearth", lt, e)
        lo.location = (0.5, 0.0, 0.5)
        # smoke seeping up through the thatch at the ridge
        bpy.ops.mesh.primitive_cube_add(size=1)
        smk = bpy.context.object
        smk.parent = e
        smk.location = (L * 0.15, 0, wall_h + th + 1.6)
        smk.scale = (1.6, 1.6, 3.6)
        smk.data.materials.append(SMOKE)
        smk.visible_shadow = False
    return e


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

# the clachan: cabins clustered without streets on the slope above the inlet, doors to the lee
CABINS = [(-1.5, 12.0, 0.25, True), (8.5, 14.0, 0.1, True), (-6.0, 21.0, 0.5, False), (4.0, 24.0, -0.15, True), (11.0, 27.0, 0.3, True),
          (-2.0, 31.0, 0.05, True), (13.5, 5.0, -0.2, False), (-9.5, 8.0, 0.7, True)]
for k, (x, y, a, lit) in enumerate(CABINS):
    cabin(x, y, a, L=random.uniform(6.0, 7.8), W=random.uniform(4.0, 4.6), lit=lit, seed=k)
# trodden yards in front of every door
for v, c in zip(land.data.vertices, TRACK_ATTR.data):
    best = c.color[0]
    for (x, y, a, lit) in CABINS:
        dx, dy = v.co.x - (x + math.sin(a) * 3.0), v.co.y - (y - math.cos(a) * 3.0)
        best = max(best, 1 - smooth(1.5, 3.2, math.hypot(dx, dy)))
    c.color = (best, best, best, 1)

# ================================================================ the tower house on its knoll, the bawn, the beacon lit on the roof
tz = H(TOWER.x, TOWER.y)
T_L, T_W, T_H = 8.0, 6.5, 17.0
th_ = bpy.data.objects.new("TowerHouse", None)
COL.objects.link(th_)
th_.location = (TOWER.x, TOWER.y, tz - 1.0)
th_.rotation_euler = (0, 0, 0.35)
v, f = [], []
for k, z in enumerate((0.0, 2.5, T_H)):  # battered base: the walls lean in over the first 2.5 m
    s = 1.12 if k == 0 else 1.0
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        v.append((x * T_L / 2 * s, y * T_W / 2 * s, z))
for k in range(2):
    for i in range(4):
        a, b2 = k * 4 + i, k * 4 + (i + 1) % 4
        f.append((a, b2, b2 + 4, a + 4))
f.append((8, 9, 10, 11))
tw = mesh_obj("TowerBody", v, f, TOWERSTONE, smooth_shade=False, parent=th_)
lumpy(tw, 0.04, 4)
LOOP = simple_mat("Loop", (0.006, 0.006, 0.007, 1), 0.9)
LITLOOP = simple_mat("LitLoop", (0, 0, 0, 1), 1.0)
LITLOOP.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.45, 0.15, 1)
LITLOOP.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 6.0
for k in range(14):  # loop windows on the two faces that show
    face = k % 2
    z = 3.2 + (k // 2) * 1.9
    x = random.uniform(-2.5, 2.5)
    lit = z > 9 and random.random() < 0.5
    if face == 0:
        pts = [(x - 0.12, -T_W / 2 - 0.02, z), (x + 0.12, -T_W / 2 - 0.02, z), (x + 0.12, -T_W / 2 - 0.02, z + 0.9), (x - 0.12, -T_W / 2 - 0.02, z + 0.9)]
    else:
        pts = [(T_L / 2 + 0.02, x - 0.12, z), (T_L / 2 + 0.02, x + 0.12, z), (T_L / 2 + 0.02, x + 0.12, z + 0.9), (T_L / 2 + 0.02, x - 0.12, z + 0.9)]
    mesh_obj("Loop", pts, [(0, 1, 2, 3)], LITLOOP if lit else LOOP, parent=th_)
# stepped Irish crenellations along the parapet, a corner bartizan, a machicolation box over the door
for side in range(4):
    for k in range(9):
        t = (k + 0.5) / 9 * 2 - 1
        if side == 0:
            x, y = t * T_L / 2, -T_W / 2 + 0.3
        elif side == 1:
            x, y = T_L / 2 - 0.3, t * T_W / 2
        elif side == 2:
            x, y = t * T_L / 2, T_W / 2 - 0.3
        else:
            x, y = -T_L / 2 + 0.3, t * T_W / 2
        if k % 2:
            continue
        bpy.ops.mesh.primitive_cube_add(size=1)
        cr = bpy.context.object
        cr.parent = th_
        cr.location = (x, y, T_H + 0.55)
        cr.scale = (0.6, 0.6, 1.1)
        cr.data.materials.append(TOWERSTONE)
        cr2 = cr.copy()
        cr2.data = cr.data
        COL.objects.link(cr2)
        cr2.location = (x, y, T_H + 1.3)
        cr2.scale = (0.4, 0.4, 0.5)  # the step
bpy.ops.mesh.primitive_cube_add(size=1)
mach = bpy.context.object
mach.parent = th_
mach.location = (-1.0, -T_W / 2 - 0.4, T_H - 2.0)
mach.scale = (1.6, 0.8, 1.2)
mach.data.materials.append(TOWERSTONE)
lumpy(mach, 0.03, 2)
bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.9, depth=3.2)
bart = bpy.context.object
bart.parent = th_
bart.location = (T_L / 2 + 0.2, -T_W / 2 - 0.2, T_H - 0.6)
bart.data.materials.append(TOWERSTONE)
lumpy(bart, 0.03, 2)
# the steep gabled roof inside the wall-walk: stone slates on oak, a chimney stack at each gable
SLATE = simple_mat("StoneSlate", (0.045, 0.047, 0.05, 1), 0.55, bump=0.8, bscale=6, var=0.6)
rx0, rx1, rw, rz0, rz1 = -T_L / 2 + 0.75, T_L / 2 - 2.3, T_W / 2 - 0.75, T_H - 0.1, T_H + 3.0
rv = [(rx0, -rw, rz0), (rx1, -rw, rz0), (rx1, 0, rz1), (rx0, 0, rz1), (rx0, rw, rz0), (rx1, rw, rz0)]
roof = mesh_obj("TowerRoof", rv, [(0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2)], SLATE, smooth_shade=False, parent=th_)
for k in range(16):  # slate courses as thin overlapping strips
    f_ = (k + 0.5) / 16
    for sgn in (-1, 1):
        y0, z0 = sgn * rw * (1 - f_), rz0 + (rz1 - rz0) * f_
        o = mesh_obj("SlateRow", [(rx0 - 0.05, y0, z0), (rx1 + 0.05, y0, z0), (rx1 + 0.05, y0 + sgn * 0.02, z0 - 0.04), (rx0 - 0.05, y0 + sgn * 0.02, z0 - 0.04)],
                     [(0, 1, 2, 3)], SLATE, parent=th_)
for cx_ in (rx0 + 0.25, rx1 - 0.25):
    bpy.ops.mesh.primitive_cube_add(size=1)
    ch = bpy.context.object
    ch.parent = th_
    ch.location = (cx_, 0, rz1 + 0.5)
    ch.scale = (0.7, 1.1, 2.4)
    ch.data.materials.append(TOWERSTONE)
smoke_ch = (rx0 + 0.25, 0, rz1 + 1.9)
# the beacon: an iron fire-basket on the roof, burning (orange: a beacon, as the palette allows)
beacon_pos = th_.matrix_world @ Vector((T_L / 2 - 1.2, T_W / 2 - 1.2, T_H + 0.6)) if False else None
bpy.context.view_layer.update()
beacon_pos = th_.matrix_world @ Vector((T_L / 2 - 1.3, T_W / 2 - 1.3, T_H + 1.2))
for k in range(8):
    a = k / 8 * 2 * math.pi
    tube("Basket", [beacon_pos + Vector((0.45 * math.cos(a), 0.45 * math.sin(a), -0.6)), beacon_pos + Vector((0.6 * math.cos(a), 0.6 * math.sin(a), 0.2))],
         0.025, IRON, segs=6)
FL, fn, fl = mat("BeaconFlame")
fn.remove(fn["Principled BSDF"])
em = node(fn, "ShaderNodeEmission", Strength=9.0)
em.inputs["Color"].default_value = (1.0, 0.36, 0.07, 1)
tr_ = fn.new("ShaderNodeBsdfTransparent")
ftc = fn.new("ShaderNodeTexCoord")
fnz = node(fn, "ShaderNodeTexNoise", Scale=4.0, Detail=6.0)
fl.new(ftc.outputs["Object"], fnz.inputs["Vector"])
fsp = fn.new("ShaderNodeSeparateXYZ")
fl.new(ftc.outputs["Generated"], fsp.inputs[0])
fsub = node(fn, "ShaderNodeMath")
fsub.operation = "MULTIPLY_ADD"
fsub.inputs[1].default_value = -0.6
fl.new(fsp.outputs["Z"], fsub.inputs[0])
fl.new(fnz.outputs["Fac"], fsub.inputs[2])
fcut = node(fn, "ShaderNodeMapRange", **{"From Min": 0.1, "From Max": 0.2})
fl.new(fsub.outputs[0], fcut.inputs[0])
fmx = fn.new("ShaderNodeMixShader")
fl.new(fcut.outputs[0], fmx.inputs["Fac"])
fl.new(tr_.outputs[0], fmx.inputs[1])
fl.new(em.outputs[0], fmx.inputs[2])
fl.new(fmx.outputs[0], fn["Material Output"].inputs["Surface"])
for k in range(7):
    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.35 - 0.03 * k, depth=1.6 - 0.12 * k,
                                    location=beacon_pos + Vector((0.15 * math.cos(k * 2.1), 0.15 * math.sin(k * 2.1), 0.75)))
    c_ = bpy.context.object
    c_.rotation_euler = (random.uniform(-0.25, 0.1), random.uniform(0.0, 0.3), k)  # flames torn downwind
    c_.data.materials.append(FL)
    c_.visible_shadow = False
bl_ = bpy.data.lights.new("Beacon", "POINT")
bl_.energy = 2500
bl_.color = (1.0, 0.48, 0.18)
bl_.shadow_soft_size = 0.6
link_obj("Beacon", bl_).location = beacon_pos + Vector((0, 0, 0.8))
bpy.ops.mesh.primitive_cube_add(size=1)
bsm = bpy.context.object
bsm.location = beacon_pos + Vector((2.5, 3.0, 6.0))
bsm.scale = (6, 8, 12)
bsm.data.materials.append(SMOKE)
bsm.visible_shadow = False
# the bawn wall round the knoll top, with a gate gap toward the town
for k in range(36):
    a = k / 36 * 2 * math.pi
    if 4.3 < a < 4.9:
        continue
    pts = [Vector((TOWER.x + 11 * math.cos(a + i * 0.035), TOWER.y + 9 * math.sin(a + i * 0.035), 0)) for i in range(6)]
    dry_wall(f"Bawn{k}", pts, height=2.6, width=0.9)

# ================================================================ the shore: boulders and weed, overturned currachs, boats afloat, fish and wrack racks
random.seed(21)
for k in range(700):
    y = random.uniform(-10, 90)
    d0 = random.gauss(-1.0, 2.0)
    cxs = -22.0 + 0.35 * (y - 30) + 4.0 * math.sin(y * 0.05) + d0
    s = random.uniform(0.15, 0.7) * (1 + 1.5 * random.random() ** 6)
    o = link_obj("Boulder", random.choice(STONE_MESHES))
    o.scale = (s, s, s)
    o.rotation_euler = (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 6.28))
    o.location = (cxs, y, H(cxs, y) - s * 0.25)
CURRACH = simple_mat("CurrachHide", (0.022, 0.02, 0.018, 1), 0.55, coat=0.12, bump=0.5, bscale=9, var=0.55)  # tarred hide/canvas, salt-dulled


def currach(loc, ang, upside=True, L=4.2, W=1.3):
    v, f = [], []
    NU, NV = 24, 10
    for i in range(NU + 1):
        u = i / NU * 2 - 1
        # pointed bow (+u), square-ish transom stern (-u), flat floor, flared sides
        half = W / 2 * ((1 - u ** 2) ** 0.5 if u > 0 else (1 - 0.45 * u ** 4))
        for j in range(NV + 1):
            t = j / NV * math.pi
            c, s_ = -math.cos(t), math.sin(t)
            y = math.copysign(abs(c) ** 0.6, c) * half
            z = -(s_ ** 0.35) * 0.42 * (1 - max(u, 0) ** 3) + 0.22 * max(u, 0) ** 2 + 0.05 * u * u  # sheer rises to the bow
            v.append((u * L / 2, y, z))
    for i in range(NU):
        for j in range(NV):
            a = i * (NV + 1) + j
            f.append((a, a + 1, a + NV + 2, a + NV + 1))
    f.append(tuple(range(NV + 1)))  # the transom
    o = mesh_obj("Currach", v, f, CURRACH)
    so = o.modifiers.new("T", "SOLIDIFY")
    so.thickness = 0.02
    # gunwale rail along both edges
    for side in (0, NV):
        rail = [Vector(v[i * (NV + 1) + side]) for i in range(1, NU)]
        curve_obj("Gunwale", rail, 0.025, TARRED, parent=o)
    o.location = loc
    o.rotation_euler = (math.pi if upside else 0, 0, ang)
    return o


for k, (x, y, a) in enumerate(((-12.5, 6.0, 1.2), (-14.0, 10.5, 1.0), (-11.0, 15.0, 1.4), (-15.5, 2.0, 0.8))):
    o = currach((x, y, H(x, y) + 0.5), a)
    for s_ in (-1, 1):  # propped on stones
        st = link_obj("Prop", random.choice(STONE_MESHES))
        st.scale = (0.22, 0.22, 0.25)
        st.location = (x + s_ * 1.5 * math.cos(a), y + s_ * 1.5 * math.sin(a), H(x, y) + 0.1)
for k, (x, y, a) in enumerate(((-24.0, 20.0, 0.4), (-27.0, 34.0, 1.9), (-21.0, 44.0, 0.9))):
    currach((x, y, 0.05), a, upside=False)
    curve_obj("Mooring", catenary(Vector((x, y, 0.2)), Vector((x + 4, y - 2, H(x + 4, y - 2) + 0.3)), 0.5), 0.012, ROPE)
# drying racks: fish split and hung on poles, wrack spread on the walls
FISH = simple_mat("DriedFish", (0.14, 0.12, 0.09, 1), 0.5, bump=0.5, bscale=40, var=0.6)  # salted, split ling and pollack
RACKWOOD = simple_mat("RackWood", (0.05, 0.04, 0.03, 1), 0.8, bump=0.5, bscale=18, var=0.5)
WRACK = simple_mat("DryingWrack", (0.035, 0.03, 0.012, 1), 0.4, coat=0.2, bump=0.6, bscale=20, var=0.5)
for r, (x, y, a) in enumerate(((-6.5, 4.0, 0.3), (-8.0, 15.0, 0.6), (2.5, 7.0, 0.1))):
    d = Vector((math.cos(a), math.sin(a), 0))
    p0, p1 = Vector((x, y, 0)) - d * 1.8, Vector((x, y, 0)) + d * 1.8
    for p in (p0, p1):
        tube("RackPost", [Vector((p.x, p.y, H(p.x, p.y) - 0.3)), Vector((p.x + random.uniform(-0.1, 0.1), p.y, H(p.x, p.y) + 1.9))], 0.055, RACKWOOD, segs=8)
    top = [Vector((p0.x, p0.y, H(p0.x, p0.y) + 1.8)), Vector((p1.x, p1.y, H(p1.x, p1.y) + 1.8))]
    tube("RackBar", [top[0].lerp(top[1], i / 6) - Vector((0, 0, 0.05 * math.sin(i / 6 * math.pi))) for i in range(7)], 0.035, RACKWOOD, segs=8)
    for k in range(22):
        if random.random() < 0.15:
            continue
        p = top[0].lerp(top[1], (k + 0.5) / 22) - Vector((0, 0, 0.05 * math.sin((k + 0.5) / 22 * math.pi)))
        L_ = random.uniform(0.4, 0.6)
        # split fish hung by the tail: narrow at the bar, widest two-thirds down, ragged at the head end
        w_ = random.uniform(0.07, 0.11)
        tilt = Vector((random.uniform(-0.08, 0.08), random.uniform(-0.05, 0.05), 0))
        q0 = p + Vector((0, 0, -0.03))
        fo = mesh_obj("Fish", [tuple(q0 + Vector((-0.02, 0, 0))), tuple(q0 + Vector((0.02, 0, 0))),
                               tuple(q0 + tilt * 0.6 + Vector((w_, 0.01, -L_ * 0.65))), tuple(q0 + tilt + Vector((w_ * 0.5, 0.02, -L_))),
                               tuple(q0 + tilt + Vector((-w_ * 0.4, 0.02, -L_ * 0.95))), tuple(q0 + tilt * 0.6 + Vector((-w_, 0.01, -L_ * 0.6)))],
                      [(0, 1, 2, 3, 4, 5)], FISH, smooth_shade=False)
        fo.rotation_euler = (0, 0, 0)
# wrack drying over the field walls nearest the shore
for k in range(120):
    y = random.uniform(-9, 14)
    x = -9.5 - 0.12 * (y + 10) + random.gauss(0, 0.2)
    o = link_obj("WrackOnWall", random.choice(STONE_MESHES))
    o.data = o.data.copy()
    o.data.materials[0] = WRACK
    s = random.uniform(0.2, 0.4)
    o.scale = (s, s * 0.7, s * 0.35)
    o.location = (x, y, H(x, y) + 1.15)
# turf ricks: stacks of cut peat sods beside the cabins
TURF = simple_mat("Turf", (0.03, 0.022, 0.015, 1), 0.85, bump=0.6, bscale=25, var=0.6)
_bm = bmesh.new()
bmesh.ops.create_cube(_bm, size=1.0)
SOD_ME = bpy.data.meshes.new("Sod")
_bm.to_mesh(SOD_ME)
_bm.free()
SOD_ME.materials.append(TURF)
for k, (x, y) in enumerate(((2.0, 9.5), (12.0, 11.0), (7.0, 21.0), (-4.0, 27.5), (15.5, 24.0))):
    zb = H(x, y)
    for i in range(160):
        a = random.uniform(0, 6.28)
        layer = i // 20
        r_ = random.uniform(0, 0.9 - layer * 0.1)
        sod = link_obj("Sod", SOD_ME)
        sod.location = (x + r_ * math.cos(a) * 1.4, y + r_ * math.sin(a) * 0.7, zb + 0.08 + layer * 0.16)
        sod.scale = (0.3, 0.12, 0.12)
        sod.rotation_euler = (random.uniform(-0.2, 0.2), random.uniform(-0.2, 0.2), random.uniform(0, 6.28))
# a creel, a cart wheel, a churn and a pile of salvaged timber by the nearest cabin
barrel("Churn", (-0.2, 8.6, H(-0.2, 8.6) + 0.35), (0, 0, 0), scale=0.75)
barrel("Cask", (0.8, 8.1, H(0.8, 8.1) + 0.25), (math.radians(90), 0, 0.5), scale=0.7)
for k in range(9):
    a = random.uniform(-0.3, 0.3)
    p = Vector((-3.6 + random.uniform(-0.3, 0.3), 9.0 + k * 0.08, 0))
    sweep("Salvage", [Vector((p.x, p.y, H(p.x, p.y) + 0.06 + k * 0.05)), Vector((p.x + 2.6 * math.cos(a), p.y + 2.6 * math.sin(a), H(p.x, p.y) + 0.06 + k * 0.05))],
          0.22, 0.04, Vector((0, 0, 1)), TARRED if k % 2 else OAK, jag=0.1, seed=k)

# ================================================================ colour the eye can find: gorse in flower along the walls, washing on a line
# furze/gorse flowers through the Irish winter; its yellow is the one bright note the land gives at dusk
GORSE, gon, gol = mat("Gorse")
gob = gon["Principled BSDF"]
gtc_ = gon.new("ShaderNodeTexCoord")
gvo = node(gon, "ShaderNodeTexVoronoi", Scale=38.0)
gol.new(gtc_.outputs["Object"], gvo.inputs["Vector"])
gfl = node(gon, "ShaderNodeMapRange", **{"From Min": 0.24, "From Max": 0.12})
gol.new(gvo.outputs["Distance"], gfl.inputs[0])
gnz = node(gon, "ShaderNodeTexNoise", Scale=2.5, Detail=4.0)
gol.new(gtc_.outputs["Object"], gnz.inputs["Vector"])
gpatch = node(gon, "ShaderNodeMapRange", **{"From Min": 0.3, "From Max": 0.48})
gol.new(gnz.outputs["Fac"], gpatch.inputs[0])
gfm = node(gon, "ShaderNodeMath")
gfm.operation = "MULTIPLY"
gol.new(gfl.outputs[0], gfm.inputs[0])
gol.new(gpatch.outputs[0], gfm.inputs[1])
gmx = gon.new("ShaderNodeMix")
gmx.data_type = "RGBA"
gmx.inputs["A"].default_value = (0.025, 0.05, 0.014, 1)  # near-black spiny green
gmx.inputs["B"].default_value = (0.75, 0.55, 0.04, 1)  # gorse yellow
gol.new(gfm.outputs[0], gmx.inputs["Factor"])
gol.new(gmx.outputs["Result"], gob.inputs["Base Color"])
gob.inputs["Roughness"].default_value = 0.8
gbp = node(gon, "ShaderNodeBump", Strength=1.0, Distance=0.05)
gol.new(gvo.outputs["Distance"], gbp.inputs["Height"])
gol.new(gbp.outputs[0], gob.inputs["Normal"])
GORSE_TEX = bpy.data.textures.new("GorseLumps", "CLOUDS")
GORSE_TEX.noise_scale = 0.35
GORSE_ME = []
for k in range(4):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    for vv in bm.verts:
        p = vv.co.copy()
        d = 1 + 0.25 * noise.noise(p * 2.2 + Vector((k * 7.0, 0, 0))) + 0.08 * noise.noise(p * 9.0)
        vv.co = Vector((p.x * d, p.y * d * 0.85, max(p.z, -0.2) * d * 0.7))
    me = bpy.data.meshes.new(f"Gorse{k}")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(GORSE)
    GORSE_ME.append(me)
random.seed(21)
gorse_spots = []
for (a, b2) in (((14, -6), (16, 28)), ((22, -4), (24, 30)), ((6, 6), (30, 8)), ((-9, -10), (-12, 14)), ((6, -8), (8, 30))):
    for i in range(9):
        t = random.random()
        gorse_spots.append((a[0] + (b2[0] - a[0]) * t + random.uniform(-1.2, 1.2), a[1] + (b2[1] - a[1]) * t + random.uniform(-1.0, 1.0)))
for i in range(30):  # in the foreground fields west of the track
    gorse_spots.append((random.uniform(-16, 2), random.uniform(-7, 9)))
for i in range(25):  # loose clumps up the knoll toward the tower
    gorse_spots.append((TOWER.x + random.uniform(-14, 10), TOWER.y + random.uniform(-14, -4)))
for (x, y) in gorse_spots:
    if inlet_dist(x, y) < 1.0 or abs(x - track_x(y)) < 2.0:
        continue
    o = link_obj("Gorse", random.choice(GORSE_ME))
    s_ = random.uniform(0.45, 1.1)
    o.scale = (s_ * random.uniform(0.9, 1.4), s_, s_ * random.uniform(0.8, 1.1))
    o.location = (x, y, H(x, y) - 0.05)
    o.rotation_euler = (0, 0, random.uniform(0, 6.28))


def hang(name, a, b2, drop, material, seed, folds=5):
    """A garment thrown over a line: a sheet hanging from the rope with vertical folds deepening toward the hem."""
    nx, ny = 18, 12
    v, f = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            u, w_ = i / nx, j / ny
            p = a.lerp(b2, u)
            side = (b2 - a).cross(Vector((0, 0, 1))).normalized()
            fold = (0.03 + 0.09 * w_) * math.sin(u * folds * 2 * math.pi + seed + 0.6 * nz(u * 3, w_ * 2, 1.0, int(seed))) + 0.08 * w_ * w_
            hem = (0.1 * nz(u * 4, seed, 1.0) + 0.12 * (4 * u * (1 - u) - 0.5)) * w_
            v.append(tuple(p + side * (fold + 0.01) - Vector((0, 0, drop * w_ + hem))))
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            f.append((q, q + 1, q + nx + 2, q + nx + 1))
    o = mesh_obj(name, v, f, material)
    so_ = o.modifiers.new("Th", "SOLIDIFY")
    so_.thickness = 0.006
    return o


SAFFRON = simple_mat("SaffronLeine", (0.32, 0.2, 0.035, 1), 0.85, bump=0.3, bscale=120, var=0.35)  # saffron-dyed linen shirt
MADDER = simple_mat("MadderBrat", (0.17, 0.035, 0.025, 1), 0.9, bump=0.4, bscale=90, var=0.35)  # madder-red wool mantle, faded
WOAD = simple_mat("WoadWool", (0.05, 0.07, 0.11, 1), 0.9, bump=0.4, bscale=90, var=0.35)  # woad-blue wool
UNDYED = simple_mat("Undyed", (0.2, 0.18, 0.14, 1), 0.9, bump=0.4, bscale=90, var=0.4)
la, lb = Vector((-5.2, 9.6, 0)), Vector((0.2, 8.6, 0))
la.z, lb.z = H(la.x, la.y) + 1.9, H(lb.x, lb.y) + 1.9
for p in (la, lb):
    tube("LinePost", [Vector((p.x, p.y, p.z - 2.3)), p + Vector((0, 0, 0.08))], 0.04, RACKWOOD, segs=8)
line = catenary(la, lb, 0.22, 30)
curve_obj("WashLine", line, 0.008, ROPE)
for (u0, u1, drop, m_, sd) in ((0.08, 0.26, 0.85, SAFFRON, 1.0), (0.32, 0.6, 1.15, MADDER, 2.0), (0.66, 0.8, 0.55, UNDYED, 3.0), (0.84, 0.95, 0.7, WOAD, 4.0)):
    i0, i1 = int(u0 * 29), int(u1 * 29)
    hang("Washing", line[i0], line[i1], drop, m_, sd, folds=int(3 + (u1 - u0) * 20))

# ================================================================ grass and rushes (instanced clumps), and the holy well with its cross-slab by the track
m, n, l = mat("Grass")
b = n["Principled BSDF"]
pi_ = n.new("ShaderNodeParticleInfo")
rr_ = n.new("ShaderNodeValToRGB")
rr_.color_ramp.elements[0].color = (0.06, 0.13, 0.03, 1)
rr_.color_ramp.elements[1].color = (0.34, 0.27, 0.14, 1)
e = rr_.color_ramp.elements.new(0.6)
e.color = (0.09, 0.12, 0.035, 1)
l.new(pi_.outputs["Random"], rr_.inputs[0])
l.new(rr_.outputs[0], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.55
GRASS = m
clumps = [grass_clump(f"Tuft{k}", 22, 0.12, 0.45, 0.08, k) for k in range(6)]
rush = [grass_clump(f"Rush{k}", 30, 0.5, 0.9, 0.05, 50 + k) for k in range(2)]
gcol = bpy.data.collections.new("Tufts")
COL.children.link(gcol)
for c_ in clumps + rush:
    COL.objects.unlink(c_)
    gcol.objects.link(c_)
    c_.location = (0, 0, 0)
    c_.hide_render = False
dv, df, dw = [], [], []
NXD, NYD = 200, 240
for j in range(NYD + 1):
    y = -12 + 70 * (j / NYD) ** 1.4
    for i in range(NXD + 1):
        x = -20 + 55 * i / NXD
        dv.append((x, y, H(x, y)))
        t = 1 - smooth(0.7, 1.8, abs(x - track_x(y)))
        yard = max([1 - smooth(1.5, 3.4, math.hypot(x - (cx + math.sin(a) * 3.0), y - (cy - math.cos(a) * 3.0))) for (cx, cy, a, _) in CABINS] +
                   [1 - smooth(2.6, 3.6, math.hypot(x - cx, y - cy)) for (cx, cy, a, _) in CABINS])
        dw.append(smooth(0.3, 0.9, inlet_dist(x, y)) * (1 - t) * (1 - yard) * smooth(-0.6, 0.3, fbm(x, y, 0.3, 30.0) + 0.3))
for j in range(NYD):
    for i in range(NXD):
        a = j * (NXD + 1) + i
        df.append((a, a + 1, a + NXD + 2, a + NXD + 1))
em_ = mesh_obj("TuftEmitter", dv, df)
vg = em_.vertex_groups.new(name="dens")
for i, w in enumerate(dw):
    vg.add([i], w, "REPLACE")
em_.modifiers.new("Tufts", "PARTICLE_SYSTEM")
ps = em_.particle_systems[0]
pset = ps.settings
pset.type = "HAIR"
pset.count = int(os.environ.get("GRASS", "400000"))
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
em_.show_instancer_for_render = False
bpy.context.view_layer.layer_collection.children[gcol.name].exclude = True

wx, wy = track_x(3.0) - 2.6, 3.0
for k in range(14):  # holy well: a ring of stones round a dark pool, a cross-slab, rags on a thorn
    a = k / 14 * 2 * math.pi
    o = link_obj("WellStone", random.choice(STONE_MESHES))
    s = random.uniform(0.22, 0.32)
    o.scale = (s, s, s * 1.1)
    o.location = (wx + 0.8 * math.cos(a), wy + 0.8 * math.sin(a), H(wx, wy) + 0.05)
POOL = simple_mat("WellPool", (0.005, 0.007, 0.008, 1), 0.02)
bpy.ops.mesh.primitive_circle_add(vertices=24, radius=0.7, fill_type="NGON", location=(wx, wy, H(wx, wy) - 0.05))
bpy.context.object.data.materials.append(POOL)
bpy.ops.mesh.primitive_cube_add(size=1, location=(wx + 1.2, wy + 0.6, H(wx, wy) + 0.6))
slab = bpy.context.object
slab.scale = (0.5, 0.14, 1.3)
slab.rotation_euler = (0.05, 0.08, 0.4)
slab.data.materials.append(FIELDSTONE)
lumpy(slab, 0.02, 3)

# ================================================================ dusk sky, sea mist, cold light
world = bpy.data.worlds.new("Dusk")
sc.world = world
world.use_nodes = True
wnn, wll = world.node_tree.nodes, world.node_tree.links
bg = wnn["Background"]
gtc = wnn.new("ShaderNodeTexCoord")
gsep = wnn.new("ShaderNodeSeparateXYZ")
wll.new(gtc.outputs["Generated"], gsep.inputs[0])
cl_ = wnn.new("ShaderNodeTexNoise")
cl_.inputs["Scale"].default_value = 2.5
cl_.inputs["Detail"].default_value = 10.0
cmp = wnn.new("ShaderNodeMapping")
cmp.inputs["Scale"].default_value = (1.0, 1.0, 5.0)
wll.new(gtc.outputs["Generated"], cmp.inputs[0])
wll.new(cmp.outputs[0], cl_.inputs["Vector"])
cramp = wnn.new("ShaderNodeValToRGB")
cramp.color_ramp.elements[0].color = (0.035, 0.045, 0.065, 1)
cramp.color_ramp.elements[1].color = (0.16, 0.18, 0.22, 1)
cramp.color_ramp.elements[0].position = 0.4
cramp.color_ramp.elements[1].position = 0.7
wll.new(cl_.outputs["Fac"], cramp.inputs[0])
hz = wnn.new("ShaderNodeMapRange")
hz.inputs[1].default_value = 0.5
hz.inputs[2].default_value = 0.75
hz.inputs[3].default_value = 1.6
hz.inputs[4].default_value = 0.5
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
bg.inputs["Strength"].default_value = 2.2

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 90, 15))
fog = bpy.context.object
fog.scale = (300, 220, 34)
fm, fn2, fl2 = mat("Mist")
fn2.remove(fn2["Principled BSDF"])
fv = fn2.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.75, 0.8, 0.86, 1)
ft = fn2.new("ShaderNodeTexCoord")
fs = fn2.new("ShaderNodeSeparateXYZ")
fl2.new(ft.outputs["Object"], fs.inputs[0])
fy = node(fn2, "ShaderNodeMapRange", **{"From Min": -0.45, "From Max": -0.1, "To Min": 0.004, "To Max": 0.02})
fl2.new(fs.outputs["Y"], fy.inputs[0])
fzz = node(fn2, "ShaderNodeMapRange", **{"From Min": -0.5, "From Max": -0.25, "To Min": 1.8, "To Max": 0.5})
fl2.new(fs.outputs["Z"], fzz.inputs[0])
fmul = node(fn2, "ShaderNodeMath")
fmul.operation = "MULTIPLY"
fl2.new(fy.outputs[0], fmul.inputs[0])
fl2.new(fzz.outputs[0], fmul.inputs[1])
fl2.new(fmul.outputs[0], fv.inputs["Density"])
fl2.new(fv.outputs[0], fn2["Material Output"].inputs["Volume"])
fl2.new(fn2.new("ShaderNodeBsdfTransparent").outputs[0], fn2["Material Output"].inputs["Surface"])
fog.data.materials.append(fm)
fog.visible_shadow = False

sun = bpy.data.lights.new("Afterglow", "SUN")
sun.energy = 0.35
sun.angle = math.radians(20)
sun.color = (0.7, 0.78, 0.95)
link_obj("Afterglow", sun).rotation_euler = (math.radians(82), 0, math.radians(250))

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "harbour":
    co.location = (-19.0, -9.0, H(-19.0, -9.0) + 1.7)
    target = Vector((-9.0, 40.0, 9.0))
    cam.lens = 24
else:
    cy0 = -9.0
    co.location = (track_x(cy0) + 0.3, cy0, H(track_x(cy0), cy0) + 1.65)
    target = Vector((-11.0, 30.0, 5.0))
    cam.lens = 24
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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.6"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
