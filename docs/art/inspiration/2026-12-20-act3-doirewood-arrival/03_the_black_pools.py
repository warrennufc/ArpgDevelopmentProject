"""Doirewood, the black pools: a bog clearing deep in the oak wood at last light. Sphagnum hummocks in red, ochre and
yellow-green, black pools under low mist, rushes and bog cotton, drowned bog-oak stumps, dead snags with ravens,
an old brushwood-and-plank trackway (togher) crossing to a gap in the trees, and a Bog Body standing in the far pool.
Sized as a fighting space (M, 2026-12-20 21:06 UK): about 45 x 35 m, closed in by the wood, broken into hummock
islands big enough for a pack each, joined by the trackway's chokepoints.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Reuses the Doirewood materials and builders from 01_doirewood_from_the_cave.py (executed by section, below).

Run:
  python 03_the_black_pools.py -- out.png 40
  RAIN=0 SAT=1.0 python tools/art/inspiration/blender/post.py out.png 03_the_black_pools.jpg
Env: PCT=50 for half-size tests, DENS=1.0 scales ground cover, NORENDER=1 to build only.
"""
import math, os, random, sys
import bpy, bmesh
from mathutils import Vector, Euler, Matrix, noise

HERE = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(HERE, "..", "..", "..", "..", "tools", "art", "inspiration", "blender", "scene_kit.py")
SRC01 = open(os.path.join(HERE, "01_doirewood_from_the_cave.py")).read()
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/doire/bog.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 40
DENS = float(os.environ.get("DENS", "1.0"))
CACHE = os.environ.get("SIMCACHE", "/tmp/doire_bog_cache")
os.makedirs(CACHE, exist_ok=True)
random.seed(1601)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

# ================================================================ the clearing: an oval bog ringed by the wood, centre (0, 24)
CX, CY, RX, RY = 0.0, 24.0, 24.0, 19.0
WATER = 0.0


def ring(x, y):
    """0 in the middle of the clearing, 1 at its edge (wobbly), >1 in the wood."""
    a = math.atan2(y - CY, x - CX)
    wob = 1 + 0.12 * math.sin(a * 3 + 1.0) + 0.08 * math.sin(a * 7 + 2.0)
    return math.hypot((x - CX) / RX, (y - CY) / RY) / wob


def track_pts():
    """The togher: from the camera's feet, island to island, out through the gap on the far side."""
    return [Vector(p) for p in ((0.5, -2), (1.0, 4), (-1.5, 10), (-3.5, 15), (-2.0, 21), (2.5, 26), (4.0, 31), (2.0, 37), (1.0, 43.5), (0.5, 50))]


TRACK = track_pts()


def track_dist(x, y):
    best = 1e9
    for a, b in zip(TRACK[:-1], TRACK[1:]):
        ab = b - a
        t = max(0.0, min(1.0, ((x - a.x) * ab.x + (y - a.y) * ab.y) / ab.length_squared))
        best = min(best, math.hypot(x - (a.x + ab.x * t), y - (a.y + ab.y * t)))
    return best


ISLANDS = [(-11.0, 14.0, 6.0), (10.0, 18.0, 6.5), (-7.0, 30.0, 5.5), (12.0, 33.0, 5.0), (1.5, 9.0, 3.0), (-1.0, 22.5, 3.5)]


def H(x, y):
    r = ring(x, y)
    # the bog sits in a shallow bowl; the wood floor rises gently away from it
    h = 0.6 * smooth(0.85, 1.3, r) + 0.02 * max(0.0, r - 1.3) * 10
    # hummocks and hollows over the whole bog surface
    hm = 0.28 * fbm(x, y, 0.22, 3.0) + 0.1 * fbm(x, y, 0.9, 4.0)
    # pools: big black hollows where noise dips, kept off the islands and the trackway
    pool = smooth(0.05, -0.25, fbm(x, y, 0.07, 9.0) + 0.1 * nz(x, y, 0.3, 11.0)) * (1 - smooth(0.8, 1.05, r))
    isl = max([1 - smooth(rr * 0.7, rr * 1.15, math.hypot(x - ix, y - iy)) for (ix, iy, rr) in ISLANDS] + [0.0])
    keep = max(isl, 1 - smooth(1.2, 2.6, track_dist(x, y)))
    h += hm - 0.65 * pool * (1 - keep) + 0.12 * isl
    h += 0.9 * (1 - smooth(1.0, 4.5, math.hypot(x - 0.2, y - 0.2)))  # the root-bank you stand on at the wood's edge
    return h


# security-ok: py-eval offline Blender art tool runs its own committed sibling source; never shipped, no outside input
exec(open(KIT).read())  # helpers and shared materials (needs H, sc, COL, CACHE)


def section(start, end, swaps=()):
    i = SRC01.index(start)
    j = SRC01.index(end, i)
    code = SRC01[i:j]
    for a, b in swaps:
        assert a in code, a
        code = code.replace(a, b)
# security-ok: py-eval offline Blender art tool runs its own committed sibling source; never shipped, no outside input
    exec(code, globals())


section("# ================================================================ materials for the wood", 'print("growing trees")')
section("def place(name, me, loc, rot_z, s, tilt=0.0):", "def road_dist(x, y):")
section("def rock_material(name):", "CAVEROCK = rock_material")


