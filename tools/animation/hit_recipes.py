"""How each hero hit reaction is put together from captured motion. Blender-free: build_all() takes
the captures hit_reactions.py read out of Blender and returns finished poses and metadata.

Three kinds, each named after the side the hit came FROM:
- flinch_<side>_<a|b>: additive, trunk and arms only, 0.35-0.4 s. The legs never move.
- stagger_<side>: full body, in place, with the ground it covers in `root_travel`.
- death_<side>: full body, ends lying still.

Frame 0 of a clip is the pose the hero was in. Playback starts on frame 1, so the first frame the
player sees after the hit is already displaced (hit-stop is 0 ms).
"""
import math

import dodge_math as dm
import hit_motion as hm

FPS = 60
FROM = ("front", "back", "left", "right")
UPPER = hm.TRUNK + hm.ARMS


class Kit:
    """Everything the recipes read: skeleton, captures (lists of poses), skin points, foot swings.

    falls: changes to FALL for this body, from its tune file (shieldmaiden.json).

    The rest pose stands barefoot at height 0 and the boots' soles reach `sole` metres under that. Here the
    ground is at 0, so the whole body is that much higher; take it off again before a clip is written.
    """

    def __init__(self, data, falls=None):
        self.skin = {k: [tuple(p) for p in v] for k, v in data["skin"].items()}
        barefoot = hm.Skeleton(data["skeleton"])
        self.sole = -hm.lowest(barefoot.rest, self.skin, [s + b for s in hm.SIDES for b in ("Foot", "Toes")])[0]
        up = (0.0, 0.0, self.sole)
        self.sk = hm.Skeleton([(n, p, at if p else hm.add(at, up), q) for n, p, at, q in barefoot.bones])
        self.clips = {k: [{"q": {b: tuple(q) for b, q in p["q"].items()}, "hips": hm.add(p["hips"], up)} for p in v]
                      for k, v in data["clips"].items()}
        self.swings = {k: [tuple(r) for r in v] for k, v in data["swings"].items()}
        for name in ("death", "land_crouch"):
            self.clips[name] = [hm.within_limits(hm.spread_bend(self.sk, p)) for p in self.clips[name]]
        self.idle = hm.level_feet(self.sk, self.clips["idle"][:1])[0]
        self.size = dm.size(sum(hm.leg_length(self.sk, "Left")))
        self.falls = {side: {**keys, **(falls or {}).get(side, {})} for side, keys in FALL.items()}


# --- flinch ------------------------------------------------------------------------------------
# How far into the full deflection the body is on frames 0, 1, 2...: the captures start at their
# peak (the actor was hit on frame 0), so this is the only shaping the attack gets.
ATTACK = ((0, 0.0), (1, 0.42), (2, 0.78), (3, 0.96), (4, 1.0))
# Variation a: the chest takes it (UAL1 Hit_Chest). b: the head takes it (Hit_Head), with some of
# the chest hit under it, because the capture alone moves the head only 10 cm (5 px in game), and
# the arms flung wider.
FLUNG = {"Neck": 0.9, "Head": 0.75, "LeftUpperArm": 1.5, "RightUpperArm": 1.5}
FLINCH = {
    "a": {"parts": (("hit_chest", 1.25, {"Head": 0.9}),), "length": 24},
    "b": {"parts": (("hit_head", 0.9, {}), ("hit_chest", 0.8, FLUNG)), "length": 22},
}
# Frames each part trails the chest by, so the hit travels out through the body.
LAG = {"Neck": 1.0, "Head": 1.5, "UpperArm": 1.0, "LowerArm": 2.0, "Hand": 2.5}


def arm_of(side):
    return [side + b for b in ("Shoulder", "UpperArm", "LowerArm", "Hand")]


def lag_of(bone):
    for k, v in LAG.items():
        if bone.endswith(k):
            return v
    return 0.0


def flinch(kit, side, variant):
    """A list of {bone: additive turn}, frame 0 = nothing."""
    sk, spec = kit.sk, FLINCH[variant]
    n = spec["length"]
    peak = ATTACK[-1][0]
    full = []  # the capture's own decay, re-timed to fill the clip
    for f in range(n + 1):
        pose = kit.idle
        # half the capture's recovery is over a third of the way in, so the hit reads as a snap
        back = hm.curve(((peak - 1, 0.0), (peak + 5, 0.45), (n, 1.0)), f)
        for name, gain, gains in spec["parts"]:
            clip = kit.clips[name]
            src = (len(clip) - 1) * back
            pose = hm.reaimed(sk, pose, clip[-1], hm.sample(clip, src), hm.AIM[side], gain, gains, UPPER)
        full.append(hm.additive(kit.idle, hm.within_limits(pose), UPPER))
    out = []
    for f in range(n + 1):
        frame = {}
        for b in UPPER:
            t = f - lag_of(b) * min(1.0, f / 3) if f else 0.0
            i = min(int(t), n - 1)
            q = hm.slerp(full[i][b], full[i + 1][b], t - i)
            k = hm.curve(ATTACK, t) * (1 - hm.ramp(f, n - 6, n))
            frame[b] = hm.scale_turn(q, k)
        out.append(frame)
    return out


