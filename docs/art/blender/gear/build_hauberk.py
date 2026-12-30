"""Build the Riveted Hauberk (Plate, band 2, Chest slot): a mail shirt over a quilted coat, one iron lame a side.

  python build_hauberk.py HERO_merged.glb OUT.glb

Look, coverage and limits: docs/design/gear/armour.md, sections 2, 8, 9 and 10. Coat and mail are two skins of
one shape: the hero in his rags, his hollows spanned as heavy cloth spans them, falling straight from the hips.
Each is cut where the page says it ends, laid out again in even triangles, and takes the hero's own skin weights;
below the hips it follows the thighs and, a little, the Skirt chains. The skirts are whole: split, each half went
with its own leg and he seemed to wear shorts. The iron is rigid.
Needs scipy, scikit-image and pyacvd beside bpy. Units are metres, Z up, the hero faces -Y.
"""
import math
import os
import sys

import numpy as np
import pyacvd
import pyvista
from scipy import ndimage
from scipy.spatial import ConvexHull, cKDTree
from skimage.measure import marching_cubes

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_coif  # noqa: E402
import mail_paint  # noqa: E402
from build_coif import Build, Hero, export, to_mesh  # noqa: E402

NAME = "Riveted_Hauberk"
VOXEL = 0.005
SPAN = 0.035  # cloth lies in a hollow only if a ball this big fits in it
COAT, MAIL = 0.010, 0.018  # over skin and rags
CAPE = 0.155  # from the midline: how far a head piece's cape reaches
BLOUSE = 0.010  # mail hangs over the cord at the waist
ROOM = 0.010  # more cloth at the elbows and the seat
FOLD = 0.007  # how deep its folds are at the hem
FLARE = 0.05  # how much a skirt widens for every metre it falls
MAIL_HEM, COAT_HEM = 0.18, 0.03  # above the knee
MAIL_SLEEVE, COAT_SLEEVE = 0.03, 0.04  # short of the elbow and of the wrist
NECK_DEEP = 0.05  # how far down that opening reaches below the neck joint
NECK_DIP = 0.05  # and how much further at the throat
NECK = (0.105, 0.088)  # the opening's radius in the mail and in the coat
BLEND = (0.12, 0.20)  # to each side of the middle, in front and behind: how gently a skirt goes from leg to leg
OVER = 0.030  # and behind, over the hem of the coat
BULGE = 0.020  # more room low in front, where the tail of his shirt pushes in a stride
UNDER = 0.035  # how far the coat runs up under the mail
EMBER = (0.060, 0.048)  # the opening's radius in the mail and in the coat
EDGE = {"mail": 0.024, "coat": 0.026}  # one triangle's side
LIFT = 0.012  # the lame's, over the mail
PICTURE = {"lining": 0.3, "strip": 1.0, "iron": 0.9, "stud": 0.9, "coat": 0.8, "cord": 1.0}
DEEP = 0.08  # above the hip joints: where the skirt starts to follow the thighs
SEAT = 0.20  # behind, the skirt lies on him this much further down before it hangs free
SKIRT = ["Front", "FrontLeft", "Left", "BackLeft", "Back", "BackRight", "Right", "FrontRight"]


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