def road_dist(x, y):  # used by the shared scatter helpers' callers only
    return track_dist(x, y) - 0.9


def cave_clear(x, y):
    return False


section('m, n, l = mat("Grass")', "def near_trees(x, y, r=2.5):", [("y = 1.6 + (ymax - 1.6) * (j / ny) ** 1.5", "y = -6.0 + (ymax + 6.0) * (j / ny) ** 1.5")])
section("def thorn_cable(pts, r, thorn_every=0.12, blooms=0.04, seed=0):", "random.seed(41)")

# ---------------------------------------------------------------- land
NX, NY, X0, X1, Y0, Y1 = 400, 420, -80, 80, -6, 140
verts, faces = [], []
for j in range(NY + 1):
    y = Y0 + (Y1 - Y0) * (j / NY) ** 1.5
    for i in range(NX + 1):
        u = i / NX * 2 - 1
        x = X1 * abs(u) ** 1.4 * (1 if u >= 0 else -1)
        verts.append((x, y, H(x, y)))
for j in range(NY):
    for i in range(NX):
        a = j * (NX + 1) + i
        faces.append((a, a + 1, a + NX + 2, a + NX + 1))
land = mesh_obj("Land", verts, faces)
wa = land.data.color_attributes.new("bog", "FLOAT_COLOR", "POINT")
for v, c in zip(land.data.vertices, wa.data):
    b = 1 - smooth(0.85, 1.1, ring(v.co.x, v.co.y))
    c.color = (b, b, b, 1)


