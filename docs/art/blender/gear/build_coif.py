"""Build the Riveted Coif (Plate, band 2, Head slot): a mail hood with a short shoulder cape under an iron cap.

  python build_coif.py HERO_merged.glb OUT.glb

The look, the coverage and the limits come from docs/design/gear/armour.md, sections 2, 8, 9 and 10. The mail
lies on the hero in his clothes and spans the hollows a sheet of mail would span; it takes his own skin weights,
so it folds where he folds. The iron is rigid to the head. The pictures are drawn in code (mail_paint.py):
nothing here comes from anywhere else. The same script fits both heroes, under a minute each.
Units are metres, Z up, the hero faces -Y. Heights are taken from his joints and his ember, never typed in.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mail_paint  # noqa: E402

NAME = "Riveted_Coif"
COLUMNS, ROWS = 56, 18
VOXEL = 0.004
MAIL_GAP = 0.009  # mail and arming cap over skin and shirt
SPAN = 0.055  # mail lies in a hollow only if a ball this big fits in it
CAPE = 0.150  # metres from the midline to the cape's hem (armour.md section 9)
OVER_EMBER = 0.045  # and its front stops this far above the ember's setting
FACE = (0.064, -0.082, 0.10)  # the opening: half width, and bottom and top against the head joint
FOLD = 0.0035  # how deep the cape's folds are at its hem
CAP = (0.0125, 0.026)  # iron over the scalp at the sides and at the top: mail, padding and air
RIM = (0.080, 0.052, 0.018)  # the cap's lower edge against the head joint: brow, side, nape
STRIP, PROUD = 0.050, 0.004  # the riveted strips' width, and how far they stand off the cap
STUD = 0.0055
PICTURE = {"lining": 0.25, "iron": 0.7, "strip": 0.8, "stud": 0.8}  # detail against the mail's
ROOM = 0.004  # nothing under the iron comes closer to it than this
UNDER = 0.022  # how far the mail runs up under the iron
WITH_HEAD = (-0.05, -0.01)  # against the head joint: mail above the second moves with the head alone


def read(ob):
    at = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", at)
    turn = np.array(ob.matrix_world)
    return at.reshape(-1, 3) @ turn[:3, :3].T + turn[:3, 3]


class Hero:
    """His skin, clothes, joints and ember at rest."""

    def __init__(self, path):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=path)
        self.rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        body = next(o for o in bpy.data.objects if o.name.startswith("Character"))
        self.at = read(body)
        self.faces = [tuple(p.vertices) for p in body.data.polygons if len(set(p.vertices)) == 3]
        self.names = [g.name for g in body.vertex_groups]
        self.weights = np.zeros((len(self.at), len(self.names)))
        for v in body.data.vertices:
            for g in v.groups:
                self.weights[v.index, g.group] = g.weight
        self.tree = BVHTree.FromPolygons(self.at.tolist(), self.faces)
        low, self.ember = self.ember_span(body)
        self.ember_size = self.ember - low
        for ob in list(bpy.data.objects):
            if ob is not self.rig:
                bpy.data.objects.remove(ob)

    def ember_span(self, body):
        """Heights of the glowing stone's lower and upper edge."""
        cloth = next(i for i, m in enumerate(body.data.materials) if m.name.startswith("Kit_castaway"))
        nodes = body.data.materials[cloth].node_tree.nodes
        image = next(n.image for n in nodes if n.type == "TEX_IMAGE" and "emissive" in n.image.name)
        width, height = image.size
        glow = np.empty(width * height * 4, np.float32)
        image.pixels.foreach_get(glow)
        glow = glow.reshape(height, width, 4)[:, :, 0]
        uv = body.data.uv_layers[0].data
        lit = [
            self.at[body.data.loops[k].vertex_index][2]
            for p in body.data.polygons if p.material_index == cloth
            for k in p.loop_indices
            if glow[int(uv[k].uv[1] % 1 * (height - 1)), int(uv[k].uv[0] % 1 * (width - 1))] > 0.3
        ]
        return min(lit), max(lit)

    def joint(self, bone):
        return np.array(self.rig.matrix_world @ self.rig.data.bones[bone].head_local)

    def weights_at(self, p):
        """The weights of the nearest point of skin or cloth."""
        q, _, face, _ = self.tree.find_nearest(Vector(p))
        ids = list(self.faces[face])
        a, b, c = self.at[ids]
        n = np.cross(b - a, c - a)
        u, v = np.cross(c - b, np.array(q) - b) @ n / (n @ n), np.cross(a - c, np.array(q) - c) @ n / (n @ n)
        return np.clip([u, v, 1 - u - v], 0, 1) @ self.weights[ids]


