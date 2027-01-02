"""Measures the chaser's oar in the finished glbs: the strike against spec 0007 and the hold in every loop.

    python tools/animation/check_strike.py sluagh_attacks.glb sluagh_locomotion.glb

Needs numpy, no Blender. Prints each number beside what it has to be, and exits with 1 when one is wrong.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_locomotion as cl  # noqa: E402
import glb_clips  # noqa: E402
import oar_hold as oh  # noqa: E402
import plant_feet as pf  # noqa: E402
from make_oar import BLADE, GRIP, LENGTH  # noqa: E402

FPS = 60
CLIP, IDLE = "sluagh_strike", "sluagh_idle"
HEAD_TOP = 0.13  # metres from the Head joint to the top of the skull
RAISED = 0.6  # metres of the tip above the head, from RAISED_BY until RAISED_UNTIL
RAISED_BY, RAISED_UNTIL = 0.20, 0.48
REACH = (2.0, 2.4)  # metres of the tip ahead of the body's middle on the contact frame
LOW = 0.12  # metres: how near the floor the tip is then
SPENT = 0.6  # seconds after the contact that the blade stays below the waist
FOOT_SLIDE = 0.01
GAP = 0.02  # metres between a palm and the shaft
CARRY_BEND = 10.0  # degrees between forearm and hand while the oar is carried
MAX_TURN = 2000.0  # degrees a second of any joint against its parent: above it a joint flips
MAX_AWAY = 110.0  # degrees of any arm joint from its turn in the carry, so that a broken-off blow blends the short way
MAX_APART = 45.0  # degrees of any right arm joint in a loop from its turn in the idle: loops blend without a whirl
LEGS_APART = 0.06  # metres between the middle lines of the two legs, and between the soles' middle lines


def oar(clip, grip, frame):
    """(middle of the right fist, direction to the blade) on a frame, Z up, facing -Y."""
    turn, place = clip.world("RightHand", frame)
    x, y, z, w = grip["quaternion"]
    p = grip["position"]
    # the hand bone's own axes are glTF's: world() has already turned them, so turn the offsets the same way
    offset, blade = (p[0], -p[2], p[1]), pf.qrotate((w, x, -z, y), (0.0, 0.0, 1.0))
    return pf.add(place, pf.qrotate(turn, offset)), pf.qrotate(turn, blade)


def point(held, along):
    """The point of the oar `along` metres from the middle of the right fist toward the blade."""
    return pf.add(held[0], pf.mul(held[1], along))


def hands(clip, grip):
    """{side: (most wrist bend in degrees, most gap in metres between palm and shaft)} over a clip."""
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "oar_grip.json")) as fh:
        lean = json.load(fh)["lean"]
    rest = {b: clip.world(b, None)[1] for b in clip.nodes if b[:4] in ("Left", "Righ")}
    out = {}
    for side in oh.SIDES:
        fist = oh.Grip(rest, side, lean[side.lower()])
        arm = pf.unit(pf.sub(rest[side + "Hand"], rest[side + "LowerArm"]))
        bend, gap = 0.0, 0.0
        for f in range(clip.frames):
            held = oar(clip, grip, f)
            turn, wrist = clip.world(side + "Hand", f)
            turn = pf.qmul(turn, pf.qinv(clip.world(side + "Hand", None)[0]))
            now = pf.unit(pf.sub(wrist, clip.world(side + "LowerArm", f)[1]))
            bend = max(bend, math.degrees(math.acos(min(1.0, pf.dot(pf.qrotate(turn, arm), now)))))
            skin = pf.sub(pf.add(wrist, pf.qrotate(turn, tuple(fist.skin - fist.wrist))), held[0])
            off = pf.length(pf.sub(skin, pf.mul(held[1], pf.dot(skin, held[1]))))
            gap = max(gap, abs(off - oh.RADIUS))
        out[side] = bend, gap
    return out


def slide(clip, plants):
    """The furthest any ball of a foot moves over the floor while that foot is planted, in metres."""
    worst = 0.0
    for side, windows in plants.items():
        for start, end in windows:
            places = [clip.world(side.capitalize() + "Toes", f)[1]
                      for f in range(math.ceil(start * FPS - 0.01), math.floor(end * FPS + 0.01) + 1)]
            worst = max(worst, max(pf.length(pf.sub(a, places[0])) for a in places))
    return worst


def local_turns(clip, bone):
    """The turns of a bone under its parent, one per frame."""
    node = clip.nodes[bone]
    turns = [clip.world(node, f)[0] for f in range(clip.frames)]
    if node in clip.parent:
        turns = [pf.qmul(pf.qinv(clip.world(clip.parent[node], f)[0]), q) for f, q in enumerate(turns)]
    return turns


def angle(a, b):
    """Degrees between two turns."""
    return math.degrees(pf.length(pf.rotation_vector(pf.qmul(pf.qinv(a), b))))


def joint_turns(clip):
    """(fastest turn of any joint in degrees a second, furthest any arm joint gets from its first frame in degrees)."""
    fastest, furthest = 0.0, 0.0
    for bone in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head") + tuple(s + b for s in oh.SIDES for b in (
            "Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Toes")):
        turns = local_turns(clip, bone)
        fastest = max([fastest] + [angle(a, b) * FPS for a, b in zip(turns, turns[1:])])
        if "Arm" in bone or "Hand" in bone:
            furthest = max([furthest] + [angle(turns[0], q) for q in turns])
    return fastest, furthest


def from_idle(clip, idle):
    """The furthest any joint of the right arm is from its turn on the idle's first frame, in degrees."""
    return max(angle(local_turns(idle, b)[0], q)
               for b in ("RightUpperArm", "RightLowerArm", "RightHand") for q in local_turns(clip, b))


