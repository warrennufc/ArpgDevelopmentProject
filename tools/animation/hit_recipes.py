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

import hit_motion as hm

FPS = 60
FROM = ("front", "back", "left", "right")
UPPER = hm.TRUNK + hm.ARMS


class Kit:
    """Everything the recipes read: skeleton, captures (lists of poses), skin points, foot swings."""

    def __init__(self, data):
        self.sk = hm.Skeleton(data["skeleton"])
        self.clips = {k: [{"q": {b: tuple(q) for b, q in p["q"].items()}, "hips": tuple(p["hips"])} for p in v]
                      for k, v in data["clips"].items()}
        self.skin = {k: [tuple(p) for p in v] for k, v in data["skin"].items()}
        self.swings = {k: [tuple(r) for r in v] for k, v in data["swings"].items()}
        for name in ("death", "land_crouch"):
            self.clips[name] = [hm.within_limits(hm.spread_bend(self.sk, p)) for p in self.clips[name]]
        self.idle = self.clips["idle"][0]


# --- flinch ------------------------------------------------------------------------------------
# How far into the full deflection the body is on frames 0, 1, 2...: the captures start at their
# peak (the actor was hit on frame 0), so this is the only shaping the attack gets.
ATTACK = ((0, 0.0), (1, 0.42), (2, 0.78), (3, 0.96), (4, 1.0))
# Variation a: the chest takes it (UAL1 Hit_Chest). b: the head takes it (Hit_Head), with some of
# the chest hit under it, because the capture alone moves the head only 10 cm (5 px in game).
FLINCH = {
    "a": {"parts": (("hit_chest", 1.25, {"Head": 0.9}),), "length": 24},
    "b": {"parts": (("hit_head", 1.3, {}), ("hit_chest", 0.7, {"Neck": 1.2, "Head": 1.1})), "length": 22},
}
# Frames each part trails the chest by, so the hit travels out through the body.
LAG = {"Neck": 1.0, "Head": 1.5, "UpperArm": 1.0, "LowerArm": 2.0, "Hand": 2.5}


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


def stand(kit, poses, feet):
    """Put the legs of every pose on the footwork: the pelvis drops only as far as a leg needs,
    a foot the leg can't reach flat rolls onto its toes, and planted feet do not move."""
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
    out, rolled = [], dict.fromkeys(hm.SIDES, 0.0)
    for f, p in enumerate(poses):
        p = hm.copy_pose(p)
        p["hips"] = hm.sub(p["hips"], (0.0, 0.0, drops[f]))
        w = sk.fk(p)
        for s in hm.SIDES:
            ankle, q = feet.at(s, f)
            off = hm.rot(hm.qmul(q, hm.qinv(feet.start[s][1])), hm.sub(feet.start[s][2], feet.start[s][0]))
            ankle, up, roll = hm.heel_roll(ankle, q, off, w[s + "UpperLeg"][0], reach[s], rolled[s] * 0.78)
            rolled[s] = roll
            p = hm.solve_leg(sk, p, s, ankle, up)
            toes = kit.idle["q"].get(s + "Toes", hm.IDENT)
            if roll:  # the toes stay flat on the ground while the heel comes up over them
                flat = hm.qmul(hm.qmul(q, sk.rest_q[s + "Toes"]), toes)
                toes = sk.basis_from_world(s + "Toes", flat, up)
            p["q"][s + "Toes"] = toes
        out.append(p)
    return out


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
        for b in hm.ARMS:
            k = hm.ramp(f - lag_of(b) * 0.6, -1, 7) * (1 - hm.ramp(f, 20, 50)) if f else 0.0
            p["q"][b] = hm.slerp(p["q"].get(b, hm.IDENT), arms["q"].get(b, hm.IDENT), 0.9 * k)
        lean = hm.rot(turn, hm.sub(hit["hips"], ref["hips"]))
        p["hips"] = hm.add(hm.add(base["hips"], hm.mul(lean, 0.6 * out)), hm.mul(push, travel[f]))
        # the knees take the weight as each foot lands
        dip = sum(0.045 * math.exp(-(((f - b - 3) / 5.0) ** 2)) for b, _ in feet.landings())
        p["hips"] = hm.sub(p["hips"], (0.0, 0.0, dip * out))
        poses.append(p)
    return stand(kit, poses, feet), travel, feet


# --- deaths ------------------------------------------------------------------------------------
def with_flinch(pose, layer, k=1.0):
    p = hm.copy_pose(pose)
    for b, d in layer.items():
        p["q"][b] = hm.qmul(p["q"].get(b, hm.IDENT), hm.scale_turn(d, k))
    return p


