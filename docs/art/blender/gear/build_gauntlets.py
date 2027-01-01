"""Build the Riveted Gauntlets (Plate, band 2, Gloves slot): hide gloves, iron on the back of the hand, a flared iron cuff.

  python build_gauntlets.py HERO_merged.glb HAUBERK.glb OUT.glb

Look, coverage and limits: docs/design/gear/armour.md, sections 2, 8, 9 and 10. The glove is the hero's own hand, two
millimetres further out and with a fifth of the triangles, so it holds a weapon exactly as his bare hand does. The
plate on it is rigid to Hand, each finger plate to the first bone of its finger, the cuff to LowerArm: iron never bends.
The cuff goes over the sleeve of the line's own hauberk, which is why that is read too. One hand is built, then
mirrored, and both share one picture. Same modules as build_hauberk.py; about 15 s. Metres, Z up, the hero faces -Y.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy import ndimage
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mail_paint  # noqa: E402
import pokes  # noqa: E402
from build_coif import Build, Hero, export, to_mesh  # noqa: E402
from build_greaves import level, mirrored  # noqa: E402
from build_hauberk import smooth, strongest  # noqa: E402

NAME = "Riveted_Gauntlets"
FINGERS = ("Index", "Middle", "Ring", "Little")
THICK, PALM = 0.0022, 0.0012  # hide over his skin; less in the palm, so that the grip does not move (3 mm at most)
TUCK = 0.050  # the glove ends this far above the wrist, inside the cuff
GLOVE = 500  # triangles in one glove
CUFF = (0.016, 0.138)  # above the wrist: the cuff's lower and upper edge
OVER_SKIN, OVER_SLEEVE = 0.0055, 0.0045  # iron over the glove, and over a hauberk's sleeve
DIP = 0.024  # and how much lower its upper edge is on the inner side of the arm, where the elbow closes
FLARE = 0.0025  # how much further out its upper edge stands
AROUND = 14
PROUD, WITH_SLEEVE = 0.015, 0.025  # the most the cuff may stand off a sleeve, and off his arm (armour.md section 9)
BAND = 0.024  # the riveted strip along the upper edge
STUD = 0.0045
PLATE = (0.010, 0.006)  # the back plate starts this far past the wrist and stops this far short of the knuckles
OFF = 0.0035  # iron over the hide
RIDGE = 0.004  # the back plate's low keel
BARE = 1.25  # iron that rubs on everything: lighter than the rest, or a small dark hand is lost against the mail
DARK = np.array([0.56, 0.62, 0.68])  # against the line's hide: darker and greyer, or the gloves read as bare hands
PICTURE = {"lining": 0.35, "iron": 1.0, "strip": 1.0, "stud": 0.7, "hide": 0.8}


def unit(v):
    return v / np.linalg.norm(v)


class Hand:
    """His left hand and forearm, and the directions everything is measured in."""

    def __init__(self, hero, sleeve):
        self.hero = hero
        self.wrist, self.elbow = hero.joint("LeftHand"), hero.joint("LeftLowerArm")
        self.up = unit(self.elbow - self.wrist)
        knuckle = hero.joint("LeftMiddleProximal")
        self.ahead = unit(knuckle - self.wrist)
        curl = hero.joint("LeftMiddleDistal") - knuckle  # fingers at rest curl towards the palm
        self.back = -unit(curl - self.ahead * (curl @ self.ahead))
        self.side = unit(np.cross(self.back, self.ahead))  # towards the thumb or away from it: see out()
        if self.side @ (hero.joint("LeftIndexProximal") - knuckle) < 0:
            self.side = -self.side
        faces = np.array(hero.faces)
        mine = [i for i, n in enumerate(hero.names) if n.startswith("Left") and n[4:].startswith(
            ("Hand", "Thumb", "WristHalf", "LowerArm") + FINGERS)]
        arm = hero.weights[:, mine].sum(1) > 0.6
        self.faces = faces[arm[faces].all(1)]
        # round the forearm: the back of the hand is at angle 0
        self.out = unit(self.back - self.up * (self.back @ self.up))
        self.across = np.cross(self.up, self.out)
        self.skin = BVHTree.FromPolygons(hero.at.tolist(), self.faces.tolist())
        self.sleeve = sleeve

    def way(self, a):
        return self.out * math.cos(a) + self.across * math.sin(a)

    def middle(self, t):
        return self.wrist + self.up * t

    def reach(self, tree, t, a):
        """Metres from the forearm's axis to the outermost of TREE."""
        way = Vector(self.way(a))
        far = tree.ray_cast(Vector(self.middle(t)) + way * 0.09, -way, 0.088)
        return 0.09 - far[3] if far[0] else 0.0


