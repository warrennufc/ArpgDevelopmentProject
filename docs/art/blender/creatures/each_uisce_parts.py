"""Everything the each-uisce wears over its hide: kelp, chain, anchor fluke, teeth, barnacles."""
import numpy as np

import each_uisce_form as form
from each_uisce_form import head

# The picture is the hide on the left and a strip for the rest: u from STRIP to 1.
STRIP = 0.82
BLADES = 4
BLADE_LONG = 0.52
TILES = {"iron": (0.53, 0.68), "tooth": (0.70, 0.76), "barnacle": (0.78, 0.88), "eye": (0.90, 0.96)}


class Parts:
    """Triangles with pictures and weights, gathered one thing after another."""

    def __init__(self, bones):
        self.bones = bones
        self.points, self.faces, self.uvs, self.weights, self.normals = [], [], [], [], []
        self.count = 0

    def add(self, points, faces, uv, weights, normals=None):
        """faces index points; uv is one pair per point, so seams need doubled points."""
        points, faces = np.asarray(points, float), np.asarray(faces, int)
        if normals is None:
            normals = smooth_normals(points, faces)
        if isinstance(weights, str):
            row = np.zeros(len(self.bones))
            row[self.bones.index(weights)] = 1.0
            weights = np.tile(row, (len(points), 1))
        elif np.ndim(weights) == 1:
            weights = np.tile(weights, (len(points), 1))
        self.points.append(points)
        self.faces.append(faces + self.count)
        self.uvs.append(np.asarray(uv, float))
        self.weights.append(weights)
        self.normals.append(normals)
        self.count += len(points)

    def done(self):
        made = (self.points, self.faces, self.uvs, self.weights, self.normals)
        return [np.concatenate(x) for x in made]


def smooth_normals(points, faces):
    a, b, c = (points[faces[:, i]] for i in range(3))
    each = np.cross(b - a, c - a)
    # Doubled points along a picture's edge share one normal.
    _, same = np.unique(np.round(points, 5), axis=0, return_inverse=True)
    same = same.ravel()
    out = np.zeros((same.max() + 1, 3))
    for i in range(3):
        np.add.at(out, same[faces[:, i]], each)
    out = out[same]
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def tile(name, u, v):
    """A place in a square of the strip, u and v from 0 to 1."""
    low, high = TILES[name]
    return np.stack([STRIP + 0.006 + np.asarray(u) * (1 - STRIP - 0.012), low + np.asarray(v) * (high - low)], -1)


def tube(line, radius, sides, closed=False, flat=None):
    """A pipe along points. Returns points, faces and u, v with the seam doubled."""
    line = np.asarray(line, float)
    n = len(line)
    radius = np.broadcast_to(np.asarray(radius, float), n)
    if closed:
        along = np.roll(line, -1, 0) - np.roll(line, 1, 0)
    else:
        along = np.gradient(line, axis=0)
    along /= np.linalg.norm(along, axis=1, keepdims=True)
    flat = unit(flat if flat is not None else [0.3, 0.2, 0.9])
    rows = []
    for i in range(n + (1 if closed else 0)):
        j = i % n
        side = unit(np.cross(along[j], flat))
        up = np.cross(side, along[j])
        a = np.linspace(0, 2 * np.pi, sides + 1)[:, None]
        rows.append(line[j] + radius[j] * (np.cos(a) * side + np.sin(a) * up))
    points = np.concatenate(rows)
    faces = []
    w = sides + 1
    for i in range(len(rows) - 1):
        for s in range(sides):
            a, b, c, d = i * w + s, i * w + s + 1, (i + 1) * w + s, (i + 1) * w + s + 1
            faces += [[a, b, c], [b, d, c]]
    u, v = np.meshgrid(np.linspace(0, 1, w), np.linspace(0, 1, len(rows)))
    return points, outward(points, faces, line), u.ravel(), v.ravel()


