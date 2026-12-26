"""Build the six PROPOSED gear figures on the posed hero body (Blender as a Python module, headless).

python build_figures.py ART_DIR WORK_DIR FIGURE [--draft]
  ART_DIR   docs/art/blender of the Art branch (build_gear.py, poses.py, body_profile.py)
  WORK_DIR  holds base_body.blend = the castaway kit (see notes.md, "How to rebuild")
  FIGURE    ring_hauberk | ember_lit | kern_jerkin | ogham_robe | brigandine | waxed_coat
  --draft   skip surface relief and small ornament, for quick shape checks
Writes WORK_DIR/fig_FIGURE.blend and WORK_DIR/fig_FIGURE.json (clipping, gaps, wrist angles).

Order of work, which is also the fit order in ../README.md: garments are cut from the hero's own skin in the rest
pose (so they carry his skin weights), the skeleton is posed, plain linear skinning is applied, then each layer is
draped onto the one beneath it, cleared of it and measured before it gets thickness. Weapons go into closed fists.
"""
import math
import os
import random
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fit_lib as F  # noqa: E402

ART, WORK, FIG = sys.argv[1:4]
DRAFT = "--draft" in sys.argv
g = F.setup(ART, WORK)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import fit_materials  # noqa: E402

BODY, ARM = F.BODY, F.ARM
M = fit_materials.make(WORK)
B = ARM.data.bones
REPORT = {"figure": FIG, "garments": {}, "holds": {}}
T0 = time.time()

# heights and widths are written for the 1.84 m castaway and carried to any hero by joint heights
_REF = [0.0, 0.076, 0.532, 0.982, 1.078, 1.474, 1.686, 1.84]
_NOW = [0.0] + [B[n].head_local.z for n in ("LeftFoot", "LeftLowerLeg", "LeftUpperLeg", "Spine", "LeftUpperArm", "Head")]
_NOW.append(max(v.co.z for v in BODY.data.vertices))
SX = B["LeftUpperArm"].head_local.x / 0.198
DZ = 0.0  # vertical shift of the posed hero (feet on the ground)


def H(z):
    return float(np.interp(z, _REF, _NOW)) if z <= _REF[-1] else _NOW[-1] + z - _REF[-1]


def Z(z):
    return H(z) + DZ


FINGERS = g.FINGER_BONES
FEET, LEGS, TRUNK = g.FEET, g.LEGS, g.TORSO_ALL
HOOD = {"Head", "Jaw", "Neck", "UpperChest", "Chest", "LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm"}
for n in ("Chest_Shirt", "Chest_ShirtTail", "Legs_Breeches", "Feet_Boots", "Chest_Ember", "Chest_EmberSetting"):
    if n in bpy.data.objects:
        bpy.data.objects.remove(bpy.data.objects[n], do_unlink=True)
HAIR = [o for o in bpy.data.objects if o.name.startswith("Head_Hair")]


def note(msg):
    print("[%s %.0fs] %s" % (FIG, time.time() - T0, msg), flush=True)


def set_mat(ob, m):
    ob.data.materials.clear()
    ob.data.materials.append(M[m])
    return ob


# ---------------------------------------------------------------- rest-pose pieces
def trunk(name, z0, sleeve, offset, collar=1.555, relax=30, lean=0.35, dense=1):
    cuts = g.arm_cut(sleeve) + [((0, 0, H(collar)), (0, -lean, 1), g.ALL), ((0, 0, H(z0)), (0, 0, -1), g.ALL)]
    return F.surf(name, TRUNK, cuts, offset, relax, dense)


def hose():
    z = H(0.106)
    cuts = [((0, 0, z), (0, 0, -1), g.LEG_L), ((0, 0, z), (0, 0, -1), g.LEG_R), ((0, 0, H(1.05)), (0, 0, 1), g.ALL)]
    return set_mat(F.surf("Legs_Hose", LEGS, cuts, 0.006, 10), "hose")


def soles():
    """A turned leather sole: a dark welt round the foot of each boot, once he is standing."""
    out = []
    ft = bpy.data.objects["Feet_Boots"] if "Feet_Boots" in bpy.data.objects else next(o for o in bpy.data.objects if o.name.startswith("Feet_") and "Wrap" not in o.name)
    P, t = F.co(ft), F.tree(ft)
    for s in (1, -1):
        q = P[(P[:, 0] * s > 0) & (P[:, 2] < 0.028)]
        if len(q) < 10:
            continue
        z0 = q[:, 2].min()
        c = (q[:, :2].min(0) + q[:, :2].max(0)) / 2
        ring = []
        for k in range(73):  # follow the boot itself, a finger's width above the ground
            d = Vector((math.cos(k * math.pi / 36), math.sin(k * math.pi / 36), 0))
            hit = t.ray_cast(Vector((c[0], c[1], z0 + 0.010)) + d * 0.3, -d, 0.3)[0]
            ring.append(np.array(hit[:2]) if hit else ring[-1])
        ring = np.array(ring)
        rows = [[(*(c + (r - c) * k), z0 + z) for r in ring] for k, z in ((0.96, 0.015), (1.02, 0.011), (1.015, 0.002), (0.95, 0.0))]
        o = F.grid("Feet_Sole", np.array(rows))
        F.outward(o)
        F.modify(o, "SOLIDIFY", thickness=0.004)
        F.store_rest(o)
        out.append(set_mat(o, "leather"))
    return out


def boots(top, name="Feet_Boots", mat="boot"):
    ob = g.shell(name, FEET, g.leg_cut(top, keep_lower=True), 0.009, 0.007, M[mat], relax=14, fill=0.006,
                 wrinkle=(0.007, 0.022))
    P, z1 = F.co(ob), F.co(ob)[:, 2].max()
    for s in F.SIDES:  # the shaft stands a little off the leg, over the hose
        a, b = B[s + "Foot"].head_local, B[s + "LowerLeg"].head_local
        for i in np.where(P[:, 0] * F.SIDES[s] > 0)[0]:
            q = Vector(P[i])
            k = min(1.0, max(0.0, (q.z - a.z - 0.02) / 0.07))
            c = a.lerp(b, (q.z - a.z) / (b.z - a.z))
            d = Vector((q.x - c.x, q.y - c.y, 0))
            P[i] = q + d.normalized() * 0.006 * k
    F.set_co(ob, P)
    ob["shaft"] = z1
    return ob


def tuck_hose(hs, bt):
    """Hose goes inside the boot; then drop the skin of the foot, as the game's body mask does under footwear."""
    t, P, top = F.part_trees(BODY)["T"], F.co(hs), bt["shaft"] + DZ
    for i, q in enumerate(P):
        if q[2] < top + 0.004:
            loc, n, _, d = t.find_nearest(Vector(q))
            if d > 0.002:
                P[i] = loc + n * 0.002
    F.set_co(hs, P)
    F.clear(bt, [BODY], 0.0035, 4)


def mask_feet(top):
    """Hide the skin inside the footwear once everything has been measured."""
    g.drop_faces(BODY, lambda c: c.z < top)


def shin(name, z1, z0, mat, off=0.017, half=0.052):
    """Shin plate: the front of the lower leg, pushed off the hose."""
    out = []
    for s in F.SIDES:
        cx = B[s + "LowerLeg"].head_local.lerp(B[s + "Foot"].head_local, 0.5).x
        reg = g.LEG_L if s == "Left" else g.LEG_R
        cuts = [((0, 0, H(z1)), (0, 0, 1), reg), ((0, 0, H(z0)), (0, 0, -1), reg),
                ((0, -0.028, 0), (0, 1, 0), reg), ((cx - half, 0, 0), (-1, 0, 0), reg), ((cx + half, 0, 0), (1, 0, 0), reg)]
        out.append(set_mat(F.surf(name + s, {s + "LowerLeg"}, cuts, off, 20), mat))
    return out


def gloves(cuff=0.8, name="Hands_Gloves", mat="leather", fingers=True, thick=0.0028):
    keep = {"LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"} | (FINGERS if fingers else set())
    if not fingers:
        keep |= {s + "ThumbMetacarpal" for s in F.SIDES}
    ob = F.surf(name, keep, g.arm_cut(cuff, keep_outer=True), 0.0028, 3, 1 if fingers else 2)
    F.modify(ob, "SOLIDIFY", thickness=thick, offset=1.0)
    return set_mat(ob, mat)


def bind_wraps(ob, pitch=0.022, amp=0.003):
    """Cloth strips wound round a limb: overlapping steps along the rest-pose limb axis."""
    P, N = F.co(ob), F.normals(ob)
    lay = ob.data.uv_layers.active.data
    uv = np.zeros((len(P), 2))
    for l in ob.data.loops:
        uv[l.vertex_index] = lay[l.index].uv
    k = (uv[:, 1] + 0.22 * uv[:, 0] + 0.004 * np.sin(uv[:, 0] * 40)) / pitch
    F.set_co(ob, P + N * (((k % 1.0) ** 0.7) * amp)[:, None])