class Shape:
    """How far inside a loose garment every point round the hero is."""

    def __init__(self, hero):
        self.hero = hero
        self.hips, self.knee = hero.joint("LeftUpperLeg"), hero.joint("LeftLowerLeg")
        self.belt = hero.joint("Hips")[2] + 0.03
        trunk = [i for i, n in enumerate(hero.names) if n in ("Hips", "Spine", "Chest") or "Leg" in n or "Skirt" in n]
        trunk = hero.weights[:, trunk].sum(1) > 0.6
        reach = hero.joint("LeftHand")[0] + 0.12
        self.corner = np.array([-reach, -0.45, self.knee[2] - 0.12])
        shape = np.ceil((np.array([reach, 0.36, hero.joint("Neck")[2] + 0.14]) - self.corner) / VOXEL).astype(int)
        points = [self.skirt(hero.at[trunk])]
        corners = hero.at[np.array(hero.faces)]
        for u, v in ((0, 0), (0, 8), (8, 0), (1, 1), (2, 1), (1, 2), (3, 3), (6, 1), (1, 6), (0, 4), (4, 0), (4, 4)):
            points.append((corners[:, 0] * (8 - u - v) + corners[:, 1] * u + corners[:, 2] * v) / 8)
        cells = np.round((np.vstack(points) - self.corner) / VOXEL).astype(int)
        cells = cells[((cells >= 0) & (cells < shape)).all(1)]
        empty = np.ones(shape, bool)
        empty[tuple(cells.T)] = False
        self.most = 0.06
        near = ndimage.distance_transform_edt(empty) * VOXEL <= SPAN + self.most
        for k in range(shape[2]):  # slice by slice: the trunk is open below
            near[:, :, k] = ndimage.binary_fill_holes(near[:, :, k])
        depth = ndimage.distance_transform_edt(np.pad(near, ((0, 0), (0, 0), (1, 1)), mode="edge"))[:, :, 1:-1]
        self.field = ndimage.gaussian_filter(depth * VOXEL - SPAN - self.most, 2.0)

    def skirt(self, at):
        """Points on a skirt that falls straight from the widest place above it."""
        turns = np.linspace(0, 2 * math.pi, 240, endpoint=False)
        ways = np.stack([np.cos(turns), np.sin(turns)], 1)
        self.middle = at[np.abs(at[:, 2] - self.hips[2]) < 0.02][:, :2].mean(0)
        far, rows = np.zeros(240), []
        for z in np.arange(self.belt - 0.04, self.corner[2] - 0.02, -VOXEL):
            ring = at[np.abs(at[:, 2] - z) < 0.012][:, :2] - self.middle
            hull = ring[ConvexHull(ring).vertices]
            a = np.vstack([hull, hull[:1]])
            edge = np.stack([a[1:, 1] - a[:-1, 1], a[:-1, 0] - a[1:, 0]], 1)
            far_here = np.full(240, 9.0)
            for n, p in zip(edge, a):  # a ray from the middle to each side of the hull
                along = ways @ n
                hit = np.where(along > 1e-9, (p @ n) / np.where(along > 1e-9, along, 1), 9.0)
                far_here = np.minimum(far_here, hit)
            far_here = ndimage.gaussian_filter1d(far_here, 6, mode="wrap")
            far = np.maximum(far + FLARE * VOXEL, far_here)
            rows.append(np.column_stack([self.middle + ways * far[:, None], np.full(240, z)]))
        return np.vstack(rows)

    def over(self, p):
        """Metres from the hero's rags out to P; below 0 inside him."""
        return -ndimage.map_coordinates(self.field, ((np.atleast_2d(p) - self.corner) / VOXEL).T, order=1, mode="nearest")

    def cast(self, start, way, gap):
        """Where a ray leaves the garment GAP thick."""
        out = np.arange(0, 0.4, 0.001)
        under = self.over(start + out[:, None] * way) < gap
        return start + way * out[np.argmin(under) - 1]


