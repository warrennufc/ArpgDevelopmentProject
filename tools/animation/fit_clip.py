"""Carries finished clips from one hero's skeleton to another's (plain Python).

    python tools/animation/fit_clip.py hero_locomotion.glb out.glb --body emberfall_shieldmaiden_merged.glb \
        --clips idle_sway,breath

The two heroes have the same bones, but not the same rest pose: hers are shorter, start elsewhere and are rolled
differently about their own length (her toes by 81 degrees). Keys count from the rest pose, so his keys played on
her bend her the wrong way. The captured runs and walks are retargeted onto her from their sources. The standing
idle can't be: M approved it key by key, and its breath was split from it. This tool gives her the same pose instead:

- trunk, head and feet make the same turn from the rest pose, seen from outside; arms and hands point the same way,
  and the fingers keep their curl;
- the hips travel in proportion to the legs, and each foot stands where his does, in proportion too. The legs are
  solved onto them, so a planted foot stays as still as his;
- a clip that is laid on top of others (breath) keeps its turns, seen from outside.

Keys stay at their old times. The clips.json beside the source is copied for the clips that are named.
"""
import argparse
import json
import math
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dodge_math as dm  # noqa: E402
import glb_clips  # noqa: E402
import key_dodges as kd  # noqa: E402
from split_breath import add_floats  # noqa: E402

SAME = (0.0, 0.0, 0.0, 1.0)
AIMED = {"UpperArm": "LowerArm", "LowerArm": "Hand", "Hand": "MiddleProximal",
         "UpperLeg": "LowerLeg", "LowerLeg": "Foot"}  # a limb that has to point the same way: the joint it points at


class Fit:
    """From rig `old` to rig `new` (key_dodges.Rig)."""

    def __init__(self, old, new):
        self.old, self.new = old, new
        self.was, self.now = (r.place({}, r.offset["Hips"]) for r in (old, new))
        self.scale = self._leg(new) / self._leg(old)
        self.aim = {}
        for bone in new.order:
            side, part = next(((s, bone[len(s):]) for s in kd.SIDES if bone.startswith(s)), ("", bone))
            turn = SAME
            if side and part in AIMED:
                ways = [dm.sub(w[side + AIMED[part]][0], w[bone][0]) for w in (self.now, self.was)]
                turn = dm.from_to(*ways)
            elif any(f in part for f in ("Thumb", "Index", "Middle", "Ring", "Little")):
                turn = self.aim[side + "Hand"]
            self.aim[bone] = turn

    @staticmethod
    def _leg(rig):
        return sum(dm.length(rig.offset["Left" + b]) for b in ("LowerLeg", "Foot"))

    def place(self, bone, at):
        """Where a joint of his at `at` belongs on her: as far from its rest place, in proportion."""
        return dm.add(self.now[bone][0], dm.mul(dm.sub(at, self.was[bone][0]), self.scale))

    def pose(self, rots, hips, bones):
        """(rotations, hips) of a whole pose. bones: those that get keys."""
        his = self.old.place(rots, hips or self.old.offset["Hips"])
        at = self.place("Hips", hips) if hips else self.new.offset["Hips"]
        turned, out, up = {}, {}, {}
        for bone in self.new.order:
            parent = self.new.parent[bone]
            above = turned.get(parent, SAME)
            if bone in bones:
                change = dm.qmul(his[bone][1], dm.qinv(self.was[bone][1]))
                turned[bone] = dm.qmul(change, dm.qmul(self.aim[bone], self.now[bone][1]))
                out[bone] = dm.qnorm(dm.qmul(dm.qinv(above), turned[bone]))
            else:
                turned[bone] = dm.qmul(above, self.new.rest[bone])
            up[bone] = above
        for side in kd.SIDES:
            if side + "UpperLeg" in bones:
                self._stand(out, at, his, side)
        return out, at if hips else None

    def _stand(self, pose, hips, his, side):
        """Solve one leg so that the foot is where his is, with the knee on the same side."""
        rig = self.new
        thigh, shin, foot = (side + b for b in ("UpperLeg", "LowerLeg", "Foot"))
        world = rig.place(pose, hips)
        flat, hip = world[foot][1], world[thigh][0]
        goal = self.place(foot, his[foot][0])
        pole = dm.sub(his[shin][0], dm.lerp(his[thigh][0], his[foot][0], 0.5))
        knee, ankle = dm.two_bone(hip, goal, pole, dm.length(rig.offset[shin]), dm.length(rig.offset[foot]))
        for bone, tip, to in ((thigh, shin, knee), (shin, foot, ankle)):
            world = rig.place(pose, hips)
            now, want = dm.sub(world[tip][0], world[bone][0]), dm.sub(to, world[bone][0])
            rig.set_world(pose, world, bone, dm.qmul(dm.from_to(now, want), world[bone][1]))
        rig.set_world(pose, rig.place(pose, hips), foot, flat)

    def layer(self, bone, turn):
        """A turn that is put before the bone's own rotation, in the frame of its parent."""
        parent = self.new.parent[bone]
        if parent is None:
            return turn
        frame = dm.qmul(self.aim[parent], self.now[parent][1])
        change = dm.qmul(dm.qinv(frame), self.was[parent][1])
        return dm.qnorm(dm.qmul(change, dm.qmul(turn, dm.qinv(change))))