# --- stagger -----------------------------------------------------------------------------------
# Output frame -> frame of the captured stagger (UAL2 Idle_Shield_Break): the capture's own blow,
# started two frames in and 1.4 times faster so it peaks on frame 5, then close to its own speed for the recovery.
STAGGER_TIME = ((0, 0), (1, 2.6), (5, 8), (14, 15), (42, 48), (57, 64))
STAGGER_LEN = 57
STAGGER_SKEW = math.atan2(0.24, 0.52)  # the captured blow drives the head 25 degrees to the left of straight back
TRAVEL_FRAMES = 40
# Steps: (side, first frame, last frame, share of the travel the foot has covered on landing).
# The hero stands left foot forward (about 15 cm ahead of the hips, the right 30 cm behind).
STAGGER = {
    "front": {"travel": 0.70, "swing": "back_run", "gain": 0.95, "spin": 0.5, "arms": ("hit_stagger", False),
              "steps": (("Right", 1, 11, 0.62), ("Left", 11, 22, 1.0), ("Right", 23, 34, 1.0))},
    "back": {"travel": 0.75, "swing": "forward_run", "gain": 0.9, "spin": 0.2, "arms": ("land_crouch", False),
             "steps": (("Right", 1, 14, 1.0), ("Left", 13, 26, 1.0))},
    "left": {"travel": 0.55, "swing": "side_run", "gain": 0.95, "spin": 0.45, "arms": ("hit_stagger", False),
             "steps": (("Right", 1, 11, 0.80), ("Left", 11, 22, 1.0), ("Right", 23, 33, 1.0))},
    "right": {"travel": 0.55, "swing": "side_run", "gain": 0.95, "spin": -0.45, "arms": ("hit_stagger", True),
              "steps": (("Left", 1, 11, 0.80), ("Right", 11, 22, 1.0), ("Left", 23, 33, 1.0))},
}


def travel_at(total, f):
    """Ground covered by frame f: fastest on the blow, then braked by the catch-steps."""
    u = min(1.0, f / TRAVEL_FRAMES)
    return total * (1 - (1 - u) ** 1.9)


def ankle_fold(sk, world, side):
    """Degrees this foot is folded up toward its shin, counted from the rest pose."""
    joints = [side + b for b in ("LowerLeg", "Foot", "Toes")]
    return dm.bend(*(world[j][0] for j in joints)) - dm.bend(*(sk.rest[j][0] for j in joints))


def ankle_heel(kit, pose, side, ankle, q, off):
    """Radians the heel must be up for the ankle to keep inside its limit: a person who catches
    himself deep in the knee stands on the ball of that foot."""

    def folded(heel):
        at, up, _ = hm.heel_roll(ankle, q, off, (0.0, 0.0, 0.0), math.inf, math.radians(heel))
        return ankle_fold(kit.sk, kit.sk.fk(hm.solve_leg(kit.sk, pose, side, at, up)), side)

    return math.radians(dm.heel_for_ankle(folded, dm.ANKLE_SOFT, dm.ANKLE_LIMIT, most=50.0))


def stand(kit, poses, feet, hold_ankles=False):
    """Put the legs of every pose on the footwork: the pelvis drops only as far as a leg needs,
    a foot the leg can't reach flat rolls onto its toes, and planted feet do not move.
    With hold_ankles the heel also comes up where the ankle would fold too far. Staggers use it; in
    the deaths it doubles the jolt of the knees, so a falling body has a limit of its own."""
    sk = kit.sk
    reach = {s: hm.REACH * sum(hm.leg_length(sk, s)) for s in hm.SIDES}
    drops = []
    for f, p in enumerate(poses):
        w = sk.fk(p)
        need = 0.0
        for s in hm.SIDES:
            ankle, q = feet.at(s, f)
            off = hm.sub(feet.start[s][2], feet.start[s][0])
            off = hm.rot(hm.qmul(q, hm.qinv(feet.start[s][1])), off)
            up, _, _ = hm.heel_roll(ankle, q, off, w[s + "UpperLeg"][0], reach[s] - 0.01)
            need = max(need, hm.overreach(sk, w, s, up))
        drops.append(need)
    # the smoothing looks ahead, but frame 0 is the pose the hero was in
    drops = [d * hm.ramp(f, 0, 4) for f, d in enumerate(hm.cover(drops, 3))]
    poses = [{"q": p["q"], "hips": hm.sub(p["hips"], (0.0, 0.0, d))} for p, d in zip(poses, drops)]
    heels = {s: [0.0] * len(poses) for s in hm.SIDES}
    if hold_ankles:
        for s in hm.SIDES:
            for f, p in enumerate(poses):
                ankle, q = feet.at(s, f)
                off = hm.rot(hm.qmul(q, hm.qinv(feet.start[s][1])), hm.sub(feet.start[s][2], feet.start[s][0]))
                heels[s][f] = ankle_heel(kit, p, s, ankle, q, off)
            heels[s] = [h * hm.ramp(f, 0, 4) for f, h in enumerate(hm.cover(heels[s], 2))]
    out, rolled = [], dict.fromkeys(hm.SIDES, 0.0)
    for f, p in enumerate(poses):
        w = sk.fk(p)
        for s in hm.SIDES:
            ankle, q = feet.at(s, f)
            off = hm.rot(hm.qmul(q, hm.qinv(feet.start[s][1])), hm.sub(feet.start[s][2], feet.start[s][0]))
            ankle, up, roll = hm.heel_roll(ankle, q, off, w[s + "UpperLeg"][0], reach[s],
                                          max(rolled[s] * 0.78, heels[s][f]))
            rolled[s] = roll
            p = hm.solve_leg(sk, p, s, ankle, up)
            toes = kit.idle["q"].get(s + "Toes", hm.IDENT)
            if roll:  # the toes stay flat on the ground while the heel comes up over them
                flat = hm.qmul(hm.qmul(q, sk.rest_q[s + "Toes"]), toes)
                toes = sk.basis_from_world(s + "Toes", flat, up)
            p["q"][s + "Toes"] = toes
        out.append(p)
    return out