class Cut:
    """What of a garment stays: metres inside its nearest edge."""

    def __init__(self, shape):
        hero = shape.hero
        self.shape, self.knee, self.neck = shape, shape.knee[2], hero.joint("Neck")
        self.arms = {}
        for side in ("Left", "Right"):
            joints = [hero.joint(side + b) for b in ("UpperArm", "LowerArm", "Hand")]
            self.arms[side] = joints
        glow = hero.at[np.abs(hero.at[:, 2] - hero.ember + 0.02) < 0.02]
        self.ember = np.array([0.0, glow[:, 1].min(), hero.ember - hero.ember_size / 2])

    def along(self, p, one, bone, short):
        """Metres left to where a sleeve ends, SHORT of the joint past BONE."""
        a, b = one[bone], one[bone + 1]
        way = (b - a) / np.linalg.norm(b - a)
        t = (p - a) @ way
        off = np.linalg.norm(p - a - t[:, None] * way, axis=1)
        left = np.linalg.norm(b - a) - short - t
        mine = np.sign(p[:, 0]) == np.sign(a[0])
        near = (off < 0.13) & (np.abs(p[:, 0]) > np.abs(a[0]) - 0.02) | (np.abs(p[:, 0]) > np.abs(b[0]) - 0.03)
        return np.where(mine & near, left, 1.0)

    def keep(self, p, mail):
        x, y, z = p.T
        # the neck: a shallow round opening, a little lower in front, where a head piece's cape hangs close
        ahead = y - self.neck[1] - 0.01
        out = np.hypot(x, np.where(ahead < 0, 0.85, 1.0) * ahead) - NECK[0 if mail else 1]
        left = np.maximum(out, self.neck[2] - NECK_DEEP - z)
        top = self.neck[2] + (0.01 if mail else 0.0) - 0.55 * np.maximum(-ahead, 0)
        top -= NECK_DIP * np.exp(-((x / 0.075) ** 2)) * smooth(0.03, 0.07, -ahead)
        top = np.maximum(top, self.ember[2] + EMBER[0 if mail else 1] + 0.03)  # never into the ember's opening
        left = np.minimum(left, top - z)
        left = np.minimum(left, z - self.knee - (MAIL_HEM if mail else COAT_HEM))
        for one in self.arms.values():
            left = np.minimum(left, self.along(p, one, 0 if mail else 1, MAIL_SLEEVE if mail else COAT_SLEEVE))
        front = y < self.neck[1] - 0.03
        hole = np.hypot(x, z - self.ember[2]) - EMBER[0 if mail else 1]
        left = np.where(front, np.minimum(left, hole), left)
        return left


def thickness(shape, at, mail):
    """Metres over his rags. Round the neck both layers lie close, so that any head piece's cape fits over them."""
    neck = shape.hero.joint("Neck")
    out = smooth(CAPE, CAPE + 0.05, np.hypot(at[..., 0], at[..., 1] - neck[1]))
    out = np.maximum(out, 1 - smooth(shape.hero.ember + 0.01, shape.hero.ember + 0.04, at[..., 2]))
    close, full = (0.004, MAIL) if mail else (0.0, COAT)
    return close + (full - close) * out


def folds(shape, at):
    """Heavy cloth gathers under the cord and opens into shallow folds towards the hem."""
    rng = np.random.default_rng(7)
    turn = np.arctan2(at[..., 0], -(at[..., 1] - shape.middle[1]))
    wave = sum(np.sin(k * turn + rng.uniform(0, 6.28)) / math.sqrt(k) for k in (5, 8, 11, 14))
    fall = np.clip((shape.belt - 0.03 - at[..., 2]) / 0.25, 0, 1)
    rise = np.exp(-(((at[..., 2] - shape.belt - 0.06) / 0.05) ** 2)) * (np.abs(at[..., 0]) < 0.3)
    return (wave + 1) * FOLD * (fall + 0.5 * rise)