class Draped:
    """The room round his head and shoulders: how far inside a sheet of mail lying on him each point is."""

    def __init__(self, hero, low, high):
        self.corner = np.array([-0.32, -0.32, low - 0.15])
        shape = np.ceil((np.array([0.32, 0.32, high + 0.12]) - self.corner) / VOXEL).astype(int)
        points = [hero.at]
        corners = hero.at[np.array(hero.faces)]
        for u, v in ((1, 1), (2, 1), (1, 2), (3, 3), (6, 1), (1, 6), (0, 4), (4, 0), (4, 4)):
            points.append((corners[:, 0] * (8 - u - v) + corners[:, 1] * u + corners[:, 2] * v) / 8)
        cells = np.round((np.vstack(points) - self.corner) / VOXEL).astype(int)
        cells = cells[((cells >= 0) & (cells < shape)).all(1)]
        empty = np.ones(shape, bool)
        empty[tuple(cells.T)] = False
        near = ndimage.distance_transform_edt(empty) * VOXEL <= SPAN + MAIL_GAP
        near = ndimage.binary_fill_holes(near)
        self.field = ndimage.gaussian_filter(ndimage.distance_transform_edt(near) * VOXEL - SPAN, 1.5)

    def depth(self, p):
        """Above 0 under the mail, below 0 outside it."""
        return ndimage.map_coordinates(self.field, ((np.atleast_2d(p) - self.corner) / VOXEL).T, order=1)


def column(j, n=COLUMNS):
    """Column j's direction; column 0 is the middle of the back."""
    a = 2 * math.pi * j / n + math.pi / 2
    return np.array([math.cos(a), math.sin(a), 0.0])


def fall_line(room, axis, way, top):
    """Follow the mail down one column in 2 mm steps, from TOP until well past any hem."""
    out = np.arange(0.02, 0.28, 0.001)
    under = room.depth(axis + out[:, None] * way + [0, 0, top]) > 0
    p = axis + way * out[np.flatnonzero(under)[-1]] + [0, 0, top]
    line, heading = [p], np.array([0.0, 0.0, -1.0])
    for _ in range(230):
        side = np.array([heading[2] * way[0], heading[2] * way[1], -(heading @ way)])  # square to the heading
        if side @ (p - axis) < 0 and heading[2] < -0.5:
            side = -side
        ahead = p + heading * 0.002
        reach = np.linspace(-0.004, 0.004, 41)
        found = room.depth(ahead + reach[:, None] * side)
        cross = np.flatnonzero(np.diff(np.sign(found)))
        if len(cross):
            ahead = ahead + reach[cross[np.argmin(np.abs(cross - 20))]] * side
        heading = (ahead - p) / np.linalg.norm(ahead - p)
        p = ahead
        line.append(p)
    return np.array(line)


