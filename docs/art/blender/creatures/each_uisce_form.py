"""The sculpted hide of the each-uisce: a distance field made of horse muscles and bones.

Metres, in the creature's own Godot frame: y up, the nose toward -z, its right side at +x.
Both sides are the same, so only x >= 0 is described. build_each_uisce.py uses it.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

STEP = 0.005
LOW = np.array([0.0, -0.0327, -1.7013])  # off round numbers: no surface runs through grid points
HIGH = np.array([0.42, 2.34, 1.08])
FAR = 0.12

POLL = np.array([0.0, 2.02, -1.12])
MUZZLE = np.array([0.0, 1.6, -1.5])
DOWN_FACE = (MUZZLE - POLL) / np.linalg.norm(MUZZLE - POLL)
OFF_FACE = np.array([0.0, -DOWN_FACE[2], DOWN_FACE[1]])
# x, the fetlock's y and z, the sole's z: where the rig stands.
FEET = [(0.15, (0.143, -0.337), -0.43), (0.14, (0.147, 0.645), 0.56)]
EYE = (0.079, 0.165, 0.026)

# z: top, bottom, half width of the barrel. Withers, a dropped back, a high croup, a starved tuck.
BARREL = np.array(
    [
        [-0.82, 1.36, 1.16, 0.05],
        [-0.74, 1.47, 1.02, 0.12],
        [-0.60, 1.57, 0.95, 0.165],
        [-0.45, 1.64, 0.92, 0.185],
        [-0.28, 1.66, 0.905, 0.205],
        [-0.10, 1.605, 0.895, 0.235],
        [0.05, 1.545, 0.915, 0.245],
        [0.20, 1.525, 0.98, 0.235],
        [0.35, 1.545, 1.08, 0.18],
        [0.48, 1.585, 1.14, 0.155],
        [0.64, 1.575, 1.15, 0.17],
        [0.78, 1.525, 1.17, 0.145],
        [0.88, 1.47, 1.21, 0.10],
        [0.96, 1.40, 1.28, 0.05],
    ]
)


def head(x, s, h):
    """A point of the skull: s down the face from the poll, h out of the forehead."""
    return POLL + DOWN_FACE * s + OFF_FACE * h + np.array([x, 0.0, 0.0])


class Field:
    """Distance to the hide on a grid, built up one soft part after another."""

    def __init__(self):
        self.axes = [np.arange(LOW[i] + (STEP / 2 if i == 0 else 0), HIGH[i], STEP) for i in range(3)]
        self.d = np.full([len(a) for a in self.axes], FAR, np.float32)
        self.soft = None

    def box(self, low, high):
        """Slices of the grid round a box, and the points in them."""
        cut = []
        for i in range(3):
            first = np.searchsorted(self.axes[i], low[i])
            cut.append(slice(max(first, 0), max(np.searchsorted(self.axes[i], high[i]), first + 1)))
        x, y, z = (self.axes[i][cut[i]] for i in range(3))
        return tuple(cut), (x[:, None, None], y[None, :, None], z[None, None, :])

    def join(self, cut, d, k):
        """Melts a part into what is there, over about k."""
        old = self.d[cut]
        h = np.maximum(k - np.abs(old - d), 0.0) / k
        self.d[cut] = np.minimum(old, d) - h * h * k * 0.25

    def carve(self, cut, d, k):
        old = self.d[cut]
        h = np.maximum(k - np.abs(old + d), 0.0) / k
        self.d[cut] = np.maximum(old, -d) + h * h * k * 0.25

    def cone(self, a, b, ra, rb, k, cut=False):
        """A tapering limb or muscle from a to b."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        pad = max(ra, rb) + max(k, 0.03) + 0.02
        part, (x, y, z) = self.box(np.minimum(a, b) - pad, np.maximum(a, b) + pad)
        ab = b - a
        t = ((x - a[0]) * ab[0] + (y - a[1]) * ab[1] + (z - a[2]) * ab[2]) / max(ab @ ab, 1e-9)
        t = np.clip(t, 0.0, 1.0)
        far = (x - a[0] - t * ab[0]) ** 2 + (y - a[1] - t * ab[1]) ** 2 + (z - a[2] - t * ab[2]) ** 2
        d = np.sqrt(far) - (ra + (rb - ra) * t)
        (self.carve if cut else self.join)(part, d.astype(np.float32), k)

    def chain(self, points, k):
        """A smooth muscle through points of x, y, z, radius."""
        points = np.asarray(points, float)
        t = np.linspace(0, len(points) - 1, (len(points) - 1) * 36 + 1)
        line = PchipInterpolator(np.arange(len(points)), points)(t)
        pad = line[:, 3].max() + max(k, 0.03) + 0.02
        whole, _ = self.box(line[:, :3].min(0) - pad, line[:, :3].max(0) + pad)
        best = np.full([c.stop - c.start for c in whole], FAR, np.float32)
        for a, b in zip(line[:-1], line[1:]):
            # Only the slab of the grid this short piece can be nearest to.
            cut, (x, y, z) = self.box(np.minimum(a, b)[:3] - pad, np.maximum(a, b)[:3] + pad)
            ab = (b - a)[:3]
            run = (x - a[0]) * ab[0] + (y - a[1]) * ab[1] + (z - a[2]) * ab[2]
            u = np.clip(run / max(ab @ ab, 1e-9), 0.0, 1.0)
            far = (x - a[0] - u * ab[0]) ** 2 + (y - a[1] - u * ab[1]) ** 2 + (z - a[2] - u * ab[2]) ** 2
            here = tuple(slice(c.start - w.start, c.stop - w.start) for c, w in zip(cut, whole))
            best[here] = np.minimum(best[here], np.sqrt(far) - (a[3] + (b[3] - a[3]) * u))
        self.join(whole, best, k)

    def egg(self, at, radii, k, turn=None, cut=False):
        """An ellipsoid; the rows of turn are its axes."""
        at, radii = np.asarray(at, float), np.asarray(radii, float)
        turn = np.eye(3) if turn is None else np.asarray(turn, float)
        pad = radii.max() + max(k, 0.03) + 0.02
        part, (x, y, z) = self.box(at - pad, at + pad)
        q = [turn[i, 0] * (x - at[0]) + turn[i, 1] * (y - at[1]) + turn[i, 2] * (z - at[2]) for i in range(3)]
        k0 = np.sqrt(sum((q[i] / radii[i]) ** 2 for i in range(3)))
        k1 = np.sqrt(sum((q[i] / radii[i] ** 2) ** 2 for i in range(3)))
        d = k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
        (self.carve if cut else self.join)(part, d.astype(np.float32), k)

    def sample(self, p):
        """Distance at points, either side."""
        at = [(np.abs(p[:, 0]) - self.axes[0][0]) / STEP]
        at += [(p[:, i] - self.axes[i][0]) / STEP for i in (1, 2)]
        return map_coordinates(self.d, at, order=1, mode="nearest")

    def blurred(self, p):
        """Mean distance round points of the hide: above 0 on ridges, below 0 in hollows."""
        if self.soft is None:
            whole = np.concatenate([self.d[5::-1], self.d])  # past the middle plane
            self.soft = gaussian_filter(whole, 5.0, mode="nearest")[6:]
        sharp, self.d = self.d, self.soft
        out = self.sample(p)
        self.d = sharp
        return out

    def gradient(self, p, e=0.004):
        out = np.empty_like(p)
        for i in range(3):
            step = np.zeros(3)
            step[i] = e
            out[:, i] = self.sample(p + step) - self.sample(p - step)
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)