def bog_material():
    """Sphagnum hummocks: rust-red, ochre, yellow-green; black wet peat at the pool edges; the wood floor beyond."""
    m, n, l = mat("BogFloor")
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sep.inputs[0])
    att = n.new("ShaderNodeAttribute")
    att.attribute_name = "bog"
    patch = node(n, "ShaderNodeTexNoise", Scale=0.45, Detail=5.0)
    l.new(tc.outputs["Object"], patch.inputs["Vector"])
    fine = node(n, "ShaderNodeTexNoise", Scale=9.0, Detail=12.0, Roughness=0.7)
    l.new(tc.outputs["Object"], fine.inputs["Vector"])
    mix0 = n.new("ShaderNodeMath")
    mix0.operation = "MULTIPLY_ADD"
    mix0.inputs[1].default_value = 0.3
    l.new(fine.outputs["Fac"], mix0.inputs[0])
    l.new(patch.outputs["Fac"], mix0.inputs[2])
    sph = n.new("ShaderNodeValToRGB")
    el = sph.color_ramp.elements
    el[0].position, el[0].color = 0.42, (0.16, 0.035, 0.02, 1)  # red Sphagnum capillifolium
    el[1].position, el[1].color = 0.78, (0.14, 0.17, 0.03, 1)  # yellow-green Sphagnum
    e = el.new(0.55)
    e.color = (0.24, 0.13, 0.03, 1)  # ochre, rust
    e = el.new(0.66)
    e.color = (0.08, 0.06, 0.025, 1)  # dark heathery peat between
    l.new(mix0.outputs[0], sph.inputs[0])
    # wet black peat close to the water line
    wet = node(n, "ShaderNodeMapRange", **{"From Min": WATER + 0.05, "From Max": WATER + 0.22})
    l.new(sep.outputs["Z"], wet.inputs[0])
    pe = n.new("ShaderNodeMix")
    pe.data_type = "RGBA"
    pe.inputs["A"].default_value = (0.012, 0.01, 0.008, 1)
    l.new(wet.outputs[0], pe.inputs["Factor"])
    l.new(sph.outputs[0], pe.inputs["B"])
    # beyond the bog: moss and oak litter of the wood
    wood = n.new("ShaderNodeValToRGB")
    wood.color_ramp.elements[0].color = (0.05, 0.075, 0.012, 1)
    wood.color_ramp.elements[1].color = (0.18, 0.08, 0.03, 1)
    l.new(patch.outputs["Fac"], wood.inputs[0])
    wm = n.new("ShaderNodeMix")
    wm.data_type = "RGBA"
    l.new(att.outputs["Fac"], wm.inputs["Factor"])
    l.new(wood.outputs[0], wm.inputs["A"])
    l.new(pe.outputs["Result"], wm.inputs["B"])
    l.new(wm.outputs["Result"], b.inputs["Base Color"])
    rr = node(n, "ShaderNodeMapRange", **{"To Min": 0.15, "To Max": 0.9})
    l.new(wet.outputs[0], rr.inputs[0])
    l.new(rr.outputs[0], b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.3
    bp = node(n, "ShaderNodeBump", Strength=0.7, Distance=0.05)
    l.new(fine.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


land.data.materials.append(bog_material())

# ---------------------------------------------------------------- the black water: peat-stained, mirror-still, with scum and duckweed
bpy.ops.mesh.primitive_plane_add(size=1, location=(CX, CY, WATER))
pool = bpy.context.object
pool.scale = (70, 60, 1)
wm_, wn, wl = mat("BlackWater")
wb = wn["Principled BSDF"]
wb.inputs["Base Color"].default_value = (0.006, 0.005, 0.003, 1)
wb.inputs["IOR"].default_value = 1.333
wtc = wn.new("ShaderNodeTexCoord")
scum = node(wn, "ShaderNodeTexNoise", Scale=3.5, Detail=8.0)
wl.new(wtc.outputs["Object"], scum.inputs["Vector"])
sm = node(wn, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.66})
wl.new(scum.outputs["Fac"], sm.inputs[0])
scol = wn.new("ShaderNodeMix")
scol.data_type = "RGBA"
scol.inputs["A"].default_value = (0.006, 0.005, 0.003, 1)
scol.inputs["B"].default_value = (0.05, 0.055, 0.012, 1)  # duckweed and bog scum, dull olive (not hostile green)
wl.new(sm.outputs[0], scol.inputs["Factor"])
wl.new(scol.outputs["Result"], wb.inputs["Base Color"])
srr = node(wn, "ShaderNodeMapRange", **{"To Min": 0.03, "To Max": 0.8})
wl.new(sm.outputs[0], srr.inputs[0])
wl.new(srr.outputs[0], wb.inputs["Roughness"])
rip = node(wn, "ShaderNodeTexNoise", Scale=40.0, Detail=2.0)
wl.new(wtc.outputs["Object"], rip.inputs["Vector"])
rb = node(wn, "ShaderNodeBump", Strength=0.02, Distance=0.01)
wl.new(rip.outputs["Fac"], rb.inputs["Height"])
wl.new(rb.outputs[0], wb.inputs["Normal"])
pool.data.materials.append(wm_)

# ---------------------------------------------------------------- materials special to the bog
DEADWOOD = simple_mat("DeadWood", (0.24, 0.23, 0.21, 1), 0.8, bump=0.6, bscale=20, var=0.5)  # bleached, barkless snags
BOGOAK = simple_mat("BogOak", (0.02, 0.016, 0.012, 1), 0.72, bump=0.8, bscale=14, var=0.4)  # black, wet, centuries in peat
RUNNERWOOD = simple_mat("Runner", (0.03, 0.022, 0.015, 1), 0.85, bump=0.6, bscale=14, var=0.5)  # matte, sunk in peat
PLANK = simple_mat("TogherPlank", (0.06, 0.045, 0.03, 1), 0.6, bump=0.8, bscale=12, var=0.6)
HURDLE = simple_mat("Hurdle", (0.09, 0.065, 0.04, 1), 0.75, bump=0.5, bscale=30, var=0.5)
COTTON = simple_mat("BogCotton", (0.55, 0.55, 0.52, 1), 0.9, var=0.2)
RUSHMAT = leaf_mat("Rush", [(0.0, (0.035, 0.05, 0.015, 1)), (1.0, (0.1, 0.085, 0.04, 1))], rough=0.5, trans=0.15)
MOLINIA = leaf_mat("MoorGrass", [(0.0, (0.22, 0.16, 0.08, 1)), (1.0, (0.32, 0.25, 0.13, 1))], rough=0.7, trans=0.2)  # winter straw tussocks
HEATHER = leaf_mat("Heather", [(0.0, (0.05, 0.025, 0.03, 1)), (1.0, (0.1, 0.05, 0.06, 1))], rough=0.8)

# ---------------------------------------------------------------- the wood closing round the clearing
print("growing trees")
OAKS = [grow_tree(100 + k, random.uniform(2.4, 3.6), random.uniform(0.34, 0.52), 1, 4, 40, leaf_size=(0.08, 0.13), ivy=random.choice((0, 0.6, 1.0)))
        for k in range(5)]
HOLLIES = [grow_tree(300 + k, random.uniform(1.4, 2.4), random.uniform(0.06, 0.1), 1, 3, 26, leaf_size=(0.05, 0.075),
                     crook=0.3, flat=0.1, ferns=False, holly=True) for k in range(3)]
SNAGS = []
for k in range(7):  # dead trees drowned when the bog rose: bleached, barkless, broken-topped
    me = grow_tree(500 + k, random.uniform(3.0, 5.0), random.uniform(0.14, 0.25), 1, 3, 0, ferns=False, crook=0.7, flat=0.2)
    me.materials[0] = DEADWOOD
    SNAGS.append(me)
random.seed(77)
TREES = []
tries = 0
while len(TREES) < 700 and tries < 40000:
    tries += 1
    x, y = random.uniform(-80, 80), random.uniform(-6, 140)
    r = ring(x, y)
    if r < 1.0 + 0.1 * nz(x, y, 0.2, 5.0):
        continue
    if y < 5 and abs(x) < 7:  # the camera stands at the wood's edge
        continue
    if track_dist(x, y) < 2.2:  # the gap the trackway leaves by
        continue
    sp = 2.6 if r < 1.6 else 4.0
    if any((x - tx) ** 2 + (y - ty) ** 2 < sp * sp for (tx, ty) in TREES[-250:]):
        continue
    TREES.append((x, y))
    place("Oak", random.choice(OAKS), (x, y, H(x, y)), random.uniform(0, 6.28), random.uniform(0.95, 1.5), 0.1)
for k in range(220):  # holly crowding the margin: the walls of the space
    a = random.uniform(0, 6.28)
    rr = random.uniform(1.0, 1.35)
    x, y = CX + math.cos(a) * RX * rr, CY + math.sin(a) * RY * rr
    if track_dist(x, y) < 2.0 or (y < 5 and abs(x) < 6):
        continue
    place("Holly", random.choice(HOLLIES), (x, y, H(x, y)), random.uniform(0, 6.28), random.uniform(1.0, 1.7), 0.12)
SNAGPOS = []
for k in range(14):  # snags standing in the bog itself
    for t_ in range(50):
        x, y = CX + random.uniform(-0.85, 0.85) * RX, CY + random.uniform(-0.8, 0.85) * RY
        if ring(x, y) < 0.9 and track_dist(x, y) > 2.0 and y > 6:
            break
    SNAGPOS.append((x, y))
    place("Snag", random.choice(SNAGS), (x, y, H(x, y) - 0.3), random.uniform(0, 6.28), random.uniform(0.6, 1.4), 0.35)

# ---------------------------------------------------------------- bog oak: black stumps and roots surfacing from the pools
random.seed(23)
for k in range(26):
    for t_ in range(60):
        x, y = CX + random.uniform(-0.9, 0.9) * RX, CY + random.uniform(-0.9, 0.9) * RY
        if ring(x, y) < 0.95 and H(x, y) < WATER + 0.1 and track_dist(x, y) > 1.5:
            break
    bm = bmesh.new()
    r0 = random.uniform(0.2, 0.45)
    hgt = random.uniform(0.2, 0.9)
    bm_tube(bm, [Vector((0, 0, -0.6)), Vector((0, 0, hgt * 0.5)), Vector((0, 0, hgt * 0.8)), Vector((random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), hgt))],
            [r0, r0 * 0.9, r0 * 0.7, r0 * 0.35], 18, 0, cap=True)  # a rotted, rounded top
    for rt in range(random.randint(3, 6)):  # roots sprawling flat into the water
        a = random.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), 0))
        L = random.uniform(0.8, 2.6)
        bm_tube(bm, [d * r0 * 0.6 + Vector((0, 0, 0.1)), d * (r0 + L * 0.4) + Vector((0, 0, 0.02)), d * (r0 + L) + Vector((0, 0, -0.12))],
                [r0 * 0.35, r0 * 0.22, r0 * 0.08], 7, 0)
    me = finish("BogOak", bm, [BOGOAK, SPORE])
    o = link_obj("BogOak", me)
    o.location = (x, y, WATER)
    o.rotation_euler.z = random.uniform(0, 6.28)
    if random.random() < 0.35:  # a few carry the Dusk's teal fungus
        for f_ in range(random.randint(4, 10)):
            a = random.uniform(0, 6.28)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4, radius=random.uniform(0.02, 0.045),
                                                 location=(x + math.cos(a) * r0 * 0.9, y + math.sin(a) * r0 * 0.9, WATER + random.uniform(0.05, hgt)))
            fo = bpy.context.object
            fo.scale.z = 0.45
            fo.data.materials.append(SPORE)