def mail_grid(hero, room, cap):
    """Rows and columns of the hood and its cape, evenly spaced down each column."""
    head = hero.joint("Head")
    axis = np.array([0.0, (head[1] + hero.joint("Neck")[1]) / 2, 0.0])
    lines, lengths = [], []
    for j in range(COLUMNS):
        way = column(j)
        line = fall_line(room, axis, way, cap.rim(turn_of(j / COLUMNS)) + UNDER)
        under = np.clip((line[:, 2] - cap.rim(turn_of(j / COLUMNS)) + 0.012) / 0.012, 0, 1)
        for i in np.flatnonzero(under):  # what goes up under the iron is pressed flat by it
            line[i] += (cap.inside(line[i]) - line[i]) * under[i]
        flat = np.hypot(line[:, 0], line[:, 1] - hero.joint("Neck")[1])
        # a little further out on the diagonals, so the hem comes round the shoulder without a corner
        wide = CAPE * (0.9 + (way[0] * way[1]) ** 2)
        done = (flat > wide) & (line[:, 2] < hero.joint("Neck")[2]) & (way[1] > -0.75)
        done |= line[:, 2] < hero.ember + OVER_EMBER
        lines.append(line)
        lengths.append(np.flatnonzero(done)[0] if done.any() else len(line) - 1)
    lengths = np.array(lengths, float)
    even = ndimage.gaussian_filter1d(lengths, 3.5, mode="wrap")
    hem = np.array([line[int(n), 2] for line, n in zip(lines, lengths)])
    hem = ndimage.gaussian_filter1d(hem, 2.4, mode="wrap")
    front = np.clip([(-column(j)[1] - 0.45) / 0.35 for j in range(COLUMNS)], 0, 1)
    for j, line in enumerate(lines):  # in front the hem is level, however far the mail falls from the chin
        level = np.argmin(np.abs(line[:, 2] - hem[j]))
        lengths[j] = level * front[j] + even[j] * (1 - front[j])
        while abs(line[int(lengths[j]), 0]) > CAPE - 0.004:
            lengths[j] -= 1
    lengths = lengths * front + ndimage.gaussian_filter1d(lengths, 2.0, mode="wrap") * (1 - front)
    grid = np.zeros((ROWS, COLUMNS, 3))
    for j, line in enumerate(lines):
        at = np.linspace(0, lengths[j], ROWS)
        for k in range(3):
            grid[:, j, k] = np.interp(at, np.arange(len(line)), line[:, k])
    return grid


def normals_of(grid):
    down = np.gradient(grid, axis=0)
    round_ = np.roll(grid, -1, 1) - np.roll(grid, 1, 1)
    n = np.cross(down, round_)
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def fold(grid, neck):
    """Loose rings gather into shallow folds that open towards the hem."""
    rng = np.random.default_rng(7)
    a = np.arange(COLUMNS) / COLUMNS * 2 * math.pi
    wave = sum(math.sqrt(1 / k) * np.sin(k * a + rng.uniform(0, 6.28)) for k in (5, 8, 11, 13))
    wave = wave / np.abs(wave).max()
    slack = np.clip((neck - 0.01 - grid[:, :, 2]) / 0.07, 0, 1)
    return grid + normals_of(grid) * (slack * (wave * 0.5 + 0.5) * FOLD * 2)[:, :, None]


def cut_face(grid, head):
    """Faces of the grid without the opening, the points moved onto its edge, and that edge in order."""
    at = grid.reshape(-1, 3).copy()
    middle, half = head[2] + (FACE[1] + FACE[2]) / 2, (FACE[2] - FACE[1]) / 2

    def out(p):  # 1 on the oval, less inside it
        return (np.abs(p[:, 0] / FACE[0]) ** 2.6 + np.abs((p[:, 2] - middle) / half) ** 2.6) ** (1 / 2.6)

    kept = []
    for i in range(ROWS - 1):
        for j in range(COLUMNS):
            k = (j + 1) % COLUMNS
            f = [i * COLUMNS + j, (i + 1) * COLUMNS + j, (i + 1) * COLUMNS + k, i * COLUMNS + k]
            c = at[f].mean(0)
            if c[1] > head[1] or out(c[None])[0] > 1:
                kept.append(f)
    loops = edges_of(kept)
    face = next(e for e in loops if at[e][:, 1].min() < head[1] - 0.05 and at[e][:, 2].max() > head[2])
    face = [v for v in face if v >= COLUMNS]  # the top row runs on under the iron
    for _ in range(3):
        o = out(at[face])
        at[face, 0] /= o
        at[face, 2] = middle + (at[face, 2] - middle) / o
        at[face] = at[face] * 0.5 + (at[np.roll(face, 1)] + at[np.roll(face, -1)]) * 0.25
    return at, kept, face


