"""The Solasi quarter (Act 4): the court of the Binding Lens, the great lens Queen Iseult's alchemists turned on the
fallen star. It cracked across, and star-glass has grown up through its steps. Standalone concept art, photoreal
Blender/Cycles. Not a game view. Metres, x east, y north, the lens at (0, 0) facing south.

Run (Blender as a Python module, `pip install bpy`):
  python 01_the_binding_lens.py -- out.png 32
  python ash_post.py out.png 01_the_binding_lens.jpg 0.6 1.1
Env: PCT=50 for half-size tests, NORENDER=1 to build only.
Self-contained: no exec, no pickle, no cache files. The mesh, stone and fire helpers are the same as in the Hospice pack
(2026-12-25-act4-hospice-last-lantern); everything from "the Binding Lens" down is this scene.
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
OUT = ARGS[0] if ARGS else "/tmp/lens.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 48
random.seed(4311)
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
    """Trodden court ground: gentle rises, a slight fall to the south."""
    return 0.12 * fbm(x, y, 0.11, 2.0) + 0.02 * fbm(x, y, 0.8, 5.0) + 0.01 * y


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


ground("Court", -60, 60, -40, 80, 0.6)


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

# ================================================================ the Binding Lens
BRONZE = simple_mat("Bronze", (0.17, 0.105, 0.05, 1), 0.38, 0.9, bump=0.35, bscale=26, var=0.5)
COLD = (0.5, 0.68, 1.0)
COLDGLOW = emit_mat("ColdVein", (*COLD, 1), 7.0)
EMBERPANE = emit_mat("EmberPane", (1.0, 0.2, 0.035, 1), 1.7)


def lens_glass():
    """Old greenish-free lead glass: clear, slightly blue, seedy with bubbles, dirt in the hollows."""
    m, n, l = mat("LensGlass")
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.62, 0.72, 0.86, 1)
    b.inputs["Transmission Weight"].default_value = 0.92
    b.inputs["IOR"].default_value = 1.35
    geo = n.new("ShaderNodeNewGeometry")
    d1 = node(n, "ShaderNodeTexNoise", Scale=1.3, Detail=8.0, Roughness=0.65)
    l.new(geo.outputs["Position"], d1.inputs["Vector"])
    l.new(mrange(n, l, d1.outputs["Fac"], 0.4, 0.7, 0.04, 0.5), b.inputs["Roughness"])
    bp = node(n, "ShaderNodeBump", Strength=0.25, Distance=0.02)
    l.new(d1.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    b.inputs["Emission Color"].default_value = (*COLD, 1)
    l.new(mrange(n, l, d1.outputs["Fac"], 0.45, 0.75, 0.0, 0.1), b.inputs["Emission Strength"])
    return m


LENSG = lens_glass()
sgm, sn, sl = mat("StarGlass")
sbd = sn["Principled BSDF"]
sbd.inputs["Base Color"].default_value = (0.025, 0.035, 0.06, 1)
sbd.inputs["Roughness"].default_value = 0.1
sge = sn.new("ShaderNodeNewGeometry")
svn = node(sn, "ShaderNodeTexNoise", Scale=0.28, Detail=2.0, Distortion=0.8)
sl.new(sge.outputs["Position"], svn.inputs["Vector"])
sbd.inputs["Emission Color"].default_value = (*COLD, 1)
sl.new(mrange(sn, sl, math_(sn, sl, "ABSOLUTE", math_(sn, sl, "SUBTRACT", svn.outputs["Fac"], 0.5)), 0.0, 0.0024, 5.0, 0.0), sbd.inputs["Emission Strength"])

R_LENS = 3.9
HUB = Vector((0, 0, 6.3))
TILT = Matrix.Translation(HUB) @ Matrix.Rotation(math.radians(-16), 4, "X") @ Matrix.Rotation(math.radians(90), 4, "X")
# Worn steps, each of separate blocks
lb = bmesh.new()
for k, (r, h) in enumerate(((6.4, 0.32), (5.5, 0.32), (4.6, 0.32))):
    z0 = G(0, 0) - 0.1 + 0.32 * k
    nseg = 26 - k * 3
    for j in range(nseg):
        a = 2 * math.pi * j / nseg
        w = 2 * r * math.tan(math.pi / nseg)
        M = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((r - 0.75, 0, z0 + h / 2 + random.uniform(-0.02, 0.015)))
        add_box(lb, (0, 0, 0), (1.5, w - 0.02, h), M, bevel=0.035)
r_ = bmesh.ops.create_cone(lb, cap_ends=True, segments=40, radius1=4.0, radius2=4.0, depth=0.9)
bmesh.ops.translate(lb, verts=r_["verts"], vec=(0, 0, G(0, 0) + 0.41))
TOP = G(0, 0) + 0.86
# Two battered piers carry the trunnions; each a stack of dressed blocks with a moulded cap
for s in (-1, 1):
    z = TOP
    k = 0
    while z < HUB.z - 0.6:
        h = random.uniform(0.42, 0.55)
        f = 1 - (z - TOP) / 9.0
        for t in ((-0.5, 0.5) if k % 2 else (-0.62, 0.38)):
            wd = 2.3 * f / 2
            add_box(lb, (s * 5.0, t * 2.3 * f + (0.12 * f if k % 2 == 0 else 0) * 2.3, z + h / 2), (1.35 * f, wd - 0.015, h - 0.012), None, bevel=0.03)
        z += h
        k += 1
    add_box(lb, (s * 5.0, 0, z + 0.12), (1.45, 1.9, 0.26), None, bevel=0.05)
from_bm("LensSteps", lb, ASHLAR)


def ring(name, r0, sec, material, M, segs=96, notch=0):
    """A bronze hoop: rectangular section swept round, with raised studs every so often."""
    bm = bmesh.new()
    rows = []
    for k in range(segs):
        a = 2 * math.pi * k / segs
        e = Vector((math.cos(a), math.sin(a), 0))
        rows.append([bm.verts.new(M @ (e * (r0 + dr) + Vector((0, 0, dz)))) for dr, dz in ((0, -sec[1]), (sec[0], -sec[1]), (sec[0], sec[1]), (0, sec[1]))])
    for k in range(segs):
        a, b = rows[k], rows[(k + 1) % segs]
        for j in range(4):
            bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]))
    for k in range(notch):
        a = 2 * math.pi * k / notch
        add_box(bm, (r0 + sec[0] * 0.5, 0, sec[1]), (sec[0] * (0.9 if k % 5 == 0 else 0.45), 0.05, 0.05), M @ Matrix.Rotation(a, 4, "Z"), bevel=0.01)
    return from_bm(name, bm, material)


ring("LensRing", R_LENS, (0.34, 0.24), BRONZE, TILT, notch=60)
ring("LensRingIn", R_LENS - 0.1, (0.12, 0.32), BRONZE, TILT)
gim = ring("Gimbal", R_LENS + 0.62, (0.2, 0.16), BRONZE, Matrix.Translation(HUB) @ Matrix.Rotation(math.radians(62), 4, "X"), notch=36)
bb = bmesh.new()
for s in (-1, 1):  # trunnions and their bearing blocks
    r_ = bmesh.ops.create_cone(bb, cap_ends=True, segments=24, radius1=0.24, radius2=0.24, depth=1.6, matrix=Matrix.Translation((s * 4.7, 0, HUB.z)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    add_box(bb, (s * 5.0, 0, HUB.z), (0.9, 0.9, 0.75), None, bevel=0.08)
    for t in (-1, 1):  # chains that once hauled it round, one hanging loose
        p = Vector((s * 5.35, t * 0.6, HUB.z - 0.3))
        for k in range(24):
            q = p + Vector((0.02 * math.sin(k), 0.0, -0.16 * k))
            if q.z < TOP:
                break
            add_box(bb, q, (0.05, 0.1, 0.17) if k % 2 else (0.1, 0.05, 0.17), None, bevel=0.015)
from_bm("LensIron", bb, BRONZE)

# The lens: a biconvex disc cut into shards by cracks that run from one star-shaped wound
WOUND = Vector((0.9, 0.7, 0))
prof = [(0.0, -0.42)] + [(R_LENS * math.sin(t), -0.42 * math.cos(t * 1.0) - 0.02) for t in [k * math.pi / 2 / 10 for k in range(1, 11)]]
full = bmesh.new()
segs = 72
top_, bot_ = [], []
for i in range(1, 15):
    rr_ = R_LENS * i / 14
    dz = 0.42 * math.sqrt(max(0.0, 1 - (rr_ / R_LENS) ** 2)) + 0.05
    top_.append([full.verts.new((rr_ * math.cos(2 * math.pi * k / segs), rr_ * math.sin(2 * math.pi * k / segs), dz)) for k in range(segs)])
    bot_.append([full.verts.new((rr_ * math.cos(2 * math.pi * k / segs), rr_ * math.sin(2 * math.pi * k / segs), -dz)) for k in range(segs)])
ct, cb_ = full.verts.new((0, 0, 0.47)), full.verts.new((0, 0, -0.47))
for k in range(segs):
    k2 = (k + 1) % segs
    full.faces.new((ct, top_[0][k], top_[0][k2]))
    full.faces.new((cb_, bot_[0][k2], bot_[0][k]))
    for i in range(13):
        full.faces.new((top_[i][k], top_[i + 1][k], top_[i + 1][k2], top_[i][k2]))
        full.faces.new((bot_[i][k], bot_[i][k2], bot_[i + 1][k2], bot_[i + 1][k]))
    full.faces.new((top_[13][k], bot_[13][k], bot_[13][k2], top_[13][k2]))
CUTS = [0.3, 0.75, 2.05, 2.4, 3.55, 4.2, 4.72, 5.75]
MISSING = 5  # this shard lies on the steps
crk = bmesh.new()
rs = random.Random(12)


def crack(p0, ang, length, w):
    """A hair of light on the lens's face from p0 along ang, wandering a little and thinning out."""
    prev, L = None, 0.0
    while L < length:
        off = 0.05 * noise.noise(Vector((p0.x * 3 + L * 2.2, ang * 5, 1.0))) * min(1.0, L)
        p = p0 + Vector((math.cos(ang) * L - math.sin(ang) * off, math.sin(ang) * L + math.cos(ang) * off, 0))
        if p.length > R_LENS - 0.03:
            break
        q = TILT @ (p + Vector((0, 0, 0.42 * math.sqrt(max(0.0, 1 - (p.length / R_LENS) ** 2)) + 0.055)))
        if prev is not None:
            t = w * (1 - 0.65 * L / min(length, 5.5))
            beam(crk, prev, q, max(t, 0.004), max(t, 0.004), bevel=0)
        prev = q
        L += 0.17


