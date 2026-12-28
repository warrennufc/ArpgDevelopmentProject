"""Body landmarks and cross-section profile, so gear designed once can be laid onto the current body.

build_gear.py's kit pieces are written in "design space": the heights and radii of the first
(v1) body. Instead of transferring finished gear from that body (which carried v1's shape into
every fold), each designed point is placed on the CURRENT body before the piece is skinned:
  * height: piecewise-linear between matching skeleton landmarks (ankle, knee, hip, waist, ...)
  * across: the point keeps its ease (distance outside the skin) at the same angle round the body.
Shells (copies of the body surface) need none of this; they are built from the current body.

python body_profile.py BODY.blend OUT.json   dumps a profile (used once for v1_profile.json)
"""
import json
import math
import os
import sys

import numpy as np

STEP = 0.01
# anatomical joints only: spine and neck bones sit at different places on different bodies
LANDMARKS = (("ankle", "LeftFoot"), ("knee", "LeftLowerLeg"), ("hip", "LeftUpperLeg"), ("waist", "Spine"),
             ("shoulder", "LeftUpperArm"), ("head", "Head"))
LIMB = ("UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little")


def measure(body, arm):
    names = [g.name for g in body.vertex_groups]
    co = []
    for v in body.data.vertices:
        if not v.groups:
            continue
        g = names[max(v.groups, key=lambda g: g.weight).group]
        if not any(k in g for k in LIMB):
            co.append(tuple(body.matrix_world @ v.co))
    co = np.array(co)
    top = float(co[:, 2].max())
    lm = {"ground": 0.0}
    for key, bone in LANDMARKS:
        lm[key] = float(arm.data.bones[bone].head_local.z)
    lm["top"] = top
    rows = []
    for i in range(int(top / STEP) + 1):
        z = i * STEP
        s = co[np.abs(co[:, 2] - z) < STEP * 1.5]
        if len(s) < 6:
            rows.append(rows[-1] if rows else [0.0, 0.05, 0.0, 0.05])
            continue
        x0, x1 = np.percentile(s[:, 0], [1, 99])
        y0, y1 = np.percentile(s[:, 1], [1, 99])
        rows.append([float((x0 + x1) / 2), float(max(0.01, (x1 - x0) / 2)),
                     float((y0 + y1) / 2), float(max(0.01, (y1 - y0) / 2))])
    r = np.array(rows)
    k = np.ones(5) / 5  # smooth bin noise over 5 cm
    for j in range(4):
        r[:, j] = np.convolve(np.pad(r[:, j], 2, mode="edge"), k, mode="valid")
    sh = arm.data.bones["LeftUpperArm"].head_local
    return {"landmarks": lm, "rows": r.tolist(), "shoulder_x": float(sh.x)}


class Fit:
    """Maps a design-space (v1) point onto the current body."""

    def __init__(self, src, dst):
        self.src, self.dst = src, dst
        order = ["ground"] + [k for k, _ in LANDMARKS] + ["top"]
        self.z1 = [src["landmarks"][k] for k in order]
        self.z2 = [dst["landmarks"][k] for k in order]
        self.r1, self.r2 = np.array(src["rows"]), np.array(dst["rows"])

    def z(self, z):
        a, b = self.z1, self.z2
        if z >= a[-1]:  # above the head: keep the last segment's scale
            return b[-1] + (z - a[-1]) * (b[-1] - b[-2]) / (a[-1] - a[-2])
        if z <= a[0]:
            return z
        for i in range(len(a) - 1):
            if a[i] <= z <= a[i + 1]:
                t = (z - a[i]) / max(1e-6, a[i + 1] - a[i])
                return b[i] + t * (b[i + 1] - b[i])
        return z

    @staticmethod
    def row(rows, z):
        """The cross-section at height z, blended between the two measured rows round it: taking the
        nearest one put a small step in hanging cloth every centimetre."""
        at = min(len(rows) - 1.0, max(0.0, z / STEP))
        i = min(len(rows) - 2, int(at))
        return rows[i] + (rows[i + 1] - rows[i]) * (at - i)

    def x(self, x):
        """A width threshold (e.g. where the arm starts) on the current body."""
        return x * self.dst["shoulder_x"] / self.src["shoulder_x"]

    def p(self, p):
        x, y, z = p
        z2 = self.z(z)
        cx1, hw1, cy1, hd1 = self.row(self.r1, z)
        cx2, hw2, cy2, hd2 = self.row(self.r2, z2)
        dx, dy = x - cx1, y - cy1
        d = math.hypot(dx, dy)
        if d < 1e-6:
            return (cx2, cy2, z2)
        c, s = dx / d, dy / d
        rb1 = 1.0 / math.sqrt((c / hw1) ** 2 + (s / hd1) ** 2)
        rb2 = 1.0 / math.sqrt((c / hw2) ** 2 + (s / hd2) ** 2)
        d2 = rb2 + (d - rb1) if d >= rb1 else d * rb2 / rb1  # keep the ease outside the skin
        return (cx2 + c * d2, cy2 + s * d2, z2)


def load(path):
    with open(path) as f:
        return json.load(f)


V1_PROFILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "v1_profile.json")

if __name__ == "__main__":
    import bpy

    bpy.ops.wm.open_mainfile(filepath=sys.argv[1])
    prof = measure(bpy.data.objects["Body"], bpy.data.objects["Skeleton"])
    with open(sys.argv[2], "w") as f:
        json.dump(prof, f, indent=0)
    print("PROFILE", prof["landmarks"], prof["shoulder_x"])
