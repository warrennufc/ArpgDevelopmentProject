"""Barrowdeep, Act 2: the barrow mouth. The great passage-tomb cairn on the limestone spur above the valley,
its passage turned into the gate of a fallen Gallowglass hold that runs down into the caves beneath.
Standalone concept art, photoreal Blender/Cycles. Not a game view.

Run:
  python 01_the_barrow_mouth.py -- out.png 48              (CAM=mouth, the default)
  CAM=kerb python 01_the_barrow_mouth.py -- out.png 48     (02, the threshold up close)
  python snow_post.py out.png 01_the_barrow_mouth.jpg 0.5  (falling sleet, grade, grain)
Env: CAM=mouth|kerb, PCT=50 for half-size tests, VEG=1.0 scales vegetation, NORENDER=1 builds only,
     CROP=x0,x1,y0,y1 renders one region at full size.

Self-contained (no exec, no pickle). The helpers below are copied from the Slieve Morne cold-beacon scene
(PR 112) so the Act 2 packs share one look; everything from "the land" down is this scene.
The land is one function H(x, y): a limestone spur (karst pavement, clints and grikes) carrying a line of
passage-tomb cairns, an escarpment falling north to the valley floor and Dunkeel's crag, and the snowy
granite range of the Gap far to the south, where the player came from.
"""
import math, os, random, sys
import bpy, bmesh
import numpy as np
from mathutils import Vector, Euler, Matrix, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/barrow_mouth.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "mouth")
VEG = float(os.environ.get("VEG", "1.0"))
random.seed(2112)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

# ================================================================ helpers (copied from the PR 112 Slieve Morne scene)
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




def upright(o):
    """Particle HAIR instances in Blender 5.3 put the object's local Y up (use_rotations, OB_Z), so plant meshes
    built Z-up are turned Z->Y once, in their mesh data."""
    o.data.transform(Matrix.Rotation(-math.pi / 2, 4, "X"))
    return o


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


def set_attr(obj, name, arr):
    a = obj.data.attributes.new(name, "FLOAT", "POINT")
    a.data.foreach_set("value", np.clip(arr, 0.0, 1.0).astype(np.float32).ravel())


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


# ================================================================ the land
CAIRN = Vector((0.0, 0.0, 0.0))   # the great cairn, centre; its passage opens east (+x), toward the camera side
R_C, H_C = 15.0, 6.2             # radius at the kerb, height
ENT_A = math.radians(-8.0)       # the entrance faces a little south of east
DOL = Vector((62.0, 26.0, 0.0))  # behind the camera in 01 (the doline did not read at eye level; see notes)  # a collapse doline into the caves beneath, roped and staked by the court
DOL_R = 2.6
THORN = Vector((14.0, -17.0, 0.0))  # a lone wind-bent hawthorn on the spur's south edge
STONE = Vector((24.0, -13.5, 0.0))   # a standing stone beside the old track
FIRE = Vector((27.6, -14.2, 0.0))    # a dying fire in the forecourt: somebody came this far tonight
SMALL_CAIRNS = ((-50.0, -22.0, 7.0, 3.0), (-112.0, -31.0, 8.5, 3.5), (-215.0, -18.0, 10.0, 4.2), (-62.0, 30.0, 6.5, 2.8))
DUNKEEL = Vector((-1380.0, 1930.0, 0.0))
GAP_PEAKS = ((-1100.0, -1800.0, 520.0, 640.0), (-250.0, -2300.0, 470.0, 620.0), (-2300.0, -1300.0, 430.0, 760.0),
             (-3400.0, -400.0, 380.0, 900.0), (600.0, -2600.0, 420.0, 700.0))
FAR_RANGE = ((-3600.0, 2600.0, 330.0, 1100.0), (-1200.0, 4200.0, 380.0, 1300.0), (1200.0, 3600.0, 300.0, 1000.0))


def ent_dir():
    return Vector((math.cos(ENT_A), math.sin(ENT_A), 0.0))


def track_d(x, y):
    """Distance to the old track: from the south-east, past the standing stone, into the forecourt."""
    pts = ((80.0, -30.0), (45.0, -18.0), (34.0, -14.0), (26.0, -9.0), (20.0, -5.0), (17.0, -2.4))
    best = 1e9
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        vx, vy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy)))
        best = min(best, math.hypot(x - ax - vx * t, y - ay - vy * t))
    return best


def joints(x, y):
    """Distance to the nearest joint of the limestone (two joint sets, as in the Burren's clints and grikes)."""
    best = 9.0
    for ang, sp, o in ((0.38, 1.45, 3.1), (0.38 + 1.62, 2.3, 7.7)):
        u = x * math.cos(ang) + y * math.sin(ang) + 0.35 * nz(x, y, 0.35, o) + 0.12 * nz(x, y, 1.3, o + 1)
        q = u / sp
        best = min(best, abs(q - round(q)) * sp)
    return best


def pave_mask(x, y):
    p = smooth(0.06, 0.24, fbm(x, y, 0.035, 77.0, 3) + 0.25 * smooth(14.0, 4.0, math.hypot(x - 31.0, y + 9.5)) + 0.2 * smooth(10.0, 3.0, math.hypot(x - 29.0, y + 19.0)))
    p *= smooth(R_C + 4.0, R_C + 7.0, math.hypot(x, y))  # the cairn platform is turf
    p *= smooth(1.2, 2.6, track_d(x, y))
    return p


def peaks(x, y, lst):
    z = 0.0
    for (px, py, h, r) in lst:
        d2 = ((x - px) ** 2 + (y - py) ** 2) / (r * r)
        z += h * math.exp(-d2 * 1.6) * (1 + 0.18 * ridged(x, y, 0.0022, px * 0.01, 4))
    return z


def H_raw(x, y, fine=2):
    z = 2.2 * fbm(x, y, 0.006, 3.0, 3) + 0.5 * fbm(x, y, 0.03, 1.0, 3)
    z += 0.05 * max(0.0, -x - 30.0) + 0.000035 * max(0.0, -x - 30.0) ** 2  # the ridge rises gently west
    for (cx, cy, r, h) in SMALL_CAIRNS:  # each smaller cairn sits on its own knoll
        z += 3.0 * math.exp(-((x - cx) ** 2 + (y - cy) ** 2) / (2 * (r * 2.2) ** 2))
    # escarpment north: crags then a long fall to the valley floor (~-260 m)
    dn = y - (52.0 + 14.0 * nz(x, 0.0, 0.012, 5.0) + 0.04 * max(0.0, -x))
    if dn > 0:
        z -= 265.0 * (1 - math.exp(-dn / 150.0)) + 9.0 * smooth(0.0, 12.0, dn)
    # south: a gentler fall into a dale
    ds = -(y + 62.0 + 10.0 * nz(x, 0.0, 0.01, 9.0))
    if ds > 0:
        z -= 150.0 * (1 - math.exp(-ds / 260.0))
    # east, behind the camera: down to the dale too
    de = x - 140.0
    if de > 0:
        z -= 120.0 * (1 - math.exp(-de / 200.0))
    z += peaks(x, y, GAP_PEAKS) + peaks(x, y, FAR_RANGE)
    dk = math.hypot(x - DUNKEEL.x, y - DUNKEEL.y)  # Dunkeel's crag, a lone rock in the valley
    z += 70.0 * math.exp(-(dk / 70.0) ** 3) * (1 + 0.2 * nz(x, y, 0.05, 31.0))
    if fine >= 1:
        z += 0.22 * fbm(x, y, 0.25, 11.0, 3)
    if fine >= 2:
        z += 0.05 * fbm(x, y, 1.6, 13.0, 3)
    # the cairn platform: levelled turf round the kerb
    rc = math.hypot(x, y)
    base0 = 2.2 * fbm(0.0, 0.0, 0.006, 3.0, 3) + 0.5 * fbm(0.0, 0.0, 0.03, 1.0, 3)
    k = smooth(R_C + 9.0, R_C + 3.0, rc)
    z = z * (1 - k) + (base0 - 0.15 + 0.06 * (fbm(x, y, 1.6, 13.0, 3) if fine >= 2 else 0.0)) * k
    if fine >= 1:
        # karst pavement: clints stand a little proud of the turf, grikes cut down between them
        pm = pave_mask(x, y)
        if pm > 0.01:
            d = joints(x, y)
            z += pm * (0.22 + 0.06 * fbm(x, y, 0.9, 41.0, 2) - 0.5 * (1 - smooth(0.035, 0.16, d)) - 0.06 * (1 - smooth(0.16, 0.45, d)))
    # the old track is worn a little into the turf
    td = track_d(x, y)
    z -= 0.12 * (1 - smooth(0.6, 1.6, td))
    # the doline: a collapse into the cave below, steep sided, a lip of torn turf
    dd = math.hypot(x - DOL.x, (y - DOL.y) * 1.25)
    rim = DOL_R + 0.5 * nz(x, y, 0.6, 51.0)
    if dd < rim + 2.0:
        z += 0.25 * smooth(rim + 2.0, rim, dd) * smooth(rim - 0.2, rim + 0.3, dd)
        if dd < rim:
            t = dd / rim
            z -= 6.5 * (1 - t ** 5) + 0.8 * fbm(x, y, 0.8, 53.0, 3)
    return z


def H(x, y, fine=2):
    return H_raw(x, y, fine)


def build_grid(name, X0, X1, Y0, Y1, NX, NY, fine, sink=None, sink_d=2.5):
    xs = np.linspace(X0, X1, NX + 1)
    ys = np.linspace(Y0, Y1, NY + 1)
    Z = np.empty((NY + 1, NX + 1), dtype=np.float64)
    for j, y in enumerate(ys):
        y = float(y)
        for i, x in enumerate(xs):
            Z[j, i] = H(float(x), y, fine)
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