SKULL_AXES = np.array([[1.0, 0.0, 0.0], DOWN_FACE, OFF_FACE])


def ribs(y, z, v):
    """Ribs at 1 and hollows at -1, and where they show; v is the height in the barrel, -1 to 1."""
    s = z + 0.32 * (y - 1.25)
    inside = np.clip((s + 0.24) / 0.1, 0, 1) * np.clip((0.37 - s) / 0.08, 0, 1)
    inside = inside * np.clip((v + 0.78) / 0.25, 0, 1) * np.clip((0.8 - v) / 0.3, 0, 1)
    return np.cos(2 * np.pi * s / 0.089), inside


def _barrel(f):
    cut, (x, y, z) = f.box([0, 0.8, -0.9], [0.4, 1.8, 1.06])
    line = z.ravel()
    top, bottom, wide = (PchipInterpolator(BARREL[:, 0], BARREL[:, i])(line) for i in (1, 2, 3))
    off = np.maximum(np.maximum(BARREL[0, 0] - line, line - BARREL[-1, 0]), 0.0)
    half = np.maximum((top - bottom) * 0.5, 0.02)
    v = (y - (top + bottom) * 0.5) / half
    # Round underneath, a gable above: no flesh left beside the spine.
    n = np.where(v < 0.0, 2.3, 2.3 - 0.62 * np.clip(v * 1.6, 0.0, 1.0))
    r = ((x / np.maximum(wide, 0.02)) ** n + np.abs(v) ** n) ** (1.0 / n)
    grow = np.gradient(r, STEP)
    slope = np.sqrt(sum(g * g for g in grow))
    d = (r - 1.0) / np.maximum(slope, 1.0) + off
    # Starved: broad ribs with hollows between, running back as they go down.
    wave, inside = ribs(y, z, v)
    d = d - (0.016 * wave - 0.004) * inside
    f.join(cut, d.astype(np.float32), 0.02)
    for i in range(13):
        at = -0.3 + 0.086 * i
        up = float(PchipInterpolator(BARREL[:, 0], BARREL[:, 1])(at))
        f.egg([0, up - 0.008, at], [0.022, 0.034, 0.03], 0.022)