def edges_of(faces):
    """The open edges as closed runs of points."""
    seen = {(f[i], f[(i + 1) % len(f)]) for f in faces for i in range(len(f))}
    after = {a: b for a, b in seen if (b, a) not in seen}
    runs = []
    while after:
        a = next(iter(after))
        run = []
        while a in after:
            run.append(a)
            a = after.pop(a)
        runs.append(run)
    return runs


class Build:
    """Collects the pieces: points, faces, what each face is made of, where the UVs may be cut."""

    def __init__(self):
        self.at, self.faces, self.stuff, self.seams = [], [], [], set()

    def points(self, at):
        first = len(self.at)
        self.at.extend(np.asarray(at, float).reshape(-1, 3))
        return first

    def add(self, faces, stuff, first=0):
        self.faces.extend([first + v for v in f] for f in faces)
        self.stuff.extend([stuff] * len(faces))

    def seam(self, run):
        self.seams.update(frozenset(e) for e in zip(run, run[1:]))

    def turn_in(self, run, back, closed=True, stuff=("mail", "lining")):
        """Give an open edge of the mail a round lip, and behind it a strip of padded lining that goes BACK
        (metres under the mail, metres in from it). STUFF is what the two are made of."""
        mesh = bpy.data.meshes.new("t")
        mesh.from_pydata([tuple(p) for p in self.at], [], self.faces)
        n = np.array([mesh.vertices[v].normal for v in run])
        beside = {v: [] for v in run}
        for f in self.faces:
            for v in f:
                if v in beside:
                    beside[v].append(np.mean([self.at[w] for w in f], axis=0))
        at = np.array([self.at[v] for v in run])
        away = at - np.array([np.mean(beside[v], axis=0) for v in run])
        away -= n * (away * n).sum(1, keepdims=True)
        away /= np.linalg.norm(away, axis=1, keepdims=True)
        rings = [run]
        for out, down in ((0.0025, 0.0035), (-back[0], back[1])):
            first = self.points(at + away * out - n * down)
            rings.append([first + i for i in range(len(run))])
        ends = range(len(run) if closed else len(run) - 1)
        for a, b, made_of in ((rings[0], rings[1], stuff[0]), (rings[1], rings[2], stuff[1])):
            k = [(i, (i + 1) % len(run)) for i in ends]
            self.add([[a[j], a[i], b[i], b[j]] for i, j in k], made_of)
        loop = rings[1] + (rings[1][:1] if closed else [])
        self.seam(loop)
        for i, v in enumerate(run):  # the cut down the front goes on through the lip
            if v % COLUMNS == COLUMNS // 2:
                self.seam([ring[i] for ring in rings])


