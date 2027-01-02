"""Hand and joint limits over finished clips (plain Python + numpy, no Blender).

    python tools/animation/clip_checks.py CLIPS.glb [--clips a,b] [--setup axe2h] [--json out.json]

Reads the glb the game or the kit sampler loads, at 60 frames a second, and fails a clip for any of these
(spec 0004 section 5b, issue #89; the limits are in joint_limits.json, the measures in joint_metrics.py):
  wrist       flexion or deviation past 10 degrees in a stand, walk or run hold, for a hand that holds a
              weapon, shield or focus; past 70 degrees in every other clip and for a free hand;
  grip        the palm more than 2.0 cm from the surface of what the hand holds, on every frame it
              holds it (hold_spec.json "grips" says which hand, and when);
  angle       a fist's handle too far off the knuckle line to wrap, in a hold;
  butt        the one-handed axe held at another place along its haft than spec 0004 section 5 says;
  collarbone  turned less than 5 degrees in a clip where that side's hand rises above it.

What a clip holds: a game kit (warrior.glb ...) is known by its file name, and its idle, walk and run are
holds. In any other file the clip's suffix says it, as in hold_checks.py; --setup names it for the rest.

Shipped clips that already fail are listed in known_failures.json with their issue. They are printed
and let through only while they get no worse. An entry that is not needed any more also fails the run,
so the list can only shrink."""
import argparse
import fnmatch
import json
import math
import os
import re
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import grip_math  # noqa: E402
import hold_checks as hc  # noqa: E402
import joint_metrics as jm  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SKILLS = os.path.join(HERE, "..", "..", "data", "skills")
KNOWN = os.path.join(HERE, "known_failures.json")
FPS = 60
SIDES = ("Left", "Right")
WRIST_LIMIT = jm.LIMITS["strike_wrist_deg"]
# M 2026-12-21: a hand holding a weapon keeps its wrist in line with the forearm
HOLD_WRIST_LIMIT = jm.LIMITS["hold_wrist_deg"]
GRIP_LIMIT = grip_math.GRIP_LIMIT
COLLARBONE_MIN = jm.LIMITS["raised_hand_collarbone_deg"]
UNITS = {"grip": "cm", "butt": "cm"}


def load_spec():
    with open(os.path.join(HERE, "hold_spec.json"), encoding="utf-8") as fh:
        return json.load(fh)


def load_known():
    with open(KNOWN, encoding="utf-8") as fh:
        return json.load(fh)["failures"]


def source_fists(spec=None):
    """{clip suffix: [(hand, weapon object)]} of every hand that closes round a handle in the source holds."""
    out = {}
    for setup in (spec or load_spec())["setups"].values():
        fists = [(g["hand"], g["items"][-1]) for g in setup["grips"]
                 if g["kind"] in ("fist", "baton") and "when" not in g]
        out.update({suffix: fists for suffix in setup["suffix"]})
    return out


def contact_time(kit, clip):
    """Seconds from the clip's start to the hit or the release, from data/skills; None when no skill plays it."""
    for name in sorted(os.listdir(SKILLS)):
        if name.endswith(".tres"):
            with open(os.path.join(SKILLS, name), encoding="utf-8") as fh:
                keys = dict(re.findall(r'^(\w+) = &?"?([^"\n]*)"?$', fh.read(), re.M))
            if keys.get("character") == kit and keys.get("animation") == clip:
                return float(keys.get("clip_contact_time") or keys.get("contact_time") or 0) or None
    return None


def held_in(clip, kit, spec, setup=""):
    """(setup name or None, is it a hold) of a clip."""
    found, gait = hc.classify(clip, spec)
    if setup:
        return setup, bool(found and gait)
    for name, s in spec["setups"].items():
        if s["kit"] == kit:
            return name, gait is not None
    if found:
        return found, gait is not None
    for name, s in spec["setups"].items():
        if any(fnmatch.fnmatchcase(clip, pattern) for pattern in s["strikes"]):
            return name, False
    return None, False