def hood(name, gap, face=(0.063, 1.612, 1.772), radius=0.175, relax=30, peak=(0.0, 0.0), front_drop=0.0, helm=False):
    """Mail coif, cowl or hood: the skin of head, neck and shoulder tops, with an oval left open for the face."""
    ob = F.surf(name, HOOD, [((0, 0, H(1.36)), (0, 0, -1), g.ALL)], 0.0, 0, 0)
    cy = B["Head"].head_local.y
    fw, z0, z1 = face[0] * SX ** 0.5, H(face[1]), H(face[2])

    def drop(c):
        if ((c.x / fw) ** 2 + ((c.z - (z0 + z1) / 2) / ((z1 - z0) / 2)) ** 2) < 1 and c.y < cy - 0.02:
            return True
        rad = math.hypot(c.x, (c.y + 0.0) * 1.05)
        return c.z < H(1.60) and rad > radius * SX + front_drop * max(0, -c.y / 0.15)

    g.drop_faces(ob, drop)
    F.smooth_rim(ob, 25)
    for k in range(max(1, relax // 10) + 1):
        if k:
            F.modify(ob, "SMOOTH", factor=1.0, iterations=10)
        F.clear(ob, [BODY], 0.003, 2, 3)
    P, N = F.co(ob), F.normals(ob)
    P = P + N * gap
    top, k0 = H(1.84), H(1.74)
    if helm:  # thin arming cap only where the iron sits
        low = np.clip((P[:, 2] - H(1.68)) / 0.04, 0, 1)
        P -= N * (low * max(0, gap - 0.004))[:, None]
    k = np.clip((P[:, 2] - k0) / (top - k0), 0, None)
    back = np.clip((P[:, 1] - cy + 0.03) / 0.12, 0, 1)
    P[:, 2] += peak[0] * k ** 2 * back
    P[:, 1] += peak[1] * k ** 2 * back
    F.set_co(ob, P)
    F.modify(ob, "SMOOTH", factor=0.5, iterations=6)
    g.bind(ob)
    return ob


def shoulder_cape(name, over, length, gap, r0=0.080, z=1.592, slope=30, frames=55, n=140, rows=18, arc=None, back=0.0, **kw):
    """The short round cape sewn to a coif, hood or cowl: cut as a cone, then dropped onto the shoulders."""
    c = F.joint("Neck", DZ)
    f = 1.5 * math.pi
    ob = F.cape(name, (0.0, c.y + 0.008, Z(z)), r0 * SX ** 0.5, length, math.radians(slope), n=n, rows=rows,
                arc=(f, f + 2 * math.pi) if arc is None else (f + arc, f + 2 * math.pi - arc),
                hem=lambda t: length + back * max(0, math.sin(t)) ** 2, folds=0.004, nf=9)
    F.outward(ob)
    F.clear(ob, over, gap, 4)
    F.drape(ob, over, lambda q, i: 1.0 if i < n else 0.0, frames=frames, thick=gap * 0.7, **kw)
    F.clear(ob, over, gap, 6)
    F.store_rest(ob)
    final(ob, over)
    return ob


def head_piece(name, prof, rim, gap=0.016, brim=None, n=72, ridge=0.0, mat="helm", ripple=0.0012):
    """A raised iron skull fitted to the hero's own head. PROF(h) = radius share at height share h;
    RIM(a) = lower edge height (design m) at angle a; BRIM = (width, droop) for a kettle hat."""
    hv = np.array([v.co for v in BODY.data.vertices if v.co.z > H(1.755)])
    rx = np.abs(hv[:, 0]).max() + gap
    y0, y1 = hv[:, 1].min(), hv[:, 1].max()
    cy, ry = (y0 + y1) / 2, (y1 - y0) / 2 + gap
    apex = H(1.84) + prof[1]
    rows = 30
    P = []
    base = H(1.755)
    for i in range(rows):
        t = i / (rows - 1)
        row = []
        for j in range(n):
            a = 2 * math.pi * j / n
            zr = H(rim(a))
            z = apex - 0.0005 + (zr - apex) * t ** 1.25
            h = max(0.0, min(1.0, (z - base) / (apex - base)))
            r = prof[0](h) + 0.0006
            q = Vector((rx * r * math.cos(a), cy + ry * r * math.sin(a), z))
            e = 1 + (ridge * math.exp(-(q.x / 0.008) ** 2) + ripple * F.fbm(q, 30, 3)) / 0.09
            row.append((q.x * e, cy + (q.y - cy) * e, q.z))
        P.append(row)
    if brim:
        w, droop = brim
        for k in range(1, 9):
            t = k / 8
            row = []
            for j in range(n):
                a = 2 * math.pi * j / n
                x, y, z = P[rows - 1][j]
                L = 1 + w * t / 0.1
                row.append((x * L, cy + (y - cy) * L, z - droop * t ** 0.8 + 0.003 * F.fbm((math.cos(a), math.sin(a), t), 2, 1)))
            P.append(row)
    P = np.array(P)
    ob = F.grid(name, P, wrap=True)
    F.outward(ob)
    F.modify(ob, "SOLIDIFY", thickness=0.0035, offset=1.0)
    edge = [tuple(P[-1, j % n]) for j in range(n + 1)]
    parts = [set_mat(ob, mat), F.tubes("rim", [(edge, 0.0042)], M[mat], 8)]
    riv = [(P[rows - 4, j], Vector((math.cos(j / n * 2 * math.pi), math.sin(j / n * 2 * math.pi), 0)))
           for j in range(0, n, 6)]
    parts.append(F.studs("riv", [(Vector(p) + d * 0.0045, d) for p, d in riv], 0.0045, M["iron"]))
    parts.append(F.dome(Vector((0, cy, apex - 0.004)), Vector((0, 0, 1)), 0.012, M[mat], 0.7, 14))
    for p in parts:
        for q in p.data.polygons:
            q.use_smooth = True
    ob = F.join(name, parts)
    vg = ob.vertex_groups.new(name="Head")
    vg.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    g.bind(ob)
    return ob


# ---------------------------------------------------------------- pose
STAND = {"LeftUpperLeg": (0.10, -0.10, -1), "LeftLowerLeg": (0.07, 0.10, -1), "LeftFoot": (0.22, -1, -0.52),
         "RightUpperLeg": (-0.13, 0.05, -1), "RightLowerLeg": (-0.07, 0.12, -1), "RightFoot": (-0.38, -1, -0.52)}
CROUCH = {"Spine": (0, -0.14, 1), "Chest": (0, -0.12, 1), "UpperChest": (0, -0.04, 1), "Head": (0.0, -0.02, 1),
          "LeftUpperLeg": (0.16, -0.42, -1), "LeftLowerLeg": (0.06, 0.24, -1), "LeftFoot": (0.2, -1, -0.52),
          "RightUpperLeg": (-0.2, 0.0, -1), "RightLowerLeg": (-0.08, 0.36, -1), "RightFoot": (-0.4, -1, -0.52)}


def pose(aims, holds=None, curls=None):
    """AIMS bone directions; HOLDS side -> (radius, point, direction, elbow pole, glove, diag)."""
    global DZ
    F.aim(aims)
    grips = {}
    shift = Vector()
    if holds:
        # place the whole hold for this hero's height, then bring it in until the shorter arm reaches
        k = sum((Vector((0, 0, H(q[1][2]) - q[1][2])) for q in holds.values()), Vector()) / len(holds)
        fist = {side: F.Grip(side, q[0], skin=q[4], diag=q[5]) for side, q in holds.items()}
        for _ in range(6):
            miss = Vector()
            for side, (r, p, d, pole, skin, diag) in holds.items():
                q = Vector(p) + k + shift
                q.x *= SX if len(holds) == 1 else 1
                bpy.context.view_layer.update()
                res = REPORT["holds"][side] = F.hold(side, fist[side], q, d, pole)
                grips[side] = (q, Vector(d).normalized())
                if res["reach_short_mm"] > 1:
                    s0 = ARM.pose.bones[side + "UpperArm"].head
                    miss += (Vector(s0) - q).normalized() * (res["reach_short_mm"] / 1000 + 0.004)
            if miss.length == 0:
                break
            shift += miss
        REPORT["hold_moved_mm"] = round(shift.length * 1000)
    for side, c in (curls or {}).items():
        F.curl(side, *c)
    pieces = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in pieces:
        if o.data.attributes.get("rest") is None:
            F.store_rest(o)
    worn = [o for o in pieces if o.get("worn")]
    for o in worn:
        F.remember_cover(o, [BODY] + [q for q in worn if q is not o])
    DZ = F.bake()
    note("posed, holds %s" % REPORT["holds"])
    return {s: (p + Vector((0, 0, DZ)), d) for s, (p, d) in grips.items()}


# ---------------------------------------------------------------- posed-space finishing
def raw(ob, below):
    """Clipping of the plain skinned garment, before any settling: what the rig alone gives."""
    REPORT["garments"].setdefault(ob.name, {})["skinned_only"] = F.measure(ob, below, BODY)


def final(ob, below):
    REPORT["garments"].setdefault(ob.name, {})["settled"] = F.measure(ob, below, BODY)
    r = REPORT["garments"][ob.name]["settled"]
    note("%s skin out %s%% gap %s layers %s" % (ob.name, r["skin"]["pct"], r["gap_mm"],
                                               {k: v["pct"] for k, v in r.get("layers_below", {}).items()}))


def settle(ob, below, gap, belt=None, frames=40, cuffs=True, collar=True, extra=None, slacken=0, **kw):
    """Drape a skinned garment on the layers beneath and clear it of them. Pinned at collar, belt and cuffs."""
    raw(ob, below)
    b = F.boundary(ob)
    P = F.co(ob)
    F.clear(ob, below, gap, 4)
    zc = P[:, 2].max()

    def pin(c, i):
        if extra and extra(c):
            return 1.0
        if belt and abs(c.z - belt) < 0.022:
            return 1.0
        if b[i] and ((collar and c.z > zc - 0.11 and abs(c.x) < 0.13) or (cuffs and abs(c.x) > 0.12)):
            return 1.0
        return 0.0

    F.drape(ob, below, pin, frames=frames, thick=gap * 0.8, **kw)
    for _ in range(slacken):  # heavy cloth bridges the chest instead of moulding to it
        P = F.co(ob)
        S = F.smooth_field(ob, P.copy(), 12)
        k = np.clip((P[:, 2] - (belt + 0.05)) / 0.06, 0, 1) * (~b)
        F.set_co(ob, P + (S - P) * k[:, None])
        F.clear(ob, below, gap, 2)
    F.clear(ob, below, gap, 6)
    final(ob, below)
    return ob


def cinch(obs, z, below, gap, band=0.06):
    """Pull garments in at the belt line to GAP off the layer beneath, fading out over BAND."""
    t = F.tree(below)
    for o in obs:
        P = F.co(o)
        for i, p in enumerate(P):
            k = 1 - abs(p[2] - z) / band
            if k <= 0:
                continue
            loc, n, _, d = t.find_nearest(Vector(p), 0.12)
            if loc is not None and d > gap:
                P[i] += (np.array(loc + (Vector(p) - loc).normalized() * gap) - p) * min(1, k * 1.6)
        F.set_co(o, P)


def tuck(ob, lo, hi, gap):
    """Draw a sleeve in under a bracer or cuff wrap, between LO and HI of the forearm (0 elbow, 1 wrist)."""
    t, lab, P = F.part_trees(BODY), F.labels(ob), F.co(ob)
    for s in F.SIDES:
        a, b = F.joint(s + "LowerArm", DZ), F.joint(s + "Hand", DZ)
        for i in np.where(lab == s[0])[0]:
            p = Vector(P[i])
            k = (p - a).dot(b - a) / (b - a).length_squared
            w = min(1, max(0, (k - lo + 0.08) / 0.08), max(0, (hi + 0.1 - k) / 0.08))
            loc, n, _, d = t[s[0]].find_nearest(p, 0.1)
            if w > 0 and loc is not None and d > gap:
                P[i] = p.lerp(loc + n * gap, w)
    F.set_co(ob, P)


def hang(name, under, z0, z1, gap, flare, mat, belt, frames=45, clear=None, pins=0.02, **kw):
    """A skirt: built from the hips' own outline under the belt, then draped."""
    ck = {k: kw.pop(k) for k in ("mass", "stiff", "bend", "slack") if k in kw}
    ob = F.skirt(name, under, z0, z1, gap, flare, **kw)
    F.outward(ob)
    F.clear(ob, under, gap * 0.8, 4)
    F.drape(ob, under, lambda c, i: 1.0 if c.z > belt - pins else 0.0, frames=frames, thick=max(0.004, gap * 0.6), **ck)
    F.clear(ob, under, clear or gap * 0.8, 5)
    F.store_rest(ob)
    final(ob, under)
    return set_mat(ob, mat)


def quilt(width=0.03, depth=0.0042):
    return lambda u, v, p: depth * (abs(math.sin(math.pi * u / width)) ** 0.55 - 0.6) + 0.0012 * F.fbm(p, 55)


def folds(depth=0.003, scale=9.0):
    return lambda u, v, p: depth * F.fbm((p.x, p.y, p.z * 0.35), scale * 2.2, 2.0) + 0.0008 * F.fbm(p, 70, 5)


def finish(ob, thick, mat, disp=None, sub=1, **kw):
    F.finalize(ob, thick, 0 if DRAFT else sub, None if DRAFT else disp, M[mat], **kw)
    return ob


def edging(name, ob, r, mat, zmax=9.0):
    """A thick worked edge along the free rim of a sheet (double mail rows, bound hide)."""
    P = [v.co.copy() for v in ob.data.vertices]
    cnt = {}
    for p in ob.data.polygons:
        for k in p.edge_keys:
            cnt[k] = cnt.get(k, 0) + 1
    e = [([P[a], P[b]], r) for (a, b), n in cnt.items() if n == 1 and max(P[a].z, P[b].z) < zmax]
    o = F.tubes(name, e, M[mat], 6)
    F.store_rest(o)
    return o


def rigid_clear(ob, below, gap):
    """Move a hard plate as one piece until it clears the layers beneath."""
    for _ in range(12):
        need, d = 0.0, Vector()
        for b in below:
            t = F.tree(b)
            for p in F.co(ob)[::2]:
                loc, n, _, _ = t.find_nearest(Vector(p), 0.05)
                if loc is not None:
                    s = gap - (Vector(p) - loc).dot(n)
                    if s > 0.0005:
                        d += n * s
                        need = max(need, s)
        if need == 0:
            break
        ob.data.transform(Matrix.Translation(d.normalized() * min(0.006, need)))
        ob.data.update()


def belt(over, z, height=0.065, thick=0.0045, mat="leather", tail=True, buckle="iron", name="Belt_Hide", tilt=0.0, bx=0.03):
    ob = F.strap(name, over, z, height, thick, tilt=tilt)
    F.store_rest(ob)
    parts = [set_mat(ob, mat)]
    t = F.tree(ob)
    hit = t.ray_cast(Vector((bx, -0.6, z)), Vector((0, 1, 0)))
    if hit[0] and buckle:
        c = hit[0]
        n = Vector((0.12, -1, 0)).normalized()
        x = Vector((1, 0.12, 0)).normalized()
        w, h = 0.027, height * 0.62
        fr = [c + n * 0.006 + x * sx * w + Vector((0, 0, sz * h)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
        parts.append(F.tubes("bk", [(fr, 0.0042), ([c + n * 0.009 - x * w, c + n * 0.010 + x * w * 1.05], 0.003)], M[buckle], 8))
    if hit[0] and tail:
        c = hit[0]
        P = np.zeros((14, 5, 3))
        lay = F.trunk_tree(over)
        y = c.y
        for i in range(14):
            v = i / 13
            z = c.z + 0.012 - 0.19 * v
            xs = [c.x + 0.055 + 0.012 * v + (j / 4 - 0.5) * height * 0.62 * (1 - 0.35 * max(0, v - 0.85) / 0.15) for j in range(5)]
            hits = [lay.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))[0] for x in xs]
            y = min([y] + [h.y for h in hits if h])
            for j in range(5):
                P[i, j] = (xs[j], y - 0.010 - 0.003 * math.sin(v * 5), z)
        tl = F.grid("tl", P)
        F.outward(tl)
        F.modify(tl, "SOLIDIFY", thickness=0.003)
        F.store_rest(tl)
        parts.append(set_mat(tl, mat))
    return F.join(name, parts)


EMBER = 1.335  # one fixed height on the hero, clear of hoods and capes (../armour.md, section 9)


def ember(host, z=EMBER, lift=0.004):
    """The hero's chest ember in a dull setting: the only orange on the figure."""
    t = F.tree(host)
    hit = t.ray_cast(Vector((0, -0.8, Z(z))), Vector((0, 1, 0)))
    p, n = hit[0], Vector((0, -1, 0.16)).normalized()
    e = F.dome(p + n * lift, n, 0.019, M["ember"], 0.45, 18)
    e.name = "Chest_Ember"
    x = n.cross(Vector((0, 0, 1))).normalized()
    y = n.cross(x)
    ring = [p + n * (lift + 0.001) + (x * math.cos(a) + y * math.sin(a)) * 0.0225 for a in (2 * math.pi * k / 28 for k in range(29))]
    r = F.tubes("Chest_EmberSetting", [(ring, 0.0048)], M["iron"], 8)
    return p, n, [e, r]


def ribbon(name, host, path, width, mat, lift=0.003, cross=5, glow=None, v_flip=False):
    """A strip sewn onto HOST along a UV path (metres). UV u = metres along, v = 0..1 across."""
    path = np.array(path, float)
    seg = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    n = max(3, int(seg[-1] / 0.007))
    s = np.linspace(0, seg[-1], n)
    C = np.c_[np.interp(s, seg, path[:, 0]), np.interp(s, seg, path[:, 1])]
    tn = np.gradient(C, axis=0)
    tn /= np.linalg.norm(tn, axis=1, keepdims=True)
    nr = np.c_[-tn[:, 1], tn[:, 0]]
    q = [tuple(C[i] + nr[i] * width * (j / (cross - 1) - 0.5)) for i in range(n) for j in range(cross)]
    hit = F.uv_sample(host, q)
    V, idx, UV, G = [], {}, [], []
    for k, h in enumerate(hit):
        if h is None:
            continue
        idx[k] = len(V)
        V.append(h[0] + h[1] * lift)
        UV.append((s[k // cross], (k % cross) / (cross - 1)))
        G.append(glow(s[k // cross]) if glow else 0.0)
    Fc = [tuple(idx[x] for x in (i * cross + j, i * cross + j + 1, (i + 1) * cross + j + 1, (i + 1) * cross + j))
          for i in range(n - 1) for j in range(cross - 1)
          if all(x in idx for x in (i * cross + j, i * cross + j + 1, (i + 1) * cross + j + 1, (i + 1) * cross + j))]
    ob = F.new_mesh(name, V, Fc, UV)
    good = [h for h in hit if h]
    if ob.data.polygons and ob.data.polygons[0].normal.dot(good[0][1]) < 0:
        ob.data.flip_normals()
    at = ob.data.attributes.new("glow", "FLOAT", "POINT")
    at.data.foreach_set("value", np.array(G, dtype=np.float32))
    F.store_rest(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    return set_mat(ob, mat)


def uv_at(host, p):
    t = F.tree(host)
    loc, n, i, _ = t.find_nearest(p)
    poly = host.data.polygons[i]
    li = min(poly.loop_indices, key=lambda l: (host.data.vertices[host.data.loops[l].vertex_index].co - loc).length)
    return tuple(host.data.uv_layers.active.data[li].uv)


def tabard(name, over, half, z_front, z_back, belt_z, neck=0.078, front_only=False, z_top=1.36, cols=26, gap=0.009):
    """A panel laid front to back over the shoulders (or down the front only), tucked under the belt."""
    t = F.tree(over)
    zc = Z(z_top)
    xs = np.linspace(-half, half, cols)
    zs = np.arange(belt_z + 0.03, zc, 0.014)
    arch = np.radians(np.arange(0, 181, 4))
    rows = []

    def ray(x, sign, z):
        r = [t.ray_cast(Vector((x, sign * 0.7, z + dz)), Vector((0, -sign, 0)))[0] for dz in (0.008, -0.008)]
        r = [q.y * sign for q in r if q]
        return max(r) if r else None

    def down(sign, zend):
        out, prev = [], None
        z = zs[0]
        while z > zend:
            y = [ray(x, sign, z) for x in xs]
            good = [v for v in y if v is not None]
            y = np.array([v if v is not None else (min(good) if good else 0.1) for v in y])
            y = np.convolve(np.r_[y[:1].repeat(3), y, y[-1:].repeat(3)], np.ones(7) / 7, "valid")
            y = np.maximum(y, prev - 0.004 if prev is not None else y)
            prev = y
            out.append([(x, sign * (v + gap + 0.004 * math.sin(x * 60) * min(1, (zs[0] - z) / 0.2)), z) for x, v in zip(xs, y)])
            z -= 0.014
        return out

    front_low = down(-1, z_front)[::-1]
    rows += front_low
    kf = len(rows)
    for z in zs[1:]:
        rows.append([(x, -(ray(x, -1, z) or 0.1) - gap, z) for x in xs])
    if not front_only:
        for a in arch:
            row = []
            for x in xs:
                d = Vector((0, -math.cos(a), math.sin(a)))
                o = Vector((x, 0.0, zc))
                hit = t.ray_cast(o + d * 0.7, -d)[0]
                row.append(tuple((hit or o + d * 0.12) + d * gap))
            rows.append(row)
        for z in zs[::-1][:-1]:
            rows.append([(x, (ray(x, 1, z) or 0.1) + gap, z) for x in xs])
        rows += down(1, z_back)
    P = np.array(rows)
    hole = Z(1.462)

    def keep(i, j):
        q = P[i:i + 2, j:j + 2].reshape(-1, 3).mean(0)
        return front_only or not (q[2] > hole + 0.35 * max(0, q[1]) and abs(q[0]) < neck * SX)

    ob = F.grid(name, P, keep=keep)
    # UVs straight from the pattern: u = x, v = distance from the front hem
    v = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, cols // 2], axis=0), axis=1))]
    lay = ob.data.uv_layers.active.data
    for l in ob.data.loops:
        i, j = divmod(l.vertex_index, cols)
        lay[l.index].uv = (xs[j], v[i])
    if ob.data.polygons[5].normal.y > 0:
        ob.data.flip_normals()
    ob["part"] = "T"
    F.clear(ob, over, gap * 0.7, 3)
    top = Z(1.44)
    F.drape(ob, over, lambda c, i: 1.0 if (abs(c.z - belt_z) < 0.02 or c.z > top or (front_only and c.z > Z(1.36))) else 0.12,
            frames=35, mass=0.35, stiff=20, bend=0.6, slack=0.01, thick=0.005)
    F.clear(ob, over, gap * 0.7, 5)
    F.store_rest(ob)
    final(ob, over)
    return ob


def fringe(name, ob, length, mat, zmax=9.0, step=0.006, seed=1, inside=None):
    """Knotted wool fringe along the free lower edge of a sheet."""
    rng = random.Random(seed)
    cnt = {}
    for p in ob.data.polygons:
        for k in p.edge_keys:
            cnt[k] = cnt.get(k, 0) + 1
    P = [v.co for v in ob.data.vertices]
    c = Vector(np.mean(F.co(ob), 0))
    paths = []
    for (a, b), n in cnt.items():
        if n != 1 or min(P[a].z, P[b].z) > zmax or (inside and not inside((P[a] + P[b]) / 2)):
            continue
        for k in range(max(1, int((P[a] - P[b]).length / step + rng.random()))):
            q = P[a].lerp(P[b], rng.random())
            o = Vector((q.x - c.x, q.y - c.y, 0)).normalized()
            L = length * rng.uniform(0.7, 1.25)
            dx = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), 0)) * 0.25
            pts = [q + Vector((0, 0, 0.006)), q + o * 0.004 + Vector((0, 0, -L * 0.35)) + dx * L * 0.3,
                   q + o * 0.003 + Vector((0, 0, -L * 0.7)) + dx * L * 0.7, q + Vector((0, 0, -L)) + dx * L * 1.1]
            paths.append((pts, [0.0016, 0.0021, 0.0017, 0.0007]))
    ob = F.tubes(name, paths, M[mat], 4)
    F.store_rest(ob)
    return ob


def shag(name, ob, count, length, mat, seed=1, keep=None):
    """Shaggy pile: short combed locks lying down the slope of a wool sheet."""
    rng = random.Random(seed)
    ob.data.calc_loop_triangles()
    tris = [(t, t.area) for t in ob.data.loop_triangles]
    w = [a for _, a in tris]
    P = [v.co for v in ob.data.vertices]
    paths = []
    for t, _ in rng.choices(tris, w, k=count):
        a, b, c = (P[i] for i in t.vertices)
        u, v = sorted((rng.random(), rng.random()))
        q = a * u + b * (v - u) + c * (1 - v)
        if keep and not keep(q):
            continue
        n = t.normal
        d = Vector((rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), -1))
        d = (d - n * d.dot(n))
        d = d.normalized() if d.length > 0.05 else Vector((0, 1, 0))
        L = length * rng.uniform(0.6, 1.3)
        paths.append(([q - n * 0.001, q + d * L * 0.4 + n * 0.004, q + d * L * 0.8 + n * 0.0045, q + d * L + n * 0.001],
                      [0.0007, 0.0013, 0.0011, 0.0004]))
    o = F.tubes(name, paths, M[mat], 4)
    F.store_rest(o)
    return o


def exposed():
    """Skin that a garment covers in the rest pose but that the game camera can see in this pose."""
    dg = bpy.context.evaluated_depsgraph_get()
    from mathutils.bvhtree import BVHTree

    cov = np.zeros(len(BODY.data.vertices), bool)
    for (_, layer), m in F.COVER.items():
        if layer == BODY.name:
            cov |= m
    trees = [BVHTree.FromObject(o, dg) for o in bpy.data.objects if o.type == "MESH" and o is not BODY]
    own = BVHTree.FromObject(BODY, dg)
    P, N = F.co(BODY), F.normals(BODY)
    seen = []
    for i in np.where(cov)[0]:
        p = Vector(P[i]) + Vector(N[i]) * 0.0008
        if N[i] @ np.array(CAM) > 0.05 and not own.ray_cast(p, CAM)[0] and not any(t.ray_cast(p, CAM)[0] for t in trees):
            seen.append(P[i])
    r = {"covered_points": int(cov.sum()), "visible_to_camera": len(seen)}
    if seen:
        r["where"] = [[round(float(x), 2) for x in p] for p in seen[:: max(1, len(seen) // 6)]]
    REPORT["exposed_skin"] = r
    note("exposed skin %s" % r)


def drop(names):
    for o in names:
        bpy.data.objects.remove(o, do_unlink=True)


# ---------------------------------------------------------------- the figures
BELT = 1.035


def plate_base(mail_offset=0.028, lames=1, aketon_only=False, mail_sleeve=0.444):
    """Rest-pose layers every Plate outline shares: hose, boots, shin plates, aketon, mail."""
    r = {"hose": hose(), "boots": boots(0.3), "shin": shin("Legs_ShinPlate", 0.485, 0.13, "iron"),
         "aketon": trunk("Chest_Aketon", 0.985, 0.93, 0.010, 1.602, relax=20)}
    if not aketon_only:
        r["mail"] = trunk("Chest_Hauberk", 0.985, mail_sleeve, mail_offset, 1.572, relax=40)
        r["lames"] = [(s, i, g.deltoid_lame("Shoulders_Lame%d%s" % (i, s), F.SIDES[s], a, b, 0.041 - 0.0025 * i, 0.0035, M["iron"]))
                      for s in F.SIDES for i, (a, b) in enumerate(((-0.05, 0.05), (0.035, 0.095), (0.08, 0.135))[:lames])]
    return r


def plate_layers(r, mail_hem=0.712, ak_hem=0.562, folds=0.007):
    """Settle aketon, then mail, then the two skirts, inside out."""
    bz = Z(BELT)
    tuck_hose(r["hose"], r["boots"])
    cinch([r["aketon"]], bz, [BODY], 0.010)
    settle(r["aketon"], [BODY], 0.007, bz, mass=0.5, stiff=30, bend=5.0, slack=0.025)
    ask = hang("Chest_AketonSkirt", [BODY, r["hose"]], bz + 0.016, Z(ak_hem), 0.013, 0.13, "aketon", bz, mass=0.5, stiff=35,
               bend=9.0, slack=0.0, folds=folds, nf=7, splits=(1.5 * math.pi, 0.5 * math.pi), split_z=Z(0.74), seed=3)
    r["ask"] = ask
    cinch([ask], bz + 0.012, [r["aketon"]], 0.003, 0.075)
    under = [r["aketon"], ask]
    if "mail" in r:
        cinch([r["mail"]], bz, under, 0.013)
        settle(r["mail"], [r["aketon"]], 0.012, bz, frames=50, cuffs=False, mass=1.1, stiff=40, bend=0.15, slack=0.015, slacken=4)
        r["msk"] = hang("Chest_HauberkSkirt", [BODY, r["hose"], ask], bz + 0.016, Z(mail_hem), 0.014, 0.10, "mail", bz,
                        mass=1.1, stiff=40, bend=0.15, slack=0.02, folds=0.016, nf=10,
                        splits=(1.5 * math.pi, 0.5 * math.pi), split_z=Z(0.80), seed=5)
        cinch([r["msk"]], bz + 0.012, [r["mail"]], 0.003, 0.075)
    return bz


def finish_plate(r):
    finish(r["aketon"], 0.006, "aketon", quilt(), sub=2)
    finish(r["ask"], 0.007, "aketon", quilt(), sub=2)
    finish(r["hose"], 0.003, "hose", folds(0.006, 9), sub=2)
    for s in r["shin"]:
        finish(s, 0.003, "iron")
    if "mail" in r:
        F.ragged(r["msk"], 0.006, scale=60)
        finish(r["mail"], 0.004, "mail", folds(0.004, 12))
        finish(r["msk"], 0.004, "mail", folds(0.004, 12))
        for _, _, o in r["lames"]:
            rigid_clear(o, [r["mail"]], 0.003)
            F.store_rest(o)


def shin_straps(r):
    out = []
    for s in F.SIDES:
        a, b = F.joint(s + "LowerLeg", DZ), F.joint(s + "Foot", DZ)
        t = F.tree([r["hose"], r["boots"]] + r["shin"])
        for k in (0.2, 0.62):
            c = a.lerp(b, k)
            ring = []
            for i in range(29):
                an = 2 * math.pi * i / 28
                d = Vector((math.cos(an), math.sin(an), 0))
                h = t.ray_cast(c + d * 0.14, -d, 0.14)
                ring.append((h[0] if h[0] else c + d * 0.05) + d * 0.004)
            out.append(F.tubes("Legs_Strap", [([q + Vector((0, 0, dz)) for q in ring], 0.0045) for dz in (-0.004, 0.004)], M["leather"], 6))
    return out


def coif_and_skull(low=True):
    c = hood("Head_Coif", 0.010, relax=20, radius=0.115, helm=True)
    prof = (lambda h: (1 - h ** 2.0) ** 0.78, 0.052)
    rim = lambda a: 1.768 - 0.052 * (0.5 + 0.5 * math.sin(a)) ** 0.7 - 0.012 * abs(math.cos(a))  # noqa: E731
    h = head_piece("Head_Skull", prof, rim, gap=0.019, ridge=0.0025)
    return c, h


def brow_band(skull, low=0.006, high=0.052, n=120):
    """The Ember-Lit Helm's charcoal cloth band, wrapped round the iron above the rim, with the line's dark stitch."""
    t, hv = F.tree(skull), F.co(skull)
    cy = (hv[:, 1].min() + hv[:, 1].max()) / 2
    lowest = []
    for j in range(n):  # the rim's height at each angle
        a = 2 * math.pi * j / n
        zs = [q[2] for q in hv if abs(math.atan2(math.sin(math.atan2(q[1] - cy, q[0]) - a), math.cos(math.atan2(q[1] - cy, q[0]) - a))) < 0.06]
        lowest.append(min(zs))

    def on(j, k, lift):
        a = 2 * math.pi * j / n
        d = Vector((math.cos(a), math.sin(a), 0))
        i0 = int(j) % n
        z = lowest[i0] * (1 - j % 1) + lowest[(i0 + 1) % n] * (j % 1) + low + (high - low) * k
        c = Vector((0, cy, z))
        q = t.ray_cast(c + d * 0.3, -d, 0.3)[0]
        return (q or c + d * 0.1) + d * lift

    band = F.grid("band", np.array([[tuple(on(j, k / 5, 0.0025 + 0.0012 * math.sin(math.pi * k / 5))) for j in range(n)] for k in range(6)]), wrap=True)
    F.outward(band)
    F.modify(band, "SMOOTH", factor=0.5, iterations=3)
    F.modify(band, "SOLIDIFY", thickness=0.003, offset=1.0)
    set_mat(band, "charcoal")
    m = n // 5
    waves = [([on(j * n / (m * 10), 0.5 + 0.28 * math.sin(2 * math.pi * j / 10 + ph), 0.0078) for j in range(m * 10 + 1)], 0.0017) for ph in (0, math.pi)]
    ob = F.join("Head_BrowBand", [band, F.tubes("stitch", waves, M["thread"], 5)])
    ob.vertex_groups.new(name="Head").add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    g.bind(ob)
    return ob


def settle_coif(c, over, length=0.165):
    raw(c, [BODY])
    F.clear(c, [BODY] + over, 0.004, 5)
    zt = Z(1.60)
    F.drape(c, [BODY] + over, lambda q, i: 1.0 if q.z > zt else 0.0, frames=40, mass=1.0, stiff=30, bend=0.1, slack=0.02, thick=0.009)
    F.clear(c, [BODY] + over, 0.004, 5)
    final(c, [BODY])
    cp = shoulder_cape("Head_Aventail", [BODY] + over, length, 0.011, mass=1.0, stiff=30, bend=0.1, slack=0.0)
    F.ragged(cp, 0.006, scale=60)
    edging("Head_AventailEdge", cp, 0.0048, "mailedge", Z(1.56))
    return cp


def ring_hauberk():
    r = plate_base(lames=1)
    gl = gloves(0.80)
    coif, skull = coif_and_skull()
    d = Vector((-0.40, 0.14, 0.905)).normalized()
    p = Vector((-0.20, -0.24, 1.47))
    h = pose({**STAND, "Spine": (0, 0.03, 1), "Head": (-0.03, -0.05, 1)},
             {"Right": (0.0175, p, d, (-0.8, 0.35, -0.75), 0.006, 14),
              "Left": (0.0165, p - d * 0.42, d, (0.75, 0.25, -0.8), 0.006, 14)})
    bz = plate_layers(r)
    av = settle_coif(coif, [r["aketon"], r["mail"]])
    finish_plate(r)
    finish(av, 0.004, "mailfine", folds(0.002, 12))
    finish(coif, 0.0035, "mailfine", folds(0.002, 12))
    sts = shin_straps(r)
    axe = F.sparth(M)
    F.place(axe, 1.23, h["Right"][0], d, face=CAM, edge=(-1, -0.6, 0.3))
    belt([r["mail"], r["msk"]], bz)
    ember([r["mail"]])
    drop(HAIR)
    return sts, gl, skull


def ember_lit():
    r = plate_base(lames=3)
    gl = gloves(0.80)
    coif, skull = coif_and_skull()
    brow_band(skull)
    d = Vector((-0.40, -0.26, 0.88)).normalized()
    p = Vector((-0.42, -0.22, 1.12))
    h = pose({**STAND, "Head": (0.04, -0.06, 1), "LeftUpperArm": (0.50, -0.22, -0.9), "LeftLowerArm": (-0.35, -0.5, -0.8), "LeftHand": (-0.35, -0.42, -0.8)},
             {"Right": (0.0168, p, d, (-0.45, 0.8, -0.6), 0.006, 16)}, {"Left": (1.25, 0.6)})
    bz = plate_layers(r)
    tb = tabard("Chest_Tabard", [r["mail"], r["msk"]], 0.14 * SX, Z(0.612), Z(0.612), bz)
    av = settle_coif(coif, [r["aketon"], r["mail"], tb], 0.135)
    finish_plate(r)
    finish(av, 0.004, "mailfine", folds(0.002, 12))
    finish(coif, 0.0035, "mailfine", folds(0.002, 12))
    F.ragged(tb, 0.012, zmax=Z(0.7), scale=45)
    F.finalize(tb, 0.004, 0 if DRAFT else 1, None if DRAFT else folds(0.002, 10), M["charcoal"])
    e, n, _ = ember([tb], lift=0.006)
    sts = shin_straps(r)
    # the stitched T: down to the belt and out toward each shoulder, dark until the barrier is hit
    u0, v0 = uv_at(tb, e)
    vb = uv_at(tb, Vector((0, e.y, bz + 0.035)))[1]
    near = lambda s: max(0.0, 1 - s / 0.20) ** 1.6  # noqa: E731
    ribbon("Chest_StitchDown", tb, [(u0, v0 - 0.02), (u0, vb)], 0.05, "knot", glow=near)
    for s in (-1, 1):
        ribbon("Chest_StitchArm%d" % s, tb, [(u0 + s * 0.02, v0 + 0.006), (u0 + s * 0.055, v0 + 0.05), (u0 + s * 0.098, v0 + 0.150)],
               0.05, "knot", glow=near)
    axe = F.hand_axe(M)
    F.place(axe, 0.18, h["Right"][0], d, face=CAM, edge=(-1, -0.2, 0))
    tg = F.targe(M)
    a, b = F.joint("LeftLowerArm", DZ), F.joint("LeftHand", DZ)
    m = a.lerp(b, 0.62)
    fore = (b - a).normalized()
    out = CAM.copy()
    out = (out - fore * out.dot(fore)).normalized()
    tg.data.transform(Matrix.Translation(m + out * 0.088) @ Vector((0, 0, 1)).rotation_difference(out).to_matrix().to_4x4())
    belt([tb, r["mail"], r["msk"]], bz)
    drop(HAIR)
    return sts, gl, skull


def kern_jerkin():
    hs, bt = hose(), boots(0.375)
    shirt = trunk("Chest_Shirt", 0.985, 0.92, 0.016, 1.565, relax=30)
    jerk = trunk("Chest_KernJerkin", 0.985, 0.045, 0.024, 1.54, relax=40)
    br = F.surf("Hands_Bracers", {"LeftLowerArm", "RightLowerArm"}, g.arm_cut(0.70, keep_outer=True) + g.arm_cut(0.985), 0.019, 12)
    hd = hood("Head_KernHood", 0.026, face=(0.068, 1.600, 1.795), radius=0.115, relax=40, peak=(0.05, 0.05))
    d = Vector((0.10, -0.22, 0.97)).normalized()
    p = Vector((0.33, -0.27, 1.07))
    h = pose({**STAND, "Head": (0.05, -0.06, 1), "RightUpperArm": (-0.32, 0.06, -1), "RightLowerArm": (-0.12, -0.34, -1),
              "RightHand": (-0.02, -0.2, -1)},
             {"Left": (0.0172, p, d, (0.55, 0.75, -0.55), 0.0, 14)}, {"Right": (0.55, 0.3)})
    bz = Z(BELT)
    tuck_hose(hs, bt)
    cinch([shirt], bz, [BODY], 0.007)
    settle(shirt, [BODY], 0.005, bz, mass=0.2, stiff=12, bend=0.25, slack=0.07, frames=45)
    ssk = hang("Chest_ShirtSkirt", [BODY, hs], bz + 0.016, Z(0.742), 0.012, 0.16, "linen", bz, mass=0.2, stiff=12, bend=0.3,
               slack=0.03, folds=0.016, nf=13, seed=2)
    cinch([jerk], bz, [shirt], 0.007)
    settle(jerk, [BODY, shirt], 0.006, bz, mass=0.6, stiff=40, bend=6.0, slack=0.01, frames=35)
    jsk = hang("Chest_JerkinSkirt", [BODY, hs, ssk], bz + 0.016, Z(0.792), 0.012, 0.20, "jerkin", bz, mass=0.6, stiff=40, bend=8.0,
               slack=0.0, folds=0.007, nf=5, splits=(0.0, math.pi), split_z=Z(0.91), seed=4)
    cinch([jsk], bz + 0.012, [jerk], 0.003, 0.075)
    raw(br, [BODY])
    tuck(shirt, 0.36, 1.0, 0.004)
    F.clear(br, [BODY, shirt], 0.005, 5)
    final(br, [BODY, shirt])
    # fringed wool mantle: a round-cut cape dropped onto the shoulders, open at the front, long at the back
    front = 1.5 * math.pi
    c = F.joint("Neck", DZ)
    mt = F.cape("Shoulders_Mantle", (0.0, c.y + 0.012, Z(1.572)), 0.088, 0.44, math.radians(24), n=150, rows=30,
                arc=(front + 0.10, front + 2 * math.pi - 0.10), hem=lambda t: 0.405 + 0.27 * max(0, math.sin(t)) ** 1.5,
                folds=0.005, nf=11)
    F.outward(mt)
    over = [BODY, shirt, jerk]
    F.clear(mt, over, 0.012, 3)
    rim = set(range(0, 150))
    cols = {0, 1, 149, 148}
    F.drape(mt, over, lambda q, i: 1.0 if i in rim or (i % 150 in cols and i // 150 < 9) else 0.0, frames=70, mass=0.45, stiff=10,
            bend=0.5, slack=0.0, thick=0.007)
    F.clear(mt, over, 0.008, 5)
    F.store_rest(mt)
    final(mt, over)
    raw(hd, [BODY])
    F.clear(hd, over + [mt], 0.010, 5)
    F.drape(hd, over + [mt], lambda q, i: 1.0 if q.z > Z(1.69) else 0.0, frames=40, mass=0.4, stiff=12, bend=0.6, slack=0.03, thick=0.007)
    F.clear(hd, over + [mt], 0.009, 5)
    final(hd, [BODY])
    hc = shoulder_cape("Head_KernHoodCape", over + [mt], 0.172, 0.009, r0=0.074, z=1.610, slope=47, mass=0.6, stiff=30, bend=12.0, slack=0.0)
    F.modify(hc, "SMOOTH", factor=0.5, iterations=14)
    F.clear(hc, [mt], 0.007, 3)
    for o in (shirt, ssk):
        finish(o, 0.0025, "linen", folds(0.003, 16))
    finish(jerk, 0.0045, "jerkin", folds(0.002, 9))
    finish(jsk, 0.005, "jerkin", folds(0.002, 9))
    finish(hs, 0.003, "hose", folds(0.006, 9), sub=2)
    finish(br, 0.004, "leather", None)
    e, n, _ = ember([jerk])
    if not DRAFT:  # laced front, belt line to chest
        cr = []
        t = F.tree(jerk)
        for k in range(9):
            z = bz + 0.05 + k * 0.026
            q = [t.ray_cast(Vector((x, -0.6, z + dz)), Vector((0, 1, 0)))[0] for x, dz in
                 ((-0.016, 0), (0.016, 0.013), (0.016, 0), (-0.016, 0.013))]
            if all(q):
                f = Vector((0, -0.003, 0))
                m1, m2 = (q[0] + q[1]) / 2 + f * 1.6, (q[2] + q[3]) / 2 + f * 2.2
                cr += [([q[0] + f, m1, q[1] + f], 0.0022), ([q[2] + f, m2, q[3] + f], 0.0022)]
        F.tubes("Chest_Lacing", cr, M["cord"], 6)
    fr = fringe("Shoulders_Fringe", mt, 0.06, "woollock", zmax=Z(1.47))
    F.finalize(mt, 0.006, 0 if DRAFT else 1, None, M["wool"])
    under = F.tree(hc)
    finish(hd, 0.005, "jerkin", folds(0.002, 12))
    finish(hc, 0.005, "jerkin", folds(0.002, 12))
    if not DRAFT:
        shag("Shoulders_Shag", mt, 15000, 0.024, "woollock", keep=lambda q: under.find_nearest(q, 0.022)[0] is None)
    bw = F.bow(M)
    F.place(bw, 0.0, h["Left"][0], d, edge=(0.12, -1, -0.22))
    belt([jerk, jsk], bz, height=0.05)
    drop([o for o in HAIR if o.name in ("Head_HairCards", "Head_HairTie")])
    return bt, fr


def ogham_robe():
    hs, bt = hose(), boots(0.165, "Feet_Brogues")
    robe = trunk("Chest_OghamRobe", 0.985, 0.80, 0.022, 1.56, relax=50)
    P, uv = F.co(robe), None
    for s in F.SIDES:  # open the sleeves toward the cuff
        a, b, c = (B[s + n].head_local for n in ("UpperArm", "LowerArm", "Hand"))
        L1, L2 = (b - a).length, (c - b).length
        for i, q in enumerate(P):
            q = Vector(q)
            if abs(q.x) < abs(a.x) + 0.05 or q.x * F.SIDES[s] < 0:
                continue
            best = None
            for o, e, l0, L in ((a, b, 0, L1), (b, c, L1, L2)):
                k = max(0, min(1, (q - o).dot(e - o) / (e - o).length_squared))
                m = o.lerp(e, k)
                if best is None or (q - m).length < best[0]:
                    best = ((q - m).length, m, l0 + k * L)
            t = max(0, (best[2] - 0.10) / (L1 + L2 * 0.6 - 0.10))
            P[i] = q + (q - best[1]).normalized() * 0.042 * t ** 1.3
    F.set_co(robe, P)
    wr = gloves(0.66, "Hands_Wraps", "wrap", fingers=False, thick=0.0025)
    bind_wraps(wr)
    aw = F.surf("Feet_AnkleWraps", LEGS, [((0, 0, H(0.30)), (0, 0, 1), g.ALL), ((0, 0, H(0.10)), (0, 0, -1), g.ALL)], 0.012, 6, 3)
    cowl = hood("Head_OghamCowl", 0.030, face=(0.070, 1.612, 1.800), radius=0.115, relax=40, peak=(0.045, 0.055))
    d = Vector((-0.10, -0.06, 0.99)).normalized()
    gp = 1.07
    p = Vector((-0.34, -0.31, gp * d.z))
    h = pose({**STAND, "Head": (-0.03, -0.09, 1), "LeftUpperArm": (0.34, 0.02, -1), "LeftLowerArm": (0.10, -0.42, -1),
              "LeftHand": (0.02, -0.25, -1)},
             {"Right": (0.0172, p, d, (-0.5, 0.75, -0.5), 0.004, 14)}, {"Left": (0.5, 0.3)})
    bz = Z(BELT)
    tuck_hose(hs, bt)
    cinch([robe], bz, [BODY], 0.012)
    settle(robe, [BODY], 0.008, bz, cuffs=False, frames=55, mass=0.35, stiff=12, bend=0.4, slack=0.05)
    rsk = hang("Chest_RobeSkirt", [BODY, hs], bz + 0.016, Z(0.156), 0.016, 0.055, "robe", bz, frames=60, mass=0.35, stiff=12, bend=0.4,
               slack=0.02, folds=0.022, nf=12, rows=70, n=260, seed=7)
    cinch([rsk], bz + 0.012, [robe], 0.003, 0.075)
    pan = tabard("Chest_OverPanel", [robe, rsk], 0.10 * SX, Z(0.215), 0, bz, front_only=True, z_top=1.47, cols=18, gap=0.008)
    raw(cowl, [BODY])
    over = [BODY, robe]
    F.clear(cowl, over, 0.012, 5)
    F.drape(cowl, over, lambda q, i: 1.0 if q.z > Z(1.70) else 0.0, frames=45, mass=0.35, stiff=10, bend=0.5, slack=0.05, thick=0.008)
    F.clear(cowl, over + [pan], 0.010, 5)
    final(cowl, [BODY])
    cc = shoulder_cape("Head_OghamCowlCape", over + [pan], 0.185, 0.008, mass=0.35, stiff=12, bend=0.5, slack=0.0, back=0.05)
    F.ragged(rsk, 0.03, zmax=Z(0.3), scale=26, seed=4)
    finish(robe, 0.004, "robe", folds(0.004, 12))
    finish(rsk, 0.004, "robe", folds(0.004, 8))
    finish(hs, 0.003, "hose", folds(0.006, 9), sub=2)
    bind_wraps(aw, 0.030, 0.0055)
    finish(aw, 0.003, "wrap", None, sub=0)
    F.finalize(pan, 0.003, 0 if DRAFT else 1, None, M["panel"])
    finish(cowl, 0.005, "panel", folds(0.003, 11))
    finish(cc, 0.005, "panel", folds(0.003, 11))
    e, n, _ = ember([robe, pan], lift=0.005)
    if not DRAFT:
        lay = pan.data.uv_layers.active.data
        U = np.array([l.uv[:] for l in lay])
        u0, u1, v0, v1 = U[:, 0].min(), U[:, 0].max(), U[:, 1].min(), U[:, 1].max()
        st, rng, v = [], random.Random(3), v0 + 0.03
        while v < v1 - 0.03:  # ogham: groups of one to five strokes against a stem line, up both edges
            k = rng.randint(1, 5)
            for i in range(k):
                for sg, ue in ((1, u0), (-1, u1)):
                    a = F.uv_sample(pan, [(ue + sg * x, v + 0.0115 * i + 0.007 * (x / 0.03 if k % 2 else 0)) for x in (0.012, 0.024, 0.038)])
                    if all(a):
                        st.append(([q + n_ * 0.0025 for q, n_, _ in a], 0.0026))
            v += 0.0115 * k + 0.022
        for sg, ue in ((1, u0), (-1, u1)):
            a = [x for x in F.uv_sample(pan, [(ue + sg * 0.012, q) for q in np.arange(v0 + 0.01, v1 - 0.01, 0.01)]) if x]
            st.append(([q + n_ * 0.002 for q, n_, _ in a], 0.0022))
        F.tubes("Chest_OghamStitch", st, M["thread"], 5)
    # rope belt, three turns and a knot
    t = [robe, rsk, pan]
    for k in range(3):
        z = bz + 0.02 * (1 - k)
        r = F.hull_smooth(F.outline(t, z, 150, band=0.008), 9) + 0.011
        a = np.arange(151) * 2 * math.pi / 150
        for tw in range(2):
            pts = [(r[i % 150] * math.cos(a[i]) + 0.004 * math.cos(i * 0.9 + tw * math.pi) * math.cos(a[i]),
                    r[i % 150] * math.sin(a[i]) + 0.004 * math.cos(i * 0.9 + tw * math.pi) * math.sin(a[i]),
                    z + 0.004 * math.sin(i * 0.9 + tw * math.pi) + 0.003 * math.sin(a[i] * 2 + k)) for i in range(151)]
            F.tubes("Belt_Rope", [(pts, 0.0062)], M["cord"], 7)
    r = F.outline(t, bz, 360)
    i = 283
    c = Vector((r[i] * math.cos(math.radians(i)), r[i] * math.sin(math.radians(i)), bz))
    o = Vector((c.x, c.y, 0)).normalized()
    for k in range(2):
        pts = [c + o * (0.022 + 0.006 * math.sin(s * 3 + k)) + Vector((0.012 * k + 0.02 * s * (k - 0.3), 0, 0.01 - (0.30 - 0.05 * k) * s)) for s in np.linspace(0, 1, 16)]
        F.tubes("Belt_RopeEnd", [(pts, [0.0075] * 14 + [0.011, 0.007])], M["cord"], 8)
    kn = [c + o * 0.022 + Vector((0.014 * math.cos(s) , -0.006 * math.sin(2 * s), 0.016 * math.sin(s))) for s in np.linspace(0, 6.4, 20)]
    F.tubes("Belt_Knot", [(kn, 0.0085)], M["cord"], 8)
    st = F.staff(M)
    F.place(st, gp, h["Right"][0], d, face=CAM, edge=(-1, 0, 0))
    drop([o for o in HAIR if o.name in ("Head_HairCards", "Head_HairTie")])
    return bt, wr


def brigandine():
    r = plate_base(aketon_only=True)
    drop(r["shin"])
    r["shin"] = shin("Legs_ShinPanel", 0.44, 0.15, "leather", 0.020, 0.045)
    coat = trunk("Chest_Brigandine", 0.985, 0.05, 0.030, 1.56, relax=120)
    gl = gloves(0.78, "Hands_Mitts")
    cf = hood("Head_PaddedCoif", 0.010, face=(0.062, 1.606, 1.77), radius=0.135, relax=30, helm=True)
    kh = head_piece("Head_KettleHat", (lambda h: (1 - h ** 2.6) ** 0.6, 0.040), lambda a: 1.792 - 0.022 * (0.5 + 0.5 * math.sin(a)),
                    gap=0.020, brim=(0.070, 0.022), ridge=0.0035)
    d = Vector((-0.16, -0.50, -0.85)).normalized()
    p = Vector((-0.33, -0.10, 0.875))
    h = pose({**STAND, "Neck": (0, -0.12, 1), "Head": (-0.05, 0.13, 1), "LeftUpperArm": (0.36, 0.05, -1), "LeftLowerArm": (0.20, -0.36, -1),
              "LeftHand": (0.05, -0.2, -1)},
             {"Right": (0.0168, p, d, (-0.35, 1.0, -0.1), 0.006, 40)}, {"Left": (0.7, 0.35)})
    bz = plate_layers(r, folds=0.003)
    cinch([coat], bz, [r["aketon"]], 0.016, 0.05)
    settle(coat, [BODY, r["aketon"]], 0.013, bz, cuffs=False, frames=30, mass=0.9, stiff=50, bend=20.0, slack=0.0, slacken=5)
    csk = hang("Chest_BrigandineSkirt", [BODY, r["hose"], r["ask"]], bz + 0.016, Z(0.70), 0.016, 0.16, "brig", bz, mass=0.9, stiff=50,
               bend=30.0, slack=0.0, folds=0.002, nf=5, splits=(1.5 * math.pi, 0.5 * math.pi, 0.0, math.pi), split_z=Z(0.93), seed=6)
    cinch([csk], bz + 0.012, [coat], 0.003, 0.075)
    raw(cf, [BODY])
    F.clear(cf, [BODY, r["aketon"], coat], 0.004, 5)
    final(cf, [BODY])
    finish_plate(r)
    row = 0.052
    step = lambda u, v, q: 0.0026 * (((v / row) % 1.0) ** 0.8 - 0.4) + 0.0012 * F.fbm(q, 40)  # noqa: E731
    finish(coat, 0.005, "brig", step, sub=2)
    finish(csk, 0.005, "brig", step, sub=2)
    if not DRAFT:  # rivets in threes along every plate row
        for ob in (coat, csk):
            U = np.array([l.uv[:] for l in ob.data.uv_layers.active.data])
            pts = [(u + du, v + 0.80 * row) for v in np.arange(math.floor(U[:, 1].min() / row) * row, U[:, 1].max(), row)
                   for u in np.arange(U[:, 0].min(), U[:, 0].max(), 0.062) for du in (0, 0.013, 0.026)]
            hits = [x for x in F.uv_sample(ob, pts) if x]
            F.studs(ob.name + "_Rivets", [(q + n * 0.0002, n) for q, n, _ in hits], 0.0052, M["rivet"], 0.6, 8)
    finish(cf, 0.005, "felt", quilt(0.022, 0.003))
    # straps and buckles down the front
    t = F.tree(coat)
    for k in range(4):
        z = bz + 0.075 + k * 0.085
        row_ = [t.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0))) for x in np.linspace(-0.06, 0.05, 10)]
        if not all(q[0] for q in row_):
            continue
        G = np.array([[tuple(q[0] + Vector((0, -0.004, dz))) for q in row_] for dz in (0.011, 0, -0.011)])
        s = F.grid("Chest_Strap", G)
        if s.data.polygons[0].normal.y > 0:
            s.data.flip_normals()
        F.modify(s, "SOLIDIFY", thickness=0.0035, offset=1.0)
        F.store_rest(s)
        set_mat(s, "leather")
        c = Vector(row_[6][0]) + Vector((0, -0.010, 0))
        fr = [c + Vector((sx * 0.012, 0, sz * 0.016)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
        F.tubes("Chest_Buckle", [(fr, 0.0028)], M["iron"], 6)
    # chin strap
    t = F.tree([BODY, cf])
    hc, ax = F.joint("Head", DZ), []
    for a in np.linspace(-1.9, 1.9, 25):
        dr = Vector((math.sin(a), -0.35 * math.cos(a), -math.cos(a))).normalized()
        o = hc + Vector((0, -0.055, 0.035))
        q = t.ray_cast(o + dr * 0.3, -dr)[0]
        if q:
            ax.append(q + dr * 0.003)
    F.tubes("Head_ChinStrap", [([q + Vector((0, dy, 0)) for q in ax], 0.0035) for dy in (-0.004, 0.003)], M["leather"], 6)
    sts = shin_straps(r)
    axe = F.hand_axe(M, bearded=False)
    F.place(axe, 0.18, h["Right"][0], d, face=CAM, edge=(0.4, -1, 0.3))
    belt([coat, csk], bz)
    e, n, _ = ember([coat], lift=0.006)
    drop(HAIR)
    return sts, gl, kh


def waxed_coat():
    hs, bt = hose(), boots(0.16, "Feet_WaxedShoes")
    aw = F.surf("Legs_ShinWraps", LEGS, [((0, 0, H(0.40)), (0, 0, 1), g.ALL), ((0, 0, H(0.10)), (0, 0, -1), g.ALL)], 0.010, 6, 3)
    coat = trunk("Chest_WaxedCoat", 0.985, 0.90, 0.024, 1.60, relax=40, lean=0.1)
    gl = gloves(0.82, "Hands_WaxedGloves", "waxed", thick=0.002)
    cu = F.surf("Hands_CuffWraps", {"LeftLowerArm", "RightLowerArm"}, g.arm_cut(0.74, keep_outer=True) + g.arm_cut(0.945), 0.017, 10, 3)
    hd = hood("Head_HoodedMantle", 0.027, face=(0.069, 1.606, 1.797), radius=0.115, relax=40, peak=(0.03, 0.045))
    dr = Vector((-0.10, -1.0, 0.30)).normalized()
    dl = Vector((0.05, -1.0, 0.42)).normalized()
    pr, pl = Vector((-0.27, -0.28, 1.06)), Vector((0.19, -0.46, 1.13))
    h = pose(CROUCH, {"Right": (0.0145, pr, dr, (-0.7, 0.75, -0.5), 0.005, 22), "Left": (0.0145, pl, dl, (0.8, 0.5, -0.5), 0.005, 22)})
    bz = Z(BELT)
    tuck_hose(hs, bt)
    cinch([coat], bz, [BODY], 0.012)
    settle(coat, [BODY], 0.008, bz, mass=0.6, stiff=30, bend=3.5, slack=0.045, frames=45)
    csk = hang("Chest_CoatSkirt", [BODY, hs], bz + 0.016, Z(0.742) - 0.0, 0.014, 0.26, "waxed", bz, mass=0.6, stiff=30, bend=5.0, slack=0.0,
               folds=0.008, nf=6, splits=(1.5 * math.pi, 0.5 * math.pi), split_z=Z(0.82), seed=9)
    cinch([csk], bz + 0.012, [coat], 0.003, 0.075)
    raw(cu, [BODY])
    tuck(coat, 0.40, 1.0, 0.006)
    F.clear(cu, [BODY, coat], 0.005, 5)
    final(cu, [BODY, coat])
    # the Hooded Mantle: a short shoulder cape of the same waxed hide with its hood up
    c = F.joint("Neck", DZ)
    cp = F.cape("Shoulders_Capelet", (0.0, c.y + 0.012, Z(1.585)), 0.085, 0.20, math.radians(24), n=200, rows=26,
                arc=(1.5 * math.pi + 0.16, 3.5 * math.pi - 0.16), folds=0.004, nf=7)
    F.outward(cp)
    F.clear(cp, [BODY, coat], 0.010, 3)
    F.drape(cp, [BODY, coat], lambda q, i: 1.0 if i < 200 or (i % 200 in (0, 1, 198, 199) and i // 200 < 9) else 0.0, frames=70, mass=0.6,
            stiff=25, bend=3.0, slack=0.0, thick=0.006)
    F.clear(cp, [BODY, coat], 0.007, 5)
    F.store_rest(cp)
    final(cp, [BODY, coat])
    over = [BODY, coat, cp]
    raw(hd, [BODY])
    F.clear(hd, over, 0.010, 5)
    F.drape(hd, over, lambda q, i: 1.0 if q.z > Z(1.66) else 0.0, frames=40, mass=0.5, stiff=16, bend=1.0, slack=0.03, thick=0.007)
    F.clear(hd, over, 0.009, 5)
    final(hd, [BODY])
    finish(coat, 0.004, "waxed", folds(0.004, 11))
    finish(csk, 0.0045, "waxed", folds(0.004, 7))
    finish(hs, 0.003, "hose", folds(0.006, 9), sub=2)
    for o, pi in ((aw, 0.038), (cu, 0.030)):
        bind_wraps(o, pi, 0.0065)
        finish(o, 0.003, "wrap", None, sub=0)
    F.finalize(cp, 0.004, 0 if DRAFT else 1, None if DRAFT else folds(0.002, 10), M["waxed"])
    finish(hd, 0.005, "waxed", folds(0.002, 12))
    ember([coat])
    ks = []
    for s, d, nm in (("Right", dr, "MainHand_KernSkean"), ("Left", dl, "OffHand_KernSkean")):
        k = F.skean(M, nm)
        F.place(k, 0.055, h[s][0], d, face=CAM, edge=(0, -0.2, -1))
        ks.append(k)
    belt([coat, csk], bz, height=0.055)
    b2 = belt([coat, csk], bz - 0.05, height=0.035, tail=False, name="Belt_Sheaths", tilt=0.018, bx=-0.05)
    drop([o for o in HAIR if o.name in ("Head_HairCards", "Head_HairTie")])
    return bt, gl, ks, b2


TURN = math.radians(15)  # the hero is turned this far toward the camera on his heel
a = F.CAM_YAW - TURN
CAM = Vector((-math.sin(a) * math.cos(F.CAM_PITCH), -math.cos(a) * math.cos(F.CAM_PITCH), math.sin(F.CAM_PITCH)))

if __name__ == "__main__":
    {"ring_hauberk": ring_hauberk, "ember_lit": ember_lit, "kern_jerkin": kern_jerkin, "ogham_robe": ogham_robe,
     "brigandine": brigandine, "waxed_coat": waxed_coat}[FIG]()
    soles()
    exposed()
    mask_feet(Z(0.10))
    for o in [o for o in bpy.data.objects if o.type != "MESH"]:
        if o.type == "EMPTY":
            bpy.data.objects.remove(o)
    REPORT["triangles"] = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    REPORT["top_m"] = round(max(F.co(o)[:, 2].max() for o in bpy.data.objects if o.type == "MESH"), 3)
    F.write_json(os.path.join(WORK, "fig_%s.json" % FIG), REPORT)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK, "fig_%s.blend" % FIG))
    note("saved, %d triangles" % REPORT["triangles"])
