"""The Wrack Mother's nest: the flooded vault at the foot of the dead lighthouse, seen from the mural stair.

Standalone concept art (Act 1 boss ground, interior). Builds everything procedurally with bpy, bmesh and numpy:
no external assets, no caches, no exec, no pickle.

Run:  python 01_the_nest_in_the_flooded_vault.py -- out.png [samples] [scale%]
Env:  NORENDER=1 builds only (prints counts), SAVE=path.blend saves the scene.
"""
import math
import os
import sys
import time

import bpy  # noqa: I001  (bpy must load before bmesh)
import bmesh
import numpy as np
from mathutils import Matrix, Vector

T0 = time.time()
ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGV[0] if ARGV else "/tmp/nest.png"
SAMPLES = int(ARGV[1]) if len(ARGV) > 1 else 48
SCALE = int(ARGV[2]) if len(ARGV) > 2 else 100


def log(*a):
    print(f"[{time.time() - T0:6.1f}s]", *a, flush=True)


# ----------------------------------------------------------------------------------------------------------------
# Layout (metres, Z up). Tower centre at the origin. The breach faces -Y (the sea), the mural stair door faces +Y.
R_IN = 7.0          # chamber radius (a wider base than Hook Head: the sea has eaten out the lowest vault)
R_OUT = 10.5        # outer face of the tower wall (walls 3.5 m thick, Hook Head has up to 4 m)
SPRING = 5.0        # where the vault springs from the wall
APEX = 9.6          # vault crown
WATER = 0.25        # flood level at this tide
CAM_POS = Vector((1.0, 6.35, 2.75))
CAM_LOOK = Vector((-1.3, -6.0, 1.3))
NEST = (3.5, -1.4)    # the hoard mound
WIN_AZ = math.radians(62)   # slit window azimuth (from +Y toward +X)
WIN_Z = (3.0, 4.9)
LBANK = (-4.4, 0.0)   # the bank under the moulted hull
LENS = 20.0

RNG = np.random.default_rng(1021)

# ----------------------------------------------------------------------------------------------------------------
# Scene reset
bpy.ops.wm.read_factory_settings(use_empty=True)
SC = bpy.context.scene
COL = SC.collection


# ----------------------------------------------------------------------------------------------------------------
# Noise (numpy value noise, fbm)
def _hash(ix, iy, iz, seed):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF).astype(np.float64) / float(0xFFFFFF)


def vnoise(x, y, z=None, seed=0):
    if z is None:
        z = np.zeros_like(x)
    xi, yi, zi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64), np.floor(z).astype(np.int64)
    xf, yf, zf = x - xi, y - yi, z - zi
    u, v, w = xf * xf * (3 - 2 * xf), yf * yf * (3 - 2 * yf), zf * zf * (3 - 2 * zf)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                wt = (u if dx else 1 - u) * (v if dy else 1 - v) * (w if dz else 1 - w)
                out = out + wt * _hash(xi + dx, yi + dy, zi + dz, seed)
    return out * 2 - 1


def fbm(x, y, z=None, seed=0, octaves=4, lac=2.0, gain=0.5):
    amp, f, tot, norm = 1.0, 1.0, 0.0, 0.0
    for o in range(octaves):
        tot = tot + amp * vnoise(x * f, y * f, None if z is None else z * f, seed + o * 31)
        norm += amp
        amp *= gain
        f *= lac
    return tot / norm


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ----------------------------------------------------------------------------------------------------------------
# Mesh helpers
def make_mesh(name, verts, faces, attrs=None, smooth_shade=True, mat=None, parent_col=None):
    verts = np.asarray(verts, dtype=np.float32)
    faces = np.asarray(faces, dtype=np.int32)
    me = bpy.data.meshes.new(name)
    nv, nf = len(verts), len(faces)
    k = faces.shape[1]
    me.vertices.add(nv)
    me.vertices.foreach_set("co", verts.ravel())
    me.loops.add(nf * k)
    me.loops.foreach_set("vertex_index", faces.ravel())
    me.polygons.add(nf)
    me.polygons.foreach_set("loop_start", np.arange(0, nf * k, k, dtype=np.int32))
    me.update(calc_edges=True)
    me.validate()
    if smooth_shade:
        me.shade_smooth()
    for an, (dom, arr) in (attrs or {}).items():
        arr = np.asarray(arr, dtype=np.float32)
        if arr.ndim == 1:
            a = me.attributes.new(an, "FLOAT", dom)
            a.data.foreach_set("value", arr)
        else:
            a = me.attributes.new(an, "FLOAT_COLOR", dom)
            if arr.shape[1] == 3:
                arr = np.concatenate([arr, np.ones((len(arr), 1), np.float32)], 1)
            a.data.foreach_set("color", arr.ravel())
    ob = bpy.data.objects.new(name, me)
    (parent_col or COL).objects.link(ob)
    if mat:
        me.materials.append(mat)
    return ob


def grid_faces(nu, nv, wrap_u=False):
    """Quads for a (nu x nv) vertex grid indexed i*nv + j."""
    iu = np.arange(nu if wrap_u else nu - 1)
    jv = np.arange(nv - 1)
    I, J = np.meshgrid(iu, jv, indexing="ij")
    I2 = (I + 1) % nu
    a = I * nv + J
    b = I2 * nv + J
    c = I2 * nv + J + 1
    d = I * nv + J + 1
    return np.stack([a, b, c, d], -1).reshape(-1, 4)


class Batch:
    """Collects many small meshes into one object (fast, no per-object overhead)."""

    def __init__(self):
        self.v, self.f, self.c, self.n = [], [], [], 0

    def add(self, verts, faces, col=None, mat=None):
        verts = np.asarray(verts, np.float32)
        if mat is not None:
            verts = verts @ np.asarray(mat, np.float32)[:3, :3].T + np.asarray(mat, np.float32)[:3, 3]
        self.v.append(verts)
        self.f.append(np.asarray(faces, np.int32) + self.n)
        c = np.ones((len(verts), 4), np.float32)
        if col is not None:
            c[:, :len(col)] = col
        self.c.append(c)
        self.n += len(verts)

    def build(self, name, mat, extra_attr=None):
        if not self.v:
            return None
        V = np.concatenate(self.v)
        tris = [f for f in self.f if f.shape[1] == 3]
        quads = [f for f in self.f if f.shape[1] == 4]
        attrs = {"tint": ("POINT", np.concatenate(self.c))}
        ob = None
        if quads and not tris:
            ob = make_mesh(name, V, np.concatenate(quads), attrs, mat=mat)
        else:
            F = []
            for f in self.f:
                if f.shape[1] == 4:
                    F.append(np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]]))
                else:
                    F.append(f)
            ob = make_mesh(name, V, np.concatenate(F), attrs, mat=mat)
        return ob


def ico(sub=2):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    v = np.array([x.co[:] for x in bm.verts], np.float32)
    f = np.array([[x.index for x in p.verts] for p in bm.faces], np.int32)
    bm.free()
    return v, f


ICO1 = ico(1)
ICO2 = ico(2)
ICO3 = ico(3)


def lathe(profile, seg=24):
    """profile: list of (r, z). Returns verts, quads (open ends capped by degenerate fans)."""
    p = np.asarray(profile, np.float32)
    a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    V = np.zeros((seg, len(p), 3), np.float32)
    V[..., 0] = np.cos(a)[:, None] * p[None, :, 0]
    V[..., 1] = np.sin(a)[:, None] * p[None, :, 0]
    V[..., 2] = p[None, :, 1]
    return V.reshape(-1, 3), grid_faces(seg, len(p), wrap_u=True)


def rbox(sx, sy, sz, round_=0.25, chip=0.06, seed=0):
    """A rounded, chipped block: an icosphere pushed out toward a box (superellipse), then dented."""
    v, f = ICO3
    e = round_
    v = np.sign(v) * np.abs(v) ** e
    v /= np.abs(v).max(1, keepdims=True) ** 0.0 + 1e-9
    v = v * np.array([sx / 2, sy / 2, sz / 2]) / np.abs(v).max(0)
    d = fbm(v[:, 0] * 3 + seed, v[:, 1] * 3, v[:, 2] * 3, seed=seed, octaves=3)
    n = v / (np.linalg.norm(v, axis=1, keepdims=True) + 1e-9)
    v = v - n * (np.clip(d, 0, 1) * chip * min(sx, sy, sz) * 2)[:, None]
    return v.astype(np.float32), f


def box(sx, sy, sz):
    v = np.array([[x, y, z] for x in (-sx / 2, sx / 2) for y in (-sy / 2, sy / 2) for z in (-sz / 2, sz / 2)],
                 np.float32)
    f = np.array([[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], np.int32)
    return v, f


def tube(points, radii, seg=8):
    """Sweep a circle along a polyline."""
    P = np.asarray(points, np.float32)
    R = np.broadcast_to(np.asarray(radii, np.float32), (len(P),))
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True) + 1e-9
    ref = np.array([0, 0, 1], np.float32)
    V = []
    prevN = None
    for i in range(len(P)):
        t = T[i]
        if prevN is None:
            n = np.cross(t, ref)
            if np.linalg.norm(n) < 1e-3:
                n = np.cross(t, np.array([1, 0, 0], np.float32))
        else:
            n = prevN - np.dot(prevN, t) * t
        n /= np.linalg.norm(n) + 1e-9
        prevN = n
        b = np.cross(t, n)
        a = np.linspace(0, 2 * math.pi, seg, endpoint=False)
        ring = P[i] + R[i] * (np.cos(a)[:, None] * n + np.sin(a)[:, None] * b)
        V.append(ring)
    V = np.stack(V, 1).reshape(-1, 3)   # index = s*len(P) + i
    return V, grid_faces(seg, len(P), wrap_u=True)


