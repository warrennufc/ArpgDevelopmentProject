"""Fit each hand to the weapon it holds: seat the handle in the palm and close the fingers around it.

    python tools/animation/grip.py --blend hero.blend --weapons emberfall_weapons.glb \
        --fit MainHand_BeardedAxe,OffHand_Skean,... --out hero_grips.blend [--glb hero_with_grips.glb]

For each weapon (rigid on a hand bone, as Art exports them):
1. Find the handle near the palm: the weapon's vertices within 8 cm of the knuckles,
   their main axis (PCA) and radius. A round shape (the focus orb) is held as a sphere.
2. Turn the handle so it lies across the palm, then move it so it sits just inside
   the closed fingers.
3. Curl each finger joint (flexion is the bone's local X) until that segment's tip
   touches the handle surface; the thumb wraps from the other side.
Writes one action per weapon, "grip_<weapon>", holding only that hand's finger
bones, for Godot to layer over every clip (a finger-bone filter), and moves the
weapon objects to their fitted place.
"""
import os
import argparse
import math
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

FINGERS = {"Index": ("Proximal", "Intermediate", "Distal"), "Middle": ("Proximal", "Intermediate", "Distal"),
           "Ring": ("Proximal", "Intermediate", "Distal"), "Little": ("Proximal", "Intermediate", "Distal"),
           "Thumb": ("Metacarpal", "Proximal", "Distal")}
SKIN = 0.0095  # finger half-thickness: bone line to skin
PALM = 0.016  # knuckle line to palm skin
CURL = (0.75, 1.0, 0.6)  # proximal : intermediate : distal share of one finger curl
DEBUG = "--debug" in sys.argv or bool(os.environ.get("GRIP_DEBUG"))


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--blend", required=True)
    p.add_argument("--weapons", required=True)
    p.add_argument("--fit", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--glb")
    p.add_argument("--debug", action="store_true")
    return p.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])


def pca(points):
    n = len(points)
    c = sum(points, Vector()) / n
    cov = [[0.0] * 3 for _ in range(3)]
    for p in points:
        d = p - c
        for i in range(3):
            for j in range(3):
                cov[i][j] += d[i] * d[j] / n
    # power iteration for the largest eigenvector, then the eigenvalue spread
    v = Vector((1, 0.3, 0.2)).normalized()
    for _ in range(60):
        w = Vector([sum(cov[i][j] * v[j] for j in range(3)) for i in range(3)])
        if w.length < 1e-12:
            break
        v = w.normalized()
    lam1 = Vector([sum(cov[i][j] * v[j] for j in range(3)) for i in range(3)]).length
    trace = cov[0][0] + cov[1][1] + cov[2][2]
    return c, v, lam1, trace


def dist_to_shape(p, shape):
    if shape[0] == "sphere":
        return (p - shape[1]).length - shape[2]
    _, c, d, r = shape
    v = p - c
    return (v - d * v.dot(d)).length - r


def attach(rig, path, names):
    for o in list(bpy.data.objects):  # a body exported with its kit may already carry the weapon
        if o.name.split(".")[0] in names and o.type == "MESH":
            bpy.data.objects.remove(o)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    out = {}
    for o in new:
        if o.type == "MESH" and o.parent_bone and o.name.split(".")[0] in names:
            mw, bone = o.matrix_world.copy(), o.parent_bone
            o.parent, o.parent_type, o.parent_bone = rig, "BONE", bone
            bpy.context.view_layer.update()
            o.matrix_world = mw
            o.name = o.name.split(".")[0]
            out[o.name] = o
    for o in new:
        if o.name not in out:
            bpy.data.objects.remove(o)
    return out


PRESS = 0.002  # how far soft finger flesh may press into a handle
_SKIN_POINTS = {}


