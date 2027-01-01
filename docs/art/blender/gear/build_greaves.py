"""Build the Riveted Greaves (Plate, band 2, Boots slot): a padded legging in a turned shoe, an iron plate on the shin.

  python build_greaves.py HERO_merged.glb OUT.glb

Look, coverage and limits: docs/design/gear/armour.md, sections 2, 8, 9 and 10. Both legs of the hero are laid over
each other (his rags are torn differently left and right), one leg is built over the larger of the two and then
mirrored, so both share one picture and get twice the detail. Everything above the shoe is rigid to LowerLeg: iron
must not bend, and padding strapped under it does not either. The shoe is his old boot drawn close to the ankle.
Needs the same modules as build_hauberk.py; about 20 s. Units are metres, Z up, the hero faces -Y.
"""
import math
import os
import sys

import bpy
import numpy as np
import pyacvd
import pyvista
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy import ndimage
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_coif  # noqa: E402
import mail_paint  # noqa: E402
from build_coif import Build, Hero, export, to_mesh  # noqa: E402
from build_hauberk import neighbours, smooth, strongest  # noqa: E402

NAME = "Riveted_Greaves"
HOSE = (0.008, 0.004)  # how far above the knee the hose reaches, and how far off his skin it lies
TOP, TOP_BEHIND = 0.040, 0.062  # below the knee: the legging's upper edge in front, and behind, where the calf folds
PAD = 0.010  # padding over the skin
ROLL = 0.006  # how far its upper edge bulges, a stuffed roll the iron hangs on
AROUND, DOWN = 16, 6  # columns and rows of the legging
IRON_TOP, IRON_SIDE = 0.052, 0.030  # the plate starts here below the knee, and this much lower at its sides
IRON_LOW = (0.058, 0.040)  # and ends this far above the ankle: over the instep, and at its sides
WRAP = 1.95  # how far round it reaches to each side, in radians
OFF = 0.0055  # iron over what lies under it
RIDGE = 0.012  # how far the keel down its middle stands out: one side of it catches the light
BAND = 0.045  # the riveted strip along its lower edge
STUD = 0.006
STRAPS = (0.30, 0.68)  # where the two straps lie, as a share of the way down the plate
STRAP = 0.030
SOLE = 0.013  # how thick the shoe's sole looks: a darker edge that stands out a little
WELT = 0.0025
SLIM = (0.14, 0.10)  # how much narrower and lower than his old boot the shoe's toe is
THONG = (0.026, 0.006)  # a strap round the ankle: its height above the joint behind, and how much higher in front
COLLAR = 0.085  # above the ankle: the shoe's upper edge, under the plate
VOXEL = 0.003
SPAN = 0.018  # holes and folds in the old boot smaller than this are closed
SHOE_EDGE = 0.025  # one triangle's side
PICTURE = {"lining": 0.3, "iron": 1.0, "strip": 1.0, "stud": 0.7, "hide": 0.75, "pad": 0.7, "strap": 0.8, "hose": 0.5}


class Leg:
    """His left leg with the right one laid over it, and how far out it reaches in every direction."""

    def __init__(self, hero):
        self.hero = hero
        self.knee, self.ankle = hero.joint("LeftLowerLeg"), hero.joint("LeftFoot")
        at = np.vstack([hero.at, hero.at * [-1, 1, 1]])
        faces = np.array(hero.faces)
        faces = np.vstack([faces, faces[:, ::-1] + len(hero.at)])
        low = (at[faces][:, :, 2] < self.knee[2] + 0.14).all(1) & (at[faces][:, :, 0] > 0.02).all(1)
        self.at, self.faces = at, faces[low]
        self.tree = BVHTree.FromPolygons(at.tolist(), self.faces.tolist())
        self.hip = hero.joint("LeftUpperLeg")
        self.long = self.knee[2] - self.ankle[2]

    def middle(self, t):
        return self.knee + (self.ankle - self.knee) * (t / self.long)

    def way(self, a):
        """A direction: 0 ahead, a quarter turn to the outer side of the leg."""
        return np.array([math.sin(a), -math.cos(a), 0.0])

    def reach(self, t, a):
        """Metres from the leg's axis to his skin, and to the outermost of his rags."""
        start, way = Vector(self.middle(t)), Vector(self.way(a))
        near, far = self.tree.ray_cast(start, way, 0.2), self.tree.ray_cast(start + way * 0.2, -way, 0.2)
        return near[3] if near[0] else 0.0, 0.2 - far[3] if far[0] else 0.0