def masks(obj, X, Y, Z, k_small, k_big, near=False):
    """Per-vertex masks from the land's shape: snow in hollows and grikes and on the lee (north) side of things,
    none on steep faces or the trodden track; bare rock on the clints and steep faces; mud and wet on the track."""
    dx = float(X[0, 1] - X[0, 0])
    gy, gx = np.gradient(Z, dx)
    slope = np.hypot(gx, gy)

    def lap(k):
        P = np.pad(Z, k, mode="edge")
        return (P[2 * k:, k:-k] + P[:-2 * k, k:-k] + P[k:-k, 2 * k:] + P[k:-k, :-2 * k]) / 4.0 - Z
    conc = lap(k_small) * (2.5 if near else 0.08) + lap(k_big) * (0.35 if near else 0.02)
    big = np.vectorize(lambda x, y: fbm(x, y, 0.05 if near else 0.004, 21.0, 4))(X, Y)
    elev = np.clip(Z, -300, 600)
    score = (0.05 + conc + 0.5 * big + 0.0011 * elev) if near else (0.0024 * (elev - 290.0) + 0.8 * conc + 0.08 * big)
    if near:
        rc = np.hypot(X, Y)
        ang = np.arctan2(Y, X)
        score += 0.35 * (1 - ss(R_C + 0.3, R_C + 3.5, rc)) * ss(0.2, 1.2, np.sin(ang))  # lee drift behind the kerb, north
    score -= 1.3 * ss(0.6, 1.1, slope)
    td = np.vectorize(track_d)(X, Y)
    road = (1 - ss(0.7, 1.5, td)) * (0.25 + 0.75 * ss(0.15, 0.4, np.abs(td - 0.0)))
    snow = ss(0.42, 0.62, score) * (1 - 0.85 * road)
    snow *= 0.35 + 0.65 * ss(-240.0, -150.0, Z)
    pm = np.vectorize(lambda x, y: pave_mask(x, y))(X, Y) if near else np.zeros_like(Z)
    if near:  # grikes and the doline are concave but sheltered and wet: no white fill in them
        snow *= 1 - 0.85 * pm
        snow *= ss(DOL_R - 0.2, DOL_R + 1.2, np.hypot(X - DOL.x, (Y - DOL.y) * 1.25))
    set_attr(obj, "snow", snow)
    set_attr(obj, "road", road)
    set_attr(obj, "pave", pm)
    if near:
        grike = (1 - ss(-0.05, 0.08, -lap(2))) * pm
        set_attr(obj, "grike", ss(0.02, 0.12, lap(2)) * pm)
        pud = ss(0.05, 0.22, np.vectorize(lambda x, y: fbm(x, y, 0.6, 61.0, 3))(X, Y))
        wet = np.maximum(road * (0.1 + 0.8 * pud), ss(0.02, 0.1, lap(3)) * 0.5 * (1 - pm))
        set_attr(obj, "wet", wet)
        dd = np.hypot(X - DOL.x, (Y - DOL.y) * 1.25)
        set_attr(obj, "deep", (1 - ss(DOL_R - 0.6, DOL_R + 0.1, dd)))
    return snow, slope, road, pm


FORE = (18.0, 46.0, -24.0, 4.0)       # the ground under the camera, 4 cm cells: clints, grikes, the track
NEAR = (-70.0, 130.0, -90.0, 75.0)     # the spur top, the cairn platform, the doline
MIDN = (-700.0, 600.0, -600.0, 900.0)  # the ridge of cairns, the escarpment head, the dale
print("building land...")
fore, fX, fY, fZ = build_grid("Fore", FORE[0], FORE[1], FORE[2], FORE[3], 700, 700, 2)
near, nX, nY, nZ = build_grid("Near", NEAR[0], NEAR[1], NEAR[2], NEAR[3], 800, 660, 2,
                              sink=(FORE[0] + 0.3, FORE[1] - 0.3, FORE[2] + 0.3, FORE[3] - 0.3), sink_d=0.8)
midn, mX, mY, mZ = build_grid("Mid", MIDN[0], MIDN[1], MIDN[2], MIDN[3], 560, 640, 1,
                              sink=(NEAR[0] + 2, NEAR[1] - 2, NEAR[2] + 2, NEAR[3] - 2), sink_d=3.0)
far, FX, FY, FZ = build_grid("Far", -7000.0, 5000.0, -6000.0, 8000.0, 650, 760, 0,
                             sink=(MIDN[0] + 8, MIDN[1] - 8, MIDN[2] + 8, MIDN[3] - 8), sink_d=6.0)
hor, HX, HY, HZ = build_grid("Horizon", -40000.0, 40000.0, -40000.0, 40000.0, 260, 260, 0,
                             sink=(-6900.0, 4900.0, -5900.0, 7900.0), sink_d=12.0)  # so no ray runs off the edge of the world
print("masks...")
fsnow, fslope, froad, fpave = masks(fore, fX, fY, fZ, 5, 30, near=True)
nsnow, nslope, nroad, npave = masks(near, nX, nY, nZ, 3, 18, near=True)
msnow, mslope, _, _ = masks(midn, mX, mY, mZ, 2, 8)
masks(far, FX, FY, FZ, 2, 6)
masks(hor, HX, HY, HZ, 1, 2)