def sleeves(path):
    """Both sleeves of the hauberk, the right one laid over the left."""
    part = pokes.piece_of(path)
    at = part.at[:, [0, 2, 1]] * [1, -1, 1]
    faces = part.faces.astype(int)
    faces = np.vstack([faces, faces[:, ::-1] + len(at)])
    return BVHTree.FromPolygons(np.vstack([at, at * [-1, 1, 1]]).tolist(), faces.tolist())


def glove(hand):
    """His hand a little further out, in GLOVE triangles: points, faces, weights."""
    hero = hand.hero
    t = (hero.at - hand.wrist) @ hand.up
    faces = hand.faces[(t[hand.faces] < TUCK).all(1)]
    # the skin is cut along its pictures' edges: one point for every place
    place, first, same = np.unique(np.round(hero.at, 5), axis=0, return_index=True, return_inverse=True)
    faces = same.ravel()[faces]
    faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 2] != faces[:, 0])]
    used, faces = np.unique(faces, return_inverse=True)
    at, w = hero.at[first[used]], hero.weights[first[used]]
    me = bpy.data.meshes.new("glove")
    me.from_pydata(at.tolist(), [], faces.reshape(-1, 3).tolist())
    me.validate()
    n = np.array([v.normal for v in me.vertices])
    thick = PALM + (THICK - PALM) * smooth(-0.5, 0.3, n @ hand.back)
    full = at + n * thick[:, None]
    me.vertices.foreach_set("co", full.ravel())
    ob = bpy.data.objects.new("glove", me)
    bpy.context.collection.objects.link(ob)
    less = ob.modifiers.new("less", "DECIMATE")
    less.ratio = GLOVE / len(me.polygons)
    less.use_collapse_triangulate = True
    made = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    points = np.array([v.co for v in made.vertices])
    normals = np.array([v.normal for v in made.vertices])
    corners = [tuple(p.vertices) for p in made.polygons]
    bpy.data.objects.remove(ob)
    # fingers lie side by side: a point belongs to the skin that faces the same way
    near = cKDTree(np.hstack([full, n * 0.012])).query(np.hstack([points, normals * 0.012]), k=3)
    share = 1 / (near[0] + 1e-4)
    return points, corners, strongest((w[near[1]] * (share / share.sum(1, keepdims=True))[..., None]).sum(1)), n