# The arm that flies highest is out by frame 6 and already dropping again; the other is up later and
# stays longer. (rise from, rise to, fall from, fall to, share of the capture, extra elbow bend)
ARM_FLING = {"high": (-1, 6, 5, 23, 0.8, 38), "low": (0, 8, 12, 36, 0.9, 12)}
SWING_ARM = 15  # degrees an arm swings on past the body when a catch-step stops it


def stagger_arms(sk, pose, f, thrown, push, feet, high):
    """Arms that are flung by the blow, drop, and then swing with each catch-step like the loose
    weights they are, instead of being held out: the two are never in time with each other."""
    if not f:
        return pose
    p = hm.copy_pose(pose)
    for s in hm.SIDES:
        a, b, c, d, share, bend = ARM_FLING["high" if s == high else "low"]
        for bone in arm_of(s):
            t = f - lag_of(bone) * 0.6
            k = hm.ramp(t, a, b) * (1 - hm.ramp(t, c, d))
            p["q"][bone] = hm.slerp(p["q"].get(bone, hm.IDENT), thrown["q"].get(bone, hm.IDENT), share * k)
        w = sk.fk(p)
        shoulder, elbow, hand = (w[s + x][0] for x in ("UpperArm", "LowerArm", "Hand"))
        k = hm.ramp(f, a, b) * (1 - hm.ramp(f, c + 4, d + 6))
        fold = hm.axis_angle(hm.cross(hm.sub(elbow, shoulder), hm.sub(hand, elbow)), math.radians(bend) * k)
        p = hm.turn_world(sk, p, s + "LowerArm", fold, w)
        swing = 0.0
        for n, (landed, _) in enumerate(feet.landings()):
            t = (f - landed - (0 if s == high else 3)) / 13
            if 0 < t < 1:  # out and back once, less for every step
                swing += math.sin(math.pi * t) ** 2 * 0.75**n * (1 if s == high else 0.8)
        toward = hm.axis_angle(hm.cross((0.0, 0.0, -1.0), push), math.radians(SWING_ARM) * swing)
        p = hm.turn_world(sk, p, s + "UpperArm", toward)
    return p


def stagger(kit, side):
    """Poses in world space (the body travels), the travel per frame, and the footwork."""
    sk, spec = kit.sk, STAGGER[side]
    clip, push, aim = kit.clips["hit_stagger"], hm.PUSH[side], hm.AIM[side] + STAGGER_SKEW
    ref = clip[0]
    arms_clip = kit.clips[spec["arms"][0]]
    base = kit.idle
    w = sk.fk(base)
    steps = []
    for s, a, b, share in spec["steps"]:
        at = hm.add(w[s + "Foot"][0], hm.mul(push, spec["travel"] * share))
        steps.append((s, a, b, (at[0], at[1]), 0.0))
    feet = hm.Footwork(sk, base, steps, kit.swings[spec["swing"]])
    turn = hm.axis_angle(hm.UP, aim)
    travel = [travel_at(spec["travel"], f) for f in range(STAGGER_LEN + 1)]
    poses = []
    for f in range(STAGGER_LEN + 1):
        t = hm.curve(STAGGER_TIME, f)
        hit = hm.sample(clip, t)
        out = 1 - hm.ramp(f, STAGGER_LEN - 12, STAGGER_LEN)
        p = hm.reaimed(sk, base, ref, hit, aim, spec["gain"] * out, None, hm.TRUNK, hips=True, spin=spec["spin"])
        arms = hm.sample(arms_clip, t if spec["arms"][0] == "hit_stagger" else 0.35 * f)
        if spec["arms"][1]:
            arms = sk.mirror(arms)
        p = stagger_arms(sk, p, f, arms, push, feet, "Right" if spec["arms"] != ("hit_stagger", False) else "Left")
        lean = hm.rot(turn, hm.sub(hit["hips"], ref["hips"]))
        p["hips"] = hm.add(hm.add(base["hips"], hm.mul(lean, 0.6 * out)), hm.mul(push, travel[f]))
        # the knees take the weight as each foot lands
        dip = sum(0.045 * math.exp(-(((f - b - 3) / 5.0) ** 2)) for b, _ in feet.landings())
        p["hips"] = hm.sub(p["hips"], (0.0, 0.0, dip * out))
        poses.append(p)
    out = [hm.clear_feet(sk, p, kit.skin, 0.002) for p in stand(kit, poses, feet, hold_ankles=True)]
    for s in hm.SIDES:
        out = hm.clear_thighs(sk, out, s)
    return out, travel, feet


