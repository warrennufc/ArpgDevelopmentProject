"""Measures the finished locomotion glb itself, the way the game will play it (plain Python).

    python tools/animation/check_locomotion.py assets/animation/hero_locomotion.glb

Prints one line per moving loop: native speed, ground share, worst slide of a planted sole point per
stance, how deep or high the sole gets in stance, the straightest knee, the sharpest change of
turning speed of any joint, the step at the loop seam, how high the swinging foot clears the floor,
how far the chest twists against the pelvis, the pelvis' average heading, the phase at which the
right foot lands, how far behind and ahead of the pelvis the hands swing, how far a collarbone
turns from rest, and how far a foot folds up toward its shin. The standing loop is measured for its
collarbones only.
Exits with 1 when a loop fails and says why.
"""
import json
import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import collarbones  # noqa: E402
import dodge_math as dm  # noqa: E402
import glb_clips  # noqa: E402
import motion_metrics as mm  # noqa: E402
import plant_feet as pf  # noqa: E402

FPS = 60
MAX_KNEE = 0.995  # hip to ankle over leg length: 1 is a locked knee
MAX_ANKLE = dm.ANKLE_LIMIT  # degrees a foot folds toward its shin from the rest pose
MAX_SPIKE = 15.0  # degrees per frame, frame to frame, at 60 fps
RUN_SPEED = 1.6  # m/s from which a loop has to lift its feet like a run
MIN_CLEARANCE = {"walk": 0.04, "run": 0.08}  # metres under the lowest sole point, middle half of the swing
MIN_SKIM = 0.02  # metres, from 0.15 to 0.85 of the swing: nowhere near the floor except at its ends
MAX_TWIST = 50.0  # degrees between chest and pelvis: about what a spine can do
MAX_PELVIS_MEAN = 1.0  # degrees: the game turns the pelvis, no loop may hide a turn
HAND_BACK = 0.0  # metres ahead of the pelvis: at the back of its swing a running hand has passed the hip
HAND_TRAVEL = 0.3  # metres a running hand covers fore and aft, as seen from the pelvis
HAND_ASIDE = 0.08  # metres a running hand stays to its own side of the pelvis: it never crosses the body
RIGHT_LANDS = (0.44, 0.56)  # phase of the right foot's touch-down, so that loops blend in step


