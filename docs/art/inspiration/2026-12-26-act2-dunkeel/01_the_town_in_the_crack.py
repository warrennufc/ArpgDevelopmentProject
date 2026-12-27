"""Dunkeel (Act 2's town): a Gallowglass mining town wedged on a ledge in a granite crack, seen from the far lip
of the gorge beside its bridge. Standalone concept art, Blender/Cycles. Not a game view. Positions follow the
level plan: x runs along the ledge, y toward the cliff, metres; the river is at z = 0 and the ledge near z = 10.

Run (Blender as a Python module, `pip install bpy`):
  python 01_the_town_in_the_crack.py -- out.png 32
  python snow_post.py out.png 01_the_town_in_the_crack.jpg 0.7
Env: PCT=50 for half-size tests, NORENDER=1 to build only.
Self-contained: no exec, no pickle, no cache files. Stone and slate patterns are drawn in numpy here.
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
OUT = ARGS[0] if ARGS else "/tmp/dunkeel.png"
SAMPLES = int(ARGS[1]) if len(ARGS) > 1 else 32
random.seed(2611)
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


def cloth_mat(name, color, dirt=0.6):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    wv = node(n, "ShaderNodeTexWave", Scale=420.0, Distortion=0.4, Detail=1.0)
    l.new(geo.outputs["Position"], wv.inputs["Vector"])
    dn = node(n, "ShaderNodeTexNoise", Scale=2.5, Detail=6.0)
    l.new(geo.outputs["Position"], dn.inputs["Vector"])
    col = mixc(n, l, mrange(n, l, dn.outputs["Fac"], 0.4, 0.7, 0.0, dirt), color, (color[0] * 0.3, color[1] * 0.3, color[2] * 0.28, 1))
    l.new(col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.93
    b.inputs["Sheen Weight"].default_value = 0.35
    bp = node(n, "ShaderNodeBump", Strength=0.25, Distance=0.004)
    l.new(wv.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return m


def glass_mat(name, tint):
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    b.inputs["Base Color"].default_value = tint
    b.inputs["Roughness"].default_value = 0.08
    b.inputs["Transmission Weight"].default_value = 1.0
    return m


WALLS = lay_stones(2048, 5.0, (0.16, 0.36), (0.24, 0.8), 3)
HEART = emit_mat("LanternHeart", (1.0, 0.55, 0.2, 1), 22.0)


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



# ================================================================ snow on whatever faces the sky
def snow_on(m, lo=0.55, hi=0.8, amount=1.0):
    """Lays snow over a finished material where the surface looks up, broken at its edges by noise."""
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    sp = n.new("ShaderNodeSeparateXYZ")
    l.new(geo.outputs["Normal"], sp.inputs[0])
    tx = node(n, "ShaderNodeTexNoise", Scale=1.7, Detail=8.0, Roughness=0.65)
    l.new(geo.outputs["Position"], tx.inputs["Vector"])
    up = math_(n, l, "MULTIPLY_ADD", tx.outputs["Fac"], 0.55, sp.outputs["Z"])
    k = mrange(n, l, up, lo + 0.27, hi + 0.27, 0.0, amount)
    src = b.inputs["Base Color"]
    old = src.links[0].from_socket if src.links else tuple(src.default_value)
    l.new(mixc(n, l, k, old, (0.72, 0.77, 0.86, 1)), src)
    r = b.inputs["Roughness"]
    if not r.links:
        l.new(mrange(n, l, k, 0.0, 1.0, r.default_value, 0.7), r)
    return m


GRANITE_COLS = [((0.17, 0.165, 0.165), 0.5), ((0.23, 0.215, 0.205), 0.3), ((0.1, 0.1, 0.108), 0.2)]
HOLD = snow_on(drawn_mat("HoldStone", 5.0, WALLS, GRANITE_COLS, (0.09, 0.085, 0.08), soot=0.5))
ROOF = snow_on(drawn_mat("RoofSlate", 3.0, lay_stones(1024, 3.0, (0.2, 0.3), (0.22, 0.5), 41, joint=0.01, round_=0.012, wander=0.006, split=0.0),
                         [((0.06, 0.064, 0.075), 0.6), ((0.085, 0.088, 0.095), 0.4)], (0.008, 0.008, 0.009), bump=0.05, rough=0.7), 0.45, 0.62, 0.92)
OAKS = snow_on(wood_mat("SnowyOak", (0.03, 0.024, 0.019, 1), (0.13, 0.105, 0.08, 1)), 0.7, 0.85)
IRONS = snow_on(simple_mat("ColdIron", (0.04, 0.04, 0.042, 1), 0.55, 0.6, bump=0.5, bscale=90, var=0.6), 0.75, 0.9)
SLIT = emit_mat("LampSlit", (1.0, 0.45, 0.12, 1), 9.0)


def rock_mat(name, cap):
    """Granite: broad weather stains, fine crystal grain, wet black runs, snow on every ledge."""
    m, n, l = mat(name)
    b = n["Principled BSDF"]
    geo = n.new("ShaderNodeNewGeometry")
    big = node(n, "ShaderNodeTexNoise", Scale=0.22, Detail=9.0, Roughness=0.65)
    fine = node(n, "ShaderNodeTexNoise", Scale=5.0, Detail=10.0, Roughness=0.7)
    mp = n.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.9, 0.9, 0.09)
    l.new(geo.outputs["Position"], mp.inputs[0])
    run = node(n, "ShaderNodeTexNoise", Scale=1.0, Detail=5.0)
    for t in (big, fine):
        l.new(geo.outputs["Position"], t.inputs["Vector"])
    l.new(mp.outputs[0], run.inputs["Vector"])
    c = mixc(n, l, mrange(n, l, big.outputs["Fac"], 0.35, 0.68), (0.075, 0.073, 0.078, 1), (0.21, 0.195, 0.185, 1))
    c = mixc(n, l, mrange(n, l, fine.outputs["Fac"], 0.35, 0.7, 0.0, 0.6), c, (0.05, 0.05, 0.053, 1))
    c = mixc(n, l, mrange(n, l, run.outputs["Fac"], 0.56, 0.7, 0.0, 0.75), c, (0.02, 0.021, 0.025, 1))
    l.new(c, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.82
    bp = node(n, "ShaderNodeBump", Strength=0.7, Distance=0.12)
    l.new(fine.outputs["Fac"], bp.inputs["Height"])
    l.new(bp.outputs[0], b.inputs["Normal"])
    return snow_on(m, 0.62, 0.8, cap)


ROCK = rock_mat("Granite", 0.95)


# ================================================================ the crack: cliff, ledge, gorge
def cell_noise(u, v, s, o):
    """Height of the granite block under (u, v): blocks of uneven size, each with its own proudness."""
    row = math.floor(v / s + 0.6 * noise.noise(Vector((u * 0.09 + o, v * 0.05, o))))
    q = u / (s * 1.35) + 7.3 * noise.noise(Vector((row * 3.7 + o, o, 0.5))) + 0.5 * noise.noise(Vector((u * 0.2, v * 0.4, o)))
    return 0.5 + noise.noise(Vector((math.floor(q) * 1.71 + o, row * 2.37, o * 0.3)))


def cliff_y(x):
    """Foot of the cliff behind the town (the plan's v, sign flipped)."""
    pts = [(-60, 2), (-25, 5), (0, 11), (18, 11), (34, 11), (38, 19), (62, 19), (66, 9.5), (74, 9.5), (78, 14), (96, 14), (110, 8), (140, 5)]
    for (a, ya), (b, yb) in zip(pts, pts[1:]):
        if x <= b:
            t = max(0.0, (x - a) / (b - a))
            return ya + (yb - ya) * t * t * (3 - 2 * t)
    return pts[-1][1]


def edge_y(x):
    """Lip of the ledge over the gorge."""
    return -9.5 - 2.4 * math.exp(-((x - 12) / 8) ** 2) - 2.5 * math.exp(-((x - 50) / 13) ** 2) + 0.8 * noise.noise(Vector((x * 0.13, 3.0, 0)))


def far_y(x):
    return -29.5 + 1.6 * noise.noise(Vector((x * 0.1, 8.0, 0)))


def rock_face(name, xs, foot, z0, z1, lean, seed, step=0.28, sign=1.0):
    """A sheer granite face: blocks, ledges, splits. `sign` 1 looks to -y (the camera side), -1 to +y."""
    bm = bmesh.new()
    nx, nz_ = int((xs[1] - xs[0]) / step), int((z1 - z0) / step)
    vs = []
    for i in range(nx + 1):
        x = xs[0] + (xs[1] - xs[0]) * i / nx
        col = []
        for j in range(nz_ + 1):
            z = z0 + (z1 - z0) * j / nz_
            # Joints run up the face: tall buttresses, then broken columns, then chips, all warped so no grid shows.
            wx = x + 1.8 * fbm(x, z, 0.12, seed + 1) + 0.12 * z
            wz = z * 0.34 + 1.1 * fbm(x, z, 0.16, seed + 3)
            out = 3.4 * cell_noise(wx, wz, 4.6, seed) + 1.5 * cell_noise(wx + 0.3 * wz, wz * 1.2, 1.7, seed + 4)
            out += 0.35 * cell_noise(wx, wz * 2.2, 0.9, seed + 9) + 2.6 * fbm(x, z, 0.055, seed) + 0.45 * fbm(x, z, 0.6, seed + 2)
            col.append(bm.verts.new((x, foot(x) + sign * ((z - z0) * lean - out + 1.4), z)))
        vs.append(col)
    for i in range(nx):
        for j in range(nz_):
            f = (vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1])
            bm.faces.new(f if sign > 0 else tuple(reversed(f)))
    return from_bm(name, bm, ROCK)