# --- deaths ------------------------------------------------------------------------------------
def with_flinch(pose, layer, k=1.0):
    p = hm.copy_pose(pose)
    for b, d in layer.items():
        p["q"][b] = hm.qmul(p["q"].get(b, hm.IDENT), hm.scale_turn(d, k))
    return p


SLACK = (("Spine", 0.9), ("Chest", 0.9), ("UpperChest", 0.95), ("Neck", 0.8), ("Head", 0.8))

# The capture this is built from (UAL1 Death01) lowers itself: the actor squats, waits, sits and
# rolls back with both legs in the air. So the poses are his, but the path is a falling body's: the
# hips drop at close to 1 g, the trunk topples over them, and whatever touches the ground stays there.
# All frames. `give`: the knees let go. `land`: the first heavy part is down. `down`: the rib cage is.
# `limp`: every limb has come to rest. `slack`: frames after `down` until the hanging head has settled.
FALL = {
    "front": {"give": 2, "land": 30, "down": 37, "limp": 54, "back": 0.40, "yaw": -18, "roll": -16, "release": 11},
    "left": {"give": 3, "land": 31, "down": 38, "limp": 56, "back": 0.50, "yaw": 72, "roll": 24, "release": 12},
    "right": {"give": 3, "land": 31, "down": 38, "limp": 56, "back": 0.50, "yaw": -72, "roll": -24, "release": 12},
    "back": {"give": 1, "land": 20, "down": 32, "limp": 48, "release": 12},
}
STILL = 18  # frames a death lies still at its end


def dropping(z0, z1, f, start, stop):
    """Height of a body in free fall that is at z0 on frame `start` and z1 on frame `stop`."""
    u = min(1.0, max(0.0, (f - start) / (stop - start)))
    return z0 + (z1 - z0) * u * u


def flop(f, a, b):
    """0 to 1 as something limp tips over: slow to start, fastest at the end, then it is down."""
    u = min(1.0, max(0.0, (f - a) / (b - a)))
    return u * u * (1.6 - 0.6 * u * u) if u < 1 else 1.0


def on_floor(kit, pose, side, knee_dir, at, lift=0.0):
    """A limp leg with its foot at ground position `at`: the ankle comes to the height that rests the
    foot on the floor, and the knee stays up only as far as the flesh of the leg needs."""
    sk = kit.sk
    z, leg = 0.06, (side + "UpperLeg", side + "LowerLeg")
    p = hm.hinge_leg(sk, pose, side, (at[0], at[1], z), knee_dir)
    for _ in range(40):
        w = sk.fk(p)
        off = lift - hm.lowest(w, kit.skin, (side + "Foot", side + "Toes"))[0]
        sunk = hm.lowest(w, kit.skin, leg)[0] < -0.004
        if abs(off) < 0.001 and not sunk:
            break
        z += off
        if sunk:
            knee_dir = hm.add(hm.unit(knee_dir), (0.0, 0.0, 0.1))
        p = hm.hinge_leg(sk, pose, side, (at[0], at[1], z), knee_dir)
    return p, knee_dir


def limp_foot(pose, side, point):
    """The foot hangs from its ankle, toes pointed `point` degrees."""
    p = hm.copy_pose(pose)
    q = hm.axis_angle((1.0, 0.0, 0.0), math.radians(point))
    p["q"][side + "Foot"], p["q"][side + "Toes"] = q, hm.IDENT
    return p