def ground_material(name, far=1.0, snowv=1.0):
    """Winter upland on limestone: straw moor grass, purple-brown heather, rusty bracken, green-gold mosses on
    the pavement edges; pale grey clints with dark rain-runnels and lichen; snow from the per-vertex mask."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    geo = n.new("ShaderNodeNewGeometry")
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
    straw = mix((0.2, 0.15, 0.085, 1), (0.34, 0.27, 0.16, 1), n3.outputs["Fac"])  # dead litter and peaty soil under the grass
    heather = mix((0.08, 0.05, 0.05, 1), (0.15, 0.09, 0.09, 1), n3.outputs["Fac"])
    turf = mix((0.16, 0.17, 0.08, 1), (0.25, 0.25, 0.12, 1), n3.outputs["Fac"])  # short sheep-bitten limestone turf, olive in winter
    bog = mix(straw, heather, mr(n1.outputs["Fac"], 0.47, 0.57, 0.0, 0.9))
    bog = mix(bog, turf, mr(n2.outputs["Fac"], 0.5, 0.6, 0.0, 0.7))
    brack = mix((0.2, 0.08, 0.035, 1), (0.3, 0.15, 0.07, 1), n3.outputs["Fac"])
    bog = mix(bog, brack, mr(noise_at(0.5 * far, 5, 4.0).outputs["Fac"], 0.6, 0.66, 0.0, 0.8))
    bog = mix(bog, (0.11, 0.08, 0.07, 1), mr(nfar.outputs["Fac"], 0.4, 0.68, 0.0, 0.45))
    # limestone: pale blue-grey, dark rain runnels, grey and mustard lichen, black where it is wet
    lnz = noise_at(0.9, 8, 11.0)
    lime = mix((0.1, 0.1, 0.095, 1), (0.23, 0.23, 0.22, 1), lnz.outputs["Fac"])
    lime = mix(lime, (0.42, 0.36, 0.2, 1), mr(noise_at(4.0, 4, 13.0).outputs["Fac"], 0.6, 0.68, 0.0, 0.55))
    lime = mix(lime, (0.1, 0.1, 0.1, 1), mr(noise_at(12.0, 3, 14.0).outputs["Fac"], 0.66, 0.74, 0.0, 0.5))
    lime = mix(lime, (0.03, 0.03, 0.03, 1), mr(noise_at(45.0, 2, 17.0).outputs["Fac"], 0.68, 0.74, 0.0, 0.8))  # black crust lichen dots
    lime = mix(lime, (0.6, 0.6, 0.56, 1), mr(noise_at(25.0, 2, 18.0).outputs["Fac"], 0.7, 0.75, 0.0, 0.5))   # pale crustose lichen rosettes
    runm = n.new("ShaderNodeMapping")
    runm.inputs["Scale"].default_value = (2.5, 2.5, 0.2)
    l.new(tc.outputs["Object"], runm.inputs[0])
    run = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=6.0)
    l.new(runm.outputs[0], run.inputs["Vector"])
    lime = mix(lime, (0.35, 0.35, 0.35, 1), mr(run.outputs["Fac"], 0.55, 0.7, 0.0, 0.6), "MULTIPLY")  # dark rain runnels
    slope = mr(nsep.outputs["Z"], 0.84, 0.6)
    rockf = math_("MAXIMUM", slope, mr(attr("pave"), 0.3, 0.6))
    out = mix(bog, lime, rockf)
    # grikes: dark, mossy, with hart's-tongue green kept dull
    gk = mix((0.03, 0.035, 0.02, 1), (0.08, 0.09, 0.04, 1), n3.outputs["Fac"])
    out = mix(out, gk, mr(attr("grike"), 0.15, 0.7))
    out = mix(out, (0.025, 0.028, 0.02, 1), mr(attr("deep"), 0.0, 1.0, 0.0, 0.92))  # the doline throat: wet, mossy, dark
    mud = mix((0.07, 0.05, 0.035, 1), (0.15, 0.115, 0.08, 1), noise_at(2.0, 8, 29.0).outputs["Fac"])
    mud = mix(mud, (0.2, 0.2, 0.19, 1), mr(noise_at(30.0, 2, 30.0).outputs["Fac"], 0.64, 0.72, 0.0, 0.7))
    out = mix(out, mud, mr(attr("road"), 0.25, 0.9))
    sn = math_("ADD", attr("snow"), mr(noise_at(2.2, 6, 31.0).outputs["Fac"], 0.3, 0.7, -0.28, 0.28))
    sn = math_("ADD", sn, mr(noise_at(14.0, 3, 33.0).outputs["Fac"], 0.3, 0.7, -0.1, 0.1))
    snowf = mr(sn, 0.45, 0.62)
    snowc = mix((0.58 * snowv, 0.61 * snowv, 0.66 * snowv, 1), (0.76 * snowv, 0.78 * snowv, 0.82 * snowv, 1), noise_at(1.2, 4, 35.0).outputs["Fac"])
    out = mix(out, snowc, snowf)
    wetm = attr("wet")
    out = mix(out, (0.0, 0.0, 0.0, 1), mr(wetm, 0.0, 1.0, 0.0, 0.35), "MULTIPLY")
    rgh = mr(wetm, 0.0, 1.0, 0.92, 0.25)
    rgh = mix(rgh, (0.55, 0.55, 0.55, 1), snowf)
    l.new(out, b.inputs["Base Color"])
    rr = n.new("ShaderNodeRGBToBW")
    l.new(rgh, rr.inputs[0])
    l.new(rr.outputs[0], b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.3
    l.new(snowf, b.inputs["Subsurface Weight"])
    b.inputs["Subsurface Radius"].default_value = (0.05, 0.06, 0.08)
    b.inputs["Subsurface Scale"].default_value = 0.05
    # rock pitting (solution pans and runnels) on clints, lumps on turf
    pit = node(n, "ShaderNodeTexVoronoi", Scale=14.0)
    l.new(tc.outputs["Object"], pit.inputs["Vector"])
    hgt = mix(n2.outputs["Fac"], pit.outputs["Distance"], rockf)
    hb_ = n.new("ShaderNodeRGBToBW")
    l.new(hgt, hb_.inputs[0])
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.03)
    l.new(hb_.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


GROUND = ground_material("Ground")
for o in (fore, near):
    o.data.materials.append(GROUND)
midn.data.materials.append(ground_material("GroundMid", 0.35, 0.9))
far.data.materials.append(ground_material("GroundFar", 0.06, 0.72))
hor.data.materials.append(far.data.materials[0])


# ================================================================ limestone and the cairn stones
def lime_material(name, tone=1.0, snowcap=0.0, moss=0.0):
    """Carboniferous limestone: pale blue-grey, per-stone tone shift, dark rain runnels, grey and mustard lichen,
    green-brown moss in the hollows (dull, never hostile green), snow on upward faces when snowcap>0."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    oi = n.new("ShaderNodeObjectInfo")
    mp = n.new("ShaderNodeMapping")
    l.new(tc.outputs["Object"], mp.inputs[0])
    l.new(oi.outputs["Random"], mp.inputs["Location"])
    g = node(n, "ShaderNodeTexNoise", Scale=1.6, Detail=10.0, Roughness=0.68)
    l.new(mp.outputs[0], g.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.11 * tone, 0.11 * tone, 0.105 * tone, 1)
    ramp.color_ramp.elements[1].color = (0.33 * tone, 0.325 * tone, 0.31 * tone, 1)
    l.new(g.outputs["Fac"], ramp.inputs[0])
    hsv = n.new("ShaderNodeHueSaturation")
    vmr = node(n, "ShaderNodeMapRange", **{"To Min": 0.65, "To Max": 1.25})
    l.new(oi.outputs["Random"], vmr.inputs[0])
    l.new(vmr.outputs[0], hsv.inputs["Value"])
    smr = node(n, "ShaderNodeMapRange", **{"To Min": 0.7, "To Max": 1.4})  # some stones warmer, some bluer
    rnd2 = n.new("ShaderNodeMath")
    rnd2.operation = "FRACT"
    mul = n.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = 7.3
    l.new(oi.outputs["Random"], mul.inputs[0])
    l.new(mul.outputs[0], rnd2.inputs[0])
    l.new(rnd2.outputs[0], smr.inputs[0])
    l.new(smr.outputs[0], hsv.inputs["Saturation"])
    l.new(ramp.outputs[0], hsv.inputs["Color"])
    out = hsv.outputs[0]

    def mixc(a, col, fac):
        x = n.new("ShaderNodeMix")
        x.data_type = "RGBA"
        l.new(a, x.inputs["A"])
        x.inputs["B"].default_value = col
        l.new(fac, x.inputs["Factor"])
        return x.outputs["Result"]
    lic = node(n, "ShaderNodeTexNoise", Scale=4.5, Detail=8.0, Roughness=0.7)
    l.new(mp.outputs[0], lic.inputs["Vector"])
    lm = node(n, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.63, "To Max": 0.8})
    l.new(lic.outputs["Fac"], lm.inputs[0])
    out = mixc(out, (0.55, 0.56, 0.52, 1), lm.outputs[0])
    lic2 = node(n, "ShaderNodeTexNoise", Scale=7.0, Detail=6.0, Roughness=0.7)
    l.new(mp.outputs[0], lic2.inputs["Vector"])
    lm2 = node(n, "ShaderNodeMapRange", **{"From Min": 0.66, "From Max": 0.69, "To Max": 0.7})
    l.new(lic2.outputs["Fac"], lm2.inputs[0])
    out = mixc(out, (0.42, 0.33, 0.1, 1), lm2.outputs[0])
    geo = n.new("ShaderNodeNewGeometry")
    nsep = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], nsep.inputs[0])
    st = node(n, "ShaderNodeTexNoise", Scale=1.0, Detail=4.0)
    smp = n.new("ShaderNodeMapping")
    smp.inputs["Scale"].default_value = (10.0, 10.0, 0.7)
    l.new(mp.outputs[0], smp.inputs[0])
    l.new(smp.outputs[0], st.inputs["Vector"])
    stm = node(n, "ShaderNodeMapRange", **{"From Min": 0.55, "From Max": 0.75, "To Max": 0.5})
    l.new(st.outputs["Fac"], stm.inputs[0])
    sm2 = n.new("ShaderNodeMix")
    sm2.data_type = "RGBA"
    sm2.blend_type = "MULTIPLY"
    sm2.inputs["B"].default_value = (0.4, 0.4, 0.4, 1)
    l.new(stm.outputs[0], sm2.inputs["Factor"])
    l.new(out, sm2.inputs["A"])
    out = sm2.outputs["Result"]
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.18
    aom = node(n, "ShaderNodeMapRange", **{"From Min": 1.0, "From Max": 0.4, "To Max": 0.75})
    l.new(ao.outputs["AO"], aom.inputs[0])
    if moss:
        mz = node(n, "ShaderNodeMapRange", **{"From Min": 0.2, "From Max": 0.75, "To Max": moss})
        mn_ = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=6.0)
        l.new(mp.outputs[0], mn_.inputs["Vector"])
        madd = n.new("ShaderNodeMath")
        madd.operation = "MULTIPLY"
        l.new(aom.outputs[0], madd.inputs[0])
        l.new(mn_.outputs["Fac"], madd.inputs[1])
        l.new(madd.outputs[0], mz.inputs[0])
        out = mixc(out, (0.09, 0.1, 0.035, 1), mz.outputs[0])
    dk = n.new("ShaderNodeMix")
    dk.data_type = "RGBA"
    dk.blend_type = "MULTIPLY"
    dk.inputs["B"].default_value = (0.2, 0.2, 0.2, 1)
    l.new(aom.outputs[0], dk.inputs["Factor"])
    l.new(out, dk.inputs["A"])
    out = dk.outputs["Result"]
    if snowcap:
        sn = node(n, "ShaderNodeMapRange", **{"From Min": 0.86, "From Max": 0.95, "To Max": snowcap})
        snn = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=5.0)
        l.new(mp.outputs[0], snn.inputs["Vector"])
        add = node(n, "ShaderNodeMath")
        add.operation = "MULTIPLY_ADD"
        add.inputs[1].default_value = 0.35
        l.new(snn.outputs["Fac"], add.inputs[0])
        l.new(nsep.outputs["Z"], add.inputs[2])
        l.new(add.outputs[0], sn.inputs[0])
        out = mixc(out, (0.7, 0.72, 0.77, 1), sn.outputs[0])
    l.new(out, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.86
    b.inputs["Specular IOR Level"].default_value = 0.3
    pit = node(n, "ShaderNodeTexVoronoi", Scale=9.0)
    l.new(mp.outputs[0], pit.inputs["Vector"])
    hb = node(n, "ShaderNodeMath")
    hb.operation = "MULTIPLY_ADD"
    hb.inputs[1].default_value = 0.35
    l.new(pit.outputs["Distance"], hb.inputs[0])
    l.new(g.outputs["Fac"], hb.inputs[2])
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.02)
    l.new(hb.outputs[0], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


LIME = lime_material("Lime", moss=0.6)
LIME_SNOW = lime_material("LimeSnow", snowcap=0.6, moss=0.4)
LIME_PALE = lime_material("LimePale", tone=0.8, snowcap=0.45, moss=0.5)
KERB = lime_material("KerbStone", tone=0.85, moss=1.0)


def stone_mesh(name, seed, sx=1.0, sy=0.8, sz=0.6, sub=3, nplanes=8, cutlo=0.3, material=None, round_=0.12):
    """A joint-split block: an icosphere sliced by joint planes (flat faces, sharp-ish arrises), weathered."""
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
    me.materials.append(material or LIME)
    return me


def weather(o, strength=0.035, scale=0.16, sub=1):
    """Break a smooth stone's surface: pitting, rain flutes, spalled flakes (per object, so no two match)."""
    if sub:
        o.modifiers.new("Sub", "SUBSURF").levels = sub
    d = o.modifiers.new("Weather", "DISPLACE")
    tx = bpy.data.textures.new(o.name + "W", "DISTORTED_NOISE")
    tx.noise_scale = scale
    tx.distortion = 1.6
    d.texture = tx
    d.texture_coords = "GLOBAL"
    d.strength = strength
    return o


CAIRN_ST = [stone_mesh(f"CSt{k}", 100 + k, random.uniform(0.7, 1.3), random.uniform(0.55, 1.0), random.uniform(0.35, 0.7), sub=2, material=LIME_SNOW if k % 3 == 0 else LIME_PALE) for k in range(14)]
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
    me.materials.append(material or LIME)
    return me


LOOSE = [stone_mesh(f"Loose{k}", 160 + k, random.uniform(0.8, 1.3), random.uniform(0.6, 1.0), random.uniform(0.4, 0.75), material=LIME) for k in range(8)]
COBBLE = simple_mat("Cobble", (0.2, 0.2, 0.19, 1), 0.6, bump=0.5, bscale=40, var=0.6)
PEBBLES = hidden_collection("Pebbles", [bpy.data.objects.new(f"PebSrc{k}", stone_mesh(f"Peb{k}", 250 + k, 1.0, 0.8, 0.5, sub=2, material=COBBLE)) for k in range(6)])
CSTONES = hidden_collection("CairnStones", [bpy.data.objects.new(f"CStSrc{k}", me) for k, me in enumerate(CAIRN_ST)])
ROCKS = hidden_collection("Rocks", [bpy.data.objects.new(f"RockSrc{k}", me) for k, me in enumerate(LOOSE)])


def cairn_mesh(name, cx, cy, R, Hc, kerb_h, seed, hollow=0.0, cut_passage=False):
    """A cairn of heaped stones: steep behind its kerb, a rounded dome, the top dished where it was robbed.
    Built as a polar grid; cut_passage removes the faces where the passage runs in."""
    z0 = H(cx, cy, 2) - 0.3
    NR, NA = 40, 160
    bm = bmesh.new()
    rows = []
    for i in range(NR + 1):
        t = i / NR
        r = R * (1.0 - t) + 0.001
        row = []
        for k in range(NA):
            a = k / NA * 2 * math.pi
            rr = r * (1 + 0.03 * nz(math.cos(a) * 3, math.sin(a) * 3, 1.0, seed))
            x, y = cx + math.cos(a) * rr, cy + math.sin(a) * rr
            u = rr / R
            z = kerb_h + (Hc - kerb_h) * max(0.0, 1 - u * u) ** 0.62
            z -= hollow * math.exp(-(u / 0.28) ** 2)  # robbed top
            z += (0.25 * fbm(x, y, 0.4, seed, 3) + 0.45 * fbm(x, y, 0.12, seed + 4, 3)) * min(1.0, (1 - u) * 6 + 0.3)
            if t == 0:
                z = 0.25
            row.append(bm.verts.new((x, y, z0 + z)))
        rows.append(row)
    # an outer skirt down to the ground just inside the kerb
    skirt = [bm.verts.new((v.co.x, v.co.y, z0 - 0.4)) for v in rows[0]]
    rows.insert(0, skirt)
    top = bm.verts.new((cx, cy, z0 + Hc - hollow + 0.1))
    for i in range(len(rows) - 1):
        for k in range(NA):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % NA], rows[i + 1][(k + 1) % NA], rows[i + 1][k]))
    for k in range(NA):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % NA], top))
    if cut_passage:
        e = ent_dir()
        kill = []
        for f in bm.faces:
            c = f.calc_center_median()
            rel = Vector((c.x - cx, c.y - cy, 0))
            along = rel.dot(e)
            across = abs(rel.x * -e.y + rel.y * e.x)
            if along > R - 7.0 and across < 0.62 and c.z < z0 + 2.05:
                kill.append(f)
        bmesh.ops.delete(bm, geom=kill, context="FACES")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(LIME_PALE)
    return link_obj(name, me), z0


print("cairn...")
cairn, CZ0 = cairn_mesh("Cairn", 0.0, 0.0, R_C, H_C, 1.15, 3.0, hollow=1.2, cut_passage=True)


