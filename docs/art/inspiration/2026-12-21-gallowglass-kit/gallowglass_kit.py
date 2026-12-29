"""The gallowglass harness: aketon, mail habergeon, bascinet with aventail and a sparth.

Standalone concept art for Emberfall's Warrior gear (Inspiration pack 2026-12-21).
Self-contained: no exec, no pickle, no shared kit. Builds every mesh with numpy.

Usage (pip install bpy):
  CAM=hall   OUT=/tmp/gg/01.png RES=100 SAMPLES=48 python gallowglass_kit.py
  CAM=detail OUT=/tmp/gg/02.png RES=100 SAMPLES=48 python gallowglass_kit.py
RES is the percentage of 1600x900. Then: python grade.py in.png out.jpg
"""
import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Vector

CAM = os.environ.get("CAM", "hall")
OUT = os.environ.get("OUT", "/tmp/gg/out.png")
RES = int(os.environ.get("RES", "100"))
SAMPLES = int(os.environ.get("SAMPLES", "48"))
TEX = os.environ.get("TEXDIR", "/tmp/gg/tex")
os.makedirs(TEX, exist_ok=True)
RNG = np.random.default_rng(1381)  # fixed seed: every camera sees the same room

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

# ---------------------------------------------------------------- helpers


def mesh_obj(name, verts, faces, uvs=None, attrs=None, smooth=True, mat=None):
    me = bpy.data.meshes.new(name)
    verts = np.asarray(verts, dtype=np.float64)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", verts.astype(np.float32).ravel())
    faces = [list(f) for f in faces]
    nl = sum(len(f) for f in faces)
    me.loops.add(nl)
    me.polygons.add(len(faces))
    starts = np.cumsum([0] + [len(f) for f in faces[:-1]])
    me.polygons.foreach_set("loop_start", np.asarray(starts, dtype=np.int32))
    me.loops.foreach_set("vertex_index", np.asarray([i for f in faces for i in f], dtype=np.int32))
    me.update(calc_edges=True)
    me.validate()
    if uvs is not None:
        uv = me.uv_layers.new(name="UVMap")
        vi = np.empty(nl, dtype=np.int32)
        me.loops.foreach_get("vertex_index", vi)
        uv.data.foreach_set("uv", np.asarray(uvs, dtype=np.float32)[vi].ravel())
    for an, av in (attrs or {}).items():
        a = me.attributes.new(an, "FLOAT", "POINT")
        a.data.foreach_set("value", np.asarray(av, dtype=np.float32))
    me.polygons.foreach_set("use_smooth", [smooth] * len(faces))
    ob = bpy.data.objects.new(name, me)
    sc.collection.objects.link(ob)
    if mat is not None:
        me.materials.append(mat)
    return ob


def grid_faces(nr, nc, wrap=False):
    f = []
    cols = nc if wrap else nc - 1
    for i in range(nr - 1):
        for j in range(cols):
            j2 = (j + 1) % nc
            f.append((i * nc + j, i * nc + j2, (i + 1) * nc + j2, (i + 1) * nc + j))
    return f


def box(name, size, loc, mat, bevel=0.0, rot=0.0):
    sx, sy, sz = [s / 2 for s in size]
    v = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz),
         (-sx, -sy, sz), (sx, -sy, sz), (sx, sy, sz), (-sx, sy, sz)]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    ob = mesh_obj(name, v, f, smooth=False, mat=mat)
    ob.location = loc
    ob.rotation_euler = (0, 0, rot)
    if bevel:
        m = ob.modifiers.new("bev", "BEVEL")
        m.width = bevel
        m.segments = 3
        m.harden_normals = False
        ob.data.polygons.foreach_set("use_smooth", [True] * 6)
    return ob