def outward(points, faces, middle):
    """Turns the faces so that they look away from the middle line."""
    faces = np.asarray(faces)
    a, b, c = (points[faces[:, i]] for i in range(3))
    centre = (a + b + c) / 3
    near = middle[np.argmin(((centre[:, None] - middle[None]) ** 2).sum(-1), axis=1)]
    if (np.cross(b - a, c - a) * (centre - near)).sum() < 0:
        faces = faces[:, ::-1]
    return faces


def link(parts, at, along, across, long, wire, weights, rings=8, sides=4, stud=False):
    """One chain link: long is its inner length, across the direction of its width."""
    along, across = unit(along), np.asarray(across, float)
    across = unit(across - along * (across @ along))
    half, wide = long * 0.5 + wire, wire * 1.95 + long * 0.06
    a = np.linspace(0, 2 * np.pi, rings, endpoint=False) + np.pi / rings
    # Straight flanks, round ends.
    run = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.75 * half
    out = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.75 * wide
    line = at + run[:, None] * along + out[:, None] * across
    p, f, u, v = tube(line, wire, sides, closed=True, flat=np.cross(along, across))
    parts.add(p, f, tile("iron", u * 0.5, v), weights)
    if stud:
        bar = [at - across * wide, at + across * wide]
        p, f, u, v = tube(bar, wire * 0.72, 4, flat=along)
        parts.add(p, f, tile("iron", u * 0.5, v * 0.3), weights)


def chain_along(parts, field, path, pitch, wire, bone, lift=0.012, ends=True):
    """Links laid on the hide along a path, each turned a quarter from the last."""
    path = np.asarray(path, float)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    fine = np.stack([np.interp(np.linspace(0, far[-1], 60), far, path[:, i]) for i in range(3)], -1)
    for _ in range(6):
        d = field.sample(fine)
        fine += field.gradient(fine, 0.01) * np.maximum(lift - d, -0.01 if ends else 0.0)[:, None]
        fine[1:-1] = fine[1:-1] * 0.6 + (fine[:-2] + fine[2:]) * 0.2
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(fine, axis=0), axis=1))]
    count = max(int(round(far[-1] / pitch)), 1)
    stops = (np.arange(count) + 0.5) / count * far[-1]
    at = np.stack([np.interp(stops, far, fine[:, i]) for i in range(3)], -1)
    ahead = np.stack([np.interp(stops + 0.01, far, fine[:, i]) for i in range(3)], -1)
    behind = np.stack([np.interp(stops - 0.01, far, fine[:, i]) for i in range(3)], -1)
    off = field.gradient(at, 0.01)
    for i in range(count):
        along = unit(ahead[i] - behind[i])
        side = np.cross(along, off[i])
        turn = 0.35 if i % 2 else -1.0  # one lies flat, the next leans on its edge
        across = side * np.cos(turn) + off[i] * np.sin(turn)
        link(parts, at[i], along, across, far[-1] / count, wire, bone)


def bridle(parts, field):
    """Anchor chain over the nose, up the cheeks and behind the ears, held by two rings."""
    ring = [head(x, 0.315, -0.07) for x in (-0.088, 0.088)]
    nose = [head(0.084 * np.sin(a), 0.325, -0.05 + 0.11 * np.cos(a)) for a in np.linspace(-1.5, 1.5, 9)]
    chain_along(parts, field, nose, 0.05, 0.012, "Head")
    for way, hoop in zip((-1, 1), ring):
        cheek = [hoop, head(way * 0.1, 0.24, -0.06), head(way * 0.1, 0.16, -0.045)]
        chain_along(parts, field, cheek + [head(way * 0.09, 0.09, -0.01)], 0.055, 0.012, "Head")
        # Two lengths run from the rings to the trailing chain under the chin.
        rein = [hoop + [0, -0.03, 0.0], head(way * 0.07, 0.42, -0.15), head(way * 0.018, 0.515, -0.145)]
        chain_along(parts, field, rein, 0.045, 0.012, "Head", ends=False)
        a = np.linspace(0, 2 * np.pi, 10, endpoint=False)[:, None]
        line = hoop + 0.038 * (np.cos(a) * form.DOWN_FACE + np.sin(a) * form.OFF_FACE)
        p, f, u, v = tube(line, 0.012, 5, closed=True, flat=[1, 0, 0])
        parts.add(p, f, tile("iron", u * 0.5, v), "Head")
    crown = [head(0.095 * np.sin(a), 0.07 - 0.085 * np.cos(a), -0.01 + 0.08 * np.cos(a)) for a in np.linspace(-1.5, 1.5, 9)]
    chain_along(parts, field, crown, 0.055, 0.012, "Head")