def cairn_stones(obj, cx, cy, R, count, size, passage=False):
    vs = obj.data.vertices
    w = []
    e = ent_dir()
    for v in vs:
        rel = Vector((v.co.x - cx, v.co.y - cy, 0))
        ww = 1.0 if v.co.z > CZ0 - 0.1 or not passage else 0.0
        if passage:
            along = rel.dot(e)
            across = abs(rel.x * -e.y + rel.y * e.x)
            if along > R - 8.0 and across < 1.1 and v.co.z < CZ0 + 2.6:
                ww = 0.0
        w.append(ww)
    ps = add_ps(obj, "stones", CSTONES, count / VEG, w, size, 0.55)  # stones are not vegetation: never thinned
    ps.settings.rotation_factor_random = 1.0
    ps.settings.use_modifier_stack = True
    return ps


cairn_stones(cairn, 0.0, 0.0, R_C, 46000, 0.36, passage=True)

# kerb: big slabs set on edge round the foot, turning in to a forecourt at the entrance
KERB_ST = [stone_mesh(f"Kerb{k}", 300 + k, 1.0, 0.42, 1.0, sub=3, nplanes=9, cutlo=0.22, material=KERB, round_=0.06) for k in range(12)]
e = ent_dir()
kerbs = []
a = 0.0
k = 0
while a < 2 * math.pi - 0.02:
    L = random.uniform(1.35, 2.1)
    da = L / (R_C + 0.4)
    ang = ENT_A + a + da * 0.5
    off = (ang - ENT_A + math.pi) % (2 * math.pi) - math.pi
    if abs(off) < 0.06:  # the entrance gap
        a += da
        continue
    rr = R_C + 0.35
    if abs(off) < 0.2:  # the kerb curves in to make the forecourt
        rr -= 1.3 * (1 - abs(off) / 0.2)
    x, y = math.cos(ang) * rr, math.sin(ang) * rr
    hh = random.uniform(0.6, 0.95) * (1.3 if abs(off) < 0.3 else 1.0)
    o = weather(place(f"Kerb{k}", KERB_ST[k % 12], (x, y, H(x, y, 2) - 0.3), (L * 0.62, random.uniform(0.38, 0.5), hh), (random.uniform(-0.06, 0.06), random.uniform(-0.08, 0.08), ang + math.pi / 2)), 0.03, 0.2, 0)
    kerbs.append(o)
    a += da
    k += 1
print("kerbstones:", k)
# the threshold stone: a big kerbstone in front of the gap, cup-and-ring marks pecked into its face
THR = Vector((math.cos(ENT_A), math.sin(ENT_A), 0)) * (R_C + 1.25)
thr_m = lime_material("ThresholdStone", tone=0.62, moss=0.9)
nt = thr_m.node_tree
cup = nt.nodes.new("ShaderNodeTexWave")
cup.wave_type = "RINGS"
cup.rings_direction = "SPHERICAL"
cup.inputs["Scale"].default_value = 2.3
cup.inputs["Distortion"].default_value = 0.6
cmp_ = nt.nodes.new("ShaderNodeMapping")
cmp_.inputs["Location"].default_value = (-0.25, 0.0, -0.62)  # centre of the carving on the stone's face
tcc = nt.nodes.new("ShaderNodeTexCoord")
nt.links.new(tcc.outputs["Object"], cmp_.inputs[0])
nt.links.new(cmp_.outputs[0], cup.inputs["Vector"])
cmask = nt.nodes.new("ShaderNodeVectorMath")
cmask.operation = "LENGTH"
nt.links.new(cmp_.outputs[0], cmask.inputs[0])
cmr = node(nt.nodes, "ShaderNodeMapRange", **{"From Min": 0.52, "From Max": 0.44})
nt.links.new(cmask.outputs["Value"], cmr.inputs[0])
cm2 = nt.nodes.new("ShaderNodeMath")
cm2.operation = "MULTIPLY"
nt.links.new(cup.outputs["Fac"], cm2.inputs[0])
nt.links.new(cmr.outputs[0], cm2.inputs[1])
cbp = node(nt.nodes, "ShaderNodeBump", Strength=0.55, Distance=0.05)
nt.links.new(cm2.outputs[0], cbp.inputs["Height"])
old_bump = [x for x in nt.nodes if x.bl_idname == "ShaderNodeBump" and x != cbp][0]
nt.links.new(old_bump.outputs[0], cbp.inputs["Normal"])
nt.links.new(cbp.outputs[0], nt.nodes["Principled BSDF"].inputs["Normal"])
thr = place("Threshold", block_mesh("ThrStone", 377, L=2.7, W=0.6, Hh=1.0, material=thr_m),
            (THR.x, THR.y, H(THR.x, THR.y, 2) - 0.35), (1.0, 1.0, 1.0), (0.03, 0, ENT_A + math.pi / 2))
weather(thr, 0.04, 0.22)
gcol = nt.nodes.new("ShaderNodeMix")  # pecked grooves: fresher, paler stone under the lichen
gcol.data_type = "RGBA"
bsdf_in = nt.nodes["Principled BSDF"].inputs["Base Color"]
prev = bsdf_in.links[0].from_socket
nt.links.new(prev, gcol.inputs["A"])
gcol.inputs["B"].default_value = (0.36, 0.35, 0.32, 1)
gmr = node(nt.nodes, "ShaderNodeMapRange", **{"From Min": 0.6, "From Max": 0.85, "To Max": 0.22})
nt.links.new(cm2.outputs[0], gmr.inputs[0])
nt.links.new(gmr.outputs[0], gcol.inputs["Factor"])
nt.links.new(gcol.outputs["Result"], bsdf_in)

# the passage: portal stones, a lintel, orthostats running in under the cairn, the floor going down
PORT = lime_material("PortalStone", tone=0.6, moss=1.0)
PST = [stone_mesh(f"Port{k}", 420 + k, 0.5, 0.35, 1.0, sub=3, nplanes=6, cutlo=0.5, material=PORT, round_=0.06) for k in range(10)]
side = Vector((-e.y, e.x, 0))
pz = H(R_C * e.x, R_C * e.y, 2)
for s_ in (-1, 1):
    for j in range(6):  # orthostats lining both sides of the passage, the outer pair tallest
        d = R_C + 0.2 - j * 1.05
        p = e * d + side * s_ * (0.78 + 0.05 * random.uniform(-1, 1))
        hh = 2.0 - 0.06 * j
        weather(place(f"Ortho{s_}_{j}", PST[(j * 2 + (s_ > 0)) % 10], (p.x, p.y, pz - 0.35 - 0.12 * j), (0.55, 0.85, hh), (0, 0, ENT_A + random.uniform(-0.08, 0.08))), 0.04, 0.14)
for j in range(6):  # lintels across the passage roof
    d = R_C + 0.15 - j * 1.05
    p = e * d
    place(f"Lintel{j}", stone_mesh(f"LintM{j}", 470 + j, 1.0, 0.45, 1.0, sub=3, nplanes=6, cutlo=0.45, material=PORT, round_=0.06),
          (p.x, p.y, pz + 1.55 - 0.12 * j), (0.45, 1.25 if j else 1.4, 0.55), (0, 0, ENT_A + math.pi / 2 + random.uniform(-0.05, 0.05)))
    weather(bpy.data.objects[f"Lintel{j}"], 0.04, 0.14)
# the passage floor and walls behind the orthostats: a dark box so the eye falls into black, never into cairn
pf = []
for j in range(9):
    d = R_C + 0.6 - j * 0.9
    pf.append(e * d + Vector((0, 0, pz - 0.15 - 0.16 * j)))
DARKST = simple_mat("PassageDark", (0.03, 0.03, 0.028, 1), 0.9, bump=0.8, bscale=8, var=0.6)
sweep("PassageFloor", pf, 1.7, 0.3, Vector((0, 0, 1)), DARKST, bevel=False)
for s_ in (-1, 1):
    sweep(f"PassageWall{s_}", [p + side * s_ * 1.05 + Vector((0, 0, 1.0)) for p in pf], 0.35, 2.4, Vector((0, 0, 1)), DARKST, bevel=False)
sweep("PassageRoof", [p + Vector((0, 0, 2.05)) for p in pf], 2.4, 0.4, Vector((0, 0, 1)), DARKST, bevel=False)
# something waits in the dark: two hostile-green eyes, 6 m in
EYE = simple_mat("Eye", (0, 0, 0, 1))
eb = EYE.node_tree.nodes["Principled BSDF"]
eb.inputs["Emission Color"].default_value = (0.714, 1.0, 0.227, 1)  # hostile green #B6FF3A
eb.inputs["Emission Strength"].default_value = 14.0
ep = e * (R_C - 3.0) + side * 0.12 + Vector((0, 0, pz + 0.85))
for s_ in (-1, 1):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.018, location=ep + side * s_ * 0.07, segments=10, ring_count=6)
    bpy.context.object.data.materials.append(EYE)
    bpy.context.object.scale = (1, 1.4, 0.7)

# ================================================================ timber, iron, bone
OAKG = gwood("GreyOak", (0.07, 0.06, 0.05, 1), (0.27, 0.24, 0.2, 1))
OAKD = gwood("DarkOak", (0.04, 0.032, 0.026, 1), (0.16, 0.12, 0.09, 1))
CHAR = simple_mat("Charred", (0.018, 0.016, 0.015, 1), 0.85, bump=1.0, bscale=30, var=0.5)
ASHM = simple_mat("Ash", (0.24, 0.23, 0.22, 1), 0.95, bump=0.6, bscale=60, var=0.5)
ASHWOOD = gwood("AshHaft", (0.17, 0.13, 0.085, 1), (0.38, 0.3, 0.2, 1), scale=(0.4, 30.0, 30.0))
IRON = simple_mat("Iron", (0.045, 0.04, 0.038, 1), 0.6, 0.8, bump=0.6, bscale=60, var=0.6)
RUST = simple_mat("Rust", (0.075, 0.05, 0.04, 1), 0.8, 0.2, bump=0.8, bscale=50, var=0.55)  # dark weathered iron: orange stays for fire
STEEL = simple_mat("WornSteel", (0.3, 0.3, 0.29, 1), 0.42, 1.0, bump=0.4, bscale=70, var=0.55)
BONE = simple_mat("Bone", (0.46, 0.42, 0.35, 1), 0.65, bump=0.4, bscale=40, var=0.4)
HEMP = simple_mat("Rope", (0.22, 0.17, 0.1, 1), 0.9, bump=0.8, bscale=300, var=0.4)
WOOL = simple_mat("Brat", (0.15, 0.115, 0.085, 1), 0.95, bump=0.5, bscale=180, var=0.35)
SAFFRON = simple_mat("FadedSaffron", (0.36, 0.26, 0.08, 1), 0.95, bump=0.4, bscale=200, var=0.3)  # a dyed léine rag, dull mustard
MAIL = simple_mat("Mail", (0.09, 0.085, 0.08, 1), 0.45, 1.0, bump=1.0, bscale=600, var=0.6)
FEATH = simple_mat("Raven", (0.012, 0.012, 0.016, 1), 0.35, bump=0.3, bscale=200, var=0.2)