class Legging:
    """The padding as a radius for every depth below the knee and every direction."""

    DEPTHS, TURNS = 60, 72

    def __init__(self, leg):
        self.leg = leg
        depths = np.linspace(0.0, leg.long, self.DEPTHS)
        turns = np.arange(self.TURNS) * 2 * math.pi / self.TURNS
        both = np.array([[leg.reach(t, a) for a in turns] for t in depths])
        skin, rags = both[..., 0], both[..., 1]
        # a ray through a gap between skin and boot finds the boot: a leg is smooth, so take its usual width
        skin = np.minimum(skin, ndimage.median_filter(np.hstack([skin] * 3), 9)[:, self.TURNS:-self.TURNS])
        self.skin = ndimage.gaussian_filter(skin, (2.0, 3.0), mode=("nearest", "wrap"))
        rim = np.array([self.top(a) for a in turns])
        # so far down his trousers are still drawn in there: covers.py, TUCKED and the triangles that reach past it
        edge = np.array([np.interp(r + np.linspace(0, 0.055, 12), depths, rags[:, j]).max() for j, r in enumerate(rim)])
        edge = ndimage.gaussian_filter1d(np.maximum(edge, ndimage.maximum_filter1d(edge, 5, mode="wrap")), 3, mode="wrap")
        out = self.skin + PAD
        over = edge + 0.004 - np.array([np.interp(r, depths, out[:, j]) for j, r in enumerate(rim)])
        fade = 1 - smooth(0.05, 0.14, depths[:, None] - rim[None])  # round his trousers at the top, close below
        self.out = out + np.maximum(over, 0) * fade
        self.depths = depths

    def top(self, a):
        return TOP + (TOP_BEHIND - TOP) * (0.5 - 0.5 * math.cos(a)) ** 1.5

    def read(self, field, t, a):
        i = np.clip(t / self.leg.long, 0, 1) * (self.DEPTHS - 1)
        j = (a / (2 * math.pi) * self.TURNS) % self.TURNS
        whole = np.hstack([field, field[:, :1]])
        return ndimage.map_coordinates(whole, [[i], [j]], order=1, mode="nearest")[0]

    def at(self, t, a, lift=0.0):
        return self.leg.middle(t) + self.leg.way(a) * (self.read(self.out, t, a) + lift)

    def build(self, build):
        turns = np.arange(AROUND) * 2 * math.pi / AROUND + math.pi  # the picture is cut down the back
        low = self.leg.long - COLLAR + 0.02  # down into the shoe
        rows = []
        for down, lift in ((0.018, -0.016), (0.002, -0.009), (0.0, -0.001), (0.006, ROLL), (0.015, ROLL * 0.9), (0.023, 0.0)):
            rows.append([self.at(self.top(a) + down, a, lift) for a in turns])
        for share in np.linspace(0, 1, DOWN)[1:]:
            rows.append([self.at(self.top(a) + 0.023 + (low - self.top(a) - 0.023) * share, a) for a in turns])
        first, n = build.points(rows), AROUND
        for i in range(len(rows) - 1):
            build.add([[first + i * n + j, first + i * n + (j + 1) % n, first + (i + 1) * n + (j + 1) % n,
                        first + (i + 1) * n + j][::-1] for j in range(n)], "lining" if i == 0 else "pad")
        build.seam([first + i * n for i in range(len(rows))])
        build.seam([first + n + j for j in range(n)] + [first + n])
        return range(first, len(build.at))