def fall(kit, n, body, final, feet, release, legs, close):
    """Joins the parts of a death. `body(f)` gives trunk, arms and hips; until `release`
    the feet are held where `feet` plants them; after it the leg goes limp and its foot trails along
    the ground to `legs[side]` = (ground position, knee direction, first frame, last frame, lift)."""
    sk = kit.sk
    raw = [body(f) for f in range(n + 1)]
    ups = []
    for f, p in enumerate(raw):
        low = hm.lowest(sk.fk(p), kit.skin, hm.BODY)[0]
        ups.append(max(0.0, -low))
    ups = hm.cover(ups, 2)
    for p, up in zip(raw, ups):
        p["hips"] = hm.add(p["hips"], (0.0, 0.0, up))
    held = stand(kit, raw, feet)
    out = []
    began = {}
    pulled = hm.sub(held[release]["hips"], raw[release]["hips"])
    for f in range(n + 1):
        p = hm.copy_pose(held[f] if f <= release else raw[f])
        if f > release:
            # the footwork may have pulled the hips down; let go of that slowly, or they bob up
            p["hips"] = hm.add(p["hips"], hm.mul(pulled, 1 - hm.ramp(f, release, release + 14)))
            for s in hm.SIDES:
                at, knee, a, b, lift, point = legs[s]
                w = sk.fk(held[release])
                hip, k0, ankle = (w[s + x][0] for x in ("UpperLeg", "LowerLeg", "Foot"))
                if s not in began:
                    began[s] = hm.unit(hm.sub(k0, hm.lerp(hip, ankle, 0.5)))
                u = flop(f, a, b)
                slide = hm.ramp(f, a, b)
                place = hm.lerp(ankle[:2], at, slide)
                toward = hm.rot(hm.scale_turn(hm.between(began[s], knee), u), began[s])
                q = limp_foot(p, s, point)
                hop = lift * math.sin(math.pi * min(1.0, max(0.0, (f - a) / (b - a)))) ** 2
                loose, _ = on_floor(kit, q, s, toward, place, hop)
                bones = [s + x for x in ("UpperLeg", "LowerLeg", "Foot", "Toes")]
                p = hm.mix(hm.mix(p, held[f], 1.0, bones), loose, hm.ramp(f, release, release + 9), bones)
        if f:
            p = hm.clear_feet(sk, p, kit.skin)
        p = hm.lay_limb(sk, p, "Neck", kit.skin, only_up=True, limit=math.radians(30))
        for s in hm.SIDES:
            p = hm.lay_arm(sk, p, s, kit.skin)
        p = hm.mix(p, final, hm.ramp(f, close - 12, close))
        out.append(p)
    for s in hm.SIDES:
        out = hm.clear_thighs(sk, out, s, lambda f: 1 - hm.ramp(f, close - 18, close - 12))
    return [hm.within_limits(p) for p in out]


def yawed(sk, p, yaw, pivot, shift=(0.0, 0.0, 0.0)):
    """The whole pose turned about the vertical through `pivot`, then shifted."""
    r = hm.axis_angle(hm.UP, yaw)
    out = hm.copy_pose(p)
    out["hips"] = hm.add(hm.add(pivot, hm.rot(r, hm.sub(p["hips"], pivot))), shift)
    w = sk.fk(p)
    out["q"]["Hips"] = sk.basis_from_world("Hips", hm.qmul(r, w["Hips"][1]), w["Root"][1])
    return out


def supine(kit, mirrored):
    """Flat on the back, slack, the way the captured fall ends; one arm lies beside the body as in
    UAL2 LayToIdle, because both thrown overhead would read as a dive."""
    lying = kit.clips["lay_to_idle"][0]
    p = hm.mix(kit.clips["death"][-1], lying, 0.85, arm_of("Left"))
    p = hm.mix(p, lying, 0.45, arm_of("Right"))
    for b, share in SLACK:
        p["q"][b] = hm.slerp(p["q"].get(b, hm.IDENT), hm.IDENT, share)
    return kit.sk.mirror(p) if mirrored else p