def sparth(name, base, lean_dir, lean=0.18):
    """Gallowglass sparth (from PR 112): 1.75 m ash haft, socket and langets, long crescent blade."""
    up = Vector((lean_dir.x * math.sin(lean), lean_dir.y * math.sin(lean), math.cos(lean))).normalized()
    top = base + up * 1.75
    tube(name + "Haft", [base, base.lerp(top, 0.5), top], 0.019, ASHWOOD, segs=10, taper=0.08, rough=0.05)
    tube(name + "Socket", [top - up * 0.16, top + up * 0.02], 0.024, IRON, segs=10, taper=0.0, rough=0.05)
    sd = up.cross(Vector((0, 0, 1))).normalized()
    fwd = sd.cross(up).normalized() * -1
    for s_ in (-1, 1):
        p0 = top - up * 0.14 + sd * s_ * 0.02
        tube(name + f"Langet{s_}", [p0, p0 - up * 0.32], 0.006, IRON, segs=5, taper=0.3, rough=0.0)
    bm = bmesh.new()
    prof_ = []
    for i in range(19):
        t = i / 18
        ang = math.radians(-62 + 128 * t)
        prof_.append((0.045 + 0.2 * math.cos(ang), -0.06 + 0.22 * math.sin(ang)))
    prof_ += [(0.075, 0.13), (0.03, 0.05), (0.02, -0.02), (0.03, -0.11), (0.08, -0.2)]
    vs = [bm.verts.new(top + fwd * u + up * v) for (u, v) in prof_]
    bm.faces.new(vs)
    me = bpy.data.meshes.new(name + "Blade")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(STEEL)
    bl = link_obj(name + "Blade", me)
    sol = bl.modifiers.new("Solid", "SOLIDIFY")
    sol.thickness = 0.007
    return top


def gz(p, off=0.0):
    return H(p.x, p.y, 2) + off


ent = e * (R_C + 0.3)
# the hold's gate: two oak posts set against the portal stones, a lintel beam, the door leaf torn off and thrown down
for s_ in (-1, 1):
    p = ent + e * 0.45 + side * s_ * 0.95
    tube(f"GatePost{s_}", [Vector((p.x, p.y, gz(p, -0.4))), Vector((p.x, p.y, gz(p, 2.5)))], 0.13, OAKG, segs=10, taper=0.05, rough=0.18)
p = ent + e * 0.45
sweep("GateBeam", [Vector((p.x, p.y, gz(p, 2.35))) + side * -1.35, Vector((p.x, p.y, gz(p, 2.42))) + side * 1.4], 0.22, 0.2, Vector((0, 0, 1)), OAKG)
# door leaf: planks with iron straps, lying askew on the forecourt, one strap still hanging from the post
dl0 = ent + e * 2.6 + side * 0.4
fwdd = (e * 0.9 + side * 0.45).normalized()
sd2 = Vector((-fwdd.y, fwdd.x, 0))
for i in range(6):
    a0 = dl0 + sd2 * (i - 2.5) * 0.24 + fwdd * random.uniform(-0.08, 0.08)
    Lp = random.uniform(1.6, 2.05) if i != 4 else 1.1
    pts = [a0 - fwdd * Lp * 0.5, a0 + fwdd * Lp * 0.5]
    for q in pts:
        q.z = gz(q, 0.06 + 0.03 * i * 0.1)
    sweep(f"Plank{i}", pts, 0.22, 0.05, Vector((0, 0, 1)), OAKD, jag=0.07, seed=i)
for j, f in enumerate((-0.6, 0.55)):
    a0 = dl0 + fwdd * f
    pts = [a0 - sd2 * 0.72, a0 + sd2 * 0.72]
    for q in pts:
        q.z = gz(q, 0.11)
    sweep(f"Strap{j}", pts, 0.06, 0.012, Vector((0, 0, 1)), RUST)
p = ent + e * 0.62 + side * 0.82
tube("HangingStrap", [Vector((p.x, p.y, gz(p, 1.9))), Vector((p.x, p.y, gz(p, 1.35))) + e * 0.08], 0.014, RUST, segs=6, rough=0.2, taper=0.0)

# the Lord Marshal's black cloth nailed to the gate beam, torn into tails by the wind
BLACKWOOL = simple_mat("BlackWool", (0.018, 0.017, 0.02, 1), 0.95, bump=0.6, bscale=220, var=0.3)
bp0 = ent + e * 0.62
verts, faces = [], []
NB, NV = 14, 22
for j in range(NV + 1):
    t = j / NV
    for i in range(NB + 1):
        u = i / NB - 0.5
        x = u * 1.5 + 0.35
        tail = 0.55 + 0.5 * (nz(u * 6.0, 0.0, 1.0, 9.0) + 0.5) + 0.5 * max(0.0, u)  # ragged, torn shorter on the left
        z = -t * 1.0 * tail
        sway = 0.12 * t * t * math.sin(u * 7.0 + 1.3) + 0.25 * t * t
        p = bp0 + side * x + e * (sway + 0.04) + Vector((0, 0, gz(bp0, 2.3) - bp0.z + z))
        verts.append(tuple(p))
for j in range(NV):
    for i in range(NB):
        if nz(i * 0.7, j * 0.4, 1.0, 4.0) > 0.38 and j > 6:  # holes and tears
            continue
        a = j * (NB + 1) + i
        faces.append((a, a + 1, a + NB + 2, a + NB + 1))
bo = mesh_obj("BlackCloth", verts, faces, BLACKWOOL)
bo.modifiers.new("S", "SOLIDIFY").thickness = 0.006

# a spiked barricade (cheval de frise) dragged aside: a squared log with sharpened stakes through it
def cheval(name, c, ang, L=3.2):
    d = Vector((math.cos(ang), math.sin(ang), 0))
    a0, a1 = c - d * L * 0.5, c + d * L * 0.5
    a0.z, a1.z = gz(a0, 0.45), gz(a1, 0.35)
    sweep(name + "Log", [a0, a1], 0.2, 0.2, Vector((0, 0, 1)), OAKG, jag=0.05, seed=hash(name) % 50)
    sdv = Vector((-d.y, d.x, 0))
    for i in range(6):
        p = a0.lerp(a1, (i + 0.5) / 6)
        tw = (i % 2) * 1.4 + 0.3
        v = (sdv * math.cos(tw) + Vector((0, 0, math.sin(tw)))).normalized()
        tube(f"{name}Stake{i}", [p - v * 0.75, p, p + v * 0.95], 0.045, OAKG, segs=7, taper=0.95, rough=0.15)


cheval("ChevalA", ent + e * 4.2 + side * -2.6, ENT_A + 1.2)
cheval("ChevalB", ent + e * 3.0 + side * 3.6, ENT_A - 1.35, 2.8)
# the Lamplighter's poles: iron lantern-cages on ash poles either side of the forecourt; one cage cold and empty,
# one fallen, with a skull inside it (the Lamplighter wears a cage for a head; this one wore it until he died)
def cage(name, c, r=0.17, h=0.36, tilt=(0, 0, 0)):
    objs = []
    for i in range(6):
        a = i / 6 * 2 * math.pi
        objs.append(curve_obj(f"{name}Bar{i}", [Vector((math.cos(a) * r * 0.8, math.sin(a) * r * 0.8, 0)), Vector((math.cos(a) * r, math.sin(a) * r, h * 0.5)), Vector((math.cos(a) * r * 0.55, math.sin(a) * r * 0.55, h))], 0.008, RUST))
    for zz, rr in ((0.0, 0.8), (h * 0.5, 1.0), (h, 0.55)):
        objs.append(curve_obj(f"{name}Hoop{zz:.2f}", [Vector((math.cos(i / 16 * 6.283) * r * rr, math.sin(i / 16 * 6.283) * r * rr, zz)) for i in range(16)], 0.01, RUST, cyclic=True))
    emp = bpy.data.objects.new(name, None)
    COL.objects.link(emp)
    for o in objs:
        o.parent = emp
    emp.location = c
    emp.rotation_euler = tilt
    return emp


for s_, hh in ((-1, 3.1), (1, 2.9)):
    p = ent + e * 2.0 + side * s_ * 3.4
    top = Vector((p.x, p.y, gz(p, hh)))
    tube(f"LampPole{s_}", [Vector((p.x, p.y, gz(p, -0.3))), top], 0.05, ASHWOOD, segs=8, taper=0.2, rough=0.1)
    arm = top + e * 0.55
    tube(f"LampArm{s_}", [top - Vector((0, 0, 0.1)), arm], 0.02, IRON, segs=6, taper=0.0, rough=0.0)
    if s_ < 0:
        curve_obj("LampChain", [arm, arm - Vector((0, 0, 0.3))], 0.008, IRON)
        cage("CageHung", arm - Vector((0, 0, 0.68)))
fc = ent + e * 2.7 + side * 3.0
cage("CageFallen", Vector((fc.x, fc.y, gz(fc, 0.12))), tilt=(math.radians(84), 0, ENT_A + 0.7))
# skull in the fallen cage
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.095, location=(fc.x + 0.02, fc.y, gz(fc, 0.12)), segments=20, ring_count=12)
sk = bpy.context.object
sk.scale = (0.85, 1.0, 0.9)
sk.data.materials.append(BONE)
bpy.ops.object.shade_smooth()
# the Gallowglass's sparth, planted by the threshold, and his mail shirt slung over a kerbstone
sp_base = ent + e * 1.4 + side * 1.75
sp_base.z = gz(sp_base, -0.08)
sparth("Sparth", sp_base, Vector((-e.x, -e.y, 0)) * 1.0 + side * 0.4, lean=0.16)


def drape(name, obj_list, c, sx, sy, mat_, res=26, lift=0.02):
    """A heavy garment dropped over things: a grid lowered from above until it meets whatever lies beneath."""
    dg_ = bpy.context.evaluated_depsgraph_get()
    verts, faces = [], []
    for j in range(res + 1):
        for i in range(res + 1):
            u, v = i / res - 0.5, j / res - 0.5
            x, y = c.x + u * sx, c.y + v * sy
            org = Vector((x, y, c.z + 4.0))
            hit, loc, *_ = sc.ray_cast(dg_, org, Vector((0, 0, -1)), distance=8.0)
            z = loc.z if hit else H(x, y, 2)
            z += lift + 0.015 * nz(x, y, 9.0, 3.0)
            verts.append((x, y, z))
    for j in range(res):
        for i in range(res):
            a = j * (res + 1) + i
            faces.append((a, a + 1, a + res + 2, a + res + 1))
    o = mesh_obj(name, verts, faces, mat_)
    o.modifiers.new("S", "SOLIDIFY").thickness = 0.012
    return o


bpy.context.view_layer.update()
kb = min(kerbs, key=lambda o: (Vector(o.location[:2]) - Vector((ent + side * -3.3)[:2])).length)
drape("MailShirt", [kb], Vector((kb.location.x, kb.location.y, kb.location.z)), 0.75, 0.62, MAIL)
# bones: an old kill scattered in the forecourt; long bones, a jaw, ribs
for i in range(14):
    p = ent + e * random.uniform(1.6, 6.0) + side * random.uniform(-2.8, 2.4)
    d = Vector((random.uniform(-1, 1), random.uniform(-1, 1), 0)).normalized()
    L = random.uniform(0.2, 0.45)
    a0, a1 = p - d * L / 2, p + d * L / 2
    a0.z, a1.z = gz(a0, 0.03), gz(a1, 0.03)
    tube(f"Bone{i}", [a0, a0.lerp(a1, 0.5), a1], 0.016, BONE, segs=6, taper=-0.2, rough=0.25)
