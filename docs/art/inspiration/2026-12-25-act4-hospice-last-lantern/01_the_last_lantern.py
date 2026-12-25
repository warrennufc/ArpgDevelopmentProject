"""The Hospice of the Last Lantern (Act 4's town): pilgrims camped in the court of the ruined hospital inside
the rath's broken gate, round a stone lantern of the dead whose light never went out. Standalone concept art,
photoreal Blender/Cycles. Not a game view. Positions follow the level plan (metres, x east, y north).

Run (Blender as a Python module, `pip install bpy`):
  CAM=court python 01_the_last_lantern.py -- out.png 24
  python ash_post.py out.png 01_the_last_lantern.jpg 0.6 1.1
Env: CAM=court|gate, PCT=50 for half-size tests, NORENDER=1 to build only.
Self-contained: no exec, no pickle, no cache files. The stone, sett and slate patterns are drawn in numpy here.
"""
import math
import os
import random
import sys

import bpy  # noqa: I001  (bpy must load before bmesh)
import bmesh
import numpy as np
from mathutils import Matrix, Vector, noise

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/hos.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
CAM = os.environ.get("CAM", "court")
random.seed(4207)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection
LANTERN = Vector((81.0, 66.0, 0.0))


def nz(x, y, s, o=0.0):
    return noise.noise(Vector((x * s + o, y * s - o * 0.7, o * 0.3)))


def fbm(x, y, s, o=0.0, octaves=4):
    t, a, f = 0.0, 1.0, 1.0
    for _ in range(octaves):
        t += a * nz(x * f, y * f, s, o + f * 3.1)
        a *= 0.5
        f *= 2.03
    return t


def G(x, y):
    """Trodden court ground: gentle rises, a slight fall to the south."""
    return 0.12 * fbm(x, y, 0.11, 2.0) + 0.02 * fbm(x, y, 0.8, 5.0) + 0.012 * (y - 60)


def mat(name):
    m = bpy.data.materials.new(name)
    return m, m.node_tree.nodes, m.node_tree.links


def node(n, kind, **inputs):
    x = n.new(kind)
    for k, v in inputs.items():
        x.inputs[k].default_value = v
    return x


def sock(nd, name, out=False):
    """The enabled socket called name (Mix nodes have hidden float/vector twins with the same name)."""
    for s in (nd.outputs if out else nd.inputs):
        if s.name == name and s.enabled:
            return s
    raise KeyError(name)


def mixc(n, l, fac, a, b, blend="MIX"):
    m = n.new("ShaderNodeMix")
    m.data_type = "RGBA"
    m.blend_type = blend
    if isinstance(fac, (int, float)):
        m.inputs["Factor"].default_value = fac
    else:
        l.new(fac, m.inputs["Factor"])
    for nm, v in (("A", a), ("B", b)):
        if isinstance(v, tuple):
            sock(m, nm).default_value = v
        else:
            l.new(v, sock(m, nm))
    return sock(m, "Result", True)


def mrange(n, l, src, f0, f1, t0=0.0, t1=1.0, clamp=True):
    r = node(n, "ShaderNodeMapRange", **{"From Min": f0, "From Max": f1, "To Min": t0, "To Max": t1})
    r.clamp = clamp
    l.new(src, r.inputs[0])
    return r.outputs[0]