def death_on_back(kit, side):
    """Hit from the front or a shoulder. The blow throws the trunk, the knees go, the seat hits the
    ground behind the heels and the trunk and then the head go over after it. From the side the blow
    first turns the hero toward it, and one catch-step fails to stop him."""
    sk, t = kit.sk, kit.falls[side]
    mirrored = side == "right"
    clip = kit.clips["death"]
    slump = sk.mirror(clip[33]) if mirrored else clip[33]
    reach = sk.mirror(clip[54]) if mirrored else clip[54]
    hit = flinch(kit, side, "a")
    n = t["limp"] + STILL
    yaw, pivot = math.radians(t["yaw"]), kit.idle["hips"]
    end = supine(kit, mirrored)
    end["hips"] = hm.add(pivot, (0.0, t["back"], 0.0))
    end = yawed(sk, end, yaw, pivot)
    end = hm.rest_on_floor(sk, end, kit.skin, limbs=())
    r = hm.axis_angle(hm.UP, yaw)
    out_side, in_side = ("Left", "Right") if mirrored else ("Right", "Left")
    way = -1.0 if out_side == "Right" else 1.0

    def spot(s, x, y):
        """A place on the ground relative to the seat of the fallen body, x outward, y toward the feet."""
        o = 1.0 if s == "Left" else -1.0
        return hm.add(end["hips"], hm.rot(r, (o * x, -y, 0.0)))[:2]

    folded = (spot(out_side, 0.26, 0.40), hm.rot(r, (way, -0.25, 0.25)), t["release"], t["down"] + 7, 0.0, 25)
    straight = (spot(in_side, 0.12, 0.80), hm.rot(r, (0.8 * way, 0.0, 0.5)), t["release"], t["land"], 0.05, 25)
    legs = {out_side: folded, in_side: straight}
    final = end
    for s in hm.SIDES:
        final, _ = on_floor(kit, limp_foot(final, s, legs[s][5]), s, legs[s][1], legs[s][0])
    start_q, end_q = sk.fk(kit.idle)["Hips"][1], hm.qmul(hm.qinv(r), sk.fk(final)["Hips"][1])
    lead = hm.qmul(end_q, hm.qinv(start_q))
    root = sk.fk(kit.idle)["Root"][1]
    trunk = [b for b in hm.TRUNK if b not in ("Neck", "Head")]

    def body(f):
        give, land, down, limp = (t[k] for k in ("give", "land", "down", "limp"))
        p = hm.copy_pose(kit.idle)
        p = hm.mix(p, slump, hm.ramp(f, 2, 16) * 0.35, trunk)
        p = hm.mix(p, slump, hm.ramp(f, 6, 18), ("Neck", "Head"))
        # nothing holds the head up: it drops onto the chest and one shoulder until the floor takes it
        hang = hm.ramp(f, 5, 18) * (1 - hm.ramp(f, down - 1, down + t.get("slack", 6)))
        for b, deg in (("Neck", 32), ("Head", 26)):
            p["q"][b] = hm.qmul(p["q"].get(b, hm.IDENT), hm.axis_angle((0.8, 0.0, way), math.radians(deg) * hang))
        p = hm.mix(p, final, flop(f, land - 3, down), trunk)
        p = hm.mix(p, final, flop(f, down - 1, down + 6), ("Neck", "Head"))
        for s, late, k in ((in_side, 0, 0.3), (out_side, 3, 0.45)):
            p = hm.mix(p, reach, k * hm.ramp(f, 4, land - 4), arm_of(s))
            p = hm.mix(p, final, flop(f, land - 14, down + 2 + late), arm_of(s))
        if f < len(hit):
            p = with_flinch(p, hit[min(f, 4)], 1.2 * (1 - hm.ramp(f, 5, 26)))
        # the trunk topples: a little with the blow, then faster and faster until the back is down
        over = hm.curve(((0, 0), (4, 0.10), (12, 0.35), (20, 0.60), (land, 0.88), (down, 1.0)), f)
        lean = hm.scale_turn(lead, over)
        turn = hm.axis_angle(hm.UP, yaw * hm.curve(((0, 0), (5, 0.22), (land, 1.0)), f))
        tipped = hm.ramp(f, give + 6, land) * (1 - hm.ramp(f, land + 1, down + 6))
        roll = hm.axis_angle((0, 1, 0), math.radians(t["roll"]) * tipped)
        q = hm.qmul(hm.qmul(hm.qmul(r, hm.qmul(roll, lean)), hm.qinv(r)), hm.qmul(turn, start_q))
        p["q"]["Hips"] = sk.basis_from_world("Hips", q, root)
        u = min(1.0, f / (land + 4))
        along = hm.lerp(pivot, final["hips"], 1 - (1 - u) ** 1.5)
        p["hips"] = (along[0], along[1], dropping(pivot[2], final["hips"][2], f, give, land))
        return p

    steps = []
    if side != "front":
        first = "Right" if side == "left" else "Left"
        # the foot doesn't get far enough under the falling body; the rear one lands short of the seat
        w = sk.fk(yawed(sk, kit.idle, yaw, pivot))
        short = 0.16 if first == "Left" else -0.04
        steps = [(first, 1, 11, hm.add(w[first + "Foot"][0], hm.mul(hm.PUSH[side], short))[:2], yaw)]
    feet = hm.Footwork(sk, kit.idle, steps, kit.swings["side_run"])
    return fall(kit, n, body, final, feet, t["release"], legs, t["limp"]), feet, t["release"]


def prone(kit, at):
    """Face down: the captured glide of a swimmer (UAL1 Swim_Fwd: trunk level, legs trailing, left
    arm reaching ahead) with the other arm beside the body as it lies in UAL2 LayToIdle and the
    head turned onto its cheek."""
    sk = kit.sk
    p = hm.copy_pose(kit.clips["swim_glide"][0])
    p["hips"] = at
    for b in hm.TRUNK:  # the swimmer arches to look ahead; this body doesn't
        p["q"][b] = hm.slerp(p["q"].get(b, hm.IDENT), hm.IDENT, 0.85)
    lying = kit.clips["lay_to_idle"][0]
    p = hm.mix(p, lying, 0.9, arm_of("Right"))
    for bone, deg in (("Neck", 28), ("Head", 34)):  # the chin turns toward the hero's right
        w = sk.fk(p)
        along = hm.sub(w["Head"][0], w["UpperChest"][0])
        p = hm.turn_world(sk, p, bone, hm.axis_angle(along, math.radians(deg)), w)
    return p