rock_face("Cliff", (-60, 150), cliff_y, 8.5, 64, 0.26, 3.0)
rock_face("GorgeNear", (-60, 150), edge_y, -2, 10.4, 0.1, 11.0)
rock_face("GorgeFar", (-60, 150), far_y, -2, 8.8, 0.1, 17.0, sign=-1.0)

SNOWG, sgn, sgl = mat("TroddenSnow")
sb = sgn["Principled BSDF"]
gg = sgn.new("ShaderNodeNewGeometry")
t1 = node(sgn, "ShaderNodeTexNoise", Scale=0.5, Detail=9.0, Roughness=0.62)
t2 = node(sgn, "ShaderNodeTexNoise", Scale=7.0, Detail=8.0, Roughness=0.7)
at = sgn.new("ShaderNodeAttribute")
at.attribute_name = "trod"
for t in (t1, t2):
    sgl.new(gg.outputs["Position"], t.inputs["Vector"])
tr = math_(sgn, sgl, "MULTIPLY_ADD", math_(sgn, sgl, "SUBTRACT", t2.outputs["Fac"], 0.5), 1.1, at.outputs["Fac"])
tr = math_(sgn, sgl, "MULTIPLY_ADD", math_(sgn, sgl, "SUBTRACT", t1.outputs["Fac"], 0.5), 1.2, tr)
sgl.new(mixc(sgn, sgl, mrange(sgn, sgl, tr, 0.35, 0.75), (0.7, 0.75, 0.85, 1), (0.062, 0.05, 0.04, 1)), sb.inputs["Base Color"])
sgl.new(mrange(sgn, sgl, tr, 0.5, 0.95, 0.75, 0.3), sb.inputs["Roughness"])
bmp = node(sgn, "ShaderNodeBump", Strength=0.8, Distance=0.12)
sgl.new(t2.outputs["Fac"], bmp.inputs["Height"])
sgl.new(bmp.outputs[0], sb.inputs["Normal"])