for i, a0 in enumerate(CUTS):
    a1 = CUTS[(i + 1) % len(CUTS)] + (2 * math.pi if i == len(CUTS) - 1 else 0)
    part = full.copy()
    for ang, side in ((a0, 1), (a1, -1)):
        nrm = Vector((-math.sin(ang), math.cos(ang), 0)) * side
        g_ = list(part.verts) + list(part.edges) + list(part.faces)
        res = bmesh.ops.bisect_plane(part, geom=g_, plane_co=WOUND, plane_no=nrm, clear_inner=True)
        edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        bmesh.ops.holes_fill(part, edges=edges)
    if i == MISSING:
        M = Matrix.Translation((1.7, -5.6, G(1.7, -5.6) + 0.75)) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(math.radians(24), 4, "X") @ Matrix.Rotation(-math.pi / 2 - (a0 + a1) / 2 + math.pi, 4, "Z") @ Matrix.Translation(-WOUND)
    else:
        mid = (a0 + a1) / 2
        M = TILT @ Matrix.Translation((math.cos(mid) * 0.035, math.sin(mid) * 0.035, rs.uniform(-0.05, 0.05))) @ Matrix.Rotation(rs.uniform(-0.012, 0.012), 4, "X")
    bmesh.ops.transform(part, matrix=M, verts=list(part.verts))
    from_bm(f"Shard{i}", part, LENSG, smooth=False)
    # cold light caught along the crack, brightest at the wound; finer cracks fork off it
    crack(WOUND, a0, 9.0, 0.016)
    for _ in range(3):
        L = rs.uniform(0.5, 3.0)
        crack(WOUND + Vector((math.cos(a0), math.sin(a0), 0)) * L, a0 + rs.choice((-1, 1)) * rs.uniform(0.5, 1.2), rs.uniform(0.5, 1.8), 0.007)