class Cap:
    """The iron skull as a shape: a point and its outside for every direction and height."""

    def __init__(self, hero):
        head = hero.joint("Head")
        scalp = hero.at[hero.at[:, 2] > head[2] + 0.03]
        self.foot = head[2] + 0.02
        self.side = np.abs(scalp[:, 0]).max() + CAP[0]
        self.back = np.array([scalp[:, 1].min(), scalp[:, 1].max()])
        self.middle, self.length = self.back.mean(), np.ptp(self.back) / 2 + CAP[0]
        self.tall = scalp[:, 2].max() + CAP[1] - self.foot
        self.head = head[2]
        self.full = 2.0  # how round the cap is: as pointed as his forehead lets it be
        crown = hero.at[hero.at[:, 2] > head[2] + RIM[0]]
        while any(np.abs(self.inside(p) - p).max() > 1e-6 for p in crown):
            self.full += 0.05

    def rim(self, a):
        """The lower edge at angle A: high over the brow, down behind the ears to the nape."""
        back = math.sin(a) * 0.5 + 0.5
        side = RIM[0] + (RIM[1] - RIM[0]) * min(1.0, back * 2) ** 1.5
        return self.head + side + (RIM[2] - RIM[1]) * max(0.0, back * 2 - 1) ** 1.2

    def at(self, a, z):
        h = np.clip((z - self.foot) / self.tall, 0.0, 1.0)
        r = (1.0 - h**self.full) ** 0.56
        return np.array([self.side * r * math.cos(a), self.middle + self.length * r * math.sin(a), z])

    def inside(self, p):
        """P, or the nearest place to it that leaves the iron ROOM."""
        a = math.atan2((p[1] - self.middle) / self.length, p[0] / self.side)
        wall = self.at(a, p[2])
        out = max(np.hypot(p[0], p[1] - self.middle), 1e-6)
        to = np.hypot(wall[0], wall[1] - self.middle) - ROOM
        share = min(1.0, to / out)
        return np.array([p[0] * share, self.middle + (p[1] - self.middle) * share, p[2]])

    def line(self, a, t):
        """T from 0 at the rim to 1 at the top, evenly spaced over the curve."""
        low = self.rim(a)
        return self.at(a, low + (self.foot + self.tall - low) * math.sin(t * math.pi / 2) ** 1.15)

    def outside(self, p):
        n = np.array([p[0] / self.side**2, (p[1] - self.middle) / self.length**2, 0.0])
        n[2] = max(0.0, p[2] - self.foot) ** 1.4 * 16.0 / self.tall**1.0
        return n / np.linalg.norm(n)