# ---------------------------------------------------------------- the togher: an old trackway of split oak planks on runners and
# hurdles of woven hazel, sagging into the bog, broken in places, posts marking it
random.seed(31)
STAKEW = simple_mat("Post", (0.08, 0.06, 0.04, 1), 0.7, bump=0.6, bscale=20, var=0.5)
L_total = sum((b - a).length for a, b in zip(TRACK[:-1], TRACK[1:]))
s_ = 0.4
seg_i, seg_s = 0, 0.0
while True:
    # walk along the polyline in plank steps
    while seg_i < len(TRACK) - 1 and seg_s > (TRACK[seg_i + 1] - TRACK[seg_i]).length:
        seg_s -= (TRACK[seg_i + 1] - TRACK[seg_i]).length
        seg_i += 1
    if seg_i >= len(TRACK) - 1:
        break
    a, b = TRACK[seg_i], TRACK[seg_i + 1]
    d = (b - a).normalized()
    p = a + d * seg_s
    side = Vector((-d.y, d.x, 0))
    gz = H(p.x, p.y)
    broken = 0.45 < noise.noise(Vector((p.x * 0.15, p.y * 0.15, 3.0))) + 0.3  # gaps where it has rotted away
    if not broken or random.random() < 0.2:
        w = random.uniform(1.4, 1.9)
        c = Vector((p.x, p.y, max(gz, WATER - 0.03) + 0.04)) + side * random.uniform(-0.08, 0.08)
        tilt = random.uniform(-0.08, 0.08)
        q0 = c - side * w * 0.5 + Vector((0, 0, tilt))
        q1 = c + side * w * 0.5 - Vector((0, 0, tilt))
        sweep("Plank", [q0, c + Vector((0, 0, random.uniform(-0.04, 0.0))), q1], random.uniform(0.18, 0.28), 0.06,
              Vector((0, 0, 1)), PLANK, jag=0.05, seed=int(s_ * 10))
    s_ += random.uniform(0.27, 0.34)
    seg_s += random.uniform(0.27, 0.34)
    if random.random() < 0.08:  # marker posts, leaning
        for sgn in (-1, 1):
            if random.random() < 0.6:
                bp_ = Vector((p.x, p.y, 0)) + side * sgn * random.uniform(1.0, 1.3)
                bz = H(bp_.x, bp_.y)
                tube("TogherPost", [Vector((bp_.x, bp_.y, bz - 0.4)), Vector((bp_.x + random.uniform(-0.15, 0.15), bp_.y + random.uniform(-0.15, 0.15), bz + random.uniform(0.4, 1.1)))],
                     random.uniform(0.04, 0.07), STAKEW, segs=7, taper=0.3)