def M4(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    from mathutils import Euler
    return np.array(Matrix.LocRotScale(Vector(loc), Euler(rot), Vector(scale)))


def rock_shape(seed, flat=0.6, rough=0.25, sub=2):
    v, f = (ICO1, ICO2, ICO3)[sub - 1]
    v = v.copy()
    r = np.random.default_rng(seed)
    # convex-ish lump: random planes cut (clamp) + noise
    for _ in range(5):
        n = r.normal(size=3)
        n /= np.linalg.norm(n)
        d = r.uniform(0.55, 0.85)
        proj = v @ n
        over = proj > d
        v[over] -= np.outer(proj[over] - d, n)
    v *= 1 + rough * fbm(v[:, 0] * 2.1 + seed, v[:, 1] * 2.1, v[:, 2] * 2.1, seed=seed, octaves=3)[:, None]
    v[:, 2] *= flat
    return v, f


# ----------------------------------------------------------------------------------------------------------------
# Materials
def node_mat(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    return m, nt, out


def N(nt, typ, **kw):
    n = nt.nodes.new(typ)
    for k, v in kw.items():
        if k in n.inputs:
            n.inputs[k].default_value = v
        else:
            setattr(n, k, v)
    return n


def L(nt, a, b):
    nt.links.new(a, b)


def attr(nt, name, kind="FLOAT"):
    a = N(nt, "ShaderNodeAttribute", attribute_name=name)
    return a.outputs["Fac"] if kind == "FLOAT" else a.outputs["Color"]


def mix_rgb(nt, fac, c1, c2, blend="MIX"):
    m = N(nt, "ShaderNodeMix", data_type="RGBA", blend_type=blend)
    for s, v in ((m.inputs[0], fac), (m.inputs[6], c1), (m.inputs[7], c2)):
        if isinstance(v, (int, float, tuple, list)):
            s.default_value = v if not isinstance(v, (tuple, list)) else (*v[:3], 1.0) if len(v) == 3 else v
        else:
            L(nt, v, s)
    return m.outputs[2]


def math_node(nt, op, a, b=0.0, clamp=False):
    m = N(nt, "ShaderNodeMath", operation=op, use_clamp=clamp)
    for s, v in ((m.inputs[0], a), (m.inputs[1], b)):
        if isinstance(v, (int, float)):
            s.default_value = v
        else:
            L(nt, v, s)
    return m.outputs[0]


def maprange(nt, x, a, b, c=0.0, d=1.0):
    m = N(nt, "ShaderNodeMapRange")
    L(nt, x, m.inputs["Value"])
    m.inputs["From Min"].default_value = a
    m.inputs["From Max"].default_value = b
    m.inputs["To Min"].default_value = c
    m.inputs["To Max"].default_value = d
    return m.outputs[0]


def noise(nt, scale, detail=4.0, rough=0.55, vec=None, w=None):
    n = N(nt, "ShaderNodeTexNoise", noise_dimensions="3D" if w is None else "4D")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    n.inputs["Roughness"].default_value = rough
    if vec is not None:
        L(nt, vec, n.inputs["Vector"])
    return n


def bsdf(nt, base, rough=0.8, spec=0.3, normal=None, metallic=0.0):
    b = N(nt, "ShaderNodeBsdfPrincipled")
    if isinstance(base, (tuple, list)):
        b.inputs["Base Color"].default_value = (*base[:3], 1)
    else:
        L(nt, base, b.inputs["Base Color"])
    if isinstance(rough, (int, float)):
        b.inputs["Roughness"].default_value = rough
    else:
        L(nt, rough, b.inputs["Roughness"])
    b.inputs["Specular IOR Level"].default_value = spec
    b.inputs["Metallic"].default_value = metallic
    if normal is not None:
        L(nt, normal, b.inputs["Normal"])
    return b


def bump(nt, height, strength=0.4, dist=0.02, normal=None):
    b = N(nt, "ShaderNodeBump", Strength=strength, Distance=dist)
    L(nt, height, b.inputs["Height"])
    if normal is not None:
        L(nt, normal, b.inputs["Normal"])
    return b.outputs["Normal"]


def wet_layer(nt, base_col, rough, wet_fac):
    """Darken and gloss by a wet factor socket."""
    col = mix_rgb(nt, wet_fac, base_col, (0, 0, 0), "MULTIPLY")
    col = mix_rgb(nt, math_node(nt, "MULTIPLY", wet_fac, 0.45), base_col, col)
    r = math_node(nt, "SUBTRACT", rough, math_node(nt, "MULTIPLY", wet_fac, 0.32), clamp=True)
    return col, r


def mat_masonry(name, plaster=False):
    """Limestone rubble. Uses mesh attributes: scol (stone colour), joint (0..1 mortar), wet (0..1),
    bio (shore growth band, 0..1), plaster (0..1 remnant skim on the vault)."""
    m, nt, out = node_mat(name)
    tc = N(nt, "ShaderNodeTexCoord").outputs["Object"]
    scol = attr(nt, "scol", "COLOR")
    joint = attr(nt, "joint")
    wet = attr(nt, "wet")
    bio = attr(nt, "bio")
    n1 = noise(nt, 7.0, 6, 0.6, tc)
    n2 = noise(nt, 40.0, 4, 0.6, tc)
    # stone surface: mottling and pits
    stone = mix_rgb(nt, maprange(nt, n1.outputs["Fac"], 0.35, 0.7, 0.85, 1.12), scol, (1, 1, 1), "MULTIPLY")
    stone = mix_rgb(nt, math_node(nt, "MULTIPLY", maprange(nt, n2.outputs["Fac"], 0.55, 0.75), 0.4),
                    stone, (0.16, 0.15, 0.13))
    mortar = (0.2, 0.195, 0.18)
    col = mix_rgb(nt, joint, stone, mortar)
    # salt bloom above the wet line, green-black algae slime and barnacle crust below
    algae = noise(nt, 3.0, 5, 0.7, tc)
    slime_col = mix_rgb(nt, algae.outputs["Fac"], (0.035, 0.05, 0.03), (0.09, 0.10, 0.05))
    barn = N(nt, "ShaderNodeTexVoronoi", feature="F1")
    barn.inputs["Scale"].default_value = 90.0
    L(nt, tc, barn.inputs["Vector"])
    barn_mask = math_node(nt, "LESS_THAN", barn.outputs["Distance"], 0.32)
    barn_col = mix_rgb(nt, barn_mask, slime_col, (0.55, 0.53, 0.47))
    band = maprange(nt, bio, 0.15, 0.9)
    col = mix_rgb(nt, band, col, barn_col)
    # mussel clumps at the very bottom (blue-black)
    mus = noise(nt, 5.0, 3, 0.5, tc)
    mus_mask = math_node(nt, "MULTIPLY", maprange(nt, mus.outputs["Fac"], 0.5, 0.62),
                         maprange(nt, bio, 0.85, 1.0))
    col = mix_rgb(nt, mus_mask, col, (0.03, 0.035, 0.05))
    if plaster:
        pl = attr(nt, "plaster")
        # wicker-centring impressions: crossed weave in the plaster skim
        wv1 = N(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="X")
        wv1.inputs["Scale"].default_value = 9.0
        wv1.inputs["Distortion"].default_value = 2.0
        L(nt, tc, wv1.inputs["Vector"])
        wv2 = N(nt, "ShaderNodeTexWave", wave_type="BANDS", bands_direction="Y")
        wv2.inputs["Scale"].default_value = 3.0
        wv2.inputs["Distortion"].default_value = 3.0
        L(nt, tc, wv2.inputs["Vector"])
        weave = math_node(nt, "MULTIPLY", wv1.outputs["Fac"], wv2.outputs["Fac"])
        pcol = mix_rgb(nt, maprange(nt, n1.outputs["Fac"], 0.3, 0.7), (0.42, 0.40, 0.36), (0.56, 0.54, 0.49))
        pcol = mix_rgb(nt, math_node(nt, "MULTIPLY", weave, 0.25), pcol, (0.25, 0.24, 0.22))
        col = mix_rgb(nt, pl, col, pcol)
    rough = math_node(nt, "ADD", 0.86, math_node(nt, "MULTIPLY", n2.outputs["Fac"], 0.1))
    col, rough = wet_layer(nt, col, rough, wet)
    h = math_node(nt, "ADD", math_node(nt, "MULTIPLY", n2.outputs["Fac"], 0.6),
                  math_node(nt, "MULTIPLY", barn_mask, math_node(nt, "MULTIPLY", band, 0.8)))
    b = bsdf(nt, col, rough, 0.35, bump(nt, h, 0.35, 0.01))
    L(nt, b.outputs[0], out.inputs[0])
    return m


def mat_tinted(name, rough=0.8, spec=0.3, bump_scale=30.0, bump_str=0.25, metal=0.0, wet_from_z=False, gain=1.0):
    """Generic material: base colour from the 'tint' attribute with noise variation."""
    m, nt, out = node_mat(name)
    tc = N(nt, "ShaderNodeTexCoord").outputs["Object"]
    tint = attr(nt, "tint", "COLOR")
    n1 = noise(nt, bump_scale / 6, 5, 0.6, tc)
    n2 = noise(nt, bump_scale, 4, 0.6, tc)
    col = mix_rgb(nt, maprange(nt, n1.outputs["Fac"], 0.3, 0.7, 0.75, 1.15), tint, (1, 1, 1), "MULTIPLY")
    col = mix_rgb(nt, 1.0, col, (gain, gain, gain), "MULTIPLY")
    r = math_node(nt, "ADD", rough, math_node(nt, "MULTIPLY", n2.outputs["Fac"], 0.12))
    if wet_from_z:
        geo = N(nt, "ShaderNodeNewGeometry")
        sep = N(nt, "ShaderNodeSeparateXYZ")
        L(nt, geo.outputs["Position"], sep.inputs[0])
        wet = maprange(nt, sep.outputs["Z"], WATER + 0.9, WATER + 0.05)
        col, r = wet_layer(nt, col, r, wet)
    b = bsdf(nt, col, r, spec, bump(nt, n2.outputs["Fac"], bump_str, 0.01), metal)
    L(nt, b.outputs[0], out.inputs[0])
    return m


def mat_floor():
    m, nt, out = node_mat("floor")
    tc = N(nt, "ShaderNodeTexCoord").outputs["Object"]
    geo = N(nt, "ShaderNodeNewGeometry")
    sep = N(nt, "ShaderNodeSeparateXYZ")
    L(nt, geo.outputs["Position"], sep.inputs[0])
    z = sep.outputs["Z"]
    n1 = noise(nt, 0.6, 4, 0.6, tc)
    n2 = noise(nt, 9.0, 5, 0.6, tc)
    n3 = noise(nt, 70.0, 3, 0.6, tc)
    sand = mix_rgb(nt, n1.outputs["Fac"], (0.33, 0.30, 0.25), (0.42, 0.39, 0.33))
    shingle = mix_rgb(nt, n3.outputs["Fac"], (0.16, 0.16, 0.16), (0.36, 0.35, 0.33))
    col = mix_rgb(nt, maprange(nt, n2.outputs["Fac"], 0.45, 0.6), sand, shingle)
    silt = mix_rgb(nt, n1.outputs["Fac"], (0.15, 0.15, 0.12), (0.24, 0.23, 0.19))
    col = mix_rgb(nt, maprange(nt, z, WATER + 0.02, WATER - 0.25), col, silt)
    # dark rotten-wrack litter band along the waterline
    band = math_node(nt, "MULTIPLY", maprange(nt, z, WATER - 0.02, WATER + 0.12),
                     maprange(nt, z, WATER + 0.35, WATER + 0.15))
    col = mix_rgb(nt, math_node(nt, "MULTIPLY", band, maprange(nt, n2.outputs["Fac"], 0.4, 0.6)), col,
                  (0.09, 0.07, 0.04))
    wet = maprange(nt, z, WATER + 0.7, WATER + 0.02)
    col, r = wet_layer(nt, col, math_node(nt, "ADD", 0.9, 0.0), wet)
    b = bsdf(nt, col, r, 0.3, bump(nt, math_node(nt, "ADD", n3.outputs["Fac"],
                                                  math_node(nt, "MULTIPLY", n2.outputs["Fac"], 2.0)), 0.3, 0.01))
    L(nt, b.outputs[0], out.inputs[0])
    return m


def mat_water():
    m, nt, out = node_mat("water")
    tc = N(nt, "ShaderNodeTexCoord").outputs["Object"]
    n1 = noise(nt, 0.7, 4, 0.55, tc)
    n2 = noise(nt, 6.0, 3, 0.5, tc)
    h = math_node(nt, "ADD", n1.outputs["Fac"], math_node(nt, "MULTIPLY", n2.outputs["Fac"], 0.25))
    g = N(nt, "ShaderNodeBsdfGlass")
    g.inputs["IOR"].default_value = 1.333
    g.inputs["Roughness"].default_value = 0.02
    g.inputs["Color"].default_value = (0.9, 0.95, 0.93, 1)
    L(nt, bump(nt, h, 0.014, 0.05), g.inputs["Normal"])
    # floating scum and foam streaks: a diffuse layer masked by noise
    sc = noise(nt, 2.2, 6, 0.65, tc)
    # foam lines: stretched noise, so the scum lies in long streaks pushed in through the breach
    mp = N(nt, "ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.5, 0.5, 1.0)
    L(nt, tc, mp.inputs["Vector"])
    L(nt, mp.outputs[0], sc.inputs["Vector"])
    mask = math_node(nt, "MULTIPLY", maprange(nt, sc.outputs["Fac"], 0.62, 0.8), 0.3)
    dif = bsdf(nt, (0.42, 0.43, 0.41), 0.7, 0.3)
    mx = N(nt, "ShaderNodeMixShader")
    L(nt, mask, mx.inputs[0])
    L(nt, g.outputs[0], mx.inputs[1])
    L(nt, dif.outputs[0], mx.inputs[2])
    L(nt, mx.outputs[0], out.inputs["Surface"])
    vol = N(nt, "ShaderNodeVolumeAbsorption")
    vol.inputs["Color"].default_value = (0.22, 0.30, 0.22, 1)
    vol.inputs["Density"].default_value = 3.5
    L(nt, vol.outputs[0], out.inputs["Volume"])
    return m


def mat_net():
    m, nt, out = node_mat("net")
    tc = N(nt, "ShaderNodeTexCoord").outputs["UV"]
    br = N(nt, "ShaderNodeTexBrick")
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Mortar Size"].default_value = 0.12
    br.offset = 0.0
    br.inputs["Brick Width"].default_value = 0.11
    br.inputs["Row Height"].default_value = 0.11
    L(nt, tc, br.inputs["Vector"])
    strand = maprange(nt, br.outputs["Fac"], 0.5, 0.95)  # mortar = strand
    d = bsdf(nt, (0.12, 0.10, 0.07), 0.8, 0.2)
    tr = N(nt, "ShaderNodeBsdfTransparent")
    mx = N(nt, "ShaderNodeMixShader")
    L(nt, strand, mx.inputs[0])
    L(nt, tr.outputs[0], mx.inputs[1])
    L(nt, d.outputs[0], mx.inputs[2])
    L(nt, mx.outputs[0], out.inputs[0])
    return m


def mat_emit(name, col, strength):
    m, nt, out = node_mat(name)
    e = N(nt, "ShaderNodeEmission", Strength=strength)
    e.inputs["Color"].default_value = (*col, 1)
    L(nt, e.outputs[0], out.inputs[0])
    return m


def mat_banner():
    m, nt, out = node_mat("banner")
    uv = N(nt, "ShaderNodeTexCoord").outputs["UV"]
    sep = N(nt, "ShaderNodeSeparateXYZ")
    L(nt, uv, sep.inputs[0])
    # faded, sea-darkened indigo field
    n1 = noise(nt, 6.0, 5, 0.6, uv)
    field = mix_rgb(nt, n1.outputs["Fac"], (0.014, 0.016, 0.03), (0.03, 0.032, 0.05))
    # device (invented for Dorcha's admiralty): a bone-white round tower with its beacon basket, over three waves.
    # Only upright and wavy-horizontal shapes, so it cannot read as any real national flag.
    X, Y = sep.outputs["X"], sep.outputs["Y"]
    dx = math_node(nt, "ABSOLUTE", math_node(nt, "SUBTRACT", X, 0.4))

    def band(lo, hi, v):
        return math_node(nt, "MULTIPLY", math_node(nt, "GREATER_THAN", v, lo), math_node(nt, "LESS_THAN", v, hi))

    tower = math_node(nt, "MULTIPLY", math_node(nt, "LESS_THAN", dx, 0.06), band(0.34, 0.62, Y))
    basket = math_node(nt, "MULTIPLY", math_node(nt, "LESS_THAN", dx, 0.085), band(0.24, 0.3, Y))
    dev = math_node(nt, "MAXIMUM", tower, basket)
    for k in range(3):
        wy = math_node(nt, "ADD", Y, math_node(nt, "MULTIPLY", math_node(nt, "SINE",
                                                                    math_node(nt, "MULTIPLY", X, 40.0)), 0.015))
        wave = math_node(nt, "MULTIPLY", band(0.66 + k * 0.07, 0.69 + k * 0.07, wy),
                         math_node(nt, "LESS_THAN", dx, 0.22))
        dev = math_node(nt, "MAXIMUM", dev, wave)
    col = mix_rgb(nt, math_node(nt, "MULTIPLY", dev, 0.8), field, (0.24, 0.22, 0.18))
    # sea stain and mould
    st = noise(nt, 3.0, 6, 0.7, uv)
    col = mix_rgb(nt, maprange(nt, st.outputs["Fac"], 0.5, 0.7, 0, 0.7), col, (0.07, 0.07, 0.04))
    # ragged holes
    holes = noise(nt, 4.5, 6, 0.7, uv)
    hm = math_node(nt, "GREATER_THAN",
                   math_node(nt, "ADD", holes.outputs["Fac"], math_node(nt, "MULTIPLY", sep.outputs["X"], 0.25)),
                   0.78)
    b = bsdf(nt, col, 0.85, 0.2)
    tr = N(nt, "ShaderNodeBsdfTransparent")
    mx = N(nt, "ShaderNodeMixShader")
    L(nt, hm, mx.inputs[0])
    L(nt, b.outputs[0], mx.inputs[1])
    L(nt, tr.outputs[0], mx.inputs[2])
    L(nt, mx.outputs[0], out.inputs[0])
    return m


M_WALL = mat_masonry("wall")
M_VAULT = mat_masonry("vault", plaster=True)
M_FLOOR = mat_floor()
M_WATER = mat_water()
M_STONE = mat_tinted("stones", 0.9, 0.12, 25, 0.35, wet_from_z=True)
M_WOOD = mat_tinted("wood", 0.88, 0.08, 18, 0.45, wet_from_z=True, gain=0.5)  # wet old oak is dark (albedo ~0.1)
M_BONE = mat_tinted("bone", 0.7, 0.2, 40, 0.2, wet_from_z=True, gain=0.8)
M_IRON = mat_tinted("iron", 0.8, 0.35, 45, 0.5, wet_from_z=True)
M_BRONZE = mat_tinted("bronze", 0.55, 0.5, 30, 0.35, wet_from_z=True)
M_WEED = mat_tinted("weed", 0.75, 0.08, 20, 0.15)
M_ROPE = mat_tinted("rope", 0.9, 0.08, 80, 0.5, wet_from_z=True, gain=0.7)
M_CHITIN = mat_tinted("chitin", 0.5, 0.3, 35, 0.4)
M_GOLD = mat_tinted("gold", 0.42, 0.5, 60, 0.3, metal=1.0)
M_NET = mat_net()
M_BANNER = mat_banner()
M_EYE = mat_emit("eye", (0.71, 1.0, 0.23), 18.0)
log("materials")

# ----------------------------------------------------------------------------------------------------------------
# Masonry pattern (random coursed limestone rubble)


def course_table(total_h, seed, hmin=0.13, hmax=0.5):
    r = np.random.default_rng(seed)
    hs = []
    z = 0.0
    while z < total_h + 1:
        h = r.uniform(hmin, hmax)
        if r.random() < 0.15:
            h *= 0.55          # pinning courses of thin slabs
        hs.append(h)
        z += h
    return np.concatenate([[0], np.cumsum(hs)])


def stone_pattern(s, t, seed, length_scale=1.0, circ=None):
    """s: along-course coordinate (m), t: across-course (m). Returns stone id, joint mask (0..1), pillow height,
    per-stone random in [0,1)."""
    r = np.random.default_rng(seed)
    wav = 0.09 * vnoise(s * 0.45, np.zeros_like(s), seed=seed) + 0.03 * vnoise(s * 2.1, np.zeros_like(s), seed=seed + 1)
    tz = t + wav
    edges = course_table(float(tz.max() - min(tz.min(), 0)) + 1, seed)
    off = min(tz.min(), 0) - 0.5
    ci = np.clip(np.searchsorted(edges, tz - off) - 1, 0, len(edges) - 2)
    c_lo, c_hi = edges[ci] + off, edges[ci + 1] + off
    ch = c_hi - c_lo
    v = (tz - c_lo)
    # stones along each course
    nC = len(edges)
    starts = r.uniform(0, 1, nC)
    lens = np.full(nC, 0.55)
    # per-course different typical stone length
    lens = r.uniform(0.3, 0.95, nC) * length_scale
    sl = s / lens[ci] + starts[ci] * 7.3
    k = np.floor(sl)
    # irregular lengths: jitter stone boundaries with a hash
    j1 = _hash(k.astype(np.int64), ci.astype(np.int64), np.zeros_like(ci, dtype=np.int64), seed) * 0.8 - 0.4
    j2 = _hash((k + 1).astype(np.int64), ci.astype(np.int64), np.zeros_like(ci, dtype=np.int64), seed) * 0.8 - 0.4
    fl = sl - k
    lo, hi = j1, 1 + j2
    below = fl < lo
    above = fl > hi
    k = k - below + above
    j1 = np.where(below | above, _hash(k.astype(np.int64), ci.astype(np.int64),
                                       np.zeros_like(ci, dtype=np.int64), seed) * 0.8 - 0.4, j1)
    j2 = np.where(below | above, _hash((k + 1).astype(np.int64), ci.astype(np.int64),
                                       np.zeros_like(ci, dtype=np.int64), seed) * 0.8 - 0.4, j2)
    fl = sl - k
    slen = (1 + j2 - j1) * lens[ci]
    u = (fl - j1) * lens[ci]
    if circ is not None:
        pass
    d = np.minimum(np.minimum(u, slen - u), np.minimum(v, ch - v))
    sid = (ci * 100003 + k.astype(np.int64) * 7 + 3).astype(np.int64)
    rnd = _hash(sid, np.zeros_like(sid), np.ones_like(sid), seed)
    jw = 0.012 + 0.012 * rnd
    joint = 1 - smooth(jw * 0.6, jw * 1.6, d)
    # pillowed face with a tilt per stone and chipped edges
    tilt = (rnd - 0.5) * 0.03 * ((u / np.maximum(slen, 1e-3)) - 0.5)
    pill = (0.02 + 0.04 * rnd) * smooth(0.0, 0.07 + 0.05 * rnd, d) + tilt
    pill += 0.012 * vnoise(s * 9, t * 9, seed=seed + 5) * smooth(0, 0.05, d)
    pill -= 0.03 * joint
    return sid, joint, pill, rnd


def stone_colours(rnd, s, t, seed):
    # grey limestone with blue-grey, warm buff and rusty-ochre stones, plus big patchy variation
    base = np.stack([0.20 + 0.10 * rnd, 0.20 + 0.095 * rnd, 0.195 + 0.09 * rnd], 1)
    r2 = _hash((rnd * 1e6).astype(np.int64), np.zeros(len(rnd), np.int64), np.ones(len(rnd), np.int64), seed + 1)
    warm = r2 < 0.12
    base[warm] *= np.array([1.08, 1.0, 0.86])
    blue = (r2 > 0.18) & (r2 < 0.36)
    base[blue] *= np.array([0.88, 0.95, 1.08])
    rust = (r2 > 0.36) & (r2 < 0.42)
    base[rust] *= np.array([1.1, 0.95, 0.80])
    dark = r2 > 0.9
    base[dark] *= 0.8
    patch = 1 + 0.3 * fbm(s * 0.25, t * 0.25, seed=seed + 9, octaves=3)
    # soot and damp grime gathering upward and in streaks
    patch *= 1 - 0.25 * smooth(-0.2, 0.6, fbm(s * 1.5, t * 0.15, seed=seed + 19, octaves=3))
    return base * patch[:, None]


# ----------------------------------------------------------------------------------------------------------------
# Openings: the breach (seaward, -Y) and the vault hole.
BREACH_AZ = math.pi      # azimuth measured from +Y clockwise toward +X; pi = -Y


def az_to_xy(az, r):
    return r * np.sin(az), r * np.cos(az)


def breach_halfwidth(z, scale=1.0, seed=3):
    """Arc half-width (m) of the breach at height z on the inner face."""
    w = 3.3 - 0.36 * np.clip(z, -1, 7)
    w = w + 0.45 * vnoise(z * 1.7, np.full_like(z, 2.0), seed=seed) + 0.2 * vnoise(z * 5, np.full_like(z, 4.0),
                                                                                   seed=seed)
    top = 5.6
    w = np.where(z > top, -1, w)
    w = np.where(z > top - 0.9, w * np.sqrt(np.clip((top - z) / 0.9, 0, 1)), w)
    return w * scale


def build_wall():
    du = 0.025
    circ = 2 * math.pi * R_IN
    nu = int(circ / du)
    zs = np.arange(-1.0, SPRING + 0.02, du)
    nv = len(zs)
    az = np.linspace(0, 2 * math.pi, nu, endpoint=False)
    A, Z = np.meshgrid(az, zs, indexing="ij")
    A, Z = A.ravel(), Z.ravel()
    s = A * R_IN
    sid, joint, pill, rnd = stone_pattern(s, Z + 1.0, seed=11)
    # batter: the wall leans in very slightly as it rises; plus large-scale unevenness of rubble walling
    r = R_IN - pill - 0.05 * fbm(s * 0.4, Z * 0.4, seed=4, octaves=3)
    x, y = r * np.sin(A), r * np.cos(A)
    V = np.stack([x, y, Z], 1)
    col = stone_colours(rnd, s, Z, 12)
    # remove stones inside the breach outline (break along joints)
    s_c = BREACH_AZ * R_IN
    ds = s - s_c
    # stone centre approximated per stone by mean position
    uniq, inv = np.unique(sid, return_inverse=True)
    sc_mean = np.bincount(inv, ds) / np.bincount(inv)
    zc_mean = np.bincount(inv, Z) / np.bincount(inv)
    hw = breach_halfwidth(zc_mean)
    dead_stone = np.abs(sc_mean) < hw
    # a deep-splayed slit window high in the landward wall (light onto the hoard)
    s_w = (WIN_AZ - BREACH_AZ) * R_IN
    dead_stone |= (np.abs(sc_mean - s_w) < 0.42) & (zc_mean > WIN_Z[0]) & (zc_mean < WIN_Z[1])
    dead_v = dead_stone[inv]
    F = grid_faces(nu, nv, wrap_u=True)
    keep = ~(dead_v[F].any(1))
    F = F[keep]
    wet = smooth(WATER + 1.9, WATER + 0.1, Z) * (0.6 + 0.4 * smooth(0, 1, -fbm(s * 0.6, Z * 2, seed=7)))
    bio = smooth(WATER + 1.5, WATER - 0.1, Z + 0.25 * fbm(s * 0.8, Z, seed=8, octaves=3))
    # salt tide-mark streaks just above the high-water line
    tide = np.exp(-((Z - (WATER + 1.55)) / 0.05) ** 2) * 0.7
    col = col * (1 + 0.4 * tide[:, None])
    ob = make_mesh("wall_inner", V, F, {"scol": ("POINT", col), "joint": ("POINT", joint), "wet": ("POINT", wet),
                                        "bio": ("POINT", bio)}, mat=M_WALL)
    return ob


def build_vault():
    du = 0.03
    # pointed dome: profile from (R_IN, SPRING) to (0, APEX), as an arc of a circle centred off-axis (pointed)
    nt_ = 120
    t = np.linspace(0, 1, nt_)
    ang = t * (math.pi / 2)
    pr = R_IN * np.cos(ang) ** 1.05
    pz = SPRING + (APEX - SPRING) * np.sin(ang) ** 0.85
    # arc length along the profile
    seg = np.hypot(np.diff(pr), np.diff(pz))
    sl = np.concatenate([[0], np.cumsum(seg)])
    circ = 2 * math.pi * R_IN
    nu = int(circ / du)
    az = np.linspace(0, 2 * math.pi, nu, endpoint=False)
    A, Ti = np.meshgrid(az, np.arange(nt_), indexing="ij")
    A, Ti = A.ravel(), Ti.ravel()
    rr, zz, ss = pr[Ti], pz[Ti], sl[Ti]
    s_along = A * np.maximum(rr, 0.4)       # stones get shorter toward the crown
    sid, joint, pill, rnd = stone_pattern(A * R_IN * (0.6 + 0.4 * rr / R_IN), ss, seed=21, length_scale=0.9)
    n = np.stack([np.sin(A) * np.cos(ang[Ti]), np.cos(A) * np.cos(ang[Ti]), np.sin(ang[Ti])], 1)
    base = np.stack([rr * np.sin(A), rr * np.cos(A), zz], 1)
    sag = 0.06 * fbm(base[:, 0] * 0.5, base[:, 1] * 0.5, base[:, 2] * 0.5, seed=22, octaves=3)
    V = base - n * (pill + sag)[:, None]
    col = stone_colours(rnd, s_along, ss, 23) * 0.92
    # plaster remnants with wicker-centring impressions, in big patches, mostly toward the crown
    pl = smooth(0.05, 0.25, fbm(base[:, 0] * 0.35, base[:, 1] * 0.35, base[:, 2] * 0.35, seed=24, octaves=4)
                + 0.15 * (zz - SPRING) / (APEX - SPRING))
    V = V - n * (pl * 0.02)[:, None]
    # the hole torn through the vault (into the chamber above): offset toward the breach-left
    hc = np.array([-1.6, -1.6])
    dh = np.hypot(base[:, 0] - hc[0], base[:, 1] - hc[1])
    hole_r = 1.15 + 0.3 * vnoise(np.arctan2(base[:, 1] - hc[1], base[:, 0] - hc[0]) * 1.6, np.zeros(len(dh)),
                                  seed=25)
    uniq, inv = np.unique(sid, return_inverse=True)
    dmean = np.bincount(inv, dh) / np.bincount(inv)
    rmean = np.bincount(inv, hole_r) / np.bincount(inv)
    dead_v = (dmean < rmean)[inv]
    F = grid_faces(nu, nt_, wrap_u=True)
    F = F[~(dead_v[F].any(1))]
    # damp: water stains running down from the hole
    wet = 0.25 * smooth(2.5, 0.8, dh) + 0.1
    bio = np.zeros(len(V))
    ob = make_mesh("vault", V, F, {"scol": ("POINT", col), "joint": ("POINT", joint * (1 - pl)),
                                   "wet": ("POINT", wet), "bio": ("POINT", bio), "plaster": ("POINT", pl)},
                   mat=M_VAULT)
    return ob, hc


def floor_height(x, y):
    r = np.hypot(x, y)
    h = -0.75 + 0.12 * fbm(x * 0.4, y * 0.4, seed=31, octaves=4)
    # her bed: a churned hollow in the middle of the pool where the great hull rests at high water
    h -= 0.6 * np.exp(-(np.hypot((x + 0.2) / 1.4, (y + 1.6)) / 2.6) ** 2)
    # the left bank, where the old moulted hull lies against the wall
    dl = np.hypot((x - LBANK[0]) / 1.9, (y - LBANK[1]) / 4.2)
    h += 1.35 * np.exp(-dl ** 2.4)
    # the hoard mound on the right
    dn = np.hypot((x - NEST[0]) / 1.15, (y - NEST[1]))
    h += 1.55 * np.exp(-(dn / 2.5) ** 2.2)
    # a shingle bar the sea pushes in through the breach and curls round to the hoard
    bar = np.exp(-((x - 2.9 + 0.12 * (y + 6)) / 0.9) ** 2) * smooth(-11, -5.5, y) * smooth(-0.5, -3.5, y)
    h += 0.8 * bar
    # rubble slope under the breach (fallen masonry), and outside: gully floor and rock ledges
    outside = smooth(R_IN - 0.3, R_IN + 1.0, r) * (y < 0)
    h = np.where(outside > 0, h * (1 - outside) + outside * (-0.9 + 0.25 * fbm(x * 0.3, y * 0.3, seed=33)), h)
    ledge = smooth(3.6, 6.5, np.abs(x + 0.4 * (y + 11))) * smooth(-9, -12, y)
    h += ledge * (1.2 + 0.5 * fbm(x * 0.5, y * 0.5, seed=34))
    # the floor rises toward the stair door (behind camera) where steps come down to the water
    h += 1.4 * smooth(3.8, 6.8, y) * (r < R_IN + 0.5)
    h += 0.05 * fbm(x * 3, y * 3, seed=35, octaves=3)
    return h


def build_floor():
    step = 0.05
    xs = np.arange(-11.0, 11.0, step)
    ys = np.arange(-26.0, 8.0, step)
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    Hh = floor_height(X, Y)
    # coarser far outside
    V = np.stack([X.ravel(), Y.ravel(), Hh.ravel()], 1)
    F = grid_faces(len(xs), len(ys))
    return make_mesh("floor", V, F, mat=M_FLOOR), (xs, ys, Hh)


FLOOR_GRID = None


def ground_z(x, y):
    xs, ys, Hh = FLOOR_GRID
    fx = np.clip((np.asarray(x) - xs[0]) / (xs[1] - xs[0]), 0, len(xs) - 2.001)
    fy = np.clip((np.asarray(y) - ys[0]) / (ys[1] - ys[0]), 0, len(ys) - 2.001)
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - ix, fy - iy
    return (Hh[ix, iy] * (1 - tx) * (1 - ty) + Hh[ix + 1, iy] * tx * (1 - ty) + Hh[ix, iy + 1] * (1 - tx) * ty
            + Hh[ix + 1, iy + 1] * tx * ty)


def inside_chamber(x, y, margin=0.25):
    return np.hypot(x, y) < R_IN - margin


log("building architecture")
WALL = build_wall()
VAULT, HOLE_C = build_vault()
FLOOR, FLOOR_GRID = build_floor()
log("architecture", len(WALL.data.vertices) + len(VAULT.data.vertices) + len(FLOOR.data.vertices), "verts")

# the upper chamber above the torn vault: a closed dark room (its floor is the vault's back), so the sky cannot pour in
_uc, _uf = lathe([(0.0, APEX + 3.4), (R_IN * 0.9, APEX + 3.4), (R_IN * 0.9, APEX - 1.5)], 32)
_uc[:, 0] += 0.0
upper = make_mesh("upper_chamber", _uc, _uf, mat=M_STONE)
upper.data.attributes.new("tint", "FLOAT_COLOR", "POINT").data.foreach_set(
    "color", np.tile([0.18, 0.18, 0.17, 1.0], len(_uc)).astype(np.float32))

# water: a closed slab so the absorption volume works
wv, wf = box(40, 60, 3.0)
wv[:, 2] += WATER - 1.5
wv[:, 1] -= 12
WATER_OB = make_mesh("water", wv, wf, smooth_shade=False, mat=M_WATER)

# ----------------------------------------------------------------------------------------------------------------
# Breach reveal: the 3.2 m wall section as a rubble core with faced stones at both faces
rev = Batch()
zz = np.arange(-0.8, 5.6, 0.11)
for side in (-1, 1):
    for z in zz:
        hw = float(breach_halfwidth(np.array([z]))[0])
        if hw <= 0.05:
            continue
        for depth in np.arange(0.0, R_OUT - R_IN + 0.01, 0.28):
            rr = R_IN + depth
            grow = 1 + 0.12 * depth          # the breach widens to seaward
            a = BREACH_AZ + side * (hw * grow) / rr + RNG.normal(0, 0.012)
            x, y = az_to_xy(a, rr)
            v, f = rock_shape(int(RNG.integers(1e6)), flat=RNG.uniform(0.45, 0.7), rough=0.3, sub=1)
            sz = RNG.uniform(0.16, 0.3)
            # push stones inward into the wall so the face is ragged, not a smooth surface
            outward = RNG.uniform(0.0, 0.15)
            tang = np.array([math.cos(a), -math.sin(a), 0]) * side
            p = np.array([x, y, z]) + tang * (sz * 0.6 + outward)
            g = 0.30 + RNG.uniform(-0.06, 0.08)
            colr = (g * 1.02, g, g * 0.95)
            if z < WATER + 1.3:
                colr = (g * 0.35, g * 0.38, g * 0.3)
            rev.add(v, f, colr, M4(p, RNG.uniform(0, 6.28, 3), (sz * 1.4, sz, sz)))
# lintel-less top: a ragged arch of stones over the breach
for a in np.linspace(-0.42, 0.42, 30):
    for depth in np.arange(0.0, R_OUT - R_IN, 0.3):
        rr = R_IN + depth
        z = 5.5 + 0.25 * math.cos(a * 2.6) + RNG.normal(0, 0.06)
        x, y = az_to_xy(BREACH_AZ + a * (1 + 0.1 * depth) * 0.95, rr)
        v, f = rock_shape(int(RNG.integers(1e6)), flat=0.5, rough=0.3, sub=1)
        sz = RNG.uniform(0.17, 0.28)
        g = 0.31 + RNG.uniform(-0.06, 0.06)
        rev.add(v, f, (g, g * 0.98, g * 0.93), M4((x, y, z), RNG.uniform(0, 6.28, 3), (sz * 1.5, sz, sz * 0.9)))
rev.build("breach_reveal", M_STONE)
# dark core behind the reveal stones, so no light leaks through gaps
core = []
for side in (-1, 1):
    pts = []
    for z in np.linspace(-1.0, 5.8, 34):
        hw = max(float(breach_halfwidth(np.array([min(z, 5.5)]))[0]), 0.4) + 0.25
        row = []
        for depth in np.linspace(0.05, R_OUT - R_IN, 8):
            rr = R_IN + depth
            a = BREACH_AZ + side * hw * (1 + 0.12 * depth) / rr
            x, y = az_to_xy(a, rr)
            row.append((x, y, z))
        pts.append(row)
    P = np.array(pts, np.float32)  # (nz, nd, 3)
    nz, nd = P.shape[:2]
    core.append(make_mesh(f"breach_core_{side}", P.reshape(-1, 3), grid_faces(nz, nd), mat=M_STONE))
for c in core:
    c.data.attributes.new("tint", "FLOAT_COLOR", "POINT")
    for d in c.data.attributes["tint"].data:
        d.color = (0.12, 0.12, 0.11, 1)
# outer wall face around the breach (seen at the edges of the opening)
nu, nz_ = 160, 60
az = np.linspace(BREACH_AZ - 0.9, BREACH_AZ + 0.9, nu)
zs = np.linspace(-1.0, 7.0, nz_)
A, Z = np.meshgrid(az, zs, indexing="ij")
X, Y = az_to_xy(A, R_OUT + 0.05 * vnoise(A * 30, Z * 3, seed=41))
Vo = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
Fo = grid_faces(nu, nz_)
hw_o = breach_halfwidth(np.minimum(Z.ravel(), 5.5)) * (1 + 0.12 * (R_OUT - R_IN))   # metres along the outer face
dead = (np.abs(A.ravel() - BREACH_AZ) * R_OUT < hw_o + 0.3) & (Z.ravel() < 5.7)
Fo = Fo[~dead[Fo].all(1)]
outer = make_mesh("wall_outer", Vo, Fo, mat=M_STONE)
outer.data.attributes.new("tint", "FLOAT_COLOR", "POINT").data.foreach_set(
    "color", np.tile([0.27, 0.27, 0.25, 1.0], len(Vo)).astype(np.float32))
log("breach")

# ----------------------------------------------------------------------------------------------------------------
# The world outside the breach: rock ledges, the gully, the far shore, the sky
outside = Batch()
for i in range(260):
    y = RNG.uniform(-25, -11)
    x = RNG.normal(0, 5.0)
    if abs(x) < 1.6 + 0.1 * (-y - 11):
        continue
    v, f = rock_shape(int(RNG.integers(1e6)), flat=RNG.uniform(0.3, 0.7), rough=0.45, sub=3)
    s = RNG.uniform(0.5, 2.2) * (1 + (-y - 11) * 0.05)
    z = float(ground_z(x, y)) if y > -25.9 else -0.5
    g = RNG.uniform(0.035, 0.07)
    outside.add(v, f, (g, g * 1.02, g * 1.05), M4((x, y, z + s * 0.1), (0, 0, RNG.uniform(0, 6.3)), (s * 1.3, s, s)))
# basalt columns of the point beyond (stepped tops), left and right of the gully mouth
for side in (-1, 1):
    for i in range(90):
        x = side * RNG.uniform(5, 18)
        y = RNG.uniform(-40, -24)
        h = 1.5 + 6 * smooth(4, 15, abs(x)) + RNG.uniform(-1, 1.2)
        v, f = lathe([(0.0, 0), (0.55, 0), (0.55, h), (0.0, h + RNG.uniform(-0.2, 0.2))], seg=6)
        g = RNG.uniform(0.12, 0.2)
        outside.add(v, f, (g, g * 1.03, g * 1.08), M4((x, y, -1.5), (RNG.normal(0, 0.03), RNG.normal(0, 0.03),
                                                                       RNG.uniform(0, 1)), (1, 1, 1)))
outside.build("outside_rocks", M_STONE)
# far headland across the bay, low against the sky
nu = 200
xs = np.linspace(-300, 300, nu)
hz = 18 + 22 * np.exp(-((xs + 60) / 120) ** 2) + 6 * fbm(xs * 0.02, np.zeros(nu), seed=51, octaves=4)
V = np.concatenate([np.stack([xs, np.full(nu, -420), np.full(nu, -2)], 1),
                    np.stack([xs, np.full(nu, -420), hz], 1)])
F = np.array([[i, i + 1, nu + i + 1, nu + i] for i in range(nu - 1)])
head = make_mesh("headland", V, F, mat=M_STONE)
head.data.attributes.new("tint", "FLOAT_COLOR", "POINT").data.foreach_set(
    "color", np.tile([0.22, 0.25, 0.29, 1.0], len(V)).astype(np.float32))

# ----------------------------------------------------------------------------------------------------------------
# Set dressing. Positions chosen by hand for the story, scattered detail by numpy.
dress = {k: Batch() for k in ("stone", "wood", "bone", "iron", "bronze", "weed", "rope", "chitin", "gold")}


def place(kind, v, f, col, loc, rot=(0, 0, 0), scale=(1, 1, 1)):
    dress[kind].add(v, f, col, M4(loc, rot, scale))


def gz(x, y):
    return float(ground_z(np.array([x]), np.array([y]))[0])


# --- 1. The moulted shell: an old clinker hull she outgrew, lying on its side, broken open. ------------------
def clinker_hull(L=7.6, B=2.3, D=1.05, strakes=11, seed=5):
    r = np.random.default_rng(seed)
    nu, nv = 120, strakes * 6
    u = np.linspace(0, 1, nu)
    v = np.linspace(-1, 1, nv)
    U, Vv = np.meshgrid(u, v, indexing="ij")
    half = np.sin(np.pi * U) ** 0.55
    sheer = 0.35 * (2 * U - 1) ** 4
    x = (U - 0.5) * L
    ang = Vv * (np.pi / 2)
    y = B / 2 * half * np.sin(ang)
    z = -D * half ** 0.6 * np.cos(ang) ** 1.3 + sheer + D
    # clinker laps: sawtooth outward step per strake (on the girth parameter)
    k = (Vv + 1) / 2 * strakes
    frac = k - np.floor(k)
    lap = 0.022 * frac
    nrm_y = np.sin(ang)
    nrm_z = -np.cos(ang)
    y = y + lap * nrm_y
    z = z + lap * nrm_z
    V = np.stack([x, y, z], -1).reshape(-1, 3)
    # plank tone per strake + butt joints
    si = np.floor(k).astype(int).ravel()
    butt = r.uniform(0.15, 0.85, strakes + 2)
    tone = r.uniform(0.75, 1.15, (strakes + 2, 2))
    seg = (U.ravel() > butt[np.clip(si, 0, strakes + 1)]).astype(int)
    t = tone[np.clip(si, 0, strakes + 1), seg]
    lapdark = 1 - 0.55 * smooth(0.85, 1.0, frac.ravel())
    buttdark = 1 - 0.6 * (np.abs(U.ravel() - butt[np.clip(si, 0, strakes + 1)]) < 0.004)
    g = 0.24 * t * lapdark * buttdark
    col = np.stack([g * 0.95, g * 0.93, g * 0.86], 1)
    F = grid_faces(nu, nv)
    return V, F, col, (nu, nv)


hv, hf, hcol, (hnu, hnv) = clinker_hull()
# stove-in hole: drop faces in a ragged patch; break the far end off
hx = hv[:, 0]
hole = (np.hypot((hx - 0.9) / 1.0, (hv[:, 2] - 0.55) / 0.45) < 1 + 0.35 * vnoise(hx * 4, hv[:, 2] * 4, seed=61)) & \
       (hv[:, 1] < 0)
broken_end = hx > 3.3 + 0.35 * vnoise(hv[:, 1] * 3, hv[:, 2] * 3, seed=62)
dead = hole | broken_end
hf = hf[~dead[hf].any(1)]
# barnacle crust low on one side, bleach high
yy = hv[:, 1]
crust = smooth(0.2, 1.0, -yy) * (0.6 + 0.4 * vnoise(hx * 3, hv[:, 2] * 3, seed=63))
hcol = hcol * (1 - 0.5 * crust[:, None]) + crust[:, None] * np.array([0.45, 0.43, 0.38]) * 0.5
HULL_M = M4((LBANK[0] + 0.2, LBANK[1] - 0.3, 0.05), (math.radians(72), math.radians(-6), math.radians(84)), (1, 1, 1))
hull_ob = make_mesh("moulted_hull", hv, hf, {"tint": ("POINT", np.concatenate([hcol, np.ones((len(hv), 1))], 1))},
                    mat=M_WOOD)
hull_ob.matrix_world = Matrix(HULL_M.tolist())
sol = hull_ob.modifiers.new("solid", "SOLIDIFY")
sol.thickness = 0.045
sol.offset = 1
# keel, stem and stern posts, ribs (frames) and thwarts inside, all in hull space
hb = Batch()
kx = np.linspace(-3.8, 3.3, 40)
kz = 0.35 * (2 * ((kx + 3.8) / 7.6) - 1) ** 4 - 0.06
hb.add(*tube(np.stack([kx, np.zeros_like(kx), kz], 1), 0.07, 6), (0.26, 0.22, 0.17))
# stem post curling up at the bow (x=-3.8)
t = np.linspace(0, 1, 20)
stem = np.stack([-3.8 - 0.45 * np.sin(t * 1.6), np.zeros_like(t), 0.3 + t * 1.25], 1)
hb.add(*tube(stem, 0.075 - 0.02 * t, 6), (0.24, 0.20, 0.15))
for fx in np.arange(-3.2, 3.2, 0.42):
    u = (fx + 3.8) / 7.6
    half = math.sin(math.pi * u) ** 0.55
    ang = np.linspace(-np.pi / 2 * 0.98, np.pi / 2 * 0.98, 16)
    py = 2.3 / 2 * half * np.sin(ang) * 0.94
    pz = -1.05 * half ** 0.6 * np.cos(ang) ** 1.3 + 0.35 * (2 * u - 1) ** 4 + 1.05 + 0.06
    keep = np.ones(16, bool)
    if RNG.random() < 0.35:
        keep[: RNG.integers(4, 9)] = False   # some frames broken
    pts = np.stack([np.full(16, fx), py, pz], 1)[keep]
    if len(pts) > 2:
        hb.add(*tube(pts, 0.045, 5), (0.15, 0.12, 0.09))
for fx in (-1.6, 0.0, 1.7):
    v, f = box(0.22, 1.9, 0.06)
    v, f = box(0.2, 1.9, 0.045)
    hb.add(v, f, (0.16, 0.13, 0.10), M4((fx, 0, 0.95), (0, 0, 0)))
hbo = hb.build("hull_frames", M_WOOD)
hbo.matrix_world = Matrix(HULL_M.tolist())

# --- 2. The hoard ---------------------------------------------------------------------------------------------
# casks (staved, hooped)
def cask(seed, h=0.9, r=0.33):
    prof = [(0.0, 0), (r * 0.82, 0), (r * 0.84, 0.02)]
    for t in np.linspace(0.05, 0.95, 12):
        prof.append((r * (0.84 + 0.16 * math.sin(math.pi * t)), t * h))
    prof += [(r * 0.84, h - 0.02), (r * 0.82, h), (0.0, h)]
    v, f = lathe(prof, 28)
    a = np.arctan2(v[:, 1], v[:, 0])
    stave = (np.cos(a * 22) > 0.93)
    return v, f, stave


casks = [((4.9, -0.2), (1.4, 0.3, 0.6), 0.8), ((5.4, -1.4), (0, 0, 1.0), 1.0), ((2.3, 0.6), (1.57, 0.0, 2.0), 0.9),
         ((4.6, 1.3), (1.5, 0.2, -0.4), 0.85), ((-2.6, 2.6), (0.2, 1.4, 0.0), 0.85), ((5.6, -2.6), (0, 0, 0), 1.0),
         ((-1.4, -4.9), (1.4, 0.0, 0.8), 0.95), ((-3.2, -3.4), (0, 0, 0.3), 0.9)]
for (x, y), rot, s in casks:
    v, f, stave = cask(int(RNG.integers(1e6)))
    g = RNG.uniform(0.28, 0.38)
    z = gz(x, y) + (0.3 if abs(rot[0]) > 1 else -0.05) * s
    place("wood", v, f, (g, g * 0.85, g * 0.62), (x, y, z), rot, (s, s, s))
    for hz in (0.12, 0.3, 0.6, 0.78):
        hv_, hf_ = lathe([(0.355 * (0.84 + 0.16 * math.sin(math.pi * hz)) / 0.33 * 0.33, hz * 0.9 - 0.025),
                          (0.36 * (0.84 + 0.16 * math.sin(math.pi * hz)) / 0.33 * 0.33, hz * 0.9),
                          (0.355 * (0.84 + 0.16 * math.sin(math.pi * hz)) / 0.33 * 0.33, hz * 0.9 + 0.025)], 28)
        place("iron", hv_, hf_, (0.20, 0.11, 0.06), (x, y, z), rot, (s, s, s))
# sea chests, one burst open with its coins spilled
for (x, y, rz, op) in ((3.0, -0.9, 0.5, True), (4.3, -2.8, -0.9, False), (4.6, 0.2, 1.2, False)):
    z = gz(x, y)
    v, f = rbox(1.0, 0.55, 0.5, round_=0.12, chip=0.02, seed=int(RNG.integers(1000)))
    place("wood", v, f, (0.24, 0.17, 0.11), (x, y, z + 0.22), (0.05, -0.08, rz))
    for bx in (-0.35, 0.35):
        v, f = box(0.06, 0.57, 0.52)
        place("iron", v, f, (0.17, 0.10, 0.06), (x + bx * math.cos(rz), y + bx * math.sin(rz), z + 0.22),
              (0.05, -0.08, rz))
    lid_rot = (-2.75 if op else 0.0)   # burst open, the lid fallen right back
    v, f = box(1.02, 0.57, 0.08)
    lx, ly = -0.3 * math.sin(rz), 0.3 * math.cos(rz)
    place("wood", v, f, (0.26, 0.18, 0.12),
          (x + (lx if op else 0), y + (ly if op else 0), z + (0.62 if op else 0.5)), (lid_rot, 0, rz))
    if op:
        # coins: a heap in the chest and a fan spilling down the mound
        n = 2600
        rad = np.abs(RNG.normal(0, 0.5, n))
        th = RNG.uniform(-1.2, 0.6, n) + rz + math.pi
        cx, cy = x + rad * np.cos(th) * 1.5, y + rad * np.sin(th) * 1.5
        cz = ground_z(cx, cy) + 0.008
        inchest = rad < 0.15
        cz[inchest] = z + 0.45 + RNG.uniform(0, 0.05, inchest.sum())
        cv, cf = lathe([(0, 0), (0.024, 0), (0.024, 0.005), (0, 0.005)], 8)
        # heaps of coin: the chest brimming, and a slumped pile where the spill came to rest
        fx, fy = x + 0.75 * math.cos(rz + math.pi - 0.3), y + 0.75 * math.sin(rz + math.pi - 0.3)
        for (hx_, hy_, hz_, hr, hh) in ((x, y, z + 0.44, 0.26, 0.09), (fx, fy, gz(fx, fy) - 0.02, 0.42, 0.13)):
            pv, pf = lathe([(0, hh), (hr * 0.35, hh * 0.92), (hr * 0.7, hh * 0.55), (hr, 0.0), (0, 0)], 20)
            pv[:, :2] *= np.array([1.25, 0.9])
            place("gold", pv, pf, (0.42, 0.29, 0.08), (hx_, hy_, hz_), (0, 0, rz))
        for i in range(n):
            if cz[i] < WATER - 0.08:
                continue
            g = RNG.uniform(0.55, 0.85)
            place("gold", cv, cf, (0.62 * g, 0.48 * g, 0.22 * g) if RNG.random() > 0.2 else (0.42, 0.40, 0.38),
                  (cx[i], cy[i], cz[i]), (RNG.normal(0, 0.5), RNG.normal(0, 0.5), 0))
# bronze ship's bell (verdigris) lying on its lip, half sunk
bell = lathe([(0.0, 0.62), (0.08, 0.62), (0.16, 0.58), (0.19, 0.48), (0.21, 0.3), (0.26, 0.12), (0.33, 0.02),
              (0.34, 0.0), (0.30, 0.0), (0.24, 0.1), (0.18, 0.3), (0.15, 0.5), (0.0, 0.55)], 32)
BELL = (2.2, -2.6)
place("bronze", *bell, (0.16, 0.30, 0.25), (BELL[0], BELL[1], gz(*BELL) - 0.02), (1.9, 0.0, 0.7))
v, f = tube([(0, 0, 0.62), (0, 0, 0.7), (0, 0.06, 0.74), (0, 0.12, 0.7), (0, 0.12, 0.62)], 0.022, 6)
place("bronze", v, f, (0.14, 0.26, 0.21), (BELL[0], BELL[1], gz(*BELL) - 0.02), (1.9, 0.0, 0.7))
# bronze gun (a falcon-sized piece) off its carriage
gun_prof = [(0, 0), (0.13, 0), (0.14, 0.05), (0.12, 0.08), (0.135, 0.1), (0.125, 0.12), (0.115, 0.6),
            (0.125, 0.62), (0.105, 0.65), (0.1, 1.2), (0.112, 1.22), (0.112, 1.27), (0.095, 1.3),
            (0.06, 1.3), (0.06, 0.2), (0.0, 0.2)]
gx, gy = 3.7, -3.6
place("bronze", *lathe(gun_prof, 24), (0.18, 0.31, 0.24), (gx, gy, gz(gx, gy) + 0.08), (1.5, 0.15, 2.4))
for wx in (-0.25, 0.25):
    v, f = lathe([(0, -0.04), (0.2, -0.04), (0.2, 0.04), (0, 0.04)], 14)
    place("wood", v, f, (0.2, 0.15, 0.1), (gx + 0.9 + wx, gy + 0.6, gz(gx + 0.9, gy + 0.6) + 0.12),
          (1.4, 0.3, 0.2))
# anchors: a big iron anchor stood against the wall, a grapnel in the shallows
def anchor(size=1.0):
    vs, fs = [], []
    n = 0
    shank = tube([(0, 0, 0), (0, 0, 1.9)], 0.06, 8)
    arms_t = np.linspace(-1, 1, 20)
    arm = tube(np.stack([0.75 * np.sin(arms_t * 1.25), np.zeros(20), 0.25 + 0.45 * (1 - np.cos(arms_t * 1.25))], 1),
               0.055, 8)
    ring = tube([(0.13 * math.cos(a), 0, 2.03 + 0.13 * math.sin(a)) for a in np.linspace(0, 6.28, 14)], 0.025, 6)
    stock = box(1.3, 0.12, 0.12)
    stock = (stock[0] + np.array([0, 0, 1.72]), stock[1])
    flukes = []
    for sx in (-1, 1):
        fv, ff = box(0.22, 0.05, 0.3)
        fv = fv @ np.array(Matrix.Rotation(sx * 0.5, 3, 'Y')).T + np.array([sx * 0.84, 0, 0.62])
        flukes.append((fv, ff))
    for v, f in [shank, arm, ring, stock] + flukes:
        vs.append(v * size)
        fs.append(f + n)
        n += len(v)
    tri = []
    for f in fs:
        tri.append(np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]]))
    return np.concatenate(vs), np.concatenate(tri)