def _shoulder(f):
    f.chain([[0.07, 1.55, -0.20, 0.05], [0.10, 1.38, -0.36, 0.075], [0.135, 1.17, -0.55, 0.075]], 0.07)
    f.cone([0.10, 1.53, -0.28], [0.172, 1.19, -0.545], 0.015, 0.02, 0.035)  # ridge of the blade
    triceps = [[0.10, 1.42, -0.17, 0.05], [0.135, 1.2, -0.25, 0.085], [0.155, 0.99, -0.245, 0.05]]
    f.chain(triceps, 0.05)
    arm = [[0.15, 1.13, -0.56, 0.072], [0.158, 1.03, -0.42, 0.075], [0.16, 0.9, -0.32, 0.055]]
    f.chain(arm, 0.04)
    f.egg([0.158, 1.13, -0.605], [0.055, 0.065, 0.055], 0.05)  # point of the shoulder
    f.chain([[0.055, 1.16, -0.66, 0.07], [0.07, 1.04, -0.6, 0.085], [0.09, 0.93, -0.38, 0.05]], 0.06)
    f.cone([0.0, 1.2, -0.80], [0.0, 1.0, -0.745], 0.02, 0.026, 0.08, cut=True)
    f.egg([0.158, 0.985, -0.195], [0.028, 0.05, 0.03], 0.03)  # elbow


def _foreleg(f):
    bone = [[0.152, 0.97, -0.28, 0.06], [0.153, 0.82, -0.295, 0.06], [0.151, 0.66, -0.325, 0.043]]
    f.chain(bone + [[0.15, 0.52, -0.345, 0.036], [0.15, 0.42, -0.356, 0.032]], 0.05)
    front = [[0.166, 0.93, -0.33, 0.035], [0.168, 0.82, -0.342, 0.042], [0.158, 0.66, -0.362, 0.024]]
    f.chain(front + [[0.152, 0.55, -0.372, 0.014]], 0.025)
    back = [[0.143, 0.93, -0.225, 0.036], [0.143, 0.8, -0.248, 0.04], [0.147, 0.64, -0.298, 0.022]]
    f.chain(back + [[0.15, 0.5, -0.318, 0.018]], 0.025)
    f.egg([0.15, 0.468, -0.36], [0.043, 0.06, 0.04], 0.03)  # knee, broad and flat in front
    f.egg([0.15, 0.50, -0.312], [0.02, 0.032, 0.02], 0.03)
    f.cone([0.15, 0.44, -0.362], [0.15, 0.18, -0.347], 0.029, 0.026, 0.02)  # cannon
    f.cone([0.15, 0.48, -0.318], [0.15, 0.17, -0.31], 0.017, 0.0165, 0.02)  # tendon