def lane_y(x):
    return 1.0 + 1.6 * math.sin(x * 0.07)


def ground_z(x, y):
    """The ledge, or the far bank's moor."""
    if y > -20:
        return 10.0 + min(1.3, max(0.0, x * 0.016)) + 0.12 * fbm(x, y, 0.2, 1.0) + 0.5 * max(0.0, (y - 6) / 10)
    return 8.7 + 0.35 * fbm(x, y, 0.14, 6.0) + 0.05 * max(0.0, abs(x - 11) - 3) ** 0.8 + 0.12 * fbm(x, y, 0.9, 6.0)


def trod(x, y):
    if y > -20:
        d = min(abs(y - lane_y(x)) / 3.6, math.hypot((x - 50) / 13, (y - 2) / 9), math.hypot((x - 11) / 5, (y + 3) / 9))
    else:
        d = abs(x - 11 - 1.4 * math.sin(y * 0.2)) / 2.3
    return max(0.0, 1.25 - d)


def ground(name, x0, x1, ylo, yhi, step):
    me = bpy.data.meshes.new(name)
    nx, ny = int((x1 - x0) / step), 90
    co, tv = [], []
    for i in range(nx + 1):
        x = x0 + i * step
        a, b = ylo(x), yhi(x)
        for j in range(ny + 1):
            y = a + (b - a) * j / ny
            t = trod(x, y)
            co.append((x, y, ground_z(x, y) - 0.12 * min(1.0, t) + 0.07 * t * fbm(x, y, 1.3, 4.0)))
            tv.append(t)
    fs = [(i * (ny + 1) + j, (i + 1) * (ny + 1) + j, (i + 1) * (ny + 1) + j + 1, i * (ny + 1) + j + 1) for i in range(nx) for j in range(ny)]
    me.from_pydata(co, [], fs)
    me.attributes.new("trod", "FLOAT", "POINT").data.foreach_set("value", tv)
    for p in me.polygons:
        p.use_smooth = True
    obj(name, me, SNOWG)


ground("Ledge", -60, 150, lambda x: edge_y(x) - 0.4, lambda x: cliff_y(x) + 3.0, 0.4)
ground("FarBank", -60, 90, lambda x: -62.0, lambda x: far_y(x) + 0.8, 0.4)
rnd = random.Random(8)
rb = bmesh.new()
for k in range(420):
    x = rnd.uniform(-20, 70)
    y = rnd.choice((far_y(x) - rnd.expovariate(0.35), rnd.uniform(-60, -30), edge_y(x) + rnd.uniform(0, 1.2)))
    if trod(x, y) > 0.3:
        continue
    stone_hull(rb, Vector((x, y, ground_z(x, y))), rnd.choice((0.2, 0.3, 0.45, 0.8)) * rnd.uniform(0.7, 1.4), k, 0.7)
from_bm("Boulders", rb, ROCK)
wm, wn_, wl_ = mat("River")
wb = wn_["Principled BSDF"]
wb.inputs["Base Color"].default_value = (0.012, 0.016, 0.02, 1)
wb.inputs["Roughness"].default_value = 0.12
wg = wn_.new("ShaderNodeNewGeometry")
wt = node(wn_, "ShaderNodeTexNoise", Scale=1.4, Detail=6.0, Distortion=1.0)
wl_.new(wg.outputs["Position"], wt.inputs["Vector"])
wl_.new(mixc(wn_, wl_, mrange(wn_, wl_, wt.outputs["Fac"], 0.6, 0.68), (0.012, 0.016, 0.02, 1), (0.5, 0.55, 0.62, 1)), wb.inputs["Base Color"])
wp = node(wn_, "ShaderNodeBump", Strength=0.6, Distance=0.2)
wl_.new(wt.outputs["Fac"], wp.inputs["Height"])
wl_.new(wp.outputs[0], wb.inputs["Normal"])
rv = bmesh.new()
rv.faces.new([rv.verts.new(p) for p in ((-60, -31, 0), (150, -31, 0), (150, -7, 0), (-60, -7, 0))])
from_bm("River", rv, wm)