# runners under the planks, showing at the gaps
for a, b in zip(TRACK[:-1], TRACK[1:]):
    d = (b - a).normalized()
    side = Vector((-d.y, d.x, 0))
    for sgn in (-1, 1):
        pts = []
        for t in range(9):
            q = a.lerp(b, t / 8).to_3d() + side * sgn * 0.55
            pts.append(Vector((q.x, q.y, max(H(q.x, q.y), WATER - 0.05) - 0.04)))
        tube("Runner", pts, 0.06, RUNNERWOOD, segs=6, seed=int(a.x * 10 + sgn))

# ---------------------------------------------------------------- ground cover: rushes, bog cotton, moor-grass tussocks, heather
GRASS = RUSHMAT
rushes = [grass_clump(f"Rush{k}", 46, 0.5, 1.15, 0.07, 700 + k) for k in range(4)]
GRASS = MOLINIA
tussocks = [grass_clump(f"Tussock{k}", 70, 0.25, 0.6, 0.12, 720 + k) for k in range(4)]


def cotton_clump(name, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    for k in range(rng.randint(6, 14)):
        base = Vector((rng.gauss(0, 0.06), rng.gauss(0, 0.06), 0))
        top = base + Vector((rng.gauss(0, 0.05), rng.gauss(0, 0.05), rng.uniform(0.25, 0.45)))
        bm_tube(bm, [base, base.lerp(top, 0.5) + Vector((0.01, 0, 0)), top], [0.0025, 0.002, 0.0015], 3, 0)
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=rng.uniform(0.018, 0.03), matrix=Matrix.Translation(top + Vector((0, 0, 0.015))))
        for f in bm.faces[-80:]:
            f.material_index = 1
    me = finish(name, bm, [RUSHMAT, COTTON])
    o = link_obj(name, me)
    o.location = (0, 0, -60)
    return o