class Plate:
    """The greave: one curved plate, rounder than the leg, with a low keel down its middle."""

    ROWS, COLUMNS = 24, 41

    def __init__(self, legging, shoe):
        self.legging, self.leg = legging, legging.leg
        turns = np.linspace(-WRAP, WRAP, self.COLUMNS)
        self.far = np.zeros((self.ROWS, self.COLUMNS))
        for i in range(self.ROWS):
            for j, a in enumerate(turns):
                t = self.depth(i / (self.ROWS - 1), a)
                self.far[i, j] = legging.read(legging.out, t, a)
        under = self.far.copy()
        near = cKDTree(shoe)
        for i in range(self.ROWS):  # and clear of the shoe's collar
            for j, a in enumerate(turns):
                t = self.depth(i / (self.ROWS - 1), a)
                p = self.leg.middle(t) + self.leg.way(a) * under[i, j]
                found = shoe[near.query_ball_point(p, 0.022)]
                if len(found):
                    under[i, j] = max(under[i, j], ((found - self.leg.middle(t)) @ self.leg.way(a)).max())
        even = ndimage.gaussian_filter(under, (3.0, 5.0), mode="nearest")
        short = ndimage.gaussian_filter(np.maximum(under - even, 0), (3.0, 5.0), mode="nearest")
        self.far = np.maximum(even + short * 1.5, under) + OFF
        self.far = ndimage.gaussian_filter(self.far, (1.5, 1.5), mode="nearest")
        self.far = np.maximum(self.far, under + OFF)  # evened out, its corners had sunk into the padding
        self.far += RIDGE * np.clip(1 - np.abs(turns) / 0.7, 0, 1)[None]

    def depth(self, u, a):
        side = (abs(a) / WRAP) ** 2
        top = IRON_TOP + IRON_SIDE * side + 0.010 * side**5  # its corners are rounded off
        low = self.leg.long - IRON_LOW[0] + (IRON_LOW[0] - IRON_LOW[1]) * side
        return top + (low - top) * u

    def at(self, u, a, lift=0.0):
        r = ndimage.map_coordinates(self.far, [[u * (self.ROWS - 1)], [(a / WRAP + 1) / 2 * (self.COLUMNS - 1)]],
                                    order=1, mode="nearest")[0]
        return self.leg.middle(self.depth(u, a)) + self.leg.way(a) * (r + lift)

    def patch(self, build, us, turns, stuff, lift, foot):
        """A piece of the plate, its edges turned down to FOOT."""
        us, turns = np.r_[us[0], us, us[-1]], np.r_[turns[0], turns, turns[-1]]
        n, m = len(us), len(turns)
        rows = [[self.at(u, a, foot if i in (0, n - 1) or j in (0, m - 1) else lift) for j, a in enumerate(turns)]
                for i, u in enumerate(us)]
        first = build.points(rows)
        build.add([[first + i * m + j, first + (i + 1) * m + j, first + (i + 1) * m + j + 1, first + i * m + j + 1]
                   for i in range(n - 1) for j in range(m - 1)
                   if i not in (0, n - 2) or j not in (0, m - 2)], stuff)  # at a corner three points are one

    def stud(self, build, u, a, lift, size=STUD):
        q, out = self.at(u, a, lift), self.leg.way(a)
        side, up = np.cross([0, 0, 1.0], out), np.array([0, 0, 1.0])
        ring = [q + (side * math.cos(b) + up * math.sin(b)) * size for b in np.arange(6) * math.pi / 3]
        first = build.points(ring + [q + out * size * 0.6])
        build.add([[first + i, first + (i + 1) % 6, first + 6] for i in range(6)], "stud")

    def build(self, build):
        keel = np.array([0.0, 0.3, 0.7, 1.1, 1.5, WRAP])  # more would be wasted, fewer and the padding's corners come through
        turns = np.r_[-keel[:0:-1], keel]
        self.patch(build, np.linspace(0, 1, 5), turns, "iron", 0.0, -0.007)
        tall = self.depth(1, 0) - self.depth(0, 0)
        self.patch(build, np.array([1 - BAND / tall, 1 - BAND / tall / 2, 1.012]), turns * 1.01, "strip", 0.0035, -0.003)
        for a in np.linspace(-0.87, 0.87, 7) * WRAP:
            self.stud(build, 1 - BAND / tall / 2, a, 0.0035)
        for share in STRAPS:
            self.strap(build, share, tall)

    def strap(self, build, share, tall):
        """Hide round the calf from one side of the plate to the other, riveted on, buckled on the outer side."""
        half = STRAP / 2 / tall
        back = np.arange(AROUND) * 2 * math.pi / AROUND  # over the padding's own corners, or it comes through
        back = back[(back > WRAP + 0.1) & (back < 2 * math.pi - WRAP - 0.1)]
        turns = np.r_[WRAP - 0.28, WRAP - 0.04, back, 2 * math.pi - WRAP + 0.04, 2 * math.pi - WRAP + 0.28]
        rows = []
        for w, lift in ((-1, -0.001), (-0.85, 0.0045), (0.85, 0.0045), (1, -0.001)):
            row = []
            for a in turns:
                behind = a if a <= math.pi else a - 2 * math.pi
                u = share + w * half
                if abs(behind) <= WRAP:
                    row.append(self.at(u, behind, lift + 0.001))
                    continue
                t = self.depth(u, WRAP)  # level round the calf, from iron down onto the padding
                down = smooth(0.0, 0.35, abs(behind) - WRAP)
                edge = np.linalg.norm(self.at(u, math.copysign(WRAP, behind)) - self.leg.middle(t))
                r = edge * (1 - down) + self.legging.read(self.legging.out, t, a) * down
                row.append(self.leg.middle(t) + self.leg.way(a) * (r + lift))
            rows.append(row)
        first, n = build.points(rows), len(turns)
        build.add([[first + i * n + j, first + (i + 1) * n + j, first + (i + 1) * n + j + 1, first + i * n + j + 1]
                   for i in range(3) for j in range(n - 1)], "strap")
        self.stud(build, share, -WRAP + 0.2, 0.0045, 0.006)
        self.buckle(build, share, WRAP - 0.21, half)

    def buckle(self, build, u, a, half):
        """A plain iron frame, a little taller than the strap, with its tongue."""
        wide = 0.15
        outer = [(-1.3, -1.0), (1.3, -1.0), (1.3, 1.0), (-1.3, 1.0)]
        rings = []
        for size, lift in ((1.0, 0.002), (0.92, 0.0095), (0.62, 0.0095), (0.55, 0.003)):
            rings.append([self.at(u + x * half * size, a + y * wide * size, lift) for x, y in outer])
        first = build.points(rings)
        build.add([[first + i * 4 + j, first + i * 4 + (j + 1) % 4, first + (i + 1) * 4 + (j + 1) % 4,
                    first + (i + 1) * 4 + j] for i in range(3) for j in range(4)], "stud")


