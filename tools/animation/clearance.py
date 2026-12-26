"""Body clearance: how far a weapon, a shield or an arm sinks into the hero's body.

M (2026-12-20): weapons must sit naturally on the character; no arm through the body, no
weapon through the body, no body through the shield. This module gives the clip tools a
cheap, pose-following stand-in for the body, fitted once to the real skinned meshes at rest:

  - the trunk as a stack of elliptical slices (4 cm bands from the crotch to the neck),
    each riding rigidly on the trunk bone at its height;
  - the head as an ellipsoid on Head;
  - each arm and leg bone as a capsule (radius = the 60th-percentile skin distance from
    the bone axis, so loose cloth doesn't inflate it).

Everything returns a penetration depth in metres (0 = clear). The maths below the fit is
plain numpy so the solver can price thousands of candidate poses a second.
"""
import math

import numpy as np

try:
    import bpy
except ImportError:  # the pure maths is tested without Blender
    bpy = None

TRUNK = ("Hips", "Spine", "Chest", "UpperChest", "Neck")
LIMBS = ("LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm",
         "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg")
HALF = {"LeftElbowHalf": "LeftUpperArm", "RightElbowHalf": "RightUpperArm",
        "LeftWristHalf": "LeftLowerArm", "RightWristHalf": "RightLowerArm",
        "LeftKneeHalf": "LeftUpperLeg", "RightKneeHalf": "RightUpperLeg"}
BAND = 0.04  # m, trunk slice height
ARMPIT_X = 0.165  # m, half chest width kept in the slices from the lower ribs up
LEGS = ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")
TOL = 0.003  # m of overlap that still counts as touching


def skin_meshes():
    """The body and the garments that lie on it (shirt, aketon, hauberk, breeches): the
    surface a weapon must not enter. Skirts, tails, hair, boots and jewellery are left out."""
    out = []
    for ob in bpy.data.objects:
        n = ob.name
        if ob.type != "MESH" or not any(m.type == "ARMATURE" for m in ob.modifiers):
            continue
        if n == "Body" or ((n.startswith("Chest_") or n.startswith("Legs_"))
                           and not any(x in n for x in ("Ember", "Skirt", "Tail"))):
            out.append(n)
    return sorted(out, key=lambda n: n != "Body")


# ---------------------------------------------------------------- pure maths (no bpy)

def ellipse_sd(x, y, a, c):
    """Approximate signed distance (m) from points (x, y) to the ellipse x²/a² + y²/c² = 1:
    negative inside. First-order (value over gradient), exact on the axes."""
    u = np.sqrt((x / a) ** 2 + (y / c) ** 2)
    g = np.sqrt((x / a ** 2) ** 2 + (y / c ** 2) ** 2) / np.maximum(u, 1e-9)
    sd = (u - 1.0) / np.maximum(g, 1e-9)
    return np.where(u < 1e-6, -min(a, c), sd)


def capsule_sd(p, a, b, r):
    """Signed distance from points p (N,3) to the capsule a-b of radius r."""
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0.0, 1.0)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1) - r


def fit_slice(pts):
    """Centre and semi-axes (x = side to side, y = front to back) of an elliptical trunk
    slice from skin points (N,2) in the slice's frame. Vertex density varies a lot (a torn
    shirt is dense at its lacing), so the fit ignores it: points are binned by direction
    from the centre (24 sectors), each sector gives its 90th-percentile radius, and each
    semi-axis is the largest of the sectors within 30 degrees of that axis."""
    ctr = (pts.min(axis=0) + pts.max(axis=0)) / 2
    d = pts - ctr
    ang = np.arctan2(d[:, 1], d[:, 0])
    rad = np.hypot(d[:, 0], d[:, 1])
    sector = np.floor((ang + np.pi) / (2 * np.pi) * 24).astype(int) % 24
    centres = -np.pi + (np.arange(24) + 0.5) * 2 * np.pi / 24
    reach = np.array([np.percentile(rad[sector == k], 90) if np.any(sector == k) else 0.0 for k in range(24)])
    near_x = np.abs(np.sin(centres)) < 0.5
    near_y = np.abs(np.cos(centres)) < 0.5
    a = float((reach[near_x] * np.abs(np.cos(centres[near_x]))).max())
    c = float((reach[near_y] * np.abs(np.sin(centres[near_y]))).max())
    return ctr, np.maximum(np.array([a, c]), 0.02)


# ---------------------------------------------------------------- fit (Blender)