av, af = anchor(1.0)
AX, AY = az_to_xy(math.radians(122), R_IN - 0.55)
place("iron", av, af, (0.24, 0.12, 0.06), (AX, AY, gz(AX, AY) - 0.2), (0.18, -0.22, math.radians(-30)))
av2, af2 = anchor(0.45)
place("iron", av2, af2, (0.2, 0.1, 0.05), (-0.6, -5.6, gz(-0.6, -5.6) - 0.05), (1.5, 0.3, 0.6))
# oars, spars, loose planks
for i in range(16):
    ang = RNG.uniform(0, 6.28)
    rad = RNG.uniform(1.0, 6.0)
    x, y = rad * math.cos(ang), -1.0 + rad * math.sin(ang)
    if not inside_chamber(x, y, 0.4):
        continue
    ln = RNG.uniform(1.2, 3.4)
    if RNG.random() < 0.4:
        v, f = box(ln, 0.07, 0.07)
        v[v[:, 0] > ln / 2 - 0.6, 1] *= 2.4  # oar blade
    else:
        v, f = box(ln, RNG.uniform(0.18, 0.3), 0.04)
    g = RNG.uniform(0.25, 0.45)
    place("wood", v, f, (g, g * 0.86, g * 0.7), (x, y, gz(x, y) + 0.05),
          (RNG.normal(0, 0.12), RNG.normal(0, 0.15), RNG.uniform(0, 6.28)))
