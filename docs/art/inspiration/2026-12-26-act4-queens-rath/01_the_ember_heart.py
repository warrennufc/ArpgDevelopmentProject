"""The Queen's Rath (Act 4, the last zone): the throne hall of Queen Iseult, split open by the star she tried to bind.
Its broken heart still hangs over her chair, one ember alive inside black star-glass. Standalone concept art, photoreal
Blender/Cycles. Not a game view. Metres, x east, y north, the hall runs north to the dais.

Run (Blender as a Python module, `pip install bpy`):
  python 01_the_ember_heart.py -- out.png 32
  python ash_post.py out.png 01_the_ember_heart.jpg 0.6 1.1
Env: PCT=50 for half-size tests, NORENDER=1 to build only.
Self-contained: no exec, no pickle, no cache files. The mesh, stone and light helpers are the same as in the Solasi pack
(2026-12-26-act4-solasi-quarter); everything from "the throne hall" down is this scene.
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
OUT = ARGS[0] if ARGS else "/tmp/heart.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
random.seed(4412)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection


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
    """The hall floor: flags that have settled a little."""
    return 0.03 * fbm(x, y, 0.2, 2.0) + 0.008 * fbm(x, y, 0.9, 5.0)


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
    mod.offset = -1.0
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
FLAGS = drawn_mat("Flags", 6.0, lay_stones(2048, 6.0, (0.7, 1.1), (0.7, 1.5), 27, joint=0.014, round_=0.02, wander=0.006, split=0.1),
                  [((0.1, 0.1, 0.1), 0.55), ((0.14, 0.135, 0.125), 0.3), ((0.07, 0.072, 0.08), 0.15)], (0.03, 0.028, 0.026), bump=0.02, wet=1.0, soot=0.35)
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
    from_bm(name, bm, FLAGS, smooth=True)


ground("Floor", -40, 40, -30, 24, 0.5)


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


# ================================================================ the throne hall
BRONZE = simple_mat("Bronze", (0.17, 0.105, 0.05, 1), 0.38, 0.9, bump=0.35, bscale=26, var=0.5)
GILT = simple_mat("TarnishedGilt", (0.36, 0.24, 0.09, 1), 0.42, 0.9, bump=0.4, bscale=30, var=0.6)
COLD = (0.5, 0.68, 1.0)
COLDGLOW = emit_mat("ColdVein", (*COLD, 1), 3.2)
EMBER = emit_mat("Ember", (1.0, 0.2, 0.025, 1), 9.0)
NIGHT = cloth_mat("NightBlue", (0.018, 0.028, 0.095, 1), 0.7)
COURTGLASS = simple_mat("CourtGlass", (0.05, 0.06, 0.085, 1), 0.3, 0.0, bump=0.5, bscale=14, var=0.5)
sr = random.Random(5)
HW, Y0, Y1, WALLH = 9.0, -14.0, 24.0, 13.0
DAIS = Vector((0.0, 18.5, 0.0))
HEARTP = Vector((0.0, 20.2, 8.3))

# star-glass: near-black, thin cold veins, and warm light carried deep in the pieces nearest the ember
sgm, sn, sl = mat("StarGlass")
sbd = sn["Principled BSDF"]
sbd.inputs["Base Color"].default_value = (0.02, 0.028, 0.05, 1)
sge = sn.new("ShaderNodeNewGeometry")
dirt = node(sn, "ShaderNodeTexNoise", Scale=2.4, Detail=8.0)
sl.new(sge.outputs["Position"], dirt.inputs["Vector"])
sl.new(mrange(sn, sl, dirt.outputs["Fac"], 0.4, 0.7, 0.06, 0.4), sbd.inputs["Roughness"])
svn = node(sn, "ShaderNodeTexNoise", Scale=0.34, Detail=3.0, Distortion=1.2)
sl.new(sge.outputs["Position"], svn.inputs["Vector"])
vein = mrange(sn, sl, math_(sn, sl, "ABSOLUTE", math_(sn, sl, "SUBTRACT", svn.outputs["Fac"], 0.5)), 0.0, 0.0022, 3.0, 0.0)
far = sn.new("ShaderNodeVectorMath")
far.operation = "DISTANCE"
sl.new(sge.outputs["Position"], far.inputs[0])
far.inputs[1].default_value = HEARTP
warm = mrange(sn, sl, far.outputs["Value"], 3.4, 0.8)
sl.new(mixc(sn, sl, warm, (*COLD, 1), (1.0, 0.16, 0.02, 1)), sbd.inputs["Emission Color"])
sl.new(math_(sn, sl, "ADD", vein, math_(sn, sl, "MULTIPLY", math_(sn, sl, "POWER", warm, 2.5), 0.3)), sbd.inputs["Emission Strength"])


def crystal(bm, p, d_, L, r):
    """A six-sided prism of uneven faces with an off-centre point."""
    M = Matrix.Translation(p) @ Vector(d_).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    tw = sr.uniform(0, 6)
    ks = [sr.uniform(0.75, 1.2) for _ in range(6)]
    rings = []
    for z, f in ((-0.3, 1.0), (L * sr.uniform(0.3, 0.45), sr.uniform(0.92, 1.06)), (L * sr.uniform(0.66, 0.84), 0.8)):
        rings.append([bm.verts.new(M @ Vector((r * f * ks[k] * math.cos(tw + k * math.pi / 3),
                                               r * f * ks[k] * math.sin(tw + k * math.pi / 3), z + r * 0.3 * ks[k]))) for k in range(6)])
    tip = bm.verts.new(M @ Vector((r * sr.uniform(-0.4, 0.4), r * sr.uniform(-0.4, 0.4), L)))
    for a, b in zip(rings, rings[1:]):
        for k in range(6):
            bm.faces.new((a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]))
    for k in range(6):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % 6], tip))


def ring(name, r0, sec, material, M, segs=96, notch=0, skip=(9.0, 9.0)):
    """A bronze hoop with raised studs; skip = (a0, a1) leaves a broken gap."""
    bm = bmesh.new()
    for k in range(segs):
        a0, a1 = 2 * math.pi * k / segs, 2 * math.pi * (k + 1) / segs
        if not skip[0] < a0 < skip[1]:
            p, q = Vector((math.cos(a0) * r0, math.sin(a0) * r0, 0)), Vector((math.cos(a1) * r0, math.sin(a1) * r0, 0))
            beam(bm, M @ p, M @ q, sec[0], sec[1], bevel=0)
    for k in range(notch):
        a = 2 * math.pi * k / notch
        if not skip[0] < a < skip[1]:
            add_box(bm, (r0, 0, sec[1] * 0.5), (sec[0] * (1.3 if k % 5 == 0 else 0.7), 0.06, 0.07), M @ Matrix.Rotation(a, 4, "Z"), bevel=0.01)
    return from_bm(name, bm, material)


# Side walls: five bays of tall two-light windows; the wall heads fall towards the dais, where the star came in
BAYS = [3.4 + 7.2 * k for k in range(5)]
LEN = Y1 - Y0


def head(u, s):
    y = Y0 + u if s < 0 else Y1 - u
    drop = max(0.0, (y - 7.0) / 17.0)
    return WALLH - drop ** 1.5 * (7.5 if s < 0 else 5.5) - (0.5 + 1.6 * drop) * max(0.0, fbm(u, s * 5.0, 0.6, 7.0) + 0.25)


for s in (-1, 1):
    M = frame(Vector((s * HW, Y0 if s < 0 else Y1, 0)), Vector((0, -s, 0)), Vector((-s, 0, 0)))
    ops = [((u if s < 0 else LEN - u) - 1.15, (u if s < 0 else LEN - u) + 1.15, 3.2, 10.6, "pointed") for u in BAYS]
    facade(f"Wall{s}", M, LEN, lambda u, s=s: head(u, s), ops, 1.1, ASHLAR, seed=4 + s, step=0.2)
    whole = [o for o in ops if head((o[0] + o[1]) / 2, s) > 10.8]
    db = bmesh.new()
    surrounds(db, M, whole, 1.1, 3)
    for (u0, u1, v0, v1, _k) in whole:  # mullion, transom, a Y of tracery
        uc = (u0 + u1) / 2
        beam(db, M @ Vector((uc, -0.5, v0)), M @ Vector((uc, -0.5, v1 - 1.5)), 0.2, 0.24)
        beam(db, M @ Vector((u0, -0.5, v0 + 3.6)), M @ Vector((u1, -0.5, v0 + 3.6)), 0.14, 0.2)
        for t in (-1, 1):
            beam(db, M @ Vector((uc, -0.5, v1 - 1.55)), M @ Vector((uc + t * 0.72, -0.5, v1 - 0.75)), 0.16, 0.2)
    from_bm(f"WallDress{s}", db, ASHLAR)
    pb = bmesh.new()  # clustered shafts between the bays, each carrying the spring of an arch
    for k in range(6):
        y = Y0 - 0.2 + 7.2 * k
        top = min(8.6, head(max(0.3, min(LEN - 0.3, y - Y0 if s < 0 else Y1 - y)), s) - 0.6)
        for dx, dy, r in ((0.35, 0, 0.3), (0.2, -0.36, 0.17), (0.2, 0.36, 0.17)):
            r_ = bmesh.ops.create_cone(pb, cap_ends=True, segments=16, radius1=r, radius2=r, depth=top)
            bmesh.ops.translate(pb, verts=r_["verts"], vec=(s * (HW - dx), y, top / 2))
        add_box(pb, (s * (HW - 0.35), y, 0.3), (1.1, 1.3, 0.6), None, bevel=0.08)
        add_box(pb, (s * (HW - 0.35), y, top), (1.0, 1.2, 0.36), None, bevel=0.1)
    from_bm(f"Shafts{s}", pb, ASHLAR)


def arch_at(t, side, y):
    a = t * math.radians(68)
    return Vector((side * (HW - 0.6 - (1 - math.cos(a)) * 13.4), y, 8.7 + math.sin(a) * 9.0))


# Stone arches over the hall: the first two whole, the next two broken off, the rest gone
ab = bmesh.new()
for k, ends in enumerate(((1.0, 1.0), (1.0, 1.0), (0.4, 0.22), (0.18, 0.1))):
    for side, end in zip((-1, 1), ends):
        for j in range(int(26 * end)):
            beam(ab, arch_at(j / 26, side, Y0 + 7.0 + 7.2 * k), arch_at((j + 1) / 26, side, Y0 + 7.0 + 7.2 * k), 0.75, 0.62, bevel=0.03)
from_bm("Arches", ab, ASHLAR)
rb = bmesh.new()  # charred rafters still lying across the first arches
for k in range(16):
    x, z = -7.5 + k + random.uniform(-0.2, 0.2), 17.2 - abs(-7.5 + k) * 0.75
    beam(rb, Vector((x, Y0 - 1, z)), Vector((x, Y0 + 7.0 + (7.4 if k % 3 else 11 * random.random()), z - random.uniform(0, 0.4))), 0.24, 0.3)
from_bm("Rafters", rb, CHAR)

# The end wall is gone but for two stumps: past it, the ruined city under the dusk
for s in (-1, 1):
    M = frame(Vector((-HW - 0.5 if s < 0 else 4.6, Y1, 0)), Vector((1, 0, 0)), Vector((0, -1, 0)))
    facade(f"End{s}", M, 4.9, lambda u, s=s: (8.8 - 1.45 * u if s < 0 else 1.6 + 1.5 * u) + 0.8 * fbm(u, s, 0.9), [], 1.3, ASHLAR, seed=20 + s, step=0.15)
for k in range(26):
    w, h = random.uniform(5, 9), random.uniform(-3, 5)
    M = frame(Vector((random.uniform(-70, 70), random.uniform(60, 130), -6)), Vector((1, 0, 0)), Vector((0, -1, 0)))
    facade(f"City{k}", M, w, lambda u, w=w, h=h: 6 + h + 3.5 * (1 - abs(u - w / 2) / (w / 2)), [], 6.0, RUBBLE, seed=60 + k, step=0.9)
for x, y, h in ((-24, 78, 22), (31, 92, 27)):
    lathe(f"RoundTower{x}", [(2.6, -8), (2.2, h), (2.6, h + 0.3), (0.0, h + 4)], 24, RUBBLE).location = (x, y, 0)

# The dais: broad worn steps, and her chair, high-backed and gilded
lb = bmesh.new()
for k in range(5):
    y0, w = DAIS.y - 5.2 + k * 0.72, 11.6 - k * 0.7
    for j in range(7):
        add_box(lb, (-w / 2 + w / 7 * (j + 0.5), (y0 + 23.0) / 2, 0.1 + 0.24 * k + random.uniform(-0.015, 0.01)), (w / 7 - 0.015, 23.0 - y0, 0.26), None, bevel=0.03)
from_bm("Dais", lb, ASHLAR)
DZ = 1.2
tb, gb = bmesh.new(), bmesh.new()
add_box(tb, (0, DAIS.y, DZ + 0.45), (1.7, 1.3, 0.3), None, bevel=0.04)
for s in (-1, 1):
    add_box(tb, (s * 0.82, DAIS.y, DZ + 0.62), (0.18, 1.3, 1.24), None, bevel=0.03)
    add_box(tb, (s * 0.82, DAIS.y + 0.6, DZ + 2.0), (0.24, 0.24, 4.0), None, bevel=0.04)
    r_ = bmesh.ops.create_cone(gb, cap_ends=True, segments=8, radius1=0.2, radius2=0.0, depth=0.8)
    bmesh.ops.translate(gb, verts=r_["verts"], vec=(s * 0.82, DAIS.y + 0.6, DZ + 4.4))
    add_box(gb, (s * 0.82, DAIS.y - 0.05, DZ + 1.28), (0.24, 1.36, 0.1), None, bevel=0.03)
for k in range(6):
    x = -0.62 + k * 0.25
    beam(tb, Vector((x, DAIS.y + 0.6, DZ + 0.5)), Vector((x, DAIS.y + 0.6, DZ + 5.0 - abs(x) * 0.9)), 0.2, 0.1)
for k in range(8):  # her sign, a broken star in gilt
    a, c = 2 * math.pi * k / 8 + 0.2, Vector((0, DAIS.y + 0.5, DZ + 3.5))
    beam(gb, c, c + Vector((math.cos(a), 0, math.sin(a))) * (0.52 if k % 2 else 0.3), 0.06, 0.05)
from_bm("Chair", tb, OAK)
from_bm("ChairGilt", gb, GILT)


def rand_dir():
    return Vector((sr.gauss(0, 1), sr.gauss(0, 1), sr.gauss(0, 1))).normalized()


# The Ember Heart: the star's broken core in a burst of black glass, hung in the cradle that was meant to bind it
hb = bmesh.new()
for k in range(70):
    v = rand_dir()
    if v.y < -0.35 and abs(v.x) < 0.65 and -0.7 < v.z < 0.6:
        continue  # the wound that faces the hall
    crystal(hb, HEARTP + v * 0.95, v + Vector((0, 0, 0.12)), sr.uniform(0.9, 2.7) * (1.35 if v.z > 0.4 else 1.0), sr.uniform(0.2, 0.46))
from_bm("HeartGlass", hb, sgm)
eb = bmesh.new()
uv_blob(eb, HEARTP, (0.78, 0.78, 0.86), 7, 0.75, 18, 12)
from_bm("HeartEmber", eb, EMBER)
cg = bmesh.new()  # plates of black glass over the ember, light in the gaps
for k in range(60):
    stone_hull(cg, HEARTP + rand_dir() * 0.84, sr.uniform(0.2, 0.36), 300 + k, 0.8)
from_bm("HeartCrust", cg, sgm)
CR = Matrix.Translation(HEARTP)
ring("Cradle1", 3.1, (0.26, 0.3), BRONZE, CR @ Matrix.Rotation(math.radians(78), 4, "X"), notch=56, skip=(0.35, 1.15))
ring("Cradle2", 3.5, (0.2, 0.22), BRONZE, CR @ Matrix.Rotation(math.radians(24), 4, "Y") @ Matrix.Rotation(math.radians(14), 4, "X"), notch=40, skip=(3.9, 4.5))
ch = bmesh.new()
for a, b in (((-8.4, 16.5, 9.4), (-3.0, 20.2, 9.3)), ((8.4, 16.5, 9.9), (3.0, 20.0, 8.9)), ((-8.4, 23.0, 5.8), (-2.5, 20.6, 6.4)), ((8.4, 23.0, 6.8), (2.6, 20.6, 6.6))):
    a, b = Vector(a), Vector(b)
    n_ = int((b - a).length / 0.24)
    for k in range(n_):
        t = (k + 0.5) / n_
        p = a.lerp(b, t) - Vector((0, 0, math.sin(math.pi * t)))
        add_box(ch, (0, 0, 0), (0.26, 0.16, 0.06) if k % 2 else (0.26, 0.06, 0.16), Matrix.Translation(p) @ (b - a).to_track_quat("X", "Z").to_matrix().to_4x4(), bevel=0.02)
from_bm("Chains", ch, IRON)

# Star-glass has rooted in the dais behind the chair and climbs the broken walls
cb = bmesh.new()
for k in range(64):
    x = sr.uniform(-8.2, 8.2)
    if abs(x) < 1.5:
        continue
    y = DAIS.y + sr.uniform(-0.6, 4.2) + (0 if abs(x) < 5 else sr.uniform(-5, 0))
    L = sr.uniform(0.7, 2.2) + 3.6 * max(0, abs(x) / 8.2 - 0.25) * sr.random()
    crystal(cb, Vector((x, y, 1.0 if abs(x) < 5 else 0.0)), Vector((x * 0.07 + sr.uniform(-0.25, 0.25), sr.uniform(-0.3, 0.1), 1)), L, L * sr.uniform(0.1, 0.16))
from_bm("StarGlassDais", cb, sgm)

# Cold cracks run down the hall floor from the dais
fb = bmesh.new()
fr = random.Random(12)


def floor_crack(p, ang, length, w, depth=0):
    L = 0.0
    while L < length:
        st_ = fr.uniform(0.25, 0.6)
        ang += fr.uniform(-0.38, 0.38)
        q = p + Vector((math.cos(ang), math.sin(ang), 0)) * st_
        if abs(q.x) > HW - 0.8:
            return
        t = max(0.006, w * (1 - 0.8 * L / length))
        beam(fb, Vector((p.x, p.y, G(p.x, p.y) + 0.004)), Vector((q.x, q.y, G(q.x, q.y) + 0.004)), t, 0.01, bevel=0)
        if depth < 2 and fr.random() < 0.07:
            floor_crack(q, ang + fr.choice((-1, 1)) * fr.uniform(0.5, 1.1), length * 0.4, w * 0.5, depth + 1)
        p, L = q, L + st_


for x, a in ((-3.6, -1.9), (-0.6, -1.55), (3.4, -1.3)):
    floor_crack(Vector((x, DAIS.y - 5.3, 0)), a, 13.0, 0.012)
from_bm("FloorCracks", fb, COLDGLOW)


# The court that stayed: her people, kneeling where they knelt that night, turned to dark glass
def kneeler(bm, seed):
    lean = random.Random(seed).uniform(0.1, 0.32)
    segs, rows = 26, []
    for r, z in ((0.44, 0.0), (0.42, 0.18), (0.33, 0.42), (0.27, 0.66), (0.29, 0.86), (0.2, 0.98), (0.1, 1.03)):
        row = []
        for k in range(segs):
            a = 2 * math.pi * k / segs
            fold = 1 + (0.1 * math.sin(a * 7 + seed) + 0.05 * math.sin(a * 13)) * max(0.0, 1 - z * 1.1)
            row.append(bm.verts.new((r * fold * math.cos(a) * 0.92, r * fold * math.sin(a) * (1.35 if z < 0.3 else 0.8) + lean * z * z, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    uv_blob(bm, (0, lean * 1.25 + 0.05, 1.12), (0.125, 0.15, 0.17), seed, 0.08, 14, 10)
    for s in (-1, 1):  # arms, hands joined before the breast
        beam(bm, Vector((s * 0.25, lean * 0.7, 0.86)), Vector((s * 0.2, lean + 0.24, 0.6)), 0.12, 0.12, bevel=0.04)
        beam(bm, Vector((s * 0.2, lean + 0.24, 0.6)), Vector((s * 0.02, lean + 0.42, 0.82)), 0.09, 0.09, bevel=0.03)


KN = [base_mesh(f"Kneeler{k}", lambda bm, k=k: kneeler(bm, k), COURTGLASS) for k in range(5)]
kr = random.Random(3)
gk = bmesh.new()
for side in (-1, 1):
    for row in range(6):
        for c in range(3):
            if kr.random() < 0.16:
                continue
            x, y = side * (3.0 + 1.55 * c) + kr.uniform(-0.2, 0.2), -7.6 + row * 3.0 + kr.uniform(-0.4, 0.4)
            inst("Courtier", KN[kr.randrange(5)], (x, y, G(x, y)), (0, 0, kr.uniform(-0.25, 0.25)), kr.uniform(0.95, 1.12))
            for _ in range(kr.randrange(2, 5) if kr.random() < 0.5 else 0):  # splinters broken out through the back
                crystal(gk, Vector((x + kr.uniform(-0.2, 0.2), y - 0.12, kr.uniform(0.5, 0.95))), Vector((kr.uniform(-0.7, 0.7), -0.7, kr.uniform(0.3, 1.0))), kr.uniform(0.25, 0.75), kr.uniform(0.04, 0.08))
from_bm("CourtSplinters", gk, sgm)

# Dead emberlight lamps by the score, on chains from the arches; a few still hold a cold spark
GLASS_T = [glass_mat(f"Blown{k}", c) for k, c in enumerate(((0.75, 0.85, 0.95, 1), (0.6, 0.68, 0.85, 1)))]
GLOBE = [lathe(f"Globe{k}", [(0.0, 0.0), (0.05, 0.01), (0.15, 0.08), (0.19, 0.2), (0.15, 0.33), (0.07, 0.4), (0.06, 0.48), (0.0, 0.47)], 18, GLASS_T[k]).data for k in range(2)]
for k in range(2):
    bpy.data.objects[f"Globe{k}"].location = (0, 0, -500)
ib = bmesh.new()
for y in (Y0 + 7.0, Y0 + 14.2):
    for k in range(13):
        x = -7.2 + 1.2 * k + kr.uniform(-0.2, 0.2)
        z = 7.4 + 1.5 * abs(math.sin(k * 1.7)) + abs(x) * 0.1
        beam(ib, Vector((x, y, z + 0.5)), Vector((x, y, 17.0 - abs(x) * 0.9)), 0.025, 0.025, bevel=0)
        add_box(ib, (x, y, z + 0.5), (0.18, 0.18, 0.05), None, bevel=0.01)
        inst("HungGlobe", GLOBE[k % 2], (x, y, z), (0, 0, k), 1.15)
        if k in (3, 8, 11):
            ub = bmesh.new()
            uv_blob(ub, (x, y, z + 0.25), (0.05, 0.05, 0.08), 3, 0.4)
            from_bm("Spark", ub, COLDGLOW)
            light("SparkLight", (x, y, z + 0.25), 40, COLD, 0.1)
            halo("SparkHalo", (x, y, z + 0.25), 0.9, 0.1, col=(*COLD, 1))
from_bm("LampChains", ib, IRON)

# Her banners, night blue and tarnished gilt, on the shafts
for s in (-1, 1):
    for k in range(3):
        y, x = Y0 + 7.0 + 7.2 * k, s * (HW - 0.9)
        bm = bmesh.new()
        rows = [[bm.verts.new((x - s * (0.1 + 0.13 * i / 34 * math.sin(j * 0.75 + k * 2 + i * 0.06)), y - 0.75 + 0.125 * j, 8.2 - 5.0 * i / 34)) for j in range(13)] for i in range(35)]
        for i in range(34):
            for j in range(12):
                if i <= 25 or noise.noise(Vector((j * 0.6 + k * 5, i * 0.25, s))) < 0.42 - (i - 25) * 0.09:
                    bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
        from_bm(f"Banner{s}{k}", bm, NIGHT, smooth=True)
        sg = bmesh.new()
        c = Vector((x - s * 0.3, y, 6.1))
        for j in range(8):
            a_ = 2 * math.pi * j / 8
            beam(sg, c, c + Vector((0, math.cos(a_), math.sin(a_))) * (0.5 if j % 2 == 0 else 0.28), 0.05, 0.03, bevel=0)
        beam(sg, Vector((x - s * 0.1, y - 0.95, 8.25)), Vector((x - s * 0.1, y + 0.95, 8.25)), 0.08, 0.08)
        from_bm(f"BannerSign{s}{k}", sg, GILT)

# What came down with the roof: broken arch stones and grit
fl = bmesh.new()
for k in range(330):
    x, y = kr.choice((-1, 1)) * (HW - 0.6 - abs(kr.gauss(0, 1.1))), kr.uniform(Y0, Y1 - 2)
    r = kr.uniform(0.06, 0.3) * (1.5 if y > 6 else 0.8)
    stone_hull(fl, Vector((x, y, G(x, y) + r * 0.35)), r, 900 + k, 0.7)
for k in range(260):
    x, y = kr.uniform(-HW, HW), kr.uniform(-12, 13)
    stone_hull(fl, Vector((x, y, G(x, y) + 0.01)), kr.uniform(0.015, 0.06), 2000 + k, 0.6)
from_bm("Fallen", fl, ASHLAR)

# Light: the ember, the cold in the glass, the dusk through the west windows
light("EmberLight", HEARTP + Vector((0, -1.9, -0.3)), 1100, (1.0, 0.36, 0.1), 0.6).visible_camera = False
light("CourtRim", (0, 13.5, 4.5), 420, (0.6, 0.68, 0.95), 1.6).visible_camera = False
light("EmberChair", HEARTP + Vector((0, -1.0, -2.6)), 220, (1.0, 0.36, 0.1), 0.5).visible_camera = False
halo("EmberHalo", HEARTP, 3.6, 0.05, density=0.02, col=(1.0, 0.33, 0.08, 1))
for x in (-6.0, 6.0):
    light(f"DaisCold{x}", (x, 16.5, 2.4), 260, COLD, 1.0).visible_camera = False
for y in (-6.5, 0.7, 8.0):
    d_ = bpy.data.lights.new("Dusk", "AREA")
    d_.shape, d_.size, d_.size_y = "RECTANGLE", 2.6, 7.0
    d_.energy, d_.color = 1500, (0.5, 0.62, 0.95)
    o = obj("Dusk", d_)
    o.location = (-HW - 4.0, y, 9.5)
    o.rotation_euler = (Vector((HW, y + 1.5, 0.5)) - o.location).to_track_quat("-Z", "Y").to_euler()
    o.visible_camera = False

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
add_box(bm_, (0, 40, 24), (260, 240, 50))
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
co.location = (1.7, -12.6, 1.75)
target = Vector((-0.35, 20.0, 5.6))
cam.lens = 24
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
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "1.75"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
print("built", len(bpy.data.objects), "objects")
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