for r in (0.45, 0.8, 1.35):  # broken rings of the first blow
    for k in range(5):
        a = rs.uniform(0, 6.28)
        crack(WOUND + Vector((math.cos(a), math.sin(a), 0)) * r, a + 1.5 + rs.uniform(-0.2, 0.2), r * rs.uniform(0.5, 1.0), 0.008)
from_bm("Cracks", crk, COLDGLOW)
uv_ = bmesh.new()
uv_blob(uv_, TILT @ (WOUND + Vector((0, 0, 0.45))), (0.09, 0.09, 0.09), 3, 0.5)
from_bm("Wound", uv_, COLDGLOW)
light("LensLight", TILT @ Vector((0.5, 0.4, 1.6)), 900, COLD, 1.2)
light("LensBack", TILT @ Vector((0.6, 0.5, -1.8)), 260, COLD, 1.0).visible_camera = False
halo("LensHalo", HUB, 6.0, 0.028, density=0.02, col=(*COLD, 1))

# star-glass come up through the steps on the lens's right
cb = bmesh.new()
sr = random.Random(5)


def crystal(bm, p, d_, L, r):
    q = Vector(d_).normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    M = Matrix.Translation(p) @ q
    tw = sr.uniform(0, 6)
    ring0 = [bm.verts.new(M @ Vector((r * math.cos(tw + k * math.pi / 3) * sr.uniform(0.8, 1.15), r * math.sin(tw + k * math.pi / 3), -0.3))) for k in range(6)]
    ring1 = [bm.verts.new(M @ Vector((r * 0.86 * math.cos(tw + k * math.pi / 3), r * 0.86 * math.sin(tw + k * math.pi / 3), L * sr.uniform(0.66, 0.84)))) for k in range(6)]
    tip = bm.verts.new(M @ Vector((r * sr.uniform(-0.3, 0.3), r * sr.uniform(-0.3, 0.3), L)))
    for k in range(6):
        bm.faces.new((ring0[k], ring0[(k + 1) % 6], ring1[(k + 1) % 6], ring1[k]))
        bm.faces.new((ring1[k], ring1[(k + 1) % 6], tip))


