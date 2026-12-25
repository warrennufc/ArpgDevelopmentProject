"""Shared helpers for the PROPOSED gear fit board (see notes.md): cutting garments from the hero body,
posing with closed fists, draping, layer clearance, clipping measurement, materials and weapons.

Not run directly; build_figures.py and render_figure.py use it. Units are metres, Blender axes: Z up, the hero
faces -Y, his right is -X. `g` is docs/art/blender/build_gear.py of the Art branch, imported by setup().
"""
import json
import math
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

import bmesh  # noqa: E402  (bpy must load first)

g = None  # build_gear module
HEAD = Vector()  # middle of the hero's head, moved by bake()
COVER = {}  # (garment, layer beneath) -> which points it covers in the rest pose
BODY = ARM = None
SIDES = {"Left": 1, "Right": -1}
CAM_YAW, CAM_PITCH = math.radians(45), math.radians(35.264)


def setup(art, work):
    """Import build_gear.py from ART; it opens WORK/base_body.blend (the castaway kit)."""
    global g, BODY, ARM
    sys.argv = ["build_gear.py", work, "none"]
    sys.path.insert(0, art)
    import build_gear

    g, BODY, ARM = build_gear, build_gear.BODY, build_gear.ARM
    b = ARM.data.bones["Head"]
    HEAD[:] = b.head_local.lerp(b.tail_local, 0.3)
    return g


# ---------------------------------------------------------------- mesh basics
def co(ob):
    a = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def set_co(ob, a):
    ob.data.vertices.foreach_set("co", np.asarray(a, dtype=np.float64).ravel())
    ob.data.update()


def normals(ob):
    a = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertex_normals.foreach_get("vector", a)
    return a.reshape(-1, 3)


