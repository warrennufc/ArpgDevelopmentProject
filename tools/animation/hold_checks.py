#!/usr/bin/env python3
"""Score weapon hold clips against the Emberfall hold rules (checks 2, 4, 5, 6).

Check 3 (palm-to-handle gap) needs the hand's palm frame and finger curl, so it
stays in tools/animation/clip_checks.py (Blender).

Plain Python + numpy, no Blender. Reads a clips .glb, evaluates every bone
and weapon node per frame (forward kinematics over the glTF node tree),
and compares each hold clip with hold_spec.json (rules doc section 5).

    python hold_checks.py CLIPS.glb [--spec hold_spec.json] [--clip NAME ...]
                          [--fps 30] [--json out.json]

Checks per clip (section 7 of the rules doc):
  2  elbow flex inside the range for that weapon and gait (0.5 deg rounding)
  4  palm centre inside its box (height / forward / right), 3 cm tolerance
  5  weapon long-axis elevation inside its range, 5 deg tolerance
  6  peak-to-peak shoulder flex ("pump") under / over its limit (0.5 deg)

Hero frame: forward = rest toes minus rest ankle (horizontal), right =
forward x up, origin = the clip's mean hip position on the floor, floor =
lowest rest toe joint. Heights are reported as fractions of H, where H is
the rest hip-joint height / 0.535 (0.99 m hip on a 1.85 m body).

Exit code 1 when any measured check fails.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys

import numpy as np

HIP_FRACTION = 0.535
COMPONENT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16,
             5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


# ---------------------------------------------------------------- glTF ----

class Gltf:
    def __init__(self, path: str):
        data = open(path, "rb").read()
        if data[:4] != b"glTF":
            raise ValueError(f"{path} is not a binary glTF")
        jlen = struct.unpack("<I", data[12:16])[0]
        self.json = json.loads(data[20:20 + jlen])
        off = 20 + jlen
        self.bin = b""
        if off < len(data):
            blen = struct.unpack("<I", data[off:off + 4])[0]
            self.bin = data[off + 8:off + 8 + blen]
        self.nodes = self.json["nodes"]
        self.names = [n.get("name", f"node{i}") for i, n in enumerate(self.nodes)]
        self.index = {n: i for i, n in enumerate(self.names)}
        self.parent = [-1] * len(self.nodes)
        for i, n in enumerate(self.nodes):
            for c in n.get("children", []):
                self.parent[c] = i
        self.order = []
        seen = set()

        def visit(i):
            if i in seen:
                return
            if self.parent[i] >= 0:
                visit(self.parent[i])
            seen.add(i)
            self.order.append(i)
        for i in range(len(self.nodes)):
            visit(i)

    def accessor(self, idx: int) -> np.ndarray:
        acc = self.json["accessors"][idx]
        view = self.json["bufferViews"][acc["bufferView"]]
        dtype = COMPONENT[acc["componentType"]]
        width = WIDTH[acc["type"]]
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        count = acc["count"]
        stride = view.get("byteStride", 0)
        item = np.dtype(dtype).itemsize * width
        if stride and stride != item:
            raw = np.frombuffer(self.bin, np.uint8, count * stride, start)
            raw = raw.reshape(count, stride)[:, :item].copy()
            arr = raw.view(dtype).reshape(count, width)
        else:
            arr = np.frombuffer(self.bin, dtype, count * width, start).reshape(count, width)
        return arr.astype(np.float64)

    def rest_trs(self):
        t = np.zeros((len(self.nodes), 3))
        r = np.tile([0.0, 0.0, 0.0, 1.0], (len(self.nodes), 1))
        s = np.ones((len(self.nodes), 3))
        for i, n in enumerate(self.nodes):
            if "matrix" in n:
                m = np.array(n["matrix"]).reshape(4, 4).T
                t[i] = m[:3, 3]
                sc = np.linalg.norm(m[:3, :3], axis=0)
                s[i] = sc
                r[i] = mat_to_quat(m[:3, :3] / sc)
            else:
                t[i] = n.get("translation", [0, 0, 0])
                r[i] = n.get("rotation", [0, 0, 0, 1])
                s[i] = n.get("scale", [1, 1, 1])
        return t, r, s

    def animation(self, name: str):
        for a in self.json.get("animations", []):
            if a.get("name") == name:
                return a
        return None

    def mesh_bounds(self, node: int):
        """Local-space AABB (min, max) of a node's mesh, or None."""
        mi = self.nodes[node].get("mesh")
        if mi is None:
            return None
        lo, hi = None, None
        for prim in self.json["meshes"][mi]["primitives"]:
            acc = self.json["accessors"][prim["attributes"]["POSITION"]]
            if "min" in acc:
                a, b = np.array(acc["min"]), np.array(acc["max"])
            else:
                p = self.accessor(prim["attributes"]["POSITION"])
                a, b = p.min(0), p.max(0)
            lo = a if lo is None else np.minimum(lo, a)
            hi = b if hi is None else np.maximum(hi, b)
        return lo, hi