def cloth(shape, cut, mail):
    """One garment as even triangles, cut to its edges: points, faces, and its open edges in order."""
    hero = shape.hero
    grid = np.stack(np.meshgrid(*[np.arange(n) * VOXEL for n in shape.field.shape], indexing="ij"), -1) + shape.corner
    gap = thickness(shape, grid, mail)
    if mail:
        z = grid[..., 2] - shape.belt
        waist = np.exp(-(((z - 0.055) / 0.045) ** 2)) - 0.8 * np.exp(-((z / 0.022) ** 2))
        gap += BLOUSE * waist * (np.abs(grid[..., 0]) < 0.3)
    gap += folds(shape, grid)
    shoulder, elbow = hero.joint("LeftUpperArm"), hero.joint("LeftLowerArm")
    pit = (shoulder + elbow) / 2 + [-0.03, 0.03, -0.08]
    for x in (-1, 1):  # room where he bends: the points of the elbows, under the arms, and the seat
        for bend, size, room in ((elbow, 0.07, 1), (pit, 0.06, 2.2), (shape.hips + [0.03, 0.14, -0.06], 0.10, 1)):
            gap += ROOM * room * np.exp(-(((grid - bend * [x, 1, 1]) / size) ** 2).sum(-1))
    front = [0, shape.middle[1] - 0.16, shape.hips[2] - 0.06]
    gap += BULGE * np.exp(-(((grid - front) / 0.09) ** 2).sum(-1))
    if not mail:  # where its skirt runs up under the mail it lies close, or its edge comes out over the mail
        z = grid[..., 2] - shape.knee[2] - MAIL_HEM
        gap -= 0.010 * smooth(-0.01, UNDER * 0.6, z) * (grid[..., 2] < shape.belt)
    else:  # and behind, where one leg pulls it one way and one the other, the mail stands off a little more
        hem = [0, shape.middle[1] + 0.16, shape.knee[2] + MAIL_HEM + 0.05]
        gap += OVER * np.exp(-(((grid - hem) / 0.10) ** 2).sum(-1))
    at, faces, _, _ = marching_cubes(-shape.field - gap, 0.0, spacing=(VOXEL,) * 3)
    at += shape.corner
    skin = pyvista.PolyData.from_regular_faces(at, faces).smooth_taubin(30, 0.05)
    keep = cut.keep(np.asarray(skin.points), mail)
    if not mail:
        keep = np.minimum(keep, UNDER - cut.keep(np.asarray(skin.points), True))
    skin["keep"] = keep
    skin = skin.clip_scalar("keep", value=0.0, invert=False).triangulate().clean()
    parts = skin.split_bodies()
    skin = pyvista.merge([part.extract_surface(algorithm="dataset_surface") for part in parts if part.area > 0.004]).extract_surface(algorithm="dataset_surface")
    even = pyacvd.Clustering(skin.subdivide(1))
    even.cluster(int(skin.area / (EDGE["mail" if mail else "coat"] ** 2 * 0.866)))
    new = even.create_mesh().clean()
    at, faces = np.array(new.points), new.regular_faces.tolist()
    # the clusters' middles lie inside the edge: put the outermost points back on it
    rim = skin.extract_feature_edges(boundary_edges=True, feature_edges=False, manifold_edges=False)
    ends = rim.points[rim.lines.reshape(-1, 3)[:, 1:]]
    dense = np.vstack([ends[:, 0] * (1 - t) + ends[:, 1] * t for t in (0, 0.25, 0.5, 0.75)])
    runs = edges_of(faces)
    for run in runs:
        at[run] = dense[cKDTree(dense).query(at[run])[1]]
        for _ in range(2):
            at[run] = at[run] * 0.5 + (at[np.roll(run, 1)] + at[np.roll(run, -1)]) * 0.25
    return at, faces, runs


def edges_of(faces):
    return [run for run in build_coif.edges_of(faces) if len(run) > 5]


def weights_of(shape, at, near, rounds=3):
    """His own, evened out; below the hips the thighs in front, and the Skirt chains where they don't push."""
    hero = shape.hero
    w = np.array([hero.weights_at(p) for p in at])
    loose = [i for i, n in enumerate(hero.names) if n.startswith(("Skirt", "Cape", "Hair"))]
    w[:, loose] = 0
    w /= w.sum(1, keepdims=True)
    for _ in range(rounds):
        w = w * 0.4 + np.array([w[list(n)].mean(0) for n in near]) * 0.6
    turn = np.arctan2(at[:, 0], -(at[:, 1] - shape.middle[1]))
    low = shape.hips[2] - 0.10 - SEAT * (0.5 - 0.5 * np.cos(turn))
    fall = 1 - smooth(low, low + 0.16, at[:, 2])
    fall *= np.abs(at[:, 0]) < shape.hips[0] + 0.16
    skirt = np.array([skirt_weights(shape, p) for p in at])
    w = w * (1 - fall[:, None]) + skirt * fall[:, None]
    return strongest(w)


