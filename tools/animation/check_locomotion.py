"""Measures the finished locomotion glb itself, the way the game will play it (plain Python).

    python tools/animation/check_locomotion.py assets/animation/hero_locomotion.glb

Prints one line per moving loop: native speed, ground share, worst slide of a planted sole point per
stance, how deep or high the sole gets in stance, the straightest knee, the sharpest change of
turning speed of any joint, and the step at the loop seam. Exits with 1 when a loop fails.
"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb_clips  # noqa: E402
import motion_metrics as mm  # noqa: E402
import plant_feet as pf  # noqa: E402

FPS = 60
HEEL_BACK, TIP_AHEAD = 0.05, 0.245  # sole points along the foot, as locomotion.py's foot_model
MAX_KNEE = 0.995  # hip to ankle over leg length: 1 is a locked knee
MAX_SPIKE = 15.0  # degrees per frame, frame to frame, at 60 fps


class Clip:
    """World rotations and positions of the bones on every frame of one animation in a glb."""

    def __init__(self, doc, buffer, name):
        self.nodes = {n["name"]: i for i, n in enumerate(doc["nodes"]) if "name" in n}
        self.doc = doc
        self.parent = {c: i for i, n in enumerate(doc["nodes"]) for c in n.get("children", [])}
        clip = next(a for a in doc["animations"] if a["name"] == name)
        self.tracks = {}
        self.frames = 0
        for channel in clip["channels"]:
            sampler = clip["samplers"][channel["sampler"]]
            times = self._floats(buffer, sampler["input"], 1)
            size = 4 if channel["target"]["path"] == "rotation" else 3
            self.tracks[channel["target"]["node"], channel["target"]["path"]] = (
                [t[0] for t in times], self._floats(buffer, sampler["output"], size))
            self.frames = max(self.frames, round(times[-1][0] * FPS) + 1)
        self._cache = {}

    def _floats(self, buffer, index, size):
        raw = glb_clips.accessor_bytes(self.doc, buffer, index)
        flat = struct.unpack(f"<{len(raw) // 4}f", raw)
        return [flat[i:i + size] for i in range(0, len(flat), size)]

    def _sample(self, node, path, frame, rest):
        if frame is None or (node, path) not in self.tracks:
            return tuple(self.doc["nodes"][node].get(path, rest))
        times, values = self.tracks[node, path]
        t = frame / FPS
        i = min(range(len(times)), key=lambda k: abs(times[k] - t))
        if abs(times[i] - t) < 1e-4 or len(times) == 1:
            return values[i]
        i = max(k for k in range(len(times)) if times[k] <= t)
        u = (t - times[i]) / (times[i + 1] - times[i])
        return tuple(pf.mix(a, b, u) for a, b in zip(values[i], values[i + 1]))

    def world(self, bone, frame):
        """(rotation wxyz, position) of a bone; frame None is the rest pose. Z up, facing -Y."""
        node = self.nodes[bone] if isinstance(bone, str) else bone
        if (node, frame) not in self._cache:
            x, y, z, w = self._sample(node, "rotation", frame, (0.0, 0.0, 0.0, 1.0))
            q = pf.unit((w, x, -z, y))  # glTF is Y up, facing +Z
            p = self._sample(node, "translation", frame, (0.0, 0.0, 0.0))
            p = (p[0], -p[2], p[1])
            if node in self.parent:
                pq, pp = self.world(self.parent[node], frame)
                q, p = pf.qmul(pq, q), pf.add(pp, pf.qrotate(pq, p))
            self._cache[node, frame] = q, p
        return self._cache[node, frame]

    def soles(self, side):
        """Heel, ball and toe-tip tracks of one foot, as motion_metrics.moving_contacts wants them."""
        (foot_q, ankle), (toe_q, ball) = self.world(side + "Foot", None), self.world(side + "Toes", None)
        heel, tip = (ankle[0], HEEL_BACK, 0.0), (ball[0], -TIP_AHEAD, 0.0)
        out = [[], [], []]
        for f in range(self.frames):
            (fq, fp), (tq, tp) = self.world(side + "Foot", f), self.world(side + "Toes", f)
            out[0].append(pf.add(fp, pf.qrotate(pf.qmul(fq, pf.qinv(foot_q)), pf.sub(heel, ankle))))
            out[1].append(pf.sub(tp, (0.0, 0.0, ball[2])))
            out[2].append(pf.add(tp, pf.qrotate(pf.qmul(tq, pf.qinv(toe_q)), pf.sub(tip, ball))))
        return out

    def straightest_knee(self):
        worst = 0.0
        for side in ("Left", "Right"):
            for f in range(self.frames):
                hip, knee, ankle = (self.world(side + b, f)[1] for b in ("UpperLeg", "LowerLeg", "Foot"))
                leg = pf.length(pf.sub(hip, knee)) + pf.length(pf.sub(knee, ankle))
                worst = max(worst, pf.length(pf.sub(hip, ankle)) / leg)
        return worst

    def spikes(self):
        """(sharpest, joint, at the seam): change of turning speed between frames, degrees per frame."""
        worst, joint, seam = 0.0, "", 0.0
        n = self.frames - 1
        for bone in ("Hips", "UpperChest", "Head") + tuple(s + b for s in ("Left", "Right") for b in (
                "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes")):
            q = [self.world(bone, f)[0] for f in range(n)]
            speed = [pf.rotation_vector(pf.qmul(q[(i + 1) % n], pf.qinv(q[i]))) for i in range(n)]
            jump = [math.degrees(pf.length(pf.sub(speed[i], speed[i - 1]))) for i in range(n)]
            seam = max(seam, jump[0])
            if max(jump) > worst:
                worst, joint = max(jump), f"{bone}@{jump.index(max(jump))}"
        return worst, joint, seam


def measure(path):
    """{clip: numbers} for every moving loop that the .clips.json beside the glb lists."""
    doc, buffer = glb_clips.read_glb(path)
    with open(os.path.splitext(path)[0] + ".clips.json") as fh:
        meta = json.load(fh)
    out = {}
    for name, m in sorted(meta.items()):
        if not m.get("native_speed"):
            continue
        clip = Clip(doc, buffer, name)
        row = mm.moving_contacts(clip.soles("Left"), clip.soles("Right"), FPS, m["native_speed"], m["direction"],
                                 m["contacts"])
        spike, joint, seam = clip.spikes()
        row.update(native_speed=m["native_speed"], frames=clip.frames, knee=clip.straightest_knee(), spike=spike,
                   spike_at=joint, seam=seam)
        row["ok"] = row["plant_consistent"] and row["knee"] <= MAX_KNEE and spike <= MAX_SPIKE
        out[name] = row
    return out


def main():
    rows = measure(sys.argv[1])
    print(f"{'clip':18} {'m/s':>5} {'share':>5} {'slide':>7} {'deepest':>7} {'hover':>7} {'knee':>5} "
          "spike, at the seam")
    for name, r in rows.items():
        print(f"{name:18} {r['native_speed']:5.2f} {r['ground_share']:5.2f} {r['max_stance_slide'] * 100:5.2f}cm"
              f" {r['lowest_sole'] * 100:5.2f}cm {r['max_stance_hover'] * 100:5.2f}cm {r['knee']:.3f}"
              f" {r['spike']:4.1f} {r['spike_at']}, {r['seam']:.1f}{'' if r['ok'] else '  FAILS'}")
    sys.exit(0 if all(r["ok"] for r in rows.values()) else 1)


if __name__ == "__main__":
    main()