def trailing_chain(parts, rest):
    """The long stud-link chain from the bit, one link a bone, and the broken fluke it drags."""
    for i in range(9):
        at = rest["Chain%d" % i] + [0, -0.065, 0]
        across = [1.0, 0.0, 0.35] if i % 2 else [-0.35, 0.0, 1.0]
        link(parts, at, [0, -1, 0], across, 0.124, 0.0205, "Chain%d" % i, rings=10, sides=5, stud=True)
    top = rest["Chain8"] + [0, -0.135, 0]
    bone = "Chain8"

    def iron(line, radius, sides=6):
        p, f, u, v = tube(line, radius, sides, flat=[0, 0, 1])
        parts.add(p, f, tile("iron", u, v), bone)

    # Stub of the shank, a whole arm curving up to its fluke, and the arm that snapped.
    iron([top, top + [0, -0.07, 0], top + [0, -0.155, 0]], [0.022, 0.028, 0.038])
    a = np.linspace(0.0, 1.35, 6)[:, None]
    crown = top + [0, -0.15, 0]
    arm = crown + 0.20 * (np.sin(a) * [1, 0, 0] + (1 - np.cos(a)) * [0, 1, 0])
    iron(arm, [0.038, 0.036, 0.032, 0.028, 0.022, 0.004])
    iron([crown, crown + [-0.06, 0.004, 0], crown + [-0.095, 0.018, 0.008]], [0.038, 0.034, 0.012])
    # The palm: a thick, chipped shield on the inside of the arm.
    out = np.array([[0.06, 0.085], [0.0, 0.10], [-0.055, 0.02], [-0.03, -0.055], [0.0, -0.075], [0.036, -0.05], [0.062, 0.005]])
    at, up = arm[3] * 0.45 + arm[4] * 0.55, unit(arm[5] - arm[2])
    lift = unit(np.cross([0, 0, 1], up))
    lift = lift if lift[0] < 0 else -lift
    front = [at + lift * 0.03 + np.array([0, 0, 1]) * x + up * y for x, y in out * 1.35]
    back = [p - lift * 0.016 for p in front]
    points, n = np.array(front + back), len(out)
    faces = [[0, i, i + 1] for i in range(1, n - 1)] + [[n, n + i + 1, n + i] for i in range(1, n - 1)]
    for i in range(n):
        j = (i + 1) % n
        faces += [[i, n + i, j], [j, n + i, n + j]]
    faces = np.array(faces)
    a, b, c = (points[faces[:, i]] for i in range(3))
    if (np.cross(b - a, c - a) * ((a + b + c) / 3 - points.mean(0))).sum() < 0:
        faces = faces[:, ::-1]
    flat = points[faces].reshape(-1, 3)
    u = 0.5 + (flat - at) @ np.array([0, 0, 1]) * 4
    v = 0.5 + (flat - at) @ up * 4
    parts.add(flat, np.arange(len(flat)).reshape(-1, 3), tile("iron", np.clip(u, 0, 1), np.clip(v, 0, 1)), bone)


