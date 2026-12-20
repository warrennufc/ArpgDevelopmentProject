"""High-detail Emberfall base body as a signed distance field -> triangle mesh.

The body is a smooth union of ~170 anatomical primitives (bones, muscle
masses, face features, phalanges) sampled on a fine grid and meshed with
marching cubes. build_body.py turns the result into the game mesh.

python sdf_body.py OUT.npz [voxel_mm]      (numpy + scikit-image)

Coordinates: metres, Z up, the character faces -Y, its left side is +X.
A-pose: arms 40 degrees below horizontal, palms down, fingers slightly spread.
"""
import math
import sys

import numpy as np

# ------------------------------------------------------------------ landmarks
ARM_DROP = math.radians(40)


def V(*a):
    return np.array(a, dtype=np.float64)


def unit(v):
    return v / np.linalg.norm(v)


def arm_frame(s):
    """Shoulder, elbow, wrist and the hand frame (f fingers, w thumb side, u back of hand)."""
    sh = V(0.205 * s, 0.0, 1.475)
    d = V(math.cos(ARM_DROP) * s, 0.0, -math.sin(ARM_DROP))
    el = sh + d * 0.30
    wr = el + d * 0.265
    f = d
    w = V(0.0, -1.0, 0.0)  # thumb points forward with the palm down
    u = unit(V(0, 0, 1) - d * d[2])  # back of the hand, up and out
    return sh, el, wr, f, w, u


FINGERS = {  # w offset, phalanx lengths, radius, spread angle
    "Index": (0.027, (0.039, 0.024, 0.019), 0.0097, 0.08),
    "Middle": (0.0085, (0.043, 0.026, 0.021), 0.0101, 0.02),
    "Ring": (-0.0095, (0.04, 0.025, 0.02), 0.0095, -0.05),
    "Little": (-0.0265, (0.031, 0.019, 0.017), 0.0085, -0.12),
}


def hand_joints(s):
    """Joint positions per digit (4 points: knuckle, two mid joints, tip) for side s."""
    sh, el, wr, f, w, u = arm_frame(s)
    out = {}
    for name, (off, lens, r, spread) in FINGERS.items():
        p = wr + f * (0.093 - abs(off) * 0.4) + w * off
        dirn = unit(f * math.cos(spread) + w * math.sin(spread))
        pts = [p]
        for ln, curl in zip(lens, (0.12, 0.2, 0.18)):
            dirn = unit(rot(np.cross(dirn, u), -curl) @ dirn)  # curl toward the palm
            p = p + dirn * ln
            pts.append(p)
        out[name], out[name + "_r"] = pts, r
    t0 = wr + f * 0.022 + w * 0.028 - u * 0.004
    tdir = unit(f * 0.75 + w * 0.5 - u * 0.42)
    t1 = t0 + tdir * 0.04
    tdir2 = unit(tdir + f * 0.35 - u * 0.1)
    t2 = t1 + tdir2 * 0.032
    tdir3 = unit(tdir2 + f * 0.25 - u * 0.15)
    out["Thumb"] = [t0, t1, t2, t3 := t2 + tdir3 * 0.027]
    return out


EYE_R = 0.0125
EYE_C = (0.032, -0.0835, 1.766)  # left eye centre; mirror x for the right


def leg_frame(s):
    hip = V(0.092 * s, 0.0, 0.955)
    kn = V(0.112 * s, -0.012, 0.515)
    an = V(0.122 * s, 0.025, 0.088)
    ball = V(0.13 * s, -0.12, 0.022)
    return hip, kn, an, ball


def rot(axis, ang):
    axis = unit(axis)
    x, y, z = axis
    c, s_ = math.cos(ang), math.sin(ang)
    C = 1 - c
    return np.array([[c + x * x * C, x * y * C - z * s_, x * z * C + y * s_],
                     [y * x * C + z * s_, c + y * y * C, y * z * C - x * s_],
                     [z * x * C - y * s_, z * y * C + x * s_, c + z * z * C]])