# the admiral's banner on a broken spar, draped across the top of the nest
sp0, sp1 = np.array([2.2, -2.0, 0.0]), np.array([4.6, 0.6, 0.0])
sp0[2] = gz(*sp0[:2]) + 0.45
sp1[2] = gz(*sp1[:2]) + 0.9
spv, spf = tube(np.linspace(sp0, sp1, 10), 0.075, 8)
place("wood", spv, spf, (0.27, 0.21, 0.15), (0, 0, 0))
# banner: a sheet hanging from the spar down over the mound, following the ground
nu_, nv_ = 50, 36
u = np.linspace(0, 1, nu_)
w = np.linspace(0, 1, nv_)
U, W = np.meshgrid(u, w, indexing="ij")
P = sp0[None, None] + (sp1 - sp0)[None, None] * (0.12 + 0.62 * U[..., None])
down = np.array([-0.55, 0.8, 0.0])
down /= np.linalg.norm(down)
P = P + down[None, None] * (W[..., None] * 1.9)
gzz = ground_z(P[..., 0].ravel(), P[..., 1].ravel()).reshape(nu_, nv_) + 0.03
hang = P[..., 2] - W * 1.2 + 0.06 * np.sin(U * 19) * W
P[..., 2] = np.maximum(hang, gzz)
P[..., :2] += 0.05 * np.sin(U[..., None] * 23 + W[..., None] * 3)
uv = np.stack([U.ravel(), W.ravel()], 1)
ban = make_mesh("banner", P.reshape(-1, 3), grid_faces(nu_, nv_), mat=M_BANNER)
uvl = ban.data.uv_layers.new(name="UVMap")
loop_v = np.zeros(len(ban.data.loops), np.int32)
ban.data.loops.foreach_get("vertex_index", loop_v)
uvl.data.foreach_set("uv", uv[loop_v].ravel().astype(np.float32))
# fishing net dragged over the nest's right flank
nu_, nv_ = 90, 70
xs = np.linspace(-6.2, -2.4, nu_)
ys = np.linspace(-3.6, 0.6, nv_)
X, Y = np.meshgrid(xs, ys, indexing="ij")
Zn = ground_z(X.ravel(), Y.ravel()).reshape(nu_, nv_) + 0.04 + 0.05 * (1 + np.sin(X * 5) * np.sin(Y * 4))
net = make_mesh("net", np.stack([X.ravel(), Y.ravel(), Zn.ravel()], 1), grid_faces(nu_, nv_), mat=M_NET)
uvl = net.data.uv_layers.new(name="UVMap")
loop_v = np.zeros(len(net.data.loops), np.int32)
net.data.loops.foreach_get("vertex_index", loop_v)
uvn = np.stack([X.ravel() * 0.9, Y.ravel() * 0.9], 1)
uvl.data.foreach_set("uv", uvn[loop_v].ravel().astype(np.float32))
# cork floats on the net edge
for x in np.linspace(-6.1, -2.5, 14):
    y = -3.55 + RNG.normal(0, 0.05)
    v, f = ICO1
    place("wood", v, f, (0.35, 0.28, 0.18), (x, y, gz(x, y) + 0.07), (0, 0, 0), (0.07, 0.07, 0.05))