def tube_along(name, pts, radii, nseg=24, mat=None, cap=True, uv_scale=1.0, disp=None):
    """A tube along a polyline with per-point radius. disp(theta, s, P) -> radial offset."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    verts, uvs = [], []
    up = Vector((0, 0, 1))
    acc = 0.0
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = up if abs(t.dot(up)) < 0.95 else Vector((1, 0, 0))
        nx = t.cross(ref).normalized()
        ny = t.cross(nx).normalized()
        if i:
            acc += (pts[i] - pts[i - 1]).length
        for k in range(nseg):
            th = 2 * math.pi * k / nseg
            r = radii[i] + (disp(th, i / (n - 1), p) if disp else 0.0)
            verts.append(p + (nx * math.cos(th) + ny * math.sin(th)) * r)
            uvs.append((th * radii[i] * uv_scale, acc * uv_scale))
    faces = grid_faces(n, nseg, wrap=True)
    if cap:
        verts.append(pts[0])
        uvs.append((0, 0))
        c0 = len(verts) - 1
        verts.append(pts[-1])
        uvs.append((0, 0))
        c1 = len(verts) - 1
        for k in range(nseg):
            k2 = (k + 1) % nseg
            faces.append((c0, k2, k))
            faces.append((c1, (n - 1) * nseg + k, (n - 1) * nseg + k2))
    return mesh_obj(name, verts, faces, uvs=uvs, mat=mat)


def smooth_noise(n, scale, rng):
    """1D periodic smooth noise from a few random sines (length n, period n)."""
    x = np.arange(n) / n
    out = np.zeros(n)
    for k in range(1, 7):
        out += rng.normal() / k ** scale * np.sin(2 * math.pi * k * x + rng.uniform(0, 6.3))
    return out


# ---------------------------------------------------------------- textures (numpy, cached)


def save_img(name, arr, alpha=False):
    path = os.path.join(TEX, name + ".png")
    h, w = arr.shape[:2]
    if not os.path.exists(path):
        img = bpy.data.images.new(name, w, h, alpha=alpha, float_buffer=False)
        if arr.ndim == 2:
            arr = np.dstack([arr, arr, arr, np.ones_like(arr)])
        elif arr.shape[2] == 3:
            arr = np.dstack([arr, np.ones(arr.shape[:2])])
        img.pixels.foreach_set(np.ascontiguousarray(arr[::-1], dtype=np.float32).ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        bpy.data.images.remove(img)
    img = bpy.data.images.load(path)
    return img


def mail_tile():
    """Tileable riveted 4-in-1 mail: height + coverage mask. 16 rings across, 32 rows."""
    S = 1024
    nx, ny = 16, 32
    p = S / nx
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) + 0.5
    height = np.full((S, S), -1.0, np.float32)
    rivet = np.zeros((S, S), np.float32)
    rng = np.random.default_rng(7)
    ra, rb, th = 0.60 * p, 0.50 * p, 0.15 * p
    for j in range(-2, ny + 2):
        cy = (j + 0.5) * S / ny
        off = 0.5 * p if j % 2 else 0.0
        tilt = 1.0 if j % 2 else -1.0  # alternate rows lean opposite ways
        for i in range(-2, nx + 2):
            cx = (i + 0.5) * p + off + rng.normal(0, 0.03 * p)
            ccy = cy + rng.normal(0, 0.03 * p)
            # wrapped distance so the tile repeats
            dx = (xx - cx + S / 2) % S - S / 2
            dy = (yy - ccy + S / 2) % S - S / 2
            m = (np.abs(dx) < ra + th) & (np.abs(dy) < rb + th)
            if not m.any():
                continue
            ex, ey = dx[m], dy[m]
            rr = np.sqrt((ex / ra) ** 2 + (ey / rb) ** 2)
            dist = np.abs(rr - 1.0) * 0.5 * (ra + rb)
            tube = np.clip(1.0 - (dist / th) ** 2, 0, None) ** 0.5
            h = np.where(tube > 0, tube * 0.6 + 0.4 * (0.5 + 0.5 * tilt * ex / ra) + j * 0.0, -1)
            # later rows lie over earlier ones near their top edge: tilt layering
            h = h + (ey / rb) * 0.15
            cur = height[m]
            height[m] = np.maximum(cur, h)
            # rivet: a small boss where the ring ends overlap (right side of ring)
            rd = np.sqrt((ex - ra * 0.97) ** 2 + (ey + 0.1 * rb) ** 2)
            rivet[m] = np.maximum(rivet[m], np.clip(1 - rd / (0.11 * p), 0, 1))
    cover = (height > -0.5).astype(np.float32)
    hgt = np.clip(height, 0, None) + rivet * 0.25
    return hgt, cover


def linen_tile():
    """Plain-weave linen threads (height), 512px tile, ~ 40 threads across."""
    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    n = 40
    rng = np.random.default_rng(3)
    jx = np.interp(xx[0], np.linspace(0, S, 65), rng.normal(0, 1.2, 65))
    jy = np.interp(yy[:, 0], np.linspace(0, S, 65), rng.normal(0, 1.2, 65))
    u = 2 * math.pi * (xx + jy[:, None]) * n / S
    v = 2 * math.pi * (yy + jx[None, :]) * n / S
    warp = 0.5 + 0.5 * np.sin(u)
    weft = 0.5 + 0.5 * np.sin(v)
    over = np.sign(np.sin(u / 2) * np.sin(v / 2))
    h = np.where(over > 0, warp * 0.6 + weft * 0.4, weft * 0.6 + warp * 0.4)
    slub = np.interp(np.arange(S), np.linspace(0, S, n), rng.uniform(0.85, 1.15, n))[None, :]
    return np.clip(h * slub, 0, 1)


# ---------------------------------------------------------------- materials


def node_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs[0])
    return m, nt, bsdf, out


def N(nt, t, **kw):
    nd = nt.nodes.new(t)
    for k, v in kw.items():
        if k.startswith("i_"):
            nd.inputs[k[2:].replace("_", " ")].default_value = v
        else:
            setattr(nd, k, v)
    return nd


def L(nt, a, b):
    nt.links.new(a, b)


def noise(nt, scale, detail=4.0, rough=0.55, coord=None, dim="3D"):
    nd = N(nt, "ShaderNodeTexNoise", noise_dimensions=dim)
    nd.inputs["Scale"].default_value = scale
    nd.inputs["Detail"].default_value = detail
    nd.inputs["Roughness"].default_value = rough
    if coord is not None:
        L(nt, coord, nd.inputs["Vector"])
    return nd


def ramp(nt, fac, stops):
    r = N(nt, "ShaderNodeValToRGB")
    el = r.color_ramp.elements
    el[0].position, el[0].color = stops[0][0], (*stops[0][1], 1)
    el[1].position, el[1].color = stops[-1][0], (*stops[-1][1], 1)
    for pos, col in stops[1:-1]:
        e = el.new(pos)
        e.color = (*col, 1)
    L(nt, fac, r.inputs[0])
    return r


def mix_rgb(nt, fac, a, b, blend="MIX"):
    m = N(nt, "ShaderNodeMix", data_type="RGBA", blend_type=blend)
    if isinstance(fac, float):
        m.inputs[0].default_value = fac
    else:
        L(nt, fac, m.inputs[0])
    for idx, x in ((6, a), (7, b)):
        if isinstance(x, tuple):
            m.inputs[idx].default_value = (*x, 1)
        else:
            L(nt, x, m.inputs[idx])
    return m.outputs[2]


def bump(nt, height, strength, distance, normal=None):
    b = N(nt, "ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = distance
    L(nt, height, b.inputs["Height"])
    if normal is not None:
        L(nt, normal, b.inputs["Normal"])
    return b.outputs[0]


MAIL_H, MAIL_C = mail_tile()
IMG_MAIL_H = save_img("mail_height", MAIL_H / max(MAIL_H.max(), 1e-6))
IMG_MAIL_C = save_img("mail_cover", MAIL_C)
IMG_LINEN = save_img("linen", linen_tile())
for im in (IMG_MAIL_H, IMG_MAIL_C, IMG_LINEN):
    im.colorspace_settings.name = "Non-Color"


def mat_mail(name="Mail", ring_cm=1.0, under=(0.05, 0.035, 0.025)):
    m, nt, b, out = node_mat(name)
    uv = N(nt, "ShaderNodeUVMap", uv_map="UVMap")
    mp = N(nt, "ShaderNodeMapping")
    s = 1.0 / (0.16 * ring_cm)  # tile = 16 rings = 16 cm
    mp.inputs["Scale"].default_value = (s, s, s)
    L(nt, uv.outputs[0], mp.inputs[0])
    th = N(nt, "ShaderNodeTexImage", image=IMG_MAIL_H, interpolation="Cubic")
    tc = N(nt, "ShaderNodeTexImage", image=IMG_MAIL_C, interpolation="Linear")
    L(nt, mp.outputs[0], th.inputs[0])
    L(nt, mp.outputs[0], tc.inputs[0])
    geo = N(nt, "ShaderNodeNewGeometry")
    rust = noise(nt, 6.0, 6, 0.6, geo.outputs["Position"])
    rust2 = noise(nt, 40.0, 3, 0.5, geo.outputs["Position"])
    rmask = N(nt, "ShaderNodeMath", operation="MULTIPLY")
    L(nt, rust.outputs[0], rmask.inputs[0])
    L(nt, rust2.outputs[0], rmask.inputs[1])
    rr = ramp(nt, rmask.outputs[0], [(0.18, (0, 0, 0)), (0.34, (1, 1, 1))])
    iron = mix_rgb(nt, rr.outputs[0], (0.17, 0.175, 0.18), (0.16, 0.08, 0.04))
    # wear: ring tops (high height) are rubbed bright
    top = ramp(nt, th.outputs[0], [(0.55, (0, 0, 0)), (0.95, (1, 1, 1))])
    iron2 = mix_rgb(nt, top.outputs[0], iron, (0.40, 0.41, 0.42))
    col = mix_rgb(nt, tc.outputs[0], under, iron2)
    L(nt, col, b.inputs["Base Color"])
    met = N(nt, "ShaderNodeMath", operation="MULTIPLY")
    L(nt, tc.outputs[0], met.inputs[0])
    inv = N(nt, "ShaderNodeMath", operation="SUBTRACT", i_Value=1.0)
    inv.inputs[0].default_value = 1.0
    L(nt, rr.outputs[0], inv.inputs[1])
    L(nt, inv.outputs[0], met.inputs[1])
    L(nt, met.outputs[0], b.inputs["Metallic"])
    rough = N(nt, "ShaderNodeMapRange")
    L(nt, top.outputs[0], rough.inputs[0])
    rough.inputs[3].default_value = 0.62
    rough.inputs[4].default_value = 0.34
    L(nt, rough.outputs[0], b.inputs["Roughness"])
    L(nt, bump(nt, th.outputs[0], 1.0, 0.004 * ring_cm), b.inputs["Normal"])
    return m


def mat_cloth(name, base, var=0.12, weave_cm=2.0, fuzz=0.25, stain=(0.25, 0.2, 0.14)):
    """Linen / canvas with a weave bump, tonal variation and grime toward the hem."""
    m, nt, b, out = node_mat(name)
    uv = N(nt, "ShaderNodeUVMap", uv_map="UVMap")
    mp = N(nt, "ShaderNodeMapping")
    s = 100.0 / weave_cm / 40.0 * 40 / 100 * 100 / 2  # 40 threads per tile
    s = 1.0 / (weave_cm * 0.01 * 40 / 40 * 2.5)
    mp.inputs["Scale"].default_value = (s, s, s)
    L(nt, uv.outputs[0], mp.inputs[0])
    lw = N(nt, "ShaderNodeTexImage", image=IMG_LINEN, interpolation="Cubic")
    L(nt, mp.outputs[0], lw.inputs[0])
    geo = N(nt, "ShaderNodeNewGeometry")
    n1 = noise(nt, 3.0, 5, 0.6, geo.outputs["Position"])
    n2 = noise(nt, 18.0, 4, 0.6, geo.outputs["Position"])
    c = mix_rgb(nt, n1.outputs[0], tuple(x * (1 - var) for x in base), tuple(min(1, x * (1 + var)) for x in base))
    # grime: stronger low on the garment and in random blotches
    sep = N(nt, "ShaderNodeSeparateXYZ")
    L(nt, geo.outputs["Position"], sep.inputs[0])
    low = N(nt, "ShaderNodeMapRange")
    L(nt, sep.outputs[2], low.inputs[0])
    low.inputs[1].default_value = 0.45
    low.inputs[2].default_value = 1.1
    low.inputs[3].default_value = 0.65
    low.inputs[4].default_value = 0.0
    gm = N(nt, "ShaderNodeMath", operation="MULTIPLY")
    L(nt, low.outputs[0], gm.inputs[0])
    blot = ramp(nt, n2.outputs[0], [(0.35, (0.4, 0.4, 0.4)), (0.7, (1, 1, 1))])
    L(nt, blot.outputs[0], gm.inputs[1])
    c2 = mix_rgb(nt, gm.outputs[0], c, stain)
    weave_dark = mix_rgb(nt, lw.outputs[0], (0.78, 0.78, 0.78), (1.0, 1.0, 1.0), "MIX")
    c3 = mix_rgb(nt, 1.0, c2, weave_dark, "MULTIPLY")
    L(nt, c3, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.93
    b.inputs["Specular IOR Level"].default_value = 0.25
    b.inputs["Sheen Weight"].default_value = fuzz * 0.3
    b.inputs["Sheen Tint"].default_value = (*base, 1)
    b.inputs["Sheen Roughness"].default_value = 0.6
    bb = bump(nt, lw.outputs[0], 0.35, 0.0015)
    b2 = bump(nt, n2.outputs[0], 0.08, 0.01, bb)
    L(nt, b2, b.inputs["Normal"])
    return m


def mat_wood(name, base=(0.25, 0.16, 0.09), grain_scale=60.0, rough=0.7, axis="Z"):
    m, nt, b, out = node_mat(name)
    tc = N(nt, "ShaderNodeTexCoord")
    mp = N(nt, "ShaderNodeMapping")
    sx = {"Z": (grain_scale, grain_scale, 1.5), "X": (1.5, grain_scale, grain_scale), "Y": (grain_scale, 1.5, grain_scale)}[axis]
    mp.inputs["Scale"].default_value = sx
    L(nt, tc.outputs["Object"], mp.inputs[0])
    n = noise(nt, 1.0, 6, 0.65, mp.outputs[0])
    w = N(nt, "ShaderNodeTexWave", wave_type="RINGS")
    w.inputs["Scale"].default_value = 0.6
    w.inputs["Distortion"].default_value = 8.0
    w.inputs["Detail"].default_value = 3
    L(nt, mp.outputs[0], w.inputs[0])
    g = ramp(nt, w.outputs[1], [(0.0, (0.6, 0.6, 0.6)), (0.6, (1, 1, 1)), (1.0, (0.75, 0.75, 0.75))])
    c = mix_rgb(nt, n.outputs[0], tuple(x * 0.7 for x in base), tuple(x * 1.25 for x in base))
    c2 = mix_rgb(nt, 1.0, c, g.outputs[0], "MULTIPLY")
    L(nt, c2, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = 0.3
    L(nt, bump(nt, w.outputs[1], 0.25, 0.002), b.inputs["Normal"])
    return m


def mat_iron(name, base=(0.12, 0.12, 0.13), rust_amt=0.45, polish_attr=None, dent=0.0, hammer=0.0):
    m, nt, b, out = node_mat(name)
    geo = N(nt, "ShaderNodeNewGeometry")
    n1 = noise(nt, 9.0, 7, 0.62, geo.outputs["Position"])
    n2 = noise(nt, 55.0, 4, 0.6, geo.outputs["Position"])
    mul = N(nt, "ShaderNodeMath", operation="MULTIPLY")
    L(nt, n1.outputs[0], mul.inputs[0])
    L(nt, n2.outputs[0], mul.inputs[1])
    lo = 0.36 - 0.12 * rust_amt
    rr = ramp(nt, mul.outputs[0], [(lo, (0, 0, 0)), (lo + 0.1, (1, 1, 1))])
    scale = N(nt, "ShaderNodeMath", operation="MULTIPLY", i_Value=rust_amt)
    L(nt, rr.outputs[0], scale.inputs[0])
    scale.inputs[1].default_value = rust_amt * 1.6
    rust_col = ramp(nt, n2.outputs[0], [(0.3, (0.13, 0.055, 0.025)), (0.7, (0.3, 0.13, 0.05))])
    blot = ramp(nt, n1.outputs[0], [(0.3, (0.85, 0.85, 0.85)), (0.7, (1.15, 1.15, 1.15))])
    ironc = mix_rgb(nt, 1.0, base, blot.outputs[0], "MULTIPLY")
    pol_fac = None
    if polish_attr:
        at = N(nt, "ShaderNodeAttribute", attribute_name=polish_attr)
        pol_fac = at.outputs["Fac"]
        ironc = mix_rgb(nt, pol_fac, ironc, (0.62, 0.62, 0.64))
    col = mix_rgb(nt, scale.outputs[0], ironc, rust_col.outputs[0])
    L(nt, col, b.inputs["Base Color"])
    inv = N(nt, "ShaderNodeMath", operation="SUBTRACT")
    inv.inputs[0].default_value = 1.0
    L(nt, scale.outputs[0], inv.inputs[1])
    L(nt, inv.outputs[0], b.inputs["Metallic"])
    ro = N(nt, "ShaderNodeMapRange")
    L(nt, scale.outputs[0], ro.inputs[0])
    ro.inputs[3].default_value = 0.42
    ro.inputs[4].default_value = 0.85
    if pol_fac is not None:
        ro2 = N(nt, "ShaderNodeMix", data_type="FLOAT")
        L(nt, pol_fac, ro2.inputs[0])
        L(nt, ro.outputs[0], ro2.inputs[2])
        ro2.inputs[3].default_value = 0.22
        L(nt, ro2.outputs[0], b.inputs["Roughness"])
    else:
        L(nt, ro.outputs[0], b.inputs["Roughness"])
    bb = bump(nt, n2.outputs[0], 0.25 + 0.3 * rust_amt, 0.0015)
    if dent:
        n3 = noise(nt, 4.0, 2, 0.5, geo.outputs["Position"])
        bb = bump(nt, n3.outputs[0], dent, 0.01, bb)
    if hammer:
        # planishing-hammer facets: shallow overlapping dishes a couple of cm across
        vh = N(nt, "ShaderNodeTexVoronoi", feature="F1")
        vh.inputs["Scale"].default_value = 70.0
        vh.inputs["Randomness"].default_value = 0.9
        L(nt, geo.outputs["Position"], vh.inputs[0])
        sq = N(nt, "ShaderNodeMath", operation="POWER")
        L(nt, vh.outputs[0], sq.inputs[0])
        sq.inputs[1].default_value = 0.5
        bb = bump(nt, sq.outputs[0], hammer, 0.004, bb)
    L(nt, bb, b.inputs["Normal"])
    return m


def mat_leather(name, base=(0.17, 0.09, 0.045)):
    m, nt, b, out = node_mat(name)
    geo = N(nt, "ShaderNodeNewGeometry")
    n1 = noise(nt, 12.0, 6, 0.6, geo.outputs["Position"])
    v = N(nt, "ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE")
    v.inputs["Scale"].default_value = 260.0
    L(nt, geo.outputs["Position"], v.inputs[0])
    c = mix_rgb(nt, n1.outputs[0], tuple(x * 0.65 for x in base), tuple(x * 1.35 for x in base))
    L(nt, c, b.inputs["Base Color"])
    ro = N(nt, "ShaderNodeMapRange")
    L(nt, n1.outputs[0], ro.inputs[0])
    ro.inputs[3].default_value = 0.45
    ro.inputs[4].default_value = 0.75
    L(nt, ro.outputs[0], b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = 0.35
    L(nt, bump(nt, v.outputs[0], 0.12, 0.0008), b.inputs["Normal"])
    return m


def mat_limewash(name):
    """Lime render over rubble: render mostly, stone shows where it has spalled off."""
    m, nt, b, out = node_mat(name)
    geo = N(nt, "ShaderNodeNewGeometry")
    pos = geo.outputs["Position"]
    big = noise(nt, 0.9, 6, 0.62, pos)
    fine = noise(nt, 14.0, 6, 0.6, pos)
    spall = ramp(nt, big.outputs[0], [(0.665, (0, 0, 0)), (0.685, (1, 1, 1))])
    sep = N(nt, "ShaderNodeSeparateXYZ")
    L(nt, pos, sep.inputs[0])
    damp = N(nt, "ShaderNodeMapRange")
    L(nt, sep.outputs[2], damp.inputs[0])
    damp.inputs[1].default_value = 0.0
    damp.inputs[2].default_value = 0.7
    damp.inputs[3].default_value = 0.7
    damp.inputs[4].default_value = 0.0
    dn = noise(nt, 2.5, 5, 0.6, pos)
    dm = N(nt, "ShaderNodeMath", operation="MULTIPLY")
    L(nt, damp.outputs[0], dm.inputs[0])
    L(nt, dn.outputs[0], dm.inputs[1])
    lime = mix_rgb(nt, fine.outputs[0], (0.34, 0.345, 0.33), (0.44, 0.44, 0.42))
    lime2 = mix_rgb(nt, dm.outputs[0], lime, (0.20, 0.21, 0.17))
    # spalled patches: grey-brown limestone rubble with dark mortar
    v = N(nt, "ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE")
    v.inputs["Scale"].default_value = 6.0
    L(nt, pos, v.inputs[0])
    joint = ramp(nt, v.outputs[0], [(0.02, (0, 0, 0)), (0.08, (1, 1, 1))])
    stone = mix_rgb(nt, fine.outputs[0], (0.24, 0.23, 0.21), (0.36, 0.34, 0.30))
    stone2 = mix_rgb(nt, joint.outputs[0], (0.10, 0.09, 0.08), stone)
    col = mix_rgb(nt, spall.outputs[0], lime2, stone2)
    L(nt, col, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.95
    b.inputs["Specular IOR Level"].default_value = 0.15
    hmix = N(nt, "ShaderNodeMix", data_type="FLOAT")
    L(nt, spall.outputs[0], hmix.inputs[0])
    L(nt, fine.outputs[0], hmix.inputs[2])
    L(nt, joint.outputs[0], hmix.inputs[3])
    bb = bump(nt, hmix.outputs[0], 0.3, 0.004)
    bb2 = bump(nt, big.outputs[0], 0.2, 0.02, bb)
    L(nt, bb2, b.inputs["Normal"])
    return m


def mat_earth(name):
    m, nt, b, out = node_mat(name)
    geo = N(nt, "ShaderNodeNewGeometry")
    pos = geo.outputs["Position"]
    n1 = noise(nt, 2.0, 6, 0.6, pos)
    n2 = noise(nt, 30.0, 5, 0.6, pos)
    c = mix_rgb(nt, n1.outputs[0], (0.10, 0.08, 0.06), (0.20, 0.16, 0.12))
    c2 = mix_rgb(nt, n2.outputs[0], c, (0.26, 0.22, 0.17), "OVERLAY")
    L(nt, c2, b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.92
    b.inputs["Specular IOR Level"].default_value = 0.2
    L(nt, bump(nt, n2.outputs[0], 0.3, 0.004), b.inputs["Normal"])
    return m


def mat_simple(name, col, rough=0.8, spec=0.3, sheen=0.0):
    m, nt, b, out = node_mat(name)
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = spec
    b.inputs["Sheen Weight"].default_value = sheen
    return m


def mat_rush():
    m, nt, b, out = node_mat("Rush")
    at = N(nt, "ShaderNodeAttribute", attribute_name="tone")
    c = ramp(nt, at.outputs["Fac"], [(0.0, (0.16, 0.13, 0.07)), (0.5, (0.34, 0.28, 0.14)), (1.0, (0.42, 0.38, 0.22))])
    L(nt, c.outputs[0], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.75
    b.inputs["Specular IOR Level"].default_value = 0.3
    return m


M_MAIL = mat_mail()
M_MAIL_AV = mat_mail("MailAventail", ring_cm=0.8)
M_AKETON = mat_cloth("Aketon", (0.20, 0.165, 0.11), fuzz=0.12, weave_cm=2.4, stain=(0.18, 0.14, 0.09))
M_LINING = mat_cloth("Lining", (0.30, 0.10, 0.07), weave_cm=2.0)  # madder-red linen showing at the collar
M_BRAT = mat_cloth("Brat", (0.04, 0.075, 0.20), var=0.18, weave_cm=5.0, fuzz=0.6, stain=(0.06, 0.07, 0.09))
M_OAK = mat_wood("Oak", (0.11, 0.075, 0.045))
M_OAK_X = mat_wood("OakX", (0.10, 0.07, 0.042), axis="X")
M_ASH = mat_wood("Ash", (0.20, 0.14, 0.085), grain_scale=90.0, rough=0.6)
M_IRON = mat_iron("Iron", rust_amt=0.45)
M_HELM = mat_iron("Helm", base=(0.30, 0.30, 0.31), rust_amt=0.15, dent=0.12, hammer=0.35)
M_BLADE = mat_iron("Blade", base=(0.16, 0.16, 0.17), rust_amt=0.18, polish_attr="edge", hammer=0.3)
M_LEATHER = mat_leather("Leather")
M_LEATHER2 = mat_leather("LeatherDark", (0.09, 0.05, 0.03))
M_LIME = mat_limewash("Lime")
M_EARTH = mat_earth("Earth")
M_RUSH = mat_rush()
M_BLACK = mat_simple("Void", (0.005, 0.005, 0.006), 1.0, 0.0)
M_STONE = mat_simple("Whetstone", (0.22, 0.22, 0.24), 0.7, 0.3)

# ---------------------------------------------------------------- the stand (kit hangs on it)
STAND = Matrix.Translation((0, 0, 0)) @ Matrix.Rotation(math.radians(28), 4, "Z")


def place(ob, mtx=STAND):
    ob.matrix_world = mtx @ ob.matrix_world
    return ob


stand_parts = []
# cross foot: two squared oak beams
stand_parts.append(box("FootA", (0.80, 0.09, 0.08), (0, 0, 0.04), M_OAK_X, bevel=0.01))
stand_parts.append(box("FootB", (0.09, 0.80, 0.08), (0, 0, 0.04), M_OAK_X, bevel=0.01))
for k in range(4):  # braces
    a = k * math.pi / 2
    br = box("Brace%d" % k, (0.26, 0.05, 0.05), (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.15), M_OAK, bevel=0.006, rot=a)
    br.rotation_euler = (0, math.radians(40), a)
    br.location = (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.16)
    stand_parts.append(br)
stand_parts.append(box("Post", (0.065, 0.065, 1.50), (0, 0, 0.82), M_OAK, bevel=0.008))
stand_parts.append(box("Crossbar", (0.40, 0.05, 0.045), (0, 0, 1.43), M_OAK_X, bevel=0.008))
# head form: an adzed oak block, rounded
hv, hf, huv = [], [], []
nu, nv = 28, 18
for i in range(nv):
    t = i / (nv - 1)
    z = 1.50 + t * 0.19
    r = 0.035 + 0.05 * math.sqrt(max(0.0, 1 - (2 * t - 1.05) ** 2))
    for j in range(nu):
        a = 2 * math.pi * j / nu
        facet = 1 + 0.03 * math.cos(7 * a + t * 3)
        hv.append((math.cos(a) * r * 0.92 * facet, math.sin(a) * r * 1.05 * facet, z))
        huv.append((a, t))
hf = grid_faces(nv, nu, wrap=True)
hv.append((0, 0, 1.693))
c = len(hv) - 1
for j in range(nu):
    hf.append(((nv - 1) * nu + j, (nv - 1) * nu + (j + 1) % nu, c))
stand_parts.append(mesh_obj("HeadForm", hv, hf, uvs=[(0, 0)] * len(hv), mat=mat_simple("HeadLeather", (0.025, 0.018, 0.014), 0.6, 0.3)))
for ob in stand_parts:
    place(ob)

# ---------------------------------------------------------------- the aketon (cotún)
# body cross-sections in stand space (front = -y): z, half-width a, half-depth b, centre y
SECT = np.array([
    [1.505, 0.050, 0.048, 0.000],
    [1.495, 0.090, 0.075, 0.000],
    [1.478, 0.150, 0.098, 0.002],
    [1.455, 0.198, 0.108, 0.004],
    [1.425, 0.214, 0.116, 0.004],
    [1.380, 0.212, 0.122, 0.000],
    [1.300, 0.200, 0.128, -0.006],
    [1.200, 0.188, 0.126, -0.008],
    [1.080, 0.172, 0.118, -0.004],
    [0.980, 0.166, 0.114, 0.000],
    [0.900, 0.176, 0.124, 0.002],
    [0.800, 0.196, 0.142, 0.004],
    [0.700, 0.214, 0.160, 0.006],
    [0.600, 0.232, 0.178, 0.008],
    [0.540, 0.244, 0.188, 0.010],
])


def sect_at(z):
    zs = SECT[::-1, 0]
    return [np.interp(z, zs, SECT[::-1, k]) for k in (1, 2, 3)]


def super_ellipse(a, b, th, e=2.4):
    c, s = np.cos(th), np.sin(th)
    x = a * np.sign(c) * np.abs(c) ** (2 / e)
    y = b * np.sign(s) * np.abs(s) ** (2 / e)
    return x, y


def body_shell(name, z_top, z_bot, off, nz, nth, mat, quilt=0.0, fold=0.0, seed=0, hem_wave=0.0, front_gap=0.0):
    """A garment shell over the stand's body sections, offset outward by `off`."""
    rng = np.random.default_rng(seed)
    th = np.linspace(-math.pi, math.pi, nth, endpoint=False)
    zs = np.linspace(z_top, z_bot, nz)
    folds = [smooth_noise(nth, 1.1, rng) for _ in range(3)]
    hem = smooth_noise(nth, 1.4, rng)
    verts, uvs = [], []
    for i, z in enumerate(zs):
        t = i / (nz - 1)
        if i == nz - 1:
            z = z + hem_wave * hem
        else:
            z = z + hem_wave * hem * t ** 6
        a, b, cy = sect_at(z)
        x, y = super_ellipse(a + off, b + off, th)
        # perimeter coordinate for UVs (arc length)
        dx = np.diff(np.append(x, x[0]))
        dy = np.diff(np.append(y, y[0]))
        arc = np.concatenate([[0], np.cumsum(np.hypot(dx, dy))[:-1]])
        r = np.hypot(x, y) + 1e-9
        nxv, nyv = x / r, y / r
        d = np.zeros(nth)
        if quilt:
            # vertical quilting channels every 4 cm, puffed between stitch lines
            d += quilt * (np.abs(np.sin(math.pi * arc / 0.04)) ** 0.6 - 0.6)
        if fold:
            below = np.clip((1.02 - z) / 0.45, 0, 1) ** 1.3
            above = np.clip((z - 1.3) / 0.15, 0, 1)
            d += fold * (below * (folds[0] * 1.0 + folds[1] * 0.5) + above * 0.3 * folds[2])
        if front_gap:
            # front opening: a slight groove down the centre front (th = -pi/2)
            g = np.exp(-((th + math.pi / 2) / 0.05) ** 2)
            d -= front_gap * g
        verts.extend(np.stack([x + nxv * d, y + nyv * d + cy, np.full(nth, z)], 1))
        uvs.extend(np.stack([arc, np.full(nth, z_top - z)], 1))
    faces = grid_faces(nz, nth, wrap=True)
    # seam: uv wrap would smear one column; acceptable at the back (th = pi)
    return mesh_obj(name, verts, faces, uvs=uvs, mat=mat)