def _hindleg(f):
    f.chain([[0.08, 1.44, 0.34, 0.07], [0.10, 1.44, 0.5, 0.115], [0.10, 1.37, 0.74, 0.11]], 0.08)
    f.egg([0.186, 1.492, 0.375], [0.036, 0.042, 0.055], 0.035)  # hip point
    f.chain([[0.172, 1.46, 0.40, 0.03], [0.178, 1.38, 0.48, 0.035], [0.17, 1.27, 0.54, 0.05]], 0.05)
    f.egg([0.075, 1.345, 0.875], [0.04, 0.06, 0.05], 0.05)  # point of the buttock
    ham = [[0.10, 1.34, 0.80, 0.08], [0.125, 1.17, 0.715, 0.09], [0.14, 0.99, 0.585, 0.06]]
    f.chain(ham + [[0.14, 0.84, 0.53, 0.03]], 0.05)
    thigh = [[0.14, 1.34, 0.42, 0.08], [0.15, 1.15, 0.4, 0.112], [0.158, 0.98, 0.335, 0.068]]
    f.chain(thigh + [[0.155, 0.84, 0.38, 0.05]], 0.06)
    f.chain([[0.13, 1.22, 0.58, 0.1], [0.145, 1.02, 0.49, 0.08], [0.145, 0.84, 0.46, 0.05]], 0.06)
    f.egg([0.164, 0.925, 0.285], [0.04, 0.05, 0.036], 0.045)  # stifle
    core = [[0.145, 0.93, 0.36, 0.07], [0.143, 0.79, 0.465, 0.058], [0.14, 0.66, 0.57, 0.037]]
    f.chain(core + [[0.14, 0.56, 0.645, 0.034]], 0.05)
    shin = [[0.168, 0.88, 0.36, 0.03], [0.17, 0.79, 0.43, 0.037], [0.155, 0.66, 0.535, 0.022]]
    f.chain(shin + [[0.146, 0.58, 0.61, 0.014]], 0.025)
    calf = [[0.145, 0.9, 0.5, 0.04], [0.143, 0.8, 0.55, 0.042], [0.14, 0.7, 0.64, 0.02]]
    f.chain(calf + [[0.14, 0.632, 0.715, 0.018]], 0.045)
    f.cone([0.14, 0.7, 0.60], [0.14, 0.58, 0.69], 0.02, 0.022, 0.04)
    f.egg([0.14, 0.55, 0.658], [0.038, 0.062, 0.042], 0.03)  # hock
    f.cone([0.14, 0.545, 0.685], [0.14, 0.632, 0.724], 0.025, 0.021, 0.025)  # its point
    f.cone([0.14, 0.50, 0.652], [0.14, 0.18, 0.643], 0.03, 0.027, 0.02)  # cannon
    f.cone([0.14, 0.55, 0.702], [0.14, 0.17, 0.676], 0.018, 0.0165, 0.02)


def _foot(f, x, joint, toe):
    """Fetlock, sloping pastern and a real hoof: flat sole, sloped wall, rounded toe."""
    y, z = joint
    f.egg([x, y + 0.006, z], [0.034, 0.038, 0.034], 0.016)
    f.egg([x, y + 0.002, z + 0.033], [0.022, 0.026, 0.02], 0.016)
    f.cone([x, y - 0.01, z - 0.004], [x, 0.072, toe + 0.024], 0.0285, 0.036, 0.02)
    cut, (gx, gy, gz) = f.box([x - 0.12, -0.04, toe - 0.16], [x + 0.12, 0.14, toe + 0.13])
    up = gy / 0.088
    lean = toe - 0.02 + 0.045 * np.clip(up, 0.0, 1.0)
    wide, long = 0.066 - 0.021 * up, 0.078 - 0.03 * up
    dz = gz - lean
    r = np.sqrt(((gx - x) / wide) ** 2 + (np.maximum(np.abs(dz), 0.0) / long) ** 2)
    side = (r - 1.0) * np.minimum(wide, long)
    d = np.maximum(np.maximum(side, -gy), gy - 0.088 - 0.25 * (lean - gz))
    f.join(cut, d.astype(np.float32), 0.014)


