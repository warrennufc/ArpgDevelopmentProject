"""Weapon-ready carry for the upper body over captured locomotion: polearm across the front,
or bow up with the draw hand on the string.

    python tools/animation/carry.py --mode polearm --blend warrior_2h.blend --weapon MainHand_Sparth \
        --clips sword_idle,walk_heavy,run_heavy --out warrior_carry.blend
    python tools/animation/carry.py --mode bow --blend hero_keyed.blend \
        --clips idle,walk,run_jog_100style --out hero_bow_ready.blend

The legs, hips and trunk keep the captured motion; only the arms (and for the bow a part
of the trunk turn) are replaced, in the chest's frame, so the weapon still bobs and
twists with the stride. Writes "<clip>_carry" (polearm) or "<clip>_bowready" (bow).

- polearm: the main hand holds the shaft in front of the belly, the head points up and
  forward across to the main-hand side, the off hand holds lower toward the butt on the
  other side (the off-hand pose on the shaft comes from two_hand.py's grip target).
- bow: the bow arm holds the bow low in front, tipped forward; the draw hand rests on the
  string with the fingers hooked, ready to draw (M, 2026-12-20).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clearance  # noqa: E402
import grip  # noqa: E402
import hold_spec  # noqa: E402
from key_bow import UP, curl, frame3, hand_axes, set_world, turn_about, two_bone  # noqa: E402

FWD = Vector((0, -1, 0))
RIGHT = FWD.cross(UP)  # -X


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=("polearm", "bow", "axeshield", "daggers", "wand", "staff", "append"), required=True)
    p.add_argument("--source", default="", help="append: the blend to take --weapon from")
    p.add_argument("--blend", required=True)
    p.add_argument("--clips", default="")
    p.add_argument("--weapon", default="MainHand_Sparth")
    p.add_argument("--spacing", type=float, default=0.38, help="polearm: metres between the hands")
    p.add_argument("--butt", type=float, default=0.10,
                   help="polearm: lower (left) hand's distance from the haft's end; axeshield: the hand's")
    p.add_argument("--bow-style", choices=("hold", "hang", "ready"), default="hold")
    p.add_argument("--tilt", type=float, default=25.0, help="daggers: degrees the blade leans from the knuckle line toward the fingers")
    p.add_argument("--shield", default="OffHand_Targe", help="axeshield: the forearm shield")
    p.add_argument("--casts", default="", help="wand: spell clips to mirror onto the wand hand")
    p.add_argument("--guard", default="", help="axeshield: attack clips that keep the main arm and get the shield guard")
    p.add_argument("--out", required=True)
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def chest_frame(pb):
    """Chest position and a yaw-only frame (forward, right) that turns with the UpperChest."""
    m = pb["UpperChest"].matrix
    side = m.to_3x3() @ Vector((1, 0, 0))
    side.z = 0
    side.normalize()
    fwd = side.cross(UP)
    if fwd.dot(FWD) < 0:
        fwd, side = -fwd, -side
    return pb["UpperChest"].head.copy(), fwd, fwd.cross(UP)


def bake_clip(rig, base, name, pose_fn, dry=False):
    sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
    f0, f1 = (int(x) for x in base.frame_range)
    poses = []
    for f in range(f0, f1 + 1):
        rig.animation_data.action = base
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(f)
        vl.update()
        pose_fn()
        poses.append({b.name: b.matrix_basis.copy() for b in pb})
    if dry:  # a planning pass (HandPlan): the poses are thrown away
        return
    old = bpy.data.actions.get(name)
    if old and old is not base:  # a rebuild replaces the clip (copy() would name it .001)
        bpy.data.actions.remove(old)
    act = base.copy()
    act.name = name
    act.use_fake_user = True
    rig.animation_data.action = act
    prev = {}
    for i, p in enumerate(poses):
        sc.frame_set(f0 + i)
        for b in pb:
            b.matrix_basis = p[b.name]
            q = b.rotation_quaternion
            if b.name in prev and q.dot(prev[b.name]) < 0:
                b.rotation_quaternion = -q
            prev[b.name] = b.rotation_quaternion.copy()
            b.keyframe_insert("rotation_quaternion", frame=f0 + i, group=b.name)
    print(f"  {name}: {len(poses)} frames")


def rest_hands(rig):
    """Each hand's rest matrix, knuckle point, knuckle line and palm normal."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    out = {}
    for side in ("Left", "Right"):
        k, across, palm = hand_axes(pb, side)
        out[side] = (pb[side + "Hand"].matrix.copy(), k, across, palm)
    return out


def place_hand(pb, side, rest, across_t, palm_t, knuckle_t, pole):
    """Put a hand with its knuckle line along across_t, palm facing palm_t and knuckles at
    knuckle_t; the arm reaches it with the two-bone IK (elbow toward pole)."""
    m0, k0, across0, palm0 = rest[side]
    rot = frame3(across_t, palm_t) @ frame3(across0, palm0).transposed()
    rot = rot.to_quaternion().to_matrix()  # a pure rotation, whatever the inputs
    m = (rot @ m0.to_3x3()).to_4x4()
    m.translation = knuckle_t - rot @ (k0 - m0.translation)
    two_bone(pb, side, m.translation, pole)
    pb[side + "Hand"].matrix = m
    bpy.context.view_layer.update()


# Wrist limits relative to the rest pose, in degrees, from the captured clips (UAL walk, run,
# sword, punch, throw, spell; 100STYLE runs): flexion -26..72, deviation -31..60 at the
# extremes. A comfortable hold stays well inside them; past them the hand reads as broken.
WRIST_FLEX = (-35.0, 55.0)
WRIST_DEV = (-25.0, 35.0)
WRIST_TWIST = 70.0  # roll left in the wrist itself; the forearm should carry the rest
# A power grip holds a haft obliquely across the palm, from the base of the index finger to
# the heel of the hand, not along the knuckle line (Napier 1956, "The prehensile movements
# of the human hand"; the oblique palmar grip). ~20 deg here.
GRIP_DIAG = 20.0
POLE_SPAN = 140  # deg the elbow may swing round the shoulder-wrist line from its default
ARM_BONES = ("UpperArm", "LowerArm", "Hand")
_REST_WRIST = {}


_HAND_LOCAL = {}