def sleeve(name, side, z0, length, r0, r1, mat, off=0.0, droop=0.0, seed=0, quilt=0.0, fold=0.0, cap=False):
    """A sleeve hanging from the shoulder: down and slightly out, with a soft elbow."""
    rng = np.random.default_rng(seed)
    sx = side
    pts = []
    n = 16
    for i in range(n):
        t = i / (n - 1)
        ang = math.radians(14 + 10 * t)  # opens out a little toward the cuff
        x = sx * (0.175 + 0.02 * math.sin(t * math.pi) + t * length * math.sin(ang) * 0.55)
        y = 0.008 - 0.04 * t ** 2 + droop * t
        z = z0 - t * length * math.cos(ang * 0.6)
        pts.append((x, y, z))
    radii = [r0 + (r1 - r0) * (i / (n - 1)) ** 0.8 + off for i in range(n)]
    fn = [smooth_noise(64, 1.0, rng) for _ in range(2)]

    def disp(theta, s, p):
        k = int(theta / (2 * math.pi) * 64) % 64
        d = 0.0
        if quilt:
            d += quilt * (abs(math.sin(theta * 6)) ** 0.6 - 0.6)
        if fold:
            d += fold * (fn[0][k] * (0.4 + s) + fn[1][k] * 0.4 * math.sin(s * 9))
            # concertina creases where the empty sleeve settles, strongest on the inner side and near the elbow
            inner = 0.5 + 0.5 * math.cos(theta - math.pi * (0.0 if side > 0 else 1.0))
            d += fold * 1.4 * inner * math.sin(s * 2 * math.pi * 6 + fn[0][(k * 3) % 64] * 2) * math.sin(math.pi * s)
            # empty sleeves flatten front-to-back
            d -= 0.012 * abs(math.sin(theta)) * s
        return d
    return tube_along(name, pts, radii, nseg=32, mat=mat, cap=cap, disp=disp)