def shoe_of(legging):
    """The old boot without its holes, its top drawn in round the ankle: points, faces and the upper edge."""
    leg = legging.leg
    collar = leg.ankle[2] + COLLAR
    used = np.unique(leg.faces)
    foot = leg.at[used][leg.at[used][:, 2] < collar + 0.04]
    corner = foot.min(0) - 0.05
    shape = np.ceil((foot.max(0) + 0.05 - corner) / VOXEL).astype(int)
    points, corners = [], leg.at[leg.faces]
    corners = corners[corners[:, :, 2].min(1) < collar + 0.04]
    for u in range(9):
        for v in range(9 - u):
            points.append((corners[:, 0] * (8 - u - v) + corners[:, 1] * u + corners[:, 2] * v) / 8)
    cells = np.round((np.vstack(points) - corner) / VOXEL).astype(int)
    cells = cells[((cells >= 0) & (cells < shape)).all(1)]
    empty = np.ones(shape, bool)
    empty[tuple(cells.T)] = False
    near = ndimage.distance_transform_edt(empty) * VOXEL <= SPAN
    for k in range(shape[2]):
        near[:, :, k] = ndimage.binary_fill_holes(near[:, :, k])
    depth = ndimage.distance_transform_edt(near) * VOXEL - SPAN
    field = ndimage.gaussian_filter(depth, 2.2)
    at, faces, _, _ = marching_cubes(-field, 0.002, spacing=(VOXEL,) * 3)  # 2 mm inside the old boot
    at += corner
    skin = pyvista.PolyData.from_regular_faces(at, faces).smooth_taubin(40, 0.05)
    at = np.array(skin.points)
    for i in np.flatnonzero(at[:, 2] > leg.ankle[2] - 0.01):  # drawn in round the ankle
        t = leg.knee[2] - at[i, 2]
        t *= leg.long / (leg.knee[2] - leg.ankle[2])
        off = at[i] - leg.middle(t)
        far = math.hypot(off[0], off[1])
        a = math.atan2(off[0], -off[1])
        close = legging.read(legging.out, min(t, leg.long), a) + 0.003
        pull = smooth(leg.ankle[2] + 0.005, collar - 0.015, at[i, 2])
        at[i, :2] += off[:2] / far * (min(close, far + 0.004) - far) * pull
    skin.points = at
    low = foot[:, 2].min()
    at[:, 2] = np.maximum(at[:, 2], foot[:, 2].min())
    ahead = smooth(0.0, 0.10, leg.ankle[1] - at[:, 1])  # a slimmer, lower toe: the iron leads, not the shoe
    line = (foot[:, 0].max() + foot[:, 0].min()) / 2
    at[:, 0] += (line - at[:, 0]) * SLIM[0] * ahead
    at[:, 2] = low + (at[:, 2] - low) * (1 - SLIM[1] * ahead)
    front = skin.points[:, 1] - leg.ankle[1]
    skin["keep"] = collar + np.clip(-front, -0.03, 0.05) * 0.25 - at[:, 2]  # a little higher over the instep
    skin = skin.clip_scalar("keep", value=0.0, invert=False).triangulate().clean()
    skin = max(skin.split_bodies(), key=lambda p: p.area).extract_surface(algorithm="dataset_surface").triangulate()
    low = at[:, 2].min()
    even = pyacvd.Clustering(skin.subdivide(1))
    even.cluster(int(skin.area / (SHOE_EDGE**2 * 0.866)))
    new = even.create_mesh().clean()
    at, faces = np.array(new.points), new.regular_faces.tolist()
    # the clusters' middles lie inside the edge of the sole: back onto it, and out a little
    edge = at[:, 2] < low + 0.006
    at[edge, 2] = low
    middle = at[edge][:, :2].mean(0)
    for i in np.flatnonzero((at[:, 2] >= low + 0.001) & (at[:, 2] < low + SOLE)):
        off = at[i, :2] - middle
        at[i, :2] += off / np.linalg.norm(off) * WELT
    run = max(build_coif.edges_of(faces), key=len)
    for _ in range(3):
        at[run] = at[run] * 0.5 + (at[np.roll(run, 1)] + at[np.roll(run, -1)]) * 0.25
    return at, faces, run