class Cuff:
    """An iron tube, narrow at the wrist and wide at its mouth."""

    def __init__(self, hand):
        self.hand = hand
        self.depths = np.linspace(CUFF[0], CUFF[1], 24)
        self.turns = np.arange(36) * 2 * math.pi / 36
        far = np.zeros((24, 36))
        for i, t in enumerate(self.depths):
            skin = np.array([hand.reach(hand.skin, t, a) for a in self.turns])
            cloth = np.array([hand.reach(hand.sleeve, t, a) for a in self.turns])
            far[i] = np.maximum(skin + THICK + OVER_SKIN, np.where(cloth > 0, cloth + OVER_SLEEVE, 0))
        need = far.copy()
        far = np.maximum.accumulate(far, axis=0)  # it only widens upwards, or it would not go on
        even = ndimage.gaussian_filter(far, (2.5, 3.0), mode=("nearest", "wrap"))
        short = ndimage.gaussian_filter(np.maximum(need - even, 0), (2.5, 3.0), mode=("nearest", "wrap"))
        self.far = np.maximum(even + short * 1.5, need)
        self.need = need
        self.far += (FLARE * np.linspace(0, 1, 24) ** 2)[:, None]

    def at(self, t, a, lift=0.0):
        i = (t - CUFF[0]) / (CUFF[1] - CUFF[0]) * 23
        j = a / (2 * math.pi) * 36 % 36
        r = ndimage.map_coordinates(np.hstack([self.far, self.far[:, :1]]), [[i], [j]], order=1, mode="nearest")[0]
        return self.hand.middle(t) + self.hand.way(a) * (r / math.cos(math.pi / AROUND) ** 0.6 + lift)

    def top(self, a):
        return CUFF[1] - DIP * (0.5 - 0.5 * math.cos(a))

    def build(self, build):
        low = CUFF[0]
        turns = np.arange(AROUND) * 2 * math.pi / AROUND + math.pi  # the picture is cut on the inner side
        # how far down from the upper edge, as metres and as a share of the whole; how far out; what it is made of
        rings = [(0.0, 0.985, -0.003, None), (0.0, 1.0, 0.0022, "iron"), (0.0, 0.94, 0.0022, "iron"), (0.0, 0.91, 0.0, "iron"),
                 (0.0, 0.45, 0.0, "iron"), (BAND, 0.0, 0.0, "iron"), (BAND - 0.001, 0.0, 0.0024, "strip"),
                 (0.0, 0.0, 0.0024, "strip"), (-0.0015, 0.0, -0.0005, "strip"), (0.004, 0.0, -0.0022, "lining"),
                 (0.0, 0.5, -0.0022, "lining"),
                 (0.0, 0.95, -0.0022, "lining")]
        first = build.points([[self.at(self.top(a) - down - (self.top(a) - low) * share, a, lift) for a in turns]
                              for down, share, lift, _ in rings])
        n = AROUND
        for i, (*_, stuff) in enumerate(rings[1:]):
            build.add([[first + i * n + j, first + i * n + (j + 1) % n, first + (i + 1) * n + (j + 1) % n,
                        first + (i + 1) * n + j] for j in range(n)], stuff)
        build.seam([first + i * n for i in range(len(rings))])
        for i in (5, 8):
            build.seam([first + i * n + j for j in range(n)] + [first + i * n])
        up = self.hand.up
        for a in turns[1::2]:
            t = self.top(a) - BAND / 2
            stud(build, self.at(t, a, 0.0022), self.hand.way(a), up, STUD)


def stud(build, q, out, up, size):
    side = np.cross(up, out)
    ring = [q + (side * math.cos(b) + up * math.sin(b)) * size for b in np.arange(6) * math.pi / 3]
    first = build.points(ring + [q + out * size * 0.6])
    build.add([[first + i, first + (i + 1) % 6, first + 6] for i in range(6)], "stud")


def grid(build, rows, stuff, outward, turned):
    """A piece of sheet, rows of points, its faces turned OUTWARD. Its edges, which are bent down into the glove, go to TURNED."""
    rows = np.array(rows)
    n, m = rows.shape[:2]
    first = build.points(rows)
    # the whole sheet decides, not one corner: a turned-down corner can face the other way
    flip = np.cross(rows[-1, 0] - rows[0, 0], rows[0, -1] - rows[0, 0]) @ outward < 0
    faces = [[first + i * m + j, first + (i + 1) * m + j, first + (i + 1) * m + j + 1, first + i * m + j + 1]
             for i in range(n - 1) for j in range(m - 1)]
    build.add([f[::-1] for f in faces] if flip else faces, stuff)
    turned.update(first + i * m + j for i in range(n) for j in range(m) if i in (0, n - 1) or j in (0, m - 1))
    return range(first, first + n * m)