def death_back(kit):
    """Hit from behind: the chest is thrown ahead of the feet, the knees fold under it and hit the
    ground, and the trunk goes on over them without a stop, onto its front."""
    sk, t = kit.sk, kit.falls["back"]
    crouch = kit.clips["land_crouch"]
    hit = flinch(kit, "back", "a")
    n = t["limp"] + STILL
    start = kit.idle["hips"]
    final = hm.rest_on_floor(sk, prone(kit, (0.02, -0.86, 0.2)), kit.skin, limbs=())
    end = final["hips"]
    legs = {"Left": ((end[0] + 0.30, end[1] + 0.56), (0.9, 0.0, -0.45), 14, 40, 0.0, 60),
            "Right": ((end[0] - 0.13, end[1] + 0.84), (-1.0, 0.0, -0.5), 14, 40, 0.0, 60)}
    for s in hm.SIDES:
        final, _ = on_floor(kit, limp_foot(final, s, legs[s][5]), s, legs[s][1], legs[s][0])
    start_q, end_q = sk.fk(kit.idle)["Hips"][1], sk.fk(final)["Hips"][1]
    lead = hm.qmul(end_q, hm.qinv(start_q))
    root = sk.fk(kit.idle)["Root"][1]
    kneel_z = 0.47 * kit.size

    def body(f):
        give, land, down = t["give"], t["land"], t["down"]
        p = hm.copy_pose(kit.idle)
        p = hm.mix(p, crouch[12], 0.7 * hm.ramp(f, 1, 14), UPPER)
        p = hm.mix(p, final, flop(f, land - 6, down), hm.TRUNK)
        for s, late in (("Left", 0), ("Right", 3)):
            p = hm.mix(p, final, flop(f, land - 6, down + late), arm_of(s))
        if f < len(hit):
            p = with_flinch(p, hit[min(f, 4)], 1.3 * (1 - hm.ramp(f, 5, 20)))
        over = hm.curve(((0, 0), (4, 0.06), (land, 0.52), (down, 1.0)), f)
        p["q"]["Hips"] = sk.basis_from_world("Hips", hm.qmul(hm.scale_turn(lead, over), start_q), root)
        y = hm.curve(((0, start[1]), (land, -0.36), (down, end[1] + 0.03), (down + 8, end[1])), f)
        if f <= land:
            z = dropping(start[2], kneel_z, f, give, land)
        else:  # over the knees: the hips go on down with the trunk
            keys = ((land, kneel_z), (land + 1, kneel_z - 0.035), (down - 1, end[2] + 0.01), (down + 3, end[2]))
            z = hm.curve(keys, f)
        p["hips"] = (hm.lerp(start, end, f / down if f < down else 1.0)[0], y, z)
        return p

    feet = hm.Footwork(sk, kit.idle, (), kit.swings["forward_run"])
    return fall(kit, n, body, final, feet, t["release"], legs, t["limp"]), feet, t["release"]


# --- everything --------------------------------------------------------------------------------
def fingers(sk):
    return [b for b in sk.names if any(x in b for x in ("Thumb", "Index", "Middle", "Ring", "Little"))]


def godot(v):
    """Armature space (Z up, facing -Y) to the hero's own space in Godot (Y up, facing -Z, right +X)."""
    return [round(c, 4) + 0.0 for c in (-v[0], v[2], v[1])]


SOURCES = {
    "flinch_a": "UAL1 Hit_Chest", "flinch_b": "UAL1 Hit_Head + Hit_Chest",
    "stagger_front": "UAL2 Idle_Shield_Break; steps 100STYLE Neutral_BR",
    "stagger_back": "UAL2 Idle_Shield_Break, UAL1 Jump_Land (arms); steps 100STYLE Neutral_FR",
    "stagger_left": "UAL2 Idle_Shield_Break; steps 100STYLE Neutral_SR",
    "stagger_right": "UAL2 Idle_Shield_Break; steps 100STYLE Neutral_SR",
    "death_front": "UAL1 Death01 + Hit_Chest, UAL2 LayToIdle (arm)",
    "death_back": "UAL1 Jump_Land + Hit_Chest + Swim_Fwd_Loop, UAL2 LayToIdle (arm); kneeling legs solved",
    "death_left": "UAL1 Death01 + Hit_Chest, UAL2 LayToIdle (arm); steps 100STYLE Neutral_SR",
    "death_right": "UAL1 Death01 mirrored + Hit_Chest, UAL2 LayToIdle (arm); steps 100STYLE Neutral_SR",
}
TOUCH = 0.022  # m: skin this close to the ground is on it (1 pixel at the game camera)


def event(marker, frame):
    return {"marker": marker, "frame": frame, "time": round(frame / FPS, 4)}


def measure(kit, poses):
    """Numbers every clip carries: how far it is off its first pose on frame 1, when it peaks."""
    moved = [hm.displacement(kit.sk, poses[0], p) for p in poses]
    head = [math.dist(kit.sk.fk(p)["Head"][0], kit.sk.fk(poses[0])["Head"][0]) for p in poses]
    return moved, head


def base_meta(name, kind, side, poses, moved):
    return {"kind": kind, "from": side, "frames": len(poses), "fps": FPS, "loop": False, "native_speed": None,
            "duration": round((len(poses) - 1) / FPS, 4), "start_frame": 1, "additive": kind == "flinch",
            "frame1_displacement": round(moved[1], 4),
            "source": SOURCES.get(name) or SOURCES[kind + name[-2:]]}