def thong(build, leg, at, faces):
    """A hide strap round the ankle under the iron, over the shoe: its points and the shoe's points they lie on."""
    tree = BVHTree.FromPolygons(at.tolist(), faces)
    n, rows = 16, []
    for w, lift in ((-1, -0.001), (-0.8, 0.0055), (0.8, 0.0055), (1, -0.001)):
        for a in np.arange(n) * 2 * math.pi / n + math.pi:
            z = leg.ankle[2] + THONG[0] + THONG[1] * (0.5 + 0.5 * math.cos(a)) + w * 0.010
            start = leg.middle(leg.long + leg.ankle[2] - z)
            way = leg.way(a)
            hit = tree.ray_cast(Vector(start), Vector(way))[3]
            rows.append(start + way * (hit + lift))
    first = build.points(rows)
    for i in range(3):
        build.add([[first + i * n + j, first + i * n + (j + 1) % n, first + (i + 1) * n + (j + 1) % n,
                    first + (i + 1) * n + j] for j in range(n)], "strap")
    build.seam([first + i * n for i in range(4)])
    return range(first, len(build.at)), cKDTree(at).query(np.array(rows), k=3)[1]


def hose(build, leg, legging):
    """Close wool hose behind the knee: there one of his trouser legs is torn off above the boot."""
    n, rows = 14, []
    def lift(a, k):  # in front his trousers lie right on the kneecap and are whole: there it stays inside his leg
        behind = smooth(0.2, 0.55, 0.5 - 0.5 * math.cos(a))
        return -0.022 + (HOSE[1] + 0.022) * behind if k < 4 else -0.022

    for k, up in enumerate(np.linspace(-TOP_BEHIND - 0.03, HOSE[0], 5)):
        ring = []
        for a in np.arange(n) * 2 * math.pi / n + math.pi:
            start = leg.knee + [0, 0, up] + (leg.hip - leg.knee) * [1, 1, 0] * max(up, 0) / (leg.hip - leg.knee)[2]
            if up < 0:
                start = leg.middle(-up)
            hit = leg.tree.ray_cast(Vector(start), Vector(leg.way(a)), 0.2)[3]
            ring.append([start, hit or 0.0])
        far = np.array([h for _, h in ring])
        even = ndimage.gaussian_filter1d(far, 0.8, mode="wrap")
        rows += [s + leg.way(a) * (max(f, e) / math.cos(math.pi / n) ** 0.5 + lift(a, k)) for (s, _), f, e, a in zip(
            ring, far, even, np.arange(n) * 2 * math.pi / n + math.pi)]
    first = build.points(rows)
    for i in range(4):
        build.add([[first + i * n + j, first + i * n + (j + 1) % n, first + (i + 1) * n + (j + 1) % n,
                    first + (i + 1) * n + j] for j in range(n)], "hose")
    build.seam([first + i * n for i in range(5)])
    return range(first, len(build.at))