def _neck(f):
    crest = [
        [0, 1.60, -0.34, 0.05],
        [0, 1.745, -0.50, 0.046],
        [0, 1.88, -0.66, 0.042],
        [0, 1.985, -0.82, 0.04],
        [0, 2.045, -0.97, 0.042],
        [0, 2.045, -1.09, 0.045],
    ]
    core = [
        [0.04, 1.42, -0.48, 0.13],
        [0.035, 1.58, -0.66, 0.118],
        [0.026, 1.74, -0.81, 0.102],
        [0.018, 1.87, -0.95, 0.088],
        [0.01, 1.95, -1.06, 0.076],
    ]
    upper = [
        [0, 1.52, -0.38, 0.1],
        [0, 1.67, -0.57, 0.088],
        [0, 1.82, -0.73, 0.075],
        [0, 1.93, -0.88, 0.066],
        [0, 1.99, -1.03, 0.066],
    ]
    throat = [
        [0, 1.20, -0.68, 0.085],
        [0, 1.36, -0.79, 0.066],
        [0, 1.54, -0.895, 0.054],
        [0, 1.70, -0.98, 0.048],
        [0, 1.83, -1.045, 0.046],
    ]
    # The long muscle from jaw to arm, with the groove of the jugular under it.
    band = [
        [0.14, 1.20, -0.60, 0.042],
        [0.12, 1.40, -0.72, 0.037],
        [0.096, 1.60, -0.86, 0.031],
        [0.07, 1.80, -1.0, 0.026],
    ]
    f.chain(core, 0.06)
    f.chain(upper, 0.05)
    f.chain(crest, 0.05)
    f.chain(throat, 0.06)
    f.chain(band, 0.035)
    f.cone([0.10, 1.36, -0.80], [0.062, 1.70, -0.99], 0.013, 0.011, 0.03, cut=True)
    f.egg([0.185, 1.50, -0.47], [0.05, 0.12, 0.045], 0.06, cut=True)  # hollow before the blade


def _skull(f):
    f.cone(head(0, 0.02, 0.0), head(0, 0.2, 0.01), 0.064, 0.072, 0.04)
    nose = [(0, 0.15, 0.036, 0.045), (0, 0.3, 0.03, 0.038), (0, 0.42, 0.018, 0.038), (0, 0.53, 0.012, 0.038)]
    f.chain([[*head(*p[:3]), p[3]] for p in nose], 0.03)  # long nasal bone
    f.cone(head(0.02, 0.2, -0.015), head(0.018, 0.5, -0.012), 0.054, 0.047, 0.03)
    f.cone(head(0.074, 0.19, -0.002), head(0.046, 0.40, -0.018), 0.019, 0.011, 0.016)  # cheek bone
    f.egg(head(0.064, 0.15, 0.048), [0.026, 0.04, 0.018], 0.02, SKULL_AXES)  # brow
    f.egg(head(0.072, 0.085, 0.04), [0.022, 0.04, 0.026], 0.03, SKULL_AXES, cut=True)  # temple
    f.egg(head(0.1, EYE[1] + 0.003, EYE[2]), [0.03, 0.034, 0.024], 0.014, SKULL_AXES, cut=True)
    f.egg(head(0.082, 0.33, 0.016), [0.026, 0.075, 0.02], 0.03, SKULL_AXES, cut=True)  # sunk cheek
    f.egg(head(0.04, 0.155, -0.085), [0.036, 0.1, 0.1], 0.03, SKULL_AXES)  # round of the jaw
    # A blunt muzzle: flared nostrils over an overhanging lip.
    f.egg(head(0.016, 0.545, -0.008), [0.056, 0.055, 0.056], 0.035, SKULL_AXES)
    f.egg(head(0.044, 0.54, 0.018), [0.028, 0.044, 0.03], 0.018, SKULL_AXES)
    f.egg(head(0.062, 0.55, 0.024), [0.02, 0.03, 0.016], 0.01, SKULL_AXES, cut=True)
    f.egg(head(0.014, 0.588, -0.034), [0.044, 0.026, 0.03], 0.018, SKULL_AXES)
    # Lower jaw.
    jaw = [(0.045, 0.18, -0.135, 0.04), (0.035, 0.33, -0.122, 0.038), (0.022, 0.47, -0.1, 0.034)]
    f.chain([[*head(*p[:3]), p[3]] for p in jaw], 0.03)
    f.egg(head(0, 0.53, -0.096), [0.048, 0.046, 0.034], 0.03, SKULL_AXES)
    f.chain([[*head(0, 0.2, -0.07), 0.04], [*head(0, 0.35, -0.068), 0.036], [*head(0, 0.48, -0.06), 0.03]], 0.02)
    _mouth(f)
    _ear(f)