for i in range(7):  # a rib cage half sunk in the turf
    c0 = ent + e * 5.2 + side * -1.6
    a = i * 0.12
    pts = [c0 + side * (i * 0.07) + Vector((0, 0, gz(c0, 0.0) - c0.z))]
    for t in (0.3, 0.65, 1.0):
        pts.append(pts[0] + e * (0.28 * math.sin(t * 2.4)) + Vector((0, 0, 0.22 * math.sin(t * 3.0))))
    tube(f"Rib{i}", pts, 0.009, BONE, segs=5, taper=0.4, rough=0.2)


# the Lamplighter's road: short stakes along the track, each with a small cold cage, leading to the mouth
for i, (lx, ly) in enumerate(((31.0, -13.3), (26.6, -10.6), (22.4, -7.9), (19.0, -5.6))):
    p = Vector((lx, ly, 0)) + Vector((-0.5, -0.9, 0)) * 1.25
    lean = Vector((random.uniform(-0.08, 0.08), random.uniform(-0.08, 0.08), 1.0))
    b0 = Vector((p.x, p.y, gz(p, -0.25)))
    b1 = b0 + lean * 1.65
    tube(f"LampStake{i}", [b0, b1], 0.04, OAKG, segs=7, taper=0.3, rough=0.2)
    hook = b1 + Vector((0.22, 0.12, -0.05))
    tube(f"LampHook{i}", [b1 - Vector((0, 0, 0.08)), hook], 0.012, IRON, segs=5, taper=0.0, rough=0.0)
    if i != 2:  # one cage has been torn off and lies in the mud
        cage(f"RoadCage{i}", hook - Vector((0, 0, 0.3)), r=0.09, h=0.22, tilt=(random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), random.uniform(0, 6)))
    else:
        cage("RoadCageDown", Vector((p.x + 0.5, p.y + 0.3, gz(p, 0.05))), r=0.09, h=0.22, tilt=(math.radians(80), 0, 1.1))

# the dying fire in the forecourt: a ring of stones, charred billets, a bed of embers (orange: fire only)
EMBER = simple_mat("Embers", (0.02, 0.015, 0.012, 1), 0.9, bump=0.8, bscale=40)
emn = EMBER.node_tree
ev = node(emn.nodes, "ShaderNodeTexVoronoi", Scale=22.0)
evn = node(emn.nodes, "ShaderNodeTexNoise", Scale=9.0, Detail=6.0)  # a lumpy glow under the ash skin, brightest in the middle
evr = node(emn.nodes, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 0.68, "To Max": 4.0})
emn.links.new(evn.outputs["Fac"], evr.inputs[0])
emn.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1.0, 0.36, 0.08, 1)
emn.links.new(evr.outputs[0], emn.nodes["Principled BSDF"].inputs["Emission Strength"])
fz = gz(FIRE)
for i in range(10):
    a = i / 10 * 2 * math.pi + random.uniform(-0.1, 0.1)
    p = FIRE + Vector((math.cos(a), math.sin(a), 0)) * 0.48
    place(f"FireStone{i}", LOOSE[i % 8], (p.x, p.y, gz(p, -0.05)), random.uniform(0.11, 0.16), (0, 0, random.uniform(0, 6.28)))
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.34, location=(FIRE.x, FIRE.y, fz - 0.06), segments=24, ring_count=12)
bed = bpy.context.object
bed.scale = (1, 1, 0.35)
bed.data.materials.append(EMBER)
for i in range(7):  # half-burnt billets fallen in across the bed, not a neat star
    a = random.uniform(0, 6.28)
    d = Vector((math.cos(a), math.sin(a), 0))
    c0 = FIRE + Vector((random.uniform(-0.15, 0.15), random.uniform(-0.15, 0.15), 0))
    L = random.uniform(0.35, 0.7)
    p0 = c0 - d * L * 0.5 + Vector((0, 0, fz - FIRE.z + random.uniform(0.02, 0.1)))
    p1 = c0 + d * L * 0.5 + Vector((0, 0, fz - FIRE.z + random.uniform(0.02, 0.12)))
    tube(f"Billet{i}", [p0, p0.lerp(p1, 0.5) + Vector((0, 0, 0.02)), p1], random.uniform(0.022, 0.04), CHAR, segs=7, taper=0.5, rough=0.35)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.62, location=(FIRE.x, FIRE.y, fz - 0.2), segments=24, ring_count=12)
ashd = bpy.context.object
ashd.scale = (1.0, 0.9, 0.36)
ashd.data.materials.append(ASHM)
dsp = ashd.modifiers.new("Lumps", "DISPLACE")
dsp.texture = bpy.data.textures.new("AshLumps", "CLOUDS")
dsp.texture.noise_scale = 0.15
dsp.strength = 0.06
fl_ = bpy.data.lights.new("FireGlow", "POINT")
fl_.energy = float(os.environ.get("FIREW", "30"))
fl_.color = (1.0, 0.45, 0.16)
fl_.shadow_soft_size = 0.3
flo = link_obj("FireGlow", fl_)
flo.location = (FIRE.x, FIRE.y, fz + 0.32)
# a pack and a brat left by the fire
drape("BratByFire", [], Vector((FIRE.x - 0.9, FIRE.y - 0.55, fz)), 0.9, 0.55, WOOL, res=18)


# the doline's throat: broken limestone ledges stepping down, slabs fallen in, ferns on the lip
DOLROCK = lime_material("DolineRock", tone=0.55, moss=1.0)
DST = [stone_mesh(f"DolSt{k}", 700 + k, random.uniform(1.0, 1.5), random.uniform(0.7, 1.0), random.uniform(0.5, 0.8), nplanes=9, cutlo=0.25, material=DOLROCK, round_=0.06) for k in range(10)]
for tier, (fr, depth, n_) in enumerate(((1.0, 0.35, 26), (0.85, 1.6, 22), (0.68, 3.0, 18), (0.5, 4.4, 12))):
    for i in range(n_):
        a = i / n_ * 2 * math.pi + random.uniform(-0.08, 0.08) + tier * 0.3
        rr = DOL_R * fr * random.uniform(0.94, 1.04)
        p = DOL + Vector((math.cos(a) * rr, math.sin(a) * rr / 1.25, 0))
        zt = gz(p, 0.0) if tier == 0 else H(DOL.x + math.cos(a) * DOL_R * 1.02, DOL.y + math.sin(a) * DOL_R / 1.25 * 1.02, 2) - depth
        s_ = random.uniform(0.45, 0.75) * (1.0 - 0.12 * tier)
        place(f"DolRock{tier}_{i}", DST[(i + tier) % 10], (p.x, p.y, min(zt, gz(p, 0.1)) - s_ * 0.5), (s_ * 1.2, s_, s_ * 0.9), (random.uniform(-0.2, 0.2), random.uniform(-0.2, 0.2), a + math.pi / 2))

# the doline: torn turf lip, a stake and rope going over the edge, a pole ladder down into the dark
for i, (a, rr) in enumerate(((2.5, 0.0), (3.4, 0.0))):
    p = DOL + Vector((math.cos(a), math.sin(a) / 1.25, 0)) * (DOL_R + 1.0)
    tube(f"DolStake{i}", [Vector((p.x, p.y, gz(p, -0.2))), Vector((p.x, p.y, gz(p, 0.75)))], 0.045, OAKG, segs=7, taper=0.3, rough=0.2)
    q = DOL + Vector((math.cos(a), math.sin(a) / 1.25, 0)) * (DOL_R - 0.4)
    curve_obj(f"DolRope{i}", [Vector((p.x, p.y, gz(p, 0.6))), Vector((q.x, q.y, gz(q, 0.1) + 0.4)), Vector((q.x, q.y, gz(q, -3.0)))], 0.014, HEMP)
lad0 = DOL + Vector((math.cos(2.9), math.sin(2.9) / 1.25, 0)) * (DOL_R - 0.6)
lz = gz(lad0)
lad_bot = DOL + Vector((-0.6, 0.2, 0))
lb = Vector((lad_bot.x, lad_bot.y, H(lad_bot.x, lad_bot.y, 2)))
lt = Vector((lad0.x, lad0.y, lz + 1.2))
tube("Ladder", [lb, lb.lerp(lt, 0.5), lt], 0.08, OAKG, segs=8, taper=0.25, rough=0.2)
for i in range(7):  # notched steps: short pegs through the pole
    p = lb.lerp(lt, 0.12 + i * 0.12)
    tube(f"Peg{i}", [p + side * 0.22, p - side * 0.22], 0.02, OAKG, segs=5, taper=0.0, rough=0.2)

# the standing stone by the track: a tall slab, lichen-crusted, leaning a little
ssm = block_mesh("Standing", 611, L=0.95, W=0.42, Hh=2.7, material=KERB)
for v in ssm.vertices:  # weathered to a slanting top, broader at the foot
    t = max(0.0, v.co.z / 2.7)
    v.co.x *= 1.0 - 0.28 * t
    v.co.y *= 1.0 - 0.15 * t
    v.co.z -= 0.35 * t * (v.co.x / 0.47 + 1) * 0.5 * t
ssm.materials[0] = lime_material("StandingStoneMat", tone=0.5, moss=1.0)
sso = place("StandingStone", ssm, (STONE.x, STONE.y, gz(STONE, -0.45)), (1.0, 1.0, 1.0), (0.05, -0.04, 0.45))
sso.modifiers.new("Sub", "SUBSURF").levels = 2
sdp = sso.modifiers.new("Weather", "DISPLACE")  # pitted, fluted by rain, a flake spalled off one edge
sdp.texture = bpy.data.textures.new("StoneWeather", "DISTORTED_NOISE")
sdp.texture.noise_scale = 0.18
sdp.texture.distortion = 2.0
sdp.strength = 0.045

# ================================================================ the lone hawthorn, wind-bent to the north-east
THORNB = gwood("ThornBark", (0.035, 0.032, 0.03, 1), (0.17, 0.16, 0.14, 1), scale=(0.3, 6.0, 6.0))