def heather_clump(name, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    for k in range(40):
        p = Vector((rng.gauss(0, 0.12), rng.gauss(0, 0.12), 0))
        q = p + Vector((rng.gauss(0, 0.06), rng.gauss(0, 0.06), rng.uniform(0.15, 0.32)))
        bm_tube(bm, [p, q], [0.004, 0.002], 3, 0)
        for i in range(5):
            bm_quad_leaf(bm, p.lerp(q, rng.uniform(0.4, 1.0)), Vector((rng.gauss(0, 1), rng.gauss(0, 1), 0.6)).normalized(), Vector((0, 0, 1)), 0.012, 0.03, 1)
    me = finish(name, bm, [THORNBARK, HEATHER])
    o = link_obj(name, me)
    o.location = (0, 0, -60)
    return o


def bogw(x, y):
    """1 on the bog surface above the water, fading out into the wood."""
    return (1 - smooth(0.9, 1.1, ring(x, y))) * smooth(WATER + 0.02, WATER + 0.12, H(x, y)) * smooth(0.5, 1.2, track_dist(x, y))


print("ground cover")
scatter("Rushes", rushes, 45000, lambda x, y: bogw(x, y) * (0.3 + 0.7 * smooth(WATER + 0.25, WATER + 0.08, H(x, y))), ymax=50, xmax=34)  # thickest at the pool edges
scatter("Tussocks", tussocks, 30000, lambda x, y: bogw(x, y) * smooth(-0.1, 0.3, fbm(x, y, 0.3, 41.0)), ymax=50, xmax=34)
scatter("Cotton", [cotton_clump(f"Cotton{k}", 740 + k) for k in range(3)], 8000, lambda x, y: bogw(x, y) * smooth(0.25, 0.45, fbm(x, y, 0.25, 43.0)), ymax=50, xmax=34)  # in drifts, not sugar
scatter("Heather", [heather_clump(f"Heather{k}", 760 + k) for k in range(3)], 40000, lambda x, y: bogw(x, y) * smooth(WATER + 0.25, WATER + 0.4, H(x, y)), ymax=50, xmax=34)
ferns = [clump_asset(f"Fern{k}", "fern", 400 + k) for k in range(3)]
scatter("Ferns", ferns, 30000, lambda x, y: smooth(1.0, 1.15, ring(x, y)) * smooth(-0.2, 0.3, fbm(x, y, 0.15, 5.0)), ymax=110, xmax=70)
brk = [clump_asset(f"Bracken{k}", "bracken", 500 + k) for k in range(3)]
CAMXY = (0.2, 0.2)
near_cam = lambda x, y: smooth(3.0, 5.0, math.hypot(x - CAMXY[0], y - CAMXY[1]))  # nothing jagged right in the lens
scatter("Bracken", brk, 26000, lambda x, y: smooth(0.95, 1.1, ring(x, y)) * smooth(0.0, 0.5, fbm(x, y, 0.1, 9.0) + 0.2) * near_cam(x, y), ymax=110, xmax=70)
bram = [clump_asset(f"Bramble{k}", "bramble", 600 + k) for k in range(3)]
scatter("Brambles", bram, 16000, lambda x, y: smooth(0.95, 1.1, ring(x, y)) * smooth(0.1, 0.4, fbm(x, y, 0.2, 13.0) + 0.2) * near_cam(x, y), ymax=110, xmax=70)

# boulders under moss at the margins, a few erratics out on the islands
random.seed(12)
STONES = []
for k in range(8):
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
for k in range(160):
    a = random.uniform(0, 6.28)
    rr = random.uniform(0.92, 1.4) if k < 130 else random.uniform(0.2, 0.8)
    x, y = CX + math.cos(a) * RX * rr, CY + math.sin(a) * RY * rr
    if track_dist(x, y) < 1.2:
        continue
    s = random.uniform(0.3, 1.2)
    place("Boulder", random.choice(STONES), (x, y, H(x, y) - s * 0.3), random.uniform(0, 6.28), s, 0.3)

# thorn from the wood's edge reaching out over the bog
random.seed(41)
for k in range(30):
    a = random.uniform(0, 6.28)
    x, y = CX + math.cos(a) * RX * 1.02, CY + math.sin(a) * RY * 1.02
    if y < 3:
        continue
    inward = Vector((CX - x, CY - y, 0)).normalized()
    pts = wander(Vector((x, y, H(x, y))), inward, 18, 0.3, 0.3, 300 + k)
    thorn_cable(pts, random.uniform(0.04, 0.065), thorn_every=0.08, seed=300 + k)

# ---------------------------------------------------------------- what the bog has kept: a drowned deer, a sunk cross-slab, bones,
# a pilgrim's satchel on the planks, ravens on the snags, a heron in the shallows, and the Bog Body in the far pool
BONE = simple_mat("Bone", (0.26, 0.23, 0.17, 1), 0.6, bump=0.3, bscale=50, var=0.3)
HIDE = simple_mat("WetHide", (0.07, 0.045, 0.03, 1), 0.45, bump=0.5, bscale=30, var=0.5)
FEATHER = simple_mat("Feathers", (0.006, 0.006, 0.007, 1), 0.45, bump=0.3, bscale=80, var=0.3)
HERONMAT = simple_mat("HeronGrey", (0.22, 0.23, 0.25, 1), 0.7, bump=0.2, bscale=60, var=0.3)
SKIN = simple_mat("BogSkin", (0.045, 0.025, 0.012, 1), 0.3, bump=0.9, bscale=25, var=0.5)  # tanned black-brown by the peat
EYES = emissive("SluaghEyes", (0.714, 1.0, 0.227, 1), 4.0)  # hostile green #B6FF3A, Sluagh eyes only


def blob(name, c, s, m_, rot=(0, 0, 0), seg=16, rough=0.08):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=1.0)
    for vv in bm.verts:
        vv.co *= 1 + rough * noise.noise(vv.co * 3.0 + Vector(c) * 0.1)
    me = finish(name, bm, [m_])
    for p in me.polygons:
        p.use_smooth = True
    o = link_obj(name, me)
    o.location = c
    o.scale = s
    o.rotation_euler = rot
    return o


# drowned red deer half out of the water at an island edge: ribs and a hide, one antler up
DX, DY = 7.0, 13.0
dz = WATER
blob("DeerHide", (DX, DY, dz + 0.05), (0.75, 0.32, 0.22), HIDE, (0, 0.05, 0.4))
for k in range(7):  # ribs breaking through
    t = k / 6
    c = Vector((DX - 0.35 + t * 0.7, DY - 0.25 + t * 0.28, dz + 0.12))
    tube("Rib", [c + Vector((0, -0.18, -0.05)), c + Vector((0.02, -0.05, 0.16)), c + Vector((0.04, 0.12, 0.14))], 0.012, BONE, segs=5)
tube("Antler", [Vector((DX + 0.7, DY + 0.4, dz + 0.1)), Vector((DX + 0.85, DY + 0.5, dz + 0.55)), Vector((DX + 0.8, DY + 0.7, dz + 0.9))], 0.03, BONE, segs=6, taper=0.7)
tube("AntlerTine", [Vector((DX + 0.85, DY + 0.5, dz + 0.5)), Vector((DX + 1.05, DY + 0.45, dz + 0.72))], 0.018, BONE, segs=5, taper=0.7)
blob("DeerSkull", (DX + 0.72, DY + 0.38, dz + 0.06), (0.22, 0.1, 0.08), BONE, (0, 0, 0.6))
# a cross-slab sinking into the peat beside the track, leaning hard
bpy.ops.mesh.primitive_cube_add(size=1, location=(-3.2, 12.5, H(-3.2, 12.5) + 0.35))
cs = bpy.context.object
cs.scale = (0.45, 0.13, 1.2)
cs.rotation_euler = (0.45, 0.15, 0.3)
cs.data.materials.append(moss_bark("SlabBog", 0.5, 0.9))
# a pilgrim's satchel and staff dropped on the planks; a dark stain
blob("Satchel", (-1.6, 11.0, H(-1.6, 11.0) + 0.12), (0.2, 0.14, 0.12), SACKCLOTH, (0, 0.2, 0.7))
tube("DroppedStaff", [Vector((-2.4, 10.4, H(-2.4, 10.4) + 0.1)), Vector((-0.6, 11.6, H(-0.6, 11.6) + 0.08))], 0.02, PINE, segs=6)