def _ear(f):
    """A long leaf, cupped forward, standing a little out."""
    root, tip = head(0.045, 0.03, 0.045), head(0.085, -0.15, 0.105)
    along = (tip - root) / np.linalg.norm(tip - root)
    face = np.cross(along, [0.9, 0.0, 0.3])
    face /= np.linalg.norm(face)
    face *= np.sign(-face[2])
    turn = np.array([np.cross(along, face), along, face])
    f.cone(root, root + along * 0.05, 0.026, 0.024, 0.02)
    f.egg(root + along * 0.11, [0.03, 0.095, 0.017], 0.012, turn)
    f.egg(root + along * 0.115 + face * 0.016, [0.021, 0.075, 0.014], 0.006, turn, cut=True)


def _mouth(f):
    """A slit back to under the eyes, wider than any horse's, parted from the front."""
    cut, (x, y, z) = f.box(head(0, 0.4, -0.05) - 0.28, head(0, 0.4, -0.05) + 0.28)
    dy, dz = y - POLL[1], z - POLL[2]
    s = dy * DOWN_FACE[1] + dz * DOWN_FACE[2]
    h = dy * OFF_FACE[1] + dz * OFF_FACE[2]
    middle, half = mouth(s)
    d = np.maximum(np.abs(h - middle) - half, MOUTH_BACK - s)
    # Further in, tongue and gums close it, or one would see daylight through the cheeks.
    d = np.maximum(d, np.clip((0.5 - s) * 0.5, 0.0, 0.03) - x)
    f.carve(cut, np.broadcast_to(d, f.d[cut].shape).astype(np.float32), 0.008)


MOUTH_BACK = 0.27


def mouth(s):
    """Height and half the opening of the mouth, s down the face."""
    t = np.clip((s - MOUTH_BACK) / (0.6 - MOUTH_BACK), 0.0, 1.0)
    grin = -0.068 + 0.022 * np.sin(np.pi * np.clip(t * 1.1, 0, 1)) * 0.5 + 0.016 * t
    return grin, 0.006 + 0.009 * np.sqrt(t)


def build():
    f = Field()
    _barrel(f)
    _shoulder(f)
    _hindleg(f)
    f.cone([0, 1.47, 0.82], [0, 1.33, 0.935], 0.05, 0.034, 0.05)  # dock of the tail
    f.egg([0.225, 1.33, 0.315], [0.065, 0.11, 0.06], 0.05, cut=True)  # hollow flank
    _neck(f)
    _foreleg(f)
    f.d = gaussian_filter(f.d, 1.6, mode="nearest")  # the steps of the muscles' segments
    for x, joint, toe in FEET:
        _foot(f, x, np.array(joint), toe)
    _skull(f)
    return f


def surface(f):
    """The hide as a closed triangle mesh, outward faces."""
    from skimage.measure import marching_cubes

    both = np.concatenate([f.d[::-1], f.d], axis=0)
    points, faces, _, _ = marching_cubes(both, 0.0)
    points = points * STEP + [-f.axes[0][-1], f.axes[1][0], f.axes[2][0]]
    # Closed hollows inside are never seen.
    links = coo_matrix((np.ones(len(faces)), (faces[:, 0], faces[:, 1])), (len(points), len(points)))
    _, part = connected_components(links, directed=False)
    faces = faces[part[faces[:, 0]] == np.bincount(part).argmax()]
    a, b, c = (points[faces[:, i]] for i in range(3))
    if np.einsum("ij,ij->i", np.cross(b - a, c - a), a).sum() < 0:
        faces = faces[:, ::-1]
    return points, faces