# ================================================================ buildings
SLITS = bmesh.new()  # every lit slit in one mesh
IRB = bmesh.new()
OKB = bmesh.new()


def slab(bm, a, b, c, d, t):
    """A thick quad (roof plane): corners a b c d, thickness t downward."""
    top = [bm.verts.new(p) for p in (a, b, c, d)]
    bot = [bm.verts.new(p - Vector((0, 0, t))) for p in (a, b, c, d)]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((top[j], top[i], bot[i], bot[j]))


def slit_window(M, u, z, w, h, lit=True, bars=5):
    """A shuttered window: boards with thin gaps, lamplight behind them, in a dressed frame."""
    add_box(OKB, (u, 0.03, z), (w + 0.34, 0.3, h + 0.34), M, bevel=0.03)
    if not lit:
        return
    for k in range(bars):
        add_box(SLITS, (u, 0.2, z - h / 2 + h * (k + 0.5) / bars), (w * 0.86, 0.02, 0.028), M)


def house(x, front, w, dep, eave, ridge, seed, lit=(1, 1, 1, 1), gable=False, chimney=True):
    """Drystone hold-house backed on to the cliff. `gable` turns its gable to the gorge."""
    r_ = random.Random(seed)
    yaw = r_.uniform(-0.07, 0.07)
    z0 = ground_z(x, front) - 0.15
    M = Matrix.Translation((x, front, z0)) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Diagonal((1, -1, 1, 1))
    # local: u across, w out toward the gorge, z up
    bm = bmesh.new()
    bat = 0.05
    foot = [(-w / 2 - bat * 4, 0.2), (w / 2 + bat * 4, 0.2), (w / 2 + bat * 4, -dep), (-w / 2 - bat * 4, -dep)]
    head = [(-w / 2, 0.0), (w / 2, 0.0), (w / 2, -dep), (-w / 2, -dep)]
    lo = [bm.verts.new(M @ Vector((a, b, -0.8))) for a, b in foot]
    hi = [bm.verts.new(M @ Vector((a, b, eave))) for a, b in head]
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    if gable:
        for q in (0.0, -dep):
            bm.faces.new([bm.verts.new(M @ Vector(p)) for p in ((-w / 2, q, eave), (w / 2, q, eave), (0, q, ridge))])
    else:
        for q in (-w / 2, w / 2):
            bm.faces.new([bm.verts.new(M @ Vector(p)) for p in ((q, 0, eave), (q, -dep, eave), (q, -dep / 2, ridge))])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    from_bm("House", bm, HOLD)
    rf = bmesh.new()
    o_ = 0.35
    if gable:
        for s in (-1, 1):
            slab(rf, M @ Vector((s * (w / 2 + o_), 0.4, eave - 0.3)), M @ Vector((s * (w / 2 + o_), -dep, eave - 0.3)), M @ Vector((0, -dep, ridge + 0.12)), M @ Vector((0, 0.4, ridge + 0.12)), 0.2)
    else:
        for s in (0, 1):
            q = 0.4 if s == 0 else -dep - 0.3
            slab(rf, M @ Vector((-w / 2 - o_, q, eave - 0.25)), M @ Vector((w / 2 + o_, q, eave - 0.25)), M @ Vector((w / 2 + o_, -dep / 2, ridge + 0.12)), M @ Vector((-w / 2 - o_, -dep / 2, ridge + 0.12)), 0.2)
    bmesh.ops.recalc_face_normals(rf, faces=rf.faces)
    from_bm("Roof", rf, ROOF)
    if chimney:
        ch = bmesh.new()
        cx = r_.choice((-1, 1)) * (w / 2 - 0.6)
        add_box(ch, (cx, -dep / 2, ridge - 0.2), (0.95, 0.95, 2.6), M, bevel=0.04)
        add_box(ch, (cx, -dep / 2, ridge + 1.15), (1.15, 1.15, 0.16), M, bevel=0.03)
        from_bm("Chimney", ch, HOLD)
        p = M @ Vector((cx, -dep / 2, ridge + 1.3))
        if any(lit):
            smoke_column(p.x, p.y, p.z, 0.35, 7.0, 0.5, lean=(0.45, 0.05), name="Chimney", spread=3.2)
    # door: heavy boards, iron straps, one slit; then shutters by floor
    dx = r_.uniform(-0.25, 0.1) * w
    add_box(OKB, (dx, 0.12, 1.02), (1.15, 0.16, 2.04), M, bevel=0.02)
    for z in (0.5, 1.5):
        add_box(IRB, (dx, 0.22, z), (1.1, 0.04, 0.09), M)
    lt = bmesh.new()
    add_box(lt, (dx, 0.16, 2.24), (1.9, 0.42, 0.36), M, bevel=0.04)
    for s in (-1, 1):
        add_box(lt, (dx + s * 0.75, 0.14, 0.95), (0.34, 0.36, 2.1), M, bevel=0.04)
    from_bm("DoorStone", lt, HOLD)
    floors = [1.55] + ([4.1] if eave > 5.0 else []) + ([6.8] if eave > 8.0 else [])
    k = 0
    for z in floors:
        for q in (-0.33, 0.33):
            u = q * w + (0.12 * w if z < 2 and q > 0 else 0.0)
            if z < 2 and abs(u - dx) < 1.3:
                continue
            on = lit[k % len(lit)]
            slit_window(M, u, z, 0.72, 0.85, on)
            if on:
                p = M @ Vector((u, 0.9, z))
                light("SlitLight", p, 26, (1.0, 0.46, 0.15), 0.25)
            k += 1
    if any(lit):
        add_box(SLITS, (dx, 0.23, 1.62), (0.5, 0.02, 0.035), M)
    return M