class Rig:
    """One glb: its rest hands and, per item, the triangles and the haft in the item's own space."""

    def __init__(self, path):
        self.g = hc.Gltf(path)
        self.kit = os.path.splitext(os.path.basename(path))[0]
        self.rest = hc.Clip(self.g, None, FPS)
        self.hero = hc.Hero(self.g, self.rest)
        self.hands = {}
        for side in SIDES:
            elbow, fore, wrist, hand = (x[0] for x in self.arm(self.rest, side))
            self.hands[side] = jm.rest_hand(side, elbow, fore, wrist, hand,
                                            [self.place(self.rest, side + k)[0] for k in jm.KNUCKLES])
        self._items = {}

    def place(self, clip, bone):
        return clip.pos(self.g.index[bone])

    def turn(self, clip, bone):
        m = clip.world[:, self.g.index[bone], :3, :3]
        return m / np.linalg.norm(m, axis=1, keepdims=True)

    def arm(self, clip, side):
        return (self.place(clip, side + "LowerArm"), self.turn(clip, side + "LowerArm"),
                self.place(clip, side + "Hand"), self.turn(clip, side + "Hand"))

    def item(self, names):
        """The node of the first of these items that the file has, or None."""
        return next((self.g.index[n] for n in names if n in self.g.index), None)

    def shape(self, node):
        """(vertices, triangles, (butt, direction to the head)) of an item."""
        if node not in self._items:
            points, corners = [], []
            for prim in self.g.json["meshes"][self.g.nodes[node]["mesh"]]["primitives"]:
                p = self.g.accessor(prim["attributes"]["POSITION"])
                order = self.g.accessor(prim["indices"])[:, 0].astype(int) if "indices" in prim else np.arange(len(p))
                points.append(p)
                corners.append(p[order].reshape(-1, 3, 3))
            self._items[node] = [np.concatenate(points), np.concatenate(corners), None]
        return self._items[node]

    def haft(self, node):
        shape = self.shape(node)
        if shape[2] is None:
            at, axis, _ = grip_math.haft_line(shape[0])
            shape[2] = (at + axis * ((shape[0] - at) @ axis).min(), axis)
        return shape[2]


def cast_window(rig, clip, name, grip, setup):
    """Frames of a cast that need the second hand: from the frame the staff's head is furthest back, when
    it starts forward, to the contact (to the clip's end when no skill says when that is)."""
    contact = contact_time(rig.kit, name)
    last = len(clip.times) - 1 if contact is None else min(len(clip.times) - 1, round(contact * FPS))
    node = rig.item(grip["items"])
    near = jm.palm_centre(rig.place(clip, "RightHand"), rig.place(clip, "RightMiddleProximal"))
    _, head = hc.weapon_axis(rig.g, clip, node, near, setup.get("weapon_end", "far"))
    ahead = head[:last + 1] @ rig.hero.fwd
    return range(int(ahead.argmin()), last + 1)


def grip_rows(rig, clip, name, grip, setup, hold):
    """[(check, value, limit, what)] of one hand on one item over the frames that it holds it."""
    frames = range(len(clip.times))
    if grip["kind"] == "strapped":
        return []
    if grip.get("when") == "cast":
        if hold or name == "dodge":
            return []
        frames = cast_window(rig, clip, name, grip, setup)
    node, side = rig.item(grip["items"]), grip["hand"]
    if node is None:
        return [("grip", math.inf, GRIP_LIMIT, f"{grip['items'][0]} is not in the file")]
    triangles = rig.shape(node)[1]
    low_end, high_end, _ = hc.haft_line(rig.g, node)
    long_axis = high_end - low_end
    _, _, wrists, turns = rig.arm(clip, side)
    middles = rig.place(clip, side + "MiddleProximal")
    gaps, seats, angles = [], [], []
    for f in frames:
        inv = np.linalg.inv(clip.world[f, node])
        gaps.append(jm.surface_gap(inv[:3, :3] @ jm.palm_point(rig.hands[side], wrists[f], turns[f]) + inv[:3, 3],
                                   triangles) * 100)
        centre = inv[:3, :3] @ jm.palm_centre(wrists[f], middles[f]) + inv[:3, 3]
        if "from_butt_cm" in grip:
            butt, axis = rig.haft(node)
            seats.append(float((centre - butt) @ axis) * 100)
        knuckle_line = inv[:3, :3] @ turns[f] @ rig.hands[side].knuckle_line
        angles.append(grip_math.handle_diag(long_axis, knuckle_line, np.zeros(3)))
    worst = int(np.argmax(gaps))
    out = [("grip", gaps[worst], GRIP_LIMIT, f"palm off {grip['items'][0]} at {frames[worst] / FPS:.2f} s")]
    if hold and grip["kind"] == "fist":
        out.append(("angle", max(angles), grip_math.WRAP_MAX_DIAG + grip_math.DIAG_SLACK,
                    "handle off the knuckle line"))
    if seats:
        low, high = grip["from_butt_cm"]["hold" if hold else "strike"]
        off = max(seats, key=lambda s: max(low - s, s - high))
        out.append(("butt", max(low - off, off - high, 0.0), 0.0,
                    f"hand {off:.1f} cm from the butt, wanted {low} to {high}"))
    return out