def strongest(w):
    np.put_along_axis(w, np.argsort(-w, axis=1)[:, 4:], 0.0, axis=1)
    return w / w.sum(1, keepdims=True)


def together(shape, at, w, tree, over):
    """Under the mail the coat's skirt moves exactly as the mail over it does, or its upper edge comes through."""
    far, near = tree.query(at, k=3)
    share = 1 / (far + 1e-4)
    same = (over[near] * (share / share.sum(1, keepdims=True))[..., None]).sum(1)
    under = ((1 - smooth(0.02, 0.05, far[:, 0])) * (at[:, 2] < shape.belt))[:, None]
    return strongest(w * (1 - under) + same * under)


def skirt_weights(shape, p):
    names, w = shape.hero.names, np.zeros(len(shape.hero.names))
    turn = math.atan2(p[0], -(p[1] - shape.middle[1])) % (2 * math.pi)  # 0 in front, a quarter at his left
    front = 0.5 + 0.5 * math.cos(turn)
    deep = smooth(0.0, 0.14, shape.hips[2] + DEEP - p[2])
    legs = deep * (0.85 + 0.10 * smooth(0.05, 0.5, front))
    blend = BLEND[0] * front + BLEND[1] * (1 - front)
    left = smooth(-blend, blend, p[0])
    w[names.index("LeftUpperLeg")] = legs * left
    w[names.index("RightUpperLeg")] = legs * (1 - left)
    top, low = (shape.hero.joint("SkirtFront%d" % n)[2] for n in (1, 2))
    t = np.clip((top - p[2]) / (top - low), -0.2, 1.99)
    rest = (1 - legs) * smooth(-0.2, 0.25, t)
    w[names.index("Hips")] += 1 - legs - rest
    for i, way in enumerate(SKIRT):
        k = 1 - abs((turn - i * math.pi / 4 + math.pi) % (2 * math.pi) - math.pi) / (math.pi / 4)
        if k > 0:
            j = int(max(t, 0))
            f = max(t, 0) - j
            w[names.index("Skirt%s%d" % (way, j + 1))] += rest * k * (1 - f)
            w[names.index("Skirt%s%d" % (way, j + 2))] += rest * k * f
    return w