# coiled ropes
for (x, y, s) in ((-3.1, 2.1, 1.0), (2.6, 1.6, 0.8), (5.0, -3.4, 0.9)):
    t = np.linspace(0, 6 * 2 * math.pi, 300)
    rr = 0.18 + 0.022 * t / (2 * math.pi)
    pts = np.stack([rr * np.cos(t), rr * np.sin(t), 0.03 * np.sin(t * 0.5) + 0.02 * t / 6.28], 1)
    v, f = tube(pts, 0.025, 6)
    place("rope", v, f, (0.32, 0.26, 0.17), (x, y, gz(x, y)), (0, 0, RNG.uniform(0, 6)), (s, s, s))
# --- 3. The fuel hoist: chain down through the vault hole to a turf creel ---------------------------------------
hcx, hcy = HOLE_C
link_v, link_f = tube([(0.05 * math.cos(a), 0, 0.08 * math.sin(a)) for a in np.linspace(0, 6.28, 12)], 0.012, 5)
z = APEX - 0.6
zt = 2.1
i = 0
while z > zt:
    place("iron", link_v, link_f, (0.18, 0.09, 0.05), (hcx + 0.15, hcy + 0.1, z), (0, 0, (i % 2) * 1.57))
    z -= 0.13
    i += 1
v, f = tube([(0.0, 0, 0.1), (0, 0, -0.05), (0.08, 0, -0.15), (0.12, 0, -0.05)], 0.02, 6)
place("iron", v, f, (0.18, 0.09, 0.05), (hcx + 0.15, hcy + 0.1, zt))
# creel (wicker basket) of turf hanging askew
cv, cf = lathe([(0.0, 0.02), (0.14, 0.0), (0.2, 0.08), (0.27, 0.3), (0.33, 0.52), (0.35, 0.56), (0.32, 0.55),
                (0.3, 0.5), (0.24, 0.3), (0.17, 0.1), (0.0, 0.08)], 22)