def back_plate(build, hand, tree, turned):
    """One plate from the wrist to the knuckles, keeled, with a stud over each knuckle."""
    hero = hand.hero
    knuckles = np.array([hero.joint("Left%sProximal" % f) - hand.wrist for f in FINGERS])
    far, wide = knuckles @ hand.ahead, knuckles @ hand.side
    order = np.argsort(wide)
    edge = (wide.min() - 0.009, wide.max() + 0.009)
    root = (edge[0] * 0.72, edge[1] * 0.72)  # narrower at the wrist
    us, vs = np.array([0, 0.05, 0.5, 0.95, 1.0]), np.array([0, 0.06, 0.28, 0.5, 0.72, 0.94, 1.0])
    spots = np.zeros((len(us), len(vs), 3))
    high = np.zeros((len(us), len(vs)))
    for i, u in enumerate(us):
        for j, v in enumerate(vs):
            end = np.interp(edge[0] + (edge[1] - edge[0]) * v, wide[order], far[order]) - PLATE[1]
            x = (root[0] + (root[1] - root[0]) * v) * (1 - u) + (edge[0] + (edge[1] - edge[0]) * v) * u
            middle = hand.wrist + hand.ahead * (PLATE[0] + (end - PLATE[0]) * u)
            rim = min(tree.ray_cast(Vector(middle - hand.side * 0.1 + hand.back * h), Vector(hand.side), 0.1)[3] or 0.1
                      for h in np.linspace(-0.02, 0.016, 7))
            x = max(x, 0.001 - 0.1 + rim)  # on the little finger's side it lies on the edge of the hand, never past it
            spots[i, j] = middle + hand.side * x
            tops = [tree.ray_cast(Vector(spots[i, j] + hand.back * 0.08 + d), Vector(-hand.back), 0.12)[3]
                    for d in (0, hand.side * 0.004, -hand.side * 0.004, hand.ahead * 0.005, -hand.ahead * 0.005)]
            high[i, j] = 0.08 - min([d for d in tops if d is not None], default=0.08)
    for i in range(len(us)):  # plain sheet: bowed across once, over the highest of what is under it
        bow = np.polyfit(vs, high[i], 2)
        line = np.polyval(bow, vs)
        high[i] = line + max(0.0, (high[i] - line).max())
    high += OFF + RIDGE * np.clip(1 - np.abs(vs - 0.5) / 0.3, 0, 1)[None]
    high[[0, -1]] -= 0.005
    high[:, [0, -1]] -= 0.017  # down round the edge of the hand, or daylight shows under it
    points = spots + high[..., None] * hand.back
    mine = list(grid(build, points, "iron", hand.back, turned))
    start = len(build.at)
    for f in range(4):
        v = (wide[f] - edge[0]) / (edge[1] - edge[0])
        h = np.interp(v, vs, points[3] @ hand.back)
        q = hand.wrist + hand.ahead * (far[f] - PLATE[1] - 0.010) + hand.side * wide[f]
        stud(build, q + hand.back * (h - q @ hand.back + 0.0005), hand.back, hand.ahead, 0.0052)
    return mine + list(range(start, len(build.at)))


def finger_plates(build, hand, tree, turned):
    """A small plate on the first joint of every finger: the points of each, by its bone."""
    out = {}
    for f in FINGERS:
        bone = "Left%sProximal" % f
        a, b = hand.hero.joint(bone), hand.hero.joint("Left%sIntermediate" % f)
        along = unit(b - a)
        top = unit(hand.back - along * (hand.back @ along))
        side = np.cross(along, top)
        rows = []
        for share, lift in ((0.12, -0.002), (0.18, 0.0028), (0.84, 0.0022), (0.90, -0.002)):
            p, row = a + (b - a) * share, []
            for turn in (-1.25, -0.5, 0.5, 1.25):
                way = top * math.cos(turn) + side * math.sin(turn)
                hit = tree.ray_cast(Vector(p), Vector(way), 0.03)[3] or 0.010
                row.append(p + way * (min(hit, 0.014) + (lift if abs(turn) < 1 else min(lift, 0.0004))))
            rows.append(row)
        out[bone] = grid(build, rows, "iron", top, turned)
    return out


def marks(hand):
    """For the painter: the glove's seam along the edge of the hand, creases over the finger joints, a worn palm. Dark, or the gloves read as bare hands."""
    hero = hand.hero
    joints = [hero.joint("Left%s%s" % (f, j)) for f in FINGERS for j in ("Intermediate", "Distal")]
    joints += [hero.joint("LeftThumb" + j) for j in ("Proximal", "Distal")]

    def draw(kind, at):
        if kind == "iron":
            return np.full(len(at), BARE), np.zeros(len(at))
        near = cKDTree(np.array(joints)).query(at, distance_upper_bound=0.016)
        which = np.minimum(near[1], len(joints) - 1)
        ahead = (at - np.array(joints)[which]) @ hand.ahead
        crease = np.exp(-((ahead / 0.0016) ** 2)) * np.isfinite(near[0])
        flat = (at - hand.wrist) @ hand.back
        palm = smooth(0.0, 0.03, -flat) * ((at - hand.wrist) @ hand.ahead > 0.02)
        return ((1 - 0.25 * crease) * (1 + 0.25 * palm))[:, None] * DARK, -0.0012 * crease
    return draw


