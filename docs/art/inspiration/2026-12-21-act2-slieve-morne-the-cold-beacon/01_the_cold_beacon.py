"""Slieve Morne, Act 2: the cold beacon on the Gap, and the way down the far side to Barrowdeep and Dunkeel.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_the_cold_beacon.py -- out.png 48            (CAM=beacon, the default)
  CAM=over python 01_the_cold_beacon.py -- out.png 48   (02, over the Gap)
  python snow_post.py out.png 01_the_cold_beacon.jpg    (falling snow, grade, grain)
Env: CAM=beacon|over, PCT=50 for half-size tests, VEG=1.0 scales vegetation, NORENDER=1 builds only.

The land is one function H(x, y): a broad col (y ~ 0) between two rounded granite summits, the approach
valley falling south behind the camera, and a U-shaped glacial valley falling north to a lough, the
passage-tomb hill of Barrowdeep and the crag of Dunkeel. Snow, peat and road masks are computed per
vertex from the land's shape (hollows, gullies, flat shoulders), never stamped by a repeating texture.
"""
import math, os, random, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector, Euler, Matrix, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/cold_beacon.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "beacon")
VEG = float(os.environ.get("VEG", "1.0"))
random.seed(1594)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

# ================================================================ helpers (shared with the PR 93 Slieve Morne scene)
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
    st.distribution = "RAND"  # the default jittered layout lines instances up in rows on coarse meshes
    st.use_modifier_stack = True
    ps.vertex_group_density = name
    ps.seed = len(obj.particle_systems) * 7
    return ps



# ================================================================ the land
# The col (bearna) is at the origin, height 0. North (+Y) is the way onward, south (-Y) the road up from Act 2's start.
BEA = Vector((-22.0, 22.0, 0.0))     # the beacon tower on a low knoll on the col
HUT = Vector((-4.0, 31.0, 0.0))     # the court's watch hut, roof fallen, something in the doorway
WALL_Y = 38.0                        # the court's toll wall across the Gap
DRIFT = Vector((-1.5, -3.0, 0.0))
WOLVES = ((-1.2, -2.2), (-4.6, 0.8), (-9.5, 3.5), (24.0, 44.0), (30.0, 47.5))  # two in the foreground drift, three on the rim of the col    # a snow-filled hollow in the foreground of 01, wolf tracks across it
PONY = Vector((0.0, 81.0, 0.0))  # x set beside the road once rx() exists     # a dead pony on the road down the far side, wolf-eaten
LOUGH = Vector((150.0, 1600.0, 0.0))
BARROW = Vector((-330.0, 1050.0, 0.0))  # Barrowdeep: passage-tomb cairns on a hill above the valley
DUNKEEL = Vector((330.0, 2350.0, 0.0))  # Dunkeel: the hold on its crag, the Lord Marshal's seat


def vc(y):  # centre line of the valleys
    return 0.0 if y < 200 else 130.0 * smooth(200.0, 1500.0, y)


def rx(y):  # the old road: up the south valley, through the gate, then S-bends down the far side
    if y < 60:
        return 6.0 + 4.0 * math.sin(y / 37.0)
    bend = smooth(60.0, 200.0, y) * (1 - smooth(1150.0, 1400.0, y))
    return 6.0 + 4.0 * math.sin(60 / 37.0) * (1 - smooth(60, 120, y)) + vc(y) + 38.0 * math.sin((y - 60.0) / 75.0) * bend


PONY.x = rx(81.0) + 2.4


def prof(y):  # height along the valleys
    if y < 0:
        return 0.105 * y * smooth(0.0, -140.0, y) - 0.002 * y * (1 - smooth(0.0, -140.0, y))
    if y < 60:
        return -0.01 * y
    t = min(1.0, (y - 60.0) / 1400.0)
    return -0.6 - smooth(45.0, 110.0, y) * 265.0 * (1 - (1 - t) ** 1.8) - 8.0 * smooth(1450.0, 3500.0, y)  # a lip at the col, then a steep corrie head easing to the floor


def halfw(y):
    if y < 0:
        return 95.0 - 0.35 * y
    return 95.0 + 300.0 * smooth(100.0, 1300.0, y)


PEAKS = ((-480.0, 260.0, 235.0, 300.0), (540.0, -110.0, 205.0, 320.0), (760.0, 620.0, 230.0, 420.0),
         (-820.0, 900.0, 250.0, 480.0), (-900.0, -700.0, 200.0, 500.0), (900.0, -900.0, 190.0, 520.0),
         (1300.0, 2100.0, 300.0, 700.0), (-1300.0, 2400.0, 290.0, 700.0), (700.0, 5600.0, 480.0, 1500.0),
         (-1700.0, 5000.0, 500.0, 1400.0), (2700.0, 4600.0, 470.0, 1500.0), (-3200.0, 7600.0, 560.0, 2000.0), (1800.0, 8200.0, 600.0, 2100.0))


def colmask(x, y):
    return (1 - smooth(100.0, 190.0, abs(x))) * (1 - smooth(70.0, 170.0, abs(y - 18.0)))


def keepmask(x, y):
    """1 where peat hags may form; 0 on the road, round the tower knoll, the hut, the wall and the foreground hollow."""
    k = smooth(2.5, 5.0, abs(x - rx(y)))
    k *= smooth(9.0, 14.0, math.hypot(x - BEA.x, y - BEA.y))
    k *= smooth(6.0, 10.0, math.hypot(x - HUT.x, y - HUT.y))
    k *= smooth(2.5, 5.0, abs(y - WALL_Y - 3.0 * math.sin(x / 25.0)))
    k *= smooth(7.0, 11.0, math.hypot(x - DRIFT.x, y - DRIFT.y))
    return k


def H_raw(x, y, fine=2):
    """fine: 0 far land, 1 middle distance, 2 near ground (adds the hags and the small hummocks)."""
    d = abs(x - vc(y))
    w = halfw(y)
    h = prof(y) + 215.0 * smooth(w, w + 820.0, d) ** 1.25
    for (px, py, amp, sg) in PEAKS:
        r2 = ((x - px) ** 2 + (y - py) ** 2) / (sg * sg)
        if r2 < 9:
            h += amp * math.exp(-r2) * (0.9 + 0.12 * fbm(x, y, 0.004, px * 0.01, 3))
    # broad granite relief: rounded shoulders, shallow gullies (low ridged amplitude keeps the tops round)
    up = smooth(35.0, 110.0, h - prof(y))
    h += up * (22.0 * fbm(x, y, 0.0022, 3.0, 4) + 9.0 * (ridged(x, y, 0.006, 4.0, 4) - 1.3))
    # granite outcrop steps along the slopes: short scarps of bare rock, not cliffs
    h += up * 2.2 * smooth(0.2, 0.55, fbm(x, y, 0.012, 27.0, 3) + 0.25 * nz(x, y, 0.07, 29.0)) * (0.6 + 0.4 * nz(x, y, 0.05, 28.0))
    # gullies down the shoulders: snow lies in these
    h -= up * 6.0 * smooth(0.55, 0.9, 1 - abs(nz(x * 0.5, y, 0.009, 9.0)) * 2.2)
    # the far range beyond Dunkeel: deeper Slieve Morne, higher and whiter, where the act goes next
    if y > 3500:
        h += 330.0 * math.exp(-((y - 6800.0) / 1500.0) ** 2) * (0.8 + 0.25 * fbm(x, y, 0.0006, 31.0, 3))
    # Barrowdeep hill and Dunkeel crag
    rb = math.hypot(x - BARROW.x, y - BARROW.y)
    h += 70.0 * math.exp(-(rb / 170.0) ** 2)
    rd = math.hypot((x - DUNKEEL.x) * 0.85, (y - DUNKEEL.y) * 1.1)
    if rd < 600:
        h += 34.0 * math.exp(-(rd / 190.0) ** 2)  # the swell the crag stands on; the crag itself is built from rock masses below
    # the lough's basin
    rl = math.hypot((x - LOUGH.x) / 1.7, y - LOUGH.y) + 35.0 * nz(x, y, 0.008, 23.0)
    h -= 9.0 * (1 - smooth(60.0, 150.0, rl))
    # valley floor: drumlins of moraine, hummocky bog
    h += (1 - up) * (2.6 * fbm(x, y, 0.011, 2.0, 4))
    if fine >= 1:
        h += 0.9 * fbm(x, y, 0.06, 3.0, 3)
    if fine >= 2:
        cm = colmask(x, y)
        if cm > 0.001:
            hag = smooth(0.02, 0.09, fbm(x, y, 0.028, 5.0, 4) + 0.22 * nz(x, y, 0.13, 6.0))
            h += 1.15 * hag * cm * keepmask(x, y)
            # the tower knoll
        h += 1.6 * (1 - smooth(4.0, 15.0, math.hypot(x - BEA.x, y - BEA.y)))
        h += 0.2 * fbm(x, y, 0.4, 4.0, 3) + 0.05 * nz(x, y, 2.6, 5.0)
        # the foreground hollow, drifted with snow
        h -= 0.4 * (1 - smooth(1.0, 5.5, math.hypot((x - DRIFT.x) * 0.8, y - DRIFT.y) + 1.5 * nz(x, y, 0.35, 8.0)))
        # the road: a trodden hollow with two ruts
        dr = abs(x - rx(y))
        h -= 0.25 * (1 - smooth(0.7, 2.3, dr))
        h -= 0.06 * (1 - smooth(0.0, 0.22, abs(dr - 0.72)))
    return h


C0 = H_raw(0.0, 0.0, 0)


def H(x, y, fine=2):
    return H_raw(x, y, fine) - C0


# wolf tracks: a pack trotted through the hollow in front of the camera, down off the shoulder
TRACKS = []
random.seed(77)
for lane, (ox, oy, ang0) in enumerate(((-13.0, 6.5, -0.55), (-12.0, 8.5, -0.62), (-14.5, 4.0, -0.48))):
    p = Vector((ox, oy, 0))
    ang = ang0
    for k in range(64):
        ang += random.uniform(-0.06, 0.06)
        dirv = Vector((math.cos(ang), math.sin(ang), 0))
        side = Vector((-dirv.y, dirv.x, 0))
        for s_ in (-1, 1):
            q = p + side * s_ * 0.07 + dirv * (0.06 if s_ > 0 else 0)
            TRACKS.append((q.x, q.y, ang))
        p = p + dirv * random.uniform(0.62, 0.72)
TRACKS_NP = np.array([(t[0], t[1]) for t in TRACKS])


def track_depth(x, y):
    d2 = (TRACKS_NP[:, 0] - x) ** 2 + (TRACKS_NP[:, 1] - y) ** 2
    i = int(np.argmin(d2))
    if d2[i] > 0.04:
        return 0.0
    tx, ty, ang = TRACKS[i]
    dx, dy = x - tx, y - ty
    u = dx * math.cos(ang) + dy * math.sin(ang)
    v = -dx * math.sin(ang) + dy * math.cos(ang)
    pad = math.exp(-((u / 0.045) ** 2 + (v / 0.04) ** 2))
    toes = sum(math.exp(-(((u - 0.06) / 0.018) ** 2 + ((v - o) / 0.016) ** 2)) for o in (-0.03, -0.01, 0.01, 0.03))
    return 0.06 * pad + 0.04 * toes


def build_grid(name, X0, X1, Y0, Y1, NX, NY, fine, sink=None, sink_d=2.5, py=1.0, extra=None):
    xs = np.linspace(X0, X1, NX + 1)
    t = np.linspace(0.0, 1.0, NY + 1)
    ys = Y0 + (Y1 - Y0) * t ** py
    Z = np.empty((NY + 1, NX + 1), dtype=np.float64)
    for j, y in enumerate(ys):
        y = float(y)
        for i, x in enumerate(xs):
            x = float(x)
            z = H(x, y, fine)
            if extra:
                z -= extra(x, y)
            Z[j, i] = z
    X, Y = np.meshgrid(xs, ys)
    Zs = Z.copy()
    if sink:
        m = (X > sink[0]) & (X < sink[1]) & (Y > sink[2]) & (Y < sink[3])
        Zs[m] -= sink_d
    verts = np.stack([X, Y, Zs], -1).reshape(-1, 3).astype(np.float32)
    jj, ii = np.meshgrid(np.arange(NY), np.arange(NX), indexing="ij")
    a = (jj * (NX + 1) + ii).ravel()
    faces = np.stack([a, a + 1, a + NX + 2, a + NX + 1], -1).astype(np.int32)
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", verts.ravel())
    me.loops.add(faces.size)
    me.loops.foreach_set("vertex_index", faces.ravel())
    me.polygons.add(len(faces))
    me.polygons.foreach_set("loop_start", np.arange(0, faces.size, 4, dtype=np.int32))
    me.update()
    me.polygons.foreach_set("use_smooth", np.ones(len(faces), dtype=bool))
    o = link_obj(name, me)
    return o, X, Y, Z


def set_attr(obj, name, arr):
    a = obj.data.attributes.new(name, "FLOAT", "POINT")
    a.data.foreach_set("value", np.clip(arr, 0.0, 1.0).astype(np.float32).ravel())


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def masks(obj, X, Y, Z, k_small, k_big, near=False):
    """Snow lies in hollows and gullies and on flatter, higher ground; none on steep faces or the trodden road.
    Peat shows on the steep cut faces of the hags."""
    dx = float(X[0, 1] - X[0, 0])
    gy, gx = np.gradient(Z, axis=(0, 1))
    dyv = np.gradient(Y, axis=0)
    slope = np.hypot(gx / dx, gy / np.maximum(dyv, 1e-6))

    def lap(k):
        P = np.pad(Z, k, mode="edge")
        return (P[2 * k:, k:-k] + P[:-2 * k, k:-k] + P[k:-k, 2 * k:] + P[k:-k, :-2 * k]) / 4.0 - Z
    conc = lap(k_small) * (3.0 if near else 0.1) + lap(k_big) * (0.45 if near else 0.025)
    big = np.vectorize(lambda x, y: fbm(x, y, 0.0045, 21.0, 4))(X, Y) if not near else np.vectorize(lambda x, y: fbm(x, y, 0.02, 21.0, 4))(X, Y)
    elev = np.clip(Z, -300, 400)
    # near ground: drifts and patches; the hills: snow caps follow height and gullies, never blotches
    score = (0.12 + 0.0032 * elev + conc + 0.55 * big) if near else (0.02 + 0.0031 * elev + conc + 0.2 * big)
    if near:
        score += 0.55 * (1 - ss(1.0, 6.0, np.hypot((X - DRIFT.x) * 0.8, Y - DRIFT.y)))
        # drifts banked on the lee (south) side of the toll wall and round the tower foot
        wl = WALL_Y + 3.0 * np.sin(X / 25.0)
        score += 0.45 * ss(-6.0, -1.0, Y - wl) * (1 - ss(-1.0, 0.5, Y - wl))
        score += 0.5 * (1 - ss(6.0, 11.0, np.hypot(X - BEA.x, Y - BEA.y)))
    score -= 1.4 * ss(0.55, 1.0, slope)
    score -= 0.5 * (1 - ss(60.0, 120.0, np.hypot(X - DUNKEEL.x, Y - DUNKEEL.y)))
    dxr = np.abs(X - np.vectorize(rx)(Y))
    road = (1 - ss(0.8, 1.6, dxr)) * (0.15 + 0.85 * ss(0.22, 0.42, dxr)) if near else (1 - ss(0.8, 1.6, dxr))  # grass grows on the crown
    snow = ss(0.42, 0.62, score) * (1 - 0.75 * road)
    snow = snow * (0.35 + 0.65 * ss(-260.0, -120.0, Z))  # less lying snow down on the far valley floor
    set_attr(obj, "snow", snow)
    set_attr(obj, "road", road)
    if near:
        peat = ss(0.4, 0.8, slope) * (1 - ss(20, 60, Z))
        set_attr(obj, "peat", peat)
        pud = ss(0.05, 0.2, np.vectorize(lambda x, y: fbm(x, y, 0.5, 61.0, 3))(X, Y))
        rut = 1 - ss(0.1, 0.3, np.abs(np.abs(X - np.vectorize(rx)(Y)) - 0.72))
        wet = np.maximum(road * (0.08 + 0.7 * pud * rut), ss(0.02, 0.12, lap(3)) * 0.8)
        set_attr(obj, "wet", wet)
    return snow, slope, road