def marks(leg, low):
    """For the painter: how light and how high the shoe is at its seams and sole, and the iron along its keel."""
    def draw(kind, at):
        if kind == "iron":  # the keel is worn bare, and falls off to both sides
            t = leg.knee[2] - at[:, 2]
            off = np.abs(at[:, 0] - leg.knee[0] - (leg.ankle[0] - leg.knee[0]) * t / leg.long)
            off = np.where(at[:, 1] < leg.knee[1], off, 1.0)
            return 1 + 0.55 * np.exp(-((off / 0.005) ** 2)), 0.004 * np.clip(1 - off / 0.02, 0, 1)
        off, ahead = at[:, 0] - leg.ankle[0], leg.ankle[1] - at[:, 1]
        up = at[:, 2] - low
        sole = up < SOLE
        line = np.exp(-(((up - SOLE) / 0.0022) ** 2))
        seam = np.exp(-((off / 0.0018) ** 2)) * (ahead > 0.02) * (ahead < 0.13) * (up > 0.03)
        stitch = (np.abs(off) < 0.007) * (np.sin(ahead / 0.011 * 2 * math.pi) > 0.55) * (ahead > 0.02) * (ahead < 0.13) * (up > 0.03)
        folds = np.cos((ahead - 0.105) / 0.013 * 2 * math.pi) * np.exp(-(((ahead - 0.105) / 0.022) ** 2)) * (up > 0.02)
        tone = np.where(sole, 0.8, 1.0) * (1 - 0.7 * line) * (1 - 0.65 * seam) * (1 + 0.45 * stitch) * (1 - 0.08 * folds)
        return tone, -0.0015 * line - 0.0012 * seam + 0.0008 * stitch + 0.0006 * folds
    return draw


def weights(hero, build, shoe, rigid):
    w = np.zeros((len(build.at), len(hero.names)))
    w[list(rigid), hero.names.index("LeftLowerLeg")] = 1
    first, last = shoe
    foot = [hero.names.index("Left" + b) for b in ("LowerLeg", "Foot", "Toes")]
    at = np.array(build.at[first:last])
    mine = np.array([hero.weights_at(p) for p in at])
    only = np.zeros_like(mine)
    only[:, foot] = mine[:, foot]
    near = neighbours(len(at), [[v - first for v in f] for f in build.faces if first <= min(f) and max(f) < last])
    only /= only.sum(1, keepdims=True)
    for _ in range(3):
        only = only * 0.5 + np.array([only[list(n)].mean(0) for n in near]) * 0.5
    w[first:last] = strongest(only)
    return w