def tree(obs):
    """One BVH over the given (baked, world-space) objects."""
    V, F = [], []
    for o in obs if isinstance(obs, (list, tuple)) else [obs]:
        k = len(V)
        V += [tuple(v.co) for v in o.data.vertices]
        F += [[i + k for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(V, F)


ARM_KEYS = ("UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little")


def labels(ob):
    """Which part of the hero each point belongs to, from its skin weights: L / R arm, H head or T trunk and legs.
    Sheets built after posing carry no weights: ob["part"] says what they lie over ("T", or "*" for everything)."""
    if ob.get("part"):
        return np.full(len(ob.data.vertices), ob["part"])
    names = [x.name for x in ob.vertex_groups]
    out = []
    for v in ob.data.vertices:
        k = max(v.groups, key=lambda q: q.weight, default=None)
        n = names[k.group] if k else ""
        out.append(n[0] if any(q in n for q in ARM_KEYS) else "H" if n in ("Head", "Jaw") else "T")
    return np.array(out)


def head_ray(t, p, gap=0.0):
    """How far point p must move out from the middle of the head to sit GAP outside the outermost surface of t.
    Used for the head, where 'nearest skin' would find the folds behind an ear or the lining of the mouth."""
    d = (p - HEAD).normalized()
    hit = t.ray_cast(HEAD + d * 0.4, -d, 0.4)
    return 0.4 - hit[3] + gap - (p - HEAD).length if hit[0] else -1.0


def part_trees(ob):
    """BVH per body part, so an arm hanging beside a coat is never mistaken for flesh poking through it."""
    lab = labels(ob)
    V = [tuple(v.co) for v in ob.data.vertices]
    F = [list(p.vertices) for p in ob.data.polygons]
    if (lab == "*").all():
        t = BVHTree.FromPolygons(V, F)
        return {"L": t, "R": t, "T": t, "H": t, "*": t}
    out = {"*": BVHTree.FromPolygons(V, F)}
    for q in "LRTH":
        f = [x for x in F if any(lab[i] == q for i in x)]
        if f:
            out[q] = BVHTree.FromPolygons(V, f)
    return out


def trunk_tree(obs):
    """BVH of everything but the arms, so a hand in front of the belly does not widen a belt."""
    V, F = [], []
    for o in obs if isinstance(obs, (list, tuple)) else [obs]:
        k, lab = len(V), labels(o)
        V += [tuple(v.co) for v in o.data.vertices]
        F += [[i + k for i in p.vertices] for p in o.data.polygons if all(lab[i] in "TH*" for i in p.vertices)]
    return BVHTree.FromPolygons(V, F)


def edges(ob):
    e = np.empty(len(ob.data.edges) * 2, dtype=np.int64)
    ob.data.edges.foreach_get("vertices", e)
    return e.reshape(-1, 2)


def smooth_rim(ob, n=6):
    """Even out a cut edge: Laplacian along the open boundary only."""
    cnt = {}
    for p in ob.data.polygons:
        for k in p.edge_keys:
            cnt[k] = cnt.get(k, 0) + 1
    nb = {}
    for (a, b), c in cnt.items():
        if c == 1:
            nb.setdefault(a, []).append(b)
            nb.setdefault(b, []).append(a)
    P = co(ob)
    for _ in range(n):
        Q = P.copy()
        for i, q in nb.items():
            if len(q) == 2:
                Q[i] = 0.5 * P[i] + 0.25 * (P[q[0]] + P[q[1]])
        P = Q
    set_co(ob, P)


def smooth_field(ob, d, n, lam=0.6):
    """Laplacian smoothing of a per-vertex field over the mesh edges."""
    e = edges(ob)
    m = len(ob.data.vertices)
    deg = np.maximum(np.bincount(e.ravel(), minlength=m), 1)
    for _ in range(n):
        s = np.zeros_like(d)
        np.add.at(s, e[:, 0], d[e[:, 1]])
        np.add.at(s, e[:, 1], d[e[:, 0]])
        d = d * (1 - lam) + lam * s / (deg[:, None] if d.ndim > 1 else deg)
    return d


def boundary(ob):
    cnt = {}
    for p in ob.data.polygons:
        for k in p.edge_keys:
            cnt[k] = cnt.get(k, 0) + 1
    b = np.zeros(len(ob.data.vertices), bool)
    for k, n in cnt.items():
        if n == 1:
            b[list(k)] = True
    return b


def clear(ob, inner, gap, iters=5, smooth=3, reach=0.05):
    """Layering rule: move OB's points until each is at least GAP outside every object in INNER."""
    trees = [part_trees(o) for o in inner]
    lab = labels(ob)
    for it in range(iters):
        P = co(ob)
        D = np.zeros_like(P)
        worst = 0
        for i, p in enumerate(P):
            q = Vector(p)
            for tp in trees:
                t = tp.get(lab[i])
                if t is None:
                    continue
                if lab[i] == "H":
                    k = head_ray(t, q, gap)
                    if k > 0:
                        q = q + (q - HEAD).normalized() * k
                    continue
                loc, n, _, dist = t.find_nearest(q, reach)
                if loc is not None:
                    s = (q - loc).dot(n)
                    if s < gap:
                        q = q + n * (gap - s)
            D[i] = np.array(q) - p
            worst = max(worst, (q - Vector(p)).length)
        if worst < 2e-4:
            break
        if it < iters - 1:
            S = smooth_field(ob, D, smooth)
            D = np.where(np.linalg.norm(S, axis=1, keepdims=True) > np.linalg.norm(D, axis=1, keepdims=True), S, D)
        set_co(ob, P + D)


def new_mesh(name, V, F, uv=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in V], [], F)
    ob = bpy.data.objects.new(name, me)
    g.link(ob)
    if uv is not None:  # per vertex, or a function (face index, corner index) -> (u, v)
        lay = me.uv_layers.new(name="UV")
        for p in me.polygons:
            for c, li in enumerate(p.loop_indices):
                lay.data[li].uv = uv(p.index, c) if callable(uv) else uv[me.loops[li].vertex_index]
    return ob


def grid(name, P, wrap=False, vscale=1.0, uscale=None, keep=None):
    """A sheet from rows x cols points, UVs in metres (row 0 at the top). KEEP(i, j) drops faces."""
    R, C = P.shape[:2]
    F, U = [], []
    mid = P[R // 2]
    seg = np.linalg.norm(np.diff(np.vstack([mid, mid[:1]]), axis=0), axis=1)
    u = np.concatenate([[0], np.cumsum(seg)])
    if uscale:
        u = u * uscale
    row = np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1)
    v = -np.concatenate([[0], np.cumsum(row)]) * vscale
    for i in range(R - 1):
        for j in range(C if wrap else C - 1):
            if keep and not keep(i, j):
                continue
            k = (j + 1) % C
            F.append((i * C + j, (i + 1) * C + j, (i + 1) * C + k, i * C + k))
            U.append(((u[j], v[i]), (u[j], v[i + 1]), (u[j + 1], v[i + 1]), (u[j + 1], v[i])))
    return new_mesh(name, P.reshape(-1, 3), F, lambda f, c: U[f][c])


def modify(ob, kind, **kw):
    m = ob.modifiers.new(kind.lower(), kind)
    for k, v in kw.items():
        setattr(m, k, v)
    g.activate_all([ob])
    bpy.ops.object.modifier_apply(modifier=m.name)


# ---------------------------------------------------------------- garments cut from the body (rest pose)
def surf(name, bones, cuts, offset, relax=20, dense=1):
    """The body surface under BONES, trimmed by CUTS (point, normal, region), slackened and pushed out.
    One layer thick; it keeps the body's skin weights, so it follows the same skeleton."""
    me = BODY.data.copy()
    ob = bpy.data.objects.new(name, me)
    g.link(ob)
    dom = g.dominant(BODY)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if dom[v.index] not in bones], context="VERTS")
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    for point, normal, region in cuts:
        fs = [f for f in bm.faces if all(region(v.co) for v in f.verts)]
        geom = list({e for f in fs for e in f.edges}) + fs + list({v for f in fs for v in f.verts})
        if geom:
            bmesh.ops.bisect_plane(bm, geom=geom, plane_co=Vector(point), plane_no=Vector(normal), clear_outer=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    # keep the largest island only (no crumbs)
    seen, isles = set(), []
    for f in bm.faces:
        if f in seen:
            continue
        isl, st = [], [f]
        seen.add(f)
        while st:
            q = st.pop()
            isl.append(q)
            for e in q.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        st.append(h)
        isles.append(isl)
    big = max(len(i) for i in isles)
    bmesh.ops.delete(bm, geom=[f for i in isles if len(i) < 0.2 * big for f in i], context="FACES")
    bm.to_mesh(me)
    bm.free()
    if dense:
        modify(ob, "SUBSURF", subdivision_type="SIMPLE", levels=dense)
    if relax:  # cloth bridges the hollows between muscles: smooth, but never sink into the body
        t = tree(BODY)
        for _ in range(max(1, relax // 10)):
            modify(ob, "SMOOTH", factor=1.0, iterations=10)
            P = co(ob)
            for i, p in enumerate(P):
                loc, n, _, _ = t.find_nearest(Vector(p))
                if (Vector(p) - loc).dot(n) < 0.001:
                    P[i] = loc + n * 0.001
            set_co(ob, P)
    set_co(ob, co(ob) + normals(ob) * offset)
    modify(ob, "SMOOTH", factor=0.5, iterations=3)
    uv_limbs(ob)
    ob["worn"] = 1
    g.bind(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    return ob


def uv_limbs(ob):
    """Metre-scale UVs in the rest pose: wrapped round the trunk or each arm / leg, flat on shoulder tops."""
    names = [x.name for x in ob.vertex_groups]
    B = ARM.data.bones
    axes = {}
    for s in SIDES:
        for part, a, b in (("UpperArm", "UpperArm", "Hand"), ("LowerArm", "UpperArm", "Hand"),
                           ("UpperLeg", "UpperLeg", "Foot"), ("LowerLeg", "UpperLeg", "Foot")):
            axes[s + part] = (Vector(B[s + a].head_local), Vector(B[s + b].head_local), 0.055 if "Arm" in part else 0.075)
    dom = []
    for v in ob.data.vertices:
        k = max(v.groups, key=lambda q: q.weight, default=None)
        dom.append(names[k.group] if k else "")
    lay = ob.data.uv_layers.active or ob.data.uv_layers.new(name="UV")
    P = [v.co.copy() for v in ob.data.vertices]
    girth = {}  # measured radius of each part, so patterns keep their real size
    for q, k in zip(P, dom):
        if k in axes:
            o, e, _ = axes[k]
            z = (e - o).normalized()
            girth.setdefault(k[:1] + k[-3:], []).append(((q - o) - z * (q - o).dot(z)).length)
        elif 1.1 < q.z < 1.4:
            girth.setdefault("trunk", []).append(math.hypot(q.x, q.y - 0.02))
    girth = {k: float(np.mean(v)) for k, v in girth.items()}
    for p in ob.data.polygons:
        kind = [dom[i] for i in p.vertices]
        ax = axes.get(kind[0]) if len({k.replace("Upper", "").replace("Lower", "") for k in kind}) == 1 else None
        pts = [P[i] for i in p.vertices]
        if ax:
            o, e, R = ax
            R = girth.get(kind[0][:1] + kind[0][-3:], R)
            z = (e - o).normalized()
            x = z.cross(Vector((0, 1, 0))).normalized()
            y = z.cross(x)
            uv = [(math.atan2((q - o).dot(y), (q - o).dot(x)), -(q - o).dot(z)) for q in pts]
        elif p.normal.z > 0.72:
            for li, q in zip(p.loop_indices, pts):
                lay.data[li].uv = (q.x, q.y)
            continue
        else:
            R = girth.get("trunk", 0.16)
            uv = [(math.atan2(q.x, -(q.y - 0.02)), q.z) for q in pts]
        a0 = uv[0][0]
        for li, (a, v) in zip(p.loop_indices, uv):
            if a - a0 > math.pi:
                a -= 2 * math.pi
            elif a0 - a > math.pi:
                a += 2 * math.pi
            lay.data[li].uv = (a * R, v)


def store_rest(ob):
    """Remember rest-pose coordinates so noise textures stick to the cloth."""
    at = ob.data.attributes.get("rest") or ob.data.attributes.new("rest", "FLOAT_VECTOR", "POINT")
    at.data.foreach_set("vector", co(ob).ravel())


# ---------------------------------------------------------------- pose: body aims plus closed-fist holds
def _set(bn, R, head=None):
    pb = ARM.pose.bones[bn]
    bpy.context.view_layer.update()
    m = R.to_4x4()
    m.translation = head if head is not None else pb.matrix.translation
    pb.matrix = m
    bpy.context.view_layer.update()


def _frame(a, n):
    a = a.normalized()
    n = (n - a * n.dot(a)).normalized()
    return Matrix((a, n, a.cross(n))).transposed()


class Grip:
    """Where a round handle of radius R lies in the rest-pose hand, and finger angles that close on it.
    The handle runs obliquely across the palm, from the root of the index finger to the heel of the hand."""

    def __init__(self, side, r, along=0.098, diag=14, skin=0.0):
        self.side, self.r = side, r
        s = SIDES[side]
        sh, el, wr, f, w, u = g.arm_frame(s)
        self.sh, self.el, self.wr, self.f, self.u = sh, el, wr, f, u
        a = math.radians(diag)
        self.axis = (w * math.cos(a) + f * math.sin(a)).normalized()
        best = 0.0
        t = tree(BODY)
        for k in (-0.02, 0.0, 0.02):  # palm surface under the handle
            hit = t.ray_cast(wr + f * along + self.axis * k - u * 0.12, u, 0.2)[0]
            if hit:
                best = max(best, (wr + f * along + self.axis * k - hit).dot(u))
        self.p = wr + f * along - u * (best + r + skin + 0.0005)
        self.angles = {}
        for d in g_fingers():
            self._finger(side + d, r + skin)
        self._thumb(side, r + skin)

    def dist(self, q):
        v = q - self.p
        return (v - self.axis * v.dot(self.axis)).length

    def _finger(self, name, r):
        bones = [ARM.data.bones[name + s] for s in ("Proximal", "Intermediate", "Distal")]
        T = Matrix.Identity(4)
        for b, lim, flesh in zip(bones, (1.75, 1.9, 1.35), (0.0095, 0.0085, 0.0075)):
            base = T @ b.matrix_local
            best, prev = 0.0, 9.0
            for k in range(int(lim / 0.02) + 1):
                th = 0.02 * k
                M = base @ Matrix.Rotation(th, 4, "X")
                d = min(self.dist(M @ Vector((0, b.length * q, 0))) for q in (0.35, 0.6, 0.85, 1.0))
                best = th
                if d <= r + flesh or (d > prev + 1e-4 and th > 0.6):
                    break
                prev = d
            self.angles[b.name] = (best, 0.0, 0.0)
            T = base @ Matrix.Rotation(best, 4, "X") @ b.matrix_local.inverted()
        self.last = T
        if "Middle" in name:
            self.mid = T @ Vector(bones[2].head_local)
        if "Index" in name:
            self.idx = T @ Vector(bones[2].head_local)

    def _thumb(self, side, r):
        from scipy.optimize import minimize

        bones = [ARM.data.bones[side + "Thumb" + s] for s in ("Metacarpal", "Proximal", "Distal")]
        goal = (self.idx + self.mid) / 2

        def fk(x):
            T, pts = Matrix.Identity(4), []
            for b, e in zip(bones, ((x[0], x[1], x[2]), (x[3], 0, 0), (x[4], 0, 0))):
                T = T @ b.matrix_local @ euler(e) @ b.matrix_local.inverted()
                pts.append(T @ Vector(b.head_local))
                pts.append(T @ Vector(b.tail_local))
            return pts

        def cost(x):
            p = fk(x)
            c = 0.0
            for q, fl in ((p[2].lerp(p[3], 0.6), 0.011), (p[4].lerp(p[5], 0.5), 0.010), (p[5], 0.009)):
                e = self.dist(q) - (r + fl)
                c += (e * 220) ** 2 * (3 if e < 0 else 1)
            c += ((p[5] - goal).length * 45) ** 2
            lim = ((-0.5, 0.9), (-0.7, 0.7), (-0.7, 0.7), (-0.1, 1.0), (-0.1, 1.2))
            c += sum((max(0, lo - v, v - hi) * 12) ** 2 for v, (lo, hi) in zip(x, lim)) + 0.05 * sum(v * v for v in x)
            return c

        best = min((minimize(cost, x0, method="Nelder-Mead", options={"maxiter": 900}) for x0 in
                    ([0.2, 0, 0, 0.3, 0.4], [0.2, 0.4, 0.3, 0.4, 0.5], [0.2, -0.4, -0.3, 0.4, 0.5])), key=lambda s: s.fun)
        x = best.x
        self.angles[bones[0].name] = (x[0], x[1], x[2])
        self.angles[bones[1].name] = (x[3], 0, 0)
        self.angles[bones[2].name] = (x[4], 0, 0)

    def close(self):
        for n, e in self.angles.items():
            pb = ARM.pose.bones[n]
            pb.rotation_mode = "XYZ"
            pb.rotation_euler = e


def g_fingers():
    return ("Index", "Middle", "Ring", "Little")


def euler(e):
    from mathutils import Euler

    return Euler(e, "XYZ").to_matrix().to_4x4()


def hold(side, grip, point, direction, pole, max_psi=360):
    """Two-bone arm solve: put the closed fist's handle axis on POINT / DIRECTION (toward the thumb side).
    Picks the hand roll round the handle and the elbow swing that keep the wrist straightest."""
    bpy.context.view_layer.update()
    S = ARM.pose.bones[side + "UpperArm"].matrix.translation.copy()
    p, d, pole = Vector(point), Vector(direction).normalized(), Vector(pole).normalized()
    L1, L2 = (grip.el - grip.sh).length, (grip.wr - grip.el).length
    n0 = (grip.el - grip.sh).cross(grip.wr - grip.el)
    A = grip.axis.rotation_difference(d).to_matrix()
    best = None
    for k in range(72):
        R = Matrix.Rotation(2 * math.pi * k / 72, 3, d) @ A
        W = p - R @ (grip.p - grip.wr)
        v = W - S
        D = v.length
        over = max(0.0, D - (L1 + L2) * 0.995)
        D = min(D, (L1 + L2) * 0.995)
        v = v.normalized() * D
        a = (L1 * L1 - L2 * L2 + D * D) / (2 * D)
        h = math.sqrt(max(1e-8, L1 * L1 - a * a))
        x = (pole - v.normalized() * pole.dot(v.normalized())).normalized()
        y = v.normalized().cross(x)
        for q in range(-12, 13):
            t = math.radians(q * 7.5)
            E = S + v.normalized() * a + (x * math.cos(t) + y * math.sin(t)) * h
            fore = (S + v - E).normalized()
            bend = (R @ grip.f).angle(fore)
            n = (E - S).cross(S + v - E)
            Q2 = _frame(fore, n) @ _frame(grip.wr - grip.el, n0).transposed()
            tw = twist(R @ Q2.transposed(), fore)
            c = bend ** 2 * 1.6 + (t * 0.55) ** 2 + max(0, abs(tw) - 1.0) ** 2 * 1.2 + 0.06 * tw * tw + over * 400
            if best is None or c < best[0]:
                best = (c, R, E, S + v, bend, tw, over, n, Q2, fore)
    c, R, E, W, bend, tw, over, n, Q2, fore = best
    B = ARM.data.bones
    Q1 = _frame(E - S, n) @ _frame(grip.el - grip.sh, n0).transposed()
    _set(side + "UpperArm", Matrix.Rotation(tw * 0.15, 3, (E - S).normalized()) @ Q1
         @ B[side + "UpperArm"].matrix_local.to_3x3())
    _set(side + "LowerArm", Matrix.Rotation(tw * 0.62, 3, fore) @ Q2 @ B[side + "LowerArm"].matrix_local.to_3x3())
    _set(side + "Hand", R @ B[side + "Hand"].matrix_local.to_3x3())
    grip.close()
    return {"wrist_bend_deg": round(math.degrees(bend), 1), "forearm_twist_deg": round(math.degrees(tw), 1),
            "reach_short_mm": round(over * 1000, 1)}


def twist(R, axis):
    q = R.to_quaternion()
    t = 2 * math.atan2(Vector((q.x, q.y, q.z)).dot(axis), q.w)
    return (t + math.pi) % (2 * math.pi) - math.pi


def aim(spec):
    import poses

    for bn in poses.ORDER:
        if bn in spec:
            poses._aim(ARM, bn, spec[bn])


def curl(side, amount, thumb=0.2):
    for f in g_fingers():
        for seg, k in (("Proximal", 0.75), ("Intermediate", 1.1), ("Distal", 0.7)):
            pb = ARM.pose.bones[side + f + seg]
            pb.rotation_mode = "XYZ"
            pb.rotation_euler.x = amount * k
    for seg in ("Proximal", "Distal"):
        pb = ARM.pose.bones[side + "Thumb" + seg]
        pb.rotation_mode = "XYZ"
        pb.rotation_euler.x = thumb


def bake():
    """Apply the pose to every mesh (plain linear skinning, as the game does), stand the feet on 0."""
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    out = []
    for o in obs:
        ev = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=dg)
        me.transform(o.matrix_world)
        out.append((o, me))
    for o, me in out:
        o.modifiers.clear()
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o.data = me
        me.name = o.name
    z = co(BODY)[:, 2].min()
    HEAD[:] = joint("Head").lerp(joint("Head", tail=True), 0.3) - Vector((0, 0, z))
    for o, _ in out:
        o.data.transform(Matrix.Translation((0, 0, -z)))
        o.data.update()
    return -z


def joint(bn, dz=0.0, tail=False):
    m = ARM.pose.bones[bn]
    return Vector(m.tail if tail else m.head) + Vector((0, 0, dz))


# ---------------------------------------------------------------- draping (posed space)
def drape(ob, colliders, pin, frames=45, mass=0.3, stiff=15.0, bend=0.5, slack=0.03, thick=0.004, self_col=False):
    """Cloth simulation against the posed layers beneath. PIN(co, i) -> 0..1 holds a point in place."""
    sc = bpy.context.scene
    vg = ob.vertex_groups.new(name="pin")
    for i, v in enumerate(ob.data.vertices):
        w = float(pin(v.co, i))
        if w > 0:
            vg.add([i], min(1.0, w), "REPLACE")
    for c in colliders:
        c.modifiers.new("collide", "COLLISION")
        c.collision.thickness_outer = thick
        c.collision.cloth_friction = 6.0
    cl = ob.modifiers.new("cloth", "CLOTH")
    st = cl.settings
    st.quality = 7
    st.mass = mass
    st.tension_stiffness = st.compression_stiffness = stiff
    st.shear_stiffness = stiff * 0.4
    st.bending_stiffness = bend
    st.tension_damping = st.compression_damping = 8
    st.air_damping = 2.0
    st.shrink_min = -slack
    st.vertex_group_mass = "pin"
    cl.collision_settings.distance_min = 0.003
    cl.collision_settings.collision_quality = 3
    cl.collision_settings.use_self_collision = self_col
    cl.collision_settings.self_distance_min = 0.003
    p0 = co(ob)
    for k in range(2):  # the first solve of a session can come back empty
        cl.point_cache.frame_start = 1
        cl.point_cache.frame_end = frames + k
        sc.frame_set(0)
        for f in range(1, frames + 1):
            sc.frame_set(f)
        ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
        q = np.empty(len(p0) * 3)
        ev.data.vertices.foreach_get("co", q)
        q = q.reshape(-1, 3)
        if np.abs(q - p0).max() > 1e-6:
            break
    ob.modifiers.remove(cl)
    d = np.linalg.norm(q - p0, axis=1)
    bad = ~np.isfinite(d) | (d > 1.2)
    q[bad] = p0[bad]
    set_co(ob, q)
    print("DRAPE %-22s verts %d moved mean %.0f max %.0f mm, reset %d" % (ob.name, len(p0), d[~bad].mean() * 1000,
                                                                        d[~bad].max() * 1000, bad.sum()), flush=True)
    sc.frame_set(1)
    for c in colliders:
        c.modifiers.remove(c.modifiers["collide"])
    ob.vertex_groups.remove(ob.vertex_groups["pin"])


def outline(obs, z, n=180, c=(0.0, 0.0), rmax=0.5, band=0.012, limit=None):
    """Outer radius of OBS round (c) at height z, for n angles (0 = the hero's left, going to the back)."""
    t = obs if isinstance(obs, BVHTree) else trunk_tree(obs)
    r = np.zeros(n)
    for i in range(n):
        a = 2 * math.pi * i / n
        d = Vector((math.cos(a), math.sin(a), 0))
        for dz in (-band, 0, band):
            hit = t.ray_cast(Vector((c[0], c[1], z + dz)) + d * rmax, -d, rmax)
            if hit[0]:
                r[i] = max(r[i], rmax - hit[3])
    if (r == 0).any():
        r[r == 0] = np.median(r[r > 0]) if (r > 0).any() else 0.15
    if limit:
        r = np.minimum(r, limit)
    return r


def hull_smooth(r, k=7):
    """Straighten a radius profile like a taut cloth: convex hull, then a small blur."""
    from scipy.spatial import ConvexHull

    n = len(r)
    a = np.arange(n) * 2 * math.pi / n
    pts = np.c_[r * np.cos(a), r * np.sin(a)]
    h = ConvexHull(pts)
    out = np.full(n, 1e9)
    for i in range(n):
        d = np.array([math.cos(a[i]), math.sin(a[i])])
        den = h.equations[:, :2] @ d
        ok = den > 1e-6
        out[i] = (-h.equations[ok, 2] / den[ok]).min()
    ker = np.ones(k) / k
    return np.convolve(np.r_[out[-k:], out, out[:k]], ker, "same")[k:-k]


def skirt(name, under, z0, z1, gap, flare, folds=0.01, nf=11, n=220, rows=44, splits=(), split_z=None, seed=1,
          c=(0.0, 0.0)):
    """A skirt hung from the belt line: follows the hips, then falls and flares; splits at the given angles."""
    zs = np.linspace(z0, z1, rows)
    t = trunk_tree(under)
    r = None
    rng = np.random.default_rng(seed)
    a = np.arange(n) * 2 * math.pi / n
    f = np.sin(a * nf + rng.uniform(0, 6)) * (0.6 + 0.4 * np.sin(a * 3 + rng.uniform(0, 6))) \
        + 0.35 * np.sin(a * (nf * 2 - 3) + rng.uniform(0, 6))
    P = np.zeros((rows, n, 3))
    for i, z in enumerate(zs):
        b = hull_smooth(outline(t, z, n, c)) + gap
        r = b if r is None else np.maximum(b, r + flare * (zs[i - 1] - z))
        k = min(1.0, (z0 - z) / 0.25)
        rr = r + folds * k * (f + 0.6)
        P[i] = np.c_[c[0] + rr * np.cos(a), c[1] + rr * np.sin(a), np.full(n, z)]
    cut = set()
    for s in splits:
        cut.add(int(round((s % (2 * math.pi)) / (2 * math.pi) * n)) % n)
    ob = grid(name, P, wrap=True, keep=lambda i, j: not (j in cut and zs[i] < (split_z or z0)))
    ob["part"] = "T"
    return ob


def cape(name, center, r0, length, slope, n=200, rows=36, arc=(0.0, 2 * math.pi), hem=None, sy=1.0, folds=0.0, nf=12):
    """A round-cut cape laid out as a cone round the neck, ready to fall onto the shoulders in drape()."""
    full = abs(arc[1] - arc[0] - 2 * math.pi) < 1e-6
    a = np.linspace(arc[0], arc[1], n, endpoint=not full)
    P = np.zeros((rows, n, 3))
    for j, t in enumerate(a):
        L = hem(t) if hem else length
        for i in range(rows):
            s = L * i / (rows - 1)
            w = folds * (s / length) * math.sin(nf * t)
            r = r0 + s * math.cos(slope)
            P[i, j] = (center[0] + r * math.cos(t), center[1] + r * math.sin(t) * sy, center[2] - s * math.sin(slope) + w)
    ob = grid(name, P, wrap=full)
    ob["part"] = "*"
    return ob


def strap(name, over, z, height, thick, n=160, tilt=0.0, c=(0.0, 0.0), gap=0.002, sag=0.0):
    """A belt lying on whatever is worn at height z (tilt drops it toward the hero's right)."""
    t = trunk_tree(over)
    rows = 6
    a = np.arange(n) * 2 * math.pi / n
    R = np.array([outline(t, z + height * (0.5 - i / (rows - 1)), n, c, band=0.006) for i in range(rows)])
    ker = np.ones(13) / 13
    taut = np.array([0.25 * hull_smooth(r, 9) + 0.75 * np.convolve(np.r_[r[-6:], r, r[:6]], ker, "valid") for r in R])
    R = np.maximum(0.15 * taut.max(0) + 0.85 * taut, R - 0.003) + gap  # stiff hide, but it leans with the cloth beneath
    R = np.array([np.convolve(np.r_[r[-3:], r, r[:3]], np.ones(7) / 7, "valid") for r in R])
    P = np.zeros((rows, n, 3))
    for i in range(rows):
        zz = z + height * (0.5 - i / (rows - 1)) + tilt * np.cos(a) - sag * np.maximum(0, -np.sin(a))
        P[i] = np.c_[c[0] + R[i] * np.cos(a), c[1] + R[i] * np.sin(a), zz]
    ob = grid(name, P, wrap=True)
    modify(ob, "SOLIDIFY", thickness=thick, offset=1.0 if ob.data.polygons[0].normal.dot(Vector((1, 0, 0))) > 0 else -1.0)
    modify(ob, "BEVEL", width=0.002, segments=2, limit_method="ANGLE")
    return ob


def uv_sample(ob, uvs):
    """3D point, normal and 'up the cloth' direction at given UVs (metres); None where there is no cloth."""
    lay = ob.data.uv_layers.active.data
    V, F, src = [], [], []
    ob.data.calc_loop_triangles()
    for t in ob.data.loop_triangles:
        k = len(V)
        q = [Vector((*lay[l].uv, 0)) for l in t.loops]
        if (q[1] - q[0]).cross(q[2] - q[0]).length < 1e-10:
            continue
        V += q
        F.append((k, k + 1, k + 2))
        src.append(([ob.data.vertices[i].co for i in t.vertices], q))
    bt = BVHTree.FromPolygons(V, F)
    out = []
    for u, v in uvs:
        loc, n, i, _ = bt.ray_cast(Vector((u, v, 1)), Vector((0, 0, -1)))
        if loc is None:
            out.append(None)
            continue
        p3, q = src[i]
        a = barycentric_transform(loc, *q, *p3)
        b = barycentric_transform(loc + Vector((0, 0.001, 0)), *q, *p3)
        c = barycentric_transform(loc + Vector((0.001, 0, 0)), *q, *p3)
        up, rt = (b - a).normalized(), (c - a).normalized()
        nn = rt.cross(up).normalized()
        out.append((a, nn, up))
    return out


def outward(ob, centre_x=0.0, flip=None):
    """Face normals point away from the body axis (sheets built from grids can start inside out)."""
    P, s = co(ob), 0.0
    c = P.mean(0)
    for p in ob.data.polygons:
        q = np.array(p.center) - c
        s += p.normal.dot(Vector((q[0], q[1], 0.3 * q[2]))) * p.area
    if s < 0:
        ob.data.flip_normals()


def finalize(ob, thick, sub=1, disp=None, mat=None, soft=0, edge=0.0):
    """Turn a settled sheet into a garment: refine, stitch relief DISP(u, v, co) along the normal, thickness."""
    if soft:
        modify(ob, "SMOOTH", factor=0.5, iterations=soft)
    if sub:
        modify(ob, "SUBSURF", levels=sub)
    if disp:
        lay = ob.data.uv_layers.active.data
        uv = np.zeros((len(ob.data.vertices), 2))
        for l in ob.data.loops:
            uv[l.vertex_index] = lay[l.index].uv
        P, N = co(ob), normals(ob)
        d = np.array([disp(u, v, Vector(p)) for (u, v), p in zip(uv, P)])
        set_co(ob, P + N * d[:, None])
    modify(ob, "SOLIDIFY", thickness=thick, offset=1.0, use_rim=True)
    if edge:
        modify(ob, "BEVEL", width=edge, segments=2, limit_method="ANGLE", angle_limit=math.radians(50))
    for p in ob.data.polygons:
        p.use_smooth = True
    if mat:
        ob.data.materials.clear()
        ob.data.materials.append(mat)


def fbm(p, scale, seed=0.0):
    q = Vector(p) * scale + Vector((seed, seed * 1.7, -seed))
    return noise.noise(q) + 0.5 * noise.noise(q * 2.1) + 0.25 * noise.noise(q * 4.3)


def ragged(ob, depth, zmax=9.0, scale=30, seed=1.0, tail=None):
    """Worn hem: pull boundary points (below ZMAX) back by an uneven amount, spread into the cloth."""
    b = boundary(ob)
    P = co(ob)
    d = np.zeros(len(P))
    for i in np.where(b)[0]:
        if P[i, 2] < zmax:
            d[i] = depth * max(0, 0.5 + fbm(P[i], scale, seed) + 0.8 * max(0, fbm(P[i], scale * 0.25, seed + 3) - 0.2))
    d = np.maximum(d, smooth_field(ob, d, 2))
    P[:, 2] += d
    set_co(ob, P)


# ---------------------------------------------------------------- small modelled parts
def join(name, parts):
    ob = g.join(name, parts)
    ob.data.name = name
    return ob


def dome(p, n, r, mat, h=0.5, seg=10):
    """A rivet head at p facing n."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(4, seg // 2), radius=r)
    o = bpy.context.object
    o.data.transform(Matrix.Translation(p) @ Vector((0, 0, 1)).rotation_difference(n).to_matrix().to_4x4()
                     @ Matrix.Diagonal((1, 1, h, 1)))
    g.finish(o, mat)
    return o


def studs(name, pts, r, mat, h=0.5, seg=8):
    """Many rivet heads as one mesh. PTS = [(point, normal), ...]."""
    base, faces = [], []
    rings = 3
    for i in range(rings):
        e = (math.pi / 2) * i / rings
        for k in range(seg):
            a = 2 * math.pi * k / seg
            base.append((math.cos(a) * math.cos(e) * r, math.sin(a) * math.cos(e) * r, math.sin(e) * r * h))
    base.append((0, 0, r * h))
    for i in range(rings - 1):
        for k in range(seg):
            faces.append((i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k))
    for k in range(seg):
        faces.append(((rings - 1) * seg + k, (rings - 1) * seg + (k + 1) % seg, len(base) - 1))
    V, F = [], []
    for p, n in pts:
        R = Vector((0, 0, 1)).rotation_difference(Vector(n)).to_matrix()
        k = len(V)
        V += [Vector(p) + R @ Vector(q) for q in base]
        F += [tuple(i + k for i in f) for f in faces]
    ob = new_mesh(name, V, F)
    g.finish(ob, mat)
    return ob


def tubes(name, paths, mat, sides=5):
    """Cords, laces, fringe: PATHS = [(points, radius or radii), ...]."""
    V, F = [], []
    for pts, rad in paths:
        pts = [Vector(p) for p in pts]
        base = len(V)
        ref = Vector((0.3, 0.9, 0.2))
        for i, c in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
            t = t.normalized() if t.length > 1e-9 else Vector((0, 0, -1))
            x = t.cross(ref).normalized()
            y = t.cross(x)
            r = rad if isinstance(rad, (int, float)) else rad[i]
            for k in range(sides):
                a = 2 * math.pi * k / sides
                V.append(c + (x * math.cos(a) + y * math.sin(a)) * r)
        for i in range(len(pts) - 1):
            for k in range(sides):
                p, q = base + i * sides, base + (i + 1) * sides
                F.append((p + k, p + (k + 1) % sides, q + (k + 1) % sides, q + k))
        F.append(tuple(base + k for k in range(sides))[::-1])
        F.append(tuple(base + (len(pts) - 1) * sides + k for k in range(sides)))
    ob = new_mesh(name, V, F)
    g.finish(ob, mat)
    return ob


def in_poly(q, poly):
    """Even-odd test of points against a closed 2D outline."""
    a, b = poly, np.roll(poly, -1, 0)
    x, y = q[:, :1], q[:, 1:]
    cross = (a[:, 1] > y) != (b[:, 1] > y)
    with np.errstate(divide="ignore", invalid="ignore"):
        xi = (b[:, 0] - a[:, 0]) * (y - a[:, 1]) / (b[:, 1] - a[:, 1]) + a[:, 0]
    return (cross & (x < xi)).sum(1) % 2 == 1


def plate(name, pts, thick, mat):
    """A forged blade from an outline PTS [(x, z)] (edge toward -x): thick at the socket, thin at the edge."""
    from scipy.spatial import cKDTree

    pts = np.array(pts, float)
    lo, hi = pts.min(0), pts.max(0)
    st = 0.004
    # dense outline plus interior points, triangulated in 2D
    seg = np.vstack([np.linspace(a, b, max(2, int(np.linalg.norm(b - a) / st)), endpoint=False)
                     for a, b in zip(pts, np.roll(pts, -1, 0))])
    gx, gz = np.meshgrid(np.arange(lo[0], hi[0], st * 1.5), np.arange(lo[1], hi[1], st * 1.5))
    inner = np.c_[gx.ravel(), gz.ravel()]
    inner = inner[in_poly(inner, pts)]
    dist = cKDTree(seg).query(inner)[0]
    inner = inner[dist > st * 0.8]
    from scipy.spatial import Delaunay

    A = np.vstack([seg, inner])
    tri = Delaunay(A).simplices
    cen = A[tri].mean(1)
    tri = tri[in_poly(cen, pts)]
    d = cKDTree(seg).query(A)[0]
    x01 = (A[:, 0] - lo[0]) / (hi[0] - lo[0])
    half = np.minimum(thick / 2, 0.0006 + d * 0.16) * (0.35 + 0.65 * x01)
    n = len(A)
    V = np.vstack([np.c_[A[:, 0], -half, A[:, 1]], np.c_[A[:, 0], half, A[:, 1]]])
    F = []
    for a, b, c in tri:
        p, q = A[b] - A[a], A[c] - A[a]
        s = p[0] * q[1] - p[1] * q[0]
        t = (a, b, c) if s > 0 else (a, c, b)
        F.append(t)
        F.append((t[0] + n, t[2] + n, t[1] + n))
    m = len(seg)
    ccw = np.sum(seg[:, 0] * np.roll(seg[:, 1], -1) - np.roll(seg[:, 0], -1) * seg[:, 1]) > 0
    for i in range(m):
        j = (i + 1) % m
        F.append((i + n, j + n, j, i)[::1 if ccw else -1][::-1])
    ob = new_mesh(name, V, F)
    g.finish(ob, mat)
    k = np.clip(1.25 - d / (0.006 + 0.07 * (hi - lo)[0]), 0, 1) * (x01 < 0.62)  # the ground cutting edge, brighter than the forged cheek
    at = ob.data.attributes.new("ground", "FLOAT", "POINT")
    at.data.foreach_set("value", np.r_[k, k].astype(np.float32))
    return ob


def bez(p0, p1, p2, p3, n=16):
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = map(np.array, (p0, p1, p2, p3))
    return ((1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3).tolist()


def haft(length, r, mat, seed=1, wobble=0.0025, sides=14, z0=0.0):
    """A hand-shaved shaft: slightly oval and never quite straight."""
    n = int(length / 0.02)
    pts, rad = [], []
    for i in range(n + 1):
        z = z0 + length * i / n
        pts.append((noise.noise((z * 3, seed, 0)) * wobble, noise.noise((z * 3, seed, 9)) * wobble, z))
        rad.append(r * (1 + 0.05 * noise.noise((z * 9, seed, 4))) * (0.93 if i in (0, n) else 1))
    return tubes("haft", [(pts, rad)], mat, sides)


def sparth(M):
    """Iron Sparth to the catalogue sizes: 171 cm, 36 x 22 cm crescent with a 14 cm neck, grip at 123 cm."""
    z = 1.545
    out = bez((-0.075, 1.71), (-0.215, 1.67), (-0.255, 1.50), (-0.115, 1.35), 30)
    low = bez((-0.115, 1.35), (-0.115, 1.42), (-0.07, 1.47), (-0.012, z - 0.07), 14)
    top = bez((-0.012, z + 0.06), (-0.045, z + 0.062), (-0.075, 1.65), (-0.075, 1.71), 12)
    parts = [haft(1.62, 0.0165, M["darkash"], 3), plate("blade", out + low[1:] + top[:-1], 0.012, M["blade"])]
    parts.append(g.cyl(0.0225, 0.16, (0, 0, z), M["iron"], verts=18))
    parts.append(g.cyl(0.0245, 0.012, (0, 0, z - 0.08), M["iron"], verts=18))
    parts.append(g.cyl(0.0245, 0.012, (0, 0, z + 0.078), M["iron"], verts=18))
    for y in (-1, 1):  # langets
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, y * 0.0168, 1.385))
        o = bpy.context.object
        o.scale = (0.014, 0.004, 0.17)
        bpy.ops.object.transform_apply(scale=True)
        g.finish(o, M["iron"])
        parts.append(o)
        parts += [dome(Vector((0, y * 0.019, h)), Vector((0, y, 0)), 0.0045, M["iron"]) for h in (1.32, 1.38, 1.44)]
    parts.append(g.cyl(0.0175, 0.12, (0, 0, 1.23), M["leather"], verts=16))
    parts.append(g.cyl(0.019, 0.05, (0, 0, 0.025), M["iron"], verts=16))
    return join("MainHand_IronSparth", parts)


def hand_axe(M, bearded=True):
    """Bearded hand axe: 74 cm, blade box 24 x 17 cm, flat top, deep beard and notch."""
    b = 0.0 if bearded else 0.05
    out = bez((-0.185, 0.74), (-0.205, 0.68), (-0.2, 0.58), (-0.155, 0.50 + b), 22)
    low = bez((-0.155, 0.50 + b), (-0.13, 0.56 + b), (-0.10, 0.615), (-0.012, 0.628), 14)
    top = [(-0.012, 0.712), (-0.09, 0.716), (-0.185, 0.74)]
    parts = [haft(0.725, 0.0155, M["darkash"], 7), plate("blade", out + low[1:] + top[:-1], 0.012, M["blade"])]
    parts.append(g.cyl(0.0215, 0.10, (0, 0, 0.67), M["iron"], verts=16))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.022, 0, 0.67))
    o = bpy.context.object
    o.scale = (0.02, 0.03, 0.085)
    bpy.ops.object.transform_apply(scale=True)
    g.finish(o, M["iron"])
    parts.append(o)
    parts.append(g.cyl(0.0168, 0.22, (0, 0, 0.13), M["leather"], verts=14))
    return join("MainHand_Axe", parts)


def targe(M):
    """Studded Targe, facing +Z: 62 cm leather-faced board, iron rim band, 14 cm boss, ring of studs."""
    prof = [(0, 0.004), (0.10, 0.003), (0.2, 0.0), (0.255, -0.004), (0.262, 0.004), (0.305, -0.002), (0.311, -0.012),
            (0.305, -0.03), (0.0, -0.022)]
    n = 72
    V = [(r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n),
          z + 0.0025 * fbm((r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), 0), 14)) for r, z in prof
         for k in range(n)]
    F = [(i * n + k, (i + 1) * n + k, (i + 1) * n + (k + 1) % n, i * n + (k + 1) % n) for i in range(len(prof) - 1) for k in range(n)]
    b = new_mesh("board", V, F)
    b.data.materials.append(M["leather"])
    b.data.materials.append(M["iron"])
    b.data.materials.append(M["darkash"])
    for p in b.data.polygons:
        ring = p.index // n
        p.material_index = 1 if ring in (3, 4, 5, 6) else 2 if ring == 7 else 0
        p.use_smooth = True
    parts = [b, dome(Vector((0, 0, 0.0)), Vector((0, 0, 1)), 0.07, M["iron"], 0.8, 28)]
    parts.append(g.cyl(0.088, 0.008, (0, 0, 0.004), M["iron"], verts=32))
    st = [(Vector((math.cos(a) * r, math.sin(a) * r, 0.002)), Vector((0, 0, 1))) for r, k in ((0.165, 14), (0.283, 24), (0.079, 8))
          for a in (2 * math.pi * i / k for i in range(k))]
    parts.append(studs("s", st, 0.0085, M["bronze"], 0.6))
    return join("OffHand_StuddedTarge", parts)


def skean(M, name):
    """34 cm single-edged knife: 11 cm spiral handle, iron hoops, 22 cm blade."""
    pts = [(-0.017, 0.12), (-0.018, 0.2), (-0.012, 0.29), (0.012, 0.34), (0.016, 0.3), (0.017, 0.12)]
    parts = [plate("bl", pts, 0.007, M["blade"]), g.cyl(0.013, 0.112, (0, 0, 0.056), M["darkash"], verts=14)]
    sp = [(math.cos(k * 0.55) * 0.013, math.sin(k * 0.55) * 0.013, 0.008 + 0.0016 * k) for k in range(60)]
    parts.append(tubes("sp", [(sp, 0.0016)], M["leather"], 5))
    parts += [g.cyl(0.0165, 0.012, (0, 0, h), M["iron"], verts=16) for h in (0.005, 0.114)]
    return join(name, parts)


def bow(M):
    """148 cm self bow, stave along Z with the belly toward -X... string on the +X (archer's) side, grip at 0."""
    pts, rad = [], []
    for i in range(49):
        t = i / 24 - 1
        pts.append((-0.125 * (1 - t * t) + 0.004 * noise.noise((t * 5, 2, 0)), 0.004 * noise.noise((t * 4, 7, 0)), 0.74 * t))
        rad.append(0.0155 - 0.0082 * abs(t) ** 1.3)
    off = pts[24][0]
    pts = [(x - off, y, z) for x, y, z in pts]
    tip = pts[-1][0]
    parts = [tubes("stave", [(pts, rad)], M["yew"], 12)]
    parts.append(tubes("string", [([(tip + 0.008, 0, -0.725), (tip + 0.012, 0, 0), (tip + 0.008, 0, 0.725)], 0.0016)], M["cord"], 6))
    parts.append(tubes("wrap", [([(0, 0, -0.06), (0, 0, 0), (0, 0, 0.06)], 0.0168)], M["leather"], 14))
    for z in (0.3, -0.3, 0.52, -0.52):  # dark bands at the limbs
        k = int(round((z / 0.74 + 1) * 24))
        parts.append(tubes("band", [([pts[k - 1], pts[k + 1]], rad[k] + 0.0015)], M["leather"], 12))
    return join("OffHand_KernBow", parts)


def staff(M):
    """189 cm blackthorn staff: open 18.4 cm ring head holding a 10 cm starglass shard, ogham notches."""
    rng = random.Random(4)
    n = 85
    pts, rad = [], []
    for i in range(n + 1):
        z = 1.70 * i / n
        w = 0.0 if 0.5 < z < 1.16 else 1.0
        pts.append((0.008 * noise.noise((z * 2.2, 5, 0)), 0.008 * noise.noise((z * 2.2, 8, 0)), z))
        rad.append(0.0165 * (1 + 0.07 * noise.noise((z * 14, 3, 0))) + 0.003 * w * max(0, noise.noise((z * 11, 1, 5))))
    parts = [tubes("h", [(pts, rad)], M["blackthorn"], 14)]
    for _ in range(9):  # thorn stubs, clear of the grip
        z = rng.choice([rng.uniform(0.1, 0.5), rng.uniform(1.25, 1.62)])
        a = rng.uniform(0, 6.28)
        d = Vector((math.cos(a), math.sin(a), 0.5))
        p = Vector(pts[int(z / 1.7 * n)])
        parts.append(tubes("t", [([p + d * 0.012, p + d * 0.027], [0.006, 0.0025])], M["blackthorn"], 6))
    for z, r, h in ((0.03, 0.02, 0.06), (1.2, 0.0205, 0.05), (1.68, 0.023, 0.05)):
        parts.append(g.cyl(r, h, (pts[int(z / 1.7 * n)][0], pts[int(z / 1.7 * n)][1], z), M["bronze"], verts=16))
    c = Vector((pts[-1][0], pts[-1][1], 1.79))
    ring = [c + Vector((math.cos(a) * 0.08, 0, math.sin(a) * 0.08)) for a in (2 * math.pi * k / 40 for k in range(41))]
    parts.append(tubes("r", [(ring, [0.0125 + 0.002 * math.sin(k * 1.9) for k in range(41)])], M["bronze"], 10))
    for a in (math.radians(x) for x in (90, 210, 330)):
        d = Vector((math.cos(a), 0, math.sin(a)))
        parts.append(tubes("p", [([c + d * 0.072, c + d * 0.02], [0.006, 0.0035])], M["bronze"], 6))
    st = []
    for k in range(16):  # ogham strokes cut in groups below the collar
        z = 1.26 + 0.021 * k + 0.012 * (k // 4)
        a = -1.2 if k % 8 < 4 else -2.2
        p = Vector(pts[int(z / 1.7 * n)])
        d = Vector((math.cos(a), math.sin(a), 0))
        s = Vector((-d.y, d.x, 0.25 if k % 3 == 0 else 0))
        st.append(([p + d * 0.0172 - s * 0.011, p + d * 0.0182, p + d * 0.0172 + s * 0.011], 0.0016))
    parts.append(tubes("og", st, M["bone"], 5))
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.034, location=c)
    o = bpy.context.object
    o.scale = (0.62, 0.62, 1.45)
    bpy.ops.object.transform_apply(scale=True)
    g.finish(o, M["starglass"], smooth=False)
    parts.append(o)
    return join("MainHand_OghamStaff", parts)


def place(ob, grip_z, point, direction, face=None, edge=None):
    """Put a weapon built along +Z (blade toward -X) so its grip sits at POINT with the haft along DIRECTION.
    FACE = the direction its flat side should look at; EDGE = roughly where the edge should point."""
    d = Vector(direction).normalized()
    if face is not None:
        y = Vector(face)
        y = (y - d * y.dot(d)).normalized()
        x = y.cross(d)
        if edge is not None and (-x).dot(Vector(edge)) < 0:
            x, y = -x, -y
    else:
        x = -Vector(edge)
        x = (x - d * x.dot(d)).normalized()
        y = d.cross(x)
    R = Matrix((x, y, d)).transposed().to_4x4()
    ob.data.transform(Matrix.Translation(Vector(point)) @ R @ Matrix.Translation((0, 0, -grip_z)))
    ob.data.update()


# ---------------------------------------------------------------- measurement
def _outside(garment, ob, cover=None):
    """For every point of OB: nan where GARMENT does not cover it, else metres outside the garment (negative inside)."""
    b, lab = boundary(garment), labels(garment)
    V = [tuple(v.co) for v in garment.data.vertices]
    parts = {}
    for q in "LRTH":
        f = [list(p.vertices) for p in garment.data.polygons if any(lab[i] in (q, "*") for i in p.vertices)]
        if f:
            parts[q] = (BVHTree.FromPolygons(V, f), [any(b[i] for i in x) for x in f])
    out = np.full(len(ob.data.vertices), np.nan)
    if garment.get("part") or ob.get("part"):  # hanging sheets: look straight out of (then into) each point
        t, near = tree(garment), 0.10
        for k, (p, n, q) in enumerate(zip(co(ob), normals(ob), labels(ob))):
            if garment.get("part", "*") == "T" and q in "LR":
                continue
            p, n = Vector(p), Vector(n)
            if t.ray_cast(p, n, near)[0]:
                out[k] = -1.0
            else:
                hit = t.ray_cast(p, -n, 0.03)
                if hit[0]:
                    out[k] = hit[3]
        return out
    own = tree(ob)
    for k, (p, q) in enumerate(zip(co(ob), labels(ob))):
        hit = parts.get("T" if q == "*" else q)
        if hit is None or (cover is not None and not cover[k]):
            continue
        p = Vector(p)
        if q == "H":  # only the outermost skin counts, tested along rays from the middle of the head
            r = head_ray(hit[0], p) if head_ray(own, p) < 0.002 else -1.0
            if r > -0.1:
                out[k] = -r
            continue
        loc, n, i, dist = hit[0].find_nearest(p, 0.08)
        if loc is not None and (cover is not None or not hit[1][i]):
            out[k] = (p - loc).dot(n)
    return out


def remember_cover(garment, layers):
    """Before posing: note which points of each layer the garment covers, so throat and hands do not count."""
    for o in layers:
        s = _outside(garment, o)
        COVER[garment.name, o.name] = s < (0.004 if o is BODY else 0.0)


def measure(garment, below, skin):
    """Clipping and gap of one garment (still a single sheet) in the posed figure.
    skin / layers_below: covered points of the hero's skin, or of the layer beneath, that lie OUTSIDE the sheet.
    gap_mm: distance from the garment sheet to the nearest layer beneath (5th, 50th, 95th percentile)."""

    def count(ob):
        s = _outside(garment, ob, COVER.get((garment.name, ob.name)))
        s = s[np.isfinite(s)]
        bad = s[s > 0.0005]
        return {"points": len(s), "outside": len(bad), "pct": round(100 * len(bad) / max(1, len(s)), 2),
                "worst_mm": round(float(bad.max()) * 1000, 1) if len(bad) else 0.0}

    u = tree(below)
    gaps = [u.find_nearest(Vector(p))[3] for p in co(garment)[::3]]
    r = {"skin": count(skin), "gap_mm": [round(float(x) * 1000, 1) for x in np.percentile(gaps, [5, 50, 95])]}
    lay = [o for o in below if o is not skin]
    if lay:
        r["layers_below"] = {o.name: count(o) for o in lay}
    return r


def write_json(path, data):
    with open(path, "w") as f:
        json.dump(data, f, indent=1)