# meshes, finest last; each coarser mesh is sunk under the finer one where they overlap
FORE = (-12.0, 11.0, -11.0, 9.0)
NEAR = (-120.0, 75.0, -50.0, 150.0)
MIDN = (-520.0, 420.0, -420.0, 700.0)
print("building land...")
fore, fX, fY, fZ = build_grid("ForeSnow", FORE[0], FORE[1], FORE[2], FORE[3], 460, 400, 2, extra=track_depth)
near, nX, nY, nZ = build_grid("NearCol", NEAR[0], NEAR[1], NEAR[2], NEAR[3], 760, 800, 2,
                              sink=(FORE[0] + 0.4, FORE[1] - 0.4, FORE[2] + 0.4, FORE[3] - 0.4), sink_d=0.6)
midn, mX, mY, mZ = build_grid("MidSlopes", MIDN[0], MIDN[1], MIDN[2], MIDN[3], 640, 760, 1,
                              sink=(NEAR[0] + 1.5, NEAR[1] - 1.5, NEAR[2] + 1.5, NEAR[3] - 1.5))
far, FX, FY, FZ = build_grid("FarLand", -4000.0, 4000.0, -3000.0, 9000.0, 700, 900, 0,
                             sink=(MIDN[0] + 6, MIDN[1] - 6, MIDN[2] + 6, MIDN[3] - 6), sink_d=4.0, py=1.0)
print("masks...")
fsnow, _, _ = masks(fore, fX, fY, fZ, 6, 40, near=True)
nsnow, nslope, nroad = masks(near, nX, nY, nZ, 4, 20, near=True)
msnow, mslope, _ = masks(midn, mX, mY, mZ, 3, 10)
masks(far, FX, FY, FZ, 2, 6)