aketon = body_shell("Aketon", 1.505, 0.54, 0.0, 160, 220, M_AKETON, quilt=0.010, fold=0.014,
                    seed=2, hem_wave=0.012, front_gap=0.006)
place(aketon)
for sd, sn in ((-1, "L"), (1, "R")):
    s = sleeve("AketonSleeve" + sn, sd, 1.40, 0.60, 0.072, 0.056, M_AKETON, seed=5 + sd, quilt=0.006, fold=0.011)
    place(s)
    # cuff end: dark inner disc so we never look into an empty tube
# collar lining band (madder red linen) just above the mail
place(body_shell("AketonCollar", 1.512, 1.49, 0.006, 6, 96, M_LINING))

# lacing points down the front of the aketon skirt (below the mail): leather thongs
lace_pts = []
for k in range(5):
    z = 0.74 - k * 0.04
    a, b, cy = sect_at(z)
    lace_pts.append((0.0, -(b + 0.007) + cy, z))
for k, p in enumerate(lace_pts):
    t = tube_along("Lace%d" % k, [(p[0] - 0.012, p[1] - 0.002, p[2]), (p[0], p[1] - 0.006, p[2] - 0.003),
                                  (p[0] + 0.012, p[1] - 0.002, p[2])], [0.0025] * 3, nseg=6, mat=M_LEATHER)
    place(t)
    tail = tube_along("LaceTail%d" % k, [(p[0] + 0.004, p[1] - 0.006, p[2] - 0.003),
                                         (p[0] + 0.006 + 0.004 * k % 3, p[1] - 0.009, p[2] - 0.035),
                                         (p[0] + 0.004, p[1] - 0.010, p[2] - 0.06 - 0.01 * (k % 2))],
                      [0.0022, 0.002, 0.0016], nseg=6, mat=M_LEATHER)
    place(tail)

# ---------------------------------------------------------------- the mail habergeon (lúireach)
mail = body_shell("Habergeon", 1.50, 0.80, 0.016, 90, 160, M_MAIL, quilt=0.002, fold=0.006,
                  seed=9, hem_wave=0.008)
place(mail)
for sd, sn in ((-1, "L"), (1, "R")):
    place(sleeve("MailSleeve" + sn, sd, 1.405, 0.30, 0.075, 0.068, M_MAIL, off=0.012, seed=11 + sd,
                 quilt=0.0, fold=0.008))
# brass-free iron edge ring at the mail hem: a row of slightly bigger rings reads as a border
place(body_shell("MailHemBand", 0.835, 0.80, 0.019, 4, 160, M_MAIL_AV, hem_wave=0.008, seed=9))

# a leather sword-belt with a plain iron buckle, slung loose round the hips (over the mail)
belt_pts = []
for k in range(41):
    th = -math.pi + 2 * math.pi * k / 40
    z = 0.86 - 0.035 * (1 - math.cos(th + math.pi / 2)) * 0.5 - 0.02 * math.sin(th)
    a, b, cy = sect_at(z)
    x, y = super_ellipse(a + 0.024, b + 0.024, np.array([th]))
    belt_pts.append((float(x[0]), float(y[0]) + cy, z))
belt_v, belt_f, belt_uv = [], [], []
for k, p in enumerate(belt_pts):
    for h in (-0.02, 0.02):
        belt_v.append((p[0], p[1], p[2] + h))
        belt_uv.append((k * 0.03, h))