def raven(c, ang):
    b_ = blob("Raven", c, (0.13, 0.07, 0.075), FEATHER, (0.2, 0, ang))
    h_ = blob("RavenHead", c + Vector((math.cos(ang) * 0.13, math.sin(ang) * 0.13, 0.06)), (0.05, 0.045, 0.045), FEATHER)
    tube("Beak", [c + Vector((math.cos(ang) * 0.17, math.sin(ang) * 0.17, 0.06)), c + Vector((math.cos(ang) * 0.24, math.sin(ang) * 0.24, 0.05))], 0.012, FEATHER, segs=5, taper=0.9)
    tube("Tail", [c - Vector((math.cos(ang) * 0.1, math.sin(ang) * 0.1, 0.02)), c - Vector((math.cos(ang) * 0.24, math.sin(ang) * 0.24, 0.07))], 0.025, FEATHER, segs=5, taper=0.6)


# ravens on the snags: find a branch top on two snags
for (sx, sy) in SNAGPOS[:3]:
    raven(Vector((sx + random.uniform(-0.3, 0.3), sy + random.uniform(-0.3, 0.3), H(sx, sy) + random.uniform(2.6, 3.6))), random.uniform(0, 6.28))
for k in range(3):  # and two on the deer
    raven(Vector((DX + random.uniform(-0.5, 0.5), DY + random.uniform(-0.3, 0.3), dz + 0.32)), random.uniform(0, 6.28))

# a grey heron standing in the shallows, neck drawn in
HX, HY = -9.5, 21.0
blob("HeronBody", (HX, HY, WATER + 0.62), (0.28, 0.12, 0.13), HERONMAT, (0, -0.35, 0.8))
tube("HeronNeck", [Vector((HX + 0.12, HY + 0.17, WATER + 0.7)), Vector((HX + 0.12, HY + 0.2, WATER + 0.86)), Vector((HX + 0.18, HY + 0.26, WATER + 0.93))], 0.035, HERONMAT, segs=6, taper=0.3)
blob("HeronHead", (HX + 0.2, HY + 0.28, WATER + 0.96), (0.055, 0.045, 0.045), HERONMAT)
tube("HeronBill", [Vector((HX + 0.24, HY + 0.32, WATER + 0.96)), Vector((HX + 0.38, HY + 0.46, WATER + 0.93))], 0.012, simple_mat("Bill", (0.25, 0.2, 0.08, 1), 0.5), segs=5, taper=0.9)
for o_ in (-0.05, 0.05):
    tube("HeronLeg", [Vector((HX + o_, HY, WATER - 0.2)), Vector((HX + o_ * 0.6, HY + 0.02, WATER + 0.55))], 0.01, simple_mat("Leg", (0.12, 0.1, 0.06, 1), 0.6), segs=4, taper=0.0)

# the Bog Body: a peat-black corpse standing waist deep in the far pool, a bog-oak post lashed across its back with hazel withies,
# head down, two hostile green points for eyes. Barely there in the mist.
BX, BY = 1.0, 18.0  # found by a camera ray-cast: in open water, unblocked, near the centre
bz = WATER - 0.55
torso = blob("BogBodyTorso", (BX, BY, bz + 0.95), (0.24, 0.17, 0.48), SKIN, (0.25, 0, 0.2), rough=0.18)
blob("BogBodyHead", (BX + 0.0, BY - 0.12, bz + 1.5), (0.11, 0.12, 0.13), SKIN, (0.5, 0, 0), rough=0.15)
for sgn in (-1, 1):  # long arms hanging to the water
    tube("BogArm", [Vector((BX + sgn * 0.22, BY - 0.02, bz + 1.28)), Vector((BX + sgn * 0.34, BY - 0.1, bz + 0.85)), Vector((BX + sgn * 0.3, BY - 0.2, bz + 0.45))], 0.05, SKIN, segs=7, taper=0.4)
tube("BogPost", [Vector((BX - 0.8, BY + 0.2, bz + 1.0)), Vector((BX + 0.9, BY + 0.25, bz + 1.45))], 0.11, BOGOAK, segs=9, taper=0.2)
for k in range(3):
    c = Vector((BX - 0.15 + k * 0.15, BY + 0.05, bz + 1.15 + k * 0.05))
    pts = [c + Vector((0.25 * math.cos(t / 10 * 6.28), 0.2 * math.sin(t / 10 * 6.28), 0.03 * t)) for t in range(11)]
    tube("Withy", pts, 0.012, HURDLE, segs=4)
for sgn in (-1, 1):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4, radius=0.012, location=(BX + sgn * 0.04, BY - 0.24, bz + 1.5))
    bpy.context.object.data.materials.append(EYES)