class Body:
    """Pose-following body proxy. Build once with Body(rig) (the rig is put in its rest
    pose to fit), then call update(pb) each frame before querying."""

    def __init__(self, rig, meshes=None):
        self.rig = rig
        meshes = meshes or skin_meshes()
        self.meshes = meshes
        pb = rig.pose.bones
        saved_pos = rig.data.pose_position
        rig.data.pose_position = "REST"
        bpy.context.view_layer.update()
        pts, owner, skin = [], [], []
        for name in meshes:
            ob = bpy.data.objects.get(name)
            if ob is None:
                continue
            groups = {g.index: g.name for g in ob.vertex_groups}
            mw = ob.matrix_world
            for v in ob.data.vertices:
                best, bw = None, 0.0
                for g in v.groups:
                    n = groups.get(g.group)
                    n = HALF.get(n, n)
                    if g.weight > bw and n in pb:
                        best, bw = n, g.weight
                if best:
                    pts.append(tuple(mw @ v.co))
                    owner.append(best)
                    skin.append(name == meshes[0])
        rig.data.pose_position = saved_pos
        bpy.context.view_layer.update()
        pts = np.array(pts)
        owner = np.array(owner)
        skin = np.array(skin)
        rest = {b.name: np.array(b.matrix_local) for b in rig.data.bones}
        self.rest = rest
        # Trunk slices: world-aligned at rest (x side, y front/back), bound to a trunk bone.
        trunk_mask = np.isin(owner, TRUNK)
        leg_top = np.isin(owner, ("LeftUpperLeg", "RightUpperLeg"))
        arm_side = np.isin(owner, ("LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm"))
        heads = {n: rig.data.bones[n].head_local.z for n in TRUNK}
        z0 = rig.data.bones["LeftUpperLeg"].head_local.z - 0.06
        z1 = rig.data.bones["Neck"].head_local.z + 0.03
        self.slices = []  # (bone, centre_rest(3), a, c, half_height)
        z = z0
        while z < z1:
            band = (pts[:, 2] >= z) & (pts[:, 2] < z + BAND)
            sel = band & (trunk_mask | (leg_top & (pts[:, 2] > z0)))
            if z > rig.data.bones["UpperChest"].head_local.z + 0.06:
                # Ribs up: the side of the chest is weighted to the shoulder and arm bones,
                # so take every vert inside the rib cage's half width and leave the armpit,
                # lats and deltoid (where the arm legitimately rests) to the arm capsules.
                sel = band & (trunk_mask | arm_side) & (np.abs(pts[:, 0]) < ARMPIT_X)
            if sel.sum() >= 12:
                ctr, ax = fit_slice(pts[sel][:, :2])
                bone = max((n for n in TRUNK if heads[n] <= z + BAND / 2), key=lambda n: heads[n], default="Hips")
                self.slices.append((bone, np.array([ctr[0], ctr[1], z + BAND / 2]), ax[0], ax[1], BAND / 2 + 0.005))
            z += BAND
        # A band can miss a side (a tear in the shirt): median of each slice and its neighbours.
        raw = self.slices
        self.slices = []
        for i, (bone, ctr, a, c, hh) in enumerate(raw):
            near = raw[max(0, i - 1):i + 2]
            self.slices.append((bone, ctr, float(np.median([n[2] for n in near])),
                                float(np.median([n[3] for n in near])), hh))
        # Head ellipsoid.
        hsel = owner == "Head"
        hp = pts[hsel] if hsel.sum() > 20 else np.zeros((1, 3))
        self.head = (np.percentile(hp, 3, axis=0) + np.percentile(hp, 97, axis=0)) / 2
        self.head_r = np.maximum((np.percentile(hp, 97, axis=0) - np.percentile(hp, 3, axis=0)) / 2, 0.06)
        # Limb capsules in bone space.
        self.caps = {}
        for n in LIMBS:
            b = rig.data.bones[n]
            a, e = np.array(b.head_local), np.array(b.tail_local)
            sel = owner == n
            if (sel & skin).sum() >= 30:
                sel &= skin  # bare skin where there is enough of it; sleeves are loose
            if sel.sum() < 10:
                r = 0.045
            else:
                d = capsule_sd(pts[sel], a, e, 0.0)
                r = float(np.percentile(d, 60))
            inv = np.linalg.inv(rest[n])
            self.caps[n] = ((inv @ np.append(a, 1))[:3], (inv @ np.append(e, 1))[:3], r)
        self.update(pb)

    def update(self, pb):
        """Move the whole proxy to the current pose (call after view_layer.update())."""
        mw = np.array(self.rig.matrix_world)
        self.m, self.inv = {}, {}
        for n in set(s[0] for s in self.slices) | {"Head"}:
            self.m[n] = mw @ np.array(pb[n].matrix) @ np.linalg.inv(self.rest[n])
            self.inv[n] = np.linalg.inv(self.m[n])
        self.world_caps = {}
        self.hands = {}
        self.update_limbs(pb, self.caps)

    def update_limbs(self, pb, names):
        """Refresh only these limb capsules (and their sides' hands): the solver calls this
        for each candidate arm pose while the trunk stays where update() put it."""
        mw = np.array(self.rig.matrix_world)
        for n in names:
            a, e, r = self.caps[n]
            m = mw @ np.array(pb[n].matrix)
            self.world_caps[n] = (m[:3, :3] @ a + m[:3, 3], m[:3, :3] @ e + m[:3, 3], r)
            if n.endswith("LowerArm"):
                side = n[:-8]
                wrist = np.array(mw @ np.array(pb[side + "Hand"].matrix))[:3, 3]
                k = mw[:3, :3] @ np.array(pb[side + "MiddleProximal"].head) + mw[:3, 3]
                self.hands[side] = np.array([(wrist + k) / 2, k])

    def trunk_sd(self, p):
        """Signed distance (m) from points p (N,3) to the trunk; +inf above/below it."""
        p = np.atleast_2d(p)
        out = np.full(len(p), np.inf)
        for bone, ctr, a, c, hh in self.slices:
            inv = self.inv[bone]
            q = (inv[:3, :3] @ p.T).T + inv[:3, 3] - ctr
            sd = ellipse_sd(q[:, 0], q[:, 1], a, c)
            sd = np.where(np.abs(q[:, 2]) <= hh, sd, np.inf)
            out = np.minimum(out, sd)
        return out

    def head_sd(self, p):
        p = np.atleast_2d(p)
        inv = self.inv["Head"]
        q = ((inv[:3, :3] @ p.T).T + inv[:3, 3] - self.head) / self.head_r
        u = np.linalg.norm(q, axis=1)
        return (u - 1.0) * self.head_r.min()

    def limb_sd(self, p, names):
        p = np.atleast_2d(p)
        out = np.full(len(p), np.inf)
        for n in names:
            a, e, r = self.world_caps[n]
            out = np.minimum(out, capsule_sd(p, a, e, r))
        return out

    def sd(self, p, limbs=LEGS):
        """Signed distance (m) from points to the trunk, head and the given limbs."""
        d = np.minimum(self.trunk_sd(p), self.head_sd(p))
        return np.minimum(d, self.limb_sd(p, limbs)) if limbs else d

    def depth(self, p, limbs=LEGS + ("LeftUpperArm", "RightUpperArm")):
        """Penetration depth (m, >= 0) of each point into trunk, head or the given limbs."""
        return np.maximum(-self.sd(p, limbs), 0.0)

    def normal(self, p, limbs=LEGS, h=0.004):
        """Outward direction at one point p (3,): the numeric gradient of sd."""
        g = np.zeros(3)
        for i in range(3):
            e = np.zeros(3)
            e[i] = h
            lo, hi = self.sd(p - e, limbs)[0], self.sd(p + e, limbs)[0]
            if np.isfinite(lo) and np.isfinite(hi):
                g[i] = hi - lo
        n = np.linalg.norm(g)
        return g / n if n > 1e-9 else np.array([0.0, -1.0, 0.0])

    def arm_points(self, side, samples=9):
        """Sample points and radii for one arm's skin: the lower 40% of the upper arm (its
        top joins the trunk), the forearm, and two spheres for the fist."""
        pts, rad = [], []
        for n, t0 in ((side + "UpperArm", 0.6), (side + "LowerArm", 0.0)):
            a, e, r = self.world_caps[n]
            t = np.linspace(t0, 1.0, samples)[:, None]
            pts.append(a + t * (e - a))
            rad.append(np.full(samples, r))
        if side in self.hands:
            pts.append(self.hands[side])
            rad.append(np.full(2, 0.032))
        return np.vstack(pts), np.concatenate(rad)

    def arm_depth(self, side):
        """How deep the side's arm skin sinks into the trunk or head (m)."""
        pts, rad = self.arm_points(side)
        sd = np.minimum(self.trunk_sd(pts), self.head_sd(pts))
        return float(np.max(rad - sd, initial=0.0))