def swing_clearance(low, start, end):
    """(lowest in the middle half of the swing, lowest between 0.15 and 0.85 of it), metres.

    low is the height of the lowest sole point on every frame of a loop (no repeated last frame) and
    start, end the foot's stance in loop phases.
    """
    n = len(low)
    off, on = round(end * n), n + round(start * n)
    middle, wide = math.inf, math.inf
    for i in range(off + 1, on):
        u, height = (i - off) / (on - off), low[i % n]
        if 0.25 <= u <= 0.75:
            middle = min(middle, height)
        if 0.15 <= u <= 0.85:
            wide = min(wide, height)
    return middle, wide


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
        heel, tip = pf.sole_ends(ankle, ball)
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

    def knee_ahead(self):
        """How far the knees stay in front of the line from hip to ankle at the least, in metres.

        In front is where the thigh faces. Below 0 a knee has bent backwards.
        """
        least = math.inf
        for side in ("Left", "Right"):
            rest = pf.qinv(self.world(side + "UpperLeg", None)[0])
            for f in range(self.frames):
                (thigh, hip), (_, knee), (_, ankle) = (
                    self.world(side + b, f) for b in ("UpperLeg", "LowerLeg", "Foot"))
                line, to_knee = pf.unit(pf.sub(ankle, hip)), pf.sub(knee, hip)
                off = pf.sub(to_knee, tuple(x * pf.dot(to_knee, line) for x in line))
                least = min(least, pf.dot(off, pf.qrotate(pf.qmul(thigh, rest), (0.0, -1.0, 0.0))))
        return least

    def ankle_fold(self):
        """The furthest a foot folds up toward its shin, in degrees from the angle it has in the rest pose."""
        def angle(side, frame):
            knee, ankle, ball = (self.world(side + b, frame)[1] for b in ("LowerLeg", "Foot", "Toes"))
            cosine = pf.dot(pf.unit(pf.sub(ankle, knee)), pf.unit(pf.sub(ball, ankle)))
            return math.degrees(math.acos(min(1.0, max(-1.0, cosine))))

        return max(angle(side, f) - angle(side, None)
                   for side in ("Left", "Right") for f in range(self.frames))

    def hand_swing(self):
        """(furthest back, furthest ahead, nearest the middle line) of the hands from the pelvis, in metres.

        The worse hand counts: the one that goes back least, reaches ahead least or comes nearest the middle.
        """
        back, ahead, aside = -math.inf, math.inf, math.inf
        for side, sign in (("Left", 1), ("Right", -1)):
            off = [pf.sub(self.world(side + "Hand", f)[1], self.world("Hips", f)[1]) for f in range(self.frames)]
            back, ahead = max(back, min(-p[1] for p in off)), min(ahead, max(-p[1] for p in off))
            aside = min(aside, min(sign * p[0] for p in off))
        return back, ahead, aside

    def headings(self, bone):
        """Degrees clockwise from straight ahead on every frame of the loop."""
        rest = pf.qinv(self.world(bone, None)[0])
        return [-math.degrees(pf.pitch_yaw(pf.qmul(self.world(bone, f)[0], rest))[1]) for f in range(self.frames - 1)]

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
        soles = {"left": clip.soles("Left"), "right": clip.soles("Right")}
        row = mm.moving_contacts(soles["left"], soles["right"], FPS, m["native_speed"], m["direction"], m["contacts"])
        spike, joint, seam = clip.spikes()
        row.update(native_speed=m["native_speed"], frames=clip.frames, knee=clip.straightest_knee(), spike=spike,
                   spike_at=joint, seam=seam)
        clear = [swing_clearance([min(p[i][2] for p in points) for i in range(clip.frames - 1)],
                                 *m["contacts"][side][0]) for side, points in soles.items()]
        back, ahead, aside = clip.hand_swing()
        row.update(hand_back=back, hand_ahead=ahead, hand_aside=aside, style=m.get("style"))
        pelvis, chest = clip.headings("Hips"), clip.headings("UpperChest")
        row.update(clearance=min(c[0] for c in clear), skim=min(c[1] for c in clear),
                   twist=max(abs(c - p) for c, p in zip(chest, pelvis)), pelvis_swing=max(map(abs, pelvis)),
                   pelvis_mean=sum(pelvis) / len(pelvis), right_lands=m["contacts"]["right"][0][0])
        row["collarbone"] = collarbone(clip)
        row["ankle"] = clip.ankle_fold()
        row["problems"] = problems(row) + silent_plants(m, clip.frames - 1)
        row["ok"] = not row["problems"]
        out[name] = row
    return out


def leg_problems(clip, max_ankle=MAX_ANKLE):
    """What is wrong with the legs of a clip that is no gait (a stagger, a death), in words."""
    fold, reach, ahead = clip.ankle_fold(), clip.straightest_knee(), clip.knee_ahead()
    checks = {
        f"ankle folds {fold:.1f} degrees, limit {max_ankle:.0f}": fold <= max_ankle,
        f"knee locks at {reach:.4f} of the leg, limit {MAX_KNEE}": reach <= MAX_KNEE + 5e-4,  # keys are rounded
        f"knee bends {-ahead * 100:.1f} cm backwards": ahead > 0.0,
    }
    return [text for text, fine in checks.items() if not fine]


def collarbone(clip):
    """The furthest either collarbone turns from its rest on the chest, in degrees."""
    return max(max(collarbones.turns(clip, side)) for side in collarbones.SIDES)


def measure_standing(path, name="idle_sway"):
    """The standing loop's furthest collarbone turn in degrees, None for a library without that loop."""
    doc, buffer = glb_clips.read_glb(path)
    if all(a["name"] != name for a in doc["animations"]):
        return None
    return collarbone(Clip(doc, buffer, name))