def toe_slide(kit, poses, feet, until):
    tracks = {s: [] for s in hm.SIDES}
    for p in poses[: until + 1]:
        w = kit.sk.fk(p)
        for s in hm.SIDES:
            tracks[s].append(w[s + "Toes"][0])
    return hm.planted_slide(tracks, {s: [feet.planted(s, f) for f in range(until + 1)] for s in hm.SIDES})


def lying(kit, pose):
    """{part: height of its lowest skin} for the parts that must rest on the ground."""
    w = kit.sk.fk(pose)
    parts = {"pelvis": ("Hips",), "rib cage": hm.TORSO, "head": hm.part(kit.sk, "Neck")}
    for s in hm.SIDES:
        parts[s + " arm"] = hm.part(kit.sk, s + "UpperArm")
        parts[s + " leg"] = hm.part(kit.sk, s + "UpperLeg")
    return {k: hm.lowest(w, kit.skin, v)[0] for k, v in parts.items()}


def build_all(kit):
    """{name: (frames, keyed bones, whether the hips travel)} and the metadata for clips.json."""
    sk = kit.sk
    clips, meta = {}, {}
    half = list(hm.HALF)
    for side in FROM:
        for v in FLINCH:
            layer = flinch(kit, side, v)
            frames = [hm.set_half_joints({"q": dict(d), "hips": None}) for d in layer]
            name = f"flinch_{side}_{v}"
            clips[name] = (frames, list(UPPER) + [h for h in half if "Knee" not in h], False)
            shown = [with_flinch(kit.idle, d) for d in layer]
            moved, head = measure(kit, shown)
            meta[name] = base_meta(name, "flinch", side, frames, moved)
            meta[name].update({"peak_frame": head.index(max(head)), "peak_head_displacement": round(max(head), 4),
                               "variant": v, "sound_events": [event("effort", 1)]})
    full = ["Hips"] + list(UPPER) + list(hm.LEGS) + half
    for side in FROM:
        poses, travel, feet = stagger(kit, side)
        frames = []
        for p, t in zip(poses, travel):
            p = hm.set_half_joints(hm.copy_pose(p))
            p["hips"] = hm.sub(p["hips"], hm.mul(hm.PUSH[side], t))
            frames.append(p)
        name = f"stagger_{side}"
        clips[name] = (frames, full, True)
        moved, head = measure(kit, frames)
        lows = [hm.lowest(sk.fk(p), kit.skin)[0] for p in poses]
        meta[name] = base_meta(name, "stagger", side, frames, moved)
        meta[name].update({
            "peak_frame": head[:20].index(max(head[:20])), "peak_head_displacement": round(max(head[:20]), 4),
            "root_travel": {"distance": round(travel[-1], 4), "direction": godot(hm.PUSH[side]),
                            "by_frame": [round(t, 4) for t in travel]},
            "max_planted_slide": round(toe_slide(kit, poses, feet, len(poses) - 1), 4),
            "planted_frames": {s[0].lower(): feet.stances(s, len(poses) - 1) for s in hm.SIDES},
            "max_floor_penetration": round(max(0.0, -min(lows)), 4),
            "sound_events": [event("effort", 1)] + [event("foot:" + s[0].lower(), b) for b, s in feet.landings()],
        })
    for side in FROM:
        poses, feet, release = death_back(kit) if side == "back" else death_on_back(kit, side)
        name = f"death_{side}"
        poses = [hm.set_half_joints(p) for p in poses]
        clips[name] = (poses, full + fingers(sk), True)
        moved, _ = measure(kit, poses)
        worlds = [sk.fk(p) for p in poses]
        lows = [hm.lowest(w, kit.skin)[0] for w in worlds]

        def touch(bones):
            return next(f for f, w in enumerate(worlds) if hm.lowest(w, kit.skin, bones)[0] < TOUCH)

        first = touch(("LeftLowerLeg", "RightLowerLeg") if side == "back" else ("Hips",))
        meta[name] = base_meta(name, "death", side, poses, moved)
        end = worlds[-1]["Hips"][0]
        meta[name].update({
            "max_planted_slide": round(toe_slide(kit, poses, feet, release), 4),
            "planted_frames": {s[0].lower(): feet.stances(s, release) for s in hm.SIDES},
            "max_floor_penetration": round(max(0.0, -min(lows)), 4),
            "largest_rest_gap": round(max(lying(kit, poses[-1]).values()), 4),
            "rest_offset": godot((end[0], end[1], 0.0)),
            "sound_events": [event("effort", 1)] + [event("foot:" + s[0].lower(), b) for b, s in feet.landings()]
            + [event("land", first), event("body:fall", touch(hm.TORSO))],
        })
    for name, (_, bones, _) in clips.items():
        # Blender's exporter and Godot's importer both add a track for every bone to every clip,
        # so the game must play only these: a stagger must not open the fingers on a weapon
        meta[name]["bones"] = sorted(bones)
    return clips, meta