def branch(bm, p, d, L, r, depth, rnd, uvl):
    pts = [p]
    dd = d.copy()
    for k in range(5):
        dd = (dd + Vector((rnd.uniform(-0.35, 0.35), rnd.uniform(-0.35, 0.35), rnd.uniform(-0.2, 0.25))) + Vector((0.1, 0.07, 0.06))).normalized()
        pts.append(pts[-1] + dd * L / 5)
    segs = 7 if r > 0.03 else 4
    rings = []
    for i, q in enumerate(pts):
        t = (pts[min(i + 1, 5)] - pts[max(i - 1, 0)]).normalized()
        a = t.cross(Vector((0, 0, 1)))
        if a.length < 1e-3:
            a = Vector((1, 0, 0))
        a.normalize()
        b2 = t.cross(a)
        rr = r * (1 - 0.55 * i / 5)
        rings.append([bm.verts.new(q + (a * math.cos(k / segs * 6.283) + b2 * math.sin(k / segs * 6.283)) * rr * (1 + 0.15 * rnd.random())) for k in range(segs)])
    for i in range(5):
        for k in range(segs):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % segs], rings[i + 1][(k + 1) % segs], rings[i + 1][k]))
    if depth > 0:
        for i in range(2, 6):
            if rnd.random() < 0.75:
                nd = (dd + Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.3, 0.6)))).normalized()
                branch(bm, pts[i], nd, L * rnd.uniform(0.45, 0.7), r * 0.45, depth - 1, rnd, uvl)
    else:  # twigs with thorns
        for i in range(1, 6):
            for _ in range(2):
                nd = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.4, 0.8))).normalized()
                q0 = pts[i]
                q1 = q0 + nd * rnd.uniform(0.12, 0.35)
                v = [bm.verts.new(q0 + Vector((0, 0, 0.004))), bm.verts.new(q0 - Vector((0, 0, 0.004))), bm.verts.new(q1)]
                bm.faces.new(v)


rnd = random.Random(77)
bm = bmesh.new()
uvl = bm.loops.layers.uv.new()
tz = H(THORN.x, THORN.y, 2) - 0.2
branch(bm, Vector((THORN.x, THORN.y, tz)), Vector((0.45, 0.3, 0.84)).normalized(), 3.0, 0.2, 4, rnd, uvl)
branch(bm, Vector((THORN.x + 0.05, THORN.y, tz)), Vector((0.75, 0.15, 0.6)).normalized(), 2.3, 0.13, 3, rnd, uvl)
me = bpy.data.meshes.new("Hawthorn")
bm.to_mesh(me)
bm.free()
me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
me.materials.append(THORNB)
link_obj("Hawthorn", me)

# ================================================================ the other cairns along the ridge
for i, (cx, cy, r, h) in enumerate(SMALL_CAIRNS):
    co_, cz = cairn_mesh(f"SmallCairn{i}", cx, cy, r, h, 0.5, 10.0 + i, hollow=0.5 if i % 2 else 0.0)
    cairn_stones(co_, cx, cy, r, int(2200 * (r / 8.0) ** 2), 0.42 + 0.06 * i)

# clints: the pavement's own slabs, joint-split and rain-pitted, laid flat between the grikes
CLINT_M = lime_material("Clint", tone=0.5, moss=0.9)
CLINT_ME = [stone_mesh(f"Clint{k}", 800 + k, random.uniform(1.0, 1.4), random.uniform(0.6, 0.9), 0.3, sub=3, nplanes=9, cutlo=0.25, material=CLINT_M, round_=0.05) for k in range(10)]
for me_ in CLINT_ME:
    me_.transform(Matrix.Translation((0, 0, -0.17)))  # bedded in the turf, not lying on it
CLINTS = hidden_collection("Clints", [upright(bpy.data.objects.new(f"ClintSrc{k}", me_)) for k, me_ in enumerate(CLINT_ME)])
# ================================================================ plants
MOOR = plant_material("MoorGrass", (0.26, 0.2, 0.11, 1), (0.42, 0.35, 0.22, 1), (0.33, 0.25, 0.14, 1), (0.5, 0.45, 0.36, 1))
HEATH = plant_material("Heather", (0.07, 0.05, 0.04, 1), (0.13, 0.1, 0.065, 1), (0.1, 0.065, 0.06, 1), (0.14, 0.09, 0.085, 1), 0.08, 0.7)
RUSH = plant_material("Rush", (0.1, 0.1, 0.05, 1), (0.16, 0.15, 0.08, 1), (0.12, 0.12, 0.06, 1), (0.3, 0.24, 0.14, 1))
BRACK = plant_material("Bracken", (0.17, 0.07, 0.035, 1), (0.27, 0.13, 0.06, 1), (0.21, 0.09, 0.045, 1), (0.23, 0.12, 0.07, 1), 0.15, 0.7)
TURFG = plant_material("Turf", (0.13, 0.14, 0.06, 1), (0.25, 0.24, 0.12, 1), (0.2, 0.2, 0.09, 1), (0.36, 0.32, 0.19, 1))
TUSSOCKS = hidden_collection("Tussocks", [upright(blades(f"Tus{k}", 95, 0.18, 0.5, 0.09, 0.0028, 0.0055, 0.15, 0.85, MOOR, 300 + k)) for k in range(6)])
SHORT = hidden_collection("Short", [upright(blades(f"Sh{k}", 70, 0.04, 0.12, 0.1, 0.002, 0.004, 0.1, 0.6, TURFG, 340 + k)) for k in range(5)])
HEATHERS = hidden_collection("Heathers", [upright(heather_bush(f"Hea{k}", 400 + k)) for k in range(6)])
RUSHES = hidden_collection("Rushes", [upright(blades(f"Rus{k}", 55, 0.4, 0.85, 0.09, 0.0025, 0.004, 0.02, 0.3, RUSH, 500 + k, curl=3.0)) for k in range(4)])
BRACKENS = hidden_collection("Brackens", [upright(bracken_frond(f"Br{k}", 600 + k)) for k in range(6)])


def veg_w(X, Y, Z, snow, slope, road, pave, far_fade=None, grike=0.0):
    patch = np.vectorize(lambda x, y: fbm(x, y, 0.18, 40.0, 3))(X, Y)
    rc = np.hypot(X, Y)
    free = (1 - road) * (1 - ss(0.75, 1.1, slope)) * (1 - 0.92 * pave)
    free *= ss(R_C + 0.2, R_C + 1.2, rc)  # nothing grows on the cairn's own stones
    ex, ey = math.cos(ENT_A) * (R_C + 3.0), math.sin(ENT_A) * (R_C + 3.0)
    free *= 0.25 + 0.75 * ss(3.5, 6.5, np.hypot(X - ex, Y - ey))  # the forecourt is trampled
    free *= 0.3 + 0.7 * ss(0.8, 1.6, np.hypot(X - FIRE.x, Y - FIRE.y))
    dd = np.hypot(X - DOL.x, (Y - DOL.y) * 1.25)
    free *= ss(DOL_R - 0.2, DOL_R + 0.4, dd)
    if far_fade is not None:
        free *= far_fade
    under = 1 - 0.85 * ss(0.35, 0.75, snow)
    sh = np.maximum(free * under * 0.8, (1 - road) * (1 - ss(0.7, 1.4, np.hypot(X - FIRE.x, Y - FIRE.y))) * 0.9)  # trampled short turf round the fire
    tus = free * under * ss(-0.3, 0.2, -patch)
    hea = free * under * ss(-0.1, 0.3, patch) * (1 - 0.5 * ss(0.3, 1.0, slope))
    rus = free * under * ss(0.2, 0.45, np.vectorize(lambda x, y: fbm(x, y, 0.07, 47.0, 3))(X, Y))
    bra = free * under * ss(0.15, 0.4, np.vectorize(lambda x, y: fbm(x, y, 0.05, 48.0, 3))(X, Y))
    grk = (1 - road) * pave * grike  # grass and fern only in the grikes, never on the clint tops
    rock = (1 - road) * (0.2 + 0.15 * pave) * ss(0.25, 0.55, np.vectorize(lambda x, y: fbm(x, y, 0.03, 50.0, 3))(X, Y) + 0.3 * pave)
    rock *= ss(R_C + 0.5, R_C + 2.0, rc)
    return sh.ravel(), tus.ravel(), hea.ravel(), rus.ravel(), bra.ravel(), rock.ravel(), grk.ravel()


print("vegetation...")
fgrike = np.array([d.value for d in fore.data.attributes["grike"].data]).reshape(fZ.shape)
w = veg_w(fX, fY, fZ, fsnow, fslope, froad, fpave, grike=ss(0.1, 0.5, fgrike))
add_ps(fore, "sh", SHORT, 60000, w[0], 1.0, 0.5)
add_ps(fore, "tus", TUSSOCKS, 9000, w[1], 0.8, 0.6)
add_ps(fore, "hea", HEATHERS, 3500, w[2], 0.75, 0.5)
add_ps(fore, "rus", RUSHES, 900, w[3], 1.0, 0.4)
add_ps(fore, "bra", BRACKENS, 1600, w[4], 0.9, 0.4)
add_ps(fore, "grk", SHORT, 9000, w[6], 1.6, 0.5)
add_ps(fore, "rock", ROCKS, 500, w[5], 0.16, 0.8).settings.rotation_factor_random = 1.0
add_ps(fore, "clint", CLINTS, 420, list((fpave * (1 - ss(0.1, 0.5, fgrike))).ravel()), 0.75, 0.35)
add_ps(fore, "peb", PEBBLES, 1400, list(np.maximum(froad.ravel() * 0.5, 0.03)), 0.05, 0.6)
inner = 1 - ((nX > FORE[0] + 0.3) & (nX < FORE[1] - 0.3) & (nY > FORE[2] + 0.3) & (nY < FORE[3] - 0.3)).astype(float)
ngrike = np.array([d.value for d in near.data.attributes["grike"].data]).reshape(nZ.shape)
w = veg_w(nX, nY, nZ, nsnow, nslope, nroad, npave, inner, grike=ss(0.1, 0.5, ngrike))
add_ps(near, "sh", SHORT, 900000, w[0], 1.15, 0.5)
add_ps(near, "tus", TUSSOCKS, 140000, w[1], 0.9, 0.6)
add_ps(near, "hea", HEATHERS, 60000, w[2], 0.8, 0.5)
add_ps(near, "rus", RUSHES, 4000, w[3], 0.8, 0.4)
add_ps(near, "bra", BRACKENS, 60000, w[4], 1.0, 0.4)
add_ps(near, "grk", TUSSOCKS, 40000, w[6], 0.6, 0.5)
add_ps(near, "rock", ROCKS, 3500, w[5], 0.3, 0.85).settings.rotation_factor_random = 1.0
add_ps(near, "clint", CLINTS, 6000, list((npave * (1 - ss(0.1, 0.5, ngrike))).ravel()), 0.85, 0.35)
add_ps(near, "peb", PEBBLES, 3000, list((nroad * 0.4).ravel()), 0.05, 0.6)
innerm = 1 - ((mX > NEAR[0] + 2) & (mX < NEAR[1] - 2) & (mY > NEAR[2] + 2) & (mY < NEAR[3] - 2)).astype(float)
distm = 1 - ss(150.0, 320.0, np.hypot(mX, mY))
w = veg_w(mX, mY, mZ, msnow, mslope, np.zeros_like(mZ), np.zeros_like(mZ), innerm * distm)
add_ps(midn, "tus", TUSSOCKS, 260000, w[1], 2.0, 0.6)
add_ps(midn, "hea", HEATHERS, 120000, w[2], 2.2, 0.5)
add_ps(midn, "bra", BRACKENS, 40000, w[4], 2.0, 0.4)
add_ps(midn, "rock", ROCKS, 7000, list(np.array(w[5]) + 0.25 * ss(0.5, 1.0, mslope).ravel() * innerm.ravel()), 1.1, 0.9).settings.rotation_factor_random = 1.0