def teeth(parts, field, dice):
    """Long hooked teeth, uneven, the lower ones between the upper."""
    for upper in (True, False):
        stops = np.linspace(0.315, 0.575, 9) if upper else np.linspace(0.33, 0.545, 8)
        for s in stops:
            middle, half = form.mouth(s)
            h = middle + (half + 0.006 if upper else -half - 0.006)
            line = np.array([head(x, s, h) for x in np.linspace(0.1, 0.0, 60)])
            deep = np.nonzero(field.sample(line) < -0.006)[0]
            if len(deep) == 0:
                continue
            x = line[deep[0], 0]
            fang = (upper and 0.49 < s < 0.53) or (not upper and s > 0.535)
            for way in (-1, 1):
                long = (0.058 if fang else 0.032 + 0.012 * np.sin(s * 40)) * dice.uniform(0.8, 1.15)
                wide = 0.0105 if fang else 0.0085
                down = -form.OFF_FACE if upper else form.OFF_FACE
                lean = -form.DOWN_FACE * 0.3 + np.array([way * (0.3 if upper else 0.42), 0, 0])
                root = head(way * x, s, h)
                line = [root, root + (down + lean * 0.6) * long * 0.55, root + (down + lean * 0.3) * long]
                p, f, u, v = tube(line, [wide, wide * 0.7, 0.0008], 4, flat=[1, 0, 0])
                parts.add(p, f, tile("tooth", u, v), "Head" if upper else "Jaw")


def barnacle(parts, at, up, size, weights, dice):
    """A little volcano with a dark mouth."""
    side = unit(np.cross(up, [0.3, 0.9, 0.2]))
    other = np.cross(up, side)
    a = np.linspace(0, 2 * np.pi, 7)[:, None] + dice.uniform(0, 1)
    ring = np.cos(a) * side + np.sin(a) * other
    jag = 1 + 0.18 * np.sin(a * 2 + 1)
    tall = size * dice.uniform(0.7, 1.05)
    rows = [at - up * size * 0.3 + ring * size * jag, at + up * tall + ring * size * 0.5]
    points = np.concatenate(rows + [[at + up * tall * 0.45]])
    faces = []
    for i in range(6):
        faces += [[i, i + 1, 7 + i], [i + 1, 8 + i, 7 + i], [7 + i, 8 + i, 14]]
    u = np.r_[np.linspace(0, 1, 7), np.linspace(0, 1, 7), 0.5]
    v = np.r_[np.zeros(7), np.full(7, 0.72), 1.0]
    faces = np.array(faces)
    p, q, r = points[faces[0]]
    if np.cross(q - p, r - p) @ (p - at) < 0:
        faces = faces[:, ::-1]
    parts.add(points, faces, tile("barnacle", u, v), weights)


def blade_uv(blade, across, down):
    wide = (1 - STRIP) / BLADES
    return np.stack([STRIP + wide * (blade + 0.5 + 0.47 * np.asarray(across)), np.asarray(down) * (BLADE_LONG - 0.01) + 0.005], -1)


def ribbon(parts, line, sides, wide, blade, weight_of, curl):
    """A broad strip of kelp, creased along its middle and rippled at the edges."""
    n = len(line)
    t = np.linspace(0, 1, n)
    off = np.cross(np.gradient(line, axis=0), sides)
    off /= np.maximum(np.linalg.norm(off, axis=1, keepdims=True), 1e-9)
    wave = curl * wide * np.sin(t * 9 + blade * 2.0)
    swell = wide * np.interp(t, [0, 0.12, 0.45, 1], [0.45, 0.85, 1.0, 0.95])
    left = line - sides * swell[:, None] + off * wave[:, None]
    right = line + sides * swell[:, None] - off * wave[:, None]
    points = np.stack([left, line + off * 0.22 * swell[:, None], right], 1).reshape(-1, 3)
    faces = []
    for i in range(n - 1):
        for k in range(2):
            a, b, c, d = i * 3 + k, i * 3 + k + 1, i * 3 + k + 3, i * 3 + k + 4
            faces += [[a, c, b], [b, c, d]]
    uv = blade_uv(blade, np.tile([-1, 0, 1], n), np.repeat(t, 3))
    parts.add(points, faces, uv, weight_of(points))