def wrist_angles(pb, side):
    """(flexion, deviation, twist) of the wrist in degrees: the forearm direction seen in
    the hand's frame, and the hand's roll about the forearm. The palm normal and knuckle line
    are read in the Hand bone's own frame (taken from the uncurled rest hand), so a finger
    grip curling the fingers does not change the measurement."""
    lo, h = pb[side + "LowerArm"], pb[side + "Hand"]
    f = (lo.tail - lo.head).normalized()
    hd = (h.tail - h.head).normalized()
    m = h.matrix.to_3x3()
    if side in _HAND_LOCAL:
        palm = (m @ _HAND_LOCAL[side][0]).normalized()
        across = (m @ _HAND_LOCAL[side][1]).normalized()
    else:
        palm = (pb[side + "MiddleProximal"].matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
        across = (pb[side + "IndexProximal"].head - pb[side + "LittleProximal"].head).normalized()
    flex = math.degrees(math.atan2(f.dot(palm), f.dot(hd)))
    dev = math.degrees(math.atan2(f.dot(across), f.dot(hd)))
    rel = (lo.matrix.to_3x3().inverted() @ m).to_quaternion()
    twist = math.degrees(2 * math.atan2(rel.y, rel.w))
    return flex, dev, (twist + 180) % 360 - 180


def rest_wrists(rig):
    pb = rig.pose.bones
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    for side in ("Left", "Right"):
        mi = pb[side + "Hand"].matrix.to_3x3().inverted()
        palm = (pb[side + "MiddleProximal"].matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
        across = (pb[side + "IndexProximal"].head - pb[side + "LittleProximal"].head).normalized()
        _HAND_LOCAL[side] = (mi @ palm, mi @ across)
        _REST_WRIST[side] = wrist_angles(pb, side)
    return dict(_REST_WRIST)


def wrist_cost(pb, side):
    """How far past a comfortable wrist the current pose is (0 = comfortable)."""
    r = _REST_WRIST.get(side, (0.0, 0.0, 0.0))
    fl, dv, tw = (a - b for a, b in zip(wrist_angles(pb, side), r))
    fl, dv, tw = ((x + 180) % 360 - 180 for x in (fl, dv, tw))
    c = 0.0
    for x, (lo, hi) in ((fl, WRIST_FLEX), (dv, WRIST_DEV)):
        c += (max(0.0, x - hi) + max(0.0, lo - x)) ** 2
    c += 0.3 * max(0.0, abs(tw) - WRIST_TWIST) ** 2
    return c


def hide_meshes(hide, objs=None):
    """Hide the skinned meshes while solving (pose updates then cost ~0.2 ms, not ~30 ms);
    call again with hide=False and the returned list to show them before measuring."""
    if hide:
        objs = [o for o in bpy.data.objects if o.type == "MESH" and not o.hide_viewport]
    for o in objs or []:
        o.hide_viewport = hide
    bpy.context.view_layer.update()
    return objs


CLEAR = {}  # "body": clearance.Body, set by use_body(); empty = no clearance pricing
CLEAR_TOL = 0.3  # cm of overlap that counts as touching


def use_body(rig):
    """Fit the body proxy (clearance.Body) the planners price clipping against, and the
    rig's scale against the hold spec's 1.85 m hero. Call with the meshes visible, before
    hide_meshes()."""
    CLEAR["body"] = clearance.Body(rig)
    top = max((ob.matrix_world @ v.co).z for ob in bpy.data.objects if ob.name == "Body" for v in ob.data.vertices)
    CLEAR["scale"] = top / hold_spec.H
    CLEAR["hips"] = rig.data.bones["Hips"].head_local.z
    return CLEAR["body"]


def hero_frame(pb, ride=0.5, bob=1.0):
    """The hold spec's frame: origin on the floor under the pelvis, lifted by `bob` of the
    pelvis's rise and fall so the hands ride the stride (less than 1: the arms soak some of
    it up); forward between the travel line (ride 0) and the chest's heading (ride 1: a
    two-handed hold rides the chest fully, so the arms do not pump); and the hero's right."""
    _, fwd, _ = chest_frame(pb)
    fwd = (fwd * ride + FWD * (1.0 - ride)).normalized()
    hips = pb["Hips"].head
    return Vector((hips.x, hips.y, (hips.z - CLEAR.get("hips", hips.z)) * bob)), fwd, fwd.cross(UP)


def spec_point(frame, p):
    """A hold-spec position (forward, right, height at H = 1.85 m) in world space."""
    o, fwd, right = frame
    k = CLEAR.get("scale", 1.0)
    return o + (fwd * p[0] + right * p[1] + UP * p[2]) * k


def spec_dir(frame, d):
    _, fwd, right = frame
    return (fwd * d[0] + right * d[1] + UP * d[2]).normalized()


class Pump:
    """The captured arm swing of a locomotion clip: for each frame and arm, how far the arm
    hangs forward (+) or back (-) of its average, in radians about the hero's right. A
    weapon arm keeps a share of it (hold_spec "pump"), so the loaded arm still moves with
    the stride, only less than a free one."""

    def __init__(self, rig, base):
        sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
        self.f0, f1 = (int(x) for x in base.frame_range)
        self.swing = {"Left": [], "Right": []}
        rig.animation_data.action = base
        for f in range(self.f0, f1 + 1):
            for b in pb:
                b.matrix_basis = Matrix.Identity(4)
            sc.frame_set(f)
            vl.update()
            _, fwd, _ = hero_frame(pb)
            for side, out in self.swing.items():
                v = pb[side + "Hand"].head - pb[side + "UpperArm"].head
                out.append(math.atan2(v.dot(fwd), -v.dot(UP)))
        for side, out in self.swing.items():
            mean = sum(out) / len(out)
            self.swing[side] = [x - mean for x in out]

    def angle(self, side, share):
        i = min(max(bpy.context.scene.frame_current - self.f0, 0), len(self.swing[side]) - 1)
        return share * self.swing[side][i]

    def carry(self, pb, side, right, share, point, axis=None):
        """point (and a weapon axis) swung about the shoulder by this frame's share of the
        captured arm swing."""
        rot = Matrix.Rotation(self.angle(side, share), 3, right)
        s = pb[side + "UpperArm"].head
        p = s + rot @ (point - s)
        return p if axis is None else (p, rot @ axis)

    def damp(self, pb, side, right, share):
        """Scale the captured swing of a free arm down to `share` of itself (the string
        hand in a bow run pumps two thirds of a free arm)."""
        rot = Matrix.Rotation(-self.angle(side, 1.0 - share), 3, right)
        s = pb[side + "UpperArm"].head.copy()
        wrist, elbow = pb[side + "Hand"].head.copy(), pb[side + "LowerArm"].head.copy()
        hand = pb[side + "Hand"].matrix.copy()
        out = elbow - (s + wrist) / 2
        two_bone(pb, side, s + rot @ (wrist - s), s + rot @ (elbow + out - s))
        bpy.context.view_layer.update()
        m = (rot @ hand.to_3x3()).to_4x4()
        m.translation = pb[side + "LowerArm"].tail
        set_world(pb, side + "Hand", m)
        bpy.context.view_layer.update()


def clip_penalty(cm):
    """Price of `cm` centimetres of overlap, on the scale of wrist_cost (deg^2 past the
    limits): 1 cm costs as much as a wrist 11 deg past its limit, 3 cm as much as 27 deg."""
    cm = max(0.0, cm - CLEAR_TOL)
    return 60.0 * cm * cm + 60.0 * cm


def clear_cost(pb, side, held=()):
    """Clipping price of the current arm pose: the arm's skin in the trunk or head, and any
    held object (clearance.Held) in the trunk, head or legs."""
    body = CLEAR.get("body")
    if body is None:
        return 0.0
    body.update_limbs(pb, (side + "UpperArm", side + "LowerArm"))
    cm = body.arm_depth(side) * 100
    for h in held:
        cm = max(cm, float(body.depth(h.world(pb), limbs=clearance.LEGS).max()) * 100)
    return clip_penalty(cm)


ELBOW_WEIGHT = float(os.environ.get("ELBOW_WEIGHT", "0.02"))  # per deg^2 the elbow swings off its natural hang


class GridPlan:
    """A two-pass plan over a small grid of two pose parameters (a, b) per frame.

    Run the clip's frames twice. On the first pass step() scores every (a, b) pair for the
    frame (and leaves the frame's cheapest pose so later code sees a sane arm); solve()
    then finds the cheapest path through the frames (a Viterbi search that prices
    frame-to-frame change), and smooths it. On the second pass step() applies the path."""

    def __init__(self, a_values, b_values, change=float(os.environ.get("PLAN_CHANGE", "0.6")), wrap=False):
        self.rolls, self.poles = list(a_values), list(b_values)
        self.change, self.wrap = change, wrap
        self.tables, self.path, self.i = [], None, 0

    def step(self, pb, names, pose, cost):
        """pose(a, b) poses the bones in `names` from their current basis; cost() prices
        the result."""
        base = {n: pb[n].matrix_basis.copy() for n in names}
        # the arm IK reads bone heads and tails, so make sure they are evaluated: a stale pose
        # here gave a different arm than the one the plan scored (seen as wrist folds)
        bpy.context.view_layer.update()
        body = CLEAR.get("body")
        if body is not None:
            body.update(pb)

        def at(a, b, times=1):
            for _ in range(times):
                for n in names:
                    pb[n].matrix_basis = base[n]
                bpy.context.view_layer.update()
                pose(a, b)
            return cost(a, b)

        if self.path is not None:
            a, b = self.path[self.i]
            planned = self.planned[self.i]
            self.i += 1
            # applied twice from the same start: the first pass settles the arm chain the
            # same way the planning pass had it when it scored this pose
            if at(a, b, 2) <= 2 * planned + 400:
                return
            # safety net: the smoothed path landed on a bad pose; take this frame's best instead
            self.fallbacks += 1
            best = min(((at(a, b), a, b) for a in self.rolls for b in self.poles), key=lambda x: x[0])
            at(best[1], best[2])
            return
        row = [at(a, b) for a in self.rolls for b in self.poles]
        self.tables.append(row)
        best = min(range(len(row)), key=row.__getitem__)
        at(self.rolls[best // len(self.poles)], self.poles[best % len(self.poles)])

    def solve(self):
        nr, npo = len(self.rolls), len(self.poles)
        states = [(i, j) for i in range(nr) for j in range(npo)]

        def droll(a, b):
            d = abs(self.rolls[a] - self.rolls[b])
            return min(d, 360 - d) if self.wrap else d

        # transition cost, factored: roll and elbow change are priced separately
        tr_r = [[self.change * droll(a, b) ** 2 for b in range(nr)] for a in range(nr)]
        tr_p = [[self.change * (self.poles[a] - self.poles[b]) ** 2 for b in range(npo)] for a in range(npo)]
        cost = list(self.tables[0])
        back = []
        for row in self.tables[1:]:
            # min over previous (i, j) of cost + tr_r[i][a] + tr_p[j][b], done in two steps
            m1 = [[min(cost[i * npo + j] + tr_r[i][a] for i in range(nr)) for j in range(npo)] for a in range(nr)]
            a1 = [[min(range(nr), key=lambda i: cost[i * npo + j] + tr_r[i][a]) for j in range(npo)] for a in range(nr)]
            new, bk = [], []
            for a, b in states:
                j = min(range(npo), key=lambda j: m1[a][j] + tr_p[j][b])
                new.append(m1[a][j] + tr_p[j][b] + row[a * npo + b])
                bk.append(a1[a][j] * npo + j)
            cost, back = new, back + [bk]
        k = min(range(len(cost)), key=cost.__getitem__)
        idx = [k]
        for bk in reversed(back):
            k = bk[k]
            idx.append(k)
        idx.reverse()
        rolls = [self.rolls[k // npo] for k in idx]
        poles = [self.poles[k % npo] for k in idx]
        if self.wrap:  # unwrap so the smoothing never averages across +-180
            for n in range(1, len(rolls)):
                rolls[n] += 360 * round((rolls[n - 1] - rolls[n]) / 360)
        self.path = list(zip(_smooth(rolls), _smooth(poles)))
        self.planned = [self.tables[n][k] for n, k in enumerate(idx)]
        self.i, self.fallbacks = 0, 0
        return max(self.tables[n][k] for n, k in enumerate(idx))


class HandPlan(GridPlan):
    """Plans one hand's hold on a shaft over a whole clip: the hand's roll about the shaft
    and the elbow's swing about the shoulder-wrist line, chosen so the wrist stays inside
    human limits and the arm stays out of the body, with no pops between frames.

    roll_span limits the roll about palm_nom; roll_weight prices it (for the hand that
    carries the blade, rolling turns the edge)."""

    def __init__(self, roll_span=180, roll_weight=0.0, change=float(os.environ.get("PLAN_CHANGE", "0.6")),
                 diag=0.0, comfort=0.0):
        super().__init__([x for x in range(-180, 180, 15) if abs(x) <= roll_span],
                         range(-POLE_SPAN, POLE_SPAN + 1, 20), change, wrap=roll_span >= 180)
        self.diag, self.roll_weight = diag, roll_weight
        self.comfort = comfort  # price on any wrist bend at all, for a hold that should look relaxed

    def hold(self, pb, side, rest, axis, palm_nom, shaft_pt, r, pole_nom, held=()):
        def pose(roll, pa):
            _hold_at(pb, side, rest, axis, palm_nom, shaft_pt, r, pole_nom, roll, pa, self.diag)

        def cost(roll, pa):
            c = wrist_cost(pb, side) + self.roll_weight * roll * roll + ELBOW_WEIGHT * pa * pa
            if self.comfort:
                fl, dv, _ = (((x - y) + 180) % 360 - 180 for x, y in zip(
                    wrist_angles(pb, side), _REST_WRIST.get(side, (0.0, 0.0, 0.0))))
                c += self.comfort * (fl * fl + dv * dv)
            return c + clear_cost(pb, side, held)

        self.step(pb, [side + b for b in ARM_BONES], pose, cost)


def _smooth(v, passes=int(os.environ.get("PLAN_SMOOTH", "2")), jump=25):
    """Soften the grid steps of a planned path. A frame next to a big jump is left alone:
    averaging across it would pass through the bad poses the plan stepped round."""
    for _ in range(passes):
        out = list(v)
        for n in range(1, len(v) - 1):
            if abs(v[n - 1] - v[n]) <= jump and abs(v[n + 1] - v[n]) <= jump:
                out[n] = (v[n - 1] + 2 * v[n] + v[n + 1]) / 4
        v = out
    return v


class Push:
    """Moves a hold out of the body, smoothly over a clip (two passes, like GridPlan).

    shift(measure) is called once per frame. measure(v) poses or places the hold moved by
    the vector v and returns (points, radii): spheres standing for the weapon, the fists
    or the arm. On the planning pass shift() walks v out along the body's surface normal
    at the deepest sphere until nothing overlaps, and records it; solve() then widens each
    push over the frames around it and smooths, so the weapon eases away from the body and
    back instead of jumping; on the second pass shift() starts from that eased push and
    only tops it up if something still overlaps."""

    def __init__(self, loop=False, margin=hold_spec.CLEARANCE, limit=0.30, limbs=clearance.LEGS):
        self.loop, self.margin, self.limit, self.limbs = loop, margin, limit, limbs
        self.raw, self.path, self.i = [], None, 0

    def _resolve(self, measure, v):
        body = CLEAR.get("body")
        if body is None:
            measure(v)
            return v
        for _ in range(10):
            pts, rad = measure(v)
            sd = body.sd(pts, self.limbs) - rad
            k = int(np.argmin(sd))
            if sd[k] >= self.margin - 0.002:
                break
            v = v + body.normal(pts[k], self.limbs) * (self.margin - sd[k])
            n = np.linalg.norm(v)
            if n > self.limit:
                v = v * (self.limit / n)
        return v

    def shift(self, pb, measure):
        body = CLEAR.get("body")
        if body is not None:
            bpy.context.view_layer.update()
            body.update(pb)
        if self.path is None:
            v = self._resolve(measure, np.zeros(3))
            self.raw.append(v)
        else:
            v = self._resolve(measure, self.path[self.i])
            self.i += 1
        measure(v)
        return Vector(v)

    def solve(self, reach=4, passes=4):
        raw = np.array(self.raw)
        n = len(raw)
        idx = (lambda k: k % n) if self.loop else (lambda k: min(max(k, 0), n - 1))
        wide = np.array([max((raw[idx(k)] for k in range(f - reach, f + reach + 1)), key=np.linalg.norm)
                         for f in range(n)])
        for _ in range(passes):
            wide = np.array([(wide[idx(f - 1)] + 2 * wide[f] + wide[idx(f + 1)]) / 4 for f in range(n)])
        self.path, self.i = wide, 0
        return float(np.linalg.norm(raw, axis=1).max()) if n else 0.0


def shaft_spheres(p, axis, t, rad, fists=()):
    """Spheres along a shaft through p (numpy (3,)) with direction axis: centres p + axis*t
    with radii rad, plus a fist-sized sphere at each point in fists."""
    pts = p + np.outer(t, axis)
    if len(fists):
        pts = np.vstack([pts, np.array(fists)])
        rad = np.concatenate([rad, np.full(len(fists), FIST_R)])
    return pts, rad


FIST_R = 0.045  # m, a closed fist round a haft


def shaft_profile(weapon, hand_pt, cap=0.05, step=0.05):
    """(t, radius) spheres standing for a long weapon: every `step` metres along its main
    axis, t measured from the point on the axis next to hand_pt (positive toward the far
    end from the hand's short side... the end the weapon points with), radius the widest
    the weapon is there, capped (a blade is flat, not a ball). Call at rest, weapon seated."""
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, d, _, _ = grip.pca(verts)
    ts = np.array([(v - centroid).dot(d) for v in verts])
    rs = np.array([((v - centroid) - d * (v - centroid).dot(d)).length for v in verts])
    t0 = (hand_pt - centroid).dot(d)
    if ts.max() - t0 < t0 - ts.min():  # axis from the hand toward the long end
        ts, t0 = -ts, -t0
    out_t, out_r = [], []
    for lo in np.arange(ts.min(), ts.max() + 1e-6, step):
        sel = (ts >= lo - step / 2) & (ts <= lo + step / 2)
        if sel.any():
            out_t.append(lo - t0)
            out_r.append(min(float(rs[sel].max()), cap))
    return np.array(out_t), np.array(out_r)


CLAVICLE_SHARE = 0.3  # share of the reach the collarbone takes (shrug, protraction)
CLAVICLE_MAX = 22.0  # deg


def reach_clavicle(pb, side, target):
    """Turn the collarbone so the shoulder joint moves toward the hand's target, the way a
    real shoulder girdle shrugs for an overhead reach and protracts for a forward one. A
    clavicle that never moves is what makes reaching arms read as a stick figure."""
    cl, up = pb[side + "Shoulder"], pb[side + "UpperArm"]
    d = up.head - cl.head
    want = target - up.head
    if want.length < 1e-6:
        return
    k = CLAVICLE_SHARE * min(1.0, max(0.0, want.length - 0.30) / 0.25)  # only a long reach moves it
    new = (d.normalized() + want.normalized() * k).normalized()
    ang = d.angle(new)
    if ang < 1e-4:
        return
    turn_about(pb, side + "Shoulder", min(ang, math.radians(CLAVICLE_MAX)), d.cross(new).normalized())


def grip_across(side, axis, palm, diag):
    """Knuckle line for a fist whose haft runs along axis, diag degrees oblique across the
    palm (index end toward the fingers, little-finger end toward the heel of the hand)."""
    h = palm.cross(axis) if side == "Right" else axis.cross(palm)
    if side == "Left":  # mirrored hand: the same oblique lies the other way round the palm
        diag = -diag
    c, s = math.cos(math.radians(diag)), math.sin(math.radians(diag))
    return (axis * c - h.normalized() * s).normalized()


def _hold_at(pb, side, rest, axis, palm_nom, shaft_pt, r, pole_nom, roll, pa, diag=0.0):
    palm = Matrix.Rotation(math.radians(roll), 3, axis) @ palm_nom
    across = grip_across(side, axis, palm, diag)
    knuckle = knuckles_for(side, across, palm, shaft_pt, r)
    shoulder = pb[side + "UpperArm"].head
    reach = (knuckle - shoulder).normalized()
    pole = shoulder + Matrix.Rotation(math.radians(pa), 3, reach) @ (pole_nom - shoulder)
    place_hand(pb, side, rest, across, palm, knuckle, pole)


def knuckles_for(side, across, palm, shaft_pt, r):
    """Knuckle point that puts a shaft of radius r (through shaft_pt) in the palm."""
    hand_dir = palm.cross(across) if side == "Right" else across.cross(palm)
    return shaft_pt - palm * (r + grip.PALM) + hand_dir.normalized() * grip.seat_back(r)


def shaft_geometry(weapon):
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    # the haft itself, not the mesh's main axis: a one-sided head pulls that off the haft
    centroid, to_head, _ = grip.haft_line(verts)
    tt = [(p - centroid).dot(to_head) for p in verts]
    top = max(tt)
    head_pts = [p for p, x in zip(verts, tt) if x > top - 0.35]
    hc = sum(head_pts, Vector()) / len(head_pts)
    blade = (hc - centroid) - to_head * (hc - centroid).dot(to_head)
    return centroid, to_head, blade.normalized(), min(tt)


def reseat(rig, weapon, rest, butt, r, diag=0.0):
    """Re-seat a hafted weapon in the right hand the way a hammer grip holds an axe: haft
    along the knuckle line (thumb toward the head), blade in line with the knuckles, the
    hand `butt` metres from the end of the haft. diag (deg) lays the haft obliquely across
    the palm, as a real power grip does (see GRIP_DIAG). Returns the fitted finger rotations."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    m0, k0, across_k, palm0 = rest["Right"]
    hand_k = palm0.cross(across_k).normalized()
    c, sn = math.cos(math.radians(diag)), math.sin(math.radians(diag))
    across0 = (across_k * c + hand_k * sn).normalized()  # the haft's line in the fist
    hand_dir0 = (hand_k * c - across_k * sn).normalized()
    centroid, to_head, blade, t_butt = shaft_geometry(weapon)
    q = centroid + to_head * (t_butt + butt)
    seat = k0 - hand_k * grip.seat_back(r) + palm0 * (r + grip.PALM)
    rot = frame3(across0, hand_dir0) @ frame3(to_head, blade).transposed()
    weapon.matrix_world = Matrix.Translation(seat) @ rot.to_4x4() @ Matrix.Translation(-q) @ weapon.matrix_world
    vl.update()
    for fb in [b for b in pb if b.name.startswith("Right") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    grip.remember_seat(rig, "Right", weapon.name, ("cyl", seat, across0, r))
    return grip.close_hand(rig, "Right", ("cyl", seat, across0, r))


def haft_radius(weapon):
    """Median distance of the haft's verts from its axis, over the 15 cm above the butt."""
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, to_head, _, t_butt = shaft_geometry(weapon)
    rs = sorted(((p - centroid) - to_head * (p - centroid).dot(to_head)).length
                for p in verts if (p - centroid).dot(to_head) < t_butt + 0.15)
    return rs[len(rs) // 2] if rs else 0.016


SHIELD_SEAT = tuple(float(x) for x in os.environ.get("SHIELD_SEAT", "0.055,0.62").split(","))
GUARD_ARM = hold_spec.HOLDS["targe"]["wrist"]


GUARD_FROM = ["pelvis"]
SHIELD_RIDE = float(os.environ.get("SHIELD_RIDE", "0.5"))  # share of the chest's heading a carried guard follows
SHIELD_LEAN = float(os.environ.get("SHIELD_LEAN", "0.0"))  # share of the chest's lean it follows
SHIELD_OUT_COST = float(os.environ.get("SHIELD_OUT_COST", "1.5"))  # per cm slid to the side


def shield_guard(rig, shield):
    """Returns a function that holds a forearm-strapped shield across the front of the
    chest: the forearm level and angled in toward the body's centre, the elbow out and
    down, the shield's face rolled to the front (slightly up), the hand a strap fist.
    This is the targe guard of sword-and-shield practice: the shield covers chin to belt
    on the off side and the weapon works over or round it."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    lo = pb["LeftLowerArm"]
    verts = [shield.matrix_world @ v.co for v in shield.data.vertices]
    c = sum(verts, Vector()) / len(verts)
    cov = Matrix(((0, 0, 0), (0, 0, 0), (0, 0, 0)))
    for p in verts:
        d = p - c
        for i in range(3):
            for j in range(3):
                cov[i][j] += d[i] * d[j]
    n = min_axis(cov)
    mid = (lo.head + lo.tail) / 2
    if (c - mid).dot(n) < 0:
        n = -n
    # Seat the board the way a strapped shield sits: its back face a forearm's thickness in
    # front of the arm bone (as Art exports it the board passes through the arm, and with it
    # through the upper arm and chest whenever the elbow bends), its centre nearer the fist
    # than the elbow so the elbow-side rim clears the upper arm.
    axis = (lo.tail - lo.head).normalized()
    half = max(sorted(abs((p - c).dot(n)) for p in verts)[int(len(verts) * 0.95)], 0.008)
    move = n * (SHIELD_SEAT[0] + half - (c - mid).dot(n))
    move += axis * (SHIELD_SEAT[1] * (lo.tail - lo.head).length - (c - lo.head).dot(axis))
    shield.matrix_world = Matrix.Translation(move) @ shield.matrix_world
    vl.update()
    print(f"  {shield.name}: seated {move.length * 100:.1f} cm off Art's attachment")
    n_local = lo.matrix.to_3x3().transposed() @ n
    fist = bpy.data.actions.get("grip_" + shield.name)
    if fist:
        rig.animation_data.action = fist
        bpy.context.scene.frame_set(0)
        vl.update()
        fist_q = {b.name: b.rotation_quaternion.copy() for b in pb
                  if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)}
        rig.animation_data.action = None
    else:
        fist_q = grip.strap_fist(rig, "Left")

    disc = clearance.Disc(shield)
    held = clearance.Held(rig, shield, extra=disc.samples())
    arm_names = ("LeftUpperArm", "LeftLowerArm")

    arm_len = (pb["LeftLowerArm"].head - pb["LeftUpperArm"].head).length + (
        pb["LeftHand"].head - pb["LeftLowerArm"].head).length

    def guard(chest, fwd, right, plan=None, release=False):
        """plan: a shield_plan() (two passes over the clip). For carries it slides the guard
        out to the shield side and up when a knee or the belly would come through it. With
        release=True (attack clips) its second axis instead lets the arm go back toward the
        captured motion: in a deep lunge the trunk folds onto the lead thigh and there is no
        room for a guard between them, so the shield arm does what the captured fighter's
        free arm did, and returns to the guard as the body straightens."""
        if plan is None:
            return guard_at(fwd, 0.0, 0.0, None, 0.0)
        cap = dict(wrist=pb["LeftHand"].head.copy(), elbow=pb["LeftLowerArm"].head.copy(),
                   shoulder=pb["LeftUpperArm"].head.copy(),
                   normal=lo.matrix.to_3x3() @ n_local,
                   pose={n: pb[n].matrix_basis.copy() for n in arm_names + ("LeftHand",)})

        def cost(out, b):
            body = CLEAR["body"]
            body.update_limbs(pb, arm_names)
            cm = body.arm_depth("Left") * 100
            cm = max(cm, float(body.depth(held.world(pb), limbs=clearance.LEGS).max()) * 100)
            reach = (pb["LeftHand"].head - pb["LeftUpperArm"].head).length / arm_len
            lock = max(0.0, reach - 0.93) * 100  # % of arm length past a soft elbow
            guard_lock = 0.0 if release and b >= 100 else 40.0 * lock * lock
            return clip_penalty(cm) + SHIELD_OUT_COST * out + (2.0 if release else 1.0) * b + guard_lock

        def pose(out, b):
            if release:
                guard_at(fwd, out / 100, 0.0, cap, b / 100)
            else:
                guard_at(fwd, out / 100, b / 100, None, 0.0)

        plan.step(pb, arm_names + ("LeftHand",), pose, cost)

    def guard_at(face, out, ahead, cap, rel):
        sl = pb["LeftUpperArm"].head.copy()
        # Elbow bent about a right angle: upper arm hanging by the ribs, forearm level and
        # angled in across the front. (The first guard put the wrist 0.56 m from the
        # shoulder, further than the arm is long, which locked the elbow and dragged the
        # upper arm through the corner of the chest.)
        # The guard rides on the chest itself (its lean and twist, not only its heading), the
        # way a fighter keeps the shield tucked to the body while the weapon side swings:
        # however far the trunk bends into a blow, the arm keeps its distance from the ribs.
        uc = pb["UpperChest"]
        turn = uc.matrix.to_3x3() @ uc.bone.matrix_local.to_3x3().inverted()
        fwd, right, up = turn @ FWD, turn @ RIGHT, turn @ UP
        # ... but only part of its heading: when the stance blades the chest away, the
        # shield still squares up to the front (the shield shoulder is back, the arm reaches)
        flat = Vector((fwd.x, fwd.y, 0.0))
        if cap is None and flat.length > 1e-4:
            # a carry (not an attack): the guard hangs from the shoulder in an upright
            # frame, so a hunched stance does not fold the forearm into the belly
            flat.normalize()
            yaw = math.atan2(flat.cross(FWD).z, flat.dot(FWD))
            f2 = Matrix.Rotation(yaw * (1.0 - SHIELD_RIDE), 3, UP) @ flat
            r2 = f2.cross(UP)
            fwd, right, up = (fwd.lerp(f2, 1.0 - SHIELD_LEAN).normalized(), right.lerp(r2, 1.0 - SHIELD_LEAN).normalized(),
                              up.lerp(UP, 1.0 - SHIELD_LEAN).normalized())
        # the slide is in the hero's upright frame: out to the shield side, and up and ahead
        side = face.cross(UP)
        slide = -side * out + UP * ahead + face * (0.5 * ahead)
        wrist = sl + fwd * GUARD_ARM[0] + right * GUARD_ARM[1] + up * GUARD_ARM[2] + slide
        if cap is None and flat.length > 1e-4 and GUARD_FROM[0] == "pelvis":
            # standing and walking: how far forward is measured from the pelvis, not the
            # shoulder, so the forearm keeps the same room in front of the belly upright or
            # hunched (the run leans the whole trunk, and there it stays with the shoulder)
            wrist += fwd * (pb["Hips"].head + fwd * GUARD_ARM[0] + slide - wrist).dot(fwd)
        # elbow forward of the ribs and out, so the forearm lies across the front and the
        # board faces the enemy instead of the off side
        pole = sl - right * 0.30 - up * 0.30 + fwd * 0.05 + slide
        # the face stays upright toward the enemy, turned out to the shield side (5.2)
        t = math.radians(hold_spec.HOLDS["targe"]["face_out"])
        want = face * math.cos(t) - side * math.sin(t)
        if cap is not None and rel > 0:
            if rel >= 0.999:  # fully released: exactly the captured arm
                for n, m in cap["pose"].items():
                    pb[n].matrix_basis = m
                vl.update()
                return
            mid = (cap["shoulder"] + cap["wrist"]) / 2
            out_dir = cap["elbow"] - mid
            cap_pole = cap["elbow"] + (out_dir.normalized() * 0.3 if out_dir.length > 1e-4 else -UP * 0.3)
            wrist = wrist.lerp(cap["wrist"], rel)
            pole = pole.lerp(cap_pole, rel)
            want = want.normalized().slerp(cap["normal"].normalized(), rel)
        two_bone(pb, "Left", wrist, pole)
        vl.update()
        axis = (lo.tail - lo.head).normalized()
        now = lo.matrix.to_3x3() @ n_local
        now, want = now - axis * now.dot(axis), want - axis * want.dot(axis)
        ang = now.angle(want, 0.0)
        if now.cross(want).dot(axis) < 0:
            ang = -ang
        m = lo.matrix.copy()
        rm = Matrix.Rotation(ang, 3, axis) @ m.to_3x3()
        m2 = rm.to_4x4()
        m2.translation = m.translation
        lo.matrix = m2
        vl.update()
        pb["LeftHand"].matrix_basis = Matrix.Identity(4)
        for nme, qq in fist_q.items():
            pb[nme].rotation_quaternion = qq
        vl.update()

    return guard


def shield_plan():
    """Plan for shield_guard's slide: out to the shield side 0-32 cm, and either up (and
    half as far ahead) 0-18 cm, or with release=True in guard(), 0-100% back to the
    captured arm."""
    return GridPlan(range(0, 33, 8), range(0, 19, 6))


def shield_release_plan():
    return GridPlan(range(0, 25, 8), range(0, 101, 20), change=0.06)


def placeholder_prop(rig, name, side, rest, radius, lo, hi, bow=0.0, diag=0.0):
    """PLACEHOLDER weapon mesh until Art models it (issue #78 for the staff): a plain shaft
    of the given radius lying in the hand's grip at rest, from lo to hi metres along the
    knuckle line (thumb side positive), parented to the hand bone. bow > 0 bends it into a
    bow stave whose tips sit that far toward the palm side... toward the archer, and adds
    the string. Lets the clip checks measure angle and clearance and lets reviewers see it."""
    old = bpy.data.objects.get(name)
    if old:
        bpy.data.objects.remove(old)
    for stale in [m for m in bpy.data.meshes if m.name.split(".")[0] == name and not m.users]:
        bpy.data.meshes.remove(stale)
    pb = rig.pose.bones
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    m0, k0, across, palm = rest[side]
    palm = (palm - across * palm.dot(across)).normalized()  # as place_hand's frame3 reads it
    hand_dir = (palm.cross(across) if side == "Right" else across.cross(palm)).normalized()
    seat = k0 + palm * (radius + grip.PALM) - hand_dir * grip.seat_back(radius)
    if diag:  # the shaft lies diag degrees oblique to the knuckle line (see grip_across)
        c, sn = math.cos(math.radians(diag)), math.sin(math.radians(diag))
        across = (across * c + hand_dir * sn).normalized()
    back = across.cross(palm) if side == "Left" else palm.cross(across)  # toward the string
    back = -hand_dir if bow else back
    n = 24
    verts, faces = [], []
    u, v = palm, across.cross(palm).normalized()

    def ring(c, rad):
        i0 = len(verts)
        for k in range(8):
            t = 2 * math.pi * k / 8
            verts.append(tuple(c + (u * math.cos(t) + v * math.sin(t)) * rad))
        return i0

    prev = None
    for i in range(n + 1):
        t = lo + (hi - lo) * i / n
        x = (2 * i / n - 1)
        c = seat + across * t + back * (bow * x * x)
        taper = radius * (1.0 - 0.45 * abs(x)) if bow else radius
        cur = ring(c, taper)
        if prev is not None:
            for k in range(8):
                faces.append((prev + k, prev + (k + 1) % 8, cur + (k + 1) % 8, cur + k))
        prev = cur
    if bow:  # the string: a thin strip between the tips
        a, b = seat + across * lo + back * bow, seat + across * hi + back * bow
        i0 = len(verts)
        for c in (a, b):
            for d in (u * 0.002, -u * 0.002, v * 0.002, -v * 0.002):
                verts.append(tuple(c + d))
        faces += [(i0, i0 + 1, i0 + 5, i0 + 4), (i0 + 2, i0 + 3, i0 + 7, i0 + 6)]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new(name + "_placeholder")
    mat.diffuse_color = (0.33, 0.22, 0.12, 1)
    me.materials.append(mat)
    ob.parent, ob.parent_type, ob.parent_bone = rig, "BONE", side + "Hand"
    bpy.context.view_layer.update()
    # the verts were laid out in world space at rest; give the object its own frame with
    # the shaft along local Y, so anything that reads its bounding box finds the long axis
    frame = Matrix((u, across, u.cross(across))).transposed().to_4x4()
    frame.translation = seat
    me.transform(frame.inverted())
    ob.matrix_world = frame
    bpy.context.view_layer.update()
    return ob


def is_placeholder(name):
    """True when the weapon is missing or is one of placeholder_prop's stand-ins (they are
    rebuilt on every run so their seat always matches the current hold)."""
    ob = bpy.data.objects.get(name)
    return ob is None or not ob.data.materials or all(
        m is None or "_placeholder" in m.name for m in ob.data.materials)


def min_axis(cov):
    """Eigenvector of the smallest eigenvalue of a symmetric 3x3 (by inverse power steps)."""
    m = cov + Matrix.Identity(3) * 1e-9
    v = Vector((0.3, 0.5, 0.8))
    inv = m.inverted()
    for _ in range(60):
        v = (inv @ v).normalized()
    return v


def keep_above_floor(pb, weapon, vert, side, floor=0.08):
    """If the weapon's point dips below `floor` (the captured sword clips end with the
    point on the ground, which buries an axe head), tilt the wrist up just enough."""
    hand = pb[side + "Hand"]
    for _ in range(4):  # the lift is not linear in the wrist angle, so settle in a few steps
        tip = weapon.matrix_world @ weapon.data.vertices[vert].co
        if tip.z >= floor:
            return
        pivot = hand.head.copy()
        d = tip - pivot
        axis = d.cross(UP)
        if axis.length < 1e-6:
            return
        ang = math.asin(min(1.0, (floor - tip.z) / d.length)) * 1.2
        m = hand.matrix.copy()
        m2 = (Matrix.Rotation(ang, 3, axis.normalized()) @ m.to_3x3()).to_4x4()
        m2.translation = pivot
        hand.matrix = m2
        bpy.context.view_layer.update()


# A tool carried loose at the side hangs from hooked fingers, the haft lying a little more
# across them toward the heel of the hand than the power grip a swing uses (GRIP_DIAG).
# Past grip.WRAP_MAX_DIAG the haft runs along the index finger and the fist cannot close.
CARRY_DIAG = min(float(os.environ.get("CARRY_DIAG", "25")), grip.WRAP_MAX_DIAG)


def axeshield(rig, a):
    """One-handed weapon and forearm shield. The axe is re-seated in a hammer grip a hand's
    width from the end of the haft (thumb toward the head, edge in line with the knuckles),
    so the captured sword swings cut with the edge. Ready stance for idle and locomotion:
    shield guard across the chest, axe held at the right side in front of the hip, the
    haft rising forward with the edge to the front, ready to come over the shield.
    Attack clips listed in --guard keep their captured swing arm and get the shield guard
    on the other arm, so the shield never swings behind the back."""
    pb = rig.pose.bones
    weapon = bpy.data.objects[a.weapon]
    rest = rest_hands(rig)
    r = haft_radius(weapon)
    # A loose carry holds a hand axe near its balance, a forearm's length below the head, not
    # at the end of the haft (the swings will slide the hand down; they are built later).
    _, to_head, _, t_butt = shaft_geometry(weapon)
    length = max((weapon.matrix_world @ v.co).dot(to_head) for v in weapon.data.vertices) - (
        shaft_geometry(weapon)[0].dot(to_head) + t_butt)
    butt = max(a.butt, length - hold_spec.HOLDS["targe"]["grip_from_head"])
    print(f"  {a.weapon}: {length:.2f} m long, held {butt:.2f} m from the butt")
    grips = reseat(rig, weapon, rest, butt, r, diag=CARRY_DIAG)
    rest_wrists(rig)
    plans = []
    old = bpy.data.actions.get("grip_" + a.weapon)
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new("grip_" + a.weapon)
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in grips.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    guard = shield_guard(rig, bpy.data.objects[a.shield])
    use_body(rig)
    axe_t, axe_r = shaft_profile(weapon, rest["Right"][1])
    pushes = {}
    state = {}

    def frame():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        return chest, fwd, fwd.cross(UP)

    def ready():
        chest, fwd, right = frame()
        hf = hero_frame(pb)
        h = hold_spec.HOLDS["axe"][state.get("gait", "stand")]
        # the axe is posed at the right side, head forward and down (rules doc 5.2), and
        # swings with a share of the arm's captured swing; straight_wrists.py then locks the
        # wrist, which leaves it pointing forward in a closed fist (M's pick 2026-12-26)
        p, s_dir = spec_point(hf, h["hand"]), spec_dir(hf, h["haft"])
        if "pump" in state:
            p, s_dir = state["pump"].carry(pb, "Right", right, h["pump"], p, s_dir)
        edge = (-UP - s_dir * -UP.dot(s_dir)).normalized()  # edge down, like a tool at rest
        palm = s_dir.cross(edge).normalized()
        sr = pb["RightUpperArm"].head.copy()
        if "axe" in pushes:  # ease the axe off the hip and thigh as the leg swings past
            p = p + pushes["axe"].shift(pb, lambda v: shaft_spheres(
                np.array(p) + v, np.array(s_dir), axe_t, axe_r, fists=(np.array(p) + v,)))
        plans[0].hold(pb, "Right", rest, s_dir, palm, p, r, sr + right * 0.20 - UP * 0.30 - fwd * 0.40)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        guard(chest, fwd, right, plans[1] if len(plans) > 1 else None)

    tip_v = max(range(len(weapon.data.vertices)),
                key=lambda i: (weapon.matrix_world @ weapon.data.vertices[i].co - rest["Right"][1]).length)

    def guard_only():
        guard(*frame(), plans[0] if plans else None, release=True)
        keep_above_floor(pb, weapon, tip_v, "Right")

    for clip in [c for c in a.clips.split(",") if c]:
        # the axe's roll sets where the edge faces: let it give up to 60 deg, at a price
        state.update(gait=hold_spec.gait_of(clip), pump=Pump(rig, bpy.data.actions[clip]))
        GUARD_FROM[0] = "shoulder" if state["gait"] == "run" else "pelvis"
        plans[:] = [HandPlan(roll_span=90, roll_weight=0.02, diag=CARRY_DIAG)]
        pushes.update(axe=Push(loop=True))
        plans.append(shield_plan())
        hidden = hide_meshes(True)
        bake_clip(rig, bpy.data.actions[clip], clip + "_shieldready", ready, dry=True)
        print(f"  {clip}_shieldready: worst wrist cost {round(plans[0].solve())}, worst shield cost"
              f" {round(plans[1].solve())}, axe pushed out by up to {pushes['axe'].solve() * 100:.1f} cm")
        bake_clip(rig, bpy.data.actions[clip], clip + "_shieldready", ready)
        hide_meshes(False, hidden)
    from key_twohand import measured_contact  # late: key_twohand imports this module

    for clip in [c for c in a.guard.split(",") if c]:
        plans[:] = [shield_release_plan()]
        hidden = hide_meshes(True)
        bake_clip(rig, bpy.data.actions[clip], clip + "_targe", guard_only, dry=True)
        print(f"  {clip}_targe: worst shield cost {round(plans[0].solve())}, most (out cm, release %)",
              tuple(round(max(x[i] for x in plans[0].path)) for i in (0, 1)))
        bake_clip(rig, bpy.data.actions[clip], clip + "_targe", guard_only)
        hide_meshes(False, hidden)
        # contact marker read off the clip: the combo's third swing is a lunging thrust
        act = bpy.data.actions[clip + "_targe"]
        kind = "thrust" if clip.startswith("sword_c") else "sweep"
        f = measured_contact(rig, act, weapon, tip_v, kind)
        if f is not None:
            act.pose_markers.new("contact").frame = f
        print(f"    {clip}_targe contact frame {f} ({kind})")


def tilt_seat(rig, weapon, side, rest, tilt, guarded=False):
    """A dagger in an angled hammer grip: the handle runs diagonally across the palm, so
    the blade leaves the thumb side leaning `tilt` degrees from the knuckle line toward
    the fingers' direction (the way a fist really holds a short handle), instead of
    sticking straight out at 90 degrees to the forearm. Returns (fingers, haft radius)."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    m0, k0, across0, palm0 = rest[side]
    hand_dir0 = (palm0.cross(across0) if side == "Right" else across0.cross(palm0)).normalized()
    verts = [weapon.matrix_world @ v.co for v in weapon.data.vertices]
    centroid, d, _, _ = grip.pca(verts)
    ts = [(v - centroid).dot(d) for v in verts]
    if abs(min(ts) - (k0 - centroid).dot(d)) > abs(max(ts) - (k0 - centroid).dot(d)):
        d = -d  # d points from the handle end to the tip
    rs = sorted(((v - centroid) - d * (v - centroid).dot(d)).length
                for v in verts if abs((v - k0).dot(d)) < 0.03)
    r = min(max(rs[len(rs) // 2] if rs else 0.014, 0.010), 0.02)
    q = centroid + d * (k0 - centroid).dot(d)
    span = grip.handle_span(verts, centroid, d, (k0 - centroid).dot(d)) if guarded else None
    if span:  # a guarded handle: the fist sits in the middle of it, between guard and pommel
        q, r = centroid + d * span[0], min(max(span[1], 0.010), 0.02)
    # a baton hold (steeper than a fist can wrap) rests on the fingers, not in the palm's hollow
    back = grip.seat_back(r) if tilt <= grip.WRAP_MAX_DIAG else 0.012
    seat = k0 - hand_dir0 * back + palm0 * (r + grip.PALM)
    want = across0 * math.cos(math.radians(tilt)) + hand_dir0 * math.sin(math.radians(tilt))
    rot = d.rotation_difference(want).to_matrix().to_4x4()
    weapon.matrix_world = Matrix.Translation(seat) @ rot @ Matrix.Translation(-q) @ weapon.matrix_world
    vl.update()
    for fb in [b for b in pb if b.name.startswith(side) and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    if tilt <= grip.WRAP_MAX_DIAG:  # a baton's thin shaft is read from the mesh by regrip.py
        grip.remember_seat(rig, side, weapon.name, ("cyl", seat, want, r))
    elif f"seat_{side}_{weapon.name}" in rig:
        del rig[f"seat_{side}_{weapon.name}"]
    return grip.close_hand(rig, side, ("cyl", seat, want, r)), r


def hold_dagger(pb, rest, side, right, p, tip, pole, r, tilt, palm=None):
    """Place a hand holding a tilt_seat dagger: the handle centre at p, the blade pointing
    along tip, the palm facing palm (default: in toward the body's centre line)."""
    t = math.radians(tilt)
    if palm is None:
        palm = -right if side == "Right" else right
    tip = tip.normalized()
    palm = (palm - tip * palm.dot(tip)).normalized()
    sgn = -1 if side == "Right" else 1
    across = tip * math.cos(t) + palm.cross(tip) * math.sin(t) * sgn
    place_hand(pb, side, rest, across, palm, knuckles_for(side, across, palm, p, r), pole)


def dagger_plan(side, tilt, span=180):
    """HandPlan for a tilt_seat dagger: the free roll is about the blade, the oblique is the
    seat's tilt (mirrored for the left hand)."""
    return HandPlan(roll_span=span, roll_weight=0.0005, diag=tilt if side == "Right" else -tilt)


def dagger_hold(plan, pb, rest, side, p, tip, palm, pole, r):
    tip = tip.normalized()
    palm = palm - tip * palm.dot(tip)
    palm = (palm if palm.length > 1e-4 else tip.orthogonal()).normalized()
    plan.hold(pb, side, rest, tip, palm, p, r, pole)


def daggers(rig, a):
    """Paired daggers. Both blades re-seated in an angled hammer grip (tilt_seat), then a
    knife-fighter's ready guard for idle and locomotion: hands up in front of the chest,
    the off hand leading ahead of the sternum, the main hand back by the ribs, elbows
    down and in, both points toward the target, palms facing in."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    grips, radius = {}, {}
    for side, name in (("Right", a.weapon), ("Left", a.shield)):
        g, radius[side] = tilt_seat(rig, bpy.data.objects[name], side, rest, a.tilt, guarded=True)
        print(f"  {name}: handle radius {radius[side]:.4f}")
        grips.update(g)
        old = bpy.data.actions.get("grip_" + name)
        if old:
            bpy.data.actions.remove(old)
        act = bpy.data.actions.new("grip_" + name)
        act.use_fake_user = True
        rig.animation_data.action = act
        for n, qq in g.items():
            pb[n].rotation_quaternion = qq
            pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)

    rest_wrists(rig)
    plans = {}
    use_body(rig)
    prof = {side: shaft_profile(bpy.data.objects[name], rest[side][1], cap=0.02, step=0.03)
            for side, name in (("Right", a.weapon), ("Left", a.shield))}
    pushes = {}

    def hold(side, chest, fwd, right, p, tip, pole):
        if side in pushes:
            axis = np.array(tip.normalized())
            p = p + pushes[side].shift(pb, lambda v: shaft_spheres(
                np.array(p) + v, axis, *prof[side], fists=(np.array(p) + v,)))
        if side in plans:
            dagger_hold(plans[side], pb, rest, side, p, tip, -right if side == "Right" else right, pole, radius[side])
        else:
            hold_dagger(pb, rest, side, right, p, tip, pole, radius[side], a.tilt)

    state = {}

    def ready():
        # two knives loose and low in front of the belly (rules doc 5.4); each arm keeps a
        # share of its own captured swing, so they pump alternately with the stride
        frame = hero_frame(pb)
        chest, fwd, right = frame
        h = hold_spec.HOLDS["skeans"][state.get("gait", "stand")]
        sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
        # elbows hang down and a little back, close to the ribs (not winged out sideways)
        for side, key, pole in (("Left", "left", sl - right * 0.06 - UP * 0.40 - fwd * 0.25),
                                ("Right", "right", sr + right * 0.06 - UP * 0.40 - fwd * 0.25)):
            if h.get("free"):  # the run: the arms keep their captured pump, knives in the fists
                break
            p, tip = spec_point(frame, h[key]), spec_dir(frame, h["tip_" + key])
            if "pump" in state:
                p, tip = state["pump"].carry(pb, side, right, h["pump"], p, tip)
            hold(side, chest, fwd, right, p, tip, pole)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        vl.update()

    for clip in [c for c in a.clips.split(",") if c]:
        state.update(gait=hold_spec.gait_of(clip), pump=Pump(rig, bpy.data.actions[clip]))
        plans.update(Left=dagger_plan("Left", a.tilt), Right=dagger_plan("Right", a.tilt))
        pushes.update(Left=Push(loop=True), Right=Push(loop=True))
        hidden = hide_meshes(True)
        bake_clip(rig, bpy.data.actions[clip], clip + "_daggerready", ready, dry=True)
        print(f"  {clip}_daggerready: worst wrist cost", {k: round(v.solve()) for k, v in plans.items() if v.tables},
              "pushed out (cm)", {k: round(v.solve() * 100, 1) for k, v in pushes.items()})
        bake_clip(rig, bpy.data.actions[clip], clip + "_daggerready", ready)
        hide_meshes(False, hidden)


def mirror_clip(rig, base, name):
    """Copy of a clip with left and right swapped (mirrored across the body's centre plane),
    so a captured off-hand cast becomes a main-hand cast. Each bone takes the mirrored
    rest-relative pose of its opposite: M_L = S M_R S (S Rest_R S)^-1 Rest_L."""
    sc, vl, pb = bpy.context.scene, bpy.context.view_layer, rig.pose.bones
    S = Matrix.Diagonal((-1, 1, 1, 1))
    rest = {b.name: b.bone.matrix_local.copy() for b in pb}

    def other(n):
        return "Right" + n[4:] if n.startswith("Left") else "Left" + n[5:] if n.startswith("Right") else n

    def depth(b):
        return len(b.parent_recursive)

    order = sorted(pb, key=depth)
    f0, f1 = (int(x) for x in base.frame_range)
    frames = []
    rig.animation_data.action = base
    for f in range(f0, f1 + 1):
        for b in pb:
            b.matrix_basis = Matrix.Identity(4)
        sc.frame_set(f)
        vl.update()
        frames.append({b.name: b.matrix.copy() for b in pb})
    poses = []
    for mats in frames:
        rig.animation_data.action = None
        for b in order:
            o = other(b.name)
            b.matrix = S @ mats[o] @ S @ (S @ rest[o] @ S).inverted() @ rest[b.name]
            vl.update()
        poses.append({b.name: b.matrix_basis.copy() for b in pb})
    old = bpy.data.actions.get(name)
    if old:
        bpy.data.actions.remove(old)
    old = bpy.data.actions.get(name)
    if old and old is not base:  # a rebuild replaces the clip (copy() would name it .001)
        bpy.data.actions.remove(old)
    act = base.copy()
    act.name = name
    act.use_fake_user = True
    rig.animation_data.action = act
    prev = {}
    for i, p in enumerate(poses):
        sc.frame_set(f0 + i)
        for b in pb:
            b.matrix_basis = p[b.name]
            q = b.rotation_quaternion
            if b.name in prev and q.dot(prev[b.name]) < 0:
                b.rotation_quaternion = -q
            prev[b.name] = b.rotation_quaternion.copy()
            b.keyframe_insert("rotation_quaternion", frame=f0 + i, group=b.name)
            if b.name == "Hips":
                b.keyframe_insert("location", frame=f0 + i, group=b.name)
    print(f"  {name}: mirrored {len(poses)} frames")
    return act


def wand(rig, a):
    """Wand and focus. The wand is re-seated like a baton (handle diagonal in the fist,
    the shaft leaving past the index knuckle, tilt 60 degrees), so with a straight wrist
    it points where the arm points. Ready stance: wand low in front of the right hip
    pointing ahead and down, focus held palm-up in front of the stomach. Casts: the
    captured off-hand spell clips are mirrored so the wand hand casts; while the arm
    reaches out the wand is turned to point along the reach at the target, and the off
    hand holds the focus up in front of the chest, feeding the spell."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    g, r = tilt_seat(rig, bpy.data.objects[a.weapon], "Right", rest, a.tilt)
    old = bpy.data.actions.get("grip_" + a.weapon)
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new("grip_" + a.weapon)
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in g.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    focus = bpy.data.objects[a.shield]
    rig.animation_data.action = None
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    fk, facr, fpalm = hand_axes(pb, "Left")
    fc = sum((focus.matrix_world @ v.co for v in focus.data.vertices), Vector()) / len(focus.data.vertices)
    ball = fc - fk  # orb centre from the knuckles, rest pose
    m0 = pb["LeftHand"].matrix.to_3x3()
    ball_local = m0.transposed() @ ball
    upper = (pb["RightLowerArm"].head - pb["RightUpperArm"].head).length
    lower = (pb["RightHand"].head - pb["RightLowerArm"].head).length
    rest_wrists(rig)
    use_body(rig)
    wand_t, wand_r = shaft_profile(bpy.data.objects[a.weapon], rest["Right"][1], cap=0.02, step=0.03)
    orb = clearance.Held(rig, focus, max_points=80)
    plans, pushes = {}, {}
    left_names = ("LeftUpperArm", "LeftLowerArm", "LeftHand")

    def frame():
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        return chest, fwd, fwd.cross(UP)

    state = {}

    def hold_focus(chest, fwd, right, lift):
        # palm up, knuckle line pointing ahead, orb centre in front of the stomach or chest
        centre = chest + fwd * (0.30 + 0.08 * lift) - right * 0.10 + UP * (-0.22 + 0.22 * lift)
        if lift == 0.0:  # the hold (rules doc 5.6): cupped before the stomach
            h = hold_spec.HOLDS["wand"][state.get("gait", "stand")]
            if h.get("focus_free") is not None:  # the run: the orb rides the captured arm, damped
                if "pump" in state:
                    state["pump"].damp(pb, "Left", right, h["focus_free"])
                return
            centre = spec_point(hero_frame(pb, h.get("focus_ride", 0.5)), h["focus"])
            if "pump" in state:
                centre = state["pump"].carry(pb, "Left", right, h["focus_pump"], centre)
        across, palm = fwd, UP
        rot = frame3(across, palm) @ frame3(facr, fpalm).transposed()
        base = {n: pb[n].matrix_basis.copy() for n in left_names}

        def at(v, pa=0.0):
            for n, m in base.items():
                pb[n].matrix_basis = m
            vl.update()
            knuckle = centre + Vector(v) - rot @ m0 @ ball_local
            sl = pb["LeftUpperArm"].head
            pole = sl - right * 0.08 - UP * 0.40 - fwd * 0.25
            reach = (knuckle - sl).normalized()
            pole = sl + Matrix.Rotation(math.radians(pa), 3, reach) @ (pole - sl)
            place_hand(pb, "Left", rest, across, palm, knuckle, pole)

        def measure(v):
            at(v, state.get("focus_pa", 0.0))
            body = CLEAR["body"]
            body.update_limbs(pb, left_names[:2])
            a_pts, a_rad = body.arm_points("Left")
            a_pts, a_rad = a_pts[-11:], a_rad[-11:]  # forearm and fist: the elbow has its own plan
            o_pts = orb.world(pb)
            return np.vstack([o_pts, a_pts]), np.concatenate([np.full(len(o_pts), 0.004), a_rad])

        if "focus" in plans:  # the elbow swings out just far enough to clear the ribs
            def pose_pa(_, pa):
                state["focus_pa"] = pa
                at(Vector(state.get("focus_v", Vector())), pa)

            plans["focus"].step(pb, left_names, pose_pa,
                                lambda _, pa: ELBOW_WEIGHT * pa * pa + clear_cost(pb, "Left"))
        if "focus" in pushes:
            state["focus_v"] = pushes["focus"].shift(pb, measure)
        elif "focus" not in plans:
            at(Vector())

    def ready():
        chest, fwd, right = frame()
        hf = hero_frame(pb)
        h = hold_spec.HOLDS["wand"][state.get("gait", "stand")]
        p, tip = spec_point(hf, h["hand"]), spec_dir(hf, h["tip"])  # low by the right hip
        if "pump" in state:
            p, tip = state["pump"].carry(pb, "Right", right, h["pump"], p, tip)
        pole = pb["RightUpperArm"].head + right * 0.06 - UP * 0.3 - fwd * 0.4
        if "wand" in pushes:  # wand and fist off the hip and thigh
            p = p + pushes["wand"].shift(pb, lambda v: shaft_spheres(
                np.array(p) + v, np.array(tip), wand_t, wand_r, fists=(np.array(p) + v,)))
        if "Right" in plans:
            dagger_hold(plans["Right"], pb, rest, "Right", p, tip, -right, pole, r)
        else:
            hold_dagger(pb, rest, "Right", right, p, tip, pole, r, a.tilt)
        for n, qq in g.items():
            pb[n].rotation_quaternion = qq
        hold_focus(chest, fwd, right, 0.0)

    def cast():
        chest, fwd, right = frame()
        sh = pb["RightUpperArm"].head
        hand = pb["RightHand"].head.copy()
        ext = (hand - sh).length / (upper + lower)
        w = min(1.0, max(0.0, (ext - 0.55) / 0.35))
        w = w * w * (3 - 2 * w)
        reach = (hand - sh).normalized()
        down = (fwd * 0.85 - UP * 0.45).normalized()
        tip = down.slerp((reach + fwd).normalized(), w)
        k, across, palm = hand_axes(pb, "Right")
        hd = palm.cross(across).normalized()
        seat = k - hd * 0.012 + palm * (r + grip.PALM)
        hold_dagger(pb, rest, "Right", right, seat, tip, sh + right * 0.3 - UP * 0.4 - fwd * 0.2, r, a.tilt)
        hold_focus(chest, fwd, right, 1.0)

    for clip in [c for c in a.clips.split(",") if c]:
        state.update(gait=hold_spec.gait_of(clip), pump=Pump(rig, bpy.data.actions[clip]))
        plans.update(Right=dagger_plan("Right", a.tilt, span=60), focus=GridPlan([0], range(-20, 101, 20)))
        pushes.update(wand=Push(loop=True), focus=Push(loop=True))
        state.pop("focus_v", None)
        hidden = hide_meshes(True)
        bake_clip(rig, bpy.data.actions[clip], clip + "_wandready", ready, dry=True)
        if plans["focus"].tables:
            plans["focus"].solve()
        print(f"  {clip}_wandready: worst wrist cost {round(plans['Right'].solve())}, pushed out (cm)",
              {k: round(v.solve() * 100, 1) for k, v in pushes.items()})
        bake_clip(rig, bpy.data.actions[clip], clip + "_wandready", ready)
        hide_meshes(False, hidden)
    plans.clear()
    state.pop("pump", None)
    for clip in [c for c in a.casts.split(",") if c]:
        m = mirror_clip(rig, bpy.data.actions[clip], clip + "_mirror")
        pushes.clear()
        pushes.update(focus=Push())
        hidden = hide_meshes(True)
        bake_clip(rig, m, clip + "_wand", cast, dry=True)
        print(f"  {clip}_wand: focus pushed out by up to {pushes['focus'].solve() * 100:.1f} cm")
        bake_clip(rig, m, clip + "_wand", cast)
        hide_meshes(False, hidden)
        bpy.data.actions.remove(m)


def polearm(rig, a):
    """Two-handed hold (hold_spec "sparth", rules doc 5.1): left hand at the belt a little
    left of centre near the butt, right hand `--spacing` further up in front of the right
    ribs, the haft rising 40 degrees from lower left to upper right, edge forward and out.
    Both thumbs point up the haft, knuckles forward, like a bat grip. Both hands are on the
    haft in every frame; the arms and the axe ride the stride as one block.

    The weapon is first re-seated in the right hand the way a hammer grip holds an axe:
    haft along the knuckle line (thumb toward the head), blade in line with the
    knuckles, the right hand `--butt` + `--spacing` metres from the end of the haft."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    r = haft_radius(bpy.data.objects[a.weapon])
    # how obliquely the haft lies across each palm (right, left); see hold_spec.SPARTH_DIAG
    diag_r, diag_l = (float(x) for x in os.environ.get("POLE_DIAG", "").split(",")) if os.environ.get("POLE_DIAG") \
        else hold_spec.SPARTH_DIAG
    grips = reseat(rig, bpy.data.objects[a.weapon], rest, a.butt + a.spacing, r, diag=diag_r)
    rest_wrists(rig)
    state = {}
    plans = []
    pushes = []
    use_body(rig)
    haft_t, haft_r = shaft_profile(bpy.data.objects[a.weapon], rest["Right"][1])

    def pose():
        h = hold_spec.HOLDS["sparth"][state.get("gait", "stand")]
        frame = hero_frame(pb, h.get("ride", 0.5), h.get("bob", 1.0))
        _, fwd, right = frame
        p_l = spec_point(frame, h["left"])  # lower hand, near the butt
        s_dir = spec_dir(frame, h["haft"])
        p_r = p_l + s_dir * a.spacing  # upper hand, toward the head
        edge = spec_dir(frame, h["edge"])
        blade_t = (edge - s_dir * edge.dot(s_dir)).normalized()
        palm_r = s_dir.cross(blade_t).normalized()
        if pushes:  # the haft and both fists stay off the belly, hip and thighs
            v = pushes[0].shift(pb, lambda v: shaft_spheres(
                np.array(p_r) + v, np.array(s_dir), haft_t, haft_r, fists=(np.array(p_l) + v, np.array(p_r) + v)))
            p_l, p_r = p_l + v, p_r + v
        reach_clavicle(pb, "Right", p_r)
        reach_clavicle(pb, "Left", p_l)
        sr, sl = pb["RightUpperArm"].head.copy(), pb["LeftUpperArm"].head.copy()
        out_l, out_r = h.get("elbow_out", (0.15, 0.15))  # how far to the side each elbow points
        if plans:
            plans[0].hold(pb, "Right", rest, s_dir, palm_r, p_r, r, sr + right * out_r - UP * 0.40 - fwd * 0.20)
            plans[1].hold(pb, "Left", rest, s_dir, -palm_r, p_l, r, sl - right * out_l - UP * 0.40 - fwd * 0.20)
        else:
            place_hand(pb, "Right", rest, grip_across("Right", s_dir, palm_r, diag_r), palm_r,
                       knuckles_for("Right", grip_across("Right", s_dir, palm_r, diag_r), palm_r, p_r, r),
                       sr + right * 0.35 - UP * 0.35 - fwd * 0.10)
            ac_l = grip_across("Left", s_dir, -palm_r, diag_l)
            place_hand(pb, "Left", rest, ac_l, -palm_r, knuckles_for("Left", ac_l, -palm_r, p_l, r),
                       sl - right * 0.35 - UP * 0.40 - fwd * 0.10)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        vl.update()
        state.update(p_l=p_l, s=s_dir)

    first = bpy.data.actions[a.clips.split(",")[0]]
    rig.animation_data.action = first
    bpy.context.scene.frame_set(int(first.frame_range[0]))
    vl.update()
    pose()
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    grips.update(grip.close_hand(rig, "Left", ("cyl", state["p_l"], state["s"], r)))
    # one finger pose for both hands, for Godot's grip layer
    old = bpy.data.actions.get("grip_" + a.weapon + "_2h")
    if old:
        bpy.data.actions.remove(old)
    act = bpy.data.actions.new("grip_" + a.weapon + "_2h")
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in grips.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    # attack clips baked on the old seat no longer match the weapon: drop them
    for x in [x for x in bpy.data.actions if x.name.endswith("_2h") and not x.name.startswith("grip_")]:
        bpy.data.actions.remove(x)
    for clip in a.clips.split(","):
        state["gait"] = hold_spec.gait_of(clip)
        # in a carry the edge may turn with the wrist: comfort before blade alignment
        span = hold_spec.HOLDS["sparth"][state["gait"]].get("roll_span", 90)
        # M 2026-12-21: wrists straight. Every degree of bend is priced, so the plan spends
        # hand roll and elbow swing on it and still keeps the arms out of the ribs
        straight = float(os.environ.get("POLE_COMFORT", "0.1"))
        plans[:] = [HandPlan(roll_span=span, roll_weight=0.004, diag=diag_r, comfort=straight),
                    HandPlan(diag=diag_l, comfort=straight)]
        pushes[:] = [Push(loop=True)]
        hidden = hide_meshes(True)
        bake_clip(rig, bpy.data.actions[clip], clip + "_carry", pose, dry=True)
        worst = [round(pl.solve()) for pl in plans]
        print(f"  {clip}_carry: worst wrist cost right {worst[0]}, left {worst[1]};"
              f" pushed out by up to {pushes[0].solve() * 100:.1f} cm")
        bake_clip(rig, bpy.data.actions[clip], clip + "_carry", pose)
        hide_meshes(False, hidden)


BOW_WRIST = os.environ.get("BOW_WRIST", "plan")
BOW_ROLL = int(os.environ.get("BOW_ROLL", "60"))  # deg the bow hand may roll about the stave


def bow(rig, a):
    """--bow-style hang (default, M 2026-12-20: like the classic ARPG archer): the bow held
    low in the bow hand at the side, top tipped forward, the draw arm free; the shot
    (key_bow.py) raises it, nocks and draws in one motion.
    --bow-style ready: archery low ready: body a little side-on, bow arm reaching down and forward almost
    straight, bow upright with a slight cant, arrow nocked and pointing at the ground
    ahead, the draw hand hooked on the string in front of the body. From here the draw
    goes straight up to the anchor."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    bow_grip = {}
    state = {}

    def hang():
        # the bow carried low in the bow hand at the side, a little ahead of the thigh,
        # stave upright with the top tipped forward; the other arm keeps its captured swing
        chest, fwd, right = chest_frame(pb)
        fwd = (fwd + FWD).normalized()
        right = fwd.cross(UP)
        sl = pb["LeftUpperArm"].head.copy()
        g = sl - UP * 0.50 + fwd * 0.20 - right * 0.06
        stave = (UP + fwd * 0.45 - right * 0.08).normalized()
        palm = (right - stave * right.dot(stave)).normalized()  # toward the body
        r = 0.016
        place_hand(pb, "Left", rest, stave, palm, knuckles_for("Left", stave, palm, g, r),
                   sl - right * 0.30 - fwd * 0.25 - UP * 0.30)
        if bow_grip:
            for n, qq in bow_grip.items():
                pb[n].rotation_quaternion = qq
            vl.update()
        state.update(centre=g, stave=stave)

    use_body(rig)
    rest_wrists(rig)
    from key_bow import straight_wrist  # late: only the hold needs it
    if a.bow_style == "hold" and is_placeholder("OffHand_Bow"):
        placeholder_prop(rig, "OffHand_Bow", "Left", rest, 0.016, -0.74, 0.74, bow=hold_spec.HOLDS["bow"]["stand"]["brace"])
    stave_t, stave_r = np.linspace(-0.74, 0.74, 21), np.full(21, 0.015)
    right_arm = ("RightUpperArm", "RightLowerArm", "RightHand")

    def hold():
        """Rules doc 5.3: the bow low and upright in the left hand, a little forward of
        vertical and canted top limb to the right, the string side turned toward the string
        hand; standing and walking the string hand rests hooked on the string at the nock,
        in the run it lets go and pumps."""
        frame = hero_frame(pb)
        _, fwd, right = frame
        h = hold_spec.HOLDS["bow"][state.get("gait", "stand")]
        g = spec_point(frame, h["hand"])
        stave = (UP + fwd * math.tan(math.radians(h["lean"])) + right * math.tan(math.radians(h["cant"]))).normalized()
        if "pump" in state:
            g, stave = state["pump"].carry(pb, "Left", right, h["pump"], g, stave)
        aim = spec_dir(frame, h["face"])  # from the string to the stave
        aim = (aim - stave * aim.dot(stave)).normalized()
        side = aim.cross(stave).normalized()
        sl, sr = pb["LeftUpperArm"].head.copy(), pb["RightUpperArm"].head.copy()
        if "push" in state:  # stave, fist and string hand 3 cm clear of the belly and thighs
            nock0 = g - aim * h["brace"]
            fists = (np.array(g), np.array(nock0)) if h["string"] else (np.array(g),)
            g = g + state["push"].shift(pb, lambda v: shaft_spheres(
                np.array(g) + v, np.array(stave), stave_t, stave_r, fists=[f + v for f in fists]))
        r = 0.016
        pole = sl - right * 0.30 - UP * 0.35 - fwd * 0.15
        if BOW_WRIST == "plan" and "plan" in state:  # roll about the stave and elbow swing, wrist inside its band
            state["plan"].hold(pb, "Left", rest, stave, side, g, r, pole)
        else:
            # the archer's straight wrist: the hand stays on the forearm's line and the bow
            # stands where that puts it, so the arm's pose (a level forearm) sets its angle
            place_hand(pb, "Left", rest, stave, side, knuckles_for("Left", stave, side, g, r), pole)
            straight_wrist(pb, "Left", stave, 1.0)
            hm = pb["LeftHand"].matrix.to_3x3() @ rest["Left"][0].to_3x3().inverted()
            stave = (hm @ rest["Left"][2]).normalized()
            palm_l = hm @ rest["Left"][3]
            palm_l = (palm_l - stave * palm_l.dot(stave)).normalized()
            k_l = pb["LeftHand"].matrix @ (rest["Left"][0].inverted() @ rest["Left"][1])
            g = k_l + palm_l * (r + grip.PALM) - stave.cross(palm_l).normalized() * grip.seat_back(r)
        if bow_grip:
            for n, qq in bow_grip.items():
                pb[n].rotation_quaternion = qq
            vl.update()
        # where the planned hand really points the bow (read from the hand bone, not from
        # the fingers: the grip has curled them)
        hm = pb["LeftHand"].matrix.to_3x3() @ rest["Left"][0].to_3x3().inverted()
        aim = ((hm @ rest["Left"][2]).cross(hm @ rest["Left"][3])).normalized()
        aim = (aim - stave * aim.dot(stave)).normalized()
        if h["string"]:
            nock = g - aim * h["brace"]
            palm_r = -aim  # forearm across the belly, palm toward the body, fingers over the string
            k_r = nock - aim * 0.035 + stave * 0.012
            pole_r = sr + right * 0.30 - UP * 0.40 - fwd * 0.10
            if "plan_r" in state:  # the string lies in the hooked fingers, wrist kept comfortable
                state["plan_r"].hold(pb, "Right", rest, stave, palm_r, nock, 0.004, pole_r)
            else:
                place_hand(pb, "Right", rest, stave, palm_r, k_r, pole_r)
            curl(pb, "Right", 25, 75, 40, 1.0,
                 {"Proximal": Quaternion((1, 0, 0), math.radians(40)), "Distal": Quaternion((1, 0, 0), math.radians(30))})
        elif "pump" in state:
            state["pump"].damp(pb, "Right", right, h["free"])
        state.update(centre=g, stave=stave)

    def pose():
        if a.bow_style == "hold":
            return hold()
        if a.bow_style == "hang":
            return hang()
        for name, share in (("Spine", 0.3), ("Chest", 0.35), ("UpperChest", 0.35)):
            turn_about(pb, name, math.radians(-20) * share)
        turn_about(pb, "Neck", math.radians(10))
        turn_about(pb, "Head", math.radians(10))
        chest, fwd, right = chest_frame(pb)
        fwd, right = FWD, RIGHT  # the arrow points the way the hero faces
        aim = (fwd - UP * 0.8).normalized()
        sl, sr = pb["LeftUpperArm"].head.copy(), pb["RightUpperArm"].head.copy()
        g = sl + aim * 0.56 + right * 0.08  # bow grip, arm nearly straight
        stave = UP + fwd * 0.8 + right * 0.25
        stave = (stave - aim * stave.dot(aim)).normalized()
        side = aim.cross(stave).normalized()  # the hero's right
        r = 0.016
        # bow hand: knuckles up the stave, palm toward the hero's right
        place_hand(pb, "Left", rest, stave, side, knuckles_for("Left", stave, side, g, r),
                   sl - right * 0.35 - UP * 0.3 - fwd * 0.2)
        # draw hand: hooked on the string at the nock, fingers toward the bow
        nock = g - aim * 0.17
        palm_r = -(aim.cross(stave)).normalized()  # right hand: palm = -(hand_dir x across)
        k_r = nock - aim * 0.035 + stave * 0.012
        place_hand(pb, "Right", rest, stave, palm_r, k_r, sr + right * 0.3 - UP * 0.4 + fwd * 0.05)
        if bow_grip:
            for n, qq in bow_grip.items():
                pb[n].rotation_quaternion = qq
            vl.update()
        curl(pb, "Right", 25, 75, 40, 1.0,
             {"Proximal": Quaternion((1, 0, 0), math.radians(40)), "Distal": Quaternion((1, 0, 0), math.radians(30))})
        state.update(centre=g, stave=stave)

    base = bpy.data.actions[a.clips.split(",")[0]]
    rig.animation_data.action = base
    bpy.context.scene.frame_set(int(base.frame_range[0]))
    vl.update()
    pose()
    for fb in [b for b in pb if b.name.startswith("Left") and any(x in b.name for x in grip.FINGERS)]:
        fb.rotation_quaternion = Quaternion()
    vl.update()
    bow_grip.update(grip.close_hand(rig, "Left", ("cyl", state["centre"], state["stave"], 0.016)))
    for clip in a.clips.split(","):
        if a.bow_style != "hold":
            bake_clip(rig, bpy.data.actions[clip], clip + "_bowready", pose)
            continue
        state.update(gait=hold_spec.gait_of(clip), pump=Pump(rig, bpy.data.actions[clip]), push=Push(loop=True),
                     plan=HandPlan(roll_span=BOW_ROLL, roll_weight=0.0, comfort=0.03),
                     plan_r=HandPlan(roll_span=75, roll_weight=0.001, comfort=0.01))
        hidden = hide_meshes(True)
        bake_clip(rig, bpy.data.actions[clip], clip + "_bowready", pose, dry=True)
        worst = [round(state[k].solve()) for k in ("plan", "plan_r") if state[k].tables]
        print(f"  {clip}_bowready: worst wrist cost {worst},"
              f" pushed out by up to {state['push'].solve() * 100:.1f} cm")
        bake_clip(rig, bpy.data.actions[clip], clip + "_bowready", pose)
        hide_meshes(False, hidden)


# A walking staff is held lightly, nearer the knuckle line than a swung haft (GRIP_DIAG)
STAFF_DIAG = float(os.environ.get("STAFF_DIAG", "8"))


def staff(rig, a):
    """Walking staff upright in the right hand (rules doc 5.5): elbow about a right angle,
    hand a little right and forward of the hip, the staff a few degrees forward of
    vertical with its butt just off the floor; in the run it tilts top forward. The other
    arm keeps its captured swing. Writes "<clip>_staff". The staff itself is a PLACEHOLDER
    shaft (issue #78) unless the blend already has MainHand_Staff."""
    vl, pb = bpy.context.view_layer, rig.pose.bones
    rest = rest_hands(rig)
    r = 0.017
    below, above = 1.08, 0.86  # m of staff below and above the hand
    if is_placeholder("MainHand_Staff"):
        placeholder_prop(rig, "MainHand_Staff", "Right", rest, r, -below, above, diag=STAFF_DIAG)
    for b in pb:
        b.matrix_basis = Matrix.Identity(4)
    vl.update()
    m0, k0, across0, palm0 = rest["Right"]
    seat = k0 + palm0 * (r + grip.PALM) - palm0.cross(across0).normalized() * grip.seat_back(r)
    grip.remember_seat(rig, "Right", "MainHand_Staff", ("cyl", seat, across0, r))
    grips = grip.close_hand(rig, "Right", ("cyl", seat, across0, r))
    act = bpy.data.actions.get("grip_MainHand_Staff") or bpy.data.actions.new("grip_MainHand_Staff")
    act.use_fake_user = True
    rig.animation_data.action = act
    for n, qq in grips.items():
        pb[n].rotation_quaternion = qq
        pb[n].keyframe_insert("rotation_quaternion", frame=0, group=n)
    rest_wrists(rig)
    use_body(rig)
    st_t, st_r = np.linspace(-below, above, 28), np.full(28, r)
    state, plans, pushes = {}, [], []

    def pose():
        frame = hero_frame(pb)
        _, fwd, right = frame
        h = hold_spec.HOLDS["staff"][state["gait"]]
        p, axis = spec_point(frame, h["hand"]), spec_dir(frame, h["shaft"])
        p, axis = state["pump"].carry(pb, "Right", right, h["pump"], p, axis)
        butt = p - axis * below
        if butt.z < 0.03:  # the butt never drags: lift the hand just enough
            p = p + UP * (0.03 - butt.z)
        p = p + pushes[0].shift(pb, lambda v: shaft_spheres(
            np.array(p) + v, np.array(axis), st_t, st_r, fists=(np.array(p) + v,)))
        palm = (-right - axis * -right.dot(axis)).normalized()  # palm toward the body
        plans[0].hold(pb, "Right", rest, axis, palm, p, r,
                      pb["RightUpperArm"].head + right * 0.06 - UP * 0.40 - fwd * 0.25)
        for n, qq in grips.items():
            pb[n].rotation_quaternion = qq
        vl.update()

    for clip in [c for c in a.clips.split(",") if c]:
        state.update(gait=hold_spec.gait_of(clip), pump=Pump(rig, bpy.data.actions[clip]))
        plans[:] = [HandPlan(roll_span=60, roll_weight=0.002, diag=STAFF_DIAG)]
        pushes[:] = [Push(loop=True)]
        hidden = hide_meshes(True)
        bake_clip(rig, bpy.data.actions[clip], clip + "_staff", pose, dry=True)
        print(f"  {clip}_staff: worst wrist cost {round(plans[0].solve())},"
              f" pushed out by up to {pushes[0].solve() * 100:.1f} cm")
        bake_clip(rig, bpy.data.actions[clip], clip + "_staff", pose)
        hide_meshes(False, hidden)


def append_weapon(rig, a):
    """Bring a weapon object from another clips blend (--source) onto this rig's hand bone,
    e.g. the sparth from the warrior kit onto the castaway hero."""
    with bpy.data.libraries.load(a.source) as (src, dst):
        dst.objects = [n for n in src.objects if n == a.weapon]
    ob = dst.objects[0]
    bone = ob.parent_bone or "RightHand"
    bpy.context.scene.collection.objects.link(ob)
    for b in rig.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    world = ob.matrix_world.copy()
    ob.parent, ob.parent_type, ob.parent_bone = rig, "BONE", bone
    bpy.context.view_layer.update()
    ob.matrix_world = world
    print(f"  appended {ob.name} on {bone}")


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    {"polearm": polearm, "bow": bow, "axeshield": axeshield, "daggers": daggers, "wand": wand,
     "staff": staff, "append": append_weapon}[a.mode](rig, a)
    rig.animation_data.action = None
    bpy.ops.wm.save_as_mainfile(filepath=a.out)


if __name__ == "__main__":
    main()