def ground_material(name, far=1.0):
    """Winter blanket bog: straw moor grass, purple-brown heather, red and green sphagnum, black peat hags;
    pink-grey granite and scree on the shoulders; snow from the per-vertex mask, edges broken by noise."""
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
        for key, v in (("A", a), ("B", bcol)):
            if isinstance(v, tuple):
                x.inputs[key].default_value = v
            else:
                l.new(v, x.inputs[key])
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

    def attr(nm):
        a = n.new("ShaderNodeAttribute")
        a.attribute_name = nm
        return a.outputs["Fac"]

    def math_(op, a, b_):
        x = n.new("ShaderNodeMath")
        x.operation = op
        for k, v in enumerate((a, b_)):
            if isinstance(v, float):
                x.inputs[k].default_value = v
            else:
                l.new(v, x.inputs[k])
        return x.outputs[0]

    n1, n2, n3 = noise_at(0.3 * far, 8, 0.0), noise_at(1.6 * far, 6, 3.0), noise_at(8.0 * far, 4, 7.0)
    nfar = noise_at(0.004, 8, 9.0)
    straw = mix((0.34, 0.25, 0.12, 1), (0.52, 0.41, 0.22, 1), n3.outputs["Fac"])
    heather = mix((0.085, 0.055, 0.055, 1), (0.16, 0.095, 0.095, 1), n3.outputs["Fac"])
    bog = mix(straw, heather, mr(n1.outputs["Fac"], 0.46 - 0.03 * (far < 0.5), 0.56 + 0.04 * (far < 0.5), 0.0, 1.0 - 0.2 * (far < 0.5)))
    sph_r = mix((0.25, 0.065, 0.045, 1), (0.34, 0.13, 0.06, 1), n3.outputs["Fac"])
    sph_g = mix((0.13, 0.16, 0.05, 1), (0.24, 0.27, 0.09, 1), n3.outputs["Fac"])
    sph = mix(sph_r, sph_g, mr(n2.outputs["Fac"], 0.45, 0.55))
    bog = mix(bog, sph, mr(n2.outputs["Fac"], 0.63, 0.69))
    # far hills: big patches of bleached grass and dark heather, so distant slopes are never one tone
    bog = mix(bog, (0.12, 0.08, 0.07, 1), mr(nfar.outputs["Fac"], 0.4, 0.68, 0.0, 0.45))
    # granite and scree on steeper faces
    slope = mr(nsep.outputs["Z"], 0.86, 0.62)
    gnz = noise_at(0.05, 8, 11.0)
    gran = mix((0.15, 0.13, 0.125, 1), (0.38, 0.33, 0.31, 1), gnz.outputs["Fac"])
    gran = mix(gran, (0.34, 0.3, 0.17, 1), mr(noise_at(3.0, 4, 13.0).outputs["Fac"], 0.58, 0.7, 0.0, 0.45))
    scree = mix((0.2, 0.18, 0.17, 1), (0.3, 0.28, 0.26, 1), noise_at(25.0, 3, 15.0).outputs["Fac"])
    rock = mix(scree, gran, mr(noise_at(0.15, 6, 16.0).outputs["Fac"], 0.45, 0.6))
    out = mix(bog, rock, slope)
    dkv = n.new("ShaderNodeVectorMath")
    dkv.operation = "DISTANCE"
    dkv.inputs[1].default_value = (DUNKEEL.x, DUNKEEL.y, -200.0)
    l.new(geo.outputs["Position"], dkv.inputs[0])
    out = mix(out, (0.05, 0.05, 0.055, 1), mr(dkv.outputs["Value"], 140.0, 70.0, 0.0, 0.85))
    # peat: black-brown faces of the hags, fibrous banding
    peat = mix((0.035, 0.022, 0.014, 1), (0.07, 0.042, 0.026, 1), noise_at(4.0, 8, 23.0).outputs["Fac"])
    fib = n.new("ShaderNodeMapping")
    fib.inputs["Scale"].default_value = (3.0, 3.0, 14.0)  # fibres and roots lie in layers in the peat
    l.new(tc.outputs["Object"], fib.inputs[0])
    fibn = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=10.0, Roughness=0.7)
    l.new(fib.outputs[0], fibn.inputs["Vector"])
    peat = mix(peat, (0.1, 0.07, 0.045, 1), mr(fibn.outputs["Fac"], 0.55, 0.75, 0.0, 0.35))
    out = mix(out, peat, attr("peat"))
    mud = mix((0.07, 0.05, 0.035, 1), (0.15, 0.115, 0.08, 1), noise_at(2.0, 8, 29.0).outputs["Fac"])
    mud = mix(mud, (0.16, 0.15, 0.14, 1), mr(noise_at(30.0, 2, 30.0).outputs["Fac"], 0.66, 0.72, 0.0, 0.7))  # grit and small stones
    out = mix(out, mud, mr(attr("road"), 0.2, 0.9))
    # snow: per-vertex mask, edge broken by two noise scales so grass pokes through thin cover
    sn = math_("ADD", attr("snow"), mr(noise_at(2.2, 6, 31.0).outputs["Fac"], 0.3, 0.7, -0.28, 0.28))
    sn = math_("ADD", sn, mr(noise_at(14.0, 3, 33.0).outputs["Fac"], 0.3, 0.7, -0.1, 0.1))
    snowf = mr(sn, 0.45, 0.62)
    snowc = mix((0.6, 0.63, 0.68, 1), (0.78, 0.8, 0.84, 1), noise_at(1.2, 4, 35.0).outputs["Fac"])
    out = mix(out, snowc, snowf)
    wetm = attr("wet")
    out = mix(out, (0.0, 0.0, 0.0, 1), mr(wetm, 0.0, 1.0, 0.0, 0.3), "MULTIPLY")
    rgh = mr(wetm, 0.0, 1.0, 0.88, 0.3)
    rgh = mix(rgh, (0.55, 0.55, 0.55, 1), snowf)
    l.new(out, b.inputs["Base Color"])
    rr = n.new("ShaderNodeRGBToBW")
    l.new(rgh, rr.inputs[0])
    l.new(rr.outputs[0], b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.35
    # a touch of subsurface in the snow so it is never chalk-flat
    l.new(snowf, b.inputs["Subsurface Weight"])
    b.inputs["Subsurface Radius"].default_value = (0.05, 0.06, 0.08)
    b.inputs["Subsurface Scale"].default_value = 0.05
    # wind ripples (sastrugi) in the snow, and lumps where it lies over tussocks
    rip = node(n, "ShaderNodeTexWave", Scale=1.3, Distortion=6.0, **{"Detail": 6.0, "Detail Scale": 2.0})
    rip.wave_profile = "SAW"
    l.new(tc.outputs["Object"], rip.inputs["Vector"])
    lump = noise_at(3.5, 4, 37.0)
    sh = math_("ADD", math_("MULTIPLY", rip.outputs["Fac"], 0.35), lump.outputs["Fac"])
    hgt = mix(n2.outputs["Fac"], sh, snowf)
    hb_ = n.new("ShaderNodeRGBToBW")
    l.new(hgt, hb_.inputs[0])
    bp = node(n, "ShaderNodeBump", Strength=0.45, Distance=0.04)
    l.new(hb_.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


GROUND = ground_material("Ground")
for o in (fore, near):
    o.data.materials.append(GROUND)
midn.data.materials.append(ground_material("GroundMid", 0.35))
far.data.materials.append(ground_material("GroundFar", 0.06))

# ================================================================ granite
def granite_material(name, snowcap=False, pink=1.0, dark=1.0):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    oi = n.new("ShaderNodeObjectInfo")
    mp = n.new("ShaderNodeMapping")
    l.new(tc.outputs["Object"], mp.inputs[0])
    l.new(oi.outputs["Random"], mp.inputs["Location"])
    speck = node(n, "ShaderNodeTexVoronoi", Scale=120.0)
    l.new(mp.outputs[0], speck.inputs["Vector"])
    g = node(n, "ShaderNodeTexNoise", Scale=2.0, Detail=10.0, Roughness=0.7)
    l.new(mp.outputs[0], g.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.13 * dark, 0.11 * dark, 0.105 * dark, 1)
    ramp.color_ramp.elements[1].color = (0.335 * pink * dark, 0.305 * dark, 0.285 * dark, 1)  # pink-grey Mourne granite
    l.new(g.outputs["Fac"], ramp.inputs[0])
    # per-stone tone shift, so no two blocks match
    hsv = n.new("ShaderNodeHueSaturation")
    vmr = node(n, "ShaderNodeMapRange", **{"To Min": 0.72, "To Max": 1.25})
    l.new(oi.outputs["Random"], vmr.inputs[0])
    l.new(vmr.outputs[0], hsv.inputs["Value"])
    l.new(ramp.outputs[0], hsv.inputs["Color"])
    sp = n.new("ShaderNodeMix")
    sp.data_type = "RGBA"
    sp.inputs["B"].default_value = (0.035, 0.035, 0.04, 1)  # biotite flecks
    smr = node(n, "ShaderNodeMapRange", **{"From Min": 0.12, "From Max": 0.04, "To Max": 0.75})
    l.new(speck.outputs["Distance"], smr.inputs[0])
    l.new(smr.outputs[0], sp.inputs["Factor"])
    l.new(hsv.outputs[0], sp.inputs["A"])
    # lichen crusts: mustard (Rhizocarpon-like yellow-green kept dull), pale grey-green, never hostile green
    lic = node(n, "ShaderNodeTexNoise", Scale=5.0, Detail=8.0, Roughness=0.7)
    l.new(mp.outputs[0], lic.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.64, "To Max": 0.85})
    l.new(lic.outputs["Fac"], lm.inputs[0])
    lc = n.new("ShaderNodeMix")
    lc.data_type = "RGBA"
    lc.inputs["A"].default_value = (0.45, 0.46, 0.4, 1)
    lc.inputs["B"].default_value = (0.43, 0.35, 0.12, 1)
    lcn = node(n, "ShaderNodeTexNoise", Scale=1.5, Detail=2.0)
    l.new(mp.outputs[0], lcn.inputs["Vector"])
    l.new(lcn.outputs["Fac"], lc.inputs["Factor"])
    lmix = n.new("ShaderNodeMix")
    lmix.data_type = "RGBA"
    l.new(lm.outputs[0], lmix.inputs["Factor"])
    l.new(sp.outputs["Result"], lmix.inputs["A"])
    l.new(lc.outputs["Result"], lmix.inputs["B"])
    out = lmix.outputs["Result"]
    geo = n.new("ShaderNodeNewGeometry")
    nsep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], nsep.inputs[0])
    # rain streaks: dark vertical stains down the faces
    st = node(n, "ShaderNodeTexNoise", Scale=1.0, Detail=4.0)
    smp = n.new("ShaderNodeMapping")
    smp.inputs["Scale"].default_value = (9.0, 9.0, 0.6)
    l.new(mp.outputs[0], smp.inputs[0])
    l.new(smp.outputs[0], st.inputs["Vector"])
    stm = node(n, "ShaderNodeMapRange", **{"From Min": 0.55, "From Max": 0.75, "To Max": 0.45})
    l.new(st.outputs["Fac"], stm.inputs[0])
    sm2 = n.new("ShaderNodeMix")
    sm2.data_type = "RGBA"
    sm2.blend_type = "MULTIPLY"
    sm2.inputs["B"].default_value = (0.45, 0.42, 0.4, 1)
    l.new(stm.outputs[0], sm2.inputs["Factor"])
    l.new(out, sm2.inputs["A"])
    out = sm2.outputs["Result"]
    if snowcap:  # snow only on upward faces, broken by noise
        sn = node(n, "ShaderNodeMapRange", **{"From Min": 0.8, "From Max": 0.9})
        snn = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=5.0)
        l.new(mp.outputs[0], snn.inputs["Vector"])
        add = node(n, "ShaderNodeMath")
        add.operation = "MULTIPLY_ADD"
        add.inputs[1].default_value = 0.3
        l.new(snn.outputs["Fac"], add.inputs[0])
        l.new(nsep.outputs["Z"], add.inputs[2])
        l.new(add.outputs[0], sn.inputs[0])
        smx = n.new("ShaderNodeMix")
        smx.data_type = "RGBA"
        smx.inputs["B"].default_value = (0.7, 0.72, 0.77, 1)
        l.new(sn.outputs[0], smx.inputs["Factor"])
        l.new(out, smx.inputs["A"])
        out = smx.outputs["Result"]
    l.new(out, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.82
    b.inputs["Specular IOR Level"].default_value = 0.4
    bp = node(n, "ShaderNodeBump", Strength=0.7, Distance=0.02)
    hb = node(n, "ShaderNodeMath")
    hb.operation = "MULTIPLY_ADD"
    hb.inputs[1].default_value = 0.4
    l.new(speck.outputs["Distance"], hb.inputs[0])
    l.new(g.outputs["Fac"], hb.inputs[2])
    l.new(hb.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


GRANITE = granite_material("Granite")
GRANITE_SNOW = granite_material("GraniteSnow", snowcap=True)
GRANITE_DRESSED = granite_material("GraniteDressed", snowcap=True, pink=1.04)


def tower_stone_material():
    m = granite_material("TowerStone", snowcap=True, pink=1.02)
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    src = b.inputs["Base Color"].links[0].from_socket
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.18
    ao.samples = 8
    aom = node(n, "ShaderNodeMapRange", **{"To Min": 0.25, "To Max": 1.0})
    l.new(ao.outputs["AO"], aom.inputs[0])
    geo = n.new("ShaderNodeNewGeometry")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sep.inputs[0])
    damp = node(n, "ShaderNodeMapRange", **{"From Min": BEA_Z0 + 0.2, "From Max": BEA_Z0 + 2.2, "To Min": 0.55, "To Max": 1.0})
    l.new(sep.outputs["Z"], damp.inputs[0])
    soot = node(n, "ShaderNodeMapRange", **{"From Min": BEA_Z0 + 8.0, "From Max": BEA_Z0 + 10.8, "To Min": 1.0, "To Max": 0.45})
    l.new(sep.outputs["Z"], soot.inputs[0])
    sn = node(n, "ShaderNodeTexNoise", Scale=0.8, Detail=4.0)
    l.new(geo.outputs["Position"], sn.inputs["Vector"])
    stain = node(n, "ShaderNodeMapRange", **{"From Min": 0.4, "From Max": 0.65, "To Min": 1.0, "To Max": 0.6})
    l.new(sn.outputs["Fac"], stain.inputs[0])
    f = None
    for fac in (aom.outputs[0], damp.outputs[0], soot.outputs[0], stain.outputs[0]):
        mm = n.new("ShaderNodeMath")
        mm.operation = "MULTIPLY"
        if f is None:
            mm.inputs[0].default_value = 0.78
        else:
            l.new(f, mm.inputs[0])
        l.new(fac, mm.inputs[1])
        f = mm.outputs[0]
    mul = n.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    l.new(src, mul.inputs["A"])
    cmbc = n.new("ShaderNodeCombineColor")
    for i in range(3):
        l.new(f, cmbc.inputs[i])
    l.new(cmbc.outputs[0], mul.inputs["B"])
    l.new(mul.outputs["Result"], b.inputs["Base Color"])
    return m


def stone_mesh(name, seed, sx=1.0, sy=0.8, sz=0.6, sub=3, nplanes=8, cutlo=0.3, material=None, round_=0.12):
    """A joint-split granite block: an icosphere sliced by several joint planes (flat faces, sharp-ish arrises),
    with a little weathering noise. Origin at its base."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    planes = [Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.5, 1))).normalized() for _ in range(nplanes)]
    planes += [Vector((0, 0, -1))]
    cut = [rnd.uniform(cutlo, cutlo + 0.35) for _ in planes[:-1]] + [0.45]
    for v in bm.verts:
        p = v.co.copy()
        for pl, c in zip(planes, cut):
            d = p.dot(pl)
            if d > c:
                p -= pl * (d - c)
        p *= 1 + round_ * noise.noise(p * 1.4 + Vector((seed, 0, 0))) + 0.03 * noise.noise(p * 6 + Vector((0, seed, 0)))
        p.x *= sx
        p.y *= sy
        p.z = (p.z + 0.45) * sz
        v.co = p
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(material or GRANITE)
    return me


def block_mesh(name, seed, L=0.7, W=0.45, Hh=0.3, material=None):
    """A roughly squared building stone: a subdivided box with rounded arrises and pitted faces."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=4, use_grid_fill=True)
    sk = Vector((rnd.uniform(-0.12, 0.12), rnd.uniform(-0.1, 0.1), 0))
    for v in bm.verts:
        p = v.co.copy()
        q = Vector((math.copysign(abs(p.x) ** 3, p.x), math.copysign(abs(p.y) ** 3, p.y), math.copysign(abs(p.z) ** 3, p.z)))
        p = p.lerp(p.normalized() * 1.25, 0.18 * (abs(q.x) * abs(q.y) + abs(q.y) * abs(q.z) + abs(q.x) * abs(q.z)))
        p += 0.06 * Vector((noise.noise(p * 1.3 + Vector((seed, 0, 0))), noise.noise(p * 1.3 + Vector((0, seed, 0))), noise.noise(p * 1.3 + Vector((0, 0, seed)))))
        p += 0.025 * noise.noise(p * 5.0 + Vector((seed, seed, 0))) * p.normalized()
        p.x += sk.x * p.z
        v.co = Vector((p.x * L * 0.5, p.y * W * 0.5, (p.z + 1) * Hh * 0.5))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(material or GRANITE_DRESSED)
    return me


ANGULAR = [stone_mesh(f"Ang{k}", 100 + k, random.uniform(0.8, 1.3), random.uniform(0.6, 1.0), random.uniform(0.45, 0.8)) for k in range(10)]
ANGULAR_SNOW = [stone_mesh(f"AngS{k}", 150 + k, random.uniform(0.8, 1.3), random.uniform(0.6, 1.0), random.uniform(0.45, 0.8), material=GRANITE_SNOW) for k in range(8)]
SLABS = [stone_mesh(f"Slab{k}", 200 + k, random.uniform(1.0, 1.5), random.uniform(0.8, 1.2), random.uniform(0.3, 0.45), nplanes=6, cutlo=0.4, material=GRANITE_SNOW, round_=0.2) for k in range(8)]
BEA_Z0 = H(BEA.x, BEA.y, 2) - 0.35
TOWER_STONE = tower_stone_material()
TBLOCKS = [block_mesh(f"TBlock{k}", 340 + k, random.uniform(0.4, 1.1), random.uniform(0.4, 0.55), random.uniform(0.2, 0.4), material=TOWER_STONE) for k in range(18)]
BLOCKS = [block_mesh(f"Block{k}", 300 + k, random.uniform(0.55, 0.95), random.uniform(0.4, 0.55), random.uniform(0.24, 0.36)) for k in range(14)]
WALLST = [stone_mesh(f"WallSt{k}", 400 + k, 1.0, random.uniform(0.55, 0.8), random.uniform(0.4, 0.55), sub=2, material=GRANITE_SNOW) for k in range(10)]


def place(name, me, loc, scale, rot):
    o = link_obj(name, me)
    o.location = loc
    o.scale = scale if isinstance(scale, (tuple, list)) else (scale, scale, scale)
    o.rotation_euler = rot
    return o


def hidden_collection(name, objs):
    c = bpy.data.collections.new(name)
    COL.children.link(c)
    for o in objs:
        c.objects.link(o)
        o.location = (0, 0, 0)
    bpy.context.view_layer.layer_collection.children[name].exclude = True
    return c


ROCKS = hidden_collection("Rocks", [bpy.data.objects.new(f"RockSrc{k}", me) for k, me in enumerate(ANGULAR)])
COBBLE = simple_mat("Cobble", (0.11, 0.1, 0.095, 1), 0.4, bump=0.5, bscale=40, var=0.6)
PEBBLES = hidden_collection("Pebbles", [bpy.data.objects.new(f"PebSrc{k}", stone_mesh(f"Peb{k}", 250 + k, 1.0, 0.8, 0.5, sub=2, material=COBBLE)) for k in range(6)])

# ================================================================ plants
MOOR = plant_material("MoorGrass", (0.33, 0.24, 0.11, 1), (0.52, 0.42, 0.24, 1), (0.42, 0.3, 0.15, 1), (0.58, 0.5, 0.36, 1))
HEATH = plant_material("Heather", (0.085, 0.05, 0.05, 1), (0.16, 0.12, 0.07, 1), (0.13, 0.07, 0.07, 1), (0.2, 0.12, 0.12, 1), 0.08, 0.7)
RUSH = plant_material("Rush", (0.1, 0.13, 0.05, 1), (0.17, 0.18, 0.08, 1), (0.13, 0.15, 0.06, 1), (0.3, 0.24, 0.13, 1))
BRACK = plant_material("Bracken", (0.17, 0.075, 0.04, 1), (0.26, 0.14, 0.07, 1), (0.21, 0.1, 0.05, 1), (0.22, 0.13, 0.08, 1), 0.15, 0.7)
TUSSOCKS = hidden_collection("Tussocks", [blades(f"Tus{k}", 95, 0.18, 0.5, 0.09, 0.0028, 0.0055, 0.15, 0.85, MOOR, 300 + k) for k in range(6)])
HEATHERS = hidden_collection("Heathers", [heather_bush(f"Hea{k}", 400 + k) for k in range(6)])
TALL = hidden_collection("TallGrass", [blades(f"Tall{k}", 120, 0.8, 1.45, 0.2, 0.003, 0.0065, 0.08, 0.5, MOOR, 700 + k, segs=8, curl=2.2) for k in range(5)])  # chest-high moor-grass beds: hard going, and cover
RUSHES = hidden_collection("Rushes", [blades(f"Rus{k}", 55, 0.4, 0.85, 0.09, 0.0025, 0.004, 0.02, 0.3, RUSH, 500 + k, curl=3.0) for k in range(4)])


def veg_w(X, Y, Z, snow, slope, road, far_fade=None):
    patch = np.vectorize(lambda x, y: fbm(x, y, 0.25, 40.0, 3))(X, Y)
    free = (1 - road) * (1 - ss(0.75, 1.1, slope))
    free *= ss(6.5, 8.0, np.hypot(X - BEA.x, Y - BEA.y)) * 0.85 + 0.15  # trampled round the tower foot
    free *= ss(4.0, 5.5, np.hypot((X - HUT.x) / 1.3, Y - HUT.y))
    for (wx, wy) in WOLVES:
        free *= 1.0 if not os.environ.get("WOLVES") else ss(0.9, 1.8, np.hypot(X - wx, Y - wy))
    wl = WALL_Y + 3.0 * np.sin(X / 25.0)
    free *= ss(0.9, 1.4, np.abs(Y - wl)) * 0.8 + 0.2
    if far_fade is not None:
        free *= far_fade
    under = 1 - 0.88 * ss(0.35, 0.75, snow)
    tus = free * under * ss(-0.35, 0.2, -patch)
    hea = free * under * ss(-0.15, 0.25, patch) * (1 - 0.5 * ss(0.3, 1.0, slope))
    rus = free * under * ss(0.15, 0.4, np.vectorize(lambda x, y: fbm(x, y, 0.06, 47.0, 3))(X, Y)) * (1 - ss(5, 40, Z))
    tall = free * (1 - ss(0.3, 0.6, snow)) * ss(0.12, 0.3, np.vectorize(lambda x, y: fbm(x, y, 0.035, 91.0, 3))(X, Y)) * ss(9.0, 14.0, np.hypot(X - BEA.x, Y - BEA.y))
    rock = (1 - road) * 0.35 * ss(0.25, 0.55, np.vectorize(lambda x, y: fbm(x, y, 0.025, 50.0, 3))(X, Y) + 0.4 * ss(0.3, 0.9, slope))
    return tus.ravel(), hea.ravel(), rus.ravel(), rock.ravel(), tall.ravel()


print("vegetation...")
fsl = np.zeros_like(fZ)
_d = np.abs(fX - np.vectorize(rx)(fY))
froad = (1 - ss(0.8, 1.6, _d)) * (0.15 + 0.85 * ss(0.22, 0.42, _d))
w = veg_w(fX, fY, fZ, fsnow, fsl, froad)
add_ps(fore, "tus", TUSSOCKS, 26000, w[0], 1.1, 0.6)
add_ps(fore, "hea", HEATHERS, 7000, w[1], 1.0, 0.5)
add_ps(fore, "rus", RUSHES, 1500, w[2], 1.0, 0.4)
add_ps(fore, "tall", TALL, 2200, w[4], 1.0, 0.35)
add_ps(fore, "peb", PEBBLES, 900, list(np.maximum(froad.ravel() * 0.4, 0.04)), 0.05, 0.6)
inner = 1 - ss(0.0, 0.3, ((nX > FORE[0] + 0.4) & (nX < FORE[1] - 0.4) & (nY > FORE[2] + 0.4) & (nY < FORE[3] - 0.4)).astype(float))
w = veg_w(nX, nY, nZ, nsnow, nslope, nroad, inner)
add_ps(near, "tus", TUSSOCKS, 330000, w[0], 1.2, 0.6)
add_ps(near, "hea", HEATHERS, 110000, w[1], 1.05, 0.5)
add_ps(near, "rus", RUSHES, 16000, w[2], 1.0, 0.4)
add_ps(near, "rock", ROCKS, 1600, w[3], 0.45, 0.85)
add_ps(near, "tall", TALL, 60000, w[4], 1.0, 0.35)
add_ps(near, "peb", PEBBLES, 3000, list((nroad * 0.35).ravel()), 0.05, 0.6)
innerm = 1 - ((mX > NEAR[0] + 1.5) & (mX < NEAR[1] - 1.5) & (mY > NEAR[2] + 1.5) & (mY < NEAR[3] - 1.5)).astype(float)
distm = 1 - ss(120.0, 260.0, np.hypot(mX - 0.0, mY - 0.0))
w = veg_w(mX, mY, mZ, msnow, mslope, np.zeros_like(mZ), innerm * distm)
add_ps(midn, "tus", TUSSOCKS, 320000, w[0], 2.0, 0.6)
add_ps(midn, "hea", HEATHERS, 140000, w[1], 2.2, 0.5)
add_ps(midn, "tall", TALL, 40000, w[4], 1.3, 0.35)
add_ps(midn, "rock", ROCKS, 9000, list(np.array(w[3]) * innerm.ravel() * (1 - ss(300.0, 650.0, np.hypot(mX, mY))).ravel()), 1.5, 0.9)


# ================================================================ trees (M, 2026-12-21: more trees in Act 2, keep the areas denser)
# Winter uplands: wind-bent hawthorn and rowan by boulders and on the col, birch scrub up the gullies,
# Scots pine stands and birch-oak woods down the far valley. All leafless but the pines; every crown is
# flagged north-east, away from the prevailing south-west wind.
WIND = Vector((0.62, 0.62, 0.0)).normalized()


def bark_material(name, dark, light, lichen=0.0, birch=False):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    oi = n.new("ShaderNodeObjectInfo")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (14.0, 14.0, 3.0) if not birch else (6.0, 6.0, 30.0)
    l.new(tc.outputs["Object"], mp.inputs[0])
    l.new(oi.outputs["Random"], mp.inputs["Location"])
    tx = node(n, "ShaderNodeTexNoise", Scale=1.0, Detail=10.0, Roughness=0.7)
    l.new(mp.outputs[0], tx.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = dark
    ramp.color_ramp.elements[1].color = light
    ramp.color_ramp.elements[0].position = 0.4 if not birch else 0.45
    ramp.color_ramp.elements[1].position = 0.6 if not birch else 0.5
    l.new(tx.outputs["Fac"], ramp.inputs[0])
    out = ramp.outputs[0]
    if lichen:
        lc = node(n, "ShaderNodeTexNoise", Scale=9.0, Detail=6.0)
        l.new(tc.outputs["Object"], lc.inputs["Vector"])
        lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.55, "From Max": 0.62, "To Max": lichen})
        l.new(lc.outputs["Fac"], lm.inputs[0])
        mx = n.new("ShaderNodeMix")
        mx.data_type = "RGBA"
        mx.inputs["B"].default_value = (0.36, 0.38, 0.3, 1)  # grey-green crust lichen, never the hostile green
        l.new(lm.outputs[0], mx.inputs["Factor"])
        l.new(out, mx.inputs["A"])
        out = mx.outputs["Result"]
    l.new(out, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    b.inputs["Specular IOR Level"].default_value = 0.3
    bp = node(n, "ShaderNodeBump", Strength=0.8, Distance=0.01)
    l.new(tx.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


BARK_HAW = bark_material("BarkHawthorn", (0.035, 0.03, 0.026, 1), (0.13, 0.12, 0.1, 1), lichen=0.8)
BARK_ROW = bark_material("BarkRowan", (0.09, 0.085, 0.08, 1), (0.22, 0.21, 0.2, 1), lichen=0.5)
BARK_BIR = bark_material("BarkBirch", (0.05, 0.045, 0.045, 1), (0.52, 0.5, 0.47, 1), lichen=0.2, birch=True)
BARK_PIN = bark_material("BarkPine", (0.045, 0.035, 0.03, 1), (0.16, 0.115, 0.09, 1))  # dull red-brown, kept far from ember orange
TWIG_BIR = simple_mat("TwigBirch", (0.1, 0.05, 0.05, 1), 0.7, bump=0.2, bscale=50, var=0.4)  # birch crowns go purple-brown in winter
TWIG_DARK = simple_mat("TwigDark", (0.05, 0.042, 0.035, 1), 0.75, bump=0.2, bscale=50, var=0.4)
NEEDLE = plant_material("PineNeedle", (0.02, 0.04, 0.025, 1), (0.05, 0.08, 0.04, 1), (0.035, 0.06, 0.03, 1), (0.07, 0.09, 0.05, 1), 0.1, 0.55)


def tree_mesh(name, seed, kind):
    """One tree as a single mesh: recursive branches as tapered tubes, material 0 = bark, 1 = twigs or needles."""
    rnd = random.Random(seed)
    P = {  # height, trunk radius, trunk segments, children per branch, branch angle, child length ratio, depth, lean, flag
        "hawthorn": (rnd.uniform(3.0, 4.5), 0.13, 5, 5, 55, 0.62, 4, 0.35, 0.55),
        "rowan": (rnd.uniform(5.0, 7.0), 0.12, 6, 6, 38, 0.58, 4, 0.15, 0.3),
        "birch": (rnd.uniform(7.5, 11.0), 0.11, 8, 7, 32, 0.52, 4, 0.08, 0.2),
        "pine": (rnd.uniform(11.0, 15.0), 0.22, 9, 8, 70, 0.34, 3, 0.05, 0.25),
    }[kind]
    Ht, R0, nseg, nch, ang, ratio, maxd, lean, flag = P
    bm = bmesh.new()
    Zv = Vector((0, 0, 1))

    def tube_bm(pts, radii, segs, mi):
        rings = []
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = t.cross(Zv)
            if a.length < 1e-3:
                a = t.cross(Vector((0, 1, 0)))
            a.normalize()
            b2 = t.cross(a)
            rings.append([bm.verts.new(p + (a * math.cos(k / segs * 6.2832) + b2 * math.sin(k / segs * 6.2832)) * radii[i]) for k in range(segs)])
        for i in range(len(rings) - 1):
            for k in range(segs):
                f = bm.faces.new((rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]))
                f.material_index = mi
                f.smooth = True

    def tuft(p, d):  # a pine needle tuft: a brush of fine blades pointing out and up from a twig end
        side = d.cross(Zv)
        if side.length < 1e-3:
            side = Vector((1, 0, 0))
        side.normalize()
        up = side.cross(d).normalized()
        for _ in range(44):
            a = rnd.uniform(0, 6.2832)
            q = (d * 0.6 + (side * math.cos(a) + up * math.sin(a)) * rnd.uniform(0.4, 1.0) + Zv * 0.25).normalized()
            L = rnd.uniform(0.2, 0.42)
            w = 0.012
            sd = q.cross(Zv)
            if sd.length < 1e-3:
                sd = side
            sd.normalize()
            v = [bm.verts.new(p + sd * w), bm.verts.new(p - sd * w), bm.verts.new(p + q * L - sd * w * 0.3), bm.verts.new(p + q * L + sd * w * 0.3)]
            f = bm.faces.new(v)
            f.material_index = 1

    def branch(p, d, L, r, depth):
        segs_n = max(3, nseg - depth * 2) if depth == 0 else 4
        pts, radii = [p.copy()], [r]
        cur, dd = p.copy(), d.copy()
        for i in range(segs_n):
            dd = (dd + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.5, 0.6))) * (0.18 + 0.1 * depth)
                  + WIND * (lean * (0.5 + depth * 0.5)) + Zv * (0.12 if kind != "pine" or depth == 0 else -0.08)
                  - Zv * (0.35 if kind == "birch" and depth >= 3 else 0.0)).normalized()  # birch twigs weep
            if kind == "pine" and depth == 0:
                dd = (dd + Zv * 2.0).normalized()
            cur = cur + dd * (L / segs_n)
            pts.append(cur.copy())
            radii.append(r * (1 - 0.65 * (i + 1) / segs_n) + 0.002)
        tube_bm(pts, radii, max(3, 8 - depth * 2), 0 if depth < 3 else 1)
        if depth >= maxd:
            if kind == "pine":
                tuft(pts[-1], dd)
            return
        n_c = nch if depth > 0 else (nch + 4 if kind != "pine" else 34)
        for c in range(n_c):
            if kind == "pine" and depth == 0:
                f = 0.45 + 0.55 * c / n_c  # whorls in the upper half only
            else:
                f = rnd.uniform(0.35 if depth == 0 else 0.25, 0.97)
            idx = min(len(pts) - 2, int(f * (len(pts) - 1)))
            q = pts[idx].lerp(pts[idx + 1], rnd.random())
            side = dd.cross(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))).normalized()
            a_ = math.radians(ang + rnd.uniform(-12, 12))
            nd = (dd * math.cos(a_) + side * math.sin(a_)).normalized()
            # flagging: branches on the windward (south-west) side are stunted
            wf = 1 - flag * max(0.0, -nd.dot(WIND))
            cl = L * ratio * rnd.uniform(0.75, 1.15) * wf * (1.2 - 0.5 * f if kind == "pine" and depth == 0 else 1.0)
            if cl < 0.08:
                continue
            branch(q, nd, cl, max(0.004, radii[idx] * 0.55), depth + 1)
            if kind == "pine" and depth >= 1:
                tuft(q, nd)
                tuft(q.lerp(pts[-1], 0.5), nd)

    if kind == "hawthorn":  # several crooked stems from one root
        for st_ in range(rnd.randint(2, 3)):
            d0 = (Zv + Vector((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), 0)) + WIND * 0.4).normalized()
            branch(Vector((rnd.uniform(-0.1, 0.1), rnd.uniform(-0.1, 0.1), -0.1)), d0, Ht * 0.55, R0 * 0.8, 0)
    else:
        branch(Vector((0, 0, -0.15)), (Zv + WIND * lean * 0.5).normalized(), Ht * (0.7 if kind != "pine" else 1.0), R0, 0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    bark = {"hawthorn": BARK_HAW, "rowan": BARK_ROW, "birch": BARK_BIR, "pine": BARK_PIN}[kind]
    twig = {"hawthorn": TWIG_DARK, "rowan": TWIG_DARK, "birch": TWIG_BIR, "pine": NEEDLE}[kind]
    me.materials.append(bark)
    me.materials.append(twig)
    return me


print("trees...")
TREE_MESHES = {k: [tree_mesh(f"{k}{i}", 1200 + 37 * i + len(k), k) for i in range(3 if k != "birch" else 4)] for k in ("hawthorn", "rowan", "birch", "pine")}
for k, v in TREE_MESHES.items():
    print("  ", k, [len(m.polygons) for m in v])


def tree_coll(name, kinds):
    objs = []
    for k in kinds:
        for i, me in enumerate(TREE_MESHES[k]):
            objs.append(bpy.data.objects.new(f"{name}_{k}{i}", me))
    return hidden_collection(name, objs)


SCRUB = tree_coll("Scrub", ("hawthorn", "rowan", "birch"))
WOOD = tree_coll("Wood", ("birch", "birch", "rowan", "pine"))
PINES = tree_coll("Pines", ("pine",))


def place_tree(name, kind, i, x, y, s=1.0, fine=2):
    o = place(name, TREE_MESHES[kind][i % len(TREE_MESHES[kind])], (x, y, H(x, y, fine) - 0.1), s, (0, 0, random.uniform(-0.25, 0.25)))
    return o


# on the col: lone wind-bent thorns and rowans by boulders, the hut and the wall (the fairy-thorn habit of a field)
random.seed(1201)
for k, (x, y, kind, s) in enumerate(((-33.0, 9.0, "hawthorn", 1.1), (-30.0, 30.0, "rowan", 1.0), (-52.0, 20.0, "hawthorn", 1.3), (-8.0, 40.0, "hawthorn", 0.9),
                                      (19.0, 30.0, "rowan", 0.9), (-24.0, -8.0, "hawthorn", 0.8), (-60.0, 44.0, "birch", 1.0), (-70.0, 32.0, "birch", 0.9),
                                      (-66.0, 52.0, "rowan", 1.1), (-85.0, 25.0, "birch", 1.1), (-45.0, 60.0, "birch", 1.0), (35.0, 46.0, "hawthorn", 1.0),
                                      (48.0, 20.0, "birch", 0.9), (-95.0, 60.0, "pine", 0.9), (-110.0, 40.0, "pine", 1.0),
                                      (-7.0, -5.0, "rowan", 1.15), (12.0, 2.0, "rowan", 1.0), (20.0, 9.0, "hawthorn", 1.1))):
    place_tree(f"ColTree{k}", kind, k, x, y, s, 2 if (NEAR[0] < x < NEAR[1] and NEAR[2] < y < NEAR[3]) else 1)
for k in range(30):  # a birch grove at the foot of the west shoulder, where the ground is sheltered
    x, y = random.uniform(-115.0, -62.0), random.uniform(-5.0, 45.0)
    place_tree(f"Grove{k}", "birch" if k % 4 else "rowan", k, x, y, random.uniform(0.85, 1.2), 2 if x > NEAR[0] + 2 else 1)
for k in range(24):  # a stand of Scots pine on the east side of the col behind the wall, crowns against the sky
    x, y = random.uniform(-12.0, 30.0), random.uniform(42.0, 61.0)
    if abs(x - rx(y)) < 5:
        continue
    place_tree(f"ColPine{k}", "pine", k, x, y, random.uniform(0.8, 1.15), 2)
for k, (x, y) in enumerate(((-30.0, 82.0), (-38.0, 98.0), (-26.0, 112.0), (46.0, 96.0))):  # pines flanking the road down the far side
    place_tree(f"LipPine{k}", "pine", k, x, y, random.uniform(0.9, 1.1), 2)
for k in range(18):  # hawthorn scrub along the hag edges of the col
    x, y = random.uniform(-90.0, 60.0), random.uniform(5.0, 60.0)
    if math.hypot(x - BEA.x, y - BEA.y) < 12 or abs(x - rx(y)) < 4 or math.hypot(x - HUT.x, y - HUT.y) < 7:
        continue
    place_tree(f"ColThorn{k}", "hawthorn", k, x, y, random.uniform(0.7, 1.1), 2)
# on the near shoulders and the far-side descent: scrub up the gullies, pine stands on the slopes
sw = []
for v in midn.data.vertices:
    x, y, z = v.co
    if NEAR[0] + 2 < x < NEAR[1] - 2 and NEAR[2] + 2 < y < NEAR[3] - 2:
        sw.append(0.0)
        continue
    d0 = math.hypot(x, y)
    gully = smooth(0.15, 0.45, fbm(x, y, 0.008, 81.0, 3) + 0.3 * smooth(0.55, 0.9, 1 - abs(nz(x * 0.5, y, 0.009, 9.0)) * 2.2))
    below = 1 - smooth(60.0, 140.0, z)
    sw.append(gully * below * smooth(60.0, 110.0, d0))
add_ps(midn, "scrub", SCRUB, 6000, sw, 1.0, 0.45)
pw_ = []
for v, w_ in zip(midn.data.vertices, sw):
    x, y, z = v.co
    pw_.append((1.0 if y > 110 else 0.25) * smooth(0.25, 0.5, fbm(x, y, 0.009, 83.0, 4) + 0.2 * nz(x, y, 0.03, 84.0)) * (1 - smooth(20.0, 160.0, z)) * (1.0 if w_ > 0 or y > 160 else 0.0))
add_ps(midn, "pines", PINES, 3200, pw_, 1.0, 0.35)
# the far valley: birch and oak woods round the lough and along the river, pine on the lower slopes
fwd = []
for v in far.data.vertices:
    x, y, z = v.co
    inside_mid = MIDN[0] + 6 < x < MIDN[1] - 6 and MIDN[2] + 6 < y < MIDN[3] - 6
    if inside_mid or y < 250 or y > 3400:
        fwd.append(0.0)
        continue
    rel = z - prof(y)
    lowslope = 1 - smooth(20.0, 200.0, rel + 40.0 * nz(x, y, 0.004, 86.0))
    patch = smooth(0.05, 0.3, fbm(x, y, 0.0022, 85.0, 4) + 0.08 * nz(x, y, 0.01, 87.0))  # few large woods, not many blobs (blobs foreshorten into stripes)
    near_l = 1 - smooth(300.0, 520.0, math.hypot((x - LOUGH.x) / 1.6, y - LOUGH.y))
    open_ = smooth(60.0, 140.0, math.hypot(x - DUNKEEL.x, y - DUNKEEL.y))  # the hold keeps its ground cleared
    river = 1 - smooth(60.0, 180.0, abs(x - (LOUGH.x + (DUNKEEL.x - 140 - LOUGH.x) * min(1.0, max(0.0, (y - LOUGH.y - 120) / (DUNKEEL.y - 380 - LOUGH.y))))))
    river *= smooth(LOUGH.y, LOUGH.y + 200, y) * (1 - smooth(DUNKEEL.y - 300, DUNKEEL.y - 150, y))
    fwd.append(min(1.0, lowslope * patch + 0.7 * near_l * patch + 0.8 * river) * open_)
add_ps(far, "wood", WOOD, 26000, fwd, 1.0, 0.4)

# ================================================================ water: frozen bog pools on the col, the lough far below
ICE = simple_mat("Ice", (0.25, 0.28, 0.32, 1), 0.12, bump=0.15, bscale=6, var=0.4)
WATER = simple_mat("Water", (0.01, 0.012, 0.016, 1), 0.32, bump=0.05, bscale=0.05)  # wind-roughened, so it greys rather than mirrors
WATER.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.333
random.seed(12)
for k in range(26):
    x, y = random.uniform(-110, 70), random.uniform(-40, 140)
    if keepmask(x, y) < 0.9 or colmask(x, y) < 0.3:
        continue
    hz = H(x, y, 2)
    hag = H(x, y, 1)
    if hz - hag > 0.4:  # only in the gullies between hags
        continue
    bpy.ops.mesh.primitive_circle_add(vertices=40, radius=random.uniform(1.0, 3.5), fill_type="NGON", location=(x, y, hz + 0.04))
    o = bpy.context.object
    o.scale = (1.0, random.uniform(0.5, 0.9), 1.0)
    o.rotation_euler = (0, 0, random.uniform(0, 3.14))
    o.data.materials.append(ICE)
lz = min(H(LOUGH.x + 255 * math.cos(a), LOUGH.y + 150 * math.sin(a), 0) for a in [k * 0.1 for k in range(63)]) - 0.5
bpy.ops.mesh.primitive_circle_add(vertices=96, radius=1.0, fill_type="NGON", location=(LOUGH.x, LOUGH.y, lz))
o = bpy.context.object
o.scale = (270.0, 165.0, 1.0)
o.data.materials.append(WATER)

# ================================================================ tors on the shoulders: stacked, rounded granite slabs
def tor(name, cx, cy, n_, size, seed):
    rnd = random.Random(seed)
    z = H(cx, cy, 1) - size * 0.3
    for i in range(n_):
        s = size * rnd.uniform(0.7, 1.1) * (1 - 0.1 * i)
        ox, oy = rnd.uniform(-0.3, 0.3) * size, rnd.uniform(-0.3, 0.3) * size
        place(f"{name}{i}", rnd.choice(SLABS), (cx + ox, cy + oy, z), (s, s * rnd.uniform(0.8, 1.1), s * rnd.uniform(0.8, 1.0)),
              (rnd.uniform(-0.08, 0.08), rnd.uniform(-0.08, 0.08), rnd.uniform(0, 6.3)))
        z += s * 0.38 * rnd.uniform(0.8, 1.0)
    for i in range(int(n_ * 2.5)):  # the fallen blocks round its foot
        a, r = rnd.uniform(0, 6.3), size * rnd.uniform(0.9, 2.4)
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        s = size * rnd.uniform(0.25, 0.6)
        place(f"{name}f{i}", rnd.choice(ANGULAR_SNOW), (x, y, H(x, y, 1) - s * 0.25), s, (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 6.3)))