for k in range(40):
    belt_f.append((2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1))
belt = mesh_obj("Belt", belt_v, belt_f, uvs=belt_uv, mat=M_LEATHER)
sol = belt.modifiers.new("sol", "SOLIDIFY")
sol.thickness = 0.005
place(belt)
bk = belt_pts[30]
buckle = box("Buckle", (0.05, 0.01, 0.048), (bk[0], bk[1] - 0.004, bk[2]), M_IRON, bevel=0.004)
buckle.rotation_euler = (0, 0, math.atan2(bk[1], bk[0]) + math.pi / 2)
place(buckle)

# ---------------------------------------------------------------- the bascinet and its aventail


def rim_z(th):
    """Lower edge of the bascinet: low over the ears and nape, high at the face opening."""
    front = np.exp(-((th + math.pi / 2) / 0.75) ** 2)  # th=-pi/2 faces front (-y)
    back = np.exp(-((th - math.pi / 2) / 0.9) ** 2)
    return 1.575 + 0.058 * front - 0.012 * back


def helm_R(th):
    x, y = super_ellipse(0.107, 0.124, th, e=2.1)
    return np.hypot(x, y)


th_h = np.linspace(-math.pi, math.pi, 96, endpoint=False)
apex = np.array([0.0, 0.028, 1.915])  # the point leans back a little
hv, huv = [], []
ns = 40
for i in range(ns):
    s = i / (ns - 1)
    zr = rim_z(th_h)
    R = helm_R(th_h)
    # ogival profile: steep sides, then drawing to a point
    prof = (1 - s ** 1.7) ** 0.85
    z = zr + (apex[2] - zr) * (s ** 0.92)
    x = np.cos(th_h) * R * prof + apex[0] * s ** 2
    y = np.sin(th_h) * R * prof + apex[1] * s ** 2.2
    # roll the brow edge out slightly for the first few rows
    hv.extend(np.stack([x, y, z], 1))
    huv.extend(np.stack([th_h * 0.11, np.full(96, s * 0.4)], 1))
hf = grid_faces(ns, 96, wrap=True)
helm = mesh_obj("Bascinet", hv, hf, uvs=huv, mat=M_HELM)
sol = helm.modifiers.new("sol", "SOLIDIFY")
sol.thickness = 0.003
sol.offset = 1.0
place(helm)

# turned (rolled) edge round the whole lower rim and face opening
bead = [(math.cos(t_) * (float(helm_R(np.array([t_]))[0]) + 0.002), math.sin(t_) * (float(helm_R(np.array([t_]))[0]) + 0.002),
         float(rim_z(np.array([t_]))[0]) + 0.002) for t_ in np.linspace(-math.pi, math.pi, 97)]
place(tube_along("HelmBead", bead, [0.0035] * len(bead), nseg=8, mat=M_HELM, cap=False))

# vervelles: iron staples round the lower edge that the aventail is laced to, with a leather lace
verv_line = []
for k in range(30):
    th = -math.pi + 2 * math.pi * (k + 0.5) / 30
    if abs(th + math.pi / 2) < 0.55:
        continue  # not across the face opening
    R = float(helm_R(np.array([th]))[0]) + 0.004
    z = float(rim_z(np.array([th]))[0]) + 0.026
    p = (math.cos(th) * R, math.sin(th) * R, z)
    verv_line.append((th, p))
    st = box("Vervelle%d" % k, (0.008, 0.006, 0.014), p, M_IRON, bevel=0.002, rot=th + math.pi / 2)
    place(st)
lace_path = [(math.cos(th) * (float(helm_R(np.array([th]))[0]) + 0.007),
              math.sin(th) * (float(helm_R(np.array([th]))[0]) + 0.007),
              float(rim_z(np.array([th]))[0]) + 0.026) for th, _ in verv_line]
place(tube_along("AventailLace", lace_path, [0.0022] * len(lace_path), nseg=6, mat=M_LEATHER2, cap=False))

# aventail (camail): mail cape hanging from the vervelles over the shoulders
th_a = np.linspace(-math.pi, math.pi, 140, endpoint=False)
front_w = np.exp(-((th_a + math.pi / 2) / 0.62) ** 2)
na = 34
av, auv = [], []
rngA = np.random.default_rng(21)
fa = [smooth_noise(140, 1.0, rngA) for _ in range(2)]
for i in range(na):
    s = i / (na - 1)
    ztop = (rim_z(th_a) + 0.018) * (1 - front_w) + 1.535 * front_w
    Rtop = (helm_R(th_a) + 0.006) * (1 - front_w) + 0.072 * front_w
    side = np.abs(np.cos(th_a))  # 1 at the shoulders, 0 front/back
    zbot = 1.445 + 0.02 * side - 0.075 * (1 - side) - 0.02 * front_w
    xb, yb = super_ellipse(0.232, 0.158, th_a)
    Rbot = np.hypot(xb, yb)
    ease = s ** 1.6
    z = ztop + (zbot - ztop) * s
    R = Rtop + (Rbot - Rtop) * ease
    # mail hangs: small vertical folds, more at the hem
    R = R + 0.006 * s * (fa[0] + 0.5 * fa[1])
    # keep it outside the mail shirt's shoulders
    for k in range(len(th_a)):
        if z[k] < 1.505:
            a, b, cy = sect_at(z[k])
            bx, by = super_ellipse(a + 0.022, b + 0.022, np.array([th_a[k]]))
            R[k] = max(R[k], math.hypot(bx[0], by[0]) + 0.004)
    x = np.cos(th_a) * R
    y = np.sin(th_a) * R
    av.extend(np.stack([x, y, z], 1))
    arc = th_a * 0.14
    auv.extend(np.stack([arc, np.full(140, s * 0.16)], 1))
avf = grid_faces(na, 140, wrap=True)
aventail = mesh_obj("Aventail", av, avf, uvs=auv, mat=M_MAIL_AV)
sol = aventail.modifiers.new("sol", "SOLIDIFY")
sol.thickness = 0.003
place(aventail)

# ---------------------------------------------------------------- the room: tower-house ground floor
ROOM_X0, ROOM_X1, ROOM_Y0, ROOM_Y1 = -1.75, 3.2, -4.5, 0.95


def wall_grid(name, p0, du, dv, nu, nv, normal, amp=0.025, seed=0, hole=None):
    rng = np.random.default_rng(seed)
    p0, du, dv, normal = map(np.asarray, (p0, du, dv, normal))
    us, vs = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv))
    L_u, L_v = np.linalg.norm(du), np.linalg.norm(dv)
    # lumpy render over rubble: a few octaves of value noise
    h = np.zeros_like(us)
    for k, sc_ in enumerate((3, 7, 17, 41)):
        g = rng.normal(0, 1, (int(sc_ * L_v / 2) + 3, int(sc_ * L_u / 2) + 3))
        gy = vs * (g.shape[0] - 2)
        gx = us * (g.shape[1] - 2)
        iy, ix = gy.astype(int), gx.astype(int)
        fy, fx = gy - iy, gx - ix
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        v = (g[iy, ix] * (1 - fx) * (1 - fy) + g[iy, ix + 1] * fx * (1 - fy) + g[iy + 1, ix] * (1 - fx) * fy
             + g[iy + 1, ix + 1] * fx * fy)
        h += v / (1.9 ** k)
    pts = p0 + us[..., None] * du + vs[..., None] * dv + (h * amp)[..., None] * normal
    verts = pts.reshape(-1, 3)
    faces = grid_faces(nv, nu)
    if hole is not None:
        keep = []
        for f in faces:
            c = verts[list(f)].mean(0)
            if not hole(c):
                keep.append(f)
        faces = keep
    uvs = np.stack([us.ravel() * L_u, vs.ravel() * L_v], 1)
    return mesh_obj(name, verts, faces, uvs=uvs, mat=M_LIME)


# window: a deep splayed embrasure in the west wall, slit to the outside
WIN_Y0, WIN_Y1, WIN_Z0, WIN_Z1 = -0.42, 0.18, 0.95, 2.05


def in_window(c):
    return WIN_Y0 < c[1] < WIN_Y1 and WIN_Z0 < c[2] < WIN_Z1


wall_grid("WallBack", (ROOM_X0, ROOM_Y1, 0), (ROOM_X1 - ROOM_X0, 0, 0), (0, 0, 3.4), 220, 150, (0, -1, 0), seed=1)
wall_grid("WallWest", (ROOM_X0, ROOM_Y0, 0), (0, ROOM_Y1 - ROOM_Y0, 0), (0, 0, 3.4), 240, 150, (1, 0, 0),
          seed=2, hole=in_window)
wall_grid("WallEast", (ROOM_X1, ROOM_Y1, 0), (0, ROOM_Y0 - ROOM_Y1, 0), (0, 0, 3.4), 120, 80, (-1, 0, 0), seed=3)
wall_grid("WallSouth", (ROOM_X1, ROOM_Y0, 0), (ROOM_X0 - ROOM_X1, 0, 0), (0, 0, 3.4), 80, 60, (0, 1, 0), seed=4)
# embrasure reveals: splayed jambs, sill and a sloping soffit (1.1 m deep wall)
D = 1.1
slit = (-0.17, -0.07, 1.20, 1.85)  # outer slit y0, y1, z0, z1
emb = [
    ("JambS", (ROOM_X0, WIN_Y0, WIN_Z0), (-D, slit[0] - WIN_Y0, 0), (0, 0, WIN_Z1 - WIN_Z0), (0, 1, 0)),
    ("JambN", (ROOM_X0, WIN_Y1, WIN_Z0), (0, 0, WIN_Z1 - WIN_Z0), (-D, slit[1] - WIN_Y1, 0), (0, -1, 0)),
    ("Sill", (ROOM_X0, WIN_Y0, WIN_Z0), (0, WIN_Y1 - WIN_Y0, 0), (-D, 0, slit[2] - WIN_Z0), (0, 0, 1)),
    ("Soffit", (ROOM_X0, WIN_Y0, WIN_Z1), (-D, 0, slit[3] - WIN_Z1), (0, WIN_Y1 - WIN_Y0, 0), (0, 0, -1)),
]
for nm, p0, du, dv, nrm in emb:
    wall_grid(nm, p0, du, dv, 40, 40, nrm, amp=0.007, seed=len(nm) * 7)