for k in range(46):
    a, r = sr.gauss(-0.35, 0.45), sr.uniform(3.2, 8.0)
    p = Vector((r * math.cos(a), r * math.sin(a), 0))
    p.z = G(p.x, p.y) + max(0, (6.4 - r) * 0.3)
    out = Vector((math.cos(a), math.sin(a), 0))
    L = sr.uniform(0.4, 1.4) if r > 6 else sr.uniform(0.8, 3.6)
    crystal(cb, p, out * sr.uniform(0.2, 0.9) + Vector((sr.uniform(-0.2, 0.2), 0, 1)), L, L * sr.uniform(0.11, 0.17))
from_bm("StarGlassNear", cb, sgm)
light("GlassGlow", (6.2, -2.6, 1.5), 120, COLD, 0.6)

# bronze meridian lines let into the court, running to the lens, with ringed stars where they cross
ml = bmesh.new()


def inlay(p, q, w):
    n_ = max(1, int((q - p).length / 0.5))
    for k in range(n_):
        a, b = p.lerp(q, k / n_), p.lerp(q, (k + 1) / n_)
        a, b = Vector((a.x, a.y, G(a.x, a.y) + 0.018)), Vector((b.x, b.y, G(b.x, b.y) + 0.018))
        beam(ml, a, b, w, 0.02, bevel=0)


for k in range(13):
    a = math.pi + math.pi * (k + 0.5) / 13
    inlay(Vector((6.6 * math.cos(a), 6.6 * math.sin(a), 0)), Vector((26 * math.cos(a), 26 * math.sin(a), 0)), 0.085)
for r in (8.6, 9.0, 14.5, 21.0):
    for k in range(70):
        a0, a1 = math.pi + math.pi * k / 70, math.pi + math.pi * (k + 1) / 70
        inlay(Vector((r * math.cos(a0), r * math.sin(a0), 0)), Vector((r * math.cos(a1), r * math.sin(a1), 0)), 0.07)
from_bm("Meridians", ml, BRONZE)


# ================================================================ the quarter round the court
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


# the college: a long hall on the left, tall two-light windows, embers still alive behind them
WX, WY0, WY1 = -14.5, 16.0, -10.0
col_ops = [(u - 0.85, u + 0.85, 2.2, 7.2, "pointed") for u in (3.4, 8.2, 13.0, 17.8, 22.6)]
Mc, Wc = wall("College", (WX, WY1), (WX, WY0), (1, 0), 9.0, ops=col_ops, material=RUBBLE, seed=4)
panes("CollegePanes", Mc, col_ops, 0.75, EMBERPANE)
tr = bmesh.new()
for (u0, u1, v0, v1, *_r) in col_ops:  # mullion, a Y of tracery, glazing bars
    uc = (u0 + u1) / 2
    beam(tr, Mc @ Vector((uc, -0.45, v0)), Mc @ Vector((uc, -0.45, v1 - 1.0)), 0.16, 0.2)
    for s in (-1, 1):
        beam(tr, Mc @ Vector((uc, -0.45, v1 - 1.05)), Mc @ Vector((uc + s * 0.5, -0.45, v1 - 0.45)), 0.13, 0.18)