CREEL = (hcx + 0.15, hcy + 0.1, zt - 0.8)
place("wood", cv, cf, (0.17, 0.13, 0.08), CREEL, (0.2, 0.1, 0))
for k in range(3):
    a_ = k * 2.094
    rim = np.array([0.34 * math.cos(a_), 0.34 * math.sin(a_), 0.56])
    place("rope", *tube([rim, np.array([0, 0, 0.8])], 0.012, 5), (0.25, 0.2, 0.13), CREEL, (0.2, 0.1, 0))
for k in range(14):
    v, f = box(0.12, 0.08, 0.07)
    place("wood", v, f, (0.12, 0.08, 0.05),
          (hcx + 0.15 + RNG.normal(0, 0.08), hcy + 0.1 + RNG.normal(0, 0.08), zt - 0.22 + RNG.uniform(0, 0.1)),
          RNG.uniform(0, 3, 3))
# --- 4. The dead: skulls set in a line on the nest rim (she collects them), bones, a drowned gallowglass ---------
def skull(seed):
    v, f = ICO3
    v = v.copy() * np.array([0.075, 0.095, 0.085])
    for sx in (-1, 1):
        c = np.array([sx * 0.032, 0.075, 0.01])
        d = np.linalg.norm(v - c, axis=1)
        v[d < 0.03] -= (np.array([0, 0.018, 0]) * (1 - d[d < 0.03, None] / 0.03))
    c = np.array([0, 0.09, -0.03])
    d = np.linalg.norm(v - c, axis=1)
    v[d < 0.018] -= np.array([0, 0.012, 0])
    jaw = v[:, 2] < -0.03
    v[jaw, 1] *= 0.8
    return v, f


rim_t = np.linspace(-0.9, 2.6, 19)
for k, t in enumerate(rim_t):
    rx, ry = NEST[0] - 1.6 * math.cos(t), NEST[1] + 1.9 * math.sin(t)
    if not inside_chamber(rx, ry, 0.4):
        continue
    v, f = skull(k)
    g = RNG.uniform(0.5, 0.62)
    face = math.atan2(ry - NEST[1], rx - NEST[0])
    place("bone", v, f, (g, g * 0.95, g * 0.82), (rx, ry, gz(rx, ry) + 0.06), (RNG.normal(0, 0.15), 0,
                                                                              face - math.pi / 2))