random.seed(5)
for k, (cx, cy, nn, sz) in enumerate(((-470, 250, 6, 6.5), (-430, 300, 4, 5.0), (-360, 175, 5, 4.5), (-290, 120, 4, 3.6), (-215, 80, 3, 3.0),
                                      (-520, 330, 5, 5.5), (520, -100, 6, 6.0), (430, -60, 4, 4.5), (360, -30, 3, 3.5),
                                      (620, 420, 5, 6.0), (-640, 560, 5, 6.0), (700, 700, 4, 7.0), (-150, 150, 3, 2.6), (-260, 30, 3, 2.8))):
    tor(f"Tor{k}", cx, cy, nn, sz, 900 + k)
# boulder field on the west shoulder below the tors
for k in range(220):
    x, y = random.uniform(-420, -140), random.uniform(40, 330)
    s = random.uniform(0.6, 2.4)
    place(f"Boulder{k}", random.choice(ANGULAR_SNOW), (x, y, H(x, y, 1) - s * 0.3), (s, s * random.uniform(0.7, 1.0), s * random.uniform(0.6, 0.9)),
          (random.uniform(-0.2, 0.2), random.uniform(-0.2, 0.2), random.uniform(0, 6.3)))

random.seed(23)
for k, (x, y, sz) in enumerate(((-18.0, -6.0, 1.3), (-26.0, 2.0, 2.0), (16.0, 8.0, 1.1), (-9.0, 13.0, 0.9), (22.0, -4.0, 1.6), (-40.0, -2.0, 2.4),
                                 (-3.0, -15.0, 0.8), (13.0, 22.0, 1.0), (-55.0, 12.0, 2.8), (40.0, 18.0, 1.8), (-14.0, -14.0, 0.7))):
    place(f"NearBoulder{k}", random.choice(ANGULAR_SNOW), (x, y, H(x, y, 2) - sz * 0.22), (sz, sz * random.uniform(0.7, 1.0), sz * random.uniform(0.6, 0.85)),
          (random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), random.uniform(0, 6.3)))

