"""Knees, ankles and elbows of finished clips against what a body can do (plain Python + numpy, no Blender).

    python tools/animation/limb_checks.py assets/animation/*.glb [--clips a,b] [--json out.json]

Reads each glb at 60 frames a second, every frame, and fails a clip for a joint past its limit in
joint_limits.json. docs/animation/joint-limits.md says where the limits come from, joint_metrics.py how
each joint is measured. Every number is in degrees and counts up, so "knee back: -12" is a knee that keeps
12 degrees of bend at its straightest:
  knee back, fold, side      past straight; folded up; sideways, either way;
  ankle up, down, in, out    toward the shin; toes pointed; sole toward the other foot; sole away from it;
  elbow back, fold, side     as the knee;
  forearm roll               the forearm wrung about its own length.
In a death the ankle may fold up as far as dodge_math.ANKLE_LIMIT_FALLING: he no longer stands on it.

A clip that only moves some bones is checked for the joints it moves. A clip that is a change to a pose (a
flinch, the breath) is laid over the first frame of that body's own idle_sway first.

Known misses are in known_failures.json and work as in clip_checks.py: no worse, and out once they pass."""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import clip_checks as cc  # noqa: E402
import hold_checks as hc  # noqa: E402
import joint_metrics as jm  # noqa: E402

LIBRARY = os.path.join(cc.HERE, "..", "..", "assets", "animation")
CHECKS = {check: jm.LIMITS[check.replace(" ", "_") + "_deg"] for check in (
    "knee back", "knee fold", "knee side", "ankle up", "ankle down", "ankle in", "ankle out",
    "elbow back", "elbow fold", "elbow side", "forearm roll")}
# The bones that bend each joint, by the first word of its checks.
MOVERS = {"knee": ("UpperLeg", "LowerLeg"), "ankle": ("LowerLeg", "Foot"),
          "elbow": ("UpperArm", "LowerArm"), "forearm": ("LowerArm",)}


def limit_of(check, clip):
    return jm.LIMITS["ankle_up_falling_deg"] if check == "ankle up" and clip.startswith("death") else CHECKS[check]


def local_turns(rig, clip):
    """Every node's turn under its parent: frames x nodes x 3 x 3."""
    turns = clip.world[:, :, :3, :3]
    turns = turns / np.linalg.norm(turns, axis=2, keepdims=True)
    out = turns.copy()
    for node, parent in enumerate(rig.g.parent):
        if parent >= 0:
            out[:, node] = np.einsum("fji,fjk->fik", turns[:, parent], turns[:, node])
    return out


def lay_on(rig, clip, idle, before):
    """The clip's change on top of a standing pose, {bone: turn under its parent}. A flinch comes after the
    bone's own turn and its keys start from the rest pose; a breath (before) comes ahead of it, as it is."""
    g, change, rest = rig.g, local_turns(rig, clip), local_turns(rig, rig.rest)[0]
    moved = {ch["target"]["node"] for ch in clip.keys["channels"]}
    for node in g.order:
        stand, turn = idle.get(g.names[node], rest[node]), change[:, node]
        if node not in moved:
            turn = np.broadcast_to(stand, turn.shape)
        else:
            turn = turn @ stand if before else stand @ rest[node].T @ turn
        world = np.tile(np.eye(4), (len(turn), 1, 1))
        world[:, :3, :3] = turn
        world[:, :3, 3] = g.nodes[node].get("translation", (0.0, 0.0, 0.0))
        clip.world[:, node] = world if g.parent[node] < 0 else clip.world[:, g.parent[node]] @ world


def standing(path):
    """{bone: turn under its parent} on the first frame of the idle_sway that belongs to this library."""
    body = os.path.basename(path).split("_")[0]
    rig = cc.Rig(os.path.join(os.path.dirname(path), body + "_locomotion.glb"))
    return dict(zip(rig.g.names, local_turns(rig, hc.Clip(rig.g, rig.g.animation("idle_sway"), 0))[0]))