def through(build, hand, turned):
    """Millimetres by which the glove stands out through the iron over it at most, and where. Not at its TURNED edges."""
    at = np.array(build.at)
    faces = {k: [f for f, s in zip(build.faces, build.stuff) if s in k] for k in (("iron",), ("hide",))}
    iron = BVHTree.FromPolygons(at.tolist(), [f for f in faces[("iron",)] if not turned & set(f)])
    worst = 0.0, 0.0, 0.0
    for f in faces[("hide",)]:
        n = unit(np.cross(at[f[1]] - at[f[0]], at[f[2]] - at[f[0]]))
        p = at[list(f)].mean(0)
        back = iron.ray_cast(Vector(p), Vector(-n), 0.006)
        if back[0] is not None and back[1].dot(Vector(n)) > 0.3 and back[3] > worst[0]:
            worst = back[3], (p - hand.wrist) @ hand.ahead, (p - hand.wrist) @ hand.side
    return [1000 * d for d in worst]


if __name__ == "__main__":
    source, hauberk, target = sys.argv[1:4]
    hero = Hero(source)
    hand = Hand(hero, sleeves(hauberk))
    build = Build()
    at, faces, w, _ = glove(hand)
    build.points(at)
    build.add(faces, "hide")
    tree = BVHTree.FromPolygons(at.tolist(), faces)
    seen = {}
    for f in faces:  # cut along the edge of the hand and of every finger, as gloves are sewn
        n = np.cross(at[f[1]] - at[f[0]], at[f[2]] - at[f[0]])
        for i, v in enumerate(f):
            seen.setdefault(frozenset((f[i - 1], v)), set()).add(bool(n @ hand.back > 0))
    build.seams |= {e for e, ks in seen.items() if len(ks) > 1}

    def rigid(points, bone):
        global w
        w = np.vstack([w, np.zeros((len(build.at) - len(w), len(hero.names)))])
        w[list(points), hero.names.index(bone)] = 1

    turned = set()
    rigid(back_plate(build, hand, tree, turned), "LeftHand")
    for bone, points in finger_plates(build, hand, tree, turned).items():
        rigid(points, bone)
    start = len(build.at)
    cuff = Cuff(hand)
    cuff.build(build)
    rigid(range(start, len(build.at)), "LeftLowerArm")
    out = through(build, hand, turned)
    print("the glove comes %.1f mm through the iron, %.0f mm ahead of the wrist and %.0f to the thumb's side" % tuple(out))
    assert out[0] < 0.5, "it may not show there"
    ob, kinds = to_mesh(hero, build, w, "Hands_" + NAME, level, PICTURE)
    mail_paint.paint(ob, kinds, NAME.lower(), (0.0, 0.1), marks=marks(hand))
    ob["glove_top"] = TUCK  # covers.py leaves out the skin of his hands below this
    mirrored(ob)
    export(target)
    ob.data.calc_loop_triangles()
    at = np.array(build.at)[start:]
    up = (at - hand.wrist) @ hand.up
    off = at - hand.wrist - up[:, None] * hand.up
    turn = np.arctan2(off @ hand.across, off @ hand.out)
    out = np.linalg.norm(off, axis=1)
    wide = up > 0.06  # below, the sleeve has ended and the cuff lies on the glove
    sleeve = np.array([hand.reach(hand.sleeve, t, a) for t, a in zip(up[wide], turn[wide])])
    skin = np.array([hand.reach(hand.skin, t, a) for t, a in zip(up[wide], turn[wide])])
    proud, both = (out[wide] - sleeve).max(), (out[wide] - skin).max()
    print("%s: %d triangles the pair; the cuff stands at most %.1f mm off the sleeve, %.1f off his arm" % (
        os.path.basename(target), len(ob.data.loop_triangles), 1000 * proud, 1000 * both))
    assert proud <= PROUD and both <= WITH_SLEEVE, "wider than a targe's straps and other sleeves leave room for"