def math_(n, l, op, a, b=None, c=None):
    m = n.new("ShaderNodeMath")
    m.operation = op
    for k, v in enumerate((a, b, c)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            m.inputs[k].default_value = v
        else:
            l.new(v, m.inputs[k])
    return m.outputs[0]


def obj(name, data, material=None):
    o = bpy.data.objects.new(name, data)
    COL.objects.link(o)
    if material is not None and hasattr(data, "materials") and len(data.materials) == 0:
        data.materials.append(material)
    return o


def from_bm(name, bm, material=None, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    if material is not None:
        me.materials.append(material)
    return obj(name, me)


def inst(name, data, loc, rot=(0, 0, 0), scale=1.0):
    o = obj(name, data)
    o.location = loc
    o.rotation_euler = rot
    o.scale = (scale, scale, scale) if isinstance(scale, (int, float)) else scale
    return o


def add_box(bm, c, s, M=None, bevel=0.0):
    """Box centred at c with full size s, optionally transformed by matrix M (applied after)."""
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    bmesh.ops.scale(bm, vec=Vector(s), verts=vs)
    bmesh.ops.translate(bm, vec=Vector(c), verts=vs)
    if M is not None:
        bmesh.ops.transform(bm, matrix=M, verts=vs)
    if bevel > 0:
        es = list({e for v in vs for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, affect="EDGES", profile=0.5)
    return vs


def jitter(bm, vs, amt, seed):
    rnd = random.Random(seed)
    for v in vs:
        if v.is_valid:
            v.co += Vector((rnd.uniform(-amt, amt), rnd.uniform(-amt, amt), rnd.uniform(-amt, amt)))


def lathe(name, prof, segs=20, material=None, cap=True):
    """Revolve a list of (r, z) points round Z."""
    bm = bmesh.new()
    rings = []
    for r, z in prof:
        ring = [bm.verts.new((r * math.cos(2 * math.pi * k / segs), r * math.sin(2 * math.pi * k / segs), z)) for k in range(segs)]
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    if cap and prof[0][0] > 0:
        bm.faces.new(list(reversed(rings[0])))
    if cap and prof[-1][0] > 0:
        bm.faces.new(rings[-1])
    return from_bm(name, bm, material, smooth=True)


def frame(p0, udir, n):
    """Local frame for a facade: u along it, w out of it (towards the street), z up."""
    return Matrix(((udir.x, n.x, 0, p0.x), (udir.y, n.y, 0, p0.y), (0, 0, 1, p0.z), (0, 0, 0, 1)))


def stone_hull(bm, c, r, seed, flat=0.6, M=None):
    """A rough convex rubble stone: hull of jittered points on a squashed sphere."""
    rnd = random.Random(seed)
    pts = []
    for k in range(14):
        a, b = rnd.uniform(0, 2 * math.pi), math.acos(rnd.uniform(-1, 1))
        rr = r * rnd.uniform(0.65, 1.0)
        pts.append(Vector((rr * math.sin(b) * math.cos(a) * rnd.uniform(0.8, 1.3), rr * math.sin(b) * math.sin(a), rr * math.cos(b) * flat)))
    vs = [bm.verts.new(c + p) for p in pts]
    try:
        h = bmesh.ops.convex_hull(bm, input=vs)
        for v in h.get("geom_interior", []) + h.get("geom_unused", []):
            if isinstance(v, bmesh.types.BMVert) and v.is_valid:
                bm.verts.remove(v)
    except Exception:
        pass
    if M is not None:
        bmesh.ops.transform(bm, matrix=M, verts=[v for v in vs if v.is_valid])



def simple_mat(name, color, rough=0.7, metal=0.0, bump=0.3, bscale=40.0, var=0.4, sheen=0.0):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    tx = node(n, "ShaderNodeTexNoise", Scale=bscale, Detail=8.0)
    l.new(geo.outputs["Position"], tx.inputs["Vector"])
    big = node(n, "ShaderNodeTexNoise", Scale=bscale * 0.08, Detail=4.0)
    l.new(geo.outputs["Position"], big.inputs["Vector"])
    oi = n.new("ShaderNodeObjectInfo")
    vr = mrange(n, l, oi.outputs["Random"], 0.0, 1.0, 1.0 - var * 0.6, 1.0 + var * 0.4)
    c2 = mixc(n, l, var, color, sock(big, "Color", True), "MULTIPLY")
    c3 = n.new("ShaderNodeMix")
    c3.data_type = "RGBA"
    c3.blend_type = "MULTIPLY"
    c3.inputs["Factor"].default_value = 1.0
    l.new(c2, sock(c3, "A"))
    cc = n.new("ShaderNodeCombineColor")
    for k in range(3):
        l.new(vr, cc.inputs[k])
    l.new(cc.outputs[0], sock(c3, "B"))
    l.new(sock(c3, "Result", True), b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Sheen Weight"].default_value = sheen
    if bump:
        bp = node(n, "ShaderNodeBump", Strength=bump, Distance=0.02)
        l.new(tx.outputs["Fac"], bp.inputs["Height"])
        l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def wood_mat(name, dark, light, char=0.0):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    tc = n.new("ShaderNodeTexCoord")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 14.0)
    l.new(tc.outputs["Object"], mp.inputs[0])
    wv = node(n, "ShaderNodeTexWave", Scale=3.0, Distortion=6.0, Detail=6.0)
    wv.wave_type = "RINGS"
    l.new(mp.outputs[0], wv.inputs["Vector"])
    nz_ = node(n, "ShaderNodeTexNoise", Scale=30.0, Detail=8.0)
    l.new(tc.outputs["Object"], nz_.inputs["Vector"])
    f = math_(n, l, "MULTIPLY_ADD", wv.outputs["Fac"], 0.5, math_(n, l, "MULTIPLY", nz_.outputs["Fac"], 0.5))
    col = mixc(n, l, f, dark, light)
    if char:
        cn = node(n, "ShaderNodeTexNoise", Scale=3.0, Detail=6.0)
        l.new(tc.outputs["Generated"], cn.inputs["Vector"])
        col = mixc(n, l, mrange(n, l, cn.outputs["Fac"], 0.5 - char * 0.3, 0.6 - char * 0.3), col, (0.01, 0.009, 0.008, 1))
    l.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.85
    bp = node(n, "ShaderNodeBump", Strength=0.6, Distance=0.01)
    l.new(f, bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def emit_mat(name, color, strength):
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    e = n.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = color
    e.inputs["Strength"].default_value = strength
    l.new(e.outputs[0], n["Material Output"].inputs["Surface"])
    return m


def glass_mat(name, tint):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = tint
    b.inputs["Roughness"].default_value = 0.08
    b.inputs["Transmission Weight"].default_value = 1.0
    return m


def cloth_mat(name, color, dirt=0.6):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    wv = node(n, "ShaderNodeTexWave", Scale=420.0, Distortion=0.4, Detail=1.0)
    l.new(geo.outputs["Position"], wv.inputs["Vector"])
    dn = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=6.0)
    l.new(geo.outputs["Position"], dn.inputs["Vector"])
    col = mixc(n, l, mrange(n, l, dn.outputs["Fac"], 0.4, 0.7, 0.0, dirt), color, (color[0] * 0.3, color[1] * 0.3, color[2] * 0.28, 1))
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.93
    b.inputs["Sheen Weight"].default_value = 0.35
    bp = node(n, "ShaderNodeBump", Strength=0.25, Distance=0.004)
    l.new(wv.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m



# ================================================================ architecture
def opening_inside(op, u, v):
    u0, u1, v0, v1, kind = op[:5]
    if u <= u0 or u >= u1 or v <= v0:
        return False
    hw, cu = (u1 - u0) / 2, (u0 + u1) / 2
    if kind == "rect":
        return v < v1
    rise = hw if kind == "round" else hw * 1.25
    spring = v1 - rise
    if v < spring:
        return True
    h = (v - spring) / rise
    if h >= 1:
        return False
    if kind == "round":
        w = hw * math.sqrt(max(0.0, 1 - h * h))
    else:  # two-centred pointed arch
        w = hw * (math.sqrt(max(0.0, 1 - h * h * 0.9)) - 0.32 * h)
    return abs(u - cu) < w


def facade(name, M, W, top_fn, openings, thick, material, vbase=-1.2, step=0.15, disp=0.025, seed=0):
    """A wall in local frame M (u along, w out, v up from the house floor) with openings cut on a fine grid,
    a ruined or gabled top from top_fn(u), solidified to thickness."""
    bm = bmesh.new()
    nu = max(2, int(round(W / step)))
    vmax = max(top_fn(W * k / 40.0) for k in range(41))
    nv = max(2, int(math.ceil((vmax - vbase) / step)) + 1)
    grid = []
    for i in range(nu + 1):
        u = W * i / nu
        vt = top_fn(u)
        col = []
        for j in range(nv + 1):
            v = min(vbase + j * (vmax - vbase) / nv, vt)
            w = disp * noise.noise(Vector((u * 1.3 + seed, v * 1.3, seed * 0.37))) - 0.01 * max(0.0, 2.0 - v) * 0
            col.append(bm.verts.new(M @ Vector((u, w, v))))
        grid.append(col)
    uvs = {}
    for i in range(nu + 1):
        for j in range(nv + 1):
            uvs[(i, j)] = (W * i / nu, min(vbase + j * (vmax - vbase) / nv, top_fn(W * i / nu)))
    border = {}
    for i in range(nu):
        for j in range(nv):
            uc = W * (i + 0.5) / nu
            vc = vbase + (j + 0.5) * (vmax - vbase) / nv
            for op in openings:
                if opening_inside(op, uc, vc):
                    for key in ((i, j), (i + 1, j), (i, j + 1), (i + 1, j + 1)):
                        border[key] = op
    Minv = M.inverted()
    for (i, j), op in border.items():
        u, v = uvs[(i, j)]
        u0, u1, v0, v1, kind = op[:5]
        cu = (u0 + u1) / 2
        rise = 0.0 if kind == "rect" else ((u1 - u0) / 2 if kind == "round" else (u1 - u0) / 2 * 1.25)
        cv = min(v1 - rise, (v0 + v1) / 2) if kind != "rect" else (v0 + v1) / 2
        du_, dv_ = u - cu, v - cv
        L_ = math.hypot(du_, dv_)
        if L_ < 1e-6:
            continue
        du_, dv_ = du_ / L_, dv_ / L_
        lo, hi = 0.0, L_ + 0.5  # distance along the ray from the centre: inside at lo, outside at hi
        if opening_inside(op, cu + du_ * hi, cv + dv_ * hi):
            continue
        for _ in range(22):
            mid = (lo + hi) / 2
            if opening_inside(op, cu + du_ * mid, cv + dv_ * mid):
                lo = mid
            else:
                hi = mid
        nu_, nv_ = cu + du_ * hi, cv + dv_ * hi
        if abs(nu_ - u) > 0.2 or abs(nv_ - v) > 0.2:
            continue
        lc = Minv @ grid[i][j].co
        grid[i][j].co = M @ Vector((nu_, lc.y, nv_))
    for i in range(nu):
        for j in range(nv):
            a, b, c, d = grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]
            if (c.co - b.co).length < 1e-4 and (d.co - a.co).length < 1e-4:
                continue
            uc = W * (i + 0.5) / nu
            vc = vbase + (j + 0.5) * (vmax - vbase) / nv
            if any(opening_inside(op, uc, vc) for op in openings):
                continue
            try:
                bm.faces.new((a, b, c, d))
            except ValueError:
                pass
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    o = from_bm(name, bm, material)
    mod = o.modifiers.new("Solid", "SOLIDIFY")
    mod.thickness = thick
    mod.offset = 1.0
    mod.use_even_offset = True
    return o


def surrounds(bm, M, openings, thick, seed=0):
    """Dressed stone round each opening: jambs in long and short blocks, lintels or voussoirs, sills,
    hood mouldings with label stops, mullions."""
    rnd = random.Random(seed)
    for op in openings:
        u0, u1, v0, v1, kind = op[:5]
        role = op[5] if len(op) > 5 else "window"
        hw, cu = (u1 - u0) / 2, (u0 + u1) / 2
        depth = thick + 0.06
        wc = -thick / 2 + 0.03
        rise = 0.0 if kind == "rect" else (hw if kind == "round" else hw * 1.25)
        spring = v1 - rise
        v = v0
        k = 0
        while v < spring - 0.05:
            hgt = min(rnd.uniform(0.3, 0.42), spring - v)
            wid = 0.34 if k % 2 == 0 else 0.22
            for side in (-1, 1):
                x = cu + side * (hw + wid / 2)
                add_box(bm, (x, wc, v + hgt / 2), (wid, depth, hgt - 0.012), M, bevel=0.012)
            v += hgt
            k += 1
        if kind == "rect":
            add_box(bm, (cu, wc, v1 + 0.14), (u1 - u0 + 0.5, depth, 0.28), M, bevel=0.012)
            if role == "window":
                add_box(bm, (cu, wc + 0.04, v0 - 0.06), (u1 - u0 + 0.3, depth + 0.08, 0.12), M, bevel=0.01)
                add_box(bm, (cu, 0.07, v1 + 0.34), (u1 - u0 + 0.62, 0.16, 0.12), M, bevel=0.015)
                for side in (-1, 1):
                    add_box(bm, (cu + side * (hw + 0.25), 0.07, v1 + 0.2), (0.12, 0.16, 0.3), M, bevel=0.015)
                if u1 - u0 > 0.75:
                    add_box(bm, (cu, wc + 0.02, (v0 + v1) / 2), (0.13, thick * 0.6, v1 - v0), M, bevel=0.015)
                    if v1 - v0 > 1.3:
                        add_box(bm, (cu, wc + 0.02, v0 + (v1 - v0) * 0.62), (u1 - u0, thick * 0.6, 0.12), M, bevel=0.015)
        else:
            nvs = max(5, int((hw * 3.3) / 0.3))
            for s in range(nvs):
                t0, t1 = s / nvs, (s + 1) / nvs
                pts = []
                for t in (t0, t1):
                    ang = math.pi * t
                    if kind == "round":
                        pu, pv = cu - hw * math.cos(ang), spring + hw * math.sin(ang)
                    else:
                        side = -1 if t < 0.5 else 1
                        h = (1 - abs(1 - 2 * t))
                        w = hw * (math.sqrt(max(0.0, 1 - h * h * 0.9)) - 0.32 * h)
                        pu, pv = cu + side * w, spring + rise * h
                    pts.append(Vector((pu, pv)))
                mid = (pts[0] + pts[1]) / 2
                tan = (pts[1] - pts[0])
                if tan.length < 1e-4:
                    continue
                ang = math.atan2(tan.y, tan.x)
                rad = Vector((-tan.y, tan.x)).normalized()
                if rad.dot(mid - Vector((cu, spring))) < 0:
                    rad = -rad
                c = mid + rad * 0.17
                R = Matrix.Translation((c.x, wc, c.y)) @ Matrix.Rotation(-ang, 4, "Y")
                add_box(bm, (0, 0, 0), (tan.length + 0.005, depth, 0.32), M @ R, bevel=0.01)
            if role == "door" and rnd.random() < 0.6:
                add_box(bm, (cu, 0.08, v1 + 0.42), (u1 - u0 + 0.8, 0.16, 0.12), M, bevel=0.015)


def quoins(bm, M, u, v0, v1, thick, sign, seed):
    rnd = random.Random(seed)
    v, k = v0, 0
    while v < v1 - 0.1:
        h = min(rnd.uniform(0.3, 0.4), v1 - v)
        L = 0.62 if k % 2 == 0 else 0.38
        add_box(bm, (u + sign * (L / 2 - 0.02), -thick / 2 + 0.02, v + h / 2), (L, thick + 0.08, h - 0.015), M, bevel=0.015)
        v += h
        k += 1


def roof_plane(name, a, b, c, d, material, holes=None, res=0.25, sag=0.0, seed=0):
    """Quad roof a-b (eaves) to d-c (ridge). holes(s, t) -> True removes a cell (burned through)."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    L_e = (b - a).length
    L_s = (d - a).length
    ns, nt = max(2, int(L_e / res)), max(2, int(L_s / res))
    vs = []
    for i in range(ns + 1):
        row = []
        for j in range(nt + 1):
            s, t = i / ns, j / nt
            p = a.lerp(b, s).lerp(d.lerp(c, s), t)
            p.z -= sag * math.sin(math.pi * s) * math.sin(math.pi * t)
            p.z += 0.02 * noise.noise(Vector((s * 6 + seed, t * 6, seed)))
            row.append(bm.verts.new(p))
        vs.append(row)
    for i in range(ns):
        for j in range(nt):
            s, t = (i + 0.5) / ns, (j + 0.5) / nt
            if holes and holes(s, t):
                continue
            f = bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
            for lp, (ii, jj) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (ii / ns * L_e, jj / nt * L_s)
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    o = from_bm(name, bm, material)
    mod = o.modifiers.new("Solid", "SOLIDIFY")
    mod.thickness = 0.05
    return o


def beam(bm, p0, p1, w, h, M=None, bevel=0.01):
    d = p1 - p0
    L = d.length
    if L < 1e-4:
        return
    q = d.to_track_quat("X", "Z")
    R = Matrix.Translation((p0 + p1) / 2) @ q.to_matrix().to_4x4()
    add_box(bm, (0, 0, 0), (L, w, h), (M @ R) if M is not None else R, bevel=bevel)



def uv_blob(bm, c, s, seed, rough=0.12, segs=10, rings=7, M=None):
    r = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    vs = r["verts"]
    for v in vs:
        d = noise.noise(v.co * 1.7 + Vector((seed, seed * 0.3, 0)))
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2])) * (1 + rough * d) + Vector(c)
    if M is not None:
        bmesh.ops.transform(bm, matrix=M, verts=vs)
    return vs


def base_mesh(name, build, material, smooth=True):
    bm = bmesh.new()
    build(bm)
    o = from_bm(name, bm, material, smooth=smooth)
    o.location = (0, 0, -500)
    return o.data


def cloth_sheet(name, corners, res, material, sag=0.12, tear=0.0, seed=0, hang=0.0):
    """A sheet between four corners (a, b front; d, c back), sagging, optionally torn and with a hanging front valance."""
    a, b, c, d = corners
    bm = bmesh.new()
    nx, ny = max(2, int((b - a).length / res)), max(2, int((d - a).length / res))
    nh = int(hang / res) if hang else 0
    vs = []
    for i in range(nx + 1):
        row = []
        s = i / nx
        for j in range(-nh, ny + 1):
            if j >= 0:
                t = j / ny
                p = a.lerp(b, s).lerp(d.lerp(c, s), t)
                p.z -= sag * math.sin(math.pi * s) * (0.4 + 0.6 * math.sin(math.pi * t))
            else:
                p = a.lerp(b, s) + Vector((0, 0, j * res))
                p += (a - d).normalized() * 0.02 * -j
            p += Vector((0, 0, 0.03 * noise.noise(Vector((s * 5 + seed, j * 0.3, seed)))))
            row.append(bm.verts.new(p))
        vs.append(row)
    for i in range(nx):
        for j in range(len(vs[0]) - 1):
            edge_ = min(j, len(vs[0]) - 2 - j)
            if tear and edge_ < 3 and noise.noise(Vector((i * 0.45 + seed, j * 0.6, 0.5))) > 0.55 - tear * (3 - edge_):
                continue
            bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    o = from_bm(name, bm, material, smooth=True)
    o.modifiers.new("S", "SOLIDIFY").thickness = 0.008
    return o


def fire_volume(name, loc, size, strength=14.0, smoke=0.0):
    """A volumetric flame (no cone meshes): noisy emission in a tapering envelope, blackbody colour."""
    bm = bmesh.new()
    add_box(bm, (0, 0, 0), (2.0, 2.0, 2.0))  # unit box: the shader works in -1..1
    o = from_bm(name, bm)
    o.location, o.scale = loc + Vector((0, 0, size * 0.9)), (size * 0.6, size * 0.6, size)
    m, n, l = mat(name + "Mat")
    n.remove(n["Principled BSDF"])
    vp = n.new("ShaderNodeVolumePrincipled")
    tc = n.new("ShaderNodeTexCoord")
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sp.inputs[0])
    zt = mrange(n, l, sp.outputs["Z"], -1.0, 1.0)  # 0 at the base, 1 at the top
    cxy = n.new("ShaderNodeCombineXYZ")
    l.new(sp.outputs["X"], cxy.inputs["X"])
    l.new(sp.outputs["Y"], cxy.inputs["Y"])
    rad = n.new("ShaderNodeVectorMath")
    rad.operation = "LENGTH"
    l.new(cxy.outputs[0], rad.inputs[0])
    width = math_(n, l, "SUBTRACT", 1.0, math_(n, l, "MULTIPLY", zt, 0.85))
    env = mrange(n, l, math_(n, l, "DIVIDE", rad.outputs["Value"], width), 1.0, 0.1)
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.6, 2.6, 1.3)
    mp.inputs["Location"].default_value = (random.uniform(0, 9), 0, 0)
    l.new(tc.outputs["Object"], mp.inputs[0])
    nz_ = node(n, "ShaderNodeTexNoise", Scale=2.2, Detail=6.0, Roughness=0.6, Distortion=0.6)
    l.new(mp.outputs[0], nz_.inputs["Vector"])
    f = math_(n, l, "MULTIPLY", env, math_(n, l, "MULTIPLY", nz_.outputs["Fac"], 1.9))
    f = mrange(n, l, f, 0.42, 0.9)
    f = math_(n, l, "POWER", f, 1.6)
    l.new(math_(n, l, "MULTIPLY", f, strength), vp.inputs["Blackbody Intensity"])
    vp.inputs["Temperature"].default_value = 1750.0
    if smoke:
        sd = math_(n, l, "MULTIPLY", mrange(n, l, zt, 0.4, 1.0, 0.0, smoke), env)
        l.new(sd, vp.inputs["Density"])
        vp.inputs["Color"].default_value = (0.05, 0.045, 0.04, 1)
    else:
        vp.inputs["Density"].default_value = 0.0
    l.new(vp.outputs[0], n["Material Output"].inputs["Volume"])
    o.data.materials.append(m)
    o.visible_shadow = False
    lt = bpy.data.lights.new(name + "Light", "POINT")
    lt.energy = 900 * size * size * (strength / 14.0)
    lt.color = (1.0, 0.46, 0.16)
    lt.shadow_soft_size = size * 0.4
    lo = obj(name + "Light", lt)
    lo.location = loc + Vector((0, 0, size * 0.6))
    return o


def smoke_column(x, y, z, r, hgt, density, lean=(0.25, 0.1), name="Smoke", glow=0.0, spread=1.8):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=r, radius2=r * spread, depth=hgt)
    o = from_bm(name, bm)
    o.location = (x + lean[0] * hgt * 0.5, y + lean[1] * hgt * 0.5, z + hgt / 2)
    o.rotation_euler = (-math.atan(lean[1]), math.atan(lean[0]), 0)
    m, n, l = mat(name + "Mat")
    n.remove(n["Principled BSDF"])
    vp = n.new("ShaderNodeVolumePrincipled")
    vp.inputs["Color"].default_value = (0.07, 0.065, 0.06, 1)
    tc = n.new("ShaderNodeTexCoord")
    tx = node(n, "ShaderNodeTexNoise", Scale=1.1, Detail=8.0, Roughness=0.62, Distortion=0.9)
    l.new(tc.outputs["Object"], tx.inputs["Vector"])
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(tc.outputs["Object"], sp.inputs[0])
    cxy = n.new("ShaderNodeCombineXYZ")
    l.new(sp.outputs["X"], cxy.inputs["X"])
    l.new(sp.outputs["Y"], cxy.inputs["Y"])
    rad = n.new("ShaderNodeVectorMath")
    rad.operation = "LENGTH"
    l.new(cxy.outputs[0], rad.inputs[0])
    wob = math_(n, l, "MULTIPLY_ADD", tx.outputs["Fac"], 1.6, rad.outputs["Value"])
    edge = mrange(n, l, wob, 1.7, 0.9)
    d = math_(n, l, "MULTIPLY", edge, mrange(n, l, tx.outputs["Fac"], 0.47, 0.75, 0.0, density))
    l.new(d, vp.inputs["Density"])
    if glow:  # underlit by the fire: strong orange-red at the base, fading up the column
        vp.inputs["Emission Color"].default_value = (1.0, 0.3, 0.08, 1)
        low = math_(n, l, "POWER", mrange(n, l, sp.outputs["Z"], -1.0, -0.55, 1.0, 0.0), 2.0)
        l.new(math_(n, l, "MULTIPLY", math_(n, l, "MULTIPLY", low, d), glow), vp.inputs["Emission Strength"])
    l.new(vp.outputs[0], n["Material Output"].inputs["Volume"])
    o.data.materials.append(m)
    o.visible_shadow = False
    return o


# ================================================================ drawn stone patterns (numpy, tileable)
def lay_stones(px, size, course, width, seed, joint=0.018, round_=0.05, wander=0.02, split=0.35):
    """Coursed stone on a size x size metre tile: returns (height 0..1, stone id 0..1, second id 0..1).
    Courses and stones are all of uneven size and tall ones split into thin beds, so no brick grid shows."""
    rng = np.random.default_rng(seed)
    yy, xx = np.meshgrid(np.arange(px) * size / px, np.arange(px) * size / px, indexing="ij")
    wob = sum(np.sin(2 * np.pi * (a * xx + b * yy) / size + c) / (1 + abs(a) + abs(b))
              for a, b, c in rng.integers(-5, 6, (14, 3)) + rng.uniform(0, 1, (14, 3)) * [0, 0, 6])
    fine = sum(np.sin(2 * np.pi * (a * xx + b * yy) / size + c) / 14
               for a, b, c in rng.integers(-34, 35, (14, 3)) + rng.uniform(0, 1, (14, 3)) * [0, 0, 6])
    x = (xx + wob * wander + fine * 0.012) % size
    y = (yy + np.roll(wob, px // 3, 1) * wander + np.roll(fine, px // 5, 0) * 0.012) % size
    H, A, B = (np.zeros((px, px), np.float32) for _ in range(3))
    rows = np.cumsum(rng.uniform(*course, 400))
    rows = rows[rows < size - course[0] * 0.6]
    rows = np.concatenate([[0], rows, [size]])
    for y0, y1 in zip(rows, rows[1:]):
        cols = np.cumsum(rng.uniform(*width, 400))
        cols = cols[cols < size - width[0] * 0.6]
        cols = np.concatenate([[0], cols, [size]])
        off = rng.uniform(0, size)
        band = (y >= y0) & (y < y1)
        ys, xs = y[band], (x[band] + off) % size
        h, a, b = np.zeros(ys.shape), np.zeros(ys.shape), np.zeros(ys.shape)
        k = np.clip(np.searchsorted(cols, xs, side="right") - 1, 0, len(cols) - 2)
        lo, hi = cols[k], cols[k + 1]
        n_ = len(cols) - 1
        cut = np.where(rng.random(n_) < split, y0 + (y1 - y0) * rng.uniform(0.35, 0.65, n_), y1)[k]
        upper = ys >= cut
        ylo, yhi = np.where(upper, cut, y0), np.where(upper, y1, cut)
        ids, ids2 = rng.random((n_, 2)), rng.random((n_, 2))
        a, b = ids[k, upper.astype(int)], ids2[k, upper.astype(int)]
        qx = np.abs(xs - (lo + hi) / 2) - (hi - lo) / 2 + round_
        qy = np.abs(ys - (ylo + yhi) / 2) - (yhi - ylo) / 2 + round_
        dist = -(np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - round_)
        h = np.clip((dist - joint * 0.5) / joint, 0, 1)
        tilt = (a - 0.5) * (xs - lo) / (hi - lo) * 0.35 + (b - 0.5) * (ys - ylo) / (yhi - ylo + 1e-6) * 0.35
        H[band], A[band], B[band] = h * (0.62 + 0.24 * b + tilt), a, b
    return H, A, B


def image(name, rgb, colour=True):
    px = rgb.shape[0]
    im = bpy.data.images.new(name, px, px, alpha=False, float_buffer=not colour)
    im.colorspace_settings.name = "sRGB" if colour else "Non-Color"
    out = np.ones((px, px, 4), np.float32)
    out[..., :3] = rgb if rgb.ndim == 3 else rgb[..., None]
    im.pixels.foreach_set(out.ravel())
    im.pack()
    return im


def grain(px, seed, cells):
    """Tileable value noise, a few octaves."""
    rng = np.random.default_rng(seed)
    t = np.zeros((px, px), np.float32)
    amp = 0.5
    for c in cells:
        g = rng.random((c, c)).astype(np.float32)
        u = np.arange(px) * c / px
        i = u.astype(int)
        f = u - i
        f = f * f * (3 - 2 * f)
        r = g[i][:, i] * (1 - f)[None, :] + g[i][:, (i + 1) % c] * f[None, :]
        s = g[(i + 1) % c][:, i] * (1 - f)[None, :] + g[(i + 1) % c][:, (i + 1) % c] * f[None, :]
        t += amp * (r * (1 - f)[:, None] + s * f[:, None])
        amp *= 0.55
    return (t - t.min()) / (t.max() - t.min())


def drawn_mat(name, size, stones, cols, mortar, lime=0.0, bump=0.03, rough=0.88, wet=0.0, soot=0.4):
    """Stone from the drawn pattern, box-projected in world metres; lime wash left in patches; soot and damp."""
    H, A, B = stones
    px = H.shape[0]
    g = grain(px, 5, (24, 60, 150, 400))
    c = np.zeros((px, px, 3), np.float32)
    pick = np.searchsorted(np.cumsum([w for _, w in cols]), A * 0.999)
    for k, (rgb, _) in enumerate(cols):
        c[pick == k] = rgb
    c *= ((0.7 + 0.6 * B) * (0.72 + 0.56 * g))[..., None]
    face = np.clip(H * 2.2, 0, 1)[..., None]
    c = np.array(mortar, np.float32) * (0.6 + 0.7 * g)[..., None] * (1 - face) + c * face
    h = np.clip(H * 0.8 + 0.2 * g * np.clip(H * 3, 0.25, 1), 0, 1)
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1 / size,) * 3
    l.new(geo.outputs["Position"], mp.inputs[0])
    ims = []
    for nm, arr, isc in (("C", np.clip(c, 0, 1) ** (1 / 2.2), True), ("H", h, False)):
        t = n.new("ShaderNodeTexImage")
        t.image = image(name + nm, arr, isc)
        t.projection, t.projection_blend = "BOX", 0.15
        l.new(mp.outputs[0], t.inputs[0])
        ims.append(t.outputs["Color"])
    big = node(n, "ShaderNodeTexNoise", Scale=0.35, Detail=7.0, Roughness=0.62)
    l.new(geo.outputs["Position"], big.inputs["Vector"])
    col, hgt = ims[0], ims[1]
    if lime:
        fl = node(n, "ShaderNodeTexNoise", Scale=1.1, Detail=9.0, Roughness=0.68)
        l.new(geo.outputs["Position"], fl.inputs["Vector"])
        k = mrange(n, l, fl.outputs["Fac"], 0.62 - lime * 0.3, 0.66 - lime * 0.3)
        k = math_(n, l, "MULTIPLY", k, 0.88)
        wash = mixc(n, l, fl.outputs["Fac"], (0.2, 0.185, 0.15, 1), (0.42, 0.39, 0.32, 1))
        col = mixc(n, l, k, col, wash)
        flat = n.new("ShaderNodeMix")
        flat.data_type = "FLOAT"
        l.new(k, flat.inputs[0])
        l.new(hgt, flat.inputs[2])
        flat.inputs[3].default_value = 0.78
        hgt = flat.outputs[0]
    col = mixc(n, l, mrange(n, l, big.outputs["Fac"], 0.5, 0.72, 0.0, soot), col, (0.03, 0.028, 0.026, 1))
    l.new(col, b.inputs["Base Color"])
    r_ = rough
    if wet:
        pud = mrange(n, l, big.outputs["Fac"], 0.47, 0.41, 0.0, 1.0)
        l.new(mrange(n, l, pud, 0.0, 1.0, rough, 0.12), b.inputs["Roughness"])
    else:
        b.inputs["Roughness"].default_value = r_
    b.inputs["Specular IOR Level"].default_value = 0.35
    bp = node(n, "ShaderNodeBump", Strength=0.9, Distance=bump)
    l.new(hgt, bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


WALL_COLS = [((0.17, 0.165, 0.15), 0.4), ((0.24, 0.225, 0.19), 0.3), ((0.11, 0.115, 0.12), 0.18), ((0.23, 0.165, 0.11), 0.12)]
WALLS = lay_stones(2048, 5.0, (0.16, 0.36), (0.24, 0.8), 3)
RUBBLE = drawn_mat("Rubble", 5.0, WALLS, WALL_COLS, (0.2, 0.185, 0.155), lime=0.0)
RUBBLE_LIME = drawn_mat("RubbleLimed", 5.0, WALLS, WALL_COLS, (0.2, 0.185, 0.155), lime=0.62)
ASHLAR = drawn_mat("Ashlar", 4.0, lay_stones(1024, 4.0, (0.28, 0.42), (0.45, 0.95), 9, joint=0.008, round_=0.015, wander=0.004, split=0.0),
                   [((0.3, 0.285, 0.25), 0.6), ((0.25, 0.24, 0.215), 0.4)], (0.13, 0.12, 0.1), bump=0.012, soot=0.55)
SETTS = drawn_mat("Setts", 4.0, lay_stones(2048, 4.0, (0.12, 0.26), (0.14, 0.42), 21, joint=0.026, round_=0.06, wander=0.035, split=0.22),
                  [((0.13, 0.125, 0.115), 0.5), ((0.17, 0.155, 0.13), 0.35), ((0.15, 0.11, 0.08), 0.15)], (0.055, 0.043, 0.032), bump=0.05, wet=1.0, soot=0.3)
SLATE = drawn_mat("Slate", 3.0, lay_stones(1024, 3.0, (0.12, 0.2), (0.16, 0.36), 33, joint=0.008, round_=0.01, wander=0.004, split=0.0),
                  [((0.05, 0.054, 0.062), 0.6), ((0.07, 0.073, 0.076), 0.3), ((0.075, 0.075, 0.05), 0.1)], (0.008, 0.008, 0.009), bump=0.03, rough=0.6)
OAK = wood_mat("Oak", (0.035, 0.028, 0.022, 1), (0.16, 0.13, 0.1, 1))
OAK_GREY = wood_mat("WeatheredOak", (0.07, 0.065, 0.06, 1), (0.25, 0.235, 0.21, 1))
CHAR = wood_mat("Charred", (0.012, 0.011, 0.01, 1), (0.05, 0.045, 0.04, 1))
IRON = simple_mat("Iron", (0.045, 0.04, 0.035, 1), 0.6, 0.7, bump=0.5, bscale=90, var=0.6)
LEAD = simple_mat("Lead", (0.13, 0.135, 0.14, 1), 0.6, 0.3, bump=0.4, bscale=20, var=0.4)
CLOTHS = {k: cloth_mat(k, c, dirt=0.75) for k, c in dict(
    undyed=(0.25, 0.215, 0.16, 1), russet=(0.17, 0.085, 0.045, 1), madder=(0.24, 0.045, 0.03, 1), woad=(0.045, 0.075, 0.15, 1),
    grey=(0.12, 0.12, 0.115, 1), saffron=(0.34, 0.22, 0.05, 1), canvas=(0.3, 0.265, 0.2, 1), shroud=(0.36, 0.34, 0.29, 1)).items()}
SKIN = simple_mat("Skin", (0.33, 0.19, 0.13, 1), 0.6, bump=0.15, var=0.2)
STRAW = simple_mat("Straw", (0.3, 0.24, 0.12, 1), 0.85, bump=0.4, bscale=120, var=0.5)
WAX = simple_mat("Tallow", (0.45, 0.42, 0.33, 1), 0.5, bump=0.2, var=0.3)
GRASSM = simple_mat("Grass", (0.075, 0.08, 0.03, 1), 0.95, bump=0.0, var=0.5)
FLAME = emit_mat("CandleFlame", (1.0, 0.5, 0.15, 1), 14.0)
GLOWPANE = emit_mat("LitPane", (1.0, 0.46, 0.13, 1), 2.6)
HEART = emit_mat("LanternHeart", (1.0, 0.55, 0.2, 1), 22.0)

# ================================================================ the ground, in rings of falling detail
def ground(name, x0, x1, y0, y1, res, sink=0.0):
    bm = bmesh.new()
    nx, ny = int((x1 - x0) / res), int((y1 - y0) / res)
    vs = [[bm.verts.new((x0 + i * res, y0 + j * res, G(x0 + i * res, y0 + j * res) - sink)) for j in range(ny + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
    from_bm(name, bm, SETTS, smooth=True)


ground("Court", 20, 150, 20, 130, 0.6)


def light(name, p, watts, col, r=0.06):
    d_ = bpy.data.lights.new(name, "POINT")
    d_.energy, d_.color, d_.shadow_soft_size = watts, col, r
    o = obj(name, d_)
    o.location = p
    return o


def halo(name, p, r, strength, density=0.05, col=(1.0, 0.5, 0.18, 1)):
    """A soft ball of lit smoke round a flame; density falls to nothing at the rim."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=1.0)
    o = from_bm(name, bm)
    o.location, o.scale = p, (r, r, r)
    m, n, l = mat(name)
    n.remove(n["Principled BSDF"])
    vp = n.new("ShaderNodeVolumePrincipled")
    tc = n.new("ShaderNodeTexCoord")
    ln = n.new("ShaderNodeVectorMath")
    ln.operation = "LENGTH"
    l.new(tc.outputs["Object"], ln.inputs[0])
    f = math_(n, l, "POWER", mrange(n, l, ln.outputs["Value"], 1.0, 0.0), 3.0)
    l.new(math_(n, l, "MULTIPLY", f, density), vp.inputs["Density"])
    vp.inputs["Emission Color"].default_value = col
    l.new(math_(n, l, "MULTIPLY", f, strength), vp.inputs["Emission Strength"])
    l.new(vp.outputs[0], n["Material Output"].inputs["Volume"])
    o.data.materials.append(m)
    o.visible_shadow = False


# ================================================================ the Last Lantern: a stone lantern of the dead
lb = bmesh.new()
lz = G(LANTERN.x, LANTERN.y)
for k, (r, h) in enumerate(((1.9, 0.3), (1.5, 0.28), (1.12, 0.28))):  # worn octagonal steps, each of eight blocks
    z0 = lz - 0.1 + sum(((0.3, 0.28, 0.28)[:k]))
    for j in range(8):
        a = math.pi / 4 * j
        w = 2 * r * math.tan(math.pi / 8)
        M = Matrix.Translation((LANTERN.x, LANTERN.y, z0 + h / 2)) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((r / 2, 0, random.uniform(-0.012, 0.012)))
        add_box(lb, (0, 0, 0), (r, w - 0.015, h), M, bevel=0.03)
S0 = lz + 0.74
add_box(lb, (LANTERN.x, LANTERN.y, S0 + 0.25), (1.05, 1.05, 0.5), None, bevel=0.05)
for j in range(8):  # a clustered shaft: eight attached colonnettes on a core
    a = math.pi / 4 * j + math.pi / 8
    r_ = bmesh.ops.create_cone(lb, cap_ends=True, segments=12, radius1=0.085, radius2=0.08, depth=3.1)
    bmesh.ops.translate(lb, verts=r_["verts"], vec=(LANTERN.x + 0.3 * math.cos(a), LANTERN.y + 0.3 * math.sin(a), S0 + 0.5 + 1.55))
r_ = bmesh.ops.create_cone(lb, cap_ends=True, segments=16, radius1=0.31, radius2=0.29, depth=3.1)
bmesh.ops.translate(lb, verts=r_["verts"], vec=(LANTERN.x, LANTERN.y, S0 + 2.05))
for z_, s_ in ((S0 + 0.55, 0.8), (S0 + 3.62, 0.86), (S0 + 3.76, 1.08)):
    add_box(lb, (LANTERN.x, LANTERN.y, z_), (s_, s_, 0.13), Matrix.Translation(LANTERN) @ Matrix.Rotation(0.0, 4, "Z") @ Matrix.Translation(-LANTERN), bevel=0.04)
HEAD = S0 + 3.82
for sx in (-1, 1):  # four corner piers, and a little pointed arch over each opening
    for sy in (-1, 1):
        add_box(lb, (LANTERN.x + sx * 0.4, LANTERN.y + sy * 0.4, HEAD + 0.5), (0.15, 0.15, 1.0), None, bevel=0.02)
for j in range(4):
    R = Matrix.Translation((LANTERN.x, LANTERN.y, HEAD)) @ Matrix.Rotation(math.pi / 2 * j, 4, "Z")
    for s in (-1, 1):
        beam(lb, Vector((s * 0.34, -0.42, 0.78)), Vector((0.0, -0.42, 1.08)), 0.12, 0.13, R)
    add_box(lb, (0, -0.42, 1.12), (0.95, 0.14, 0.14), R, bevel=0.02)
    for s in (-1, 1):  # gablets
        beam(lb, Vector((s * 0.5, -0.46, 1.17)), Vector((0, -0.46, 1.62)), 0.1, 0.1, R)
r_ = bmesh.ops.create_cone(lb, cap_ends=True, segments=8, radius1=0.62, radius2=0.04, depth=1.25, matrix=Matrix.Rotation(math.pi / 8, 4, "Z"))
bmesh.ops.translate(lb, verts=r_["verts"], vec=(LANTERN.x, LANTERN.y, HEAD + 1.18 + 0.62))
beam(lb, Vector((LANTERN.x, LANTERN.y, HEAD + 2.35)), Vector((LANTERN.x, LANTERN.y, HEAD + 2.85)), 0.06, 0.06)
beam(lb, Vector((LANTERN.x - 0.16, LANTERN.y, HEAD + 2.68)), Vector((LANTERN.x + 0.16, LANTERN.y, HEAD + 2.68)), 0.06, 0.06)
lo_ = from_bm("LastLantern", lb, ASHLAR)
hb = bmesh.new()
uv_blob(hb, (0, 0, 0), (0.1, 0.1, 0.24), 4, 0.35, 14, 10)
o = from_bm("LanternFlame", hb, HEART, smooth=True)
o.location = (LANTERN.x, LANTERN.y, HEAD + 0.42)
light("LastLight", (LANTERN.x, LANTERN.y, HEAD + 0.5), 1500, (1.0, 0.52, 0.2), 0.12)
light("LastLightFill", (LANTERN.x + 0.9, LANTERN.y - 1.2, HEAD + 0.3), 420, (1.0, 0.52, 0.2), 0.3)
halo("LanternHalo", (LANTERN.x, LANTERN.y, HEAD + 0.5), 3.4, 0.16)

CANDLE = lathe("Candle", [(0.0, 0.0), (0.026, 0.0), (0.024, 0.12), (0.012, 0.135), (0.0, 0.13)], 8, WAX).data
FLAMEM = base_mesh("Flame", lambda bm: uv_blob(bm, (0, 0, 0.16), (0.01, 0.01, 0.026), 1, 0.05, 6, 5), FLAME)
for nm in ("Candle", "Flame"):
    bpy.data.objects[nm].location = (0, 0, -500)


def candles(cx, cy, r0, r1, z, count, seed):
    rr = random.Random(seed)
    for k in range(count):
        a, r = rr.uniform(0, 6.28), rr.uniform(r0, r1)
        s = rr.uniform(0.7, 1.5)
        p = (cx + r * math.cos(a), cy + r * math.sin(a), z if z is not None else G(cx + r * math.cos(a), cy + r * math.sin(a)))
        inst("Candle", CANDLE, p, (0, 0, a), (1.3, 1.3, s))
        inst("Flame", FLAMEM, (p[0], p[1], p[2] + 0.135 * (s - 1)), (0, 0, 0), 1.0)


candles(LANTERN.x, LANTERN.y, 1.55, 1.85, lz + 0.2, 34, 1)
candles(LANTERN.x, LANTERN.y, 1.18, 1.45, lz + 0.48, 26, 2)
candles(LANTERN.x, LANTERN.y, 0.8, 1.05, lz + 0.76, 16, 3)
candles(LANTERN.x, LANTERN.y, 2.0, 2.6, None, 22, 4)
for a in (0.4, 2.2, 3.9, 5.3):
    light("CandleGlow", (LANTERN.x + 2.2 * math.cos(a), LANTERN.y + 2.2 * math.sin(a), lz + 0.6), 14, (1.0, 0.5, 0.18), 0.2)


# ================================================================ buildings
def wall(name, p0, p1, nrm, h, thick=0.9, ops=(), material=None, top=None, seed=0, broken=0.0, step=0.2):
    a, b = Vector((*p0, 0)), Vector((*p1, 0))
    a.z = G(*p0)
    W = (b.xy - a.xy).length
    u = Vector(((b.x - a.x) / W, (b.y - a.y) / W, 0))
    M = frame(a, u, Vector((*nrm, 0)))
    fn = top or (lambda s: h - broken * max(0.0, fbm(s, seed, 0.35, 7.0) + 0.45) - (0.18 * broken * (int(s / 0.45) % 3)))
    facade(name, M, W, fn, list(ops), thick, material or RUBBLE, seed=seed, step=step)
    if ops:
        db = bmesh.new()
        surrounds(db, M, list(ops), thick, seed)
        from_bm(name + "Dress", db, ASHLAR)
    return M, W


def panes(name, M, ops, depth, material):
    bm = bmesh.new()
    for (u0, u1, v0, v1, *_r) in ops:
        vs = [bm.verts.new(M @ Vector(p)) for p in ((u0, -depth, v0), (u1, -depth, v0), (u1, -depth, v1), (u0, -depth, v1))]
        bm.faces.new(vs)
    from_bm(name, bm, material)


# the infirmary hall: lancets lit from inside, slate roof mended with canvas, a pentice along the front
hall_ops = [(u - 0.45, u + 0.45, 2.5, 4.4, "pointed") for u in (2.2, 6.2, 10.2, 18.2, 22.2, 26.2)] + [(13.4, 15.0, 0.0, 2.7, "pointed", "door")]
Mh, Wh = wall("HallFront", (78, 80.4), (106.5, 80.4), (0, -1), 5.4, ops=hall_ops, material=RUBBLE_LIME, seed=4)
panes("HallPanes", Mh, hall_ops[:6], 0.7, GLOWPANE)
gz = G(78, 80)
wall("HallWest", (78, 90.4), (78, 80.4), (-1, 0), 5.4, top=lambda s: 5.4 + 5.2 * (1 - abs(s - 5) / 5), seed=6)
wall("HallEast", (106.5, 80.4), (106.5, 90.4), (1, 0), 5.4, top=lambda s: 5.4 + 5.2 * (1 - abs(s - 5) / 5), seed=7)


def holes(s, t):
    return noise.noise(Vector((s * 9, t * 4, 3.0))) > 0.42 or (0.62 < s < 0.72 and 0.3 < t < 0.75)


roof_plane("HallRoof", Vector((77.7, 79.9, gz + 5.2)), Vector((106.8, 79.9, gz + 5.2)), Vector((106.8, 85.4, gz + 10.8)), Vector((77.7, 85.4, gz + 10.8)), SLATE, holes, 0.3, sag=0.35, seed=2)
rb = bmesh.new()
for k in range(24):
    x = 78.4 + k * 1.2
    beam(rb, Vector((x, 80.2, gz + 5.1)), Vector((x, 85.4, gz + 10.5)), 0.14, 0.18)
beam(rb, Vector((77.8, 85.4, gz + 10.6)), Vector((106.6, 85.4, gz + 10.6)), 0.2, 0.2)
for k in range(10):  # the pentice: oak posts, wall plate, braces
    x = 79.0 + k * 3.0
    if abs(x - 92.2) < 1.4:
        continue
    beam(rb, Vector((x, 77.6, G(x, 77.6) - 0.1)), Vector((x, 77.6, gz + 2.35)), 0.17, 0.17)
    beam(rb, Vector((x, 77.6, gz + 1.7)), Vector((x + 0.7, 77.6, gz + 2.3)), 0.1, 0.1)
beam(rb, Vector((78.4, 77.6, gz + 2.42)), Vector((106.6, 77.6, gz + 2.42)), 0.18, 0.18)
from_bm("HallTimber", rb, OAK)
roof_plane("Pentice", Vector((78.2, 77.2, gz + 2.4)), Vector((106.8, 77.2, gz + 2.4)), Vector((106.8, 80.4, gz + 3.3)), Vector((78.2, 80.4, gz + 3.3)), SLATE, lambda s, t: noise.noise(Vector((s * 14, t * 3, 8.0))) > 0.5, 0.2, sag=0.12, seed=9)
cloth_sheet("RoofPatch", (Vector((95.2, 80.6, gz + 6.3)), Vector((99.4, 80.9, gz + 6.5)), Vector((99.2, 84.3, gz + 10.0)), Vector((95.4, 84.0, gz + 9.8))), 0.12, CLOTHS["canvas"], sag=0.12, tear=0.15, seed=5)

# the chapel gable: the great three-light window, still glazed and lit, and a bellcote
ch_ops = [(3.2, 4.3, 3.0, 7.4, "pointed"), (4.75, 6.05, 3.0, 8.6, "pointed"), (6.5, 7.6, 3.0, 7.4, "pointed"), (2.0, 3.0, 0.0, 2.3, "pointed", "door")]
Mc, Wc = wall("ChapelGable", (64.6, 80.4), (75.4, 80.4), (0, -1), 7.0, ops=ch_ops, material=RUBBLE, top=lambda s: 7.2 + 5.6 * (1 - abs(s - 5.4) / 5.4) - (1.2 * max(0, fbm(s, 1, 0.8)) if s < 3.4 else 0), seed=12, step=0.14)
panes("ChapelPanes", Mc, ch_ops[:3], 0.55, GLOWPANE)
tr = bmesh.new()
for (u0, u1, v0, v1, *_r) in ch_ops[:3]:  # glazing bars
    for k in range(1, 3):
        beam(tr, Mc @ Vector((u0 + (u1 - u0) * k / 3, -0.45, v0)), Mc @ Vector((u0 + (u1 - u0) * k / 3, -0.45, v1 - 0.25)), 0.035, 0.035)
    for k in range(int((v1 - v0) / 0.55)):
        beam(tr, Mc @ Vector((u0, -0.45, v0 + 0.5 + k * 0.55)), Mc @ Vector((u1, -0.45, v0 + 0.5 + k * 0.55)), 0.03, 0.03)
from_bm("Glazing", tr, IRON)
wall("ChapelEast", (75.4, 80.4), (75.4, 94), (1, 0), 7.0, broken=1.0, seed=13)
wall("ChapelWest", (64.6, 94), (64.6, 80.4), (-1, 0), 7.0, broken=1.5, seed=14)
bc = bmesh.new()
top = Mc @ Vector((5.4, -0.45, 12.6))
for s in (-1, 1):
    add_box(bc, (top.x + s * 0.6, top.y, top.z + 0.8), (0.4, 0.75, 1.9), None, bevel=0.03)
add_box(bc, (top.x, top.y, top.z + 1.85), (1.8, 0.8, 0.3), None, bevel=0.04)
for s in (-1, 1):
    beam(bc, top + Vector((s * 0.95, 0, 2.0)), top + Vector((0, 0, 2.8)), 0.3, 0.7)
from_bm("Bellcote", bc, ASHLAR)
lathe("Bell", [(0.3, 0), (0.27, 0.06), (0.19, 0.3), (0.16, 0.44), (0.0, 0.5)], 18, IRON).location = top + Vector((0, 0, 0.75))
crf = bmesh.new()
for k in range(7):  # charred rafters where the chapel roof came down
    y = 82 + k * 1.7
    f_ = random.uniform(0.5, 1.0)
    for s in (-1, 1):
        if random.random() < 0.75:
            a = Vector((70 + s * 5.3, y, gz + 6.9))
            beam(crf, a, a.lerp(Vector((70, y, gz + 12.2)), f_), 0.16, 0.2)
from_bm("ChapelRafters", crf, CHAR)

# the rath's inner wall and its broken gate, west of the court
wall("RathWall", (60, 81), (60, 63), (1, 0), 8.4, thick=2.2, seed=20, broken=1.0)
wall("RathWallS", (60, 51), (60, 34), (1, 0), 4.6, thick=2.2, seed=21, broken=2.0)
bm = bmesh.new()
NT = Vector((59.5, 62.4, 0))
prof = [(3.5, -1), (3.35, 1.0), (3.2, 10.4), (3.35, 10.5), (3.35, 10.9)]
lathe("NorthDrum", prof, 40, RUBBLE).location = (NT.x, NT.y, G(60, 62))
for k in range(8):
    if k in (2, 5):
        continue
    a = 2 * math.pi * k / 8
    M = Matrix.Translation((NT.x, NT.y, G(60, 62) + 10.9)) @ Matrix.Rotation(a, 4, "Z")
    add_box(bm, (3.05, 0, 0.35), (0.55, 1.1, 0.75), M, bevel=0.03)
    add_box(bm, (3.05, 0, 0.95), (0.55, 0.6, 0.45), M, bevel=0.03)
from_bm("Merlons", bm, ASHLAR)
sb = bmesh.new()
sr = random.Random(9)
for k in range(520):  # the south drum and the arch, down in a heap of their own stone
    a, r = sr.uniform(0, 6.28), 4.2 * math.sqrt(sr.random())
    h = 2.3 * (1 - r / 4.4) ** 1.2
    c = Vector((59.5 + r * math.cos(a), 52.6 + r * math.sin(a) * 0.85, G(60, 53) + h * sr.uniform(0.4, 1.0)))
    stone_hull(sb, c, sr.uniform(0.16, 0.5), k, flat=0.62, M=None)
for k in range(140):
    c = Vector((sr.gauss(62.5, 2.2), sr.gauss(54.5, 3.0), 0))
    c.z = G(c.x, c.y) + 0.03
    stone_hull(sb, c, sr.uniform(0.06, 0.22), k + 900, flat=0.6)
from_bm("FallenGate", sb, RUBBLE)
# springing of the lost arch, left on the north drum
ab = bmesh.new()
for k in range(6):
    t = k / 6 * 1.1
    add_box(ab, (61.0, 59.3 - 2.6 * (1 - math.cos(t)) - 0.0, G(61, 59) + 4.2 + 2.6 * math.sin(t)), (1.6, 0.55, 0.5), Matrix.Translation(Vector((0, 0, 0))), bevel=0.03)
from_bm("ArchSpring", ab, ASHLAR)


# ================================================================ the camp
def tent(x, y, yaw, L, W, H, cl, seed, open_=True):
    """A ridge tent of patched canvas on a pole frame, sagging between its pegs, one flap thrown back."""
    z = G(x, y)
    R = Matrix.Translation((x, y, z)) @ Matrix.Rotation(yaw, 4, "Z")
    c = {k: R @ Vector(v) for k, v in dict(a=(-W / 2, -L / 2, 0.05), b=(-W / 2, L / 2, 0.05), r0=(0, -L / 2, H), r1=(0, L / 2, H), d=(W / 2, -L / 2, 0.05), e=(W / 2, L / 2, 0.05)).items()}
    cloth_sheet("TentL", (c["a"], c["b"], c["r1"], c["r0"]), 0.09, CLOTHS[cl], sag=0.16, tear=0.12, seed=seed)
    cloth_sheet("TentR", (c["d"], c["e"], c["r1"], c["r0"]), 0.09, CLOTHS[cl], sag=0.16, tear=0.12, seed=seed + 7)
    pb = bmesh.new()
    for s in (-1, 1):
        for w in (-1, 1):
            beam(pb, Vector((w * W / 2 * 1.02, s * L / 2, 0)), Vector((-w * 0.18, s * L / 2, H + 0.3)), 0.07, 0.07, R)
    beam(pb, Vector((0, -L / 2 - 0.2, H + 0.02)), Vector((0, L / 2 + 0.2, H + 0.02)), 0.07, 0.07, R)
    from_bm("TentPoles", pb, OAK_GREY)
    if seed % 2:  # a patch
        p, q = c["d"].lerp(c["r0"], 0.35), c["e"].lerp(c["r1"], 0.35)
        off = (R.to_3x3() @ Vector((0.05, 0, 0.05)))
        cloth_sheet("Patch", (p.lerp(q, 0.3) + off, p.lerp(q, 0.55) + off, p.lerp(q, 0.55).lerp(c["r1"], 0.4) + off, p.lerp(q, 0.3).lerp(c["r0"], 0.4) + off), 0.09, CLOTHS["madder"], sag=0.03, seed=seed)


def lantern(x, y, z, watts=60):
    """An iron-framed horn lantern."""
    bm = bmesh.new()
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(bm, (x + sx * 0.1, y + sy * 0.1, z + 0.16), (0.018, 0.018, 0.32))
    add_box(bm, (x, y, z), (0.24, 0.24, 0.025))
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.19, radius2=0.03, depth=0.15, matrix=Matrix.Rotation(math.pi / 4, 4, "Z"))
    bmesh.ops.translate(bm, verts=r["verts"], vec=(x, y, z + 0.4))
    beam(bm, Vector((x, y, z + 0.47)), Vector((x, y, z + 0.6)), 0.015, 0.015)
    from_bm("LanternFrame", bm, IRON)
    gb = bmesh.new()
    uv_blob(gb, (x, y, z + 0.15), (0.03, 0.03, 0.075), 2, 0.2, 8, 6)
    from_bm("LanternFlameS", gb, HEART)
    light("LanternL", (x, y, z + 0.18), watts, (1.0, 0.5, 0.18), 0.05)
    halo("Halo", (x, y, z + 0.18), 0.9, 0.35)


def post(x, y, h=2.6, yaw=0.0):
    bm = bmesh.new()
    R = Matrix.Translation((x, y, G(x, y))) @ Matrix.Rotation(yaw, 4, "Z")
    beam(bm, Vector((0, 0, -0.1)), Vector((0.05, 0, h)), 0.11, 0.11, R)
    beam(bm, Vector((0, 0, h - 0.12)), Vector((0.62, 0, h - 0.05)), 0.07, 0.07, R)
    beam(bm, Vector((0.02, 0, h - 0.55)), Vector((0.42, 0, h - 0.1)), 0.05, 0.05, R)
    from_bm("Post", bm, OAK_GREY)
    p = R @ Vector((0.56, 0, h - 0.72))
    lantern(p.x, p.y, p.z)


def person(x, y, tx, ty, pose, cl, seed, staff=False, child=False):
    """A pilgrim in a hooded brat: a lathed mantle with real folds, hood, shoulders, hands; seen by firelight."""
    rr = random.Random(seed)
    s = 0.62 if child else rr.uniform(0.94, 1.05)
    yaw = math.atan2(ty - y, tx - x)
    if pose == "sit":
        rings = [(0.0, 0.40, 0.44, 0.10), (0.18, 0.39, 0.42, 0.08), (0.42, 0.29, 0.34, 0.0), (0.68, 0.20, 0.27, -0.02), (0.84, 0.15, 0.24, 0.0), (0.93, 0.09, 0.12, 0.03)]
        hz, hx = 1.06, 0.07
    elif pose == "kneel":
        rings = [(0.0, 0.42, 0.25, -0.14), (0.2, 0.36, 0.25, -0.1), (0.45, 0.24, 0.25, -0.02), (0.8, 0.18, 0.25, 0.04), (1.0, 0.15, 0.24, 0.07), (1.1, 0.09, 0.12, 0.1)]
        hz, hx = 1.22, 0.17
    else:
        rings = [(0.05, 0.27, 0.33, 0.0), (0.4, 0.24, 0.30, 0.0), (0.85, 0.19, 0.26, 0.0), (1.2, 0.17, 0.25, 0.0), (1.4, 0.14, 0.23, 0.02), (1.5, 0.08, 0.11, 0.03)]
        hz, hx = 1.62, 0.05
    bm = bmesh.new()
    segs, sub = 44, 5
    prev = None
    ph = [rr.uniform(0, 6.28) for _ in range(3)]
    for i in range((len(rings) - 1) * sub + 1):
        k = min(i // sub, len(rings) - 2)
        t = i / sub - k
        t = t * t * (3 - 2 * t) * 0.5 + t * 0.5
        z, rx, ry, cx = (a + (b - a) * t for a, b in zip(rings[k], rings[k + 1]))
        fold = 0.085 * (1 - z / rings[-1][0]) ** 0.8
        ring = []
        for j in range(segs):
            a = 2 * math.pi * j / segs
            f = 1 + fold * (math.sin(a * 7 + ph[0]) + 0.6 * math.sin(a * 13 + ph[1] + z * 2) + 0.3 * math.sin(a * 3 + ph[2]))
            ring.append(bm.verts.new((cx + rx * f * math.cos(a), ry * f * math.sin(a), z + (0.02 * math.sin(a * 5 + ph[2]) if i == 0 else 0))))
        if prev:
            for j in range(segs):
                bm.faces.new((prev[j], prev[(j + 1) % segs], ring[(j + 1) % segs], ring[j]))
        prev = ring
    bm.faces.new(prev)
    R = Matrix.Translation((x, y, G(x, y))) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Scale(s, 4)
    # hood: an egg open at the front, its peak falling back
    r = bmesh.ops.create_uvsphere(bm, u_segments=22, v_segments=16, radius=1.0)
    for v in r["verts"]:
        p = v.co.copy()
        back = max(0.0, -p.x)
        v.co = Vector((hx + p.x * 0.125 - 0.05 * back * max(0, p.z), p.y * 0.115, hz + p.z * 0.155 - 0.05 * back))
    cut = [f for f in {f for v in r["verts"] for f in v.link_faces} if f.calc_center_median().x > hx + 0.072 and abs(f.calc_center_median().z - hz + 0.01) < 0.12]
    bmesh.ops.delete(bm, geom=cut, context="FACES")
    if staff or pose == "stand":  # an arm out from the mantle
        for q in uv_blob(bm, (0.17, -0.2, hz - 0.47), (0.17, 0.065, 0.075), seed, 0.15, 12, 8):
            pass
    bmesh.ops.transform(bm, matrix=R, verts=bm.verts)
    o = from_bm("Pilgrim", bm, CLOTHS[cl], smooth=True)
    o.modifiers.new("S", "SOLIDIFY").thickness = 0.008
    fb = bmesh.new()
    uv_blob(fb, (hx + 0.012, 0, hz - 0.015), (0.09, 0.078, 0.115), 1, 0.06, 14, 10)
    uv_blob(fb, (hx + 0.1, 0, hz - 0.02), (0.022, 0.014, 0.026), 2, 0.0, 8, 6)
    if pose == "kneel":
        uv_blob(fb, (0.3, 0, 0.86), (0.05, 0.035, 0.085), 3, 0.1, 10, 8)
    elif staff or pose == "stand":
        uv_blob(fb, (0.34, -0.2, hz - 0.46), (0.045, 0.035, 0.045), 3, 0.1, 10, 8)
    bmesh.ops.transform(fb, matrix=R, verts=fb.verts)
    from_bm("Face", fb, SKIN, smooth=True)
    if staff:
        sbm = bmesh.new()
        beam(sbm, Vector((0.38, -0.2, 0.0)), Vector((0.33, -0.2, 1.75)), 0.035, 0.035, R)
        from_bm("Staff", sbm, OAK_GREY)


def hearth(x, y, r):
    bm = bmesh.new()
    rr = random.Random(int(x * 10))
    for k in range(13):
        a = 2 * math.pi * k / 13
        stone_hull(bm, Vector((x + r * math.cos(a), y + r * math.sin(a), G(x, y) + 0.06)), rr.uniform(0.13, 0.19), k, flat=0.7)
    from_bm("HearthStones", bm, RUBBLE)
    wb = bmesh.new()
    for k in range(9):
        a = rr.uniform(0, 6.28)
        beam(wb, Vector((x + r * 0.85 * math.cos(a), y + r * 0.85 * math.sin(a), G(x, y) + 0.03)), Vector((x - 0.08 * math.cos(a), y - 0.08 * math.sin(a), G(x, y) + rr.uniform(0.2, 0.42))), 0.08, 0.08)
    from_bm("HearthWood", wb, CHAR)
    fire_volume(f"Fire{int(x)}", Vector((x, y, G(x, y) + 0.08)), r * 0.85, strength=16.0)
    light("HearthL", (x, y, G(x, y) + 0.7), 160, (1.0, 0.42, 0.13), 0.2)
    halo("HearthHalo", (x, y, G(x, y) + 0.7), 1.6, 0.12)


hearth(91.4, 69.8, 0.62)
hearth(77.0, 53.0, 0.55)
for args in ((70.8, 47.2, 0.5, 3.2, 2.5, 1.9, "canvas", 1), (66.4, 62.6, 1.5, 3.0, 2.4, 1.8, "undyed", 2), (68.0, 70.4, 1.3, 3.0, 2.4, 1.85, "canvas", 3),
             (99.0, 72.6, 0.2, 3.2, 2.5, 1.9, "russet", 4), (103.5, 66.0, 0.5, 3.4, 2.6, 2.0, "canvas", 5), (72.6, 74.6, 1.7, 2.8, 2.2, 1.7, "grey", 6), (86.6, 75.2, -0.1, 2.8, 2.3, 1.75, "undyed", 8), (76.4, 73.2, 0.25, 3.0, 2.4, 1.85, "canvas", 9), (80.6, 75.4, -0.05, 2.6, 2.2, 1.6, "russet", 10)):
    tent(*args)
for a in ((74.2, 65.6, 2.5, -0.6), (89.6, 63.0, 2.6, 2.4), (66.2, 56.6, 2.7, 0.3), (75.6, 58.6, 2.55, 0.6)):
    post(*a)
for x in (82.0, 88.0, 97.0, 103.0):
    lantern(x, 77.55, gz + 1.72, 45)
PEOPLE = [(78.6, 63.2, "kneel", "madder"), (77.3, 65.0, "kneel", "russet"), (79.4, 69.0, "kneel", "undyed"), (84.3, 64.2, "kneel", "grey"), (83.2, 62.6, "stand", "russet"), (78.0, 61.4, "stand", "woad"), (84.6, 67.8, "stand", "undyed")]
for k, (x, y, pose, cl) in enumerate(PEOPLE):
    person(x, y, LANTERN.x, LANTERN.y, pose, cl, k + 1, staff=k in (4, 5))
for k, (x, y, pose, cl, ch) in enumerate(((89.9, 68.3, "sit", "russet", 0), (93.0, 68.9, "sit", "undyed", 0), (92.6, 71.4, "sit", "saffron", 1), (89.7, 71.2, "sit", "woad", 0), (90.9, 71.8, "sit", "grey", 0))):
    person(x, y, 91.4, 69.8, pose, cl, k + 20, child=bool(ch))
for k, (x, y, pose, cl) in enumerate(((75.4, 54.2, "sit", "grey"), (78.4, 54.6, "sit", "madder"), (75.9, 51.6, "sit", "undyed"))):
    person(x, y, 77.0, 53.0, pose, cl, k + 40)
person(72.0, 67.4, 74, 60, "stand", "grey", 50, staff=True)
person(94.0, 76.6, 90, 70, "stand", "undyed", 51)
# grave goods of a journey: bundles, pots, staves stacked against the steps, straw, a crutch left behind
gb = bmesh.new()
rr = random.Random(77)
SPOTS = ((70, 48), (92, 72.5), (66.5, 65), (99, 71), (103, 65), (77, 52), (85.6, 73.0), (77.6, 71.4), (86.2, 62.4))
for k in range(54):  # tied sacks and rolled blankets, set down in twos and threes beside the tents
    cx, cy = SPOTS[k % len(SPOTS)]
    x, y = cx + rr.gauss(0, 0.55), cy + rr.gauss(0, 0.45)
    if math.hypot(x - LANTERN.x, y - LANTERN.y) < 2.4 or min(math.hypot(x - 91.4, y - 69.8), math.hypot(x - 77, y - 53)) < 1.0:
        continue
    a, w = rr.uniform(0, 6.3), rr.uniform(0.13, 0.19)
    M = Matrix.Translation((x, y, G(x, y))) @ Matrix.Rotation(a, 4, "Z")
    if k % 3:
        uv_blob(gb, (0, 0, w * 0.95), (w, w * 0.85, w * 1.05), k, 0.3, 14, 10, M)
        uv_blob(gb, (0.02, 0, w * 2.05), (w * 0.28, w * 0.26, w * 0.24), k, 0.5, 8, 6, M)
        uv_blob(gb, (0.03, 0, w * 2.4), (w * 0.5, w * 0.42, w * 0.2), k + 5, 0.9, 10, 6, M)
    else:
        r_ = bmesh.ops.create_cone(gb, cap_ends=True, segments=14, radius1=w * 0.7, radius2=w * 0.7, depth=0.6, matrix=M @ Matrix.Translation((0, 0, w * 0.7)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
from_bm("Bundles", gb, CLOTHS["undyed"], smooth=True)
CASK = lathe("Cask", [(0.0, 0.0), (0.27, 0.0), (0.3, 0.1), (0.34, 0.4), (0.3, 0.7), (0.27, 0.8), (0.0, 0.8)], 18, OAK_GREY).data
CROCK = lathe("Crock", [(0.0, 0.0), (0.12, 0.0), (0.16, 0.12), (0.14, 0.24), (0.12, 0.26), (0.13, 0.28), (0.0, 0.25)], 14, simple_mat("Clay", (0.22, 0.13, 0.08, 1), 0.8, bump=0.3, var=0.5)).data
for nm in ("Cask", "Crock"):
    bpy.data.objects[nm].location = (0, 0, -500)
for x, y in ((86.4, 77.0), (87.1, 77.3), (100.6, 77.0), (67.2, 58.6), (101.8, 63.4)):
    inst("CaskI", CASK, (x, y, G(x, y)), (0, 0, x), 1.0)
for k in range(18):
    x, y = rr.choice(((92.6, 71.9), (76.2, 54.4), (86, 77.4), (99.5, 74.5)))
    x, y = x + rr.gauss(0, 0.7), y + rr.gauss(0, 0.6)
    inst("CrockI", CROCK, (x, y, G(x, y)), (0, 0, k), rr.uniform(0.7, 1.2))
sv = bmesh.new()
for k in range(9):  # staves the pilgrims leave when they arrive
    a = 3.6 + k * 0.17
    beam(sv, Vector((LANTERN.x + 2.3 * math.cos(a), LANTERN.y + 2.3 * math.sin(a), G(LANTERN.x, LANTERN.y))), Vector((LANTERN.x + 0.62 * math.cos(a + 0.1), LANTERN.y + 0.62 * math.sin(a + 0.1), lz + 1.72 + rr.uniform(-0.1, 0.15))), 0.035, 0.035)
from_bm("Staves", sv, OAK_GREY)
st = bmesh.new()
for k in range(5200):
    x, y = rr.uniform(66, 104), rr.uniform(50, 78)
    if noise.noise(Vector((x * 0.35, y * 0.35, 1))) < 0.0:
        continue
    a, L = rr.uniform(0, 6.3), rr.uniform(0.08, 0.26)
    beam(st, Vector((x, y, G(x, y) + 0.014)), Vector((x + L * math.cos(a), y + L * math.sin(a), G(x + L * math.cos(a), y + L * math.sin(a)) + 0.02)), 0.006, 0.004, bevel=0)
from_bm("Straw", st, STRAW)


def _tuft(bm, seed):
    r_ = random.Random(seed)
    for _ in range(26):
        a, w, h = r_.uniform(0, 6.28), r_.uniform(0.004, 0.008), r_.uniform(0.12, 0.34)
        b0 = Vector((r_.gauss(0, 0.05), r_.gauss(0, 0.05), 0))
        d_ = Vector((math.cos(a), math.sin(a), 0))
        s_ = Vector((-d_.y, d_.x, 0)) * w
        v = [bm.verts.new(b0 + s_), bm.verts.new(b0 - s_), bm.verts.new(b0 + d_ * h * 0.3 - s_ * 0.7 + Vector((0, 0, h * 0.7))), bm.verts.new(b0 + d_ * h * 0.3 + s_ * 0.7 + Vector((0, 0, h * 0.7))), bm.verts.new(b0 + d_ * h * 0.8 + Vector((0, 0, h)))]
        bm.faces.new((v[0], v[1], v[2], v[3]))
        bm.faces.new((v[3], v[2], v[4]))


TUFTS = [base_mesh(f"Tuft{k}", lambda bm, k=k: _tuft(bm, k), GRASSM) for k in range(4)]
for k in range(2600):
    x, y = rr.uniform(56, 110), rr.uniform(44, 81)
    edge = min(abs(y - 79.8), abs(x - 61.8), abs(math.hypot(x - 59.5, y - 53) - 4.6))
    if edge > 0.9 and rr.random() > 0.12:
        continue
    inst("Tuft", rr.choice(TUFTS), (x, y, G(x, y) - 0.01), (0, 0, rr.uniform(0, 6.3)), rr.uniform(0.5, 1.2))
# prayer rags on a line from the lantern's shaft to the post
ln = bmesh.new()
p0, p1 = Vector((LANTERN.x, LANTERN.y, S0 + 2.9)), Vector((89.6, 63.0, G(89, 63) + 2.5))
pts = [p0.lerp(p1, t / 24) - Vector((0, 0, 0.55 * math.sin(math.pi * t / 24))) for t in range(25)]
for a, b in zip(pts, pts[1:]):
    beam(ln, a, b, 0.012, 0.012, bevel=0)
from_bm("RagLine", ln, OAK_GREY)
for k in range(2, 23, 2):
    a, w, h = pts[k], 0.13 + 0.05 * rr.random(), rr.uniform(0.22, 0.5)
    u = (pts[k + 1] - pts[k]).normalized()
    sw = Vector((rr.uniform(-0.05, 0.05), rr.uniform(-0.12, 0.0), 0))
    cloth_sheet("Rag", (a, a + u * w, a + u * w * 0.9 + sw - Vector((0, 0, h * rr.uniform(0.8, 1))), a + sw - Vector((0, 0, h))), 0.035, CLOTHS[rr.choice(("undyed", "madder", "shroud", "russet", "undyed"))], sag=0.03, tear=0.3, seed=k)
# ruined roofs of the dark city beyond the wall
for k, (x, y, w, h) in enumerate(((44, 92, 9, 9), (50, 106, 8, 12), (84, 112, 9, 11), (100, 118, 10, 13), (116, 108, 9, 10), (36, 74, 9, 10))):
    wall(f"City{k}", (x, y), (x + w, y), (0, -1), h, broken=0.0, seed=60 + k, step=0.4, top=lambda s, w=w, h=h, k=k: h * 0.62 + h * 0.38 * (1 - abs(s - w / 2) / (w / 2)) - 1.2 * max(0, fbm(s, k, 0.6)),
         ops=[(w * 0.25, w * 0.25 + 0.8, h * 0.4, h * 0.4 + 1.3, "rect"), (w * 0.65, w * 0.65 + 0.8, h * 0.4, h * 0.4 + 1.3, "rect")])
# the star-glass far off over the city, dark, with a few cold veins
sgm, sn, sl = mat("StarGlass")
sbd = sn["Principled BSDF"]
sbd.inputs["Base Color"].default_value = (0.03, 0.04, 0.06, 1)
sbd.inputs["Roughness"].default_value = 0.12
sge = sn.new("ShaderNodeNewGeometry")
svn = node(sn, "ShaderNodeTexNoise", Scale=0.12, Detail=3.0, Distortion=1.5)
sl.new(sge.outputs["Position"], svn.inputs["Vector"])
sbd.inputs["Emission Color"].default_value = (0.45, 0.62, 1.0, 1)
sl.new(mrange(sn, sl, math_(sn, sl, "ABSOLUTE", math_(sn, sl, "SUBTRACT", svn.outputs["Fac"], 0.5)), 0.0, 0.012, 1.1, 0.0), sbd.inputs["Emission Strength"])
cb = bmesh.new()
sr = random.Random(5)
for k in range(9):
    r = bmesh.ops.create_cone(cb, cap_ends=True, segments=6, radius1=sr.uniform(2.5, 5), radius2=0.05, depth=sr.uniform(34, 62))
    bmesh.ops.transform(cb, verts=r["verts"], matrix=Matrix.Translation((sr.uniform(22, 60), 190 + sr.uniform(-10, 10), 16)) @ Matrix.Rotation(sr.uniform(-0.45, 0.45), 4, "Y"))
from_bm("StarGlassFar", cb, sgm)

# ================================================================ sky, haze, light
world = bpy.data.worlds.new("Dusk")
sc.world = world
wn, wl = world.node_tree.nodes, world.node_tree.links
bg = wn["Background"]
tc = wn.new("ShaderNodeTexCoord")
sp = wn.new("ShaderNodeSeparateXYZ")
wl.new(tc.outputs["Generated"], sp.inputs[0])
zc = math_(wn, wl, "ADD", sp.outputs["Z"], 0.08)
cv = wn.new("ShaderNodeCombineXYZ")
wl.new(math_(wn, wl, "DIVIDE", sp.outputs["X"], zc), cv.inputs["X"])
wl.new(math_(wn, wl, "DIVIDE", sp.outputs["Y"], zc), cv.inputs["Y"])
cl_ = node(wn, "ShaderNodeTexNoise", Scale=0.6, Detail=12.0, Roughness=0.6, Distortion=0.5)
wl.new(cv.outputs[0], cl_.inputs["Vector"])
low = mixc(wn, wl, mrange(wn, wl, sp.outputs["Z"], 0.0, 0.4), (0.075, 0.075, 0.1, 1), (0.018, 0.021, 0.034, 1))
sky = mixc(wn, wl, mrange(wn, wl, cl_.outputs["Fac"], 0.36, 0.68), mixc(wn, wl, 0.5, low, (0.01, 0.012, 0.02, 1)), low)
wl.new(sky, bg.inputs["Color"])
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "0.8"))
bm_ = bmesh.new()
add_box(bm_, (85, 110, 24), (260, 240, 50))
haze = from_bm("Haze", bm_)
hm, hn, hl = mat("Haze")
hn.remove(hn["Principled BSDF"])
hv = hn.new("ShaderNodeVolumePrincipled")
hv.inputs["Color"].default_value = (0.62, 0.66, 0.74, 1)
hg = hn.new("ShaderNodeNewGeometry")
hs = hn.new("ShaderNodeSeparateXYZ")
hl.new(hg.outputs["Position"], hs.inputs[0])
hl.new(mrange(hn, hl, hs.outputs["Z"], 0.0, 40.0, 0.005, 0.001), hv.inputs["Density"])
hl.new(hv.outputs[0], hn["Material Output"].inputs["Volume"])
haze.data.materials.append(hm)
haze.visible_shadow = False
sun = bpy.data.lights.new("Afterglow", "SUN")
sun.energy, sun.angle, sun.color = 0.35, math.radians(14), (0.62, 0.7, 0.95)
obj("Afterglow", sun).rotation_euler = (math.radians(74), 0, math.radians(-60))

# ================================================================ camera and render
cam = bpy.data.cameras.new("Cam")
co = obj("Cam", cam)
sc.camera = co
if CAM == "gate":
    co.location = (90.5, 57.0, G(90.5, 57) + 1.7)
    target = Vector((63.0, 62.0, 3.6))
    cam.lens = 26
else:
    co.location = (88.6, 52.6, G(88.6, 52.6) + 1.65)
    target = Vector((80.8, 70.0, 3.9))
    cam.lens = 25
co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()
cam.clip_end = 600
r = sc.render
r.engine = "CYCLES"
r.resolution_x, r.resolution_y = 1600, 900
r.resolution_percentage = int(os.environ.get("PCT", "100"))
sc.cycles.device = "CPU"
sc.cycles.samples = SAMPLES
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 5
sc.cycles.diffuse_bounces = 3
sc.cycles.glossy_bounces = 2
sc.cycles.volume_bounces = 0
sc.cycles.volume_step_rate = 1
sc.cycles.use_light_tree = True
sc.cycles.sample_clamp_indirect = 4.0
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "1.35"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
print("built", len(bpy.data.objects), "objects")
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
