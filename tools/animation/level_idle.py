"""Stands the hero's approved idle on the ground (issue #417; plain Python).

    python tools/animation/level_idle.py hero_locomotion.glb out.glb

The captured idle_sway held both feet 2 to 3 cm lower than the rest pose does, toes first. This bends the
legs until both soles lie flat on it (hit_motion.level_feet); hips, trunk, head and arms keep every key.
The other clips of the file are not touched. Running it on a clip that already stands changes nothing.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb_clips  # noqa: E402
import hit_motion as hm  # noqa: E402
import key_dodges as kd  # noqa: E402
from fit_clip import at, tracks  # noqa: E402
from split_breath import add_floats  # noqa: E402

NAME = "idle_sway"
Z_UP = hm.axis_angle((1.0, 0.0, 0.0), 1.5707963267948966)  # glTF stands along Y and faces +Z


def wxyz(q):
    return (q[3], q[0], q[1], q[2])


def xyzw(q):
    return (q[1], q[2], q[3], q[0])


def skeleton(rig):
    """A key_dodges.Rig as hit_motion wants it: the same bones, with the root turned upright."""
    bones = []
    for name in rig.order:
        parent = rig.parent[name]
        spot, turn = tuple(rig.offset[name]), wxyz(rig.rest[name])
        if parent is None:
            spot, turn = hm.rot(Z_UP, spot), hm.qmul(Z_UP, turn)
        bones.append((name, parent, spot, turn))
    return hm.Skeleton(bones)


def level(path):
    """The (doc, buffer) pair of a library, with its idle on the ground."""
    doc, buffer = glb_clips.read_glb(path)
    sk = skeleton(kd.Rig(kd.Glb(path)))
    clip = next(a for a in doc["animations"] if a["name"] == NAME)
    times, old = tracks(doc, buffer, clip)
    above = sk.parent["Hips"]
    base, frame = sk.rest[above] if above else ((0.0, 0.0, 0.0), Z_UP)
    poses = []
    for t in times:
        pose = {"q": {}, "hips": hm.add(base, hm.rot(frame, at(old["Hips", "translation"], t, False)))}
        for bone, path in old:
            if path == "rotation" and sk.parent.get(bone):  # all but the root, which never turns
                pose["q"][bone] = hm.qmul(hm.qinv(sk.rest_q[bone]), wxyz(at(old[bone, path], t, True)))
        poses.append(pose)
    poses = hm.level_feet(sk, poses)
    clock = add_floats(doc, buffer, [(t,) for t in times], "SCALAR")
    nodes = doc["nodes"]
    for channel in clip["channels"]:
        bone, path = nodes[channel["target"]["node"]]["name"], channel["target"]["path"]
        if path == "rotation" and bone in hm.LEGS:
            rows = [xyzw(hm.qmul(sk.rest_q[bone], p["q"][bone])) for p in poses]
            for i in range(1, len(rows)):  # the short way from key to key
                if sum(a * b for a, b in zip(rows[i - 1], rows[i])) < 0:
                    rows[i] = tuple(-x for x in rows[i])
        else:
            continue
        clip["samplers"][channel["sampler"]] = {
            "input": clock, "output": add_floats(doc, buffer, rows, "VEC4"), "interpolation": "LINEAR"}
    return doc, buffer


def main():
    glb_clips.write_glb(sys.argv[2], *level(sys.argv[1]))


if __name__ == "__main__":
    main()