class Held:
    """A rigid object carried on a bone (weapon in a hand, shield on a forearm), as sample
    points in the bone's space, so the solver can ask where it is without Blender having
    to evaluate hidden meshes. Build it with the object visible and the pose settled."""

    def __init__(self, rig, ob, max_points=220, extra=None):
        self.rig, self.bone = rig, ob.parent_bone
        mw = np.array(rig.matrix_world) @ np.array(rig.pose.bones[self.bone].matrix)
        rel = np.linalg.inv(mw) @ np.array(ob.matrix_world)
        loc = local_points(ob)
        loc = loc[::max(1, len(loc) // max_points)]
        if extra is not None:
            loc = np.vstack([loc, extra])
        self.pts = loc @ rel[:3, :3].T + rel[:3, 3]

    def world(self, pb):
        m = np.array(self.rig.matrix_world) @ np.array(pb[self.bone].matrix)
        return self.pts @ m[:3, :3].T + m[:3, 3]


def mesh_points(ob, step=1, mask=None):
    """World positions (N,3) of an object's verts (evaluated, so skinned meshes deform).
    mask: boolean per vert (see not_on_bones) to keep only some."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    ev.to_mesh_clear()
    co = co.reshape(-1, 3)
    if mask is not None and len(mask) == len(co):
        co = co[mask]
    co = co[::step]
    mw = np.array(ev.matrix_world)
    return co @ mw[:3, :3].T + mw[:3, 3]


def not_on_bones(ob, prefix):
    """Mask of the verts whose strongest weight is NOT on a bone starting with prefix
    (e.g. "Left" arm bones: the shield arm itself lies against the shield's back)."""
    groups = {g.index: g.name for g in ob.vertex_groups}
    out = np.ones(len(ob.data.vertices), dtype=bool)
    for v in ob.data.vertices:
        best = max(v.groups, key=lambda g: g.weight, default=None)
        if best is not None and groups.get(best.group, "").startswith(prefix):
            out[v.index] = False
    return out


def local_points(ob, step=1):
    """Rest-space verts of a rigid (bone-parented) object, for fast per-frame transforms."""
    co = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", co)
    return co.reshape(-1, 3)[::step]


def world(ob, local):
    mw = np.array(ob.matrix_world)
    return local @ mw[:3, :3].T + mw[:3, 3]


class Disc:
    """A strapped shield as a slab: centre, face normal (away from the arm), radius, half
    thickness, in the shield's own space. body_through() finds body points inside it."""

    def __init__(self, ob):
        p = local_points(ob)
        self.c = p.mean(axis=0)
        w, v = np.linalg.eigh(np.cov((p - self.c).T))
        self.n = v[:, 0]
        h = (p - self.c) @ self.n
        self.half = max(float(np.percentile(np.abs(h), 95)), 0.008)
        radial = np.linalg.norm((p - self.c) - np.outer(h, self.n), axis=1)
        self.r = float(np.percentile(radial, 98))
        self.ob = ob

    def samples(self, rings=5, around=20):
        """Points spread over the disc's mid-plane (object space): a mesh has verts only on
        its rim, boss and studs, and a knee can come through between them."""
        u = np.cross(self.n, [1.0, 0.0, 0.0])
        if np.linalg.norm(u) < 0.3:
            u = np.cross(self.n, [0.0, 1.0, 0.0])
        u /= np.linalg.norm(u)
        v = np.cross(self.n, u)
        out = [self.c]
        for i in range(1, rings + 1):
            for k in range(around):
                t = 2 * math.pi * (k + 0.5 * (i % 2)) / around
                out.append(self.c + self.r * i / rings * (math.cos(t) * u + math.sin(t) * v))
        return np.array(out)

    def body_through(self, pts):
        """Depth (m) of points into the shield slab, within 92% of its radius (the rim is
        where the arm and hand legitimately pass)."""
        mw = np.array(self.ob.matrix_world)
        inv = np.linalg.inv(mw)
        q = pts @ inv[:3, :3].T + inv[:3, 3] - self.c
        h = q @ self.n
        rad = np.linalg.norm(q - np.outer(h, self.n), axis=1)
        d = np.where(rad < 0.92 * self.r, self.half - np.abs(h), 0.0)
        return np.maximum(d, 0.0)


def shaft_samples(length_lo, length_hi, radius, n=14):
    """(t, r) samples along a straight handle or blade from t = length_lo to length_hi
    (metres along its axis from the point the hand holds)."""
    return np.linspace(length_lo, length_hi, n), np.full(n, radius)