# loose bones and ribcages scattered
for k in range(70):
    x, y = RNG.normal(0.0, 3.2), RNG.normal(-1.0, 2.6)
    if not inside_chamber(x, y, 0.3):
        continue
    z = gz(x, y)
    if z < WATER - 0.25:
        continue
    g = RNG.uniform(0.45, 0.6)
    if RNG.random() < 0.15:
        v, f = skull(k + 50)
        place("bone", v, f, (g, g * 0.95, g * 0.8), (x, y, z + 0.05), RNG.uniform(0, 6, 3))
    elif RNG.random() < 0.2:
        for rb in range(7):
            t = np.linspace(-1.2, 1.2, 9)
            pts = np.stack([0.14 * np.sin(t), rb * 0.05 + np.zeros(9), 0.12 * np.cos(t)], 1)
            v, f = tube(pts, 0.008, 4)
            place("bone", v, f, (g, g * 0.95, g * 0.8), (x, y, z + 0.02), (RNG.normal(0, 0.3), 1.4,
                                                                           RNG.uniform(0, 6)))
    else:
        ln = RNG.uniform(0.25, 0.48)
        v, f = tube([(-ln / 2, 0, 0), (-ln / 2 + 0.03, 0, 0), (ln / 2 - 0.03, 0, 0), (ln / 2, 0, 0)],
                    [0.028, 0.017, 0.017, 0.028], 6)
        place("bone", v, f, (g, g * 0.95, g * 0.8), (x, y, z + 0.02), (0, 0, RNG.uniform(0, 6)))
# drowned gallowglass: a bascinet with its mail aventail, a sparth axe in a plank
bx, by = 1.6, -3.7
bz = gz(bx, by)
bas = lathe([(0.0, 0.32), (0.04, 0.31), (0.09, 0.26), (0.12, 0.17), (0.125, 0.06), (0.12, 0.0), (0.11, -0.02),
             (0.0, -0.02)], 24)
place("iron", *bas, (0.25, 0.14, 0.08), (bx, by, bz + 0.05), (1.2, 0.3, 0.5))
mv, mf = lathe([(0.12, 0.0), (0.16, -0.12), (0.22, -0.22), (0.23, -0.24)], 24)
place("iron", mv, mf, (0.18, 0.12, 0.08), (bx, by, bz + 0.05), (1.2, 0.3, 0.5))
haft = tube([(0, 0, 0), (0, 0, 1.6)], 0.022, 6)
place("wood", *haft, (0.25, 0.19, 0.12), (bx + 0.6, by + 0.2, bz + 0.05), (1.35, 0.0, 1.1))
blade_v, blade_f = box(0.32, 0.02, 0.24)
blade_v[blade_v[:, 0] > 0, 2] *= 1.7
place("iron", blade_v, blade_f, (0.23, 0.12, 0.07), (bx + 0.6 - 1.55 * math.sin(1.1) * 0.97,
                                                     by + 0.2 + 1.55 * math.cos(1.1) * 0.2, bz + 0.15),
      (0.1, 0.0, 1.1))
log("hoard")

# --- 5. Shellback crabs: shore crabs wearing wreck hatch-covers, guarding the nest (green eyes) -------------------
eye_b = Batch()


def shellback(x, y, face, s=1.0):
    z = gz(x, y)
    zbody = max(z, WATER - 0.12) + 0.38 * s
    Mloc = M4((x, y, zbody), (0, 0, face), (s, s, s))
    # body
    v, f = ICO2
    cv_ = v * np.array([0.52, 0.44, 0.3])
    cv_[:, 2] = np.where(cv_[:, 2] < 0, cv_[:, 2] * 0.45, cv_[:, 2])          # flat belly, domed back
    cv_[:, 0] *= 1 + 0.12 * np.cos(np.arctan2(cv_[:, 1], cv_[:, 0]) * 5) * (cv_[:, 2] < 0.05)   # teeth on the rim
    dress["chitin"].add(cv_, f, (0.075, 0.06, 0.042), Mloc)
    # hatch-cover shell: planked square with battens and an iron ring
    HM = Mloc @ M4((0.05, 0.16, 0.3), (0.42, 0.12, 0.2))     # a broken hatch cover grown into the back, tilted up
    hv, hf = box(0.55, 0.5, 0.05)
    dress["wood"].add(hv, hf, (0.29, 0.24, 0.17), HM)
    for k in (-0.18, 0.18):
        bv, bf = box(0.05, 0.5, 0.04)
        dress["wood"].add(bv, bf, (0.22, 0.18, 0.12), HM @ M4((k, 0, 0.04)))
    # legs
    for side in (-1, 1):
        for k in range(4):
            a = side * (0.65 + k * 0.35)
            hip = np.array([0.34 * math.sin(a), -0.28 * math.cos(a) * 0.2 + (k - 1.5) * 0.12, -0.02])
            hip = np.array([side * 0.3, (k - 1.5) * 0.14, -0.03])
            knee = hip + np.array([side * 0.32, (k - 1.5) * 0.12, 0.22])
            foot = knee + np.array([side * 0.28, (k - 1.5) * 0.15, -0.58])
            pts = np.concatenate([np.linspace(hip, knee, 5), np.linspace(knee, foot, 6)[1:]])
            dress["chitin"].add(*tube(pts, np.linspace(0.085, 0.03, len(pts)), 8), (0.08, 0.062, 0.045), Mloc)
        # claws
        sh = np.array([side * 0.22, -0.3, 0.0])
        el = sh + np.array([side * 0.2, -0.28, 0.08])
        cl = el + np.array([-side * 0.05, -0.25, -0.02])
        dress["chitin"].add(*tube(np.concatenate([np.linspace(sh, el, 4), np.linspace(el, cl, 4)[1:]]),
                                  [0.06, 0.07, 0.07, 0.08, 0.1, 0.1, 0.08], 8), (0.09, 0.068, 0.048), Mloc)
        v, f = ICO2
        dress["chitin"].add(v * np.array([0.08, 0.17, 0.06]), f, (0.10, 0.09, 0.06),
                            Mloc @ M4(tuple(cl + np.array([side * 0.03, -0.12, 0.03])), (0, 0, side * 0.15)))
        dress["chitin"].add(v * np.array([0.035, 0.13, 0.03]), f, (0.10, 0.09, 0.06),
                            Mloc @ M4(tuple(cl + np.array([side * 0.07, -0.15, -0.04])), (0, 0, -side * 0.1)))
        # eye stalk + eye
        es = np.array([side * 0.09, -0.33, 0.04])
        dress["chitin"].add(*tube([es, es + np.array([0, -0.02, 0.1])], 0.015, 5), (0.2, 0.12, 0.09), Mloc)
        ev, ef = ICO1
        eye_b.add(ev * 0.028, ef, None, Mloc @ M4(tuple(es + np.array([0, -0.02, 0.12]))))


CRABS = ((0.9, -2.6, math.radians(15), 1.05), (-2.7, -2.6, math.radians(-35), 0.95), (-1.9, -6.6, math.radians(-10), 0.9))
# QA on PR 117: these simple crabs read as little tables or spiders, so they are cut from this frame until the
# Shellback Crab has a proper concept. Set CRABS_ON=1 to see the stand-ins.
if os.environ.get("CRABS_ON"):
    for c in CRABS:
        shellback(*c)   # on the hoard rim, by the old hull, and in the shallows of the breach
else:
    CRABS = ()
# --- 6. Weed: kelp straps, bladder wrack, dulse, sea lettuce. Draped on the waterline, the mound and the hoard -------
def kelp_strap(seed, ln):
    r = np.random.default_rng(seed)
    n = 14
    t = np.linspace(0, 1, n)
    pts = np.stack([t * ln, 0.15 * np.sin(t * r.uniform(3, 8)) * t, 0.02 * np.sin(t * 9)], 1)
    wd = 0.03 + 0.06 * np.sin(np.pi * np.clip(t * 1.3, 0, 1))
    V, F = [], []
    for i in range(n):
        tn = np.array([0, 1, 0])
        V += [pts[i] - tn * wd[i], pts[i] + tn * wd[i]]
    for i in range(n - 1):
        F.append([2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1])
    return np.array(V), np.array(F)


weed_cols = [(0.07, 0.055, 0.03), (0.06, 0.055, 0.03), (0.05, 0.055, 0.03), (0.08, 0.035, 0.045), (0.04, 0.06, 0.03)]
weed_p = [0.36, 0.28, 0.2, 0.08, 0.08]
n_weed = 2600
for k in range(n_weed):
    x, y = RNG.uniform(-6.8, 6.8), RNG.uniform(-9.5, 5.5)
    if np.hypot(x, y) > R_IN - 0.15 and y > -6.0:
        continue
    z = gz(x, y)
    # strandline at the water's edge, plus heaps on the mound
    edge = math.exp(-((z - WATER) / 0.12) ** 2)
    mound = 0.3 * math.exp(-((np.hypot(x - NEST[0], y - NEST[1])) / 2.0) ** 2)
    if RNG.random() > edge * 0.9 + mound:
        continue
    ci = RNG.choice(5, p=weed_p)
    v, f = kelp_strap(int(RNG.integers(1e6)), RNG.uniform(0.25, 0.9))
    c = np.array(weed_cols[ci]) * RNG.uniform(0.75, 1.25)
    place("weed", v, f, tuple(c), (x, y, max(z, WATER - 0.01) + 0.015),
          (RNG.normal(0, 0.15), RNG.normal(0, 0.15), RNG.uniform(0, 6.28)))
# floating wrack on the water
for k in range(130):
    x, y = RNG.uniform(-6.5, 6.5), RNG.uniform(-14, 5)
    if np.hypot(x, y) > R_IN - 0.2 and y > -6.4:
        continue
    if gz(x, y) > WATER - 0.05:
        continue
    v, f = kelp_strap(int(RNG.integers(1e6)), RNG.uniform(0.2, 0.6))
    c = np.array(weed_cols[RNG.choice(3)]) * RNG.uniform(0.45, 0.7)
    for _k in range(int(RNG.integers(2, 6))):   # floating wrack drifts in rafts, not single leaves
        v, f = kelp_strap(int(RNG.integers(1e6)), RNG.uniform(0.4, 1.1))
        place("weed", v, f, tuple(c), (x + RNG.normal(0, 0.18), y + RNG.normal(0, 0.18), WATER + 0.004),
              (0, 0, RNG.uniform(0, 6.28)))
# --- 7. Rubble, shingle, fallen masonry blocks, shells --------------------------------------------------------
for k in range(1600):
    x, y = RNG.uniform(-6.9, 6.9), RNG.uniform(-11, 5.8)
    r = np.hypot(x, y)
    if r > R_IN - 0.1 and y > -6.3:
        continue
    z = gz(x, y)
    near_wall = smooth(R_IN - 1.6, R_IN - 0.2, r) + smooth(-5.5, -7.5, y) * 1.5
    if RNG.random() > 0.08 + near_wall:
        continue
    big = RNG.random() < 0.18 * (0.3 + near_wall)
    s = RNG.uniform(0.18, 0.5) if big else RNG.uniform(0.03, 0.13)
    v, f = rock_shape(int(RNG.integers(1e6)), flat=RNG.uniform(0.4, 0.8), rough=0.25, sub=1 if not big else 2)
    g = RNG.uniform(0.22, 0.42)
    tint = RNG.choice(3)
    col = [(g, g * 0.98, g * 0.94), (g * 1.05, g * 0.98, g * 0.85), (g * 0.92, g * 0.96, g * 1.02)][tint]
    if big and RNG.random() < 0.5:
        # dressed masonry blocks fallen from the breach: squarer
        v, f = rbox(1.0, 0.7, 0.45, seed=int(RNG.integers(1000)))
    place("stone", v, f, col, (x, y, z + s * 0.2), (RNG.normal(0, 0.2), RNG.normal(0, 0.2), RNG.uniform(0, 6.3)),
          (s * 1.3, s, s))
# limpets and mussels on the fallen stones in the shallows; crab shells (moults) on the mound
for k in range(500):
    x, y = RNG.uniform(-6.6, 6.6), RNG.uniform(-8, 5.4)
    if np.hypot(x, y) > R_IN - 0.2 and y > -6.3:
        continue
    z = gz(x, y)
    if abs(z - WATER) > 0.35:
        continue
    v, f = ICO1
    if RNG.random() < 0.5:
        place("chitin", v, f, (0.03, 0.035, 0.05), (x, y, z + 0.01), (0, 0, RNG.uniform(0, 6)), (0.05, 0.025, 0.015))
    else:
        place("bone", v, f, (0.45, 0.42, 0.36), (x, y, z + 0.005), (0, 0, 0), (0.025, 0.025, 0.012))