def iron(build, cap):
    """The cap in four plates, the two riveted strips over their joints, and the band round the rim."""
    around, up = 40, 8
    rows = [[cap.line(turn_of(j / around), i / up) for j in range(around)] for i in range(up)]
    first = build.points(rows)
    top = build.points([cap.line(0.0, 1.0)])
    ring = lambda i, j: first + i * around + j % around  # noqa: E731
    build.add([[ring(i, j), ring(i, j + 1), ring(i + 1, j + 1), ring(i + 1, j)]
               for i in range(up - 1) for j in range(around)], "iron")
    build.add([[ring(up - 1, j), ring(up - 1, j + 1), top] for j in range(around)], "iron")
    for j in range(0, around, around // 4):
        build.seam([ring(i, j) for i in range(up)] + [top])
    inner = build.points([p - cap.outside(p) * 0.006 + [0, 0, 0.002] for p in rows[0]])
    build.add([[ring(0, j + 1), ring(0, j), inner + j, inner + (j + 1) % around] for j in range(around)], "iron")
    studs = []
    for side in (0.0, 0.5):  # a strip from brow to nape, then one from ear to ear over it
        lift = PROUD * (1.0 if side == 0.0 else 1.5)
        path = [cap.line(turn_of(side / 2 + 0.0), t) for t in np.linspace(0.12, 1, 8)]
        path += [cap.line(turn_of(side / 2 + 0.5), t) for t in np.linspace(1, 0.12, 8)[1:]]
        across = np.array([1.0, 0, 0]) if side == 0.0 else np.array([0, 1.0, 0])
        strip(build, cap, np.array(path), across, STRIP, lift)
        for k in (2, 4, 10, 12):
            for w in (-0.3, 0.3):
                studs.append((np.array(path[k]) + across * STRIP * w, lift))
    band = [[cap.line(turn_of(j / around), t) for j in range(around)] for t in (0.0, 0.2)]
    hoop(build, cap, np.array(band), PROUD * 1.7)
    for j in range(1, around, 4):
        studs.append((cap.line(turn_of((j + 0.5) / around), 0.1), PROUD * 1.7))
    for p, lift in studs:
        stud(build, cap, p, lift)


def turn_of(share):
    """An angle from a share of the way round, starting at the middle of the back."""
    return 2 * math.pi * share + math.pi / 2


def on_cap(cap, p, lift):
    """P moved onto the cap's curve and LIFT off it."""
    a = math.atan2((p[1] - cap.middle) / cap.length, p[0] / cap.side)
    far = math.hypot(p[0] / cap.side, (p[1] - cap.middle) / cap.length)
    z = p[2]
    if p[2] > cap.foot + cap.tall * 0.6:  # near the top the height gives, not the width
        z = cap.foot + cap.tall * max(0.0, 1.0 - min(far, 1.0) ** (1 / 0.56)) ** (1 / cap.full)
        return np.array([p[0], p[1], z]) + cap.outside(np.array([p[0], p[1], z])) * lift
    q = cap.at(a, z)
    return q + cap.outside(q) * lift


def strip(build, cap, path, across, width, lift):
    rows = []
    for w, h in ((-0.5, -0.001), (-0.44, lift), (0.0, lift + 0.0012), (0.44, lift), (0.5, -0.001)):
        ends = [0.0] + [h] * (len(path) - 2) + [0.0]  # both ends go down under the band
        rows.append([on_cap(cap, p + across * width * w, e) for p, e in zip(path, ends)])
    first, n = build.points(rows), len(path)
    flip = np.cross(path[1] - path[0], across) @ cap.outside(path[0]) > 0
    for i in range(4):
        fs = [[first + i * n + j, first + i * n + j + 1, first + (i + 1) * n + j + 1, first + (i + 1) * n + j]
              for j in range(n - 1)]
        build.add(fs if flip else [f[::-1] for f in fs], "strip")


def hoop(build, cap, edges, lift):
    low, high = edges
    n = len(low)
    rows = [[p + cap.outside(p) * h + (q - p) * t for p, q in zip(low, high)]
            for t, h in ((-0.10, -0.001), (-0.06, lift), (0.93, lift), (1.0, -0.001))]
    first = build.points(rows)
    for i in range(3):
        build.add([[first + i * n + j, first + i * n + (j + 1) % n, first + (i + 1) * n + (j + 1) % n,
                    first + (i + 1) * n + j] for j in range(n)], "strip")
    build.seam([first + i * n for i in range(4)])


def stud(build, cap, p, lift):
    q = on_cap(cap, p, lift)
    n = cap.outside(q)
    u = np.cross(n, [0, 0, 1.0] if abs(n[2]) < 0.9 else [1.0, 0, 0])
    u /= np.linalg.norm(u)
    v = np.cross(n, u)
    ring = [q + (u * math.cos(a) + v * math.sin(a)) * STUD for a in np.arange(6) * math.pi / 3]
    first = build.points(ring + [q + n * STUD * 0.5])
    build.add([[first + i, first + (i + 1) % 6, first + 6] for i in range(6)], "stud")


def weigh(hero, build, mail_points):
    """Mail takes the weights of what it lies on, evened out; hood and iron go with the head alone."""
    at = np.array(build.at)
    w = np.zeros((len(at), len(hero.names)))
    only = hero.names.index("Head")
    w[:, only] = 1.0
    z = hero.joint("Head")[2]
    for i in mail_points:
        w[i] = hero.weights_at(at[i])
    near = [set() for _ in at]
    for f in build.faces:
        for i, v in enumerate(f):
            near[v].update((f[i - 1], f[(i + 1) % len(f)]))
    under = w.copy()
    for _ in range(6):
        w[mail_points] = [w[v] * 0.4 + w[list(near[v])].mean(0) * 0.6 for v in mail_points]
    row = np.minimum(mail_points // COLUMNS, ROWS)  # lip and lining come after the last row
    lip = at[mail_points, 2] < hero.joint("Neck")[2]
    near_hem = (np.clip((row - ROWS + 6) / 5, 0, 1) * lip)[:, None]
    w[mail_points] = w[mail_points] * (1 - near_hem) + under[mail_points] * near_hem  # the hem stays on the shirt
    held = np.clip((at[mail_points, 2] - z - WITH_HEAD[0]) / (WITH_HEAD[1] - WITH_HEAD[0]), 0, 1)
    held = (held * held * (3 - 2 * held))[:, None]
    alone = np.eye(len(hero.names))[only]
    w[mail_points] = w[mail_points] * (1 - held) + alone * held
    order = np.argsort(-w, axis=1)
    np.put_along_axis(w, order[:, 4:], 0.0, axis=1)
    return w / w.sum(1, keepdims=True)


def straighten(me):
    """Turn the picture so that the mail's rows run level across the middle of the back."""
    uv = me.uv_layers[0].data
    ends = {(ROWS // 3) * COLUMNS: None, (ROWS - 1) * COLUMNS: None}
    for p in me.polygons:
        for k, v in zip(p.loop_indices, p.vertices):
            if v in ends and p.vertices[0] < ROWS * COLUMNS:
                ends[v] = uv[k].uv.copy()
    high, low = ends.values()
    way = low - high
    turn = -math.pi / 2 - math.atan2(way.y, way.x)
    c, s = math.cos(turn), math.sin(turn)
    for loop in uv:
        x, y = loop.uv
        loop.uv = (x * c - y * s, x * s + y * c)


def to_mesh(hero, build, weights, name, straighten, picture):
    """One mesh on his skeleton, its picture laid out; STRAIGHTEN turns the flat pieces the way the cloth runs."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in build.at], [], build.faces)
    me.validate()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    kinds = sorted(set(build.stuff))
    me.attributes.new("stuff", "INT", "FACE").data.foreach_set("value", [kinds.index(s) for s in build.stuff])
    for e in me.edges:
        e.use_seam = frozenset(e.vertices) in build.seams
    me.shade_smooth()
    for i, name in enumerate(hero.names):
        used = np.flatnonzero(weights[:, i] > 0.002)
        if len(used):
            group = ob.vertex_groups.new(name=name)
            for v in used:
                group.add([int(v)], float(weights[v, i]), "REPLACE")
    ob.parent = hero.rig
    ob.modifiers.new("Skeleton", "ARMATURE").object = hero.rig
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="MINIMUM_STRETCH", iterations=60, no_flip=True, margin=0.0)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode="OBJECT")
    straighten(me)
    tag = me.attributes["stuff"]
    for p in me.polygons:  # the picture goes to what is seen: mail most, then iron, the lining last
        for k in p.loop_indices:
            me.uv_layers[0].data[k].uv *= picture.get(kinds[tag.data[p.index].value], 1.0)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.006, rotate=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob, kinds


def export(target):
    bpy.ops.export_scene.gltf(
        filepath=target, export_yup=True, export_animations=False, export_image_format="AUTO",
        export_def_bones=False, export_all_influences=False, use_selection=False, export_rest_position_armature=True,
        export_extras=True,
    )


if __name__ == "__main__":
    source, target = sys.argv[1:3]
    hero = Hero(source)
    head, neck = hero.joint("Head"), hero.joint("Neck")
    room = Draped(hero, hero.ember, head[2] + 0.2)
    cap = Cap(hero)
    grid = mail_grid(hero, room, cap)
    build = Build()
    at, faces, face = cut_face(fold(grid, neck[2]), head)
    build.points(at)
    build.add(faces, "mail")
    build.seam([i * COLUMNS + COLUMNS // 2 for i in range(ROWS)])
    build.turn_in(face, (0.030, 0.016), closed=False)  # to the cheek, or daylight shows past it
    build.turn_in([(ROWS - 1) * COLUMNS + j for j in range(COLUMNS)], (0.014, 0.0065))
    mail_points = np.unique([v for f in build.faces for v in f])
    for i in mail_points:  # nothing of the hood may stand out through the iron
        p = build.at[i]
        if p[2] > cap.rim(math.atan2(p[1] - cap.middle, p[0])):
            build.at[i] = cap.inside(p)
    iron(build, cap)
    ob, kinds = to_mesh(hero, build, weigh(hero, build, mail_points), "Head_" + NAME, straighten, PICTURE)
    mail_paint.paint(ob, kinds, NAME.lower(), (hero.joint("Head")[2] + 0.09, 0.05), ("iron", "strip", "stud"))
    export(target)
    ob.data.calc_loop_triangles()
    print("%s: %d triangles, hem to %.0f mm above the ember" % (
        os.path.basename(target), len(ob.data.loop_triangles), 1000 * (np.array(build.at)[mail_points, 2].min() - hero.ember)))