SLACK = (("Spine", 0.9), ("Chest", 0.9), ("UpperChest", 0.95), ("Neck", 0.8), ("Head", 0.8))
IDLE_SINK = 0.045  # m: how far the captured idle's boots already are under the ground (see the docs)


def settle(kit, poses, start, end, relax=SLACK):
    """Bring the fall onto the floor: the last pose is laid down exactly, that correction fades in
    while the body lands, and nothing is allowed under the ground on the way."""
    sk = kit.sk
    final = hm.rest_on_floor(sk, poses[-1], kit.skin, relax=relax)
    fix = {b: hm.qmul(hm.qinv(poses[-1]["q"].get(b, hm.IDENT)), final["q"].get(b, hm.IDENT))
           for b in set(final["q"]) | set(poses[-1]["q"])}
    lift = hm.sub(final["hips"], poses[-1]["hips"])
    out = []
    for f, p in enumerate(poses):
        k = hm.ramp(f, start, end)
        p = with_flinch(p, fix, k)
        p["hips"] = hm.add(p["hips"], hm.mul(lift, k))
        if f >= start - 10:
            allow = IDLE_SINK * (1 - hm.ramp(f, start - 10, start))
            p, _ = hm.keep_above_floor(sk, p, kit.skin, allow=allow)
        out.append(hm.within_limits(p))
    return out


# Output frame -> frame of the captured death (UAL1 Death01). The actor sinks, waits in a squat for
# a third of a second and only then falls; the wait is cut to a few frames, the fall is at 1:1.
DEATH_TIME = ((0, 0), (8, 13), (18, 36), (42, 60), (66, 84), (78, 106), (88, 108))
DEATH_RELEASE = 24  # the feet are held on the ground up to here


def death_front(kit):
    """UAL1 Death01, with the blow put in front of it: knees go, then the body drops on its back."""
    clip = kit.clips["death"]
    hit = flinch(kit, "front", "a")
    n = DEATH_TIME[-1][0]
    raw = []
    for f in range(n + 1):
        p = hm.sample(clip, hm.curve(DEATH_TIME, f))
        p = hm.mix(kit.idle, p, hm.ramp(f, -2, 8) if f else 0.0)
        if f < len(hit):
            p = with_flinch(p, hit[f], 1.2)
        raw.append(p)
    feet = hm.Footwork(kit.sk, kit.idle, (), kit.swings["back_run"])
    held = stand(kit, raw, feet)
    poses = []
    for f in range(n + 1):
        poses.append(hm.mix(held[f], raw[f], hm.ramp(f, DEATH_RELEASE, 35)))
    return settle(kit, one_arm_down(kit, poses, "Left"), 34, 52), feet, DEATH_RELEASE


def one_arm_down(kit, poses, side):
    """The capture throws both arms straight overhead, which reads as a dive. One of them comes to
    rest beside the body instead, as the actor lies at the start of UAL2 LayToIdle."""
    lying = kit.clips["lay_to_idle"][0]
    arm = [side + b for b in ("Shoulder", "UpperArm", "LowerArm", "Hand")]
    other = [hm.swap_side(b) for b in arm]
    out = []
    for f, p in enumerate(poses):
        k = hm.ramp(f, 24, 44)
        out.append(hm.mix(hm.mix(p, lying, 0.85 * k, arm), lying, 0.3 * k, other))
    return out