from_bm("Tracery", tr, ASHLAR)
gb = bmesh.new()
for (u0, u1, v0, v1, *_r) in col_ops:
    for k in range(9):
        z = v0 + 0.45 * (k + 1)
        beam(gb, Mc @ Vector((u0, -0.55, z)), Mc @ Vector((u1, -0.55, z)), 0.03, 0.03)
    for k in (1, 2, 4, 5):
        u = u0 + (u1 - u0) * k / 6
        beam(gb, Mc @ Vector((u, -0.55, v0)), Mc @ Vector((u, -0.55, v1 - 0.7)), 0.025, 0.025)
from_bm("Glazing", gb, IRON)
bt = bmesh.new()
for u in (1.0, 5.8, 10.6, 15.4, 20.2, 25.0):  # stepped buttresses between the windows
    for z0, z1, d_ in ((-1, 3.4, 1.5), (3.4, 6.2, 1.0), (6.2, 8.0, 0.55)):
        add_box(bt, (u, d_ / 2, (z0 + z1) / 2), (0.95, d_, z1 - z0), Mc, bevel=0.04)
        beam(bt, Mc @ Vector((u, d_ + 0.05, z1 - 0.05)), Mc @ Vector((u, d_ * 0.45, z1 + 0.45)), 0.95, 0.12)
from_bm("Buttresses", bt, ASHLAR)
gz = G(WX, 0)


def burnt(s, t):
    return noise.noise(Vector((s * 5, t * 3, 3.0))) > 0.22 or (0.5 < s < 0.72 and t > 0.25 + 0.3 * noise.noise(Vector((s * 20, 1, 1))))


roof_plane("CollegeRoof", Vector((WX + 0.35, WY1 - 0.3, gz + 8.8)), Vector((WX + 0.35, WY0 + 0.3, gz + 8.8)), Vector((WX - 5.0, WY0 + 0.3, gz + 14.4)), Vector((WX - 5.0, WY1 - 0.3, gz + 14.4)), SLATE, burnt, 0.3, sag=0.4, seed=2)
wall("CollegeGable", (WX - 10, WY1), (WX, WY1), (0, -1), 9.0, top=lambda s: 9.0 + 5.6 * (1 - abs(s - 5) / 5), seed=6)
rb = bmesh.new()
for k in range(22):
    y = WY1 + 0.6 + k * 1.2
    f_ = random.uniform(0.75, 1.0)
    a = Vector((WX, y, gz + 8.7))
    beam(rb, a, a.lerp(Vector((WX - 5, y, gz + 14.2)), f_), 0.15, 0.2)
from_bm("CollegeRafters", rb, CHAR)
for y in (-4.5, 0.5, 5.0, 10.0):
    light("Library", (WX + 1.9, y, 4.2), 210, (1.0, 0.3, 0.08), 0.8)
light("LibraryIn", (WX - 4, 3, 9.5), 1500, (1.0, 0.34, 0.1), 1.0)
smoke_column(WX - 5, 6, 9, 2.6, 40, 0.16, lean=(0.3, 0.12), name="LibrarySmoke", glow=0.0, spread=4.0)