HOUSES = [
    (1.5, 7.5, 7.0, 5.0, 3.0, 5.6, 1, (1, 0), False), (20.5, 7.4, 7.2, 5.5, 5.6, 8.6, 2, (1, 1, 0, 1), True),
    (28.8, 8.0, 8.0, 5.5, 3.2, 6.0, 3, (0, 0), False), (36.0, 12.0, 6.0, 7.0, 5.4, 8.2, 4, (1, 0, 1, 1), True),
    (42.5, 14.0, 6.5, 6.0, 3.6, 6.6, 9, (1, 1), False), (63.0, 12.5, 7.0, 6.0, 5.6, 8.7, 5, (1, 0, 1, 0), True),
    (72.0, 7.5, 7.0, 4.5, 3.4, 6.0, 6, (1, 0), False), (82.0, 12.0, 8.0, 5.0, 5.2, 8.0, 7, (0, 1), False),
]
for h_ in HOUSES:
    house(*h_)

# the constable's tower: four storeys on a battered foot, stepped battlements, amber slits
TX, TF, TW, TD, TH = 53.0, 13.0, 9.4, 8.6, 17.5
tz = ground_z(TX, TF)
tb = bmesh.new()
rings = []
for z, g in ((-1, 0.9), (3.5, 0.25), (TH, 0.0)):
    rings.append([tb.verts.new((TX + sx * (TW / 2 + g), TF + (0 if sy < 0 else TD) + sy * g, tz + z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
for a, b in zip(rings, rings[1:]):
    for i in range(4):
        j = (i + 1) % 4
        tb.faces.new((a[i], a[j], b[j], b[i]))
tb.faces.new(rings[-1])
for side in range(4):  # parapet with stepped merlons
    c = Vector((TX, TF + TD / 2, tz + TH))
    R = Matrix.Translation(c) @ Matrix.Rotation(math.pi / 2 * side, 4, "Z")
    half, out = (TW / 2, TD / 2) if side % 2 == 0 else (TD / 2, TW / 2)
    add_box(tb, (0, -out + 0.1, 0.45), (half * 2 + 0.5, 0.5, 1.0), R, bevel=0.03)
    for k in range(4):
        u = -half + (k + 0.5) * half / 2
        add_box(tb, (u, -out + 0.1, 1.3), (1.5, 0.5, 0.8), R, bevel=0.03)
        add_box(tb, (u, -out + 0.1, 1.95), (0.75, 0.5, 0.6), R, bevel=0.03)
for k in range(5):  # corbelled box over the door
    add_box(tb, (TX - 1.2 + k * 0.6, TF - 0.35, tz + 12.3), (0.28, 0.9, 0.6), None, bevel=0.04)
add_box(tb, (TX, TF - 0.6, tz + 13.6), (3.1, 1.3, 2.2), None, bevel=0.03)
for k in range(6):  # steps to a first-floor door
    add_box(tb, (TX, TF - 0.6 - k * 0.42, tz + 1.5 - k * 0.3 - 0.75), (2.4, 0.5, 1.5), None, bevel=0.04)
bmesh.ops.recalc_face_normals(tb, faces=tb.faces)
from_bm("ConstablesTower", tb, HOLD)
TM = Matrix.Translation((TX, TF - 0.22, tz)) @ Matrix.Diagonal((1, -1, 1, 1))
add_box(OKB, (0, 0.1, 2.75), (1.4, 0.2, 2.5), TM, bevel=0.02)
for u, z in ((-3.0, 5.4), (3.0, 5.4), (0.0, 8.2), (-3.0, 10.4), (3.0, 10.4), (0, 13.9)):
    q = 0.0 if z < 12 else 1.25
    add_box(SLITS, (u, q + 0.02, z), (0.17, 0.05, 1.35), TM)
    light("TowerSlit", TM @ Vector((u, q + 0.8, z)), 24, (1.0, 0.46, 0.15), 0.2)
fd = bmesh.new()
fv = [fd.verts.new(p) for p in ((TX - 3.0, TF - 0.35, tz + 9.6), (TX - 1.4, TF - 0.35, tz + 9.6), (TX - 1.55, TF - 0.55, tz + 5.9), (TX - 2.2, TF - 0.6, tz + 5.2), (TX - 2.85, TF - 0.5, tz + 5.8))]


def fire_basket(p, size=1.0, watts=900):
    """An iron cresset: bars, coals, a small ragged flame."""
    for k in range(8):
        a = math.tau * k / 8
        beam(IRB, p + Vector((0.18 * math.cos(a), 0.18 * math.sin(a), 0)) * size, p + Vector((0.36 * math.cos(a), 0.36 * math.sin(a), 0.6)) * size, 0.03, 0.03)
    fb = bmesh.new()
    for k in range(7):
        a = k * 2.4
        uv_blob(fb, p + Vector((0.13 * math.cos(a), 0.13 * math.sin(a), 0.42 + 0.06 * (k % 3))) * 1.0, (0.07 * size, 0.07 * size, (0.2 + 0.07 * (k % 4)) * size), k, 0.5, 10, 8)
    from_bm("BasketFlame", fb, HEART, smooth=True)
    light("BasketLight", p + Vector((0, 0, 0.75 * size)), watts, (1.0, 0.45, 0.15), 0.2)
    halo("BasketHalo", p + Vector((0, 0, 0.5 * size)), 1.9 * size, 0.22)


for s in (-1, 1):
    p = Vector((TX + s * 2.4, TF - 1.6, tz + 1.7))
    beam(IRB, p - Vector((0, 0, 1.9)), p, 0.07, 0.07)
    fire_basket(p, 0.8, 420)
fire_basket(Vector((47.5, 1.0, ground_z(47.5, 1) + 0.8)), 1.3, 1500)

# gatehouse: two squat drums, a timber gallery between them, chains down to the bridge's last leaf
GX, GY = 11.0, -10.0
gz = ground_z(GX, GY)
for s in (-1, 1):
    lathe("GateDrum", [(2.55, -3.0), (2.35, 1.2), (2.2, 5.6), (2.45, 5.7), (2.45, 6.5), (1.9, 6.5), (1.9, 5.9), (0, 5.9)], 40, HOLD).location = (GX + s * 4.3, GY, gz)
    gm = bmesh.new()
    for k in range(9):
        a = math.tau * k / 9
        add_box(gm, (0, 0, 0), (0.95, 0.5, 0.75), Matrix.Translation((GX + s * 4.3 + 2.2 * math.cos(a), GY + 2.2 * math.sin(a), gz + 6.85)) @ Matrix.Rotation(a + math.pi / 2, 4, "Z"), bevel=0.04)
    from_bm("GateMerlons", gm, HOLD)
    M = Matrix.Translation((GX + s * 4.3, GY - 2.28, gz)) @ Matrix.Diagonal((1, -1, 1, 1))
    add_box(SLITS, (0, 0.03, 3.4), (0.15, 0.08, 1.1), M)
    light("GateSlit", M @ Vector((0, 0.8, 3.4)), 30, (1.0, 0.46, 0.15), 0.2)
    beam(OKB, Vector((GX + s * 1.95, GY - 0.8, gz - 0.5)), Vector((GX + s * 1.95, GY - 0.8, gz + 5.4)), 0.36, 0.36)
    for q in range(26):  # chain
        a, b = Vector((GX + s * 1.6, GY - 1.0, gz + 4.8)), Vector((GX + s * 1.6, GY - 6.0, gz - 0.3))
        p = a.lerp(b, q / 25) - Vector((0, 0, 0.5 * math.sin(math.pi * q / 25)))
        add_box(IRB, (0, 0, 0), (0.05, 0.2, 0.1) if q % 2 else (0.1, 0.2, 0.05), Matrix.Translation(p) @ Matrix.Rotation(-0.75, 4, "X"))
add_box(OKB, (GX, GY - 0.8, gz + 5.1), (4.6, 0.42, 0.42), None, bevel=0.03)
for k in range(14):
    add_box(OKB, (GX - 1.95 + k * 0.3, GY - 0.95, gz + 5.9), (0.27, 0.12, 1.4), None, bevel=0.01)
add_box(SLITS, (GX, GY - 1.03, gz + 6.1), (1.5, 0.02, 0.06))
for k in range(8):  # raised portcullis
    add_box(IRB, (GX - 1.4 + k * 0.4, GY - 0.3, gz + 4.4), (0.08, 0.08, 1.9))
for z in (3.8, 4.4, 5.0):
    add_box(IRB, (GX, GY - 0.3, gz + z), (3.2, 0.09, 0.09))

# the bridge on its raking struts
BY0, BY1 = -30.5, -11.2
za, zb = 8.75, gz
for k in range(56):
    t = (k + 0.5) / 56
    add_box(OKB, (GX + rnd.uniform(-0.06, 0.06), BY0 + (BY1 - BY0) * t, za + (zb - za) * t + 0.05 + rnd.uniform(-0.015, 0.02)), (3.4 + rnd.uniform(-0.15, 0.15), 0.31, 0.1), None, bevel=0.01)
for s in (-1, 1):
    beam(OKB, Vector((GX + s * 1.35, BY0 - 1, za - 0.3)), Vector((GX + s * 1.35, BY1 + 1, zb - 0.3)), 0.34, 0.5)
    for y, foot in ((-25.5, (far_y(GX) + 0.4, 3.2)), (-22.8, (far_y(GX) + 0.8, 1.4)), (-16.0, (edge_y(GX) - 0.4, 3.4)), (-18.8, (edge_y(GX) - 0.8, 1.6))):
        t = (y - BY0) / (BY1 - BY0)
        beam(OKB, Vector((GX + s * 1.3, y, za + (zb - za) * t - 0.4)), Vector((GX + s * 1.6, foot[0], foot[1])), 0.32, 0.32)
    q_ = None
    for k in range(9):
        t = k / 8 * 0.94
        p = Vector((GX + s * 1.65, BY0 + (BY1 - BY0) * t, za + (zb - za) * t))
        beam(OKB, p - Vector((0, 0, 0.4)), p + Vector((0, 0, 1.15)), 0.14, 0.14)
        if q_ is not None:
            for h in (0.6, 1.08):
                beam(OKB, q_ + Vector((0, 0, h)), p + Vector((0, 0, h)), 0.09, 0.1)
        q_ = p


def lantern(p, watts=140):
    add_box(IRB, p + Vector((0, 0, 0.2)), (0.3, 0.3, 0.05), None)
    add_box(IRB, p - Vector((0, 0, 0.2)), (0.3, 0.3, 0.05), None)
    for sx in (-1, 1):
        for sy in (-1, 1):
            beam(IRB, p + Vector((sx * 0.12, sy * 0.12, -0.2)), p + Vector((sx * 0.12, sy * 0.12, 0.2)), 0.025, 0.025)
    fb = bmesh.new()
    uv_blob(fb, p, (0.05, 0.05, 0.11), 3, 0.2, 10, 8)
    from_bm("LanternFlame", fb, HEART, smooth=True)
    light("LanternLight", p, watts, (1.0, 0.48, 0.17), 0.05)
    halo("LanternHalo", p, 1.3, 0.16)


def lamp_post(x, y, h=2.7, arm=(0.6, 0), watts=190):
    z = ground_z(x, y)
    beam(OKB, Vector((x, y, z - 0.4)), Vector((x, y, z + h)), 0.17, 0.17)
    beam(OKB, Vector((x, y, z + h - 0.1)), Vector((x + arm[0], y + arm[1], z + h)), 0.1, 0.1)
    lantern(Vector((x + arm[0], y + arm[1], z + h - 0.35)), watts)


lamp_post(8.4, -32.0, 2.6, (0.6, 0.0), 260)
lamp_post(24.5, -4.5, 2.7)
lamp_post(33.0, 5.5, 2.7, (0, -0.6))
lamp_post(60.0, -3.0, 2.7)
lamp_post(72.0, 1.0, 2.7)
lantern(Vector((GX + 1.2, GY - 1.1, gz + 3.9)), 200)

# parapet along the lip; snow lies on its cope
pw = bmesh.new()
x = -4.0
while x < 100:
    if not 4.0 < x < 18.0:
        y = edge_y(x) + 0.7
        add_box(pw, (x, y, ground_z(x, y) + 0.4), (1.02, 0.6, 1.25 + 0.12 * math.sin(x * 2.3)), Matrix.Identity(4), bevel=0.05)
    x += 1.0
from_bm("Parapet", pw, HOLD)

# the launder on trestles, crossing to the frozen wheel on the lip
LX = 68.0
for y in (8.0, 2.5, -4.0, -9.0):
    for s in (-1, 1):
        beam(OKB, Vector((LX + s * 1.1, y, 10.5)), Vector((LX + s * 0.35, y, 15.4)), 0.24, 0.24)
    beam(OKB, Vector((LX - 0.8, y, 13)), Vector((LX + 0.8, y, 13)), 0.16, 0.16)
add_box(OKB, (LX, -0.5, 15.5), (1.1, 21, 0.12))
for s in (-1, 1):
    add_box(OKB, (LX + s * 0.55, -0.5, 15.8), (0.1, 21, 0.6))
for k in range(16):
    a = math.tau * k / 16
    c = Vector((LX, -11.6, 12.2))
    d0, d1 = Vector((math.cos(a), 0, math.sin(a))), Vector((math.cos(a + math.tau / 16), 0, math.sin(a + math.tau / 16)))
    for y in (-0.6, 0.6):
        beam(OKB, c + d0 * 3 + Vector((0, y, 0)), c + d1 * 3 + Vector((0, y, 0)), 0.14, 0.3)
        if k % 2 == 0:
            beam(OKB, c + Vector((0, y, 0)), c + d0 * 3 + Vector((0, y, 0)), 0.14, 0.14)
    beam(OKB, c + d0 * 2.9 + Vector((0, -0.6, 0)), c + d0 * 2.9 + Vector((0, 0.6, 0)), 0.3, 0.07)
ICE = glass_mat("Ice", (0.72, 0.84, 0.95, 1))
ib = bmesh.new()
for k in range(150):
    if k < 70:
        p = Vector((LX + rnd.uniform(-2.9, 2.9), -11.6 + rnd.choice((-0.7, 0.7)), 12.2))
        p.z += math.sqrt(max(0.1, 9 - (p.x - LX) ** 2)) * rnd.choice((-1, 1))
    else:
        p = Vector((LX + rnd.choice((-0.6, 0.6)), rnd.uniform(-10, 9), 15.45))
    r = bmesh.ops.create_cone(ib, cap_ends=False, segments=6, radius1=0.004, radius2=rnd.uniform(0.03, 0.08), depth=1.0)
    L_ = rnd.uniform(0.3, 1.3)
    bmesh.ops.transform(ib, matrix=Matrix.Translation(p - Vector((0, 0, L_ / 2))) @ Matrix.Diagonal((1, 1, L_, 1)), verts=r["verts"])
from_bm("Icicles", ib, ICE, smooth=True)

# folk: cloaked and hooded, small in the view
CL = {k: cloth_mat(k, c, dirt=0.75) for k, c in dict(russet=(0.17, 0.085, 0.045, 1), madder=(0.24, 0.045, 0.03, 1), woad=(0.045, 0.075, 0.15, 1), grey=(0.12, 0.12, 0.115, 1)).items()}
for k, (x, y, c, pike) in enumerate(((9.9, -13.4, "grey", 1), (12.2, -13.6, "madder", 1), (11.6, -25.0, "russet", 0), (26, 0, "woad", 0), (45, 1, "madder", 0), (49.5, -0.5, "grey", 0), (47.5, 3.2, "russet", 0), (57, 5, "grey", 1))):
    z = ground_z(x, y) if not -30 < y < -14 else za + (zb - za) * (y - BY0) / (BY1 - BY0) + 0.1
    o = lathe("Folk", [(0.33, 0.0), (0.29, 0.35), (0.24, 0.8), (0.25, 1.15), (0.23, 1.38), (0.12, 1.5), (0.14, 1.62), (0.12, 1.74), (0.0, 1.82)], 20, CL[c])
    o.location, o.scale = (x, y, z), (1, 0.8, 1)
    if pike:
        beam(OKB, Vector((x + 0.35, y - 0.1, z)), Vector((x + 0.4, y - 0.1, z + 2.5)), 0.05, 0.05)
        add_box(IRB, (x + 0.5, y - 0.1, z + 2.25), (0.3, 0.03, 0.5))

from_bm("LampSlits", SLITS, SLIT)
from_bm("Ironwork", IRB, IRONS)
from_bm("Timber", OKB, OAKS)

# heather and dead grass through the snow on the near bank
GR = [base_mesh(f"Tuft{k}", lambda bm, k=k: [beam(bm, Vector((0, 0, 0)), Vector((random.Random(k * 99 + j).gauss(0, 0.16), random.Random(k * 77 + j).gauss(0, 0.16), random.Random(k + j).uniform(0.2, 0.55))), 0.008, 0.004, bevel=0) for j in range(34)], simple_mat(f"Bent{k}", ((0.2, 0.15, 0.075, 1), (0.1, 0.05, 0.05, 1))[k % 2], 0.95, bump=0.0, var=0.5)) for k in range(4)]
for k in range(5200):
    x, y = rnd.uniform(-24, 48), rnd.uniform(-56, -29)
    if y > far_y(x) - 0.2 or trod(x, y) > 0.15 or noise.noise(Vector((x * 0.25, y * 0.25, 2))) < -0.05:
        continue
    inst("Tuft", rnd.choice(GR), (x, y, ground_z(x, y) - 0.03), (0, 0, rnd.uniform(0, 6.3)), rnd.uniform(0.6, 1.4))

# ================================================================ sky, mist, light
world = bpy.data.worlds.new("Dusk")
sc.world = world
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.115, 0.15, 0.225, 1)
bg.inputs["Strength"].default_value = float(os.environ.get("SKY", "0.55"))
bm_ = bmesh.new()
add_box(bm_, (45, -10, 22), (320, 150, 70))
haze = from_bm("Haze", bm_)
hm, hn, hl = mat("Haze")
hn.remove(hn["Principled BSDF"])
hv = hn.new("ShaderNodeVolumePrincipled")
hv.inputs["Color"].default_value = (0.6, 0.68, 0.8, 1)
hg = hn.new("ShaderNodeNewGeometry")
hs = hn.new("ShaderNodeSeparateXYZ")
hl.new(hg.outputs["Position"], hs.inputs[0])
hl.new(math_(hn, hl, "ADD", mrange(hn, hl, hs.outputs["Z"], 0.0, 7.0, 0.05, 0.0), mrange(hn, hl, hs.outputs["Z"], 7.0, 60.0, 0.0045, 0.012)), hv.inputs["Density"])
hl.new(hv.outputs[0], hn["Material Output"].inputs["Volume"])
haze.data.materials.append(hm)
haze.visible_shadow = False
sun = bpy.data.lights.new("Afterglow", "SUN")
sun.energy, sun.angle, sun.color = 0.8, math.radians(20), (0.6, 0.7, 0.95)
obj("Afterglow", sun).rotation_euler = (math.radians(38), math.radians(-24), 0)

# ================================================================ camera and render
cam = bpy.data.cameras.new("Cam")
co = obj("Cam", cam)
sc.camera = co
co.location = (-5.0, -42.0, ground_z(-5, -42) + 4.2)
target = Vector((29.0, 6.0, 13.2))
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
sc.cycles.transmission_bounces = 4
sc.cycles.volume_bounces = 0
sc.cycles.use_light_tree = True
sc.cycles.sample_clamp_indirect = 4.0
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", "1.8"))
r.filepath = OUT
r.image_settings.file_format = "PNG"
print("built", len(bpy.data.objects), "objects")
if os.environ.get("NORENDER"):
    sys.exit(0)
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