def tracks(doc, buffer, clip):
    """(times of the busiest track, {(bone, path): function of a time}) of one animation."""
    glb = kd.Glb.__new__(kd.Glb)
    glb.json, glb.bin = doc, bytes(buffer)
    out, longest = {}, []
    for ch in clip["channels"]:
        s = clip["samplers"][ch["sampler"]]
        times, values = glb.floats(s["input"]), glb.floats(s["output"])
        longest = max(longest, times, key=len)
        out[doc["nodes"][ch["target"]["node"]]["name"], ch["target"]["path"]] = times, values
    return longest, out


def at(track, t, turns):
    times, values = track
    i = kd._find(times, t)
    j = min(i + 1, len(times) - 1)
    w = min(1.0, max(0.0, (t - times[i]) / (times[j] - times[i]))) if j > i else 0.0
    return (dm.slerp if turns else dm.lerp)(values[i], values[j], w)


def fit_clip(fit, source, target, name, additive=False):
    """Writes clip `name` of source into target, made for target's skeleton. Both are (doc, buffer) pairs."""
    clip = next(a for a in source[0]["animations"] if a["name"] == name)
    times, old = tracks(*source, clip)
    bones = {b for b, path in old if path == "rotation" and b in fit.new.offset}
    rows = []
    for t in times:
        rots = {b: at(old[b, "rotation"], t, True) for b in bones}
        hips = at(old["Hips", "translation"], t, False) if ("Hips", "translation") in old else None
        if additive:
            rows.append(({b: fit.layer(b, q) for b, q in rots.items()}, dm.mul(hips, fit.scale) if hips else None))
        else:
            rows.append(fit.pose(rots, hips, bones))
    doc, buffer = target
    nodes = {n.get("name"): i for i, n in enumerate(doc["nodes"])}
    clock = add_floats(doc, buffer, [(t,) for t in times], "SCALAR")
    made = {"name": name, "channels": [], "samplers": []}

    def track(bone, path, values, kind):
        made["samplers"].append({"input": clock, "output": add_floats(doc, buffer, values, kind),
                                 "interpolation": "LINEAR"})
        made["channels"].append({"sampler": len(made["samplers"]) - 1, "target": {"node": nodes[bone], "path": path}})

    for bone in sorted(bones, key=fit.new.order.index):
        values = [rows[0][0][bone]]
        for pose, _ in rows[1:]:
            q = pose[bone]
            values.append(q if sum(map(math.prod, zip(q, values[-1]))) >= 0 else tuple(-x for x in q))
        track(bone, "rotation", values, "VEC4")
    if rows[0][1]:
        track("Hips", "translation", [hips for _, hips in rows], "VEC3")
    doc["animations"] = [a for a in doc.get("animations", []) if a["name"] != name] + [made]


def skeleton(path):
    """A glb with a body's bones and one tiny skinned triangle, without clips: (doc, buffer)."""
    with tempfile.TemporaryDirectory() as work:
        bare = os.path.join(work, "bare.glb")
        kd.write_glb(bare, kd.Glb(path), {})
        return glb_clips.read_glb(bare)


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n", maxsplit=1)[0])
    p.add_argument("source")
    p.add_argument("out")
    p.add_argument("--body", required=True, help="glb of the hero to make the clips for")
    p.add_argument("--clips", required=True, help="comma-separated")
    p.add_argument("--onto", help="a glb made by this tool before, to keep the clips of")
    a = p.parse_args()
    source = glb_clips.read_glb(a.source)
    target = glb_clips.read_glb(a.onto) if a.onto else skeleton(a.body)
    fit = Fit(kd.Rig(kd.Glb(a.source)), kd.Rig(kd.Glb(a.body)))
    info_path = os.path.splitext(a.source)[0] + ".clips.json"
    info = json.load(open(info_path)) if os.path.exists(info_path) else {}
    names = a.clips.split(",")
    for name in names:
        fit_clip(fit, source, target, name, info.get(name, {}).get("additive", False))
    glb_clips.write_glb(a.out, *target)
    with open(os.path.splitext(a.out)[0] + ".clips.json", "w") as fh:
        json.dump({n: info[n] for n in names if n in info}, fh, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
