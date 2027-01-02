"""Closes both fists of a mob's body round its oar and writes the fingers into oar_grip.json.

    python tools/animation/fit_oar_fist.py sluagh.glb

Run it again after a change to the "lean" in oar_grip.json, to the shaft or to the body's hands.
"""
import json
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip  # noqa: E402
import key_oar  # noqa: E402
import oar_hold  # noqa: E402
import retarget as rt  # noqa: E402

FINGERS = ("Index", "Middle", "Ring", "Little")
JOINTS = ("Proximal", "Intermediate", "Distal")
MOST = (85, 110, 75)  # degrees each joint of a finger bends
FLESH = (0.011, 0.008, 0.006)  # metres from a finger bone's middle line to its skin, pressed on wood
PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "oar_grip.json")


def wrap_finger(rest, side, finger, hold):
    """The bends in degrees of a finger's three joints that lay its bones round the shaft.

    grip.py closes a finger until its skin first touches. On an oblique shaft that leaves a finger whose base
    rests on the wood standing open, so here every bone is drawn to the shaft as close as its flesh allows.
    """
    bones = [rest[side + finger + j] for j in JOINTS]
    frames = [np.array(b.matrix_local, float) for b in bones]
    lengths = [b.length for b in bones]
    along = np.linspace(0.0, 1.0, 5)

    def places(angles):
        """Distances of points on the three bones from the shaft's middle line, (choices, bones, points)."""
        turn = np.tile(frames[0][:3, :3], (len(angles), 1, 1))
        at = np.tile(frames[0][:3, 3], (len(angles), 1))
        out = []
        for j in range(3):
            if j:
                local = np.linalg.inv(frames[j - 1]) @ frames[j]
                at = at + turn @ local[:3, 3]
                turn = turn @ local[:3, :3]
            a = np.radians(angles[:, j])
            bend = np.zeros((len(a), 3, 3))
            bend[:, 0, 0] = 1
            bend[:, 1, 1] = bend[:, 2, 2] = np.cos(a)
            bend[:, 2, 1] = np.sin(a)
            bend[:, 1, 2] = -np.sin(a)
            turn = turn @ bend
            points = at[:, None] + turn[:, None, :, 1] * (along[None, :, None] * lengths[j]) - hold.centre
            off = points - hold.shaft * (points @ hold.shaft)[..., None]
            out.append(np.linalg.norm(off, axis=-1))
        return np.stack(out, 1)

    def price(angles):
        off = (places(angles) - oar_hold.RADIUS - np.array(FLESH)[None, :, None]) * 1000
        inside, outside = np.minimum(off, 0), np.maximum(off, 0)
        return ((3 * inside) ** 2).sum((1, 2)) + (outside[:, 1:] ** 2).sum((1, 2)) + 0.002 * (
            (angles[:, 2] - 0.6 * angles[:, 1]) ** 2 + (angles[:, 0] - 0.7 * angles[:, 1]) ** 2)

    best, width = np.array([45.0, 55.0, 38.0]), np.array([45.0, 55.0, 38.0])
    while width.max() > 0.5:
        steps = np.linspace(-1, 1, 11)
        grid = best + np.stack(np.meshgrid(steps, steps, steps, indexing="ij"), -1).reshape(-1, 3) * width
        grid = np.clip(grid, 0, MOST)
        best = grid[np.argmin(price(grid))]
        width = width / 2.5
    return best, places(best[None])[0]


def cross_thumb(rest, fingers, hold):
    """The left thumb's closing in a mirror, turned on until the right thumb lies on its own shaft."""
    names = ["RightThumb" + j for j in ("Metacarpal", "Proximal", "Distal")]
    start = np.array([fingers[n.replace("Right", "Left")] for n in names]) * np.array([1, 1, -1, -1])
    frames = [np.array(rest[n].matrix_local, float) for n in names]
    along = np.linspace(0.0, 1.0, 5)[:, None]

    def pose(x):
        """The three joints' turns: the metacarpal swung by x[0:3], the others bent on by x[3] and x[4]."""
        more = (x[:3], np.array([x[3], 0, 0]), np.array([x[4], 0, 0]))
        return [oar_hold.qmul(q, oar_hold.from_vector(np.radians(m))) for q, m in zip(start, more)]

    def price(x):
        off, m = [], np.eye(4)
        for j, q in enumerate(pose(x)):
            m = m @ (np.linalg.inv(frames[j - 1]) @ frames[j] if j else frames[0])
            turn = np.stack([oar_hold.qrot(q, e) for e in np.eye(3)], 1)
            m[:3, :3] = m[:3, :3] @ turn
            points = m[:3, 3] + m[:3, 1] * along * rest[names[j]].length - hold.centre
            off.append(np.linalg.norm(points - np.outer(points @ hold.shaft, hold.shaft), axis=1))
        gap = (np.array(off) - oar_hold.RADIUS - np.array([[0.014], [0.012], [0.009]])) * 1000
        return ((3 * np.minimum(gap, 0)) ** 2).sum() + (np.maximum(gap[2], 0) ** 2).sum() + 0.03 * (x ** 2).sum()

    draw, best = np.random.default_rng(1), np.zeros(5)
    cost = price(best)
    for i in range(4000):
        x = best + draw.normal(size=5) * 8 * (1 - i / 4000)
        x[3:] = np.clip(x[3:], -20, 40)
        if price(x) < cost:
            best, cost = x, price(x)
    return {n: [round(float(v), 5) for v in q] for n, q in zip(names, pose(best))}


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    body = rt.new_objects(lambda: bpy.ops.import_scene.gltf(filepath=sys.argv[1]))
    rig = next(o for o in body if o.type == "ARMATURE")
    rig.animation_data_clear()
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
        bone.matrix_basis.identity()
    bpy.context.view_layer.update()
    with open(PATH) as fh:
        spec = json.load(fh)
    spec["fingers"] = {}
    for side, hold in key_oar.grips_of(key_oar.rest_of(rig.data.bones), spec).items():
        shape = ("cyl", Vector(hold.centre), Vector(hold.shaft), oar_hold.RADIUS)
        fingers = dict(grip.close_hand(rig, side, shape))
        for finger in FINGERS:
            bends, off = wrap_finger(rig.data.bones, side, finger, hold)
            print(side, finger, bends.round(), "mm off the shaft:", ((off - oar_hold.RADIUS) * 1000).round().tolist())
            for joint, bend in zip(JOINTS, np.radians(bends) / 2):
                fingers[side + finger + joint] = (float(np.cos(bend)), float(np.sin(bend)), 0.0, 0.0)
        spec["fingers"].update({name: [round(x, 5) for x in q] for name, q in fingers.items()})
    # the right thumb runs out beside its more oblique shaft: it crosses over as the left one does
    hold = key_oar.grips_of(key_oar.rest_of(rig.data.bones), spec)["Right"]
    spec["fingers"].update(cross_thumb(rig.data.bones, spec["fingers"], hold))
    with open(PATH, "w") as fh:
        json.dump(spec, fh, indent=1, sort_keys=True)
        fh.write("\n")
    print({k: round(2 * 57.3 * __import__("math").acos(min(1, abs(v[0])))) for k, v in spec["fingers"].items()})


if __name__ == "__main__":
    main()