# dressed limestone jamb stones and a lintel round the inner opening, so it reads as a cut embrasure
M_DRESSED = mat_simple("Dressed", (0.30, 0.30, 0.28), 0.85, 0.2)
zc = WIN_Z0
k = 0
while zc < WIN_Z1 - 0.05:
    hgt = min(0.22 + 0.06 * (k % 2), WIN_Z1 - zc)
    wid = 0.20 if k % 2 else 0.13
    for yy_, sgn in ((WIN_Y0, -1), (WIN_Y1, 1)):
        box("Jamb%d_%d" % (k, sgn), (0.16, wid, hgt - 0.012), (ROOM_X0 - 0.07, yy_ + sgn * wid / 2, zc + hgt / 2), M_DRESSED,
            bevel=0.008)
    zc += hgt
    k += 1
box("Lintel", (0.18, WIN_Y1 - WIN_Y0 + 0.5, 0.2), (ROOM_X0 - 0.08, (WIN_Y0 + WIN_Y1) / 2, WIN_Z1 + 0.1), M_DRESSED, bevel=0.01)
box("SillStone", (0.2, WIN_Y1 - WIN_Y0 + 0.36, 0.08), (ROOM_X0 - 0.06, (WIN_Y0 + WIN_Y1) / 2, WIN_Z0 - 0.03), M_DRESSED,
    bevel=0.01)
# outer wall face around the slit, so only the slit lets light in
xo = ROOM_X0 - D
for nm, p0, du, dv in (("OutS", (xo, -4.5, 0), (0, slit[0] + 4.5, 0), (0, 0, 3.4)),
                       ("OutN", (xo, slit[1], 0), (0, 2.0, 0), (0, 0, 3.4)),
                       ("OutLo", (xo, slit[0], 0), (0, slit[1] - slit[0], 0), (0, 0, slit[2])),
                       ("OutHi", (xo, slit[0], slit[3]), (0, slit[1] - slit[0], 0), (0, 0, 3.4 - slit[3]))):
    ob = wall_grid(nm, p0, du, dv, 4, 4, (1, 0, 0), amp=0.0)
    ob.data.materials[0] = M_BLACK
# fill the wall core between inner and outer faces above/below/around the embrasure
box("CoreS", (D - 0.1, 3.0, 3.4), (ROOM_X0 - D / 2 - 0.05, WIN_Y0 - 1.5 - 0.02, 1.7), M_BLACK)
box("CoreN", (D - 0.1, 0.8, 3.4), (ROOM_X0 - D / 2 - 0.05, WIN_Y1 + 0.4 + 0.02, 1.7), M_BLACK)

# earthen floor with a few worn flags near the door side
fl = wall_grid("Floor", (ROOM_X0, ROOM_Y0, 0), (ROOM_X1 - ROOM_X0, 0, 0), (0, ROOM_Y1 - ROOM_Y0, 0), 200, 220,
               (0, 0, 1), amp=0.012, seed=6)
fl.data.materials[0] = M_EARTH

# barrel vault on wicker centring (the classic tower-house ground floor)
vr = (ROOM_X1 - ROOM_X0) / 2
vx = (ROOM_X0 + ROOM_X1) / 2
vv, vuv = [], []
nvt, nvl = 60, 40
for i in range(nvl):
    y = ROOM_Y0 + (ROOM_Y1 - ROOM_Y0) * i / (nvl - 1)
    for j in range(nvt):
        a = math.pi * j / (nvt - 1)
        wick = 0.006 * math.sin(a * vr * 2 * math.pi / 0.05)  # wicker impressions, every 5 cm
        vv.append((vx + math.cos(a) * (vr + wick), y, 2.45 + math.sin(a) * (vr * 0.55 + wick)))
        vuv.append((a * vr, y))
vault = mesh_obj("Vault", vv, grid_faces(nvl, nvt), uvs=vuv, mat=M_LIME)
vault.data.polygons.foreach_set("use_smooth", [True] * len(vault.data.polygons))
box("VaultSpringer", (ROOM_X1 - ROOM_X0, 0.05, 0.05), (vx, ROOM_Y1 - 0.02, 2.45), M_LIME)

# rushes strewn on the floor: one merged mesh of thin bent ribbons
rv, rf, rt = [], [], []
nr = 4200
cx_, cy_ = RNG.uniform(ROOM_X0 + 0.1, ROOM_X1 - 0.1, nr), RNG.uniform(ROOM_Y0 + 0.1, ROOM_Y1 - 0.08, nr)
# fewer under the stand's foot and in a worn path from the door
keep = (np.hypot(cx_, cy_) > 0.45) | (RNG.random(nr) < 0.25)
keep &= ~((np.abs(cx_ - 1.6) < 0.45) & (cy_ < -1.0) & (RNG.random(nr) < 0.7))
for x0, y0 in zip(cx_[keep], cy_[keep]):
    ang = RNG.uniform(0, 2 * math.pi)
    ln = RNG.uniform(0.18, 0.55)
    w = RNG.uniform(0.003, 0.006)
    bend = RNG.normal(0, 0.15)
    tone = RNG.random()
    base = len(rv)
    seg = 6
    for s in range(seg + 1):
        t = s / seg
        a2 = ang + bend * (t - 0.5)
        px = x0 + math.cos(a2) * ln * (t - 0.5)
        py = y0 + math.sin(a2) * ln * (t - 0.5)
        pz = 0.004 + 0.012 * math.sin(math.pi * t) * RNG.random() + RNG.uniform(0, 0.006)
        nx_, ny_ = -math.sin(a2) * w, math.cos(a2) * w
        rv += [(px - nx_, py - ny_, pz), (px + nx_, py + ny_, pz)]
        rt += [tone, tone]
    for s in range(seg):
        rf.append((base + 2 * s, base + 2 * s + 2, base + 2 * s + 3, base + 2 * s + 1))
mesh_obj("Rushes", rv, rf, attrs={"tone": rt}, mat=M_RUSH)

# ---------------------------------------------------------------- the sparth, leaning on the back wall


def build_sparth(name):
    parts = []
    HAFT = 1.72
    # ash haft with a slight swell toward the grip and a little bend
    pts = [(0.004 * math.sin(t * math.pi), 0.0, t * HAFT) for t in np.linspace(0, 1, 30)]
    rad = [0.0155 + 0.003 * math.sin(math.pi * min(1, t * 1.6)) - 0.002 * t for t in np.linspace(0, 1, 30)]
    parts.append(tube_along(name + "Haft", pts, rad, nseg=16, mat=M_ASH))
    # iron butt ferrule
    parts.append(tube_along(name + "Ferrule", [(0, 0, -0.005), (0, 0, 0.06)], [0.018, 0.0175], nseg=16, mat=M_IRON))
    # leather grip wrap below the head
    parts.append(tube_along(name + "Grip", [(0.0035, 0, 1.18), (0.0025, 0, 1.36)], [0.0185, 0.018], nseg=16,
                            mat=M_LEATHER2))
    # head: socket, two langets down the haft, the crescent blade
    HZ = 1.655
    parts.append(tube_along(name + "Socket", [(0.001, 0, HZ - 0.07), (0.001, 0, HZ + 0.06)], [0.021, 0.0205],
                            nseg=20, mat=M_IRON))
    for side in (-1, 1):
        lg = box(name + "Langet%d" % side, (0.016, 0.004, 0.30), (0.001, side * 0.0175, HZ - 0.22), M_IRON, bevel=0.0012)
        parts.append(lg)
        for k in range(3):
            parts.append(box(name + "Nail%d%d" % (side, k), (0.005, 0.004, 0.005),
                             (0.001, side * 0.0198, HZ - 0.12 - k * 0.09), M_IRON, bevel=0.0015))
    # blade outline in the x-z plane (x forward from the haft axis, z up), crescent edge with a long beard
    outline = []
    # back edge: from the socket top, out along the upper horn
    ctrl_top = [(0.015, 0.05), (0.05, 0.052), (0.09, 0.068), (0.122, 0.096)]
    # cutting edge: a deep crescent from the upper horn to the beard tip (quadratic Bezier)
    edge = []
    P0, P1, P2 = np.array([0.15, 0.125]), np.array([0.275, -0.03]), np.array([0.118, -0.192])
    for t in np.linspace(0, 1, 40):
        edge.append(tuple((1 - t) ** 2 * P0 + 2 * t * (1 - t) * P1 + t * t * P2))
    # inner curve of the beard back to the socket bottom (concave)
    ctrl_bot = [(0.10, -0.162), (0.077, -0.112), (0.057, -0.074), (0.036, -0.054), (0.015, -0.05)]
    outline = ctrl_top + edge + ctrl_bot
    o = np.array(outline)
    # resample evenly
    seg = np.hypot(*np.diff(o, axis=0).T)
    acc = np.concatenate([[0], np.cumsum(seg)])
    samp = np.linspace(0, acc[-1], 140)
    ox = np.interp(samp, acc, o[:, 0])
    oz = np.interp(samp, acc, o[:, 1])
    is_edge = np.zeros(140)
    e0, e1 = acc[len(ctrl_top)], acc[len(ctrl_top) + len(edge) - 1]
    is_edge[(samp >= e0 - 0.005) & (samp <= e1 + 0.005)] = 1
    centre = np.array([0.08, -0.01])
    K = 14
    verts, uvs, polish = [], [], []
    for side in (1, -1):
        for k in range(K):
            f = 1 - k / K  # 1 = outline, small = near centre
            px = centre[0] + (ox - centre[0]) * f
            pz = centre[1] + (oz - centre[1]) * f
            # thickness: thin at the cutting edge, full at the neck and back
            neck = np.clip(1 - (px - 0.018) / 0.06, 0, 1)
            edge_d = (1 - f) * 0.19
            ramp_ = np.clip(edge_d / 0.05, 0, 1)
            ramp_ = ramp_ * ramp_ * (3 - 2 * ramp_)
            half = np.where(is_edge > 0, 0.0004 + ramp_ * 0.0024, 0.0028)
            half = half + 0.0035 * neck
            for j in range(140):
                verts.append((px[j], side * half[j], pz[j] + HZ))
                uvs.append((px[j], pz[j]))
                polish.append(float(is_edge[j] * np.clip(1.25 - edge_d / 0.028, 0, 1)))
    # centre point for each side
    for side in (1, -1):
        verts.append((centre[0], side * 0.0035, centre[1] + HZ))
        uvs.append(tuple(centre))
        polish.append(0.0)
    faces = []
    for si in range(2):
        b0 = si * K * 140
        for k in range(K - 1):
            for j in range(140):
                j2 = (j + 1) % 140
                a_, b_, c_, d_ = b0 + k * 140 + j, b0 + k * 140 + j2, b0 + (k + 1) * 140 + j2, b0 + (k + 1) * 140 + j
                faces.append((a_, b_, c_, d_) if si == 0 else (d_, c_, b_, a_))
        cidx = 2 * K * 140 + si
        for j in range(140):
            j2 = (j + 1) % 140
            a_, b_ = b0 + (K - 1) * 140 + j, b0 + (K - 1) * 140 + j2
            faces.append((a_, b_, cidx) if si == 0 else (b_, a_, cidx))
    # close the outline between the two sides
    for j in range(140):
        j2 = (j + 1) % 140
        faces.append((j2, j, K * 140 + j, K * 140 + j2))
    blade = mesh_obj(name + "Blade", verts, faces, uvs=uvs, attrs={"edge": polish}, mat=M_BLADE)
    parts.append(blade)
    return parts