def silent_plants(meta, frames):
    """A problem for each foot plant of a loop that has no foot:l or foot:r sound marker on its frame (#120).

    meta is the loop's entry in clips.json and frames the length of the loop without its repeated last frame.
    """
    out = []
    for side in ("left", "right"):
        marks = [e["t"] * FPS for e in meta.get("sound_events", []) if e["event"] == "foot:" + side[0]]
        for start, _end in meta["contacts"][side]:
            plant = start % 1 * frames
            # a marker sits on the planted frame itself, never a lead-in; the loop's end is its start
            if not any(min(abs(mark - plant), frames - abs(mark - plant)) <= 0.5 for mark in marks):
                out.append(f"{side} foot plants in silence at frame {plant:.0f}")
    return out


def problems(row):
    """What is wrong with a loop, in words; empty when it passes."""
    running = row["native_speed"] >= RUN_SPEED
    need = MIN_CLEARANCE["run" if running else "walk"]
    pumping = running and not row.get("style")  # a styled run may carry its arms its own way
    checks = {
        "feet do not hold the ground": row["plant_consistent"],
        "knee locks": row["knee"] <= MAX_KNEE,
        "ankle folds too far": row["ankle"] <= MAX_ANKLE,
        "a joint jerks": row["spike"] <= MAX_SPIKE,
        "swing foot too low": row["clearance"] >= need and row["skim"] >= MIN_SKIM,
        "chest twists too far": row["twist"] <= MAX_TWIST,
        "pelvis is turned": abs(row["pelvis_mean"]) <= MAX_PELVIS_MEAN,
        "right foot lands out of step": RIGHT_LANDS[0] <= row["right_lands"] <= RIGHT_LANDS[1],
        "hands stay in front of the hips": not pumping or row["hand_back"] <= HAND_BACK,
        "arms hardly swing": not pumping or row["hand_ahead"] - row["hand_back"] >= HAND_TRAVEL,
        "hands cross the body": not pumping or row["hand_aside"] >= HAND_ASIDE,
        "shoulders are hunched": bool(row.get("style")) or row["collarbone"] <= collarbones.MAX_TURN,
    }
    return [text for text, fine in checks.items() if not fine]


def main():
    rows = measure(sys.argv[1])
    print(f"{'clip':18} {'m/s':>5} {'share':>5} {'slide':>7} {'deepest':>7} {'hover':>7} {'knee':>5} {'clear':>6} "
          f"{'skim':>6} {'twist':>5} {'pelvis':>6} {'mean':>4} {'right':>5} {'hands':>11} {'aside':>5} {'collar':>6} "
          f"{'ankle':>5} spike, at the seam")
    for name, r in rows.items():
        print(f"{name:18} {r['native_speed']:5.2f} {r['ground_share']:5.2f} {r['max_stance_slide'] * 100:5.2f}cm"
              f" {r['lowest_sole'] * 100:5.2f}cm {r['max_stance_hover'] * 100:5.2f}cm {r['knee']:.3f}"
              f" {r['clearance'] * 100:4.1f}cm {r['skim'] * 100:4.1f}cm {r['twist']:5.1f} {r['pelvis_swing']:6.1f}"
              f" {r['pelvis_mean']:4.1f} {r['right_lands']:5.2f}"
              f" {r['hand_back'] * 100:4.0f}..{r['hand_ahead'] * 100:3.0f}cm {r['hand_aside'] * 100:3.0f}cm"
              f" {r['collarbone']:6.1f} {r['ankle']:5.1f} {r['spike']:4.1f} {r['spike_at']}, {r['seam']:.1f}"
              f"{'' if r['ok'] else '  FAILS: ' + ', '.join(r['problems'])}")
    standing = measure_standing(sys.argv[1]) or 0.0
    hunched = standing > collarbones.MAX_TURN
    print(f"idle_sway: collarbones up to {standing:.1f} degrees from rest"
          f"{'  FAILS: shoulders are hunched' if hunched else ''}")
    sys.exit(0 if all(r["ok"] for r in rows.values()) and not hunched else 1)


if __name__ == "__main__":
    main()
