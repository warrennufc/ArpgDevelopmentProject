"""The Thorn Abbess in the garth of the third beacon (Act 3 boss ground): Mother Orla in a rotted habit, a bramble blossom the
size of a house open round her bowed head, rooted about a dead Irish round tower. Violet is hers; the one orange is the hero's.
Standalone concept art, photoreal Blender/Cycles. Not a game view. One self-contained script (no exec, no pickle, no cache);
the shared helpers and stone, bark and leaf materials are inlined from the Kilfarrow pack (2026-12-21).

Run:  python thorn_abbey.py -- raw.png 48 && RAIN=0.12 python grade.py raw.png 01_the_thorn_abbess.jpg
Env:  PCT=40 for a small test, DENS=1.0 scales the grass, EXPOSURE, SKY.
"""
import math, os, random, sys, time
T0 = time.time()
_p = print
print = lambda *a, **k: _p(f"[{time.time() - T0:6.1f}s]", *a, **k)
import bpy, bmesh
from mathutils import Vector, Matrix, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/thorn_abbey.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 40
DENS = float(os.environ.get("DENS", "1.0"))
random.seed(1541)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection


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


def emissive(name, color, strength):
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    e = n.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = color
    e.inputs["Strength"].default_value = strength
    l.new(e.outputs[0], n["Material Output"].inputs["Surface"])
    return m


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


# ================================================================ land: the tower's garth, a shallow bowl of rank grass ringed by thorn
TOWER, TR = Vector((-5.6, 10.0, 0)), 2.7
HERO = Vector((3.4, -8.2, 0))


def H(x, y):
    r = math.hypot(x, y)
    h = 0.12 * fbm(x, y, 0.16, 3.0) + 0.03 * nz(x, y, 1.6, 9.0) + 2.4 * smooth(17, 30, r)
    h += 0.7 * (1 - smooth(TR + 0.5, TR + 6, math.hypot(x - TOWER.x, y - TOWER.y)))  # heaved by the roots
    return h - 0.1 * (1 - smooth(0.4, 1.3, abs(x - trod(y)))) * (1 - smooth(4, 8, y))


def trod(y):
    return 2.6 + 0.9 * math.sin(y * 0.23)


def grid(name, x0, x1, y0, y1, step, zoff=0.0, hole=None):
    nx, ny = int((x1 - x0) / step), int((y1 - y0) / step)
    vs = [(x0 + step * i, y0 + step * j, H(x0 + step * i, y0 + step * j) + zoff) for j in range(ny + 1) for i in range(nx + 1)]
    fs = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)
          if not (hole and hole[0] < x0 + step * i < hole[1] and hole[2] < y0 + step * j < hole[3])]
    return mesh_obj(name, vs, fs, GROUND)