# workshops on the right: limewashed glassmakers' houses with racks of blown lamps, all dark
hr_ops = [(1.2, 3.2, 0.0, 2.5, "round", "door"), (5.0, 7.2, 0.9, 2.4, "rect"), (1.5, 2.4, 4.0, 5.3, "rect"), (5.6, 6.5, 4.0, 5.3, "rect")]
Mr, Wr = wall("Workshop", (15.0, 1.5), (15.0, -7.0), (-1, 0), 6.4, ops=hr_ops, material=RUBBLE_LIME, top=lambda s: 6.2 + 4.0 * (1 - abs(s - 4.25) / 4.25), seed=31)
wall("WorkshopSide", (15.0, -7.0), (24.0, -7.0), (0, -1), 6.2, material=RUBBLE_LIME, seed=32)
roof_plane("WorkshopRoof", Vector((14.7, -7.4, gz + 6.0)), Vector((25, -7.4, gz + 6.0)), Vector((25, -2.75, gz + 10.3)), Vector((14.7, -2.75, gz + 10.3)), SLATE, lambda s, t: noise.noise(Vector((s * 8, t * 4, 6.0))) > 0.5, 0.25, sag=0.2, seed=12)
roof_plane("WorkshopRoofN", Vector((25, 1.9, gz + 6.0)), Vector((14.7, 1.9, gz + 6.0)), Vector((14.7, -2.75, gz + 10.3)), Vector((25, -2.75, gz + 10.3)), SLATE, None, 0.25, sag=0.2, seed=13)
hr2 = [(0.9, 2.6, 0.0, 2.4, "pointed", "door"), (4.2, 5.2, 1.2, 2.5, "rect"), (1.4, 2.2, 4.4, 5.7, "rect"), (4.4, 5.2, 4.4, 5.7, "rect")]
wall("Workshop2", (12.5, 14.0), (19.0, 14.0), (0, -1), 7.0, ops=hr2, material=RUBBLE, top=lambda s: 6.6 + 3.4 * (1 - abs(s - 3.25) / 3.25) - 0.9 * max(0, fbm(s, 3, 0.7)), seed=41)
wall("Workshop3", (4.0, 21.0), (12.0, 21.0), (0, -1), 8.0, ops=[(1.5, 2.4, 3.8, 5.0, "rect"), (5.4, 6.3, 3.8, 5.0, "rect")], material=RUBBLE_LIME, top=lambda s: 7.0 + 4.0 * (1 - abs(s - 4) / 4), seed=42, step=0.3)
GLASS_T = [glass_mat(f"Blown{k}", c) for k, c in enumerate(((0.75, 0.85, 0.95, 1), (0.35, 0.5, 0.85, 1), (0.55, 0.4, 0.75, 1), (0.8, 0.82, 0.8, 1)))]
GLOBE = [lathe(f"Globe{k}", [(0.0, 0.0), (0.05, 0.01), (0.15, 0.08), (0.19, 0.2), (0.15, 0.33), (0.07, 0.4), (0.06, 0.48), (0.0, 0.47)], 18, GLASS_T[k]).data for k in range(4)]
for k in range(4):
    bpy.data.objects[f"Globe{k}"].location = (0, 0, -500)
rk = bmesh.new()
for (x, y0, y1) in ((13.6, -6.4, -2.6),):  # the lamp rack: three shelves of finished lamps nobody collected
    for z in (0.5, 1.15, 1.8):
        add_box(rk, (x, (y0 + y1) / 2, G(x, y0) + z), (0.5, y1 - y0, 0.05), None, bevel=0.008)
        for k in range(8):
            if random.random() < 0.8:
                inst("LampOnShelf", GLOBE[random.randrange(4)], (x + random.uniform(-0.1, 0.1), y0 + 0.3 + k * 0.46, G(x, y0) + z + 0.03), (0, 0, k), random.uniform(0.75, 1.0))
    for y in (y0, (y0 + y1) / 2, y1):
        add_box(rk, (x, y, G(x, y0) + 1.0), (0.5, 0.08, 2.1), None, bevel=0.008)
from_bm("LampRack", rk, OAK_GREY)

# dead emberlight lamps on iron standards; in one a cold spark still lives
LAMPS = ((-8.6, -11.5, 0), (9.4, -12.4, 1), (-9.0, 9.0, 1), (10.6, 7.0, 0), (-3.6, -20.6, 0))
ib = bmesh.new()
for x, y, lit in LAMPS:
    z = G(x, y)
    add_box(ib, (x, y, z + 0.2), (0.5, 0.5, 0.4), None, bevel=0.05)
    beam(ib, Vector((x, y, z + 0.3)), Vector((x, y, z + 3.3)), 0.09, 0.09)
    for a in range(4):
        d_ = Vector((math.cos(a * math.pi / 2), math.sin(a * math.pi / 2), 0))
        c = Vector((x, y, z + 3.3))
        for t in range(6):
            a0, a1 = math.pi * t / 6, math.pi * (t + 1) / 6
            beam(ib, c + d_ * 0.27 * math.sin(a0) + Vector((0, 0, 0.32 - 0.32 * math.cos(a0))), c + d_ * 0.27 * math.sin(a1) + Vector((0, 0, 0.32 - 0.32 * math.cos(a1))), 0.025, 0.025, bevel=0)
    beam(ib, Vector((x, y, z + 3.9)), Vector((x, y, z + 4.15)), 0.06, 0.06)
    inst("StreetGlobe", GLOBE[0], (x, y, z + 3.33), (0, 0, 0), 1.25)
    if lit:
        ub = bmesh.new()
        uv_blob(ub, (x, y, z + 3.6), (0.05, 0.05, 0.08), 3, 0.4)
        from_bm("Spark", ub, COLDGLOW)
        light("SparkLight", (x, y, z + 3.62), 55, COLD, 0.1)
        halo("SparkHalo", (x, y, z + 3.6), 1.1, 0.12, col=(*COLD, 1))