class Plate:
    """One lame: a stiff curved plate from beside the collar over the point of the shoulder."""

    ROWS, COLUMNS = 9, 11

    def __init__(self, shape, side):
        joint = shape.hero.joint(side + "UpperArm")
        self.sign = 1 if joint[0] > 0 else -1
        self.heart = joint + [-0.03 * self.sign, 0.0, -0.05]
        self.around, self.wide = (-0.42, 1.18), 0.66  # radians: from the collar down over the arm, and to each side
        far = np.zeros((self.ROWS, self.COLUMNS))
        for i in range(self.ROWS):
            for j in range(self.COLUMNS):
                way = self.way(i / (self.ROWS - 1), j / (self.COLUMNS - 1) * 2 - 1)
                p = shape.cast(self.heart, way, MAIL)
                far[i, j] = np.linalg.norm(p - self.heart)
        round_ = np.minimum(ndimage.gaussian_filter(far, 2.0, mode="nearest"), np.median(far))
        self.far = np.maximum(np.minimum(far, np.median(far) * 1.15), round_)  # iron is rounder than a shoulder
        self.far = ndimage.gaussian_filter(self.far, 1.2, mode="nearest") 
        tucked = smooth(0.0, 0.3, np.linspace(0, 1, self.ROWS))[:, None]  # its inner edge goes under the cape
        self.far += LIFT * tucked - (MAIL - 0.007) * (1 - tucked)

    def way(self, u, v):
        a, b = self.around[0] + (self.around[1] - self.around[0]) * u, self.wide * v * (0.9 + 0.25 * math.sin(math.pi * u))
        return np.array([math.sin(a) * math.cos(b) * self.sign, math.sin(b), math.cos(a) * math.cos(b)])

    def at(self, u, v, lift=0.0):
        r = ndimage.map_coordinates(self.far, [[u * (self.ROWS - 1)], [(v + 1) / 2 * (self.COLUMNS - 1)]], order=1,
                                    mode="nearest")[0]
        return self.heart + self.way(u, v) * (r + lift)

    def patch(self, build, us, vs, stuff, lift=0.0, foot=-0.007):
        """A piece of the plate with its edges turned down."""
        us, vs = np.asarray(us), np.asarray(vs)
        us, vs = np.r_[us[0], us, us[-1]], np.r_[vs[0], vs, vs[-1]]
        n, m = len(us), len(vs)
        rows = [[self.at(u, v, foot if i in (0, n - 1) or j in (0, m - 1) else lift) for j, v in enumerate(vs)]
                for i, u in enumerate(us)]
        first = build.points(rows)
        quads = [[first + i * m + j, first + (i + 1) * m + j, first + (i + 1) * m + j + 1, first + i * m + j + 1]
                 for i in range(n - 1) for j in range(m - 1)]
        build.add(quads if self.sign > 0 else [q[::-1] for q in quads], stuff)
        if stuff == "iron":  # seen from below when he lifts his arm
            low = build.points(build.at[first:first + n * m])
            under = [[v - first + low for v in q] for q in quads]
            build.add([q[::-1] for q in under] if self.sign > 0 else under, "lining")

    def stud(self, build, u, v, lift):
        q, out = self.at(u, v, lift), self.way(u, v)
        side = np.cross(out, [0, 1.0, 0])
        side /= np.linalg.norm(side)
        up = np.cross(out, side)
        ring = [q + (side * math.cos(a) + up * math.sin(a)) * 0.006 for a in np.arange(6) * math.pi / 3]
        first = build.points(ring + [q + out * 0.0035])
        build.add([[first + i, first + (i + 1) % 6, first + 6] for i in range(6)], "stud")

    def build(self, build):
        start = len(build.at)
        self.patch(build, np.linspace(0, 1, 8), np.linspace(-1, 1, 9), "iron")
        self.patch(build, (0.80, 0.90, 1.015), np.linspace(-1.02, 1.02, 9), "strip", 0.004, -0.004)  # the trim
        for v in np.linspace(-0.85, 0.85, 6):
            self.stud(build, 0.905, v, 0.004)
        for v in (-0.55, 0.55):
            self.stud(build, 0.10, v, 0.0)
        return range(start, len(build.at))


def inside(shape, build, at, faces, first):
    """The coat's skirt seen from within, when a leg throws it up or a slit opens."""
    below = [f for f in faces if at[f][:, 2].max() < shape.belt - 0.1]
    used = np.unique(below)
    out = np.zeros((len(at), 3))
    for f in faces:
        out[f] += np.cross(at[f[1]] - at[f[0]], at[f[2]] - at[f[0]])
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    new = dict(zip(used, range(build.points(at[used] - out[used] * 0.004), len(build.at))))
    build.add([[new[v] for v in f[::-1]] for f in below], "coat")


def cord(shape, build):
    """The cord that closes the mail at the waist: a ring, a knot and two ends."""
    n, sides, thick, ring = 44, 5, 0.0105, []
    for j in range(n):
        a = 2 * math.pi * j / n
        way = np.array([math.sin(a), -math.cos(a), 0.0])
        ring.append(shape.cast(np.array([*shape.middle, shape.belt]), way, MAIL - 0.8 * BLOUSE + 0.004))
    start = len(build.at)
    tube(build, np.array(ring), thick, sides, closed=True)
    knot = ring[4] + (ring[4] - np.array([*shape.middle, shape.belt])) * 0.03
    turns = np.linspace(0, 2 * math.pi, 7)[:-1]
    tube(build, knot + np.stack([np.cos(turns) * 0.009, np.zeros(6) - 0.004, np.sin(turns) * 0.014], 1), 0.010, 5, True)
    for long, lean in ((0.13, 0.012), (0.095, -0.014)):
        line = []
        for t in np.linspace(0, 1, 5):
            z = shape.belt - 0.008 - long * t
            way = np.array([knot[0] + lean * t, knot[1], 0]) - [*shape.middle, 0]
            way /= np.linalg.norm(way)
            line.append(shape.cast(np.array([*shape.middle, z]), way, MAIL + 0.008))
        tube(build, np.array(line), 0.008, 5, False)
    return range(start, len(build.at))