def frame_from(a, hint):
    """3x3 with columns (a, b, c): a = main axis, b = hint made orthogonal."""
    a = unit(a)
    b = unit(hint - a * np.dot(hint, a))
    return np.stack([a, b, np.cross(a, b)], axis=1)


# ------------------------------------------------------------------ primitives
class Ell:
    def __init__(self, c, r, R=None):
        self.c, self.r = V(*c), V(*r)
        self.R = np.eye(3) if R is None else R
        e = self.r.max()
        self.lo, self.hi = self.c - e, self.c + e

    def sdf(self, p):
        q = (p - self.c) @ self.R
        k0 = np.linalg.norm(q / self.r, axis=-1)
        k1 = np.linalg.norm(q / (self.r * self.r), axis=-1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


class Cone:
    """Round cone (capsule with two radii) from a to b."""

    def __init__(self, a, b, r1, r2):
        self.a, self.b, self.r1, self.r2 = V(*a), V(*b), r1, r2
        e = max(r1, r2)
        self.lo = np.minimum(self.a, self.b) - e
        self.hi = np.maximum(self.a, self.b) + e

    def sdf(self, p):
        a, b, r1, r2 = self.a, self.b, self.r1, self.r2
        ba = b - a
        l2 = ba @ ba
        rr = r1 - r2
        a2 = l2 - rr * rr
        il2 = 1.0 / l2
        pa = p - a
        y = pa @ ba
        z = y - l2
        x = pa * l2 - y[..., None] * ba
        x2 = np.einsum("...i,...i", x, x)
        y2 = y * y * l2
        z2 = z * z * l2
        k = np.sign(rr) * rr * rr * x2
        d_mid = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - r1
        d_b = np.sqrt(x2 + z2) * il2 - r2
        d_a = np.sqrt(x2 + y2) * il2 - r1
        out = np.where(np.sign(z) * a2 * z2 > k, d_b, d_mid)
        return np.where((np.sign(z) * a2 * z2 <= k) & (np.sign(y) * a2 * y2 < k), d_a, out)


def along(a, b, t):
    return a + (b - a) * t


# ------------------------------------------------------------------ anatomy
def anatomy():
    """Returns [(op, primitive, k)], op 'u' smooth union or 's' smooth subtract."""
    P = []
    U = lambda prim, k: P.append(("u", prim, k))  # noqa: E731
    S = lambda prim, k: P.append(("s", prim, k))  # noqa: E731

    # ---- torso
    U(Ell((0, 0.012, 0.965), (0.158, 0.112, 0.105)), 0.0)  # pelvis
    U(Ell((0, 0.004, 1.10), (0.138, 0.1, 0.13)), 0.05)  # abdomen
    U(Ell((0, 0.012, 1.30), (0.165, 0.118, 0.165)), 0.05)  # rib cage
    U(Ell((0, 0.018, 1.415), (0.18, 0.108, 0.1)), 0.04)  # upper chest
    for s in (1, -1):
        pec_R = frame_from(V(0.92 * s, 0.0, 0.38), V(0, 0, 1))  # wide, tall, thin
        U(Ell((0.083 * s, -0.064, 1.39), (0.088, 0.062, 0.043), pec_R), 0.025)
        U(Ell((0.123 * s, -0.012, 1.075), (0.05, 0.075, 0.09)), 0.03)  # oblique
        U(Ell((0.128 * s, 0.045, 1.29), (0.05, 0.075, 0.13)), 0.035)  # lat
        U(Ell((0.088 * s, 0.098, 1.385), (0.068, 0.028, 0.088)), 0.03)  # scapula
        U(Cone((0.035 * s, 0.042, 1.56), (0.175 * s, 0.028, 1.5), 0.046, 0.03), 0.045)  # trapezius
        U(Cone((0.022 * s, -0.058, 1.505), (0.165 * s, -0.022, 1.52), 0.012, 0.012), 0.035)  # clavicle
        U(Ell((0.073 * s, 0.062, 0.905), (0.084, 0.064, 0.088)), 0.035)  # glute
        for z in (1.225, 1.15, 1.075):  # rectus abdominis
            U(Ell((0.037 * s, -0.086, z), (0.033, 0.01, 0.029)), 0.025)
        U(Ell((0.09 * s, -0.06, 0.94), (0.03, 0.03, 0.06), rot(V(0, 1, 0), 0.6 * s)), 0.03)  # iliac crest
    S(Cone((0, 0.128, 1.02), (0, 0.13, 1.5), 0.011, 0.011), 0.02)  # spine groove
    S(Cone((0, -0.106, 1.04), (0, -0.104, 1.25), 0.006, 0.006), 0.012)  # linea alba

    # ---- neck
    U(Cone((0, 0.012, 1.5), (0, 0.004, 1.665), 0.062, 0.054), 0.04)
    for s in (1, -1):
        U(Cone((0.058 * s, 0.018, 1.69), (0.022 * s, -0.056, 1.525), 0.017, 0.015), 0.028)  # SCM
    U(Ell((0, -0.045, 1.555), (0.028, 0.022, 0.045)), 0.02)  # throat (fills the SCM groove)

    # ---- head
    U(Ell((0, 0.016, 1.79), (0.082, 0.099, 0.098)), 0.035)  # cranium
    U(Ell((0, -0.03, 1.738), (0.07, 0.078, 0.088)), 0.03)  # face mass
    for s in (1, -1):
        U(Cone((0.057 * s, 0.004, 1.698), (0.017 * s, -0.076, 1.655), 0.017, 0.015), 0.02)  # mandible
        U(Ell((0.05 * s, -0.062, 1.745), (0.026, 0.02, 0.016)), 0.015)  # cheekbone
        U(Ell((0.031 * s, -0.084, 1.789), (0.026, 0.013, 0.01)), 0.012)  # brow
        S(Ell((0.032 * s, -0.097, 1.766), (0.021, 0.019, 0.014)), 0.01)  # eye socket
        U(Ell((0.032 * s, -0.092, 1.7725), (0.015, 0.006, 0.005)), 0.004)  # upper lid
        U(Ell((0.032 * s, -0.09, 1.7585), (0.014, 0.005, 0.004)), 0.004)  # lower lid
        U(Ell((0.012 * s, -0.106, 1.722), (0.011, 0.01, 0.009)), 0.006)  # nostril wing
        er = rot(V(0, 0, 1), -0.25 * s)
        U(Ell((0.081 * s, 0.018, 1.752), (0.011, 0.024, 0.033), er), 0.006)  # ear
        S(Ell((0.088 * s, 0.016, 1.754), (0.005, 0.015, 0.021), er), 0.004)  # ear bowl
        U(Ell((0.028 * s, -0.08, 1.705), (0.016, 0.012, 0.016)), 0.015)  # mouth corners mass
    U(Ell((0, -0.081, 1.653), (0.021, 0.016, 0.018)), 0.015)  # chin
    U(Ell((0, -0.083, 1.785), (0.024, 0.013, 0.011)), 0.012)  # glabella
    U(Cone((0, -0.097, 1.775), (0, -0.121, 1.727), 0.0085, 0.0125), 0.008)  # nose
    U(Ell((0, -0.085, 1.697), (0.034, 0.024, 0.028)), 0.015)  # muzzle
    U(Ell((0, -0.103, 1.6975), (0.022, 0.009, 0.0075)), 0.004)  # upper lip
    U(Ell((0, -0.1, 1.6865), (0.019, 0.0095, 0.0075)), 0.004)  # lower lip
    S(Ell((0, -0.109, 1.692), (0.021, 0.008, 0.0022)), 0.002)  # mouth line

    # ---- arms and hands
    for s in (1, -1):
        sh, el, wr, f, w, u = arm_frame(s)
        R_arm = frame_from(f, u)
        U(Ell(sh + f * 0.035 + V(0.0, 0.0, 0.012), (0.078, 0.078, 0.084), R_arm), 0.035)  # deltoid
        U(Cone(sh, el, 0.05, 0.04), 0.035)
        U(Ell(along(sh, el, 0.58) - w * 0.022 + u * 0.004, (0.085, 0.04, 0.038), R_arm), 0.02)  # biceps
        U(Ell(along(sh, el, 0.45) + w * 0.026, (0.11, 0.042, 0.042), R_arm), 0.02)  # triceps
        U(Cone(el, wr, 0.042, 0.027), 0.025)
        U(Ell(along(el, wr, 0.25) + u * 0.016 - w * 0.008, (0.085, 0.034, 0.03), R_arm), 0.02)  # brachioradialis
        U(Ell(along(el, wr, 0.3) - u * 0.014 + w * 0.01, (0.09, 0.033, 0.028), R_arm), 0.02)  # flexors
        U(Ell(el + w * 0.035, (0.018, 0.018, 0.018)), 0.015)  # elbow point
        U(Ell(wr, (0.022, 0.03, 0.017), frame_from(f, w)), 0.012)  # wrist
        # palm
        R_hand = frame_from(f, w)  # columns: f, w, u'
        U(Ell(wr + f * 0.048, (0.05, 0.043, 0.017), R_hand), 0.012)
        U(Ell(wr + f * 0.03 + w * 0.03 - u * 0.006, (0.034, 0.02, 0.016), frame_from(f + w * 0.6, w)), 0.01)  # thenar
        U(Ell(wr + f * 0.045 - w * 0.03 - u * 0.004, (0.038, 0.014, 0.014), R_hand), 0.01)  # hypothenar
        J = hand_joints(s)
        for name in ("Index", "Middle", "Ring", "Little"):
            pts, r = J[name], J[name + "_r"]
            U(Ell(pts[0] + u * 0.004, (0.011, 0.01, 0.009)), 0.006)  # knuckle
            rr = r
            for p, q in zip(pts, pts[1:]):
                U(Cone(p, q, rr, rr * 0.9), 0.004)
                rr *= 0.9
            U(Ell(pts[-1] - u * 0.002, (0.007, 0.0065, 0.005)), 0.003)  # finger pad
        t0, t1, t2, t3 = J["Thumb"]
        U(Cone(t0, t1, 0.0145, 0.0125), 0.01)
        U(Cone(t1, t2, 0.0112, 0.0102), 0.004)
        U(Cone(t2, t3, 0.0102, 0.0088), 0.004)

    # ---- legs and feet
    for s in (1, -1):
        hip, kn, an, ball = leg_frame(s)
        legd = unit(kn - hip)
        R_leg = frame_from(legd, V(0, -1, 0))
        U(Cone(hip, kn, 0.092, 0.054), 0.05)
        U(Ell(along(hip, kn, 0.5) + V(0.032 * s, -0.012, 0), (0.16, 0.05, 0.058), R_leg), 0.03)  # vastus lat.
        U(Ell(along(hip, kn, 0.45) + V(0.0, -0.035, 0), (0.17, 0.045, 0.05), R_leg), 0.03)  # rectus fem.
        U(Ell(along(hip, kn, 0.82) + V(-0.03 * s, -0.022, 0), (0.06, 0.04, 0.042), R_leg), 0.02)  # vastus med.
        U(Ell(along(hip, kn, 0.45) + V(0.0, 0.035, 0), (0.16, 0.052, 0.052), R_leg), 0.03)  # hamstrings
        U(Ell(along(hip, kn, 0.3) + V(-0.035 * s, 0.0, 0), (0.12, 0.045, 0.045), R_leg), 0.03)  # adductors
        U(Ell(kn + V(0, -0.045, 0.012), (0.03, 0.02, 0.034)), 0.015)  # kneecap
        shd = unit(an - kn)
        R_shin = frame_from(shd, V(0, -1, 0))
        U(Cone(kn, an, 0.05, 0.03), 0.03)
        for cx in (0.018, -0.02):  # calf heads
            U(Ell(along(kn, an, 0.3) + V(cx * s, 0.036, 0), (0.1, 0.038, 0.042), R_shin), 0.02)
        U(Ell(along(kn, an, 0.4) + V(0.025 * s, -0.015, 0), (0.12, 0.022, 0.025), R_shin), 0.015)  # tibialis
        U(Ell(an + V(0.026, 0, 0), (0.014, 0.016, 0.018)), 0.01)  # malleoli
        U(Ell(an + V(-0.026, 0, 0.006), (0.014, 0.016, 0.018)), 0.01)
        U(Ell(an + V(0, 0.03, -0.048), (0.033, 0.042, 0.038)), 0.02)  # heel
        U(Ell(V((an[0] + ball[0]) / 2, -0.045, 0.042), (0.043, 0.1, 0.036)), 0.025)  # foot body
        U(Ell(ball + V(0, 0, 0.004), (0.046, 0.024, 0.02)), 0.02)  # ball
        # toes: big toe + four smaller
        for i, (tx, ln, r) in enumerate(((-0.022, 0.05, 0.0125), (-0.004, 0.042, 0.0085), (0.01, 0.038, 0.008),
                                         (0.023, 0.034, 0.0075), (0.034, 0.028, 0.007))):
            b0 = ball + V(tx * s, -0.012, 0.0)
            U(Cone(b0, b0 + V(0.004 * s * i, -ln, -0.006), r, r * 0.85), 0.005)
    return P


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax_sub(a, b, k):
    """a minus b, smooth."""
    return -smin(-a, b, k)


_PRIMS = None


def field(points):
    """Evaluate the body SDF at arbitrary points (N, 3); negative inside."""
    global _PRIMS
    if _PRIMS is None:
        _PRIMS = anatomy()
    p = np.asarray(points, dtype=np.float64)
    d = np.ones(len(p), dtype=np.float64)
    for op, prim, k in _PRIMS:
        pad = k + 1e-3
        m = np.all((p >= prim.lo - pad) & (p <= prim.hi + pad), axis=1)
        if not m.any():
            continue
        dd = prim.sdf(p[m])
        d[m] = smin(dd, d[m], k) if op == "u" else smax_sub(d[m], dd, k)
    return np.maximum(d, 0.002 - p[:, 2])


def build(voxel=0.002):
    lo = V(-0.86, -0.25, -0.01)
    hi = V(0.86, 0.2, 1.93)
    n = np.ceil((hi - lo) / voxel).astype(int) + 1
    vol = np.full(tuple(n), 1.0, dtype=np.float32)
    xs = [lo[i] + np.arange(n[i]) * voxel for i in range(3)]
    for op, prim, k in anatomy():
        pad = k + voxel * 3
        i0 = np.maximum(np.floor((prim.lo - pad - lo) / voxel).astype(int), 0)
        i1 = np.minimum(np.ceil((prim.hi + pad - lo) / voxel).astype(int) + 1, n)
        X, Y, Z = np.meshgrid(xs[0][i0[0]:i1[0]], xs[1][i0[1]:i1[1]], xs[2][i0[2]:i1[2]], indexing="ij")
        p = np.stack([X, Y, Z], axis=-1)
        d = prim.sdf(p).astype(np.float32)
        sub = vol[i0[0]:i1[0], i0[1]:i1[1], i0[2]:i1[2]]
        if op == "u":
            sub[...] = smin(d, sub, k)
        else:
            sub[...] = smax_sub(sub, d, k)
    # flat soles
    zc = (lo[2] + np.arange(n[2]) * voxel).astype(np.float32)
    vol = np.maximum(vol, (0.002 - zc)[None, None, :])
    from skimage.measure import marching_cubes

    verts, faces, _, _ = marching_cubes(vol, level=0.0, spacing=(voxel,) * 3)
    verts += lo
    return verts.astype(np.float32), faces.astype(np.int32)


if __name__ == "__main__":
    out = sys.argv[1]
    vox = float(sys.argv[2]) / 1000 if len(sys.argv) > 2 else 0.002
    v, f = build(vox)
    np.savez(out, verts=v, faces=f)
    print("SDF_MESH", len(v), len(f))
