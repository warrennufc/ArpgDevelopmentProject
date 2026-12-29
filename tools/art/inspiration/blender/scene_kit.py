"""Shared Blender helpers for inspiration scenes (timber, rope, cloth, barrels, crates, sacks, grass).
Load it as a module from a scene script after resetting the scene, giving it sc, COL, CACHE and H(x, y) first:
    spec = importlib.util.spec_from_file_location("scene_kit", KIT)
    kit = importlib.util.module_from_spec(spec)
    kit.__dict__.update(sc=sc, COL=COL, CACHE=CACHE, H=H)
    spec.loader.exec_module(kit)
then copy its public names into the scene's globals, and set kit.GRASS before calling grass_clump. Materials OAK, TARRED, DRIFT, PINE, IRON, RUST, ROPE, TARROPE, SACKCLOTH
are created on load.
"""
import json, math, os, random
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, noise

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