def ground_mat():
    m, n, l = mat("Ground")
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    a = node(n, "ShaderNodeTexNoise", Scale=0.35, Detail=9.0, Roughness=0.65)
    f = node(n, "ShaderNodeTexNoise", Scale=9.0, Detail=12.0, Roughness=0.7)
    for t in (a, f):
        l.new(tc.outputs["Object"], t.inputs["Vector"])
    ad = node(n, "ShaderNodeMath")
    ad.operation = "MULTIPLY_ADD"
    ad.inputs[1].default_value = 0.35
    l.new(f.outputs["Fac"], ad.inputs[0])
    l.new(a.outputs["Fac"], ad.inputs[2])
    r = n.new("ShaderNodeValToRGB")
    e = r.color_ramp.elements
    e[0].position, e[0].color = 0.5, (0.018, 0.014, 0.011, 1)
    e[1].position, e[1].color = 0.85, (0.085, 0.08, 0.035, 1)
    e.new(0.66).color = (0.045, 0.034, 0.022, 1)
    l.new(ad.outputs[0], r.inputs[0])
    l.new(r.outputs[0], b.inputs["Base Color"])
    w = node(n, "ShaderNodeMapRange", **{"From Min": 0.5, "From Max": 0.7, "To Min": 0.3, "To Max": 0.95})
    l.new(ad.outputs[0], w.inputs[0])
    l.new(w.outputs[0], b.inputs["Roughness"])
    bp = node(n, "ShaderNodeBump", Strength=0.7, Distance=0.05)
    l.new(f.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


THORNBARK = simple_mat("ThornWood", (0.05, 0.028, 0.032, 1), 0.42, bump=0.8, bscale=22, var=0.5)
BRAMBLELEAF = leaf_mat("BrambleLeaf", [(0.0, (0.05, 0.02, 0.03, 1)), (1.0, (0.09, 0.05, 0.02, 1))], rough=0.5)
BLOOM = emissive("BloomViolet", (0.45, 0.16, 0.85, 1), 1.2)
STONE = rubble_material("TowerStone", c1=(0.2, 0.195, 0.185, 1), c2=(0.09, 0.088, 0.084, 1), row=0.34, bw=0.62)
SLAB = rubble_material("GraveStone", c1=(0.17, 0.165, 0.155, 1), c2=(0.15, 0.146, 0.138, 1), mortar=(0.15, 0.146, 0.138, 1), row=3.0, bw=3.0)
GROUND = ground_mat()
DARKGLASS = simple_mat("Dark", (0.004, 0.004, 0.005, 1), 0.9)
SKIN = simple_mat("Skin", (0.25, 0.15, 0.11, 1), 0.55)
LEGMAT, HAIRMAT = SKIN, DARKGLASS
CLOTHS = {k: simple_mat(k, c, 0.92, bump=0.4, bscale=150, var=0.4) for k, c in
          {"grey": (0.12, 0.115, 0.1, 1), "undyed": (0.25, 0.22, 0.17, 1), "saffron": (0.27, 0.2, 0.085, 1)}.items()}
EYES = emissive("Eyes", (0.62, 0.35, 1.0, 1), 30.0)
CANDLE = emissive("Candle", (1.0, 0.5, 0.18, 1), 14.0)
WAX = simple_mat("Wax", (0.5, 0.43, 0.32, 1), 0.5)

print("land")
grid("Near", -20, 20, -24, 24, 0.12)
grid("Far", -90, 90, -60, 120, 1.0, -0.06, (-19, 18, -23, 22))


# ================================================================ the round tower: battered drum, raised doorway, string of slits, broken cap
def tower_r(z):
    return TR * (1 - 0.012 * z)


def round_tower():
    segs, rows, dz = 120, 100, 0.19
    base = H(TOWER.x, TOWER.y) - 1.0
    vs, fs = [], []
    tops = [rows - int(5 + 9 * max(0, fbm(math.cos(k / segs * 6.28), math.sin(k / segs * 6.28), 1.1, 4.0) + 0.35)) for k in range(segs)]
    for j in range(rows + 1):
        for k in range(segs):
            a = k / segs * 2 * math.pi
            r = tower_r(j * dz) + 0.05 * noise.noise(Vector((math.cos(a) * 9, math.sin(a) * 9, j * dz * 3)))
            vs.append((TOWER.x + r * math.cos(a), TOWER.y + r * math.sin(a), base + j * dz))

    def hole(k, j):
        a, z = k / segs * 360, j * dz
        return any(abs((a - a0 + 180) % 360 - 180) * math.pi / 180 * TR < w and z0 < z < z1
                   for a0, w, z0, z1 in ((305, 0.42, 5.0, 6.9), (268, 0.2, 9.6, 10.8), (322, 0.2, 13.0, 14.2), (285, 0.35, 15.6, 17.0)))
    for j in range(rows):
        for k in range(segs):
            if j < tops[k] and not hole(k, j):
                k2 = (k + 1) % segs
                fs.append((j * segs + k, j * segs + k2, (j + 1) * segs + k2, (j + 1) * segs + k))
    o = mesh_obj("RoundTower", vs, fs, STONE)
    so = o.modifiers.new("Thick", "SOLIDIFY")
    so.thickness = 0.95
    so.offset = -1


round_tower()
print("tower")


# ================================================================ the Thorn Abbess: Mother Orla, rooted and in flower
def cloth(name, base, sheen, tatter):
    """Wool a century wet: dark weave, mould blooms, and moth-eaten through toward the hem."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    big = node(n, "ShaderNodeTexNoise", Scale=0.9, Detail=10.0, Roughness=0.7)
    we = node(n, "ShaderNodeTexNoise", Scale=60.0, Detail=4.0)
    for t in (big, we):
        l.new(tc.outputs["Object"], t.inputs["Vector"])
    r = n.new("ShaderNodeValToRGB")
    e = r.color_ramp.elements
    e[0].position, e[0].color = 0.35, tuple(c * 0.35 for c in base) + (1,)
    e[1].position, e[1].color = 0.72, tuple(c * 1.5 for c in base) + (1,)
    e.new(0.52).color = tuple(base) + (1,)
    l.new(big.outputs["Fac"], r.inputs[0])
    l.new(r.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    b.inputs["Sheen Weight"].default_value = sheen
    b.inputs["Sheen Tint"].default_value = tuple(min(1, c * 5) for c in base) + (1,)
    bp = node(n, "ShaderNodeBump", Strength=0.5, Distance=0.02)
    l.new(we.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    if tatter:
        geo = n.new("ShaderNodeAttribute")
        geo.attribute_name = "hem"
        ho = node(n, "ShaderNodeTexNoise", Scale=2.6, Detail=7.0, Roughness=0.7)
        mp = n.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (1.6, 1.6, 0.35)
        l.new(tc.outputs["Object"], mp.inputs[0])
        l.new(mp.outputs[0], ho.inputs["Vector"])
        s = node(n, "ShaderNodeMath")
        s.operation = "MULTIPLY_ADD"
        s.inputs[1].default_value = -0.42
        s.inputs[2].default_value = 0.78
        l.new(geo.outputs["Fac"], s.inputs[0])
        c = node(n, "ShaderNodeMath")
        c.operation = "LESS_THAN"
        l.new(ho.outputs["Fac"], c.inputs[0])
        l.new(s.outputs[0], c.inputs[1])
        l.new(c.outputs[0], b.inputs["Alpha"])
    return m


HABIT = cloth("Habit", (0.045, 0.04, 0.043), 0.25, True)
VEIL = cloth("Veil", (0.03, 0.027, 0.032), 0.3, True)
LINEN = cloth("Linen", (0.36, 0.33, 0.27), 0.1, True)
LINEN_W = cloth("Wimple", (0.4, 0.37, 0.31), 0.1, False)


def drape(name, rings, material, a0=0.0, a1=2 * math.pi, folds=11, depth=0.12, seed=0, segs=220, sub=10, hem=1.0):
    """A robe lofted through [centre, radius x, radius y]; folds deepen away from the first ring. Angle 0 is +x, -90 deg the front."""
    closed = a1 - a0 > 6.28
    pts = []
    n = (len(rings) - 1) * sub
    for i in range(n + 1):
        t = i / sub
        k = min(int(t), len(rings) - 2)
        u = t - k
        p0, p1, p2, p3 = (rings[max(0, min(len(rings) - 1, k + q))] for q in (-1, 0, 1, 2))
        cr = lambda a, b, c, d: 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3)
        c = Vector([cr(p0[0][q], p1[0][q], p2[0][q], p3[0][q]) for q in range(3)])
        pts.append((c, cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2]), i / n))
    vs, fs, hv = [], [], []
    cols = segs if closed else segs + 1
    for c, rx, ry, t in pts:
        for k in range(cols):
            a = a0 + (a1 - a0) * k / segs
            w = noise.noise(Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, seed + t * 0.8)))
            f = math.sin(a * folds + 3.4 * w + seed) + 0.5 * math.sin(a * folds * 2.3 + 5 * w + t * 2)
            f = math.copysign(abs(f) ** 0.7, f)
            q = 1 + depth * (0.15 + 0.85 * t ** 0.7) * f + 0.07 * w
            vs.append((c.x + rx * q * math.cos(a), c.y + ry * q * math.sin(a), c.z + 0.1 * w * t))
            hv.append(t * hem)
    for i in range(len(pts) - 1):
        for k in range(segs):
            k2 = (k + 1) % cols
            fs.append((i * cols + k, i * cols + k2, (i + 1) * cols + k2, (i + 1) * cols + k))
    o = mesh_obj(name, vs, fs, material)
    at = o.data.attributes.new("hem", "FLOAT", "POINT")
    at.data.foreach_set("value", hv)
    return o


C = Vector((-0.6, 5.4, 0))  # she leans out of the tower's shadow toward the hero
G0 = H(C.x, C.y)
SH = Vector((0.0, 3.6, 7.1))  # between the shoulders
HD = Vector((0.35, 2.5, 8.55))  # the head
drape("HabitBody", [(SH + Vector((0.05, 0.0, 0.62)), 0.45, 0.42), (SH + Vector((0, 0.1, 0.2)), 1.2, 0.72), (Vector((-0.1, 4.2, 5.9)), 1.35, 0.98),
                    (Vector((-0.3, 4.8, 4.3)), 1.15, 0.95), (Vector((-0.6, 5.3, 2.6)), 1.9, 1.6), (Vector((-0.8, 5.6, 1.0)), 2.9, 2.5),
                    (Vector((-0.9, 5.7, -0.1)), 4.0, 3.5)], HABIT, folds=12, depth=0.13, seed=3)
# the scapular: a long strip of linen gone the colour of tallow, down her front
drape("Scapular", [(SH + Vector((0.05, -0.02, 0.5)), 0.52, 0.55), (SH + Vector((0, 0.05, 0.15)), 1.0, 0.86), (Vector((-0.1, 4.1, 5.9)), 1.3, 1.08),
                   (Vector((-0.3, 4.7, 4.3)), 1.2, 1.08), (Vector((-0.55, 5.1, 2.6)), 1.95, 1.75), (Vector((-0.7, 5.3, 1.2)), 2.7, 2.6)],
      LINEN, a0=-1.95, a1=-1.2, folds=9, depth=0.05, seed=8, segs=70)
# wimple over throat and breast, veil thrown over all and falling behind
drape("WimpleBib", [(HD + Vector((0, 0.18, -0.35)), 0.4, 0.42), (HD + Vector((-0.05, 0.4, -0.85)), 0.62, 0.6), (SH + Vector((0, -0.05, 0.25)), 1.22, 0.86),
                    (SH + Vector((0, -0.05, -0.45)), 1.35, 1.05)], LINEN_W, folds=13, depth=0.06, seed=5)
face = prim("uv_sphere", segments=40, ring_count=24, radius=1.0, location=HD)
face.scale = (0.4, 0.44, 0.58)
face.rotation_euler = (0.35, 0.1, 0)
face.data.materials.append(DARKGLASS)
band = drape("WimpleFace", [(HD + Vector((0, 0.12, 0.6)), 0.16, 0.2), (HD + Vector((0, 0.1, 0.42)), 0.44, 0.44), (HD + Vector((0, 0.1, 0.0)), 0.54, 0.54),
                            (HD + Vector((0, 0.16, -0.42)), 0.46, 0.46), (HD + Vector((0, 0.24, -0.62)), 0.36, 0.38)],
             LINEN_W, a0=-1.02, a1=math.pi + 1.02, folds=9, depth=0.02, seed=6, segs=120)
drape("VeilTop", [(HD + Vector((0, 0.2, 0.78)), 0.1, 0.12), (HD + Vector((0, 0.16, 0.6)), 0.5, 0.5), (HD + Vector((0, 0.18, 0.1)), 0.68, 0.66),
                  (HD + Vector((-0.05, 0.5, -0.8)), 0.95, 0.72), (SH + Vector((0, 0.35, -0.2)), 1.75, 1.0), (Vector((-0.1, 4.7, 5.0)), 1.9, 1.2),
                  (Vector((-0.4, 5.6, 2.9)), 2.6, 1.8)], VEIL, a0=-0.92, a1=math.pi + 0.92, folds=10, depth=0.11, seed=7, segs=200)
for s in (-1, 1):
    e = prim("uv_sphere", segments=12, ring_count=8, radius=0.045, location=HD + Vector((0.16 * s + 0.02, -0.42, 0.06)))
    e.scale = (1.5, 0.6, 0.7)
    e.data.materials.append(EYES)


# ================================================================ her flower: a bramble blossom the size of a house, open round the bowed head
def petal_mat():
    m, n, l = mat("Petal")
    b = n["Principled BSDF"]
    at = n.new("ShaderNodeAttribute")
    at.attribute_name = "along"
    ve = n.new("ShaderNodeAttribute")
    ve.attribute_name = "vein"
    r = n.new("ShaderNodeValToRGB")
    e = r.color_ramp.elements
    e[0].position, e[0].color = 0.0, (0.2, 0.05, 0.4, 1)
    e[1].position, e[1].color = 1.0, (0.24, 0.17, 0.2, 1)
    e.new(0.45).color = (0.42, 0.24, 0.55, 1)
    e.new(0.88).color = (0.5, 0.4, 0.5, 1)
    l.new(at.outputs["Fac"], r.inputs[0])
    mx = n.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.blend_type = "MULTIPLY"
    mx.inputs["B"].default_value = (0.35, 0.16, 0.42, 1)
    l.new(ve.outputs["Fac"], mx.inputs["Factor"])
    l.new(r.outputs[0], mx.inputs["A"])
    l.new(mx.outputs["Result"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.55
    em = node(n, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 0.75, "To Min": 1.5, "To Max": 0.03})
    l.new(at.outputs["Fac"], em.inputs[0])
    b.inputs["Emission Color"].default_value = (0.42, 0.15, 0.95, 1)
    l.new(em.outputs[0], b.inputs["Emission Strength"])
    tr = n.new("ShaderNodeBsdfTranslucent")
    l.new(mx.outputs["Result"], tr.inputs["Color"])
    ms = n.new("ShaderNodeMixShader")
    ms.inputs[0].default_value = 0.45
    l.new(b.outputs[0], ms.inputs[1])
    l.new(tr.outputs[0], ms.inputs[2])
    tc = n.new("ShaderNodeTexCoord")
    ho = node(n, "ShaderNodeTexNoise", Scale=1.8, Detail=8.0, Roughness=0.7)
    l.new(tc.outputs["Object"], ho.inputs["Vector"])
    s = node(n, "ShaderNodeMath")  # rotted through toward the rim
    s.operation = "MULTIPLY_ADD"
    s.inputs[1].default_value = -0.28
    s.inputs[2].default_value = 0.86
    l.new(at.outputs["Fac"], s.inputs[0])
    c = node(n, "ShaderNodeMath")
    c.operation = "GREATER_THAN"
    l.new(ho.outputs["Fac"], c.inputs[0])
    l.new(s.outputs[0], c.inputs[1])
    tp = n.new("ShaderNodeBsdfTransparent")
    ms2 = n.new("ShaderNodeMixShader")
    l.new(c.outputs[0], ms2.inputs[0])
    l.new(ms.outputs[0], ms2.inputs[1])
    l.new(tp.outputs[0], ms2.inputs[2])
    l.new(ms2.outputs[0], n["Material Output"].inputs["Surface"])
    return m


PETAL = petal_mat()


def petal(base, turn, long, wide, open_, seed, material=PETAL):
    """One crumpled, notched petal growing along local +y from `base`, cupped toward local +z."""
    nu, nv = 40, 46
    vs, fs, al, vn = [], [], [], []
    for j in range(nv + 1):
        v = j / nv
        half = wide * (math.sin(math.pi * min(1.0, v * 0.62 + 0.05)) ** 0.8) * (1 - 0.18 * smooth(0.8, 1.0, v))
        for i in range(nu + 1):
            u = i / nu * 2 - 1
            crinkle = noise.noise(Vector((u * 2.2, v * 3.0, seed))) + 0.5 * noise.noise(Vector((u * 6, v * 7, seed + 9)))
            y = long * v * (1 - 0.1 * u * u * v) - long * 0.16 * math.exp(-(u * 4) ** 2) * smooth(0.75, 1, v) + 0.07 * long * crinkle * v
            z = long * (open_ * v * v + 0.16 * u * u * v - 0.3 * smooth(0.7, 1.0, v) ** 2 * (0.6 + crinkle)) + 0.1 * crinkle * v * long * 0.5
            vs.append(base + turn @ Vector((u * half, y, z)))
            al.append(v)
            d = abs(math.sin((u * (1.2 + v * 1.6)) * 9 + noise.noise(Vector((u, v * 3, seed))) * 2))
            vn.append(max(0.0, 1 - d * 5) * 0.8)
    for j in range(nv):
        for i in range(nu):
            a = j * (nu + 1) + i
            fs.append((a, a + 1, a + nu + 2, a + nu + 1))
    o = mesh_obj("Petal", vs, fs, material)
    for nm, vals in (("along", al), ("vein", vn)):
        o.data.attributes.new(nm, "FLOAT", "POINT").data.foreach_set("value", vals)
    return o


def blossom(c, axis, size, seed, petals=5, back=0.12):
    rng = random.Random(seed)
    q = axis.to_track_quat("Z", "Y").to_matrix()
    for layer, (k, s, op) in enumerate(((petals, 1.0, back), (petals, 0.66, back + 0.12))):
        for i in range(k):
            a = (i + 0.5 * layer) / k * 2 * math.pi + rng.uniform(-0.1, 0.1)
            rz = Matrix.Rotation(a, 3, "Z")
            petal(c + q @ rz @ Vector((0, 0.1 * size, 0.02 * layer * size)), q @ rz, size * s * rng.uniform(0.9, 1.08), size * 0.46 * s, op * rng.uniform(0.7, 1.3), seed + i + 10 * layer)
    bm = bmesh.new()
    for i in range(int(60 + 60 * min(1, size))):
        a = rng.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), rng.uniform(0.35, 1.5))).normalized()
        ln = size * rng.uniform(0.2, 0.36)
        p = [c + q @ (d * ln * t + Vector((0, 0, 0.1 * size * t * t))) for t in (0, 0.5, 1)]
        bm_tube(bm, p, [size * 0.006] * 3, 4, 0)
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=size * 0.016, matrix=Matrix.Translation(p[-1]))
        for f in bm.faces[-20:]:
            f.material_index = 1
    link_obj("Stamens", finish("Stamens", bm, [THORNBARK, EYE_POLLEN]))


EYE_POLLEN = emissive("Pollen", (0.6, 0.35, 1.0, 1), 6.0)
blossom(HD + Vector((-0.1, 1.55, -0.1)), Vector((0.12, -1.0, 0.1)), 3.7, 21, back=-0.06)
print("blossom")

# smaller flowers on the canes: hero blooms with real petals, in clusters
rngf = random.Random(77)


# ================================================================ thorn: trunks out of her hem, coiled up the tower and over the garth
def bloom_on(pts, count, size):
    for _ in range(count):
        i = rngf.randrange(len(pts) // 4, len(pts) - 1)
        d = Vector((rngf.gauss(0, 1), rngf.gauss(-1.1, 0.6), rngf.gauss(0.7, 0.5))).normalized()
        blossom(pts[i] + d * 0.15, d, size * rngf.uniform(0.7, 1.3), rngf.randrange(9999))


def coil(a0, turns, z0, z1, r, seed, start=None):
    n = int(abs(turns) * 34)
    base = H(TOWER.x, TOWER.y)
    pts = []
    for i in range(n + 1):
        t = i / n
        a = a0 + turns * 2 * math.pi * t
        z = z0 + (z1 - z0) * t ** 0.9
        rr = tower_r(z) + r * (1.0 - 0.45 * t) + 0.12 + 0.25 * max(0, noise.noise(Vector((a * 0.8, seed, 0))))
        pts.append(Vector((TOWER.x + rr * math.cos(a), TOWER.y + rr * math.sin(a), base + z + 0.5 * noise.noise(Vector((seed, a * 0.7, 0))))))
    if start:
        lead = path([start, start.lerp(pts[0], 0.5) + Vector((0, -0.4, 1.3)), pts[0]], 0.35, seed, 0.3)
        pts = lead[:-1] + pts
    return pts


for k in range(6):
    a = rngf.uniform(-2.6, -0.6)
    pts = coil(a, rngf.choice((-1, 1)) * rngf.uniform(0.9, 2.0), rngf.uniform(0.2, 3.0), rngf.uniform(10, 17.5), rngf.uniform(0.18, 0.44), 40 + k,
               C + Vector((rngf.uniform(-2.2, 1.8), rngf.uniform(0.5, 2.0), rngf.uniform(0.4, 2.0))))
    thorn(pts, rngf.uniform(0.16, 0.34), 400 + k, shoots=0.05, blooms=0.0)
    bloom_on(pts, 4, 0.5)
for k in range(24):  # over the grass, out of the hem
    a = rngf.uniform(0, 6.28)
    d = Vector((math.cos(a), math.sin(a), 0))
    if d.y < 0.1 and -0.5 < d.x < 0.95:
        continue  # the fighting ground before her stays open
    pts = wander(C + d * 2.6 + Vector((0, 0, G0)), d, rngf.randint(22, 40), 0.35, rngf.uniform(0.25, 1.3), 60 + k)
    thorn(pts, rngf.uniform(0.09, 0.24), 500 + k, shoots=0.3, blooms=0.0)
    if k % 2 == 0:
        bloom_on(pts, 2, 0.4)
for k in range(95):  # the ring wall of briar round the garth
    a = rngf.uniform(-0.55, math.pi + 0.55)
    r = rngf.uniform(15, 21)
    p0 = Vector((r * math.cos(a), r * math.sin(a), 0))
    p0.z = H(p0.x, p0.y) - 0.2
    t = Vector((-math.sin(a), math.cos(a), 0)) * rngf.choice((-1, 1)) * rngf.uniform(3, 7)
    p1 = p0 + t
    p1.z = H(p1.x, p1.y) - 0.2
    top = p0.lerp(p1, 0.5) + Vector((-math.cos(a), -math.sin(a), 0)) * rngf.uniform(0, 2.0) + Vector((0, 0, rngf.uniform(2.5, 6.5)))
    pts = [(1 - u) ** 2 * p0 + 2 * u * (1 - u) * top + u * u * p1 for u in [i / 30 for i in range(31)]]
    pts = [p + 0.4 * Vector((noise.noise(p * 0.5), noise.noise(p * 0.5 + Vector((7, 0, 0))), 0)) for p in pts]
    thorn(pts, rngf.uniform(0.05, 0.17), 700 + k, shoots=0.45, blooms=0.0)
    if k % 3 == 0:
        bloom_on(pts, 1, 0.38)
print("thorn")


# ================================================================ her arms: canes twisted to a wrist, linen sleeves, thorn for fingers
def arm(pts, r, seed):
    line = path(pts, 0.16, seed, 0.08)
    for c in range(5):
        ph = c / 5 * 6.28
        q = [p + Vector((math.cos(ph + i * 0.3), 0.3 * math.sin(ph + i * 0.3), math.sin(ph + i * 0.3))) * r * 0.75 for i, p in enumerate(line)]
        thorn_cable(q, r * 0.62, thorn_every=0.16, blooms=0.0, seed=seed + c)
    end, d = line[-1], (line[-1] - line[-4]).normalized()
    side = d.cross(Vector((0, 0, 1))).normalized()
    for f in range(5):
        s = (f - 2) / 2
        k0 = end + side * s * r * 1.1
        k1 = k0 + (d + side * s * 0.55 + Vector((0, 0, 0.35))).normalized() * 0.55
        k2 = k1 + (d + side * s * 0.3 + Vector((0, 0, -0.25))).normalized() * 0.5
        k3 = k2 + (d + Vector((0, 0, -1.0))).normalized() * 0.5
        bm = bmesh.new()
        bm_tube(bm, [k0, k0.lerp(k1, 0.5), k1, k1.lerp(k2, 0.5), k2, k3], [0.085, 0.065, 0.075, 0.05, 0.06, 0.004], 8, 0)
        link_obj("Finger", finish("Finger", bm, [THORNBARK]))


def sleeve(a, b, drop, seed):
    d = b - a
    rings = [(a, 0.42, 0.42), (a + d * 0.35 + Vector((0, 0, -0.1)), 0.42, 0.45), (a + d * 0.7 + Vector((0, 0, -0.4)), 0.5, 0.6),
             (a + d * 0.86 + Vector((0, 0.05, -drop * 0.6)), 0.55, 0.6), (a + d * 0.9 + Vector((0, 0.05, -drop)), 0.5, 0.55)]
    drape("Sleeve", rings, HABIT, folds=6, depth=0.14, seed=seed, segs=90, hem=0.95)


SR, SL = SH + Vector((1.15, 0.0, 0.1)), SH + Vector((-1.15, 0.1, 0.1))
arm([SR, Vector((2.7, 2.3, 6.1)), Vector((3.5, -0.4, 5.2)), Vector((3.7, -2.4, 5.0))], 0.15, 81)
sleeve(SR, Vector((3.2, 0.9, 5.7)), 2.5, 11)
arm([SL, Vector((-2.6, 3.4, 5.6)), Vector((-3.6, 1.2, 4.6)), Vector((-3.9, -0.6, 3.5))], 0.15, 82)
sleeve(SL, Vector((-3.4, 1.8, 5.0)), 2.3, 12)


# ================================================================ the garth: graves, candles left for a holy trial, the hero
def slab(x, y, rz, w, h, lean, ring=False):
    bm = bmesh.new()
    prof = [(-w / 2, -0.4), (w / 2, -0.4), (w / 2 * 0.94, h * 0.72)] + [(w / 2 * 0.94 * math.cos(t), h * 0.72 + h * 0.28 * math.sin(t)) for t in [i / 8 * math.pi for i in range(1, 8)]] + [(-w / 2 * 0.94, h * 0.72)]
    f = bm.faces.new([bm.verts.new((px, 0, pz)) for px, pz in prof])
    ex = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, verts=[v for v in ex["geom"] if isinstance(v, bmesh.types.BMVert)], vec=(0, 0.16, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = link_obj("Grave", finish("Grave", bm, [SLAB]))
    bv = o.modifiers.new("B", "BEVEL")
    bv.width, bv.segments = 0.03, 3
    for p in o.data.polygons:
        p.use_smooth = False
    o.location = (x, y, H(x, y))
    o.rotation_euler = (lean, lean * 0.7, rz)


for k, (x, y) in enumerate(((-3.4, -8.6), (-7.4, -5.5), (0.2, -11.6), (8.2, -7.6), (9.6, -1.6), (9.6, -11.6), (-4.4, -2.0), (6.4, 0.6), (-11.5, -2.0), (12.5, 1.6), (-13.0, 4.0), (9.8, 6.5))):
    slab(x, y, random.uniform(-0.5, 0.5), random.uniform(0.7, 0.95), random.uniform(1.0, 1.7), random.uniform(-0.22, 0.22))
CANDLES = [(-3.3, -9.3), (8.1, -8.4), (-7.2, -6.2), (9.5, -2.4), (-4.2, -2.7), (6.2, -0.2), (0.4, -12.2), (-11.2, -2.8), (12.2, 0.8)]
for x, y in CANDLES:
    for k in range(random.randint(4, 8)):
        cx, cy = x + random.gauss(0, 0.3), y + random.gauss(0, 0.2)
        h = random.uniform(0.06, 0.24)
        c = prim("cylinder", vertices=10, radius=0.03, depth=h, location=(cx, cy, H(cx, cy) + h / 2))
        c.data.materials.append(WAX)
        f = prim("uv_sphere", segments=8, ring_count=6, radius=0.017, location=(cx, cy, H(cx, cy) + h + 0.05))
        f.scale = (1, 1, 2.6)
        f.data.materials.append(CANDLE)
    li = bpy.data.lights.new("Candles", "POINT")
    li.energy, li.color, li.shadow_soft_size = 16, (1.0, 0.5, 0.2), 0.15
    link_obj("Candles", li).location = (x, y - 0.1, H(x, y) + 0.42)

HERO.z = H(HERO.x, HERO.y)
figure(HERO, math.radians(108), "grey", h=1.8)
# the splinter in the hero's raised hand: the one orange thing that is the hero's own
hand = HERO + Vector((-0.42, 0.42, 1.28))
sp = prim("cone", vertices=5, radius1=0.045, radius2=0.0, depth=0.24, location=hand)
sp.data.materials.append(emissive("Splinter", (1.0, 0.42, 0.1, 1), 40.0))
for nm, p, e_, col, soft in (("Splinter", hand + Vector((-0.1, 0.5, 0.2)), 210, (1.0, 0.48, 0.17), 0.1),
                             ("FlowerHeart", HD + Vector((0.3, -2.2, -0.6)), 260, (0.46, 0.2, 1.0), 0.5),
                             ("FlowerBack", HD + Vector((-0.2, 3.0, 0.3)), 800, (0.45, 0.19, 1.0), 1.0),
                             ("HemGlow", C + Vector((1.2, -3.2, 1.0)), 130, (0.46, 0.2, 1.0), 0.8),
                             ("TowerGlow", TOWER + Vector((2.6, -4.8, 8.0)), 300, (0.46, 0.2, 1.0), 0.8)):
    li = bpy.data.lights.new(nm, "POINT")
    li.energy, li.color, li.shadow_soft_size = e_, col, soft
    link_obj(nm, li).location = p
amb = random.Random(4471)
SPARK = emissive("Spark", (1.0, 0.42, 0.1, 1), 14.0)
embers(hand, 26, 1.6, 0.12)
PETALDUST = emissive("PetalDust", (0.55, 0.3, 1.0, 1), 5.0)
vs, fs = [], []
for k in range(260):  # pollen drifting off her on the wind
    octa(vs, fs, (amb.gauss(0.5, 6), amb.gauss(-1, 6), amb.uniform(0.3, 11)), amb.uniform(0.004, 0.011))
mesh_obj("PollenAir", vs, fs, PETALDUST, smooth_shade=False)
for k in range(46):  # fallen petals, big as shields
    a, r = amb.uniform(0, 6.28), amb.uniform(2.5, 11)
    x, y = C.x + r * math.cos(a), C.y - 3 + r * math.sin(a)
    petal(Vector((x, y, H(x, y) + 0.05)), Matrix.Rotation(amb.uniform(0, 6.28), 3, "Z"), amb.uniform(0.25, 0.7), amb.uniform(0.12, 0.3), 0.15, k)

# ================================================================ rank winter grass
gm = leaf_mat("Grass", [(0.0, (0.045, 0.06, 0.02, 1)), (1.0, (0.2, 0.16, 0.085, 1)), (0.5, (0.09, 0.09, 0.035, 1))], rough=0.75, trans=0.1, spec=0.2)


def clump(name, blades, tall, spread, seed):
    rng = random.Random(seed)
    bm = bmesh.new()
    for _ in range(blades):
        a = rng.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), 0))
        base = d * rng.uniform(0, spread)
        h, lean, w = tall * rng.uniform(0.5, 1.1), rng.uniform(0.2, 0.9), rng.uniform(0.003, 0.006)
        side, prev = Vector((-d.y, d.x, 0)), None
        for i in range(6):
            t = i / 5
            p = base + d * lean * h * t ** 1.8 + Vector((0, 0, h * t * (1 - 0.35 * lean * t)))
            v = (bm.verts.new(p + side * w * (1 - t * 0.95)), bm.verts.new(p - side * w * (1 - t * 0.95)))
            if prev:
                bm.faces.new((prev[0], prev[1], v[1], v[0]))
            prev = v
    return link_obj(name, finish(name, bm, [gm]))


def grass_w(x, y):
    n_ = smooth(-0.35, 0.35, fbm(x, y, 0.3, 21.0))
    path_ = smooth(0.35, 1.3, abs(x - trod(y))) if y < 5 else 1.0
    return (0.25 + 0.75 * n_) * path_ * smooth(2.0, 5.0, math.hypot(x - C.x, y - C.y))


scatter("GrassNear", [clump(f"G{k}", 34, 0.34, 0.12, 200 + k) for k in range(5)], 62000, grass_w, -18, 18, -22, 22)
scatter("GrassTall", [clump(f"T{k}", 40, 0.72, 0.16, 220 + k) for k in range(4)], 5200, lambda x, y: grass_w(x, y) * smooth(-0.1, 0.4, fbm(x, y, 0.22, 60.0)), -30, 30, -22, 34)
print("grass")


# ================================================================ the Long Dusk sky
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
skymix.inputs["B"].default_value = (0.5, 0.6, 0.85, 1)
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
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "0.13"))


# ================================================================ air: mist on the grass, haze that carries the violet
box = prim("cube", size=1, location=(0, 20, 12))
box.scale = (200, 200, 30)
fm, fn, fl = mat("Mist")
fn.remove(fn["Principled BSDF"])
fv = fn.new("ShaderNodeVolumePrincipled")
fv.inputs["Color"].default_value = (0.78, 0.78, 0.86, 1)
fv.inputs["Anisotropy"].default_value = 0.3
ge = fn.new("ShaderNodeNewGeometry")
fs_ = fn.new("ShaderNodeSeparateXYZ")
fl.new(ge.outputs["Position"], fs_.inputs[0])
fz = node(fn, "ShaderNodeMapRange", **{"From Min": 0.0, "From Max": 3.0, "To Min": 0.02, "To Max": 0.005})
fl.new(fs_.outputs["Z"], fz.inputs[0])
fl.new(fz.outputs[0], fv.inputs["Density"])
fl.new(fv.outputs[0], fn["Material Output"].inputs["Volume"])
box.data.materials.append(fm)
box.visible_shadow = False
sun = bpy.data.lights.new("LastLight", "SUN")
sun.energy, sun.angle, sun.color = 1.0, math.radians(8), (0.8, 0.82, 0.95)
link_obj("LastLight", sun).rotation_euler = Vector((-0.8, 0.35, 0.42)).to_track_quat("Z", "Y").to_euler()

# ================================================================ camera: a standalone eye-level illustration, never the game camera
cam = bpy.data.cameras.new("Cam")
co = link_obj("Cam", cam)
sc.camera = co
cam.sensor_width, cam.lens, cam.shift_y = 36, 23, 0.1
co.location = (5.6, -17.4, H(5.6, -17.4) + 1.9)
co.rotation_euler = (Vector((-1.2, 6.0, 4.2)) - co.location).to_track_quat("-Z", "Y").to_euler()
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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.85"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