def legs_apart(clip):
    """The least distance in metres between the left and the right leg of a clip, knees to toes, as middle lines."""
    least = math.inf
    steps = [i / 8 for i in range(9)]
    for f in range(clip.frames):
        lines = []
        for side in oh.SIDES:
            knee, ankle, ball = (clip.world(side + b, f)[1] for b in ("LowerLeg", "Foot", "Toes"))
            tip = pf.add(ball, pf.mul(pf.sub(ball, ankle), 0.5))
            lines.append([tuple(pf.mix(a, b, u) for a, b in zip(p, q))
                          for p, q in ((knee, ankle), (ankle, tip)) for u in steps])
        least = min(least, min(pf.length(pf.sub(a, b)) for a in lines[0] for b in lines[1]))
    return least


def carried(path):
    """{loop: {"bend", "gap", "apart", "away"}}: most wrist bend, most gap between palm and shaft, least space between
    the legs, furthest turn of a right arm joint from the idle."""
    doc, buffer = glb_clips.read_glb(path)
    with open(os.path.splitext(path)[0] + ".clips.json") as fh:
        meta = json.load(fh)
    out, idle = {}, cl.Clip(doc, buffer, IDLE)
    for name, entry in sorted(meta.items()):
        clip = cl.Clip(doc, buffer, name)
        grips = hands(clip, entry["weapon_grip"])
        out[name] = {"bend": max(b for b, _ in grips.values()), "gap": max(g for _, g in grips.values()),
                     "apart": legs_apart(clip), "away": from_idle(clip, idle)}
        out[name]["ok"] = (out[name]["bend"] <= CARRY_BEND and out[name]["gap"] <= GAP
                           and out[name]["apart"] >= LEGS_APART and out[name]["away"] <= MAX_APART)
    return out