def tube(build, line, thick, sides, closed):
    n = len(line)
    ahead = np.roll(line, -1, 0) - np.roll(line, 1, 0) if closed else np.gradient(line, axis=0)
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    side = np.cross(ahead, [0.05, 0.1, 1.0] if abs(ahead[0][2]) < 0.8 else [1.0, 0.2, 0])
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    up = np.cross(ahead, side)
    ring = [side * math.cos(a) * thick + up * math.sin(a) * thick for a in np.arange(sides) * 2 * math.pi / sides]
    first = build.points(np.stack([line + r for r in ring], 1))
    for i in range(n if closed else n - 1):
        k = (i + 1) % n
        build.add([[first + i * sides + j, first + i * sides + (j + 1) % sides, first + k * sides + (j + 1) % sides,
                    first + k * sides + j] for j in range(sides)], "cord")
    if not closed:
        build.add([[first + (n - 1) * sides + j for j in range(sides)]], "cord")


def island(shape, cut, p, stuff):
    """Which flat piece a face of cloth is cut as: front, back, or a sleeve's outer or inner half."""
    if stuff not in ("mail", "coat"):
        return 0
    side = 1 if p[0] > 0 else -1
    a, b, c = cut.arms["Left" if side > 0 else "Right"]
    if (p - a) @ (b - a) / np.linalg.norm(b - a) > 0.02 - 0.15 * (p[2] < a[2] - 0.05) and abs(p[0]) > abs(a[0]) - 0.0 \
            and p[2] > shape.belt + 0.1:
        return 10 * side + (1 if p[1] < a[1] + (c - a)[1] * max(0.0, (abs(p[0]) - abs(b[0])) / abs(c[0] - b[0])) else 2)
    return 3 if p[1] < shape.middle[1] - 0.01 else 4


def level(me, cut):
    """Turn every flat piece so that rows of rings run level round the body, and round the arm on a sleeve."""
    count = len(me.vertices)
    at = np.empty(count * 3)
    me.vertices.foreach_get("co", at)
    at = at.reshape(-1, 3)
    whole = list(range(len(me.polygons)))

    def root(i):
        while whole[i] != i:
            whole[i] = whole[whole[i]]
            i = whole[i]
        return i

    cuts = {frozenset(e.vertices) for e in me.edges if e.use_seam}
    beside = {}
    for p in me.polygons:
        for e in p.edge_keys:
            if frozenset(e) in cuts:
                continue
            if e in beside:
                whole[root(p.index)] = root(beside[e])
            beside[e] = p.index
    pieces = {}
    for p in me.polygons:
        pieces.setdefault(root(p.index), []).extend(p.loop_indices)
    data = me.uv_layers[0].data
    for loops in pieces.values():
        p = np.array([at[me.loops[k].vertex_index] for k in loops])
        uv = np.array([data[k].uv for k in loops])
        middle = p.mean(0)
        a, b, c = cut.arms["Left" if middle[0] > 0 else "Right"]
        way = np.array([0, 0, 1.0])
        if abs(middle[0]) > abs(b[0]) - 0.02 and middle[2] > cut.shape.belt:
            way = b - c
        elif abs(middle[0]) > abs(a[0]):
            way = a - b
        slope = np.linalg.lstsq(np.column_stack([uv, np.ones(len(uv))]), p @ way, rcond=None)[0]
        turn = math.pi / 2 - math.atan2(slope[1], slope[0])
        c, s = math.cos(turn), math.sin(turn)
        for k, new in zip(loops, uv @ np.array([[c, s], [-s, c]])):
            data[k].uv = new