# ================================================================ timber, iron, cloth
OAKG = gwood("GreyOak", (0.07, 0.06, 0.05, 1), (0.28, 0.25, 0.21, 1))
DEAL = gwood("BogDeal", (0.09, 0.06, 0.04, 1), (0.3, 0.22, 0.14, 1), scale=(0.4, 10.0, 10.0))
CHAR = simple_mat("Charred", (0.018, 0.016, 0.015, 1), 0.85, bump=1.0, bscale=30, var=0.5)
ASHM = simple_mat("Ash", (0.2, 0.2, 0.2, 1), 0.95, bump=0.6, bscale=60, var=0.5)
ASHWOOD = gwood("AshHaft", (0.17, 0.13, 0.085, 1), (0.38, 0.3, 0.2, 1), scale=(0.4, 30.0, 30.0))
IRON = simple_mat("Iron", (0.045, 0.04, 0.038, 1), 0.6, 0.8, bump=0.6, bscale=60, var=0.6)
RUST = simple_mat("Rust", (0.14, 0.065, 0.035, 1), 0.85, 0.0, bump=0.8, bscale=50, var=0.55)
STEEL = simple_mat("WornSteel", (0.3, 0.3, 0.29, 1), 0.42, 1.0, bump=0.4, bscale=70, var=0.55)
WOOL = simple_mat("Brat", (0.16, 0.12, 0.09, 1), 0.95, bump=0.5, bscale=180, var=0.35)
MADDER = simple_mat("FadedMadder", (0.15, 0.055, 0.045, 1), 0.95, bump=0.4, bscale=200, var=0.3)
SOD = simple_mat("TurfSod", (0.1, 0.07, 0.05, 1), 0.95, bump=0.9, bscale=18, var=0.6)
HIDE = simple_mat("PonyHide", (0.2, 0.14, 0.085, 1), 0.85, bump=0.6, bscale=120, var=0.45)
BONE = simple_mat("Bone", (0.48, 0.43, 0.36, 1), 0.6, bump=0.4, bscale=40, var=0.4)
GORE = simple_mat("OldBlood", (0.06, 0.02, 0.018, 1), 0.35, bump=0.3, bscale=30, var=0.4)  # dark brown, never telegraph red
def wolf_coat():
    """Grey wolf coat: dark saddle along the back, pale grizzled flanks, cream belly and legs, guard-hair streaks
    running nose to tail, and sheen for the soft rim of fur against the light."""
    m, n, l = mat("WolfCoat")
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    geo = n.new("ShaderNodeNewGeometry")
    # height above the wolf's own root (parent space): use the object's position via Object coords of the part + its location
    oi = n.new("ShaderNodeObjectInfo")
    sep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Position"], sep.inputs[0])
    osep = n.new("ShaderNodeSeparateXYZ")
    l.new(oi.outputs["Location"], osep.inputs[0])
    rel = n.new("ShaderNodeMath")
    rel.operation = "SUBTRACT"
    l.new(sep.outputs["Z"], rel.inputs[0])
    l.new(osep.outputs["Z"], rel.inputs[1])
    nsep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], nsep.inputs[0])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.3, 0.27, 0.22, 1)    # belly
    ramp.color_ramp.elements[0].position = 0.0
    e = ramp.color_ramp.elements.new(0.45)
    e.color = (0.2, 0.18, 0.155, 1)                            # grizzled flank
    ramp.color_ramp.elements[1].color = (0.05, 0.045, 0.04, 1)  # dark saddle
    ramp.color_ramp.elements[1].position = 0.9
    nm = node(n, "ShaderNodeMapRange", **{"From Min": -0.8, "From Max": 0.9})
    l.new(nsep.outputs["Z"], nm.inputs[0])
    l.new(nm.outputs[0], ramp.inputs[0])
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (6.0, 60.0, 60.0)  # streaks along the body
    l.new(tc.outputs["Object"], mp.inputs[0])
    st = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=8.0, Roughness=0.7)
    l.new(mp.outputs[0], st.inputs["Vector"])
    mx = n.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.blend_type = "MULTIPLY"
    mx.inputs["Factor"].default_value = 0.55
    l.new(ramp.outputs[0], mx.inputs["A"])
    sc2 = node(n, "ShaderNodeMapRange", **{"To Min": 0.55, "To Max": 1.45})
    l.new(st.outputs["Fac"], sc2.inputs[0])
    cc = n.new("ShaderNodeCombineColor")
    for i in range(3):
        l.new(sc2.outputs[0], cc.inputs[i])
    l.new(cc.outputs[0], mx.inputs["B"])
    l.new(mx.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    b.inputs["Sheen Weight"].default_value = 1.0
    b.inputs["Sheen Roughness"].default_value = 0.4
    b.inputs["Sheen Tint"].default_value = (0.75, 0.72, 0.68, 1)
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.01)
    l.new(st.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


FUR = wolf_coat()
WOLFHAIR = bpy.data.materials.new("WolfHair")
WOLFHAIR.use_nodes = True
_hn = WOLFHAIR.node_tree.nodes
_hn.remove(_hn["Principled BSDF"])
_hb = _hn.new("ShaderNodeBsdfHairPrincipled")
_hb.parametrization = "MELANIN"
_hb.inputs["Melanin"].default_value = 0.55
_hb.inputs["Melanin Redness"].default_value = 0.35
_hb.inputs["Random Color"].default_value = 0.35
_hb.inputs["Roughness"].default_value = 0.45
WOLFHAIR.node_tree.links.new(_hb.outputs[0], _hn["Material Output"].inputs["Surface"])


def snowy(name, base_mat_color, rough=0.85):
    """A material that carries a crust of snow on its upward faces (for the fuel stack, the gate, the pony)."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    nsep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], nsep.inputs[0])
    nzv = node(n, "ShaderNodeTexNoise", Scale=4.0, Detail=5.0)
    add = node(n, "ShaderNodeMath")
    add.operation = "MULTIPLY_ADD"
    add.inputs[1].default_value = 0.35
    l.new(nzv.outputs["Fac"], add.inputs[0])
    l.new(nsep.outputs["Z"], add.inputs[2])
    mr_ = node(n, "ShaderNodeMapRange", **{"From Min": 1.0, "From Max": 1.1})
    l.new(add.outputs[0], mr_.inputs[0])
    tx = node(n, "ShaderNodeTexNoise", Scale=25.0, Detail=8.0)
    base = n.new("ShaderNodeMix")
    base.data_type = "RGBA"
    base.blend_type = "MULTIPLY"
    base.inputs["Factor"].default_value = 0.6
    base.inputs["A"].default_value = base_mat_color
    l.new(tx.outputs["Color"], base.inputs["B"])
    mx = n.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.inputs["B"].default_value = (0.72, 0.74, 0.79, 1)
    l.new(mr_.outputs[0], mx.inputs["Factor"])
    l.new(base.outputs["Result"], mx.inputs["A"])
    l.new(mx.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.01)
    l.new(tx.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


DEAL_SNOW = snowy("DealSnow", (0.13, 0.09, 0.06, 1))
SOD_SNOW = snowy("SodSnow", (0.09, 0.06, 0.045, 1), 0.95)
HIDE_SNOW = snowy("HideSnow", (0.2, 0.14, 0.085, 1))

# ================================================================ the beacon tower on the Gap: drystone round tower, cresset cold
bz = H(BEA.x, BEA.y, 2) - 0.35
R0, R1, TH = 3.7, 3.05, 10.5
DOOR_A = math.atan2(-12.0 - BEA.y, 8.0 - BEA.x) + 0.35  # door faces the road and the camera's side
random.seed(31)
z = bz
course = 0
while z < bz + TH:
    t = (z - bz) / TH
    R = R0 + (R1 - R0) * t ** 0.7  # battered base
    hh = random.uniform(0.26, 0.34) * (1.25 if course < 3 else 1.0)
    a = random.uniform(0, 0.6)
    while a < 2 * math.pi - 0.05:
        L = random.uniform(0.5, 0.95) * (1.3 if course < 3 else 1.0)
        da = L / R
        ac = a + da * 0.5
        dd = (ac - DOOR_A + math.pi) % (2 * math.pi) - math.pi
        in_door = abs(dd) < 0.17 and z < bz + 2.0
        # a breach high on the north side where the parapet fell
        in_breach = abs(((ac - 1.9 + math.pi) % (2 * math.pi)) - math.pi) < 0.32 and z > bz + TH - 1.4 - 0.6 * math.cos(ac * 3)
        if not in_door and not in_breach:
            me = random.choice(TBLOCKS)
            o = place(f"Tw{course}_{a:.2f}", me, (BEA.x + math.cos(ac) * R, BEA.y + math.sin(ac) * R, z),
                      (L / 0.75 * random.uniform(0.92, 1.0), random.uniform(0.9, 1.1), hh / 0.3),
                      (random.uniform(-0.03, 0.03), random.uniform(-0.04, 0.04) - 0.08 * (1 - t), ac + math.pi / 2 + random.uniform(-0.04, 0.04)))
        a += da * random.uniform(0.98, 1.04)
    z += hh * random.uniform(0.95, 1.0)
    course += 1
# hearting behind the face so the tower is solid (dark, rubbly)
bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=R0 - 0.28, depth=TH - 0.3, location=(BEA.x, BEA.y, bz + TH / 2 - 0.2))
core = bpy.context.object
for v in core.data.vertices:
    if v.co.z > 0:
        v.co.x *= (R1 - 0.28) / (R0 - 0.28)
        v.co.y *= (R1 - 0.28) / (R0 - 0.28)
core.data.materials.append(simple_mat("Hearting", (0.05, 0.045, 0.043, 1), 0.95, bump=1.0, bscale=8, var=0.6))
# door: big jamb stones and a lintel, the door itself torn off one strap hinge
dc = Vector((BEA.x + math.cos(DOOR_A) * R0, BEA.y + math.sin(DOOR_A) * R0, bz))
dside = Vector((-math.sin(DOOR_A), math.cos(DOOR_A), 0))
dout = Vector((math.cos(DOOR_A), math.sin(DOOR_A), 0))
bpy.ops.mesh.primitive_cube_add(size=1.0)
passage = bpy.context.object
passage.scale = (0.9, 1.25, 1.95)
passage.location = dc - dout * 0.45 + Vector((0, 0, 0.97))
passage.rotation_euler = (0, 0, DOOR_A)
passage.data.materials.append(simple_mat("Passage", (0.006, 0.006, 0.007, 1), 0.95))
place("Lintel", BLOCKS[3], dc + Vector((0, 0, 2.0)), (2.2 / 0.75, 1.3, 0.4 / 0.3), (0, 0, DOOR_A + math.pi / 2))
bpy.ops.mesh.primitive_cube_add(size=1.0)
door = bpy.context.object
door.scale = (0.08, 1.05, 1.85)
door.location = dc + dout * 0.55 + dside * 0.95 + Vector((0, 0, 0.95))
door.rotation_euler = (math.radians(6), math.radians(-10), DOOR_A + math.radians(62))
door.data.materials.append(OAKG)
for k in range(3):
    bpy.ops.mesh.primitive_cube_add(size=1.0)
    st_ = bpy.context.object
    st_.parent = door
    st_.scale = (1.4, 0.9, 0.04)
    st_.location = (0.0, 0.0, -0.38 + 0.38 * k)
    st_.data.materials.append(RUST)
# parapet: a corbel course and coping, a gap where it fell
ztop = z
for k in range(56):
    ac = k / 56 * 2 * math.pi
    if abs(((ac - 1.9 + math.pi) % (2 * math.pi)) - math.pi) < 0.4:
        continue
    place(f"Corbel{k}", random.choice(BLOCKS), (BEA.x + math.cos(ac) * (R1 + 0.22), BEA.y + math.sin(ac) * (R1 + 0.22), ztop),
          (0.36 / 0.75 * 1.0, 1.25, 0.35 / 0.3), (0, 0, ac + math.pi / 2))
    if k % 2 == 0:
        place(f"Merlon{k}", random.choice(BLOCKS), (BEA.x + math.cos(ac) * (R1 + 0.25), BEA.y + math.sin(ac) * (R1 + 0.25), ztop + 0.36),
              (0.7 / 0.75, 0.9, 0.62 / 0.3), (0, 0, ac + math.pi / 2))
# the cresset: an iron post and fire basket of curved straps and hoops, cold, crusted with ash and snow
cz = ztop + 0.3
tube("CressetPost", [Vector((BEA.x, BEA.y, cz)), Vector((BEA.x, BEA.y, cz + 2.0))], 0.07, IRON, segs=8, taper=0.0)
for i in range(12):
    a = i / 12 * 2 * math.pi
    pts = []
    for k in range(7):
        t = k / 6
        r = 0.25 + 1.05 * math.sin(t * 1.4)
        pts.append(Vector((BEA.x + math.cos(a) * r, BEA.y + math.sin(a) * r, cz + 2.0 + 1.5 * t)))
    tube(f"Strap{i}", pts, 0.035, RUST if i % 3 == 0 else IRON, segs=6, taper=0.0, rough=0.25)
for k, (zz, rr_) in enumerate(((0.45, 0.68), (1.0, 1.08), (1.5, 1.28))):
    pts = [Vector((BEA.x + math.cos(i / 32 * 6.2832) * rr_, BEA.y + math.sin(i / 32 * 6.2832) * rr_, cz + 2.0 + zz)) for i in range(33)]
    tube(f"Hoop{k}", pts, 0.03, IRON, segs=6, taper=0.0, rough=0.3)
for k in range(14):  # charred billets left in the basket, never lit
    a = random.uniform(0, 6.3)
    p0 = Vector((BEA.x + math.cos(a) * 0.2, BEA.y + math.sin(a) * 0.2, cz + 2.35 + random.uniform(0, 0.5)))
    p1 = p0 + Vector((math.cos(a + 1.3) * 0.8, math.sin(a + 1.3) * 0.8, random.uniform(0.1, 0.6)))
    tube(f"Billet{k}", [p0, p1], random.uniform(0.05, 0.08), CHAR if k % 3 else DEAL_SNOW, segs=7, taper=0.1, rough=0.3)
bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.6, location=(BEA.x, BEA.y, cz + 2.3))
ash = bpy.context.object
ash.scale = (1.0, 1.0, 0.35)
ash.data.materials.append(snowy("AshSnow", (0.12, 0.12, 0.12, 1)))
# the tower's flag of the court: a torn black-grey pennon on a pole, standing stiff in the wind
tube("FlagPole", [Vector((BEA.x + 2.2, BEA.y - 1.5, ztop + 0.2)), Vector((BEA.x + 2.25, BEA.y - 1.5, ztop + 4.2))], 0.035, OAKG, segs=6, taper=0.1)
bm = bmesh.new()
rows = []
for i in range(14):
    t = i / 13
    row = []
    for j in range(5):
        s = j / 4
        x = 0.1 + 1.9 * t
        zz = -0.55 * s * (1 - 0.6 * t) - 0.12 * t * t
        y = 0.12 * math.sin(t * 7.5 + s) * t
        if t > 0.75 and (j == 0 or j == 4) and i % 2:
            x -= 0.15
        row.append(bm.verts.new(Vector((BEA.x + 2.25 + x * 0.94, BEA.y - 1.5 + x * 0.34 + y, ztop + 4.15 + zz))))
    rows.append(row)
for i in range(13):
    for j in range(4):
        if i > 10 and j == 2:
            continue
        bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]))
me = bpy.data.meshes.new("Pennon")
bm.to_mesh(me)
bm.free()
me.materials.append(simple_mat("PennonCloth", (0.035, 0.035, 0.04, 1), 0.9, bump=0.5, bscale=150, var=0.3))
pen = link_obj("Pennon", me)
pen.modifiers.new("S", "SOLIDIFY").thickness = 0.006
# fallen stones from the breach at the tower's foot, half buried in drift
for k in range(26):
    a = 1.9 + random.uniform(-0.6, 0.6)
    r = R0 + random.uniform(0.3, 3.5)
    x, y = BEA.x + math.cos(a) * r, BEA.y + math.sin(a) * r
    place(f"Fallen{k}", random.choice(BLOCKS), (x, y, H(x, y, 2) - 0.12), random.uniform(0.8, 1.2),
          (random.uniform(-0.6, 0.6), random.uniform(-0.6, 0.6), random.uniform(0, 6.3)))

# the beacon's fuel stack: bog-deal logs on end in a cone, a clamp of turf, all under snow
FS = BEA + Vector((5.8, -4.0, 0))
fz0 = H(FS.x, FS.y, 2) - 0.05
random.seed(43)
for layer in range(9):
    ang = 0.35 + (math.pi / 2 if layer % 2 else 0.0)
    dv = Vector((math.cos(ang), math.sin(ang), 0))
    sv = Vector((-dv.y, dv.x, 0))
    nlog = 7 - layer // 3
    for k in range(nlog):
        off = (k - (nlog - 1) / 2) * 0.26
        c = FS + sv * off + Vector((0, 0, fz0 + 0.12 + layer * 0.2))
        L = random.uniform(1.6, 2.0) - layer * 0.06
        p0, p1 = c - dv * L / 2 + sv * random.uniform(-0.03, 0.03), c + dv * L / 2 + sv * random.uniform(-0.03, 0.03)
        p1.z += random.uniform(-0.03, 0.03)
        tube(f"Deal{layer}_{k}", [p0, p0.lerp(p1, 0.5) + Vector((0, 0, random.uniform(-0.02, 0.02))), p1], random.uniform(0.07, 0.1), DEAL_SNOW, segs=7, taper=0.1, rough=0.35)
for k in range(5):  # a few billets fallen off the crib
    a = random.uniform(0, 6.3)
    p0 = FS + Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, 0))
    p0.z = H(p0.x, p0.y, 2) + 0.06
    p1 = p0 + Vector((math.cos(a + 1.2) * 1.3, math.sin(a + 1.2) * 1.3, 0))
    p1.z = H(p1.x, p1.y, 2) + 0.06
    tube(f"DealFallen{k}", [p0, p1], 0.07, DEAL_SNOW, segs=7, taper=0.1, rough=0.35)
TC = BEA + Vector((8.3, 1.2, 0))
random.seed(41)
bm = bmesh.new()
for row in range(9):
    for col in range(int(12 - row * 1.1)):
        for dep in range(3):
            c = Vector((TC.x - 1.5 + col * 0.27 + row * 0.13, TC.y - 0.35 + dep * 0.32, H(TC.x, TC.y, 2) + row * 0.12))
            sz = Vector((0.13, 0.15, 0.06)) * random.uniform(0.85, 1.15)
            ret = bmesh.ops.create_cube(bm, size=1.0)
            for v in ret["verts"]:
                v.co = Vector((v.co.x * sz.x * 2, v.co.y * sz.y * 2, v.co.z * sz.z * 2))
                v.co.rotate(Euler((0, 0, random.uniform(-0.3, 0.3))))
                v.co += c
me = bpy.data.meshes.new("TurfClamp")
bm.to_mesh(me)
bm.free()
me.materials.append(SOD_SNOW)
clamp = link_obj("TurfClamp", me)
clamp.rotation_euler = (0, 0, 0.0)

# ================================================================ the dead watchman's gear by the door: his sparth, bascinet and brat
def sparth(name, base, lean_dir, lean=0.18):
    """Gallowglass sparth: a 1.75 m ash haft; at its top a socket with two langets running down the haft,
    and a long crescent blade (about 0.36 m on the edge) set on the socket, its upper horn rising past the haft top."""
    up = Vector((lean_dir.x * math.sin(lean), lean_dir.y * math.sin(lean), math.cos(lean))).normalized()
    top = base + up * 1.75
    tube(name + "Haft", [base, base.lerp(top, 0.5), top], 0.019, ASHWOOD, segs=10, taper=0.08, rough=0.05)
    tube(name + "Socket", [top - up * 0.16, top + up * 0.02], 0.024, IRON, segs=10, taper=0.0, rough=0.05)
    side = up.cross(Vector((0, 0, 1))).normalized()
    fwd = side.cross(up).normalized() * -1
    for s_ in (-1, 1):  # langets
        p0 = top - up * 0.14 + side * s_ * 0.02
        tube(name + f"Langet{s_}", [p0, p0 - up * 0.32], 0.006, IRON, segs=5, taper=0.3, rough=0.0)
    bm = bmesh.new()
    prof_ = []
    for i in range(19):  # cutting edge: a deep crescent from lower horn to upper horn
        t = i / 18
        ang = math.radians(-62 + 128 * t)
        prof_.append((0.045 + 0.2 * math.cos(ang), -0.06 + 0.22 * math.sin(ang)))
    prof_ += [(0.075, 0.13), (0.03, 0.05), (0.02, -0.02), (0.03, -0.11), (0.08, -0.2)]  # the back curve to the socket
    vs = []
    for (u, v) in prof_:
        vs.append(bm.verts.new(top + fwd * u + up * v))
    f = bm.faces.new(vs)
    me = bpy.data.meshes.new(name + "Blade")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(STEEL)
    bl = link_obj(name + "Blade", me)
    sol = bl.modifiers.new("Solid", "SOLIDIFY")
    sol.thickness = 0.007
    sol.offset = 0.0
    return top


wz = H(dc.x, dc.y, 2)
sp_base = dc + dside * -1.55 + dout * 0.35
sp_base.z = H(sp_base.x, sp_base.y, 2) - 0.05
sparth("Sparth", sp_base, Vector((-dout.x, -dout.y, 0)), lean=0.22)
# bascinet with its mail aventail, fallen in the snow at the door
bm = bmesh.new()
rings = []
for k in range(12):
    t = k / 11
    r = 0.115 * (1 - t ** 1.7) ** 0.65
    zz = 0.24 * t
    ring = [bm.verts.new(Vector((math.cos(i / 24 * 6.2832) * r - 0.03 * t * t, math.sin(i / 24 * 6.2832) * r * 0.92, zz))) for i in range(24)]
    rings.append(ring)
for k in range(11):
    for i in range(24):
        bm.faces.new((rings[k][i], rings[k][(i + 1) % 24], rings[k + 1][(i + 1) % 24], rings[k + 1][i]))
me = bpy.data.meshes.new("Bascinet")
bm.to_mesh(me)
bm.free()
me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
me.materials.append(STEEL)
bpos = dc + dout * 1.3 + dside * 0.9
bas = link_obj("Bascinet", me)
bas.location = (bpos.x, bpos.y, H(bpos.x, bpos.y, 2) + 0.06)
bas.rotation_euler = (math.radians(95), math.radians(10), DOOR_A + 0.6)
bas.modifiers.new("S", "SOLIDIFY").thickness = 0.003
MAIL = simple_mat("Mail", (0.1, 0.095, 0.09, 1), 0.45, 1.0, bump=1.0, bscale=600, var=0.6)
bm = bmesh.new()
rows = []
for k in range(8):
    t = k / 7
    row = [bm.verts.new(Vector((0.0, 0.0, 0.0))) for i in range(20)]
    for i, v in enumerate(row):
        a = i / 20 * 6.2832
        rr_ = 0.12 + 0.18 * t
        v.co = Vector((math.cos(a) * rr_, math.sin(a) * rr_ * 0.9, 0.02 * math.sin(a * 3 + t * 5) - 0.01 * t))
    rows.append(row)
for k in range(7):
    for i in range(20):
        bm.faces.new((rows[k][i], rows[k][(i + 1) % 20], rows[k + 1][(i + 1) % 20], rows[k + 1][i]))
me = bpy.data.meshes.new("Aventail")
bm.to_mesh(me)
bm.free()
me.materials.append(MAIL)
av = link_obj("Aventail", me)
av.location = (bpos.x + dout.x * 0.15, bpos.y + dout.y * 0.15, H(bpos.x, bpos.y, 2) + 0.03)
# his brat (mantle), frozen into the snow by the wall: a draped sheet following the ground with folds
bm = bmesh.new()
cpos = dc + dside * 2.1 + dout * 0.8
grid_v = []
for j in range(16):
    row = []
    for i in range(22):
        u, v = (i / 21 - 0.5) * 1.8, (j / 15 - 0.5) * 1.3
        p = Vector((u, v, 0))
        p.rotate(Euler((0, 0, DOOR_A + 0.4)))
        x, y = cpos.x + p.x, cpos.y + p.y
        zz = H(x, y, 2) + 0.03 + 0.07 * max(0.0, math.sin(u * 5.0 + v * 1.5)) * (1 - abs(v) / 0.7) + 0.05 * noise.noise(Vector((u * 3, v * 3, 2)))
        row.append(bm.verts.new(Vector((x, y, zz))))
    grid_v.append(row)
for j in range(15):
    for i in range(21):
        if (i > 17 and j < 3) or (i < 2 and j > 12):
            continue  # torn corners
        bm.faces.new((grid_v[j][i], grid_v[j][i + 1], grid_v[j + 1][i + 1], grid_v[j + 1][i]))
me = bpy.data.meshes.new("Brat")
bm.to_mesh(me)
bm.free()
me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
me.materials.append(snowy("BratSnow", (0.17, 0.11, 0.08, 1), 0.95))
brat = link_obj("Brat", me)
brat.modifiers.new("S", "SOLIDIFY").thickness = 0.01

# ================================================================ the court's watch hut: drystone, roof fallen in, something in the doorway
random.seed(57)
HW, HD, HH = 6.2, 4.2, 1.7
hz0 = H(HUT.x, HUT.y, 2) - 0.15
HUT_A = math.atan2(-12 - HUT.y, 8 - HUT.x)  # door wall faces the camera side
hfwd = Vector((math.cos(HUT_A), math.sin(HUT_A), 0))
hside = Vector((-hfwd.y, hfwd.x, 0))


def hut_pt(u, v, zz):
    return HUT + hside * u + hfwd * v + Vector((0, 0, zz))


for course in range(7):
    zz = hz0 + course * 0.25
    for wall, (u0, v0, u1, v1) in enumerate(((-HW / 2, HD / 2, HW / 2, HD / 2), (-HW / 2, -HD / 2, HW / 2, -HD / 2),
                                              (-HW / 2, -HD / 2, -HW / 2, HD / 2), (HW / 2, -HD / 2, HW / 2, HD / 2))):
        Lw = math.hypot(u1 - u0, v1 - v0)
        s = random.uniform(0, 0.3)
        while s < Lw:
            Ls = random.uniform(0.4, 0.75)
            t = (s + Ls / 2) / Lw
            u, v = u0 + (u1 - u0) * t, v0 + (v1 - v0) * t
            if wall == 0 and abs(u - 0.6) < 0.5 and course < 6:
                s += Ls
                continue  # doorway
            if wall == 3 and course > 3 and v < 0.6:
                s += Ls
                continue  # slumped corner
            p = hut_pt(u, v, zz)
            ang = HUT_A + (0 if wall < 2 else math.pi / 2) + math.pi / 2
            place(f"HutSt{course}_{wall}_{s:.2f}", random.choice(WALLST), p, (Ls * 0.55, 0.32, 0.36 + random.uniform(-0.05, 0.05)),
                  (random.uniform(-0.1, 0.1), random.uniform(-0.1, 0.1), ang + random.uniform(-0.1, 0.1)))
            s += Ls * random.uniform(0.92, 1.0)
place("HutLintel", BLOCKS[5], hut_pt(0.6, HD / 2, hz0 + 1.5), (1.6 / 0.75, 0.9, 0.3 / 0.3), (0, 0, HUT_A + math.pi / 2))
for g in (-1, 1):  # gable ends, stepped up to a ridge
    for course in range(5):
        wdt = (HD / 2) * (1 - course / 5)
        nst = max(1, int(wdt * 2 / 0.55))
        for k in range(nst):
            v = -wdt + (k + 0.5) * (2 * wdt / nst)
            place(f"Gable{g}_{course}_{k}", random.choice(WALLST), hut_pt(g * HW / 2, v, hz0 + HH + course * 0.25),
                  (0.32, 0.3, 0.34), (0, 0, HUT_A + random.uniform(-0.2, 0.2)))
# the fallen roof: a ridge beam sagging in the middle, a few charred rafters, sods heaped inside
ridge0, ridge1 = hut_pt(-HW / 2, 0, hz0 + 2.9), hut_pt(HW / 2, 0, hz0 + 2.9)
tube("Ridge", [ridge0, ridge0.lerp(ridge1, 0.5) - Vector((0, 0, 1.4)), ridge1 - Vector((0, 0, 0.1))], 0.09, CHAR, segs=8, taper=0.0, rough=0.3)
for k in range(7):
    u = -HW / 2 + 0.5 + k * 0.85
    if k in (2, 3, 4):
        tube(f"Raf{k}", [hut_pt(u, -HD / 2, hz0 + HH), hut_pt(u + 0.2, -0.3, hz0 + 0.7)], 0.05, CHAR, segs=6, taper=0.2)
    else:
        tube(f"Raf{k}", [hut_pt(u, -HD / 2, hz0 + HH), hut_pt(u, 0, hz0 + 2.8)], 0.05, CHAR, segs=6, taper=0.2)
        tube(f"RafF{k}", [hut_pt(u, HD / 2, hz0 + HH), hut_pt(u, 0.3, hz0 + 2.7)], 0.05, OAKG, segs=6, taper=0.2)
# inside: darkness, and in it two hostile-green Sluagh eyes (the only green in the frame)
bpy.ops.mesh.primitive_cube_add(size=1.0)
inner_box = bpy.context.object
inner_box.location = hut_pt(0, 0, hz0 + 0.8)
inner_box.scale = (HW - 1.0, HD - 1.0, 1.6)
inner_box.rotation_euler = (0, 0, HUT_A + math.pi / 2)
inner_box.data.materials.append(simple_mat("HutDark", (0.01, 0.01, 0.012, 1), 0.95))
inner_box.visible_shadow = False
EYE = bpy.data.materials.new("SluaghEye")
EYE.use_nodes = True
en = EYE.node_tree.nodes
en.remove(en["Principled BSDF"])
em = en.new("ShaderNodeEmission")
em.inputs["Color"].default_value = (0.47, 1.0, 0.04, 1)  # #B6FF3A
em.inputs["Strength"].default_value = 40.0
EYE.node_tree.links.new(em.outputs[0], en["Material Output"].inputs["Surface"])
for s_ in (-1, 1):
    p = hut_pt(0.6 + s_ * 0.055, HD / 2 + 0.45, hz0 + 1.12)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.022, location=p)
    bpy.context.object.data.materials.append(EYE)
    bpy.context.object.visible_shadow = False
# a broken spear and a dropped targe outside the hut door
tube("Spear", [hut_pt(1.6, HD / 2 + 1.4, H(*hut_pt(1.6, HD / 2 + 1.4, 0).xy, 2) + 0.04),
               hut_pt(0.2, HD / 2 + 2.7, H(*hut_pt(0.2, HD / 2 + 2.7, 0).xy, 2) + 0.05)], 0.018, ASHWOOD, segs=6, taper=0.0)

# ================================================================ the court's toll wall across the Gap, and its broken gate
random.seed(61)
gate_x = rx(WALL_Y)
x = -150.0
seg = 0
while x < 135.0:
    y = WALL_Y + 3.0 * math.sin(x / 25.0)
    if abs(x - gate_x) < 2.2:
        x += 0.4
        continue
    hgt = 1.7 + 0.4 * nz(x, 0, 0.05, 3.0)
    if (-70 < x < -58) or (40 < x < 52) or (95 < x < 101):
        hgt = 0.35  # tumbled gaps
    ground = H(x, y, 1 if (x < NEAR[0] or x > NEAR[1]) else 2)
    zz = ground - 0.1
    while zz < ground + hgt:
        Ls = random.uniform(0.45, 0.8)
        place(f"TW{seg}", random.choice(WALLST), (x + random.uniform(-0.05, 0.05), y + random.uniform(-0.12, 0.12), zz),
              (Ls * 0.55, 0.35, 0.33), (random.uniform(-0.12, 0.12), random.uniform(-0.12, 0.12), math.atan(0.12 * math.cos(x / 25.0)) + random.uniform(-0.15, 0.15)))
        seg += 1
        zz += 0.26
    x += random.uniform(0.42, 0.62)
for s_ in (-1, 1):  # gate pillars: two tall split granite posts
    px = gate_x + s_ * 2.3
    py = WALL_Y + 3.0 * math.sin(px / 25.0)
    place(f"GatePost{s_}", ANGULAR[s_ % 10], (px, py, H(px, py, 2) - 0.3), (0.45, 0.4, 3.2), (0, 0.05 * s_, 0.3))
# the gate: a heavy timber leaf thrown down across the road, drifted over
gp = Vector((gate_x + 0.3, WALL_Y - 2.0, 0))
for k in range(6):
    p0 = Vector((gp.x - 1.8, gp.y + k * 0.24 - 0.6, H(gp.x - 1.8, gp.y, 2) + 0.06))
    p1 = Vector((gp.x + 1.7, gp.y + k * 0.24 - 0.5, H(gp.x + 1.7, gp.y, 2) + 0.1))
    sweep(f"Gate{k}", [p0, p1], 0.2, 0.07, Vector((0, 0, 1)), DEAL_SNOW, irregular=0.1, seed=k)
for k in range(2):
    p0 = Vector((gp.x - 1.5 + k * 3.0, gp.y - 0.75, H(gp.x, gp.y, 2) + 0.15))
    sweep(f"GateBrace{k}", [p0, p0 + Vector((0.1, 1.5, 0))], 0.14, 0.06, Vector((0, 0, 1)), DEAL_SNOW, seed=10 + k)

# ================================================================ road cairns, a cross-slab at the gate
def cairn(name, cx, cy, R, Ht, nstones, seed, fine=2):
    rnd = random.Random(seed)
    base = H(cx, cy, fine)
    for i in range(nstones):
        t = rnd.random()
        zz = Ht * (1 - math.sqrt(1 - t))
        r = R * (1 - zz / Ht) * math.sqrt(rnd.uniform(0.3, 1.0))
        a = rnd.uniform(0, 6.28)
        s = R * 0.34 * rnd.uniform(0.6, 1.25) * (1.0 - 0.35 * zz / Ht)
        place(f"{name}{i}", rnd.choice(ANGULAR_SNOW if zz > Ht * 0.3 else ANGULAR), (cx + math.cos(a) * r, cy + math.sin(a) * r, base + zz - 0.1),
              s, (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), a))


for k, y in enumerate((-40.0, 8.0, 62.0, 105.0, 148.0)):
    cairn(f"RoadCairn{k}", rx(y) + (3.2 if k % 2 else -3.4), y, 0.75, 1.1, 60, 70 + k)
for k, y in enumerate((230.0, 330.0, 430.0, 540.0, 650.0)):
    cairn(f"FarCairn{k}", rx(y) + 4.0, y, 1.0, 1.4, 40, 80 + k, fine=1)
bm = bmesh.new()  # cross-slab: a thin granite slab with a ring cross pecked in relief
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=18, use_grid_fill=True)
for v in bm.verts:
    p = v.co.copy()
    u, w_ = p.x, p.z + 0.5
    ring = abs(math.hypot(u, (w_ - 0.78) * 1.0) - 0.17) < 0.03
    cross = (abs(u) < 0.035 and 0.35 < w_ < 1.0) or (abs(w_ - 0.78) < 0.035 and abs(u) < 0.24)
    p.x *= 0.62 * (1 - 0.15 * w_)
    p.y *= 0.14
    p.z = w_ * 1.45
    if p.y < 0 and (ring or cross):
        p.y += 0.012  # the cross stands proud where the ground round it was pecked away
    elif p.y < 0:
        p.y += 0.022 * noise.noise(Vector((u * 8, w_ * 8, 3)))
    p += 0.03 * Vector((noise.noise(p * 2), 0, noise.noise(p * 2 + Vector((3, 0, 0)))))
    v.co = p
me = bpy.data.meshes.new("CrossSlab")
bm.to_mesh(me)
bm.free()
me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
me.materials.append(GRANITE_DRESSED)
cs_p = Vector((gate_x + 4.2, WALL_Y - 3.0, 0))
cs = place("CrossSlab", me, (cs_p.x, cs_p.y, H(cs_p.x, cs_p.y, 2) - 0.25), 1.0, (math.radians(-5), math.radians(7), math.radians(200)))

# ================================================================ the dead pony on the road down the far side, wolf-eaten, and its spilled load
pz = H(PONY.x, PONY.y, 2) - 0.12
PR = Euler((0, 0, math.radians(75))).to_matrix()  # lying on its side, back to the road, head downhill


def pw(v):
    return Vector((PONY.x, PONY.y, pz)) + PR @ Vector(v)


for k, (c, sc_) in enumerate((((0.0, 0, 0.3), (0.62, 0.3, 0.34)), ((-0.55, 0.02, 0.3), (0.4, 0.33, 0.36)), ((0.5, 0.0, 0.3), (0.36, 0.28, 0.33)))):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=14, radius=1.0, location=pw(c))
    o = bpy.context.object
    o.scale = sc_
    o.rotation_euler = (math.radians(70), 0, math.radians(75))  # rolled onto its side
    o.data.materials.append(HIDE_SNOW)
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
tube("PonyNeck", [pw((0.75, 0.0, 0.32)), pw((1.05, -0.12, 0.25)), pw((1.3, -0.3, 0.15))], 0.15, HIDE_SNOW, segs=12, taper=0.35)
bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, radius=1.0, location=pw((1.48, -0.42, 0.12)))
o = bpy.context.object
o.scale = (0.27, 0.11, 0.12)
o.rotation_euler = (math.radians(80), 0, math.radians(75) - 0.7)
o.data.materials.append(HIDE)
o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
MANE = simple_mat("Mane", (0.03, 0.025, 0.02, 1), 0.8, bump=1.0, bscale=200)
tube("PonyMane", [pw((0.7, 0.05, 0.5)), pw((1.0, -0.05, 0.42)), pw((1.25, -0.22, 0.3))], 0.05, MANE, segs=8, taper=0.3, rough=0.5)
for k, (a0, a1) in enumerate((((0.45, -0.15, 0.1), (0.65, -0.95, 0.15)), ((0.55, -0.12, 0.12), (0.95, -0.8, 0.12)),
                              ((-0.55, -0.15, 0.1), (-0.5, -1.0, 0.2)), ((-0.65, -0.1, 0.12), (-0.95, -0.85, 0.12)))):
    p0, p1 = pw(a0), pw(a1)
    tube(f"PonyLeg{k}", [p0, p0.lerp(p1, 0.5) + Vector((0, 0, 0.04)), p1], 0.05, HIDE, segs=8, taper=0.45)
    tube(f"Hoof{k}", [p1, p1 + (p1 - p0).normalized() * 0.08], 0.045, simple_mat(f"HoofM{k}", (0.03, 0.03, 0.03, 1), 0.5), segs=8, taper=0.0)
for k in range(5):  # a few ribs where the wolves opened the belly
    xk = -0.2 + k * 0.1
    pts = [pw((xk, -0.18 - 0.12 * math.sin(i / 6 * 3.1416), 0.18 + 0.32 * i / 6)) for i in range(7)]
    tube(f"Rib{k}", pts, 0.013, BONE, segs=6, taper=0.2, rough=0.1)
bpy.ops.mesh.primitive_circle_add(vertices=32, radius=1.0, fill_type="NGON", location=pw((0.0, -0.75, 0.03)))
st_ = bpy.context.object
st_.scale = (1.1, 0.6, 1)
st_.data.materials.append(GORE)
# its creels spilled: wicker baskets and turf sods on the road
WICKER = simple_mat("Wicker", (0.2, 0.15, 0.09, 1), 0.8, bump=1.0, bscale=90, var=0.5)
for k in range(20):
    x, y = PONY.x + random.uniform(-2.8, 2.5), PONY.y + random.uniform(0.6, 2.8)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, y, H(x, y, 2) + 0.04))
    o = bpy.context.object
    o.scale = (0.26, 0.13, 0.08)
    o.rotation_euler = (random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3), random.uniform(0, 3.14))
    o.data.materials.append(SOD_SNOW)

# ================================================================ the wolf pack coming down the shoulder
def wolf(name, loc, yaw, s=1.0, gait=0.0, fur=False):
    """A grey wolf at a trot: deep chest, narrow waist, long legs, ruff at the neck, long snout, low bushy tail."""
    root = bpy.data.objects.new(name, None)
    COL.objects.link(root)
    root.location = loc
    root.rotation_euler = (0, 0, yaw)
    root.scale = (s, s, s)
    parts = (((-0.12, 0, 0.6), (0.42, 0.15, 0.17), 0.0),   # loins
             ((0.25, 0, 0.6), (0.36, 0.19, 0.25), 0.0),    # deep chest
             ((0.5, 0, 0.72), (0.2, 0.17, 0.22), -0.5),    # ruff and neck
             ((0.7, 0, 0.8), (0.13, 0.1, 0.1), 0.0),       # skull
             ((0.85, 0, 0.765), (0.12, 0.045, 0.05), 0.25))  # long snout
    for k, (p, sc_, ry) in enumerate(parts):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=18, ring_count=10, radius=1.0)
        o = bpy.context.object
        o.parent = root
        o.location = p
        o.scale = sc_
        o.rotation_euler = (0, ry, 0)
        o.data.materials.append(FUR)
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
        o.modifiers.new("Sub", "SUBSURF").render_levels = 1
    for s_ in (-1, 1):  # ears, pricked
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=0.035, depth=0.09)
        o = bpy.context.object
        o.parent = root
        o.location = (0.66, s_ * 0.05, 0.9)
        o.rotation_euler = (s_ * 0.2, -0.2, 0)
        o.data.materials.append(FUR)
    for k, (lx, ly, ph, front) in enumerate(((0.33, 0.08, 0.0, 1), (0.33, -0.08, 3.1, 1), (-0.36, 0.08, 3.1, 0), (-0.36, -0.08, 0.0, 0))):
        sw = 0.22 * math.sin(gait + ph)
        lift = max(0.0, 0.1 * math.sin(gait + ph + 1.4))
        top_ = Vector((lx, ly, 0.58))
        if front:
            knee = Vector((lx + sw * 0.5, ly, 0.3 + lift))
        else:
            knee = Vector((lx + 0.08 + sw * 0.3, ly, 0.38 + lift))  # hock behind
            top_ = Vector((lx - 0.02, ly, 0.6))
        foot = Vector((lx + sw, ly, 0.03 + lift))
        tube(f"{name}Leg{k}", [top_, knee, foot], 0.032 if front else 0.04, FUR, segs=6, taper=0.45, parent=root)
        tube(f"{name}Paw{k}", [foot, foot + Vector((0.05, 0, -0.01))], 0.022, FUR, segs=6, taper=0.0, parent=root)
    if fur:
        for o in [c for c in root.children if c.type == "MESH" and c.name.startswith("Sphere")]:
            o.modifiers.new("Fur", "PARTICLE_SYSTEM")
            st = o.particle_systems[-1].settings
            st.type = "HAIR"
            st.count = 1400
            st.hair_length = 0.075 / max(o.scale) * 0.9
            st.render_type = "PATH"
            st.child_type = "INTERPOLATED"
            st.rendered_child_count = 7
            st.child_length = 0.9
            st.child_length_threshold = 0.3
            st.clump_factor = 0.4
            st.roughness_1 = 0.02
            st.normal_factor = 0.5
            st.object_align_factor = (-0.12, 0.0, -0.04)
            st.root_radius = 0.7
            st.tip_radius = 0.1
            st.radius_scale = 0.012
            o.data.materials.append(WOLFHAIR)
            st.material = len(o.data.materials)
    tube(f"{name}Tail", [Vector((-0.5, 0, 0.62)), Vector((-0.68, 0, 0.5)), Vector((-0.8, 0, 0.38)), Vector((-0.86, 0, 0.3))], 0.055, FUR, segs=8, taper=0.3, parent=root, rough=0.3)
    return root


random.seed(88)
# The pack is NOT placed: primitive-built wolves read as sheep or clay dogs at this distance (see notes.md, known gaps).
# Their tracks cross the drift instead; the wolf() builder stays for a later sculpted pass.
for k, (x, y) in enumerate(WOLVES if os.environ.get("WOLVES") else ()):
    yaw = (math.atan2(-6.0 - y, 12.0 - x) if k < 3 else math.radians(195)) + random.uniform(-0.2, 0.2)  # the near two trot toward the road, the rim three lope west along the skyline
    wolf(f"Wolf{k}", (x, y, H(x, y, 2) - 0.03), yaw, s=random.uniform(0.95, 1.08), gait=random.uniform(0, 6.3))

# ================================================================ far side: Barrowdeep's passage-tomb cairns and Dunkeel on its crag
CAIRN_FAR = granite_material("CairnFar", snowcap=False, pink=0.85, dark=1.25)  # pale grey heaped stone, as at Carrowkeel
for k, (ox, oy, R, Ht) in enumerate(((0, 0, 22, 12.5), (75, -50, 15, 8.0), (-62, 38, 12, 6.5), (30, 80, 9, 5.0), (-20, -95, 8, 4.4))):
    cx, cy = BARROW.x + ox, BARROW.y + oy
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1.0)
    o = bpy.context.object
    for v in o.data.vertices:
        if v.co.z < 0:
            v.co.z = 0
        v.co += v.co.normalized() * (0.06 * noise.noise(v.co * 6 + Vector((k, 0, 0))) + 0.03 * noise.noise(v.co * 25 + Vector((0, k, 0))))
        v.co.z *= 1 + 0.25 * (1 - v.co.z)  # steep heaped flanks, a rounded crown
    o.scale = (R, R, Ht)
    o.location = (cx, cy, H(cx, cy, 0) - 1.5)
    o.data.materials.append(CAIRN_FAR)
    dsp = o.modifiers.new("Sub", "SUBSURF")
    dsp.render_levels = 2
    # its kerb of stones and, on the biggest, the dark mouth of the passage facing the road
    for i in range(0):  # kerb ring left out: at this distance it read as the rim of a disc
        a = i / int(R * 2.2) * 6.2832
        place(f"Kerb{k}_{i}", random.choice(ANGULAR_SNOW), (cx + math.cos(a) * R * 1.02, cy + math.sin(a) * R * 1.02, H(cx, cy, 0) - 0.3),
              R * 0.07, (0, 0, a))
mouth = BARROW + Vector((8.6, -25.6, 0))
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(mouth.x, mouth.y, H(BARROW.x, BARROW.y, 0) + 1.0))
o = bpy.context.object
o.scale = (2.0, 1.6, 2.2)
o.rotation_euler = (0, 0, math.atan2(-mouth.y, -mouth.x))
o.data.materials.append(simple_mat("Mouth", (0.004, 0.004, 0.005, 1), 0.95))
# a portal dolmen below the cairns
dpos = BARROW + Vector((70.0, -90.0, 0))
dzz = H(dpos.x, dpos.y, 0)
for k, (ox, oy) in enumerate(((-1.4, -0.8), (1.4, -0.8), (0, 1.3))):
    place(f"DolPort{k}", ANGULAR[k], (dpos.x + ox, dpos.y + oy, dzz - 0.3), (0.7, 0.5, 3.4 - k * 0.7), (0, 0, 0.3 * k))
place("DolCap", SLABS[2], (dpos.x, dpos.y + 0.1, dzz + 2.3), (3.6, 2.6, 1.4), (0.2, -0.15, 0.4))

# Dunkeel: a tall tower house on the crag, its bawn wall round the summit, a gate tower, no fire anywhere
DK = simple_mat("DunkeelStone", (0.06, 0.06, 0.065, 1), 0.85, bump=0.5, bscale=3, var=0.5)  # the Unlit's hold: dark, wet, no light in it
dkz = H(DUNKEEL.x, DUNKEEL.y, 0)


def box(name, c, size, rot=0.0, mtl=DK):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=c)
    o = bpy.context.object
    o.scale = size
    o.rotation_euler = (0, 0, rot)
    o.data.materials.append(mtl)
    o.name = name
    return o


CRAG = granite_material("CragRock", snowcap=False, pink=0.95, dark=0.32)
CRAGST = [stone_mesh(f"Crag{k}", 700 + k, random.uniform(0.8, 1.2), random.uniform(0.7, 1.0), random.uniform(0.8, 1.2), nplanes=9, cutlo=0.25, material=CRAG, round_=0.15) for k in range(6)]
random.seed(707)
crag_top = dkz
for k in range(34):
    a_ = random.uniform(0, 6.3)
    r_ = 48.0 * math.sqrt(random.random())
    hgt = 95.0 * (1 - (r_ / 52.0) ** 1.6)
    x, y = DUNKEEL.x + math.cos(a_) * r_ * 1.2, DUNKEEL.y + math.sin(a_) * r_
    s_ = random.uniform(20.0, 34.0)
    place(f"CragMass{k}", random.choice(CRAGST), (x, y, dkz + hgt - s_ * 0.9), (s_, s_ * random.uniform(0.7, 1.0), s_ * random.uniform(0.9, 1.3)),
          (random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), random.uniform(0, 6.3)))
    crag_top = max(crag_top, dkz + hgt - 4.0)
tz = crag_top - 1.0
box("DunTower", (DUNKEEL.x, DUNKEEL.y, tz + 14.0), (17.0, 13.0, 28.0), 0.4)
for i in range(10):  # crenellations
    a = i / 10
    for (ux, uy) in ((a * 13 - 6.5, 5.1), (a * 13 - 6.5, -5.1)):
        p = Vector((ux, uy, 0))
        p.rotate(Euler((0, 0, 0.4)))
        box(f"DunMer{i}{uy}", (DUNKEEL.x + p.x * 1.3, DUNKEEL.y + p.y * 1.3, tz + 28.6), (1.1, 0.8, 1.4), 0.4)
box("DunTurret", (DUNKEEL.x + 7.5, DUNKEEL.y - 7.5, tz + 16.0), (5.0, 5.0, 32.0), 0.4)
box("DunHall", (DUNKEEL.x - 12.0, DUNKEEL.y + 6.0, tz + 3.0), (14.0, 7.0, 8.0), 0.4)
box("DunHallRoof", (DUNKEEL.x - 12.0, DUNKEEL.y + 6.0, tz + 8.0), (14.5, 5.0, 2.5), 0.4, simple_mat("Slate", (0.05, 0.055, 0.06, 1), 0.5))
for i in range(64):  # bawn wall on the crag edge
    a = i / 64 * 6.2832
    rr_ = 22.0 + 3.0 * math.sin(a * 3)
    x, y = DUNKEEL.x + math.cos(a) * rr_ * 1.25, DUNKEEL.y + math.sin(a) * rr_
    if abs(a - 4.4) < 0.12:
        continue
    box(f"Bawn{i}", (x, y, tz - 6.0 + 2.5), (5.0, 1.3, 5.0 + random.uniform(-0.6, 0.6)), a + math.pi / 2)
box("DunGate", (DUNKEEL.x + math.cos(4.4) * 22 * 1.25, DUNKEEL.y + math.sin(4.4) * 22, tz - 1.0), (7.0, 6.0, 10.0), 4.4)
# Dunkeel's own beacon cresset, also cold: a black basket on the tower top
tube("DunCresset", [Vector((DUNKEEL.x, DUNKEEL.y, tz + 28.0)), Vector((DUNKEEL.x, DUNKEEL.y, tz + 32.0))], 0.5, IRON, segs=6, taper=-0.6)
# the town below the crag: a scatter of roofless cabins along the approach
for k in range(26):
    a = random.uniform(3.6, 5.4)
    r = random.uniform(110, 230)
    x, y = DUNKEEL.x + math.cos(a) * r, DUNKEEL.y + math.sin(a) * r
    box(f"Cabin{k}", (x, y, H(x, y, 0) + 1.3), (random.uniform(6, 9), random.uniform(3.5, 4.5), 2.6), random.uniform(0, 3.14), GRANITE_SNOW)
    if k % 3:
        box(f"CabinRoof{k}", (x, y, H(x, y, 0) + 3.2), (random.uniform(6, 9), 3.0, 1.4), random.uniform(0, 3.14), simple_mat(f"Thatch{k}", (0.13, 0.1, 0.07, 1), 0.95, bump=1.0, bscale=10, var=0.5))

# ================================================================ the road down the far side: a trodden ribbon with cairns, beyond the near ground
bm = bmesh.new()
prev = None
ys = [150.0 + i * 2.5 for i in range(int((2150 - 150) / 2.5))]
for y in ys:
    x = rx(y)
    t = Vector((rx(y + 1) - x, 1.0, 0)).normalized()
    side = Vector((-t.y, t.x, 0))
    w_ = 1.4 + 0.5 * nz(x, y, 0.05, 2.0)
    pa, pb = Vector((x, y, 0)) + side * w_, Vector((x, y, 0)) - side * w_
    pa.z = H(pa.x, pa.y, 1 if y < 700 else 0) + 0.18
    pb.z = H(pb.x, pb.y, 1 if y < 700 else 0) + 0.18
    v1, v2 = bm.verts.new(pa), bm.verts.new(pb)
    if prev:
        bm.faces.new((prev[0], prev[1], v2, v1))
    prev = (v1, v2)
me = bpy.data.meshes.new("FarRoad")
bm.to_mesh(me)
bm.free()
ROADM = simple_mat("FarRoadMud", (0.12, 0.1, 0.085, 1), 0.8, bump=0.3, bscale=1.0, var=0.7)
me.materials.append(ROADM)
link_obj("FarRoad", me)

bm = bmesh.new()
prev = None
for i in range(260):
    t = i / 259
    y = LOUGH.y + 120 + t * (DUNKEEL.y - 260 - LOUGH.y - 120)
    x = LOUGH.x + (DUNKEEL.x - 140 - LOUGH.x) * t + 45 * math.sin(t * 17) + 18 * math.sin(t * 41)
    wdt = 3.0 + 2.0 * t
    t2 = Vector((1, 0, 0))
    pa, pb = Vector((x - wdt, y, 0)), Vector((x + wdt, y, 0))
    pa.z = H(pa.x, pa.y, 0) + 0.3
    pb.z = H(pb.x, pb.y, 0) + 0.3
    zz = min(pa.z, pb.z)
    pa.z = pb.z = zz
    v1, v2 = bm.verts.new(pa), bm.verts.new(pb)
    if prev:
        bm.faces.new((prev[0], prev[1], v2, v1))
    prev = (v1, v2)
me = bpy.data.meshes.new("River")
bm.to_mesh(me)
bm.free()
me.materials.append(WATER)
link_obj("River", me)
fw = []
for v in far.data.vertices:
    x, y, zz = v.co
    floor_ = 1 - smooth(halfw(y) * 0.6, halfw(y) * 1.1, abs(x - vc(y)))
    fw.append(floor_ * smooth(200.0, 500.0, y) * (1 - smooth(2600.0, 3200.0, y)) * smooth(0.0, 0.4, fbm(x, y, 0.004, 71.0, 3) + 0.3))
add_ps(far, "erratic", ROCKS, 9000, fw, 2.6, 0.7)

# ================================================================ sky, cloud cap on the tops, haze
world = bpy.data.worlds.new("Winter")
sc.world = world
world.use_nodes = True
wn, wl = world.node_tree.nodes, world.node_tree.links
bg = wn["Background"]
wtc = wn.new("ShaderNodeTexCoord")
wsep = wn.new("ShaderNodeSeparateXYZ")
wl.new(wtc.outputs["Generated"], wsep.inputs[0])
wmp = wn.new("ShaderNodeMapping")
wmp.inputs["Scale"].default_value = (1.0, 1.0, 3.0)
wl.new(wtc.outputs["Generated"], wmp.inputs[0])
cl = wn.new("ShaderNodeTexNoise")
cl.inputs["Scale"].default_value = 3.0
cl.inputs["Detail"].default_value = 12.0
cl.inputs["Roughness"].default_value = 0.6
cl.inputs["Distortion"].default_value = 0.12
wl.new(wmp.outputs[0], cl.inputs["Vector"])
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.14, 0.15, 0.17, 1)
ramp.color_ramp.elements[1].color = (0.34, 0.35, 0.38, 1)
ramp.color_ramp.elements[0].position = 0.4
ramp.color_ramp.elements[1].position = 0.62
wl.new(cl.outputs["Fac"], ramp.inputs[0])
dirn = wn.new("ShaderNodeVectorMath")
dirn.operation = "DOT_PRODUCT"
dirn.inputs[1].default_value = (-0.68, -0.68, 0.18)
wl.new(wtc.outputs["Generated"], dirn.inputs[0])
glow = wn.new("ShaderNodeMapRange")
glow.inputs[1].default_value = 0.55
glow.inputs[2].default_value = 1.0
wl.new(dirn.outputs["Value"], glow.inputs[0])
gm = wn.new("ShaderNodeMix")
gm.data_type = "RGBA"
gm.blend_type = "ADD"
gm.inputs["B"].default_value = (0.6, 0.52, 0.42, 1)  # pale straw where the low sun sits behind thin cloud, not ember orange
wl.new(glow.outputs[0], gm.inputs["Factor"])
wl.new(ramp.outputs[0], gm.inputs["A"])
hz_ = wn.new("ShaderNodeMapRange")
hz_.inputs[1].default_value = 0.5
hz_.inputs[2].default_value = 0.8
hz_.inputs[3].default_value = 1.3
hz_.inputs[4].default_value = 0.6
wl.new(wsep.outputs["Z"], hz_.inputs[0])
wmul = wn.new("ShaderNodeMix")
wmul.data_type = "RGBA"
wmul.blend_type = "MULTIPLY"
wmul.inputs["Factor"].default_value = 1.0
wl.new(gm.outputs["Result"], wmul.inputs["A"])
cmb = wn.new("ShaderNodeCombineColor")
for i in range(3):
    wl.new(hz_.outputs[0], cmb.inputs[i])
wl.new(cmb.outputs[0], wmul.inputs["B"])
tint = wn.new("ShaderNodeMix")
tint.data_type = "RGBA"
tint.blend_type = "MULTIPLY"
tint.inputs["Factor"].default_value = 1.0
tint.inputs["B"].default_value = (0.88, 0.94, 1.06, 1)
wl.new(wmul.outputs["Result"], tint.inputs["A"])
wl.new(tint.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "1.8"))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 2500, 200))
fogbox = bpy.context.object
fogbox.scale = (8000, 11000, 900)
fm, fn, fl = mat("Haze")
fn.remove(fn["Principled BSDF"])
fv = fn.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.8, 0.84, 0.9, 1)
fgeo = fn.new("ShaderNodeNewGeometry")
fsp = fn.new("ShaderNodeSeparateXYZ")
fl.new(fgeo.outputs["Position"], fsp.inputs[0])


def fmr(src, a, b_, lo, hi):
    x = node(fn, "ShaderNodeMapRange", **{"From Min": a, "From Max": b_, "To Min": lo, "To Max": hi})
    fl.new(src, x.inputs[0])
    return x.outputs[0]


def fmath(op, a, b_):
    x = fn.new("ShaderNodeMath")
    x.operation = op
    for k, v in enumerate((a, b_)):
        if isinstance(v, float):
            x.inputs[k].default_value = v
        else:
            fl.new(v, x.inputs[k])
    return x.outputs[0]


fnz = node(fn, "ShaderNodeTexNoise", Scale=0.008, Detail=8.0, Roughness=0.65)
fl.new(fgeo.outputs["Position"], fnz.inputs["Vector"])
torn = fmr(fnz.outputs["Fac"], 0.42, 0.66, 0.0, 1.5)
base_d = float(os.environ.get("HAZE", "0.00007"))
dens = fmath("ADD", base_d, 0.0)
# cloud cap: thick above +185 m on the summits, torn, so tors come and go in it
cap = fmath("MULTIPLY", fmr(fsp.outputs["Z"], 185.0, 260.0, 0.0, 0.012), torn)
near_top = None
for (px, py, rad) in ((-480.0, 260.0, 380.0), (540.0, -110.0, 360.0), (-1700.0, 5000.0, 1500.0), (700.0, 5600.0, 1400.0)):
    dv = fn.new("ShaderNodeVectorMath")
    dv.operation = "DISTANCE"
    dv.inputs[1].default_value = (px, py, 0.0)
    flat = fn.new("ShaderNodeCombineXYZ")
    fl.new(fsp.outputs["X"], flat.inputs[0])
    fl.new(fsp.outputs["Y"], flat.inputs[1])
    fl.new(flat.outputs[0], dv.inputs[0])
    m_ = fmr(dv.outputs["Value"], rad * 0.6, rad, 1.0, 0.0)
    near_top = m_ if near_top is None else fmath("MAXIMUM", near_top, m_)
cap = fmath("MULTIPLY", cap, near_top)
dens = fmath("ADD", dens, cap)
# a low mist lying in the far valley under -250 m, and the Gap's own spindrift near the ground
low = fmath("MULTIPLY", fmr(fsp.outputs["Z"], -250.0, -280.0, 0.0, 0.0005), torn)
dens = fmath("ADD", dens, low)
dens = fmath("MULTIPLY", dens, float(os.environ.get("FOG", "1.0")))
fl.new(dens, fv.inputs["Density"])
fl.new(fv.outputs[0], fn["Material Output"].inputs["Volume"])
ftr = fn.new("ShaderNodeBsdfTransparent")
fl.new(ftr.outputs[0], fn["Material Output"].inputs["Surface"])
fogbox.data.materials.append(fm)
fogbox.visible_shadow = False

sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = float(os.environ.get("SUN", "5.0"))
sun.angle = math.radians(5)
sun.color = (1.0, 0.93, 0.84)
so_ = link_obj("Sun", sun)
so_.rotation_euler = (math.radians(float(os.environ.get("SUNX", "77"))), 0, math.radians(float(os.environ.get("SUNZ", "-45"))))  # low in the SW

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "over":  # 02: from the north lip of the col, down the far side: the dead pony, the road, Barrowdeep, the lough, Dunkeel
    cy_ = 66.0
    cx_ = rx(cy_) - 0.6
    co.location = (cx_, cy_, H(cx_, cy_, 2) + 1.8)
    target = Vector((80.0, 1500.0, -250.0))
    cam.lens = 30
    focus, fstop = 16.0, 11.0
else:  # 01: the cold beacon, the watch hut, the toll wall; the west shoulder rising behind, the pack coming down it
    cx_, cy_ = 7.0, -13.0
    co.location = (cx_, cy_, H(cx_, cy_, 2) + 2.1)
    target = Vector((BEA.x - 7.0, BEA.y + 12.0, bz + 5.0))
    cam.lens = 22
    focus, fstop = 38.0, 11.0
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
cam.dof.use_dof = True
cam.dof.focus_distance = focus
cam.dof.aperture_fstop = fstop
cam.clip_end = 20000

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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.45"))
if os.environ.get("CROP"):  # full-size detail check of one region: CROP=x0,x1,y0,y1 as fractions (y from the bottom)
    x0, x1, y0, y1 = (float(v) for v in os.environ["CROP"].split(","))
    r.use_border, r.use_crop_to_border = True, True
    r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = x0, x1, y0, y1
r.filepath = OUT
r.image_settings.file_format = "PNG"
from bpy_extras.object_utils import world_to_camera_view
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
for nm, p in (("beacon top", Vector((BEA.x, BEA.y, ztop))), ("hut door", hut_pt(0.6, HD / 2, hz0 + 1.0)), ("wall@-60", Vector((-60.0, WALL_Y + 3 * math.sin(-60 / 25), H(-60, WALL_Y, 2) + 1.5))),
("pony", Vector((PONY.x, PONY.y, pz + 0.3))),
              ("barrow", Vector((BARROW.x, BARROW.y, H(BARROW.x, BARROW.y, 0) + 4))), ("dunkeel", Vector((DUNKEEL.x, DUNKEEL.y, tz + 20))), ("lough", Vector((LOUGH.x, LOUGH.y, lz)))):
    v = world_to_camera_view(sc, co, p)
    dvec = p - co.location
    hit, loc, nrm, idx, ob, mtx = sc.ray_cast(dg, co.location, dvec.normalized(), distance=dvec.length - 0.5)
    print(f"PROJ {nm}: x={v.x*1600:.0f} y={(1-v.y)*900:.0f} in_front={v.z>0} blocked_by={ob.name if hit else None}")
if os.environ.get("NORENDER"):
    print("built; camera at", tuple(round(c, 2) for c in co.location))
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