sp_parts = build_sparth("Sparth")
# lean: foot on the floor out from the wall, the head resting against the limewash
foot = Vector((-1.40, 0.50, 0.0))
top = Vector((-1.33, ROOM_Y1 - 0.045, 1.70))
axis = (top - foot).normalized()
rot = Vector((0, 0, 1)).rotation_difference(axis).to_matrix().to_4x4()
# blade faces west (toward the window), so its crescent is seen in profile from both cameras
spin = Matrix.Rotation(math.radians(180 + 22), 4, "Z")
for ob in sp_parts:
    ob.matrix_world = Matrix.Translation(foot) @ rot @ spin @ ob.matrix_world

# ---------------------------------------------------------------- set dressing: chest, brat, belt knife, whetstone
CH = Matrix.Translation((1.05, 0.60, 0)) @ Matrix.Rotation(math.radians(-4), 4, "Z")
chest = []
chest.append(box("ChestBody", (0.92, 0.46, 0.44), (0, 0, 0.26), M_OAK_X, bevel=0.012))
chest.append(box("ChestLid", (0.95, 0.49, 0.05), (0, 0, 0.505), M_OAK_X, bevel=0.012))
for k, x in enumerate((-0.32, 0.0, 0.32)):
    chest.append(box("Strap%d" % k, (0.045, 0.50, 0.012), (x, 0, 0.534), M_IRON, bevel=0.003))
    chest.append(box("StrapF%d" % k, (0.045, 0.012, 0.47), (x, -0.236, 0.29), M_IRON, bevel=0.003))
for k, x in enumerate((-0.43, 0.43)):
    chest.append(box("Foot%d" % k, (0.06, 0.48, 0.04), (x, 0, 0.02), M_OAK, bevel=0.006))
chest.append(box("Hasp", (0.05, 0.016, 0.09), (0, -0.25, 0.46), M_IRON, bevel=0.004))
for ob in chest:
    ob.matrix_world = CH @ ob.matrix_world

# woad-blue brat (mantle) thrown over the chest's west end, hanging down its front, fringe at the hem
bw, bh = 0.78, 1.25
nu_, nv_ = 70, 110
rngB = np.random.default_rng(33)
fb = [smooth_noise(nu_, 1.2, rngB) for _ in range(3)]
bv, buv = [], []
for i in range(nv_):
    v = i / (nv_ - 1) * bh  # 0 at the back edge, across the lid, then down the front
    for j in range(nu_):
        u = j / (nu_ - 1)
        x = -0.48 + u * bw * (1 + 0.15 * (v / bh))
        lid = 0.49
        if v < lid:
            y = 0.24 - v
            z = 0.535 + 0.012 * fb[0][j] * math.sin(v * 9) + 0.01
            # bunched toward the west end
            z += 0.03 * max(0, 1 - u * 2.2) * (0.5 + 0.5 * math.sin(v * 13 + fb[1][j] * 2))
        else:
            d = v - lid
            ang = min(1, d / 0.04)
            y = -0.245 - 0.02 * ang - 0.015 * d
            z = 0.535 - d
            y -= 0.03 * fb[0][j] * min(1, d / 0.2) + 0.018 * math.sin(u * 40 + fb[2][j]) * min(1, d / 0.3)
            z = max(z, 0.004 + 0.002 * j % 3)
            if z <= 0.01:  # pools on the rushes
                y -= (lid + 0.535 - v) * -0.0 + (v - lid - 0.53) * 0.8
        # outside the chest footprint the cloth falls off the end
        if x < -0.465:
            over = -0.465 - x
            x = -0.465 - over * 0.25
            z -= over * 2.2
            z = max(z, 0.006)
        bv.append((x, y, z))
        buv.append((u * bw, v))
brat = mesh_obj("Brat", bv, grid_faces(nv_, nu_), uvs=buv, mat=M_BRAT)
sol = brat.modifiers.new("sol", "SOLIDIFY")
sol.thickness = 0.006
brat.matrix_world = CH @ brat.matrix_world
# fringe along the lid's back edge row would be hidden; put it along the free side edge (u=0 column)
fr_v, fr_f = [], []
for i in range(0, nv_, 1):
    p = Vector(bv[i * nu_])
    for k in range(2):
        base = len(fr_v)
        off = Vector((-0.004 - 0.003 * k, 0.0035 * k, 0))
        q0 = p + off
        q1 = p + off + Vector((-0.006, 0.002 * RNG.normal(), -0.055 - 0.02 * RNG.random()))
        fr_v += [q0 + Vector((0, -0.0015, 0)), q0 + Vector((0, 0.0015, 0)),
                 q1 + Vector((0, 0.0015, 0)), q1 + Vector((0, -0.0015, 0))]
        fr_f.append((base, base + 1, base + 2, base + 3))
fringe = mesh_obj("BratFringe", fr_v, fr_f, mat=M_BRAT)
fringe.matrix_world = CH @ fringe.matrix_world

# skean (long knife) in its sheath and a whetstone on the lid, east end
sk = []
sk.append(box("Sheath", (0.30, 0.045, 0.018), (0.22, 0.02, 0.56), M_LEATHER2, bevel=0.008, rot=math.radians(12)))
sk.append(tube_along("SkeanGrip", [(0.42, 0.06, 0.565), (0.53, 0.083, 0.565)], [0.013, 0.012], nseg=12, mat=M_OAK))
sk.append(box("SkeanGuard", (0.012, 0.06, 0.02), (0.41, 0.058, 0.565), M_IRON, bevel=0.003, rot=math.radians(12)))
sk.append(tube_along("Whetstone", [(0.18, -0.12, 0.56), (0.30, -0.15, 0.565)], [0.017, 0.014], nseg=10, mat=M_STONE))
for ob in sk:
    ob.matrix_world = CH @ ob.matrix_world

# a wooden pail by the stand's foot and a coil of hemp rope by the wall
pail = tube_along("Pail", [(0, 0, 0.0), (0, 0, 0.30)], [0.15, 0.175], nseg=32, mat=M_OAK, cap=True)
pail.location = (-1.25, -0.35, 0)
for z in (0.06, 0.24):
    hoop = tube_along("Hoop%.2f" % z, [(0, 0, z - 0.012), (0, 0, z + 0.012)], [0.152 + z * 0.083 + 0.004] * 2,
                      nseg=32, mat=M_IRON, cap=False)
    hoop.location = (-1.25, -0.35, 0)
water = mesh_obj("PailWater", [(math.cos(a) * 0.168, math.sin(a) * 0.168, 0.26) for a in np.linspace(0, 6.28, 32, endpoint=False)],
                 [list(range(32))], mat=mat_simple("Water", (0.01, 0.012, 0.012), 0.05, 0.5))
water.location = (-1.25, -0.35, 0)
rope_pts = []
for k in range(220):
    a = k * 0.32
    r = 0.12 + 0.04 * (k % 37) / 37
    rope_pts.append((-1.30 + math.cos(a) * r, 0.62 + math.sin(a) * r * 0.9, 0.02 + k * 0.0004))
mesh = tube_along("Rope", rope_pts, [0.012] * len(rope_pts), nseg=8, mat=mat_cloth("Hemp", (0.30, 0.25, 0.16), weave_cm=1.0))

# peg rail on the back wall (east of the stand) with a madder-brown wool brat and a leather satchel hung on it
box("PegRail", (1.3, 0.05, 0.08), (1.35, ROOM_Y1 - 0.04, 1.72), M_OAK_X, bevel=0.01)
for k, x in enumerate((0.85, 1.25, 1.65)):
    pg = tube_along("Peg%d" % k, [(x, ROOM_Y1 - 0.06, 1.72), (x, ROOM_Y1 - 0.17, 1.74)], [0.012, 0.011], nseg=10,
                    mat=M_OAK)
M_BRAT2 = mat_cloth("BratUndyed", (0.085, 0.072, 0.06), var=0.15, weave_cm=5.0, fuzz=0.6, stain=(0.08, 0.05, 0.04))
rngH = np.random.default_rng(44)
fh = [smooth_noise(48, 1.0, rngH) for _ in range(2)]
hv2, huv2 = [], []
nvh, nuh = 60, 48
for i in range(nvh):
    t = i / (nvh - 1)
    z = 1.75 - t * 1.05
    for j in range(nuh):
        u = j / (nuh - 1)
        # a folded mantle hung by its middle: narrow at the peg, spreading and folding below
        w = 0.05 + 0.30 * t ** 0.6
        x = 0.85 + (u - 0.5) * 2 * w
        y = ROOM_Y1 - 0.16 + 0.12 * t ** 0.5 - 0.03 * math.cos((u - 0.5) * 3) * t
        y -= (0.025 + 0.04 * t) * (fh[0][j] + 0.5 * math.sin(u * 22 + fh[1][j] * 2)) * min(1, t * 3)
        y = min(y, ROOM_Y1 - 0.03)
        hv2.append((x, y, z + 0.015 * fh[1][j] * t))
        huv2.append((u * 0.7, t * 1.05))