def death_side(kit, side):
    """Hit on one shoulder: the blow spins the hero toward the attacker while the feet catch, and
    the same captured collapse then takes him down away from it."""
    sk = kit.sk
    s = 1.0 if side == "left" else -1.0
    clip = kit.clips["death"]
    hit = flinch(kit, side, "a")
    n = DEATH_TIME[-1][0]
    push = hm.PUSH[side]
    yaw_end = math.radians(72) * s
    first, second = ("Right", "Left") if side == "left" else ("Left", "Right")
    pivot = kit.idle["hips"]

    def placed(p, yaw, shift):
        r = hm.axis_angle(hm.UP, yaw)
        rel = hm.sub(p["hips"], pivot)
        p = hm.copy_pose(p)
        p["hips"] = hm.add(hm.add(pivot, hm.rot(r, rel)), hm.mul(push, shift))
        w = sk.fk(p)
        p["q"]["Hips"] = sk.basis_from_world("Hips", hm.qmul(r, w["Hips"][1]), w["Root"][1])
        return p

    raw = []
    for f in range(n + 1):
        p = hm.sample(clip, hm.curve(DEATH_TIME, f))
        if side == "right":
            p = sk.mirror(p)
        p = hm.mix(kit.idle, p, hm.ramp(f, -2, 14) if f else 0.0)
        if f < len(hit):
            p = with_flinch(p, hit[f], 1.3)
        u = 1 - (1 - min(1.0, f / 24)) ** 2
        raw.append(placed(p, yaw_end * u, 0.32 * u))
    stance = placed(sk.mirror(clip[36]) if side == "right" else clip[36], yaw_end, 0.32)
    w, w0 = sk.fk(stance), sk.fk(kit.idle)

    def landing(foot):
        """Where the captured stance has this foot, and how far it has turned from the idle."""
        ways = [math.atan2(*hm.sub(x[foot + "Toes"][0], x[foot + "Foot"][0])[1::-1]) for x in (w, w0)]
        turn = (ways[0] - ways[1] + math.pi) % (2 * math.pi) - math.pi
        return w[foot + "Foot"][0][:2], turn

    steps = [(first, 1, 11, *landing(first)), (second, 11, 21, *landing(second))]
    feet = hm.Footwork(sk, kit.idle, steps, kit.swings["side_run"])
    held = stand(kit, raw, feet)
    poses = [hm.mix(held[f], raw[f], hm.ramp(f, DEATH_RELEASE, 35)) for f in range(n + 1)]
    poses = one_arm_down(kit, poses, "Right" if side == "left" else "Left")
    return settle(kit, poses, 34, 52), feet, DEATH_RELEASE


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
    p = hm.mix(p, lying, 0.9, ["Right" + b for b in ("Shoulder", "UpperArm", "LowerArm", "Hand")])
    for bone, deg in (("Neck", 28), ("Head", 34)):  # the chin turns toward the hero's right
        w = sk.fk(p)
        along = hm.sub(w["Head"][0], w["UpperChest"][0])
        p = hm.turn_world(sk, p, bone, hm.axis_angle(along, math.radians(deg)), w)
    return p


TOES_UNDER = 135  # degrees a standing foot turns to trail behind a shin that lies on the floor


def kneel(kit, pose, hips, ankles):
    """The pose dropped onto both knees: hips over the knees, shins along the floor behind them."""
    sk = kit.sk
    p = hm.copy_pose(pose)
    p["hips"] = hips
    w = sk.fk(p)
    for s in hm.SIDES:
        foot = w[s + "Foot"][1]
        flat = hm.qmul(hm.axis_angle((1.0, 0.0, 0.0), math.radians(TOES_UNDER)), foot)
        p = hm.solve_leg(sk, p, s, ankles[s], flat, (0.0, -1.0, -0.6))
    return p


def death_back(kit):
    """Hit from behind: the chest is thrown forward over the feet, the knees fold (UAL1 Jump_Land),
    hit the ground, and the body goes down on its front with one arm out."""
    sk = kit.sk
    crouch = kit.clips["land_crouch"]
    hit = flinch(kit, "back", "a")
    n = 78
    time = ((0, 0), (20, 13), (40, 16))
    feet = hm.Footwork(sk, kit.idle, (), kit.swings["forward_run"])
    src = []
    for f in range(n + 1):
        p = hm.sample(crouch, hm.curve(time, f))
        p = hm.mix(kit.idle, p, hm.ramp(f, -2, 10) if f else 0.0)
        p["hips"] = hm.add(p["hips"], (0.0, -0.30 * hm.ramp(f, 0, 22), 0.0))
        if f < len(hit):
            p = with_flinch(p, hit[f], 1.3)
        src.append(p)
    held = stand(kit, src, feet)
    knees = kneel(kit, src[20], (0.03, -0.50, 0.50), {"Left": (0.16, -0.06, 0.10), "Right": (-0.15, 0.02, 0.10)})
    down = prone(kit, (0.02, -0.80, 0.2))
    poses = []
    for f in range(n + 1):
        p = hm.mix(held[f], knees, hm.ramp(f, 10, 24))
        u = min(1.0, max(0.0, (f - 21) / 19))
        p = hm.mix(p, down, u ** 1.7)
        allow = IDLE_SINK * (1 - hm.ramp(f, 8, 24))
        poses.append(hm.clear_feet(sk, p, kit.skin, allow) if f >= 8 else p)
    return settle(kit, poses, 26, 46, ()), feet, 10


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
TOUCH = 0.015  # m: skin this close to the ground is on it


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
        poses, feet, release = death_front(kit) if side == "front" else death_back(kit) if side == "back" \
            else death_side(kit, side)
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