def neighbours(count, faces):
    near = [set() for _ in range(count)]
    for f in faces:
        for i, v in enumerate(f):
            near[v].update((f[i - 1], f[(i + 1) % len(f)]))
    return near


def along_of(shape, cut, at):
    """For the quilting: which padded channel, counted round the body or the arm, and how many go round."""
    out = np.zeros((len(at), 2))
    for i, p in enumerate(at):
        _, b, c = cut.arms["Left" if p[0] > 0 else "Right"]
        if abs(p[0]) > abs(b[0]) - 0.09 and p[2] > shape.belt + 0.02:
            way = (c - b) / np.linalg.norm(c - b)
            q = p - b - way * ((p - b) @ way)
            side = np.cross(way, [0, 0, 1.0])
            out[i] = math.atan2(q @ np.cross(side, way), q @ side), 8
        else:
            mid = shape.middle if p[2] < shape.belt else cut.neck[:2]
            out[i] = math.atan2(p[0] - mid[0], -(p[1] - mid[1])), 28 if p[2] < shape.belt else 10
    out[:, 0] *= out[:, 1] / (2 * math.pi)
    return out


if __name__ == "__main__":
    source, target = sys.argv[1:3]
    hero = Hero(source)
    shape = Shape(hero)
    cut, build = Cut(shape), Build()
    weights, spans = [], []
    for stuff in ("coat", "mail"):
        at, faces, runs = cloth(shape, cut, stuff == "mail")
        first = build.points(at)
        build.add(faces, stuff, first)
        back = (0.016, 0.006) if stuff == "mail" else (0.05, 0.004)
        for run in runs:
            build.turn_in([first + v for v in run], back)
        if stuff == "coat":
            inside(shape, build, at, faces, first)
        spans.append((first, len(build.at)))
    for first, last in spans:
        faces = [[v - first for v in f] for f in build.faces if first <= min(f) and max(f) < last]
        weights.append(weights_of(shape, np.array(build.at[first:last]), neighbours(last - first, faces)))
    mail_tree, mail_w = cKDTree(np.array(build.at[spans[1][0]:spans[1][1]])), weights[1]
    weights[0] = together(shape, np.array(build.at[spans[0][0]:spans[0][1]]), weights[0], mail_tree, mail_w)
    ring = cord(shape, build)
    weights.append(mail_w[mail_tree.query(np.array([build.at[i] for i in ring]))[1]])
    for side in ("Left", "Right"):
        iron = Plate(shape, side).build(build)
        w = np.zeros((len(iron), len(hero.names)))
        w[:, hero.names.index(side + "ShoulderHalf")] = 1
        weights.append(w)
    at = np.array(build.at)
    kinds_of = [island(shape, cut, at[f].mean(0), s) for f, s in zip(build.faces, build.stuff)]
    seen = {}
    for f, k, s in zip(build.faces, kinds_of, build.stuff):
        for i, v in enumerate(f):
            seen.setdefault(frozenset((f[i - 1], v)), set()).add((k, s))
    build.seams = {e for e, ks in seen.items() if len(ks) > 1}
    print("ember at %.3f" % cut.ember[2])
    ob, kinds = to_mesh(hero, build, np.vstack(weights), "Chest_" + NAME, lambda me: level(me, cut), PICTURE)
    mail_paint.SIZE = int(os.environ.get("EMBER_TEX", 4096))
    mail_paint.paint(ob, kinds, NAME.lower(), (shape.knee[2] + 0.24, 0.24), saved=mail_paint.SIZE // 2, along=along_of(shape, cut, at))
    export(target)
    ob.data.calc_loop_triangles()
    print("%s: %d triangles; hems %.0f and %.0f mm above the knee" % (
        os.path.basename(target), len(ob.data.loop_triangles),
        1000 * (at[spans[1][0]:spans[1][1], 2].min() - shape.knee[2]), 1000 * (at[:, 2].min() - shape.knee[2])))