def mat_to_quat(m):
    tr = m[0, 0] + m[1, 1] + m[2, 2]
    if tr > 0:
        s = math.sqrt(tr + 1.0) * 2
        return np.array([(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s,
                         (m[1, 0] - m[0, 1]) / s, 0.25 * s])
    i = int(np.argmax([m[0, 0], m[1, 1], m[2, 2]]))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(1.0 + m[i, i] - m[j, j] - m[k, k]) * 2
    q = np.zeros(4)
    q[i] = 0.25 * s
    q[j] = (m[j, i] + m[i, j]) / s
    q[k] = (m[k, i] + m[i, k]) / s
    q[3] = (m[k, j] - m[j, k]) / s
    return q


def quat_to_mat(q):
    x, y, z, w = q / np.linalg.norm(q)
    return np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def sample(times, values, t, interp, is_quat):
    if interp == "CUBICSPLINE":
        values = values.reshape(len(times), 3, -1)[:, 1]
    if t <= times[0]:
        return values[0]
    if t >= times[-1]:
        return values[-1]
    k = int(np.searchsorted(times, t)) - 1
    if interp == "STEP":
        return values[k]
    u = (t - times[k]) / max(times[k + 1] - times[k], 1e-9)
    a, b = values[k], values[k + 1]
    if is_quat:
        if np.dot(a, b) < 0:  # exported keys can flip sign
            b = -b
        q = a * (1 - u) + b * u
        return q / np.linalg.norm(q)
    return a * (1 - u) + b * u


class Clip:
    """World-space 4x4 per node per frame for one animation."""

    def __init__(self, g: Gltf, anim: dict | None, fps: float):
        rt, rr, rs = g.rest_trs()
        channels = []
        end = 0.0
        if anim is not None:
            for ch in anim["channels"]:
                tgt = ch["target"]
                if "node" not in tgt or tgt["path"] not in ("translation", "rotation", "scale"):
                    continue
                smp = anim["samplers"][ch["sampler"]]
                times = g.accessor(smp["input"])[:, 0]
                vals = g.accessor(smp["output"])
                channels.append((tgt["node"], tgt["path"], times, vals,
                                 smp.get("interpolation", "LINEAR")))
                end = max(end, float(times[-1]))
        self.length = end
        n = max(1, int(round(end * fps)) + 1) if anim is not None else 1
        self.times = np.linspace(0.0, end, n) if n > 1 else np.zeros(1)
        self.world = np.zeros((n, len(g.nodes), 4, 4))
        for f, t in enumerate(self.times):
            T, R, S = rt.copy(), rr.copy(), rs.copy()
            for node, path, times, vals, interp in channels:
                v = sample(times, vals, t, interp, path == "rotation")
                {"translation": T, "rotation": R, "scale": S}[path][node] = v
            for i in g.order:
                m = np.eye(4)
                m[:3, :3] = quat_to_mat(R[i]) * S[i]
                m[:3, 3] = T[i]
                p = g.parent[i]
                self.world[f, i] = m if p < 0 else self.world[f, p] @ m

    def pos(self, node):
        return self.world[:, node, :3, 3]


# ---------------------------------------------------------- hero frame ----

class Hero:
    def __init__(self, g: Gltf, rest: Clip):
        def p(name):
            return rest.pos(g.index[name])[0]
        self.up = np.array([0.0, 1.0, 0.0])
        fwd = (p("LeftToes") + p("RightToes")) / 2 - (p("LeftFoot") + p("RightFoot")) / 2
        fwd[1] = 0
        self.fwd = fwd / np.linalg.norm(fwd)
        self.right = np.cross(self.fwd, self.up)
        self.floor = min(p("LeftToes")[1], p("RightToes")[1])
        hip = (p("LeftUpperLeg")[1] + p("RightUpperLeg")[1]) / 2 - self.floor
        self.H = hip / HIP_FRACTION

    def local(self, pts, origin):
        d = pts - origin
        return np.stack([d @ self.up, d @ self.fwd, d @ self.right], -1)


# -------------------------------------------------------------- checks ----

def angle(a, b):
    c = np.sum(a * b, -1) / (np.linalg.norm(a, axis=-1) * np.linalg.norm(b, axis=-1))
    return np.degrees(np.arccos(np.clip(c, -1, 1)))


def out_by(v, lo, hi):
    return np.maximum(lo - v, 0) + np.maximum(v - hi, 0)


def resolve(spec_setup, gait):
    s = dict(spec_setup.get(gait, {}))
    if "inherit" in s:
        base = dict(spec_setup[s.pop("inherit")])
        widen = s.pop("widen_m", 0.0)

        def grow(box):
            return {k: [v[0] - (widen / 1.85 if k == "height" else widen),
                        v[1] + (widen / 1.85 if k == "height" else widen)] for k, v in box.items()}
        if widen and "hands" in base:
            base["hands"] = {h: grow(box) for h, box in base["hands"].items()}
        if widen and "offhand_centre" in base:
            base["offhand_centre"] = grow(base["offhand_centre"])
        base.update(s)
        s = base
    return s


_HAFT = {}


def haft_line(g, node):
    """Local endpoints and radius of a weapon's haft (its long axis through the grip).

    The bounding-box centre is pulled off the haft by an axe head or a beard,
    so the line runs through the median cross-section centre of 20 slices
    along the long axis (a head covers only a few slices).
    """
    if node in _HAFT:
        return _HAFT[node]
    lo, hi = g.mesh_bounds(node)
    ax = int(np.argmax(hi - lo))
    others = [i for i in range(3) if i != ax]
    pts = np.concatenate([g.accessor(p["attributes"]["POSITION"])
                          for p in g.json["meshes"][g.nodes[node]["mesh"]]["primitives"]])
    bins = np.linspace(lo[ax], hi[ax], 21)
    cents, widths = [], []
    for a, b in zip(bins[:-1], bins[1:]):
        sl = pts[(pts[:, ax] >= a) & (pts[:, ax] <= b)][:, others]
        if len(sl):
            cents.append((sl.min(0) + sl.max(0)) / 2)
            widths.append((sl.max(0) - sl.min(0)).min())
    c = np.median(np.array(cents), 0)
    e1, e2 = np.zeros(3), np.zeros(3)
    e1[ax], e2[ax] = lo[ax], hi[ax]
    e1[others], e2[others] = c, c
    _HAFT[node] = (e1, e2, float(np.median(widths)) / 2)
    return _HAFT[node]


def weapon_axis(g, clip, node, holder_palm, end="far"):
    """World endpoints (base, tip) of a node's long mesh axis.

    end="far": tip = the end farther from the holding palm (axes, knives, wands).
    end="upper": tip = the higher end on average (staff, bow: held near the middle
    or the top third, where "farther from the palm" can pick the butt).
    """
    if g.mesh_bounds(node) is None:
        return None
    e1, e2, _ = haft_line(g, node)
    W = clip.world[:, node]
    p1 = np.einsum("fij,j->fi", W[:, :3, :3], e1) + W[:, :3, 3]
    p2 = np.einsum("fij,j->fi", W[:, :3, :3], e2) + W[:, :3, 3]
    if end == "upper":
        d1, d2 = p1[:, 1].mean(), p2[:, 1].mean()
    else:
        d1 = np.linalg.norm(p1 - holder_palm, axis=-1).mean()
        d2 = np.linalg.norm(p2 - holder_palm, axis=-1).mean()
    return (p1, p2) if d2 >= d1 else (p2, p1)


def node_centre(g, clip, node):
    b = g.mesh_bounds(node)
    c = np.zeros(3) if b is None else (b[0] + b[1]) / 2
    W = clip.world[:, node]
    return np.einsum("fij,j->fi", W[:, :3, :3], c) + W[:, :3, 3]


def find_node(g, name):
    if name in g.index:
        return g.index[name]
    key = name.split("_", 1)[-1].lower()
    for n, i in g.index.items():
        if n.lower().endswith(key) and g.nodes[i].get("mesh") is not None:
            return i
    return None


def classify(name, spec):
    setup = gait = None
    for sname, s in spec["setups"].items():
        if any(name.endswith(suf) for suf in s["suffix"]):
            setup = sname
    for gname, prefixes in spec["gaits"].items():
        if any(name.startswith(p) for p in prefixes):
            gait = gait or gname
    return setup, gait


def check_clip(g, hero, name, setup_name, gait, spec, fps):
    clip = Clip(g, g.animation(name), fps)
    sp = resolve(spec["setups"][setup_name], gait)
    scale = hero.H / spec["ref_height"]
    tol_m = spec["hand_tolerance_m"]
    tol_a = spec["angle_tolerance_deg"]
    I = g.index
    hips = clip.pos(I["Hips"])
    origin = np.array([hips[:, 0].mean(), hero.floor, hips[:, 2].mean()])
    rows = []

    def add(check, label, value, rng, fail):
        rows.append({"check": check, "item": label, "value": value,
                     "range": rng, "pass": not fail})

    palm, arm = {}, {}
    for side, S in (("left", "Left"), ("right", "Right")):
        palm[side] = (clip.pos(I[f"{S}Hand"]) + clip.pos(I[f"{S}MiddleProximal"])) / 2
        sh, el, wr = clip.pos(I[f"{S}UpperArm"]), clip.pos(I[f"{S}LowerArm"]), clip.pos(I[f"{S}Hand"])
        arm[side] = (sh, el, wr)

    # check 2: elbow flex
    for side, rng in sp.get("elbow", {}).items():
        sh, el, wr = arm[side]
        flex = angle(el - sh, wr - el)
        add(2, f"{side} elbow flex", f"{flex.min():.0f}-{flex.max():.0f} deg", f"{rng[0]}-{rng[1]}",
            out_by(flex, *rng).max() > 0.5)

    # check 4: hand boxes
    for side, box in sp.get("hands", {}).items():
        loc = hero.local(palm[side], origin)
        for k, col in (("height", 0), ("forward", 1), ("right", 2)):
            if k not in box:
                continue
            lo, hi = box[k]
            if k == "height":
                v = loc[:, 0] / hero.H
                miss = out_by(v, lo, hi) * hero.H
                shown = f"{v.min():.3f}-{v.max():.3f} H"
                rng = f"{lo:.3f}-{hi:.3f} H"
            else:
                v = loc[:, col]
                miss = out_by(v, lo * scale, hi * scale)
                shown = f"{v.min() * 100:.0f} to {v.max() * 100:.0f} cm"
                rng = f"{lo * scale * 100:.0f} to {hi * scale * 100:.0f} cm"
            add(4, f"{side} hand {k}", shown + (f" (out {miss.max() * 100:.0f} cm)" if miss.max() > 0 else ""),
                rng, miss.max() > tol_m)
    if "hand_spacing" in sp:
        lo, hi = sp["hand_spacing"]
        d = np.linalg.norm(palm["left"] - palm["right"], axis=-1)
        miss = out_by(d, lo * scale, hi * scale)
        add(4, "hand spacing", f"{d.min() * 100:.0f}-{d.max() * 100:.0f} cm",
            f"{lo * scale * 100:.0f}-{hi * scale * 100:.0f} cm", miss.max() > tol_m)
    if "offhand_centre" in sp:
        node = find_node(g, spec["setups"][setup_name].get("offhand", ""))
        if node is None:
            add(4, "off-hand item centre", "item not in glb", "-", False)
        else:
            loc = hero.local(node_centre(g, clip, node), origin)
            for k, col in (("height", 0), ("forward", 1), ("right", 2)):
                if k not in sp["offhand_centre"]:
                    continue
                lo, hi = sp["offhand_centre"][k]
                if k == "height":
                    v = loc[:, 0] / hero.H
                    miss = out_by(v, lo, hi) * hero.H
                    shown, rng = f"{v.min():.3f}-{v.max():.3f} H", f"{lo:.3f}-{hi:.3f} H"
                else:
                    v = loc[:, col]
                    miss = out_by(v, lo * scale, hi * scale)
                    shown = f"{v.min() * 100:.0f} to {v.max() * 100:.0f} cm"
                    rng = f"{lo * scale * 100:.0f} to {hi * scale * 100:.0f} cm"
                add(4, f"off-hand item {k}", shown, rng, miss.max() > tol_m)

    # check 5: weapon elevation
    if "weapon_elevation" in sp:
        wname = spec["setups"][setup_name]["weapon"]
        node = find_node(g, wname)
        holder = spec["setups"][setup_name].get("weapon_holder", "right")
        if node is None:
            add(5, f"{wname} angle", "weapon not in glb (not measured)", "-", False)
        else:
            near, far = weapon_axis(g, clip, node, palm[holder],
                                    spec["setups"][setup_name].get("weapon_end", "far"))
            d = far - near
            elev = np.degrees(np.arcsin(np.clip((d @ hero.up) / np.linalg.norm(d, axis=-1), -1, 1)))
            lo, hi = sp["weapon_elevation"]
            add(5, f"{wname} elevation", f"{elev.min():.0f} to {elev.max():.0f} deg",
                f"{lo} to {hi}", out_by(elev, lo, hi).max() > tol_a)

    # check 4b: weapon head or tip relative to a shoulder (e.g. long-axe head by the right shoulder)
    if "tip_from_shoulder" in sp:
        box = sp["tip_from_shoulder"]
        wname = spec["setups"][setup_name]["weapon"]
        node = find_node(g, wname)
        holder = spec["setups"][setup_name].get("weapon_holder", "right")
        if node is not None:
            _, tip = weapon_axis(g, clip, node, palm[holder], spec["setups"][setup_name].get("weapon_end", "far"))
            sh = arm[box.get("side", "right")][0]
            rel = hero.local(tip, np.zeros(3)) - hero.local(sh, np.zeros(3))
            for k, col in (("up", 0), ("forward", 1), ("right", 2)):
                if k not in box:
                    continue
                lo, hi = box[k][0] * scale, box[k][1] * scale
                v = rel[:, col]
                miss = out_by(v, lo, hi)
                add(4, f"{wname} tip {k} of shoulder", f"{v.min() * 100:.0f} to {v.max() * 100:.0f} cm",
                    f"{lo * 100:.0f} to {hi * 100:.0f} cm", miss.max() > tol_m)

    # check 6: pump (peak-to-peak shoulder flex in the sagittal plane)
    limits_max = sp.get("pump_max", {})
    limits_min = sp.get("pump_min", {})
    if gait in ("walk", "run"):
        for side in ("left", "right"):
            sh, el, _ = arm[side]
            v = el - sh
            flex = np.degrees(np.arctan2(v @ hero.fwd, -(v @ hero.up)))
            p2p = float(flex.max() - flex.min())
            if side in limits_max:
                add(6, f"{side} arm pump", f"{p2p:.0f} deg", f"<= {limits_max[side]}",
                    p2p > limits_max[side] + 0.5)
            elif side in limits_min:
                add(6, f"{side} arm pump", f"{p2p:.0f} deg", f">= {limits_min[side]}",
                    p2p < limits_min[side] - 0.5)
            else:
                add(6, f"{side} arm pump", f"{p2p:.0f} deg", "free", False)
    return rows


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("glb")
    ap.add_argument("--spec", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "hold_spec.json"))
    ap.add_argument("--clip", action="append", default=[],
                    help="clip name, or name=setup:gait to override the suffix rules")
    ap.add_argument("--fps", type=float, default=30)
    ap.add_argument("--json")
    a = ap.parse_args(argv)
    spec = json.load(open(a.spec))
    g = Gltf(a.glb)
    hero = Hero(g, Clip(g, None, a.fps))
    jobs = []
    names = [x["name"] for x in g.json.get("animations", [])]
    wanted = a.clip or names
    for w in wanted:
        if "=" in w:
            n, sg = w.split("=", 1)
            s, gt = sg.split(":")
            jobs.append((n, s, gt))
        else:
            s, gt = classify(w, spec)
            if s and gt:
                jobs.append((w, s, gt))
            elif a.clip:
                print(f"skip {w}: no setup/gait match (use NAME=setup:gait)", file=sys.stderr)
    print(f"rig H = {hero.H:.3f} m (hip {hero.H * HIP_FRACTION:.3f} m), floor y = {hero.floor:.3f}")
    report, failed = {}, 0
    for n, s, gt in jobs:
        if n not in names:
            print(f"\n{n}: not in glb")
            continue
        rows = check_clip(g, hero, n, s, gt, spec, a.fps)
        nf = sum(not r["pass"] for r in rows)
        failed += nf
        report[n] = {"setup": s, "gait": gt, "rows": rows, "failed": nf}
        print(f"\n{n}  [{s}, {gt}]  {'PASS' if nf == 0 else f'FAIL ({nf})'}")
        for r in rows:
            print(f"  {'ok  ' if r['pass'] else 'FAIL'} {r['check']}  {r['item']:<26} {r['value']:<34} want {r['range']}")
    if a.json:
        json.dump({"H": hero.H, "clips": report}, open(a.json, "w"), indent=1)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