def joint_rows(rig, clip, side, limit):
    """[(check, value, limit, what)] of one arm's wrist and collarbone."""
    wrist = [jm.wrist_angles(rig.hands[side], *(x[f] for x in rig.arm(clip, side))) for f in range(len(clip.times))]
    flex, dev = (max(abs(w[i]) for w in wrist) for i in (0, 1))
    out = [("wrist", max(flex, dev), limit, f"flexion {flex:.1f}, deviation {dev:.1f}")]
    height = (rig.place(clip, side + "Hand") - rig.place(clip, side + "Shoulder")) @ rig.hero.up
    if height.max() > 0:
        def local(c):
            return np.einsum("fji,fjk->fik", rig.turn(c, "UpperChest"), rig.turn(c, side + "Shoulder"))
        rest = local(rig.rest)[0]
        turned = max(jm.turn_from_rest(rest, now) for now in local(clip))
        out.append(("collarbone", turned, COLLARBONE_MIN, f"hand rises {height.max() * 100:.0f} cm above it"))
    return out


def over(check, value, limit):
    """Is this value outside its limit?"""
    return value < limit if check == "collarbone" else value > limit


def check_clip(rig, name, spec, setup=""):
    """Every measured row of one clip: dicts with clip, hand, check, value, limit, what and bad."""
    clip = hc.Clip(rig.g, rig.g.animation(name), FPS)
    held, hold = held_in(name, rig.kit, spec, setup)
    grips = spec["setups"][held]["grips"] if held else []
    rows = []
    for side in SIDES:
        holding = hold and any(g["hand"] == side and "when" not in g for g in grips)
        rows += [(side, *r) for r in joint_rows(rig, clip, side, HOLD_WRIST_LIMIT if holding else WRIST_LIMIT)]
    for grip in grips:
        rows += [(grip["hand"], *r) for r in grip_rows(rig, clip, name, grip, spec["setups"][held], hold)]
    rows = [(side, check, round(float(value), 2), limit, what) for side, check, value, limit, what in rows]
    return [dict(clip=name, hand=side, check=check, value=value, limit=limit, what=what,
                 bad=over(check, value, limit)) for side, check, value, limit, what in rows]


def sort_out(rows, known, kit):
    """(new faults, known faults, entries that are not needed any more) of the rows of one file."""
    def entry(row):
        return next((k for k in known if fnmatch.fnmatchcase(kit, k["file"])
                     and fnmatch.fnmatchcase(row["clip"], k["clip"])
                     and (k["hand"], k["check"]) == (row["hand"], row["check"])), None)

    new, old, spent = [], [], []
    for row in rows:
        k = entry(row)
        if row["bad"]:
            worse = k is None or over(row["check"], row["value"], k["worst"])
            (new if worse else old).append(dict(row, issue=k["issue"] if k else None))
        elif k is not None and "*" not in k["clip"]:
            spent.append(k)
    return new, old, spent


def line(row):
    unit, side = UNITS.get(row["check"], "deg"), "at least" if row["check"] == "collarbone" else "at most"
    return (f"{row['clip']} {row['hand']} {row['check']}: {row['value']:.2f} {unit} "
            f"({side} {row['limit']:g}), {row['what']}"
            + (f" (#{row['issue']})" if row.get("issue") else ""))


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("glb")
    p.add_argument("--clips", default="", help="only these clips (comma separated)")
    p.add_argument("--setup", default="", help="what the clips hold: a setup's name in hold_spec.json")
    p.add_argument("--json", help="write every measured row here")
    a = p.parse_args([x for x in (sys.argv[1:] if argv is None else argv) if x != "--"])
    if a.glb.endswith(".blend"):
        p.error("export the clips to a .glb first: this check reads what the game loads")
    spec, rig = load_spec(), Rig(a.glb)
    names = [x["name"] for x in rig.g.json.get("animations", []) if not x["name"].startswith("grip_")]
    wanted = a.clips.split(",") if a.clips else names
    if set(wanted) - set(names):
        p.error("not in the file: " + ", ".join(sorted(set(wanted) - set(names))))
    rows = [r for name in wanted for r in check_clip(rig, name, spec, a.setup)]
    if a.json:
        with open(a.json, "w", encoding="utf-8") as fh:
            json.dump(rows, fh, indent=1)
    for row in rows:
        print("OVER " if row["bad"] else "  ok ", line(row))
    new, old, spent = sort_out(rows, load_known(), rig.kit)
    if old:
        print("KNOWN FAILURES, no worse than listed:", *map(line, old), sep="\n  ")
    if spent:
        print("KNOWN FAILURES THAT PASS NOW, delete them from known_failures.json:", *spent, sep="\n  ")
    print("OVER LIMIT:" if new else "nothing new over its limit", *map(line, new), sep="\n  ")
    return 1 if new or spent else 0


if __name__ == "__main__":
    sys.exit(main())