def finger_skin(rig):
    """Skin points of every finger bone in that bone's own rest frame, read from the body
    mesh ({bone: [Vector]}). The bones run along the back of the fingers, not their middle,
    so contact with a handle has to be judged on the real skin, not on the bone line."""
    key = rig.name
    if key in _SKIN_POINTS:
        return _SKIN_POINTS[key]
    out = {}
    names = {s + f + seg for s in ("Left", "Right") for f, segs in FINGERS.items() for seg in segs}
    to_rig = rig.matrix_world.inverted()
    for obj in rig.children_recursive:
        if obj.type != "MESH" or not any(n in obj.vertex_groups for n in names):
            continue
        idx = {g.index: g.name for g in obj.vertex_groups if g.name in names}
        m = to_rig @ obj.matrix_world
        for v in obj.data.vertices:
            for g in v.groups:
                if g.group in idx and g.weight > 0.5:
                    out.setdefault(idx[g.group], []).append(m @ v.co)
    for n, pts in out.items():
        inv = rig.data.bones[n].matrix_local.inverted()
        step = max(1, len(pts) // 48)
        out[n] = [inv @ p for p in pts[::step]]
    _SKIN_POINTS[key] = out
    return out


def close_hand(rig, side, shape):
    """Curl one hand's fingers and thumb onto shape ("cyl" or "sphere", world space)
    from wherever the hand is now. Returns {finger bone: quaternion}."""
    vl = bpy.context.view_layer
    pb = rig.pose.bones
    rw = rig.matrix_world

    skin = finger_skin(rig)

    def clearance(b):  # closest approach of the finger segment's skin to the handle surface
        pts = skin.get(b.name)
        if pts:
            m = rw @ b.matrix
            return min(dist_to_shape(m @ p, shape) for p in pts) + PRESS
        h, t = rw @ b.head, rw @ b.tail  # no skinned hand (gloves only): bone line and a fixed thickness
        return min(dist_to_shape(h.lerp(t, s / 4), shape) for s in range(1, 5)) - SKIN

    grip = {}

    floor = {}  # per bone: how deep its skin already sits in the handle with the hand open

    def pose(bones, rots):
        for b, (axis, rad) in zip(bones, rots):
            b.rotation_quaternion = Matrix.Rotation(rad, 4, axis).to_quaternion()
        vl.update()
        return min(clearance(b) - floor.get(b.name, 0.0) for b in bones)

    def open_floor(bones):
        # skin by the knuckle can rest on the handle before the finger moves at all; closing
        # stops when a segment presses deeper than that, not at the first touch
        floor.update({b.name: 0.0 for b in bones})
        pose(bones, [("X", 0.0)] * len(bones))
        floor.update({b.name: min(0.0, clearance(b)) - 0.001 for b in bones})

    # fingers: one curl value drives all three joints in a natural ratio; close until
    # any segment touches, then let each later joint close on its own until it does too
    def close_finger(finger, press=0.0):
        bones = [pb[side + finger + s] for s in FINGERS[finger] if side + finger + s in pb]
        open_floor(bones)
        for b in bones:
            floor[b.name] -= press
        ok = 0.0
        for step in range(0, 101):
            t = math.radians(step * 1.2)
            if pose(bones, [("X", t * w) for w in CURL]) < 0:
                break
            ok = t
        angles = [ok * w for w in CURL]
        pose(bones, [("X", a) for a in angles])
        for j in range(1, len(bones)):
            while angles[j] < math.radians(115):
                angles[j] += math.radians(2)
                if pose(bones, [("X", a) for a in angles]) < 0:
                    angles[j] -= math.radians(2)
                    break
        pose(bones, [("X", a) for a in angles])
        return bones, angles

    done = {f: close_finger(f) for f in ("Index", "Middle", "Ring", "Little")}
    # A handle lying obliquely across the palm rests on the base of one finger, which then
    # cannot move without pressing in and would be left sticking out straight. A finger much
    # more open than the rest closes again with its flesh allowed to give a little more.
    most = max(sum(a) for _, a in done.values())
    for finger, (_, angles) in list(done.items()):
        if sum(angles) < 0.6 * most:
            for press in (0.003, 0.006):
                done[finger] = close_finger(finger, press)
                if sum(done[finger][1]) >= 0.6 * most:
                    break
            else:  # the handle runs through the finger's base: wrap it like its neighbours
                lead = max(done.values(), key=lambda d: sum(d[1]))[1]
                done[finger] = (done[finger][0], [a * 0.9 for a in lead])
    for finger, (bones, angles) in done.items():
        pose(bones, [("X", a) for a in angles])
        for b in bones:
            grip[b.name] = b.rotation_quaternion.copy()
        if DEBUG:
            print(f"   {finger}: " + " ".join(f"{math.degrees(a):.0f}" for a in angles), f"gap {min(clearance(b) for b in bones) * 100:.1f} cm")

    # thumb: try each way of swinging the metacarpal across the palm and flexing the
    # rest, keep the one whose tip ends nearest the handle without going through it
    tb = [pb[side + "Thumb" + s] for s in FINGERS["Thumb"] if side + "Thumb" + s in pb]
    best = None
    open_floor(tb)
    for ax0 in ("X", "Z"):
        for s0 in (1, -1):
            for a0 in (0, 15, 30, 45):
                for ax1 in ("X", "Z"):
                    for s1 in (1, -1):
                        ok = None
                        for step in range(0, 46):
                            t = math.radians(step * 2) * s1
                            rots = [(ax0, math.radians(a0) * s0), (ax1, t), (ax1, t * 0.8)]
                            if pose(tb, rots) < 0:
                                break
                            ok = rots
                        if ok is None:
                            continue
                        pose(tb, ok)
                        tip_gap = clearance(tb[-1])
                        if best is None or tip_gap < best[0]:
                            best = (tip_gap, ok)
    if best:
        pose(tb, best[1])
    else:
        pose(tb, [("X", 0)] * len(tb))
    for b in tb:
        grip[b.name] = b.rotation_quaternion.copy()
    if DEBUG and best:
        print("   Thumb:", [(a, round(math.degrees(r))) for a, r in best[1]], f"tip gap {best[0] * 100:.1f} cm")
    return grip


def fit(rig, weapon, side):
    vl = bpy.context.view_layer
    pb = rig.pose.bones
    for b in pb:
        if b.name.startswith(side) and any(f in b.name for f in FINGERS):
            b.rotation_mode = "QUATERNION"
            b.rotation_quaternion = Quaternion()
    vl.update()
    rw = rig.matrix_world
    knuck = sum((rw @ pb[side + f + "Proximal"].head for f in ("Index", "Middle", "Ring", "Little")), Vector()) / 4
    hand_dir = (knuck - rw @ pb[side + "Hand"].head).normalized()
    palm_n = (rw.to_3x3() @ pb[side + "MiddleProximal"].matrix.to_3x3() @ Vector((0, 0, 1))).normalized()
    across = (rw @ pb[side + "IndexProximal"].head - rw @ pb[side + "LittleProximal"].head).normalized()
    mw = weapon.matrix_world
    verts = [mw @ v.co for v in weapon.data.vertices]
    # the part of the weapon the hand was posed round: the 4 cm nearest the knuckles
    near = [p for p in verts if (p - knuck).length < 0.04] or sorted(verts, key=lambda p: (p - knuck).length)[:60]
    c, d, lam1, trace = pca(near)
    lo = Vector([min(p[i] for p in verts) for i in range(3)])
    hi = Vector([max(p[i] for p in verts) for i in range(3)])
    ext = sorted(hi - lo)
    if ext[2] < 1.6 * ext[0]:  # the whole thing is round (the focus orb): cup it as a ball
        c = (lo + hi) / 2
        r = sum(ext) / 6 * 0.9
        target = knuck - hand_dir * 0.01 + palm_n * (r + PALM)
        weapon.matrix_world = Matrix.Translation(target - c) @ weapon.matrix_world
        shape = ("sphere", target, r)
        kind = f"ball r={r * 100:.1f} cm"
    elif lam1 < 0.45 * trace:  # no dominant axis near the palm: a knob
        r = sum((p - c).length for p in near) / len(near)
        target = knuck - hand_dir * 0.02 + palm_n * (r + PALM)
        weapon.matrix_world = Matrix.Translation(target - c) @ weapon.matrix_world
        shape = ("sphere", target, r)
        kind = "sphere"
    else:
        dists = sorted((((p - c) - d * (p - c).dot(d)).length for p in near))
        r = min(0.02, max(0.006, dists[len(dists) // 2]))
        # a power grip: the handle runs along the knuckle line, tipped a little toward
        # the wrist on the little-finger side, and lies in the palm just under the knuckles
        d_new = (across + hand_dir * 0.25).normalized()
        if d_new.dot(d) < 0:
            d_new = -d_new
        rot = d.rotation_difference(d_new).to_matrix().to_4x4()
        g = knuck - hand_dir * 0.012 + palm_n * (r + PALM)
        weapon.matrix_world = Matrix.Translation(g) @ rot @ Matrix.Translation(-c) @ weapon.matrix_world
        shape = ("cyl", g, d_new, r)
        kind = f"handle r={r * 100:.1f} cm"
    vl.update()
    grip = close_hand(rig, side, shape)
    if DEBUG:
        print("   palm_n", tuple(round(x, 2) for x in palm_n), "hand_dir", tuple(round(x, 2) for x in hand_dir),
              "across", tuple(round(x, 2) for x in across), "axis", tuple(round(x, 2) for x in (shape[2] if shape[0] == "cyl" else Vector())),
              "pca", round(lam1 / trace, 2), "near", len(near))
    return grip, kind


def main():
    a = args()
    bpy.ops.wm.open_mainfile(filepath=a.blend)
    rig = bpy.data.objects["mocap_rig"]
    rig.animation_data.action = None
    for b in rig.pose.bones:
        b.matrix_basis = Matrix.Identity(4)
    rig.data.pose_position = "POSE"
    names = a.fit.split(",")
    weapons = attach(rig, a.weapons, names)
    for name in names:
        w = weapons[name]
        side = "Right" if w.parent_bone.startswith("Right") else "Left"
        if not w.parent_bone.endswith("Hand"):
            print(f"{name}: rides on {w.parent_bone}, not a hand; the {side} hand gets a strap fist")
        grip, kind = fit(rig, w, side) if w.parent_bone.endswith("Hand") else (strap_fist(rig, side), "strap")
        act = bpy.data.actions.new("grip_" + name)
        act.use_fake_user = True
        rig.animation_data.action = act
        for bn, q in grip.items():
            rig.pose.bones[bn].rotation_quaternion = q
            rig.pose.bones[bn].keyframe_insert("rotation_quaternion", frame=0, group=bn)
        rig.animation_data.action = None
        for b in rig.pose.bones:
            b.matrix_basis = Matrix.Identity(4)
        print(f"{name}: {side} hand, {kind}, {len(grip)} finger bones")
    bpy.ops.wm.save_as_mainfile(filepath=a.out)
    if a.glb:
        # the whole hero for Godot: body, hair, rags, fitted weapons, every clip and grip
        bpy.ops.object.select_all(action="DESELECT")
        rig.select_set(True)
        for o in rig.children_recursive:
            o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=a.glb, export_format="GLB", use_selection=True,
                                  export_animation_mode="ACTIONS", export_force_sampling=True)


def strap_fist(rig, side):
    """A loose fist round a 1.2 cm strap, for a targe worn on the forearm."""
    out = {}
    for finger, segs in FINGERS.items():
        for k, seg in enumerate(segs):
            name = side + finger + seg
            if name in rig.pose.bones:
                ang = (0.15 if finger == "Thumb" else (1.25, 1.35, 0.9)[k])
                out[name] = Matrix.Rotation(ang, 4, "X").to_quaternion()
    return out


if __name__ == "__main__":
    main()