# a Kern's lantern far off through the gap: the way onward (fire, so orange is allowed)
gl = bpy.data.lights.new("FarFire", "POINT")
gl.energy = 120
gl.color = (1.0, 0.5, 0.18)
gl.shadow_soft_size = 0.3
link_obj("FarFire", gl).location = (0.5, 58.0, H(0.5, 58.0) + 1.0)
bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.09, location=(0.5, 58.0, H(0.5, 58.0) + 1.0))
bpy.context.object.data.materials.append(emissive("FireGlow", (1.0, 0.45, 0.12, 1), 12.0))

# ---------------------------------------------------------------- last light: a deep blue-violet sky, the sun long down,
# mist lying on the pools and thinning on the hummocks
world = bpy.data.worlds.new("LastLight")
sc.world = world
world.use_nodes = True
wnn, wll = world.node_tree.nodes, world.node_tree.links
bg = wnn["Background"]
gtc = wnn.new("ShaderNodeTexCoord")
gsep = wnn.new("ShaderNodeSeparateXYZ")
wll.new(gtc.outputs["Generated"], gsep.inputs[0])
grad = wnn.new("ShaderNodeValToRGB")
ge = grad.color_ramp.elements
ge[0].position, ge[0].color = 0.5, (0.11, 0.085, 0.09, 1)  # faint rose-grey glow at the horizon, where the sun went
ge[1].position, ge[1].color = 0.75, (0.018, 0.025, 0.05, 1)  # deep blue overhead
e = ge.new(0.58)
e.color = (0.05, 0.055, 0.08, 1)
wll.new(gsep.outputs["Z"], grad.inputs[0])
cl_ = wnn.new("ShaderNodeTexNoise")
cl_.inputs["Scale"].default_value = 3.0
cl_.inputs["Detail"].default_value = 8.0
wll.new(gtc.outputs["Generated"], cl_.inputs["Vector"])
cm = wnn.new("ShaderNodeMix")
cm.data_type = "RGBA"
cm.blend_type = "MULTIPLY"
cm.inputs["Factor"].default_value = 0.5
wll.new(grad.outputs[0], cm.inputs["A"])
wll.new(cl_.outputs["Color"], cm.inputs["B"])
wll.new(cm.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "2.6"))

bpy.ops.mesh.primitive_cube_add(size=1, location=(CX, CY + 10, 3.0))
fog = bpy.context.object
fog.scale = (160, 160, 10)
fm, fn2, fl2 = mat("BogMist")
fn2.remove(fn2["Principled BSDF"])
fv = fn2.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.72, 0.76, 0.82, 1)
fv.inputs["Anisotropy"].default_value = 0.3
ft = fn2.new("ShaderNodeTexCoord")
fs = fn2.new("ShaderNodeSeparateXYZ")
fl2.new(ft.outputs["Object"], fs.inputs[0])
# object Z -0.5..0.5 is world z -2..8: dense from the water to about knee height, then a thin haze
fzz = node(fn2, "ShaderNodeMapRange", **{"From Min": -0.27, "From Max": -0.16, "To Min": 0.07, "To Max": 0.004})
fl2.new(fs.outputs["Z"], fzz.inputs[0])
fnz = node(fn2, "ShaderNodeTexNoise", Scale=9.0, Detail=4.0)
fl2.new(ft.outputs["Object"], fnz.inputs["Vector"])
fnm = node(fn2, "ShaderNodeMapRange", **{"From Min": 0.42, "From Max": 0.62, "To Min": 0.0, "To Max": 1.6})
fl2.new(fnz.outputs["Fac"], fnm.inputs[0])
fmul = node(fn2, "ShaderNodeMath")
fmul.operation = "MULTIPLY"
fl2.new(fzz.outputs[0], fmul.inputs[0])
fl2.new(fnm.outputs[0], fmul.inputs[1])
fsc = node(fn2, "ShaderNodeMath")
fsc.operation = "MULTIPLY"
fsc.inputs[1].default_value = float(os.environ.get("FOG", "1.0"))
fl2.new(fmul.outputs[0], fsc.inputs[0])
fl2.new(fsc.outputs[0], fv.inputs["Density"])
fl2.new(fv.outputs[0], fn2["Material Output"].inputs["Volume"])
fl2.new(fn2.new("ShaderNodeBsdfTransparent").outputs[0], fn2["Material Output"].inputs["Surface"])
fog.data.materials.append(fm)
fog.visible_shadow = False

moon = bpy.data.lights.new("Afterglow", "SUN")  # what is left of the day, low behind the far trees
moon.energy = float(os.environ.get("SUN", "0.35"))
moon.angle = math.radians(12)
moon.color = (0.75, 0.72, 0.85)
link_obj("Afterglow", moon).rotation_euler = (math.radians(84), 0, math.radians(185))

# ---------------------------------------------------------------- camera: stepping out of the trees onto the first planks
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
co.location = (0.2, 0.2, H(0.2, 0.2) + 1.62)
target = Vector((1.0, 28.0, -1.2))
cam.lens = 20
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
sc.cycles.volume_step_rate = float(os.environ.get("VSTEP", "2"))
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "1.9"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