def angles(rig, clip, side):
    """{check: degrees on every frame} of one side of the body."""
    def read(source, *bones):
        return [(rig.place(source, side + b), rig.turn(source, side + b)) for b in bones]

    (hip, thigh), (knee, shin), (ankle, foot), (ball, _) = read(rig.rest, "UpperLeg", "LowerLeg", "Foot", "Toes")
    knee_rest = jm.rest_knee(side, thigh[0], hip[0], knee[0], ankle[0], ball[0])
    ankle_rest = jm.rest_ankle(side, knee[0], shin[0], ankle[0], foot[0], ball[0])
    (shoulder, upper), (elbow, lower), (wrist, _) = read(rig.rest, "UpperArm", "LowerArm", "Hand")
    elbow_rest = jm.rest_elbow(side, upper[0], shoulder[0], elbow[0], wrist[0])
    roll_rest = upper[0].T @ lower[0]

    (_, thigh), (knee, shin), (ankle, foot), (ball, _) = read(clip, "UpperLeg", "LowerLeg", "Foot", "Toes")
    (_, upper), (elbow, lower), (wrist, _) = read(clip, "UpperArm", "LowerArm", "Hand")
    out = []
    for f in range(len(clip.times)):
        bend, across = jm.hinge_angles(knee_rest, thigh[f], knee[f], ankle[f])
        up, tilt = jm.ankle_angles(ankle_rest, knee[f], shin[f], ankle[f], foot[f], ball[f])
        flex, aside = jm.hinge_angles(elbow_rest, upper[f], elbow[f], wrist[f])
        roll = jm.bone_roll(*jm.quaternion(roll_rest.T @ upper[f].T @ lower[f]))
        out.append((-bend, bend, abs(across), up, -up, tilt, -tilt, -flex, flex, abs(aside), abs(roll)))
    return dict(zip(CHECKS, np.array(out).T))


def check_clip(rig, name, info, idle=None):
    """The rows of one clip, as clip_checks.py has them: the worst frame of every joint that it moves."""
    keys = rig.g.animation(name)
    clip = hc.Clip(rig.g, keys, cc.FPS)
    clip.keys = keys
    if info.get("additive"):
        lay_on(rig, clip, idle, before="lags" in info)
    moved = {rig.g.names[ch["target"]["node"]] for ch in keys["channels"]}
    rows = []
    for side in cc.SIDES:
        for check, track in angles(rig, clip, side).items():
            if not moved & {side + b for b in MOVERS[check.split()[0]]}:
                continue
            frame, limit = int(np.argmax(track)), limit_of(check, name)
            value = round(float(track[frame]), 2)
            rows.append(dict(clip=name, hand=side, check=check, value=value, limit=limit, bad=value > limit,
                             frame=frame, over=int((track > limit).sum()), frames=len(track),
                             what=f"frame {frame}, past it on {int((track > limit).sum())} of {len(track)}"))
    return rows


def check_file(path, only=()):
    """(rows, new faults, known faults, entries not needed any more) of one clip library."""
    rig = cc.Rig(path)
    with open(os.path.splitext(path)[0] + ".clips.json", encoding="utf-8") as fh:
        meta = json.load(fh)
    idle = standing(path) if any(m.get("additive") for m in meta.values()) else None
    rows = [r for a in rig.g.json["animations"] if not only or a["name"] in only
            for r in check_clip(rig, a["name"], meta.get(a["name"], {}), idle)]
    return (rows, *cc.sort_out(rows, cc.load_known(), rig.kit))


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("glb", nargs="+")
    p.add_argument("--clips", default="", help="only these clips (comma separated)")
    p.add_argument("--json", help="write every measured row here")
    a = p.parse_args(argv)
    failed, every = False, {}
    for path in a.glb:
        rows, new, old, spent = check_file(path, a.clips.split(",") if a.clips else ())
        every[os.path.basename(path)] = rows
        failed = failed or bool(new or spent or not rows)
        print(f"{os.path.basename(path)}: {len({r['clip'] for r in rows})} clips, {len(new)} new faults,"
              f" {len(old)} known, {len(spent)} mended")
        for title, listed in (("OVER", new), ("known", old)):
            for row in listed:
                print(f"  {title}: {cc.line(row)}")
        for k in spent:
            print(f"  passes now, delete it from known_failures.json: {k['clip']} {k['hand']} {k['check']}")
    if a.json:
        with open(a.json, "w", encoding="utf-8") as fh:
            json.dump(every, fh, indent=1)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