# ================================================================ life on the spur: ravens on the kerb
def raven(name, p, yaw, scale=1.0):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=1.0)
    for v in bm.verts:
        c = v.co
        x = c.x * 0.2
        y = c.y * 0.085
        z = c.z * 0.085
        if c.x < 0:  # taper into the tail
            y *= 1 + 0.3 * c.x
            z *= 1 + 0.5 * c.x
        v.co = Vector((x, y, z))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(FEATH)
    body = link_obj(name, me)
    body.location = p + Vector((0, 0, 0.2 * scale))
    body.rotation_euler = (0, math.radians(-28), yaw)
    body.scale = (scale, scale, scale)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.055, segments=12, ring_count=8)
    hd = bpy.context.object
    hd.data.materials.append(FEATH)
    hd.parent = body
    hd.location = (0.19, 0, 0.07)
    bpy.ops.mesh.primitive_cone_add(radius1=0.022, depth=0.08, vertices=8)
    bk = bpy.context.object
    bk.data.materials.append(FEATH)
    bk.parent = body
    bk.location = (0.26, 0, 0.065)
    bk.rotation_euler = (0, math.radians(90), 0)
    bk.scale = (1, 0.7, 1)
    bpy.ops.mesh.primitive_cube_add(size=1)
    tl = bpy.context.object
    tl.data.materials.append(FEATH)
    tl.parent = body
    tl.location = (-0.24, 0, -0.01)
    tl.scale = (0.16, 0.07, 0.012)
    for s_ in (-1, 1):
        tube(f"{name}Leg{s_}", [p + Vector((0, s_ * 0.03, 0.14 * scale)), p + Vector((0, s_ * 0.03, 0.0))], 0.007, FEATH, segs=5, taper=0, rough=0)
    return body


bpy.context.view_layer.update()
for i, ka in enumerate((ENT_A + 0.45, ENT_A - 0.62)):
    kb = min(kerbs, key=lambda o: abs(((math.atan2(o.location.y, o.location.x) - ka + math.pi) % (2 * math.pi)) - math.pi))
    dg_ = bpy.context.evaluated_depsgraph_get()
    org = Vector((kb.location.x, kb.location.y, kb.location.z + 4))
    hit, loc, *_ = sc.ray_cast(dg_, org, Vector((0, 0, -1)), distance=8)
    raven(f"Raven{i}", loc if hit else org - Vector((0, 0, 3)), ka + (2.4 if i else -2.2), 1.0)

# ================================================================ sky, haze, sun
world = bpy.data.worlds.new("Dusk")
sc.world = world
world.use_nodes = True
wn, wl = world.node_tree.nodes, world.node_tree.links
bg = wn["Background"]
wtc = wn.new("ShaderNodeTexCoord")
wsep = wn.new("ShaderNodeSeparateXYZ")
wl.new(wtc.outputs["Generated"], wsep.inputs[0])
wmp = wn.new("ShaderNodeMapping")
wmp.inputs["Scale"].default_value = (1.0, 1.0, 3.5)
wl.new(wtc.outputs["Generated"], wmp.inputs[0])
cl = wn.new("ShaderNodeTexNoise")
cl.inputs["Scale"].default_value = 2.6
cl.inputs["Detail"].default_value = 12.0
cl.inputs["Roughness"].default_value = 0.62
cl.inputs["Distortion"].default_value = 0.15
wl.new(wmp.outputs[0], cl.inputs["Vector"])
ramp = wn.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].color = (0.08, 0.09, 0.115, 1)
ramp.color_ramp.elements[1].color = (0.36, 0.37, 0.41, 1)
ramp.color_ramp.elements[0].position = 0.4
ramp.color_ramp.elements[1].position = 0.6
wl.new(cl.outputs["Fac"], ramp.inputs[0])
dirn = wn.new("ShaderNodeVectorMath")
dirn.operation = "DOT_PRODUCT"
dirn.inputs[1].default_value = (-0.36, -0.91, 0.17)
wl.new(wtc.outputs["Generated"], dirn.inputs[0])
glow = wn.new("ShaderNodeMapRange")
glow.inputs[1].default_value = 0.6
glow.inputs[2].default_value = 1.0
wl.new(dirn.outputs["Value"], glow.inputs[0])
gm = wn.new("ShaderNodeMix")
gm.data_type = "RGBA"
gm.blend_type = "ADD"
gm.inputs["B"].default_value = (0.55, 0.47, 0.38, 1)  # pale straw where the low sun sits behind cloud, not ember orange
wl.new(glow.outputs[0], gm.inputs["Factor"])
wl.new(ramp.outputs[0], gm.inputs["A"])
hz_ = wn.new("ShaderNodeMapRange")
hz_.inputs[1].default_value = 0.5
hz_.inputs[2].default_value = 0.8
hz_.inputs[3].default_value = 1.25
hz_.inputs[4].default_value = 0.55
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
tint.inputs["B"].default_value = (0.86, 0.93, 1.08, 1)
wl.new(wmul.outputs["Result"], tint.inputs["A"])
wl.new(tint.outputs["Result"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "1.25"))

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 2700))
fogbox = bpy.context.object
fogbox.name = "Haze"
fogbox.scale = (60000, 60000, 6000)
fm, fn, fl = mat("Haze")
fn.remove(fn["Principled BSDF"])
fv = fn.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.78, 0.82, 0.9, 1)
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


fnz = node(fn, "ShaderNodeTexNoise", Scale=0.01, Detail=8.0, Roughness=0.65)
fl.new(fgeo.outputs["Position"], fnz.inputs["Vector"])
torn = fmr(fnz.outputs["Fac"], 0.42, 0.66, 0.0, 1.5)
dens = fmr(fsp.outputs["Z"], 0.0, 2600.0, float(os.environ.get("HAZE", "0.000032")), 0.0)  # thins with height: no hard top to the haze
# mist lying in the valley below the escarpment, torn, so Dunkeel's crag stands out of it
low = fmath("MULTIPLY", fmr(fsp.outputs["Z"], -200.0, -250.0, 0.0, 0.0011), torn)
dens = fmath("ADD", dens, low)
# cloud on the high tops of the Gap
cap = fmath("MULTIPLY", fmr(fsp.outputs["Z"], 420.0, 520.0, 0.0, 0.0012), torn)
dens = fmath("ADD", dens, cap)
dens = fmath("MULTIPLY", dens, float(os.environ.get("FOG", "1.0")))
fl.new(dens, fv.inputs["Density"])
fl.new(fv.outputs[0], fn["Material Output"].inputs["Volume"])
ftr = fn.new("ShaderNodeBsdfTransparent")
fl.new(ftr.outputs[0], fn["Material Output"].inputs["Surface"])
fogbox.data.materials.append(fm)
fogbox.visible_shadow = False

sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = float(os.environ.get("SUN", "4.5"))
sun.angle = math.radians(6)
sun.color = (1.0, 0.92, 0.82)
so_ = link_obj("Sun", sun)
so_.rotation_euler = (math.radians(float(os.environ.get("SUNX", "73"))), 0, math.radians(float(os.environ.get("SUNZ", "-22"))))  # low in the SSW

# ================================================================ camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
if CAM == "kerb":  # 02: the threshold up close: cup-and-ring stone, the torn-down gate, the passage, the eyes
    cpos = ent + e * 5.6 + side * -0.45
    co.location = (cpos.x, cpos.y, gz(cpos, 1.4))
    target = ent + e * -0.6 + side * 0.25 + Vector((0, 0, gz(ent, 1.0) - ent.z))
    cam.lens = 24
    focus, fstop = 7.5, 5.6
else:  # 01: arrival on the spur: the track, the standing stone, the great cairn and its mouth; the ridge of cairns beyond
    cx_, cy_ = float(os.environ.get("CX", "35.0")), float(os.environ.get("CY", "-14.0"))
    co.location = (cx_, cy_, H(cx_, cy_, 2) + 1.7)
    target = Vector((float(os.environ.get("TX", "0.0")), float(os.environ.get("TY", "2.0")), CZ0 + 3.0))
    cam.lens = float(os.environ.get("LENS", "24"))
    focus, fstop = 26.0, 11.0
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
cam.dof.use_dof = True
cam.dof.focus_distance = focus
cam.dof.aperture_fstop = fstop
cam.clip_end = 30000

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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.05"))
if os.environ.get("CROP"):
    x0, x1, y0, y1 = (float(v) for v in os.environ["CROP"].split(","))
    r.use_border, r.use_crop_to_border = True, True
    r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = x0, x1, y0, y1
r.filepath = OUT
r.image_settings.file_format = "PNG"
from bpy_extras.object_utils import world_to_camera_view
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
fogbox.hide_set(True)
for nm, p in (("entrance", ent + Vector((0, 0, 1.0))), ("eyes", ep), ("fire", Vector((FIRE.x, FIRE.y, fz + 0.2))),
              ("doline", Vector((DOL.x, DOL.y, gz(DOL, 0.5)))), ("thorn", Vector((THORN.x, THORN.y, tz + 2.0))),
              ("stone", Vector((STONE.x, STONE.y, gz(STONE, 1.5)))), ("dunkeel", Vector((DUNKEEL.x, DUNKEEL.y, H(DUNKEEL.x, DUNKEEL.y, 0) + 20))),
              ("cairn2", Vector((SMALL_CAIRNS[0][0], SMALL_CAIRNS[0][1], H(SMALL_CAIRNS[0][0], SMALL_CAIRNS[0][1], 0) + 4)))):
    v = world_to_camera_view(sc, co, p)
    dvec = p - co.location
    hit, loc, nrm, idx, ob, mtx = sc.ray_cast(dg, co.location, dvec.normalized(), distance=dvec.length - 0.5)
    print(f"PROJ {nm}: x={v.x*1600:.0f} y={(1-v.y)*900:.0f} in_front={v.z>0} blocked_by={ob.name if hit else None}")
fogbox.hide_set(False)

if os.environ.get("RAYPICK"):
    fr = cam.view_frame(scene=sc)  # tr, br, bl, tl in camera space
    for pxy in os.environ["RAYPICK"].split(";"):
        px, py = (float(v) for v in pxy.split(","))
        u, v = px / 1600, py / 900
        top = fr[3].lerp(fr[0], u)
        bot = fr[2].lerp(fr[1], u)
        dcam = top.lerp(bot, v)
        dw = (co.matrix_world.to_3x3() @ dcam).normalized()
        hit, loc, nrm, idx, ob, mtx = sc.ray_cast(dg, co.location, dw, distance=50000)
        print("PICK", pxy, ob.name if hit else None, tuple(round(c) for c in loc) if hit else None)
if os.environ.get("SAVEBLEND"):
    bpy.ops.wm.save_as_mainfile(filepath=os.environ["SAVEBLEND"])
if os.environ.get("NORENDER"):
    print("built; camera at", tuple(round(c, 2) for c in co.location))
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