from_bm("LampIron", ib, IRON)

# the star tower behind, its sighting ring bent, star-glass out through the head
TW = Vector((7.0, 46.0, 0))
lathe("StarTower", [(4.2, -1), (3.9, 6), (3.6, 19.6), (4.0, 20.2), (4.0, 21.2)], 48, RUBBLE).location = TW
ring("SightRing", 4.6, (0.3, 0.25), BRONZE, Matrix.Translation(TW + Vector((0.6, 0, 24.5))) @ Matrix.Rotation(math.radians(58), 4, "X") @ Matrix.Rotation(0.4, 4, "Y"), notch=40)
cb = bmesh.new()
for k in range(15):
    a = sr.uniform(0, 6.28)
    crystal(cb, TW + Vector((1.8 * math.cos(a), 1.8 * math.sin(a), 20)), Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 1)), sr.uniform(3, 10), sr.uniform(0.5, 1.0))
from_bm("TowerGlass", cb, sgm)
light("TowerGlow", TW + Vector((0, -6, 26)), 2600, COLD, 2.0)
# dark roofs of the quarter beyond
for k, (x, y, w, h) in enumerate(((-12, 24, 8, 9), (-6, 32, 9, 11), (14, 30, 9, 11), (22, 18, 9, 10), (-26, 34, 10, 13), (28, 40, 10, 12), (-3, 60, 12, 13))):
    wall(f"City{k}", (x, y), (x + w, y), (0, -1), h, seed=60 + k, step=0.4, top=lambda s, w=w, h=h, k=k: h * 0.62 + h * 0.38 * (1 - abs(s - w / 2) / (w / 2)) - 1.2 * max(0, fbm(s, k, 0.6)),
         ops=[(w * 0.25, w * 0.25 + 0.8, h * 0.4, h * 0.4 + 1.3, "rect"), (w * 0.65, w * 0.65 + 0.8, h * 0.4, h * 0.4 + 1.3, "rect")])

# ================================================================ what was dropped in the court
rr = random.Random(8)
SHARDM = GLASS_T[0]
gs = bmesh.new()
for k in range(520):  # broken lens and lamps, thickest below the wound
    x, y = rr.gauss(1.8, 3.4), rr.gauss(-7.4, 2.6)
    if math.hypot(x, y) < 6.5:
        continue
    r = rr.uniform(0.03, 0.2) if rr.random() < 0.85 else rr.uniform(0.2, 0.42)
    a, z = rr.uniform(0, 6.28), G(x, y) + 0.03
    vs = [gs.verts.new((x + r * math.cos(a + t) * rr.uniform(0.6, 1), y + r * math.sin(a + t) * rr.uniform(0.6, 1), z + rr.uniform(0, r * 0.5))) for t in (0, 1.9, 3.7)]
    gs.faces.new(vs)
o = from_bm("Shards", gs, SHARDM)
o.modifiers.new("S", "SOLIDIFY").thickness = 0.02
CASK = lathe("Cask", [(0.0, 0.0), (0.27, 0.0), (0.3, 0.1), (0.34, 0.4), (0.3, 0.7), (0.27, 0.8), (0.0, 0.8)], 18, OAK_GREY).data
COPPER = simple_mat("Copper", (0.26, 0.105, 0.05, 1), 0.34, 0.95, bump=0.25, bscale=18, var=0.6)
for nm in ("Cask",):
    bpy.data.objects[nm].location = (0, 0, -500)