def measure(path, name=CLIP):
    """[(what, value, unit, needed, fine)] of the strike in this library."""
    doc, buffer = glb_clips.read_glb(path)
    with open(os.path.splitext(path)[0] + ".clips.json") as fh:
        meta = json.load(fh)[name]
    clip, grip = cl.Clip(doc, buffer, name), meta["weapon_grip"]
    contact = round(meta["events"]["contact"] * FPS)
    tips, over, waist, low = [], [], [], []
    for f in range(clip.frames):
        held = oar(clip, grip, f)
        turn, head = clip.world("Head", f)
        turn = pf.qmul(turn, pf.qinv(clip.world("Head", None)[0]))
        top = pf.add(head, pf.qrotate(turn, (0.0, 0.0, HEAD_TOP)))[2]
        tips.append(point(held, LENGTH - GRIP))
        over.append(tips[-1][2] - max(top, head[2]))
        neck = point(held, BLADE[0][0] - GRIP)
        waist.append(clip.world("Spine", f)[1][2] - max(tips[-1][2], neck[2]))
        low.append(min(tips[-1][2], point(held, -GRIP)[2]))
    speed = [pf.length(pf.sub(b, a)) * FPS for a, b in zip(tips, tips[1:])]
    first, last = round(RAISED_BY * FPS), round(RAISED_UNTIL * FPS)
    tip = tips[contact]
    bends = hands(clip, grip)
    planted = slide(clip, meta["plants"])
    knee = clip.straightest_knee()
    fastest, furthest = joint_turns(clip)
    rows = [
        ("tip above the head at 0.20 s", over[first], "m", f">= {RAISED}", over[first] >= RAISED),
        ("least of it from 0.20 to 0.48 s", min(over[first:last + 1]), "m", f">= {RAISED}",
         min(over[first:last + 1]) >= RAISED),
        ("tip ahead of the middle at contact", -tip[1], "m", "2.0 to 2.4", REACH[0] <= -tip[1] <= REACH[1]),
        ("tip off the centre line at contact", abs(tip[0]), "m", "<= 0.15", abs(tip[0]) <= 0.15),
        ("tip above the floor at contact", tip[2], "m", f"0 to {LOW}", -0.02 <= tip[2] <= LOW),
        ("lowest point of the oar", min(low), "m", ">= -0.03", min(low) >= -0.03),
        ("speed of the tip into the contact", speed[contact - 1], "m/s", "the fastest 0.1 s",
         max(speed) == max(speed[contact - 6:contact])),
        ("speed of the tip one frame later", speed[contact], "m/s", "< 1/5 of it", speed[contact] < speed[contact - 1] / 5),
        ("blade below the waist until 1.2 s", min(waist[contact:contact + round(SPENT * FPS) + 1]), "m", "> 0",
         min(waist[contact:contact + round(SPENT * FPS) + 1]) > 0),
        ("planted feet move", planted * 100, "cm", f"<= {FOOT_SLIDE * 100:.0f}", planted <= FOOT_SLIDE),
        ("straightest leg", knee, "", f"<= {cl.MAX_KNEE}", knee <= cl.MAX_KNEE),
        ("palms off the shaft", max(g for _, g in bends.values()) * 100, "cm", f"<= {GAP * 100:.0f}",
         max(g for _, g in bends.values()) <= GAP),
        ("fastest joint", fastest, "d/s", f"<= {MAX_TURN:.0f}", fastest <= MAX_TURN),
        ("arm joint furthest from the carry", furthest, "deg", f"<= {MAX_AWAY:.0f}", furthest <= MAX_AWAY),
    ]
    return rows, bends


def main():
    rows, bends = measure(sys.argv[1])
    fine = all(r[-1] for r in rows)
    for what, value, unit, need, ok in rows:
        print(f"{what:36} {value:8.3f} {unit:4} needs {need}{'' if ok else '   FAILS'}")
    print("most wrist bend: " + ", ".join(f"{side} {b:.0f} degrees" for side, (b, _) in bends.items()))
    for name, r in (carried(sys.argv[2]) if len(sys.argv) > 2 else {}).items():
        fine = fine and r["ok"]
        print(f"{name:18} wrists bend {r['bend']:4.1f} deg (limit {CARRY_BEND:.0f}), palms {r['gap'] * 1000:3.1f} mm off,"
              f" legs {r['apart'] * 100:4.1f} cm apart, right arm {r['away']:3.0f} deg off the idle{'' if r['ok'] else '   FAILS'}")
    sys.exit(0 if fine else 1)


if __name__ == "__main__":
    main()