def through(build, leg):
    """Millimetres by which padding stands out through the iron over it, looked for all over its faces."""
    at = np.array(build.at)
    faces = {kind: [f for f, s in zip(build.faces, build.stuff) if s == kind] for kind in ("iron", "pad")}
    iron = BVHTree.FromPolygons(at.tolist(), faces["iron"])
    worst = 0.0
    for f in faces["pad"]:
        for u in (0.02, 0.35, 0.65, 0.98):
            for v in (0.02, 0.35, 0.65, 0.98):
                a, b, c, d = at[f]
                p = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v
                out = p - leg.middle(leg.knee[2] - p[2])
                out[2] = 0
                out /= np.linalg.norm(out)
                back = iron.ray_cast(Vector(p), Vector(-out), 0.02)
                if back[0] is not None and iron.ray_cast(Vector(p), Vector(out), 0.05)[0] is None:
                    worst = max(worst, back[3])
    return 1000 * worst


def level(me):
    """Nothing here has a grain that must run level."""


def mirrored(ob):
    """The right leg: the same points on the other side, on the other leg's bones, in the same picture."""
    other = ob.copy()
    other.data = ob.data.copy()
    bpy.context.collection.objects.link(other)
    for v in other.data.vertices:
        v.co.x *= -1
    other.data.flip_normals()
    for group in other.vertex_groups:
        group.name = group.name.replace("Left", "Right")
    bpy.ops.object.select_all(action="DESELECT")
    other.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()


if __name__ == "__main__":
    source, target = sys.argv[1:3]
    hero = Hero(source)
    leg = Leg(hero)
    legging = Legging(leg)
    build = Build()
    at, faces, run = shoe_of(legging)
    first = build.points(at)
    build.add(faces, "hide", first)
    build.turn_in([first + v for v in run], (0.008, 0.006), stuff=("hide", "lining"))
    shoe = (first, len(build.at))
    low = at[:, 2].min()
    seen = {}
    for f in build.faces:  # the shoe is cut along its sole, up the heel, and along the top of the foot
        c = np.mean([build.at[v] for v in f], axis=0)
        piece = 0 if c[2] < low + 0.006 else (1 if c[0] > leg.ankle[0] + (c[1] - leg.ankle[1]) * 0.02 else 2)
        for i, v in enumerate(f):
            seen.setdefault(frozenset((f[i - 1], v)), set()).add(piece)
    build.seams |= {e for e, ks in seen.items() if len(ks) > 1}
    start = len(build.at)
    legging.build(build)
    Plate(legging, at).build(build)
    out = through(build, leg)
    assert out < 0.5, "the padding comes %.1f mm through the iron" % out
    rigid = range(start, len(build.at))
    ring, lies_on = thong(build, leg, at, faces)
    w = weights(hero, build, shoe, rigid)
    for v in hose(build, leg, legging):  # as his trousers over it move, or it comes through them at a bent knee
        t = (leg.knee[2] - build.at[v][2]) * leg.long / (leg.knee[2] - leg.ankle[2])
        off = build.at[v] - leg.middle(t)
        a = math.atan2(off[0], -off[1])
        row = hero.weights_at(leg.middle(t) + leg.way(a) * leg.reach(t, a)[1])
        w = np.vstack([w, np.zeros((v + 1 - len(w), w.shape[1]))])
        w[v] = strongest(row[None])[0]
    w[list(ring)] = strongest(w[first + lies_on].mean(1))
    ob, kinds = to_mesh(hero, build, w, "Feet_" + NAME, level, PICTURE)
    points = np.array(build.at)
    off = points - np.array([leg.middle(leg.knee[2] - z) for z in points[:, 2]])
    channel = np.column_stack([np.arctan2(off[:, 0], -off[:, 1]) / (2 * math.pi) * 12, np.full(len(points), 12)])
    mail_paint.paint(ob, kinds, NAME.lower(), (leg.ankle[2] + 0.16, 0.2), along=channel,
                     marks=marks(leg, low))
    ob["boot_top"] = [TOP, TOP_BEHIND]  # covers.py leaves out his old boots and trouser ends below this
    mirrored(ob)
    export(target)
    ob.data.calc_loop_triangles()
    print("%s: %d triangles the pair; upper edge %.0f mm below the knee" % (
        os.path.basename(target), len(ob.data.loop_triangles), 1000 * (leg.knee[2] - points[list(rigid), 2].max())))