def mane(parts, field, weight_of, dice):
    """Kelp thrown over the crest to both sides, ragged along the top."""
    crest = np.array([[1.66, -0.30], [1.79, -0.49], [1.93, -0.66], [2.03, -0.82], [2.09, -0.97], [2.10, -1.08]])
    for i in range(24):
        t = (i + 0.5) / 24 * 5 + dice.uniform(-0.12, 0.12)
        y, z = (np.interp(t, range(6), crest[:, k]) for k in (0, 1))
        way = 1 if i % 2 else -1
        long = dice.uniform(0.44, 0.72) * (0.8 if t > 4 else 1.0)
        # Every third stands up off the crest before it falls.
        heading = unit([way * 0.7, [0.5, 0.2, 1.5][i % 3], 0.45])
        line = [np.array([0.008 * way, y - 0.035, z])]
        for k in range(7):
            fall = np.array([way * 0.10, -0.9, 0.30 + 0.22 * np.sin(i * 1.7)])
            heading = unit(heading * 0.5 + fall * min(0.25 + 0.35 * k, 1))
            at = line[-1] + heading * long / 7
            d = field.sample(at[None])[0]
            stand = 0.014 + 0.012 * (i % 3) + 0.012 * max(k - 4, 0)
            if d < stand:
                at = at + field.gradient(at[None], 0.012)[0] * (stand - d)
            line.append(at)
        sides = np.tile(unit([0, -0.5, 0.86]), (8, 1))
        ribbon(parts, np.array(line), sides, dice.uniform(0.058, 0.082), i % BLADES, weight_of, 0.3)
    for i in range(4):  # forelock
        x = (i - 1.5) * 0.028
        line = np.array([head(x * (0.5 + 0.9 * t), -0.04 + 0.30 * t * (1 - 0.15 * (i % 2)), 0.078 + 0.035 * np.sin(t * 2.6) - 0.01 * t) for t in np.linspace(0, 1, 6)])
        ribbon(parts, line, np.tile([1.0, 0, 0], (6, 1)), 0.034, i, lambda p: "Head", 0.25)


def tail(parts, weight_of, dice):
    for i in range(16):
        a = i * 2.4
        out = np.array([np.sin(a), 0, 0.55 * np.cos(a) + 0.25])
        long = dice.uniform(0.74, 1.08)
        t = np.linspace(0, 1, 9)
        spread = 0.03 + 0.15 * np.sin(np.pi * np.clip(t * 0.8, 0, 1)) * (0.5 + 0.5 * (i % 3) / 2)
        line = np.array([0, 1.44 - 0.03 * (i % 3), 0.915]) + spread[:, None] * out
        line[:, 1] -= t * long
        line[:, 0] += 0.02 * np.sin(t * 6 + i)
        side = unit([np.cos(a), 0, -0.55 * np.sin(a)])
        ribbon(parts, line, np.tile(side, (9, 1)), dice.uniform(0.05, 0.078), i % BLADES, weight_of, 0.3)


def feather(parts, field, weight_of, dice):
    """Weed caught round the fetlocks."""
    for x, (y, z), toe in form.FEET:
        for way in (-1, 1):
            for k in range(3):
                a = (k - 1) * 0.9 + dice.uniform(-0.2, 0.2)
                out = np.array([np.sin(a), 0, np.cos(a)])
                root = np.array([way * x, y + 0.05, z]) + out * 0.032
                line = np.array([root, root + [0, -0.05, 0] + out * 0.022, root + [0, -0.105, -0.01] + out * 0.034, root + [0, -0.15, -0.015] + out * 0.03])
                side = np.array([np.cos(a), 0, -np.sin(a)])
                ribbon(parts, line, np.tile(side, (4, 1)), 0.022, k, weight_of, 0.15)