for x, y in ((12.9, 2.4), (12.2, 3.0), (-12.0, -8.8), (12.6, -8.0), (-11.4, -9.7), (3.4, -14.6), (9.9, -9.0)):
    inst("CaskI", CASK, (x, y, G(x, y)), (0, 0, x), 1.0)
# a copper still head and its long neck, dragged out and dropped on the left of the steps
S_ = Vector((-7.6, -9.6, G(-7.6, -9.6)))
lathe("StillPot", [(0.0, 0.0), (0.55, 0.05), (0.78, 0.35), (0.8, 0.7), (0.55, 1.05), (0.3, 1.25), (0.24, 1.5), (0.36, 1.75), (0.3, 2.0), (0.0, 2.15)], 32, COPPER).location = S_
nb = bmesh.new()
pts = [S_ + Vector(p) for p in ((0.1, 0, 1.95), (0.7, -0.1, 2.12), (1.3, -0.2, 1.9), (1.8, -0.3, 1.3), (2.2, -0.35, 0.55), (2.35, -0.38, 0.1))]
for p, q in zip(pts, pts[1:]):
    r_ = bmesh.ops.create_cone(nb, cap_ends=True, segments=14, radius1=0.11, radius2=0.1, depth=(q - p).length + 0.06, matrix=Matrix.Translation((p + q) / 2) @ (q - p).to_track_quat("Z", "Y").to_matrix().to_4x4())
from_bm("StillNeck", nb, COPPER, smooth=True)
BOOK = [cloth_mat(f"Book{k}", c, 0.5) for k, c in enumerate(((0.12, 0.05, 0.03, 1), (0.05, 0.07, 0.12, 1), (0.15, 0.11, 0.06, 1)))]
PAGE = simple_mat("Page", (0.42, 0.38, 0.28, 1), 0.9, bump=0.2, var=0.4)
for k in range(34):  # ledgers thrown from the library, some burnt, loose leaves about them
    x, y = rr.gauss(-9.6, 1.7), rr.gauss(-3.4, 2.4)
    if math.hypot(x, y) < 6.8 or x < -12.6:
        continue
    bm = bmesh.new()
    M = Matrix.Translation((x, y, G(x, y) + 0.06)) @ Matrix.Rotation(rr.uniform(0, 6), 4, "Z") @ Matrix.Rotation(rr.uniform(-0.12, 0.12), 4, "X")
    add_box(bm, (0, 0, 0), (0.36, 0.26, 0.09), M, bevel=0.012)
    from_bm("Ledger", bm, BOOK[k % 3])
    bm = bmesh.new()
    add_box(bm, (0.012, 0, 0), (0.35, 0.265, 0.066), M)
    from_bm("Leaves", bm, PAGE)
lf = bmesh.new()
for k in range(150):
    x, y = rr.gauss(-8.6, 2.6), rr.gauss(-5.4, 3.4)
    if math.hypot(x, y) < 6.6 or x < -13:
        continue
    a = rr.uniform(0, 6.28)
    u, v = Vector((math.cos(a), math.sin(a), 0)) * 0.13, Vector((-math.sin(a), math.cos(a), 0)) * 0.095
    c = Vector((x, y, G(x, y) + 0.035))
    lf.faces.new([lf.verts.new(c + p + Vector((0, 0, rr.uniform(0, 0.05)))) for p in (-u - v, u - v, u + v, -u + v)])
from_bm("LooseLeaves", lf, PAGE)
sb = bmesh.new()
for k in range(420):  # fallen dressed stone and slate under the college wall
    x, y = WX + 1.3 + abs(rr.gauss(0, 0.9)), rr.uniform(WY1, WY0)
    stone_hull(sb, Vector((x, y, G(x, y) + 0.04)), rr.uniform(0.05, 0.3), k, flat=0.6)
from_bm("Fallen", sb, RUBBLE)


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
for k in range(1500):
    x, y = rr.uniform(-14, 15), rr.uniform(-27, 18)
    d0 = math.hypot(x, y)
    if d0 < 6.4 or (min(abs(x - WX - 0.8), abs(x - 14.6), abs(d0 - 6.6)) > 0.8 and rr.random() > 0.1):
        continue
    inst("Tuft", rr.choice(TUFTS), (x, y, G(x, y) - 0.01), (0, 0, rr.uniform(0, 6.3)), rr.uniform(0.5, 1.2))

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
co.location = (7.4, -23.0, G(7.4, -23.0) + 1.65)
target = Vector((-1.2, 0.0, 5.4))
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