hb = mesh_obj("HungBrat", hv2, grid_faces(nvh, nuh), uvs=huv2, mat=M_BRAT2)
hb.modifiers.new("sol", "SOLIDIFY").thickness = 0.008
sat = box("Satchel", (0.26, 0.08, 0.30), (1.65, ROOM_Y1 - 0.12, 1.42), M_LEATHER, bevel=0.03)
strap = tube_along("SatchelStrap", [(1.53, ROOM_Y1 - 0.12, 1.55), (1.60, ROOM_Y1 - 0.16, 1.71), (1.65, ROOM_Y1 - 0.16, 1.745),
                                    (1.70, ROOM_Y1 - 0.16, 1.71), (1.77, ROOM_Y1 - 0.12, 1.55)], [0.006] * 5, nseg=6,
                   mat=M_LEATHER)
# a three-legged stool with a pot of grease and a rag (for the mail)
box("StoolTop", (0.32, 0.32, 0.045), (0.62, -0.55, 0.42), M_OAK, bevel=0.012)
for k in range(3):
    a = k * 2 * math.pi / 3 + 0.4
    tube_along("StoolLeg%d" % k, [(0.62 + math.cos(a) * 0.2, -0.55 + math.sin(a) * 0.2, 0.0),
                                  (0.62 + math.cos(a) * 0.09, -0.55 + math.sin(a) * 0.09, 0.41)], [0.018, 0.016],
               nseg=8, mat=M_OAK)
tube_along("GreasePot", [(0.58, -0.52, 0.443), (0.58, -0.52, 0.52)], [0.055, 0.05], nseg=20,
           mat=mat_simple("Earthenware", (0.16, 0.09, 0.05), 0.55, 0.4))
# a stack of turf sods by the hearth (east edge of frame)
for k in range(26):
    i, j, lv = k % 3, (k // 3) % 3, k // 9
    box("Turf%d" % k, (0.24, 0.11, 0.07), (2.45 + i * 0.25 + RNG.normal(0, 0.01), -0.05 + j * 0.12, 0.04 + lv * 0.072),
        mat_earth("Turf") if k == 0 else bpy.data.materials["Turf"], bevel=0.015, rot=RNG.normal(0, 0.06))

# ---------------------------------------------------------------- light
world = bpy.data.worlds.new("World")
sc.world = world
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.004, 0.006, 0.011, 1)
bg.inputs["Strength"].default_value = 1.0

# dusk sky beyond the slit: a large cool area light just outside, aimed into the room
sky = bpy.data.lights.new("SlitSky", "AREA")
sky.shape = "RECTANGLE"
sky.size, sky.size_y = 0.9, 1.6
sky.energy = 260.0
sky.color = (0.55, 0.68, 0.95)
o = bpy.data.objects.new("SlitSky", sky)
sc.collection.objects.link(o)
o.location = (ROOM_X0 - D - 0.8, -0.12, 1.85)
o.rotation_euler = (0, math.radians(-90 + 12), 0)  # faces +x, tipped slightly down
o.visible_camera = False

# a rushlight in an iron nip on an oak block on the back wall, between the sparth and the stand
box("RushBlock", (0.10, 0.06, 0.16), (-0.92, ROOM_Y1 - 0.03, 1.38), M_OAK, bevel=0.01)
tube_along("RushNip", [(-0.92, ROOM_Y1 - 0.06, 1.42), (-0.92, ROOM_Y1 - 0.14, 1.45), (-0.92, ROOM_Y1 - 0.15, 1.50)],
           [0.004, 0.004, 0.003], nseg=6, mat=M_IRON)
# the peeled rush dipped in tallow, held at a slant, burning at its upper end
r0, r1 = Vector((-0.97, ROOM_Y1 - 0.15, 1.44)), Vector((-0.86, ROOM_Y1 - 0.155, 1.56))
tube_along("Rush", [r0, r1], [0.0028, 0.0024], nseg=6, mat=mat_simple("Tallow", (0.45, 0.40, 0.28), 0.5, 0.4))
fl_m, nt, b, out = node_mat("RushFlame")
nt.nodes.remove(b)
em = N(nt, "ShaderNodeEmission")
em.inputs["Color"].default_value = (1.0, 0.55, 0.2, 1)
em.inputs["Strength"].default_value = 9.0
L(nt, em.outputs[0], out.inputs["Surface"])
flame_pts = [r1 + Vector((0.004 * t, 0, 0.032 * t)) for t in np.linspace(0, 1, 8)]
tube_along("Flame", flame_pts, [0.0035 * math.sin(math.pi * min(1, 0.15 + t)) ** 0.8 + 0.0005 for t in np.linspace(0, 1, 8)],
           nseg=10, mat=fl_m)
li = bpy.data.lights.new("RushLight", "POINT")
li.energy = 6.0
li.shadow_soft_size = 0.01
li.color = (1.0, 0.5, 0.2)
lo_ = bpy.data.objects.new("RushLight", li)
sc.collection.objects.link(lo_)
lo_.location = r1 + Vector((0.002, -0.01, 0.02))

# what you see through the slit: dusk sky over the sea, a dim cool glow (the light's visible source)
skyp = mesh_obj("SlitView", [(xo - 0.6, -1.0, 0.6), (xo - 0.6, 0.8, 0.6), (xo - 0.6, 0.8, 2.6), (xo - 0.6, -1.0, 2.6)],
                [(0, 3, 2, 1)], smooth=False)
ms, nt, b, out = node_mat("SlitView")
nt.nodes.remove(b)
em = N(nt, "ShaderNodeEmission")
em.inputs["Strength"].default_value = 2.2
gz = N(nt, "ShaderNodeNewGeometry")
sz_ = N(nt, "ShaderNodeSeparateXYZ")
L(nt, gz.outputs["Position"], sz_.inputs[0])
gr = ramp(nt, sz_.outputs[2], [(0.0, (0.30, 0.34, 0.40)), (0.5, (0.42, 0.50, 0.64)), (1.0, (0.30, 0.38, 0.55))])
L(nt, gr.outputs[0], em.inputs["Color"])
L(nt, em.outputs[0], out.inputs["Surface"])
skyp.data.materials.append(ms)
skyp.visible_shadow = False
skyp.visible_diffuse = False

# hearth fire just out of frame (east): warm, low, broad; a second, smaller ember glow on the floor
for nm, loc, en, size, col in (("Hearth", (2.55, -1.25, 0.55), 55.0, 0.45, (1.0, 0.42, 0.14)),
                               ("Embers", (2.45, -1.0, 0.12), 18.0, 0.35, (1.0, 0.28, 0.08))):
    li = bpy.data.lights.new(nm, "POINT")
    li.energy = en
    li.shadow_soft_size = size
    li.color = col
    ob = bpy.data.objects.new(nm, li)
    sc.collection.objects.link(ob)
    ob.location = loc
# soft cool bounce from the limewash so the shadows stay navy, not black
fill = bpy.data.lights.new("Bounce", "AREA")
fill.size = 3.0
fill.energy = 6.0
fill.color = (0.55, 0.62, 0.8)
fo = bpy.data.objects.new("Bounce", fill)
sc.collection.objects.link(fo)
fo.location = (0.2, -2.4, 2.9)
fo.rotation_euler = (math.radians(35), 0, 0)
fo.visible_camera = False
fo.visible_glossy = False

# dust in the air: makes the window shaft read
vol = box("Dust", (ROOM_X1 - ROOM_X0 - 0.05, ROOM_Y1 - ROOM_Y0 - 0.05, 3.3), ((ROOM_X0 + ROOM_X1) / 2, (ROOM_Y0 + ROOM_Y1) / 2, 1.68), None)
mv, nt, b, out = node_mat("Dust")
nt.nodes.remove(b)
tr = N(nt, "ShaderNodeBsdfTransparent")
L(nt, tr.outputs[0], out.inputs["Surface"])
pv = N(nt, "ShaderNodeVolumePrincipled")
pv.inputs["Density"].default_value = 0.014
pv.inputs["Anisotropy"].default_value = 0.55
pv.inputs["Color"].default_value = (0.8, 0.82, 0.85, 1)
L(nt, pv.outputs[0], out.inputs["Volume"])
vol.data.materials.append(mv)
vol.visible_shadow = False

# ---------------------------------------------------------------- camera and render
cam_d = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cam_d)
sc.collection.objects.link(cam)
sc.camera = cam
cam_d.sensor_width = 36
if CAM == "sparth":
    cam.location = (-1.18, -0.05, 1.62)
    target = Vector((-1.38, 0.82, 1.60))
    cam_d.lens = 45
    cam_d.dof.use_dof = True
    cam_d.dof.focus_distance = (Vector((-1.45, 0.80, 1.70)) - cam.location).length
    cam_d.dof.aperture_fstop = 4.0
elif CAM == "detail":
    cam.location = (0.62, -0.78, 1.66)
    target = Vector((-0.30, 0.22, 1.60))
    cam_d.lens = 50
    cam_d.dof.use_dof = True
    cam_d.dof.focus_distance = (Vector((0.0, -0.02, 1.66)) - cam.location).length
    cam_d.dof.aperture_fstop = 2.8
else:
    cam.location = (2.05, -3.05, 1.28)
    target = Vector((-0.22, 0.1, 1.02))
    cam_d.lens = 34
    cam_d.dof.use_dof = True
    cam_d.dof.focus_distance = (Vector((0, 0, 1.1)) - cam.location).length
    cam_d.dof.aperture_fstop = 5.6
d = target - cam.location
cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()

sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = SAMPLES
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 6
sc.cycles.diffuse_bounces = 3
sc.cycles.glossy_bounces = 3
sc.cycles.transmission_bounces = 2
sc.cycles.volume_bounces = 0
sc.cycles.volume_step_rate = 4.0
sc.cycles.sample_clamp_indirect = 6.0
sc.render.resolution_x = 1600
sc.render.resolution_y = 900
sc.render.resolution_percentage = RES
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = float(os.environ.get("EXPOSURE", {"sparth": "0.6", "detail": "0.5"}.get(CAM, "0.0")))
sc.render.image_settings.file_format = "PNG"
sc.render.filepath = OUT
if os.environ.get("SAVE_BLEND"):
    bpy.ops.wm.save_as_mainfile(filepath=os.environ["SAVE_BLEND"])
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