for k in range(40):
    x, y = RNG.normal(NEST[0], 1.5), RNG.normal(NEST[1], 1.5)
    if not inside_chamber(x, y, 0.4):
        continue
    v, f = ICO2
    s = RNG.uniform(0.12, 0.3)
    place("chitin", v * np.array([1.2, 1.0, 0.45]), f, (0.24, 0.19, 0.15), (x, y, gz(x, y) + 0.02),
          (RNG.normal(0, 0.4), RNG.normal(0, 0.4), RNG.uniform(0, 6)), (s, s, s))
# --- 8. Architecture details: steps down from the stair door, iron cresset and ring bolt on the wall -------------
for k in range(6):
    # foreground steps descending from the camera's landing toward the water (toward -Y)
    w = 1.3
    v, f = rbox(w, 0.42, 0.24, round_=0.15, chip=0.04, seed=int(RNG.integers(1000)))
    y = 6.55 - k * 0.38
    z = 1.75 - k * 0.24
    place("stone", v, f, (0.30, 0.29, 0.27), (0.55 + RNG.normal(0, 0.02), y, z), (RNG.normal(0, 0.02), 0,
                                                                                  RNG.normal(0, 0.03)))
# cresset bracket (empty, cold) on the left wall at head height
ca = math.radians(250)
cx, cy = az_to_xy(ca, R_IN - 0.05)
v, f = tube([(0, 0, 0), (0.0, 0.35, 0.05), (0.0, 0.45, 0.2)], 0.02, 6)
place("iron", v, f, (0.17, 0.09, 0.05), (cx, cy, 2.3), (0, 0, -ca + math.pi))
cb = lathe([(0.0, 0.0), (0.06, 0.0), (0.14, 0.18), (0.14, 0.2), (0.0, 0.05)], 10)
place("iron", *cb, (0.17, 0.09, 0.05), (cx * 0.92, cy * 0.92, 2.5))
# ring bolt with a mooring rope trailing into the water on the right wall
ra = math.radians(118)
rx, ry = az_to_xy(ra, R_IN - 0.06)
v, f = tube([(0.09 * math.cos(a), 0.09 * math.sin(a) * 0, 0.09 * math.sin(a)) for a in np.linspace(0, 6.28, 14)],
            0.02, 6)
place("iron", v, f, (0.2, 0.1, 0.05), (rx, ry, 1.2), (0, 0, -ra))
rope_pts = np.stack([np.linspace(rx, rx - 1.2, 14), np.linspace(ry, ry - 0.9, 14),
                     1.1 - 0.95 * np.sin(np.linspace(0, 1, 14) * math.pi / 2)], 1)
place("rope", *tube(rope_pts, 0.025, 6), (0.30, 0.24, 0.15), (0, 0, 0))

# window sleeve (embrasure) through the wall so the beam is a clean slot
for (dz, dw, sx, sz) in ((WIN_Z[0], 0, 0.9, 0.06), (WIN_Z[1], 0, 0.9, 0.06), (0, -0.45, 0.06, 1.5), (0, 0.45, 0.06, 1.5)):
    for depth in np.linspace(0.1, R_OUT - R_IN - 0.1, 6):
        rr = R_IN + depth
        a = WIN_AZ + dw / rr
        x, y = az_to_xy(a, rr)
        v, f = box(sx * (1 + 0.15 * depth), 0.65, sz if dz == 0 else sz)
        zc = dz if dz else (WIN_Z[0] + WIN_Z[1]) / 2
        place("stone", v, f, (0.12, 0.12, 0.11), (x, y, zc), (0, 0, -a))
# foreground: fallen masonry breaking the surface, a floating cask and an oar adrift
for (x, y, s_, rz) in ((-2.2, 1.6, 0.45, 0.2),):
    v, f = rock_shape(int(RNG.integers(1e6)), flat=0.55, rough=0.35, sub=3)
    place("stone", v, f, (0.12, 0.12, 0.11), (x, y, WATER - 0.05), (RNG.normal(0, 0.15), RNG.normal(0, 0.15), rz),
          (s_ * 1.4, s_, s_))
v, f = box(3.0, 0.07, 0.06)
v[v[:, 0] > 0.9, 1] *= 2.6
place("wood", v, f, (0.24, 0.2, 0.14), (-2.3, 0.9, WATER + 0.01), (0, 0, 0.9))

for k, b in dress.items():
    mat = {"stone": M_STONE, "wood": M_WOOD, "bone": M_BONE, "iron": M_IRON, "bronze": M_BRONZE, "weed": M_WEED,
           "rope": M_ROPE, "chitin": M_CHITIN, "gold": M_GOLD}[k]
    o = b.build("dress_" + k, mat)
    if o:
        log("  dress", k, len(o.data.vertices))
eye_b.build("crab_eyes", M_EYE)
log("dressing done")

# ----------------------------------------------------------------------------------------------------------------
# Lighting
world = bpy.data.worlds.new("w")
SC.world = world
world.use_nodes = True
wn = world.node_tree
wn.nodes.clear()
wo = wn.nodes.new("ShaderNodeOutputWorld")
bg = wn.nodes.new("ShaderNodeBackground")
grad_tc = wn.nodes.new("ShaderNodeTexCoord")
sepw = wn.nodes.new("ShaderNodeSeparateXYZ")
wn.links.new(grad_tc.outputs["Generated"], sepw.inputs[0])
ramp = wn.nodes.new("ShaderNodeValToRGB")
wn.links.new(sepw.outputs["Z"], ramp.inputs[0])
ramp.color_ramp.elements[0].position = 0.5
ramp.color_ramp.elements[0].color = (0.36, 0.40, 0.45, 1)
ramp.color_ramp.elements[1].position = 0.75
ramp.color_ramp.elements[1].color = (0.55, 0.60, 0.68, 1)
cl = wn.nodes.new("ShaderNodeTexNoise")
cl.inputs["Scale"].default_value = 3.0
cl.inputs["Detail"].default_value = 8
wn.links.new(grad_tc.outputs["Generated"], cl.inputs["Vector"])
mixw = wn.nodes.new("ShaderNodeMix")
mixw.data_type = "RGBA"
mixw.blend_type = "MULTIPLY"
mixw.inputs[0].default_value = 0.35
wn.links.new(ramp.outputs[0], mixw.inputs[6])
wn.links.new(cl.outputs["Color"], mixw.inputs[7])
wn.links.new(mixw.outputs[2], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 2.2
wn.links.new(bg.outputs[0], wo.inputs[0])


def area(name, loc, look, size, power, col, cam_vis=False, shape="RECTANGLE", sy=None, spread=180):
    ld = bpy.data.lights.new(name, "AREA")
    ld.shape = shape
    ld.size = size
    if sy:
        ld.size_y = sy
    ld.energy = power
    ld.color = col
    ld.spread = math.radians(spread)
    ob = bpy.data.objects.new(name, ld)
    COL.objects.link(ob)
    ob.location = loc
    d = Vector(look) - Vector(loc)
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    ob.visible_camera = cam_vis
    ob.visible_glossy = cam_vis
    return ob


# the grey sea-light pouring in through the breach (sky beyond), low and cold
# low, cold western light behind thin cloud: lights the gully and the rocks outside, a little spills in
sun = bpy.data.lights.new("sun", "SUN")
sun.energy = 1.2
sun.angle = math.radians(12)
sun.color = (0.86, 0.88, 0.95)
so = bpy.data.objects.new("sun", sun)
COL.objects.link(so)
so.rotation_euler = (math.radians(74), 0, math.radians(200))
# the sea-light through the breach: a soft panel just inside the opening, hidden from camera and reflections
area("breach_sky", (0.0, -R_IN - 1.6, 3.0), (0.0, 0.0, 0.8), 5.5, float(os.environ.get("BREACH_W", "300")), (0.72, 0.80, 0.95), sy=4.5)
# the slit window's beam onto the hoard
_wc = Vector((*az_to_xy(WIN_AZ, R_IN + 1.7), (WIN_Z[0] + WIN_Z[1]) / 2))
_wt = Vector((NEST[0] - 0.6, NEST[1] + 0.4, 0.6))
_wl = _wc + (_wc - _wt).normalized() * 0.5   # inside the embrasure: a steep beam through a 3.5 m wall
area("window", tuple(_wl), tuple(_wt), 0.5, float(os.environ.get("WIN_W", "250")), (0.82, 0.86, 0.95), sy=1.0,
     spread=25)
# light falling through the torn vault from the upper chamber's window (dim, neutral-cold)
area("vault_shaft", (HOLE_C[0], HOLE_C[1], APEX + 1.2), (HOLE_C[0] + 0.4, HOLE_C[1] + 0.2, 0.0), 1.8, float(os.environ.get("SHAFT_W", "150")),
     (0.80, 0.84, 0.92), spread=40)
# faint bounce from the water onto the vault (high up, so nothing near the water is lit from below)
area("bounce", (0.0, -1.0, 3.6), (0.0, -1.0, 9.0), 6.0, 60, (0.6, 0.68, 0.72))
# soft fill near the camera so the foreground steps are not black (stands in for the stair's own slit window)
area("stair_slit", (3.0, 6.0, 3.4), (0.0, 0.0, 0.5), 0.6, 10, (0.75, 0.8, 0.9), sy=1.4)
# eye glow helpers (tiny) so the green actually spills a little onto the chitin
for (x, y, _f, s) in CRABS:
    pl = bpy.data.lights.new("eyeglow", "POINT")
    pl.energy = 0.6
    pl.color = (0.71, 1.0, 0.23)
    pl.shadow_soft_size = 0.02
    po = bpy.data.objects.new("eyeglow", pl)
    COL.objects.link(po)
    po.location = (x, y - 0.4, max(gz(x, y), WATER - 0.12) + 0.6)

# chamber haze for the shafts of light
vb, vf = box(2 * R_IN, 2 * R_IN, APEX + 1.0)
vb[:, 2] += (APEX + 1.0) / 2 + WATER + 0.03   # never coplanar with the water's top face
haze = make_mesh("haze", vb, vf, smooth_shade=False)
hm, hnt, hout = node_mat("haze")
vs = N(hnt, "ShaderNodeVolumeScatter")
vs.inputs["Density"].default_value = 0.022 * float(os.environ.get("HAZE", "0.6"))
vs.inputs["Anisotropy"].default_value = 0.45
vs.inputs["Color"].default_value = (0.85, 0.88, 0.9, 1)
L(hnt, vs.outputs[0], hout.inputs["Volume"])
haze.data.materials.append(hm)
haze.visible_shadow = False

# ----------------------------------------------------------------------------------------------------------------
# Camera and render
cd = bpy.data.cameras.new("cam")
cd.lens = LENS
cd.sensor_width = 36
cd.dof.use_dof = True
cd.dof.focus_distance = (CAM_LOOK - CAM_POS).length * 0.75
cd.dof.aperture_fstop = 8.0
cam = bpy.data.objects.new("cam", cd)
COL.objects.link(cam)
cam.location = CAM_POS
cam.rotation_euler = (CAM_LOOK - CAM_POS).to_track_quat("-Z", "Y").to_euler()
SC.camera = cam
if os.environ.get("CAMDBG") == "top":
    cd.type = "ORTHO"
    cd.dof.use_dof = False
    cd.ortho_scale = 20
    cam.location = (0, -1.5, 30)
    cam.rotation_euler = (0, 0, 0)
    VAULT.hide_render = True
    WATER_OB.hide_render = True

SC.render.engine = "CYCLES"
SC.cycles.device = "CPU"
SC.cycles.samples = SAMPLES
SC.cycles.use_denoising = True
SC.cycles.max_bounces = 8
SC.cycles.diffuse_bounces = 4
SC.cycles.glossy_bounces = 4
SC.cycles.transmission_bounces = 8
SC.cycles.volume_bounces = 1
SC.cycles.transparent_max_bounces = 12
SC.cycles.caustics_reflective = False
SC.cycles.caustics_refractive = False
SC.cycles.blur_glossy = 1.0
SC.cycles.volume_step_rate = 4.0
SC.render.resolution_x = 1600
SC.render.resolution_y = 900
SC.render.resolution_percentage = SCALE
SC.render.film_transparent = False
SC.view_settings.view_transform = "AgX"
SC.view_settings.look = "AgX - Medium High Contrast"
SC.view_settings.exposure = float(os.environ.get("EXPOSURE", "0.9"))
SC.render.image_settings.file_format = "PNG"
SC.render.filepath = OUT

nverts = sum(len(o.data.vertices) for o in SC.objects if o.type == "MESH")
log("scene ready", len(SC.objects), "objects", nverts, "verts")
if os.environ.get("SAVE"):
    bpy.ops.wm.save_as_mainfile(filepath=os.environ["SAVE"])
if not os.environ.get("NORENDER"):
    bpy.ops.render.render(write_still=True)
    log("rendered", OUT)
