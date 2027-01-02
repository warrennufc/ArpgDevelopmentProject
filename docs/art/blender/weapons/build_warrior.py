"""The Warrior's one-handed pair at band 2: the Woodcutter's Axe and the Hide Targe (docs/design/gear/weapons.md).

python build_warrior.py OUT_DIR        writes OUT_DIR/woodcutters_axe.glb and OUT_DIR/hide_targe.glb

The axe stands in forge.py's frame. The targe does not: its origin is the middle of the board, its face looks along -Y
and the hand lies towards +Z, so it is built lying down (face up, hand towards +Y) and stood up at the end.
The arm and fist it is fitted to were measured on the soldier in the shield holds: the forearm's middle runs 8.3 cm
behind the board, and the fist closes round a line 20 cm from the middle.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import forge  # noqa: E402
from forge import smooth  # noqa: E402

noise = forge.mail_paint.noise



def split(shape):
    """Cut every bent four-sided face along its shorter diagonal. Left whole, forge.py's shading and its picture
    cut it along different ones, and the difference comes out as black patches."""
    faces, stuff = [], []
    for face, kind in zip(shape.faces, shape.stuff):
        if len(face) != 4:
            cuts = [face]
        else:
            a, b, c, d = (shape.at[i] for i in face)
            i, j, k, m = face
            cuts = ([(i, j, k), (i, k, m)] if np.linalg.norm(a - c) <= np.linalg.norm(b - d) else [(i, j, m), (j, k, m)])
        faces += cuts
        stuff += [kind] * len(cuts)
    shape.faces, shape.stuff = faces, stuff


# --- the axe -----------------------------------------------------------------------------------------------------
# Lines across the head from the poll to the edge, each as (y, z) at its foot, low, high and top, and half its
# thickness. They fan out, so the last ones run down into the beard while the top of the head stays nearly flat.
HEAD = [
    ((0.0640, 0.632), (0.0640, 0.645), (0.0640, 0.685), (0.0640, 0.698), 0.0150),
    ((0.0580, 0.625), (0.0580, 0.640), (0.0580, 0.690), (0.0580, 0.705), 0.0215),
    ((0.0360, 0.625), (0.0360, 0.640), (0.0360, 0.690), (0.0360, 0.705), 0.0215),
    ((0.0270, 0.632), (0.0270, 0.645), (0.0270, 0.686), (0.0270, 0.700), 0.0200),
    ((0.0160, 0.610), (0.0160, 0.626), (0.0160, 0.692), (0.0160, 0.707), 0.0225),
    ((-0.0100, 0.606), (-0.0100, 0.622), (-0.0100, 0.694), (-0.0100, 0.709), 0.0240),
    ((-0.0270, 0.614), (-0.0270, 0.628), (-0.0270, 0.693), (-0.0270, 0.707), 0.0175),
    ((-0.0560, 0.628), (-0.0560, 0.639), (-0.0560, 0.698), (-0.0560, 0.710), 0.0115),
    ((-0.0900, 0.606), (-0.0910, 0.622), (-0.0920, 0.703), (-0.0920, 0.715), 0.0095),
    ((-0.1060, 0.545), (-0.1150, 0.570), (-0.1250, 0.712), (-0.1250, 0.723), 0.0085),
    ((-0.1250, 0.502), (-0.1480, 0.545), (-0.1560, 0.718), (-0.1550, 0.731), 0.0070),
]
EDGE = ((-0.1620, 0.500), (-0.1850, 0.555), (-0.1900, 0.690), (-0.1800, 0.740))


def _line(foot, low, high, top, half, rows):
    """One ring of the head: up the +X side and down the other, with the corners at foot and top cut back."""
    foot, low, high, top = (np.array(p) for p in (foot, low, high, top))
    bow = (low + high) / 2 + [-abs(high[1] - low[1]) * 0.045, 0] if rows else 0
    side = [low]
    for t in np.linspace(0, 1, rows + 2)[1:-1]:
        side.append((1 - t) ** 2 * low + 2 * t * (1 - t) * (2 * bow - (low + high) / 2) + t * t * high)
    side.append(high)
    near = [(half * 0.45, *foot)] + [(half, *p) for p in side] + [(half * 0.45, *top)]
    return near + [(-x, y, z) for x, y, z in near[::-1]]


def hand_axe(out):
    s = forge.Shape()
    sides, oval = 12, 1.17
    s.turned([(0.0, 0.0125), (0.004, 0.0150), (0.014, 0.0150), (0.020, 0.0136)], "ash", sides, oval=oval)
    s.turned([(0.018, 0.0140), (0.021, 0.0149), (0.085, 0.0146), (0.160, 0.0149), (0.239, 0.0149), (0.242, 0.0138)],
             "leather", sides, oval=oval)
    s.turned([(0.238, 0.0136), (0.33, 0.0132), (0.50, 0.0134), (0.640, 0.0137)], "ash", sides, oval=oval)
    s.turned([(0.690, 0.0137), (0.717, 0.0137), (0.720, 0.0115)], "ash", sides, oval=oval)
    rows = 3
    rings = [_line(*h, rows) for h in HEAD] + [_line(*EDGE, 0.0006, rows)]
    s.loft(rings, ["iron"] * (len(HEAD) - 1) + ["edge"], caps=(True, True))

    split(s)

    def marks(kind, at, normal):
        x, y, z = at.T
        if kind == "iron":
            flat = smooth(0.80, 0.97, np.abs(normal[:, 0]))
            # forged in flats: each blow leaves a broad plane, and the cut corners catch the light
            blow = noise(at * [0.2, 1, 1], 0.030, 41)
            tone = 0.80 + 0.55 * blow
            tone = tone * (1 + 0.45 * (1 - flat) * smooth(-0.05, -0.08, y))  # bare metal along the beard and the top
            pits = np.clip(noise(at + 7.7, 0.007, 15) * 3 - 1.95, 0, 1)
            tone = tone / (1 - 0.35 * pits) * (1 - 0.12 * pits)            # forge.py's pits, but softer
            tone = tone * (1 + 0.35 * smooth(-0.085, -0.150, y))          # the cheek grows paler towards the bevel
            tone = tone * (1 - 0.18 * smooth(0.012, 0.0, np.abs(y - 0.028)))  # soot in the poll's waist
            tone = tone * (1 - 0.30 * smooth(0.030, 0.045, y))             # the hammer end stays dull and sooty
            return tone, 0.0014 * blow
        if kind == "edge":
            nick = noise(at * [0, 1, 1], 0.005, 43) * smooth(-0.165, -0.185, y)
            pits = np.clip(noise(at + 7.7, 0.007, 15) * 3 - 1.95, 0, 1)
            fresh = smooth(-0.155, -0.185, y)
            lines = noise(at * [0, 1, 0.1], 0.0035, 44)
            return (1.05 + 0.35 * fresh) * (0.86 + 0.25 * lines) / (1 - 0.35 * pits) * (1 - 0.4 * (nick > 0.80)),\
                0.0005 * pits
        if kind == "leather":
            turn = (z * 1000 / 26 + np.arctan2(y, x) / (2 * math.pi)) % 1    # a strip wound upwards, 2.6 cm wide
            seam = smooth(0.14, 0.0, turn)
            return (1.25 - 0.75 * seam) * (0.9 + 0.25 * turn), 0.0010 * turn - 0.0006 * seam
        if kind == "ash":
            hand = smooth(0.40, 0.24, z)                                   # years of hands above the wrap
            soot = smooth(0.52, 0.62, z) * (z < 0.7)
            return 1.0 - 0.28 * hand - 0.35 * soot, np.zeros(len(z))
        return None

    return forge.finish(s, "MainHand_HandAxe", {"grip_main": (0, 0, 0.07), "tip": (0, EDGE[3][0], EDGE[3][1])},
                        os.path.join(out, "woodcutters_axe.glb"), marks,
                        {"ash": (0.455, 0.425, 0.370), "leather": (0.190, 0.160, 0.140)}, dirt=0.45, seed=3)


# --- the targe ---------------------------------------------------------------------------------------------------
BACK, FRONT = -0.0125, 0.0125
BAR = (0.013, 0.200, -0.106)   # the middle of the grip
STRAP = (0.006, -0.100)        # the middle of the arm strap, along x and towards the elbow


def targe(out):
    s = forge.Shape()
    n = 40
    turns = np.arange(n) * 2 * math.pi / n
    chance = np.random.default_rng(7)
    tuft = chance.uniform(-1, 1, n)
    tuft[::2] += 0.5
    tuft[1::2] -= 0.5
    inner = chance.uniform(-1, 1, n)

    def ring(z, r, wave=0.0, by=tuft, lift=0.0):
        r = r + wave * by / 1.5
        return np.stack([np.cos(turns) * r, np.sin(turns) * r, np.full(n, z) + lift * by / 1.5], 1)

    rings = [ring(BACK, 0.262), ring(BACK - 0.003, 0.266, 0.006, inner), ring(BACK - 0.003, 0.300, 0.002),
             ring(0.002, 0.3085, 0.0035), ring(FRONT + 0.0070, 0.288, 0, lift=0.001),
             ring(FRONT + 0.006, 0.250, 0.010, inner), ring(FRONT, 0.243, 0.012, inner), ring(FRONT + 0.001, 0.060)]
    s.loft(rings, ["fur"] * 6 + ["rawhide"], caps=(False, False))
    s.add([list(range(n))[::-1]], "board")
    s.add([list(range(7 * n, 8 * n))], "rawhide")   # under the boss
    s.turned([(FRONT - 0.002, 0.071), (FRONT + 0.007, 0.0685), (0.036, 0.061), (0.054, 0.044), (0.0645, 0.022), (0.0675, 0.008)], "leather", 20)
    # thongs that whip the turned edge down to the face
    count = 18
    for k in range(count):
        a = 2 * math.pi * (k + 0.5) / count + chance.uniform(-0.03, 0.03)
        slant = a + 0.05
        path = [(math.cos(slant) * 0.224, math.sin(slant) * 0.224, FRONT - 0.0020),
                (math.cos(a) * 0.246, math.sin(a) * 0.246, FRONT + 0.0075),
                (math.cos(a) * 0.272, math.sin(a) * 0.272, FRONT + 0.0045)]
        s.swept(path, [0.0045, 0.0060, 0.0045], "cord", 4, flat=0.5, across=(-math.sin(a), math.cos(a), 0))
    # the grip: a wooden bar on two cheeks pegged through the board
    x, y, z = BAR
    s.turned([(-0.066, 0.0125), (-0.050, 0.0138), (0.0, 0.0140), (0.050, 0.0138), (0.066, 0.0125)], "ash", 8)
    first = len(s.at) - 40
    s.moved(first, [[0, 0, 1], [1, 0, 0], [0, 1, 0]], BAR)
    for side in (-1, 1):
        at = x + side * 0.070
        cheek = [[(at - 0.007 * p, y + w * q, h) for p, q in ((1, -1), (-1, -1), (-1, 1), (1, 1))][::-1]
                 for h, w in ((BACK + 0.001, 0.040), (BACK - 0.020, 0.034), (z + 0.018, 0.019), (z - 0.018, 0.016))]
        s.loft(cheek, "dark_wood", caps=(True, True))
    # the arm strap: 5 cm wide and 2.5 cm off the bare arm all round, for a gauntlet's cuff that stands 2.46 cm out;
    # no looser, because the holds keep the forearm against the chest
    x, y = STRAP
    path = [(x - 0.0705, y, BACK + 0.002), (x - 0.0705, y, -0.050)]
    path += [(x - 0.0705 * math.cos(t), y, -0.085 - 0.0685 * math.sin(t)) for t in np.linspace(0, math.pi, 7)]
    path += [(x + 0.0705, y, -0.050), (x + 0.0705, y, BACK + 0.002)]
    s.swept(path, 0.025, "leather", 6, flat=0.11, across=(0, 1, 0))
    s.moved(0, [[1, 0, 0], [0, 0, -1], [0, 1, 0]])   # stand it up
    split(s)

    def marks(kind, at, normal):
        x, y, z = at[:, 0], at[:, 2], -at[:, 1]
        r, a = np.hypot(x, y), np.arctan2(y, x)
        round_ = np.stack([np.cos(a), np.sin(a), np.zeros(len(a))], 1)
        if kind == "rawhide":
            spine = np.exp(-((x + 0.03 * np.sin(y * 9)) / 0.045) ** 2)        # the beast's back, darker
            patch = noise(at, 0.085, 51)
            pull = noise(round_ * 0.5 + r[:, None] * 0.25, 0.016, 52)        # wrinkles drawn in by the thongs
            pull = (pull - 0.5) * smooth(0.17, 0.235, r)
            tone = (0.92 + 0.22 * patch) * (1 - 0.25 * spine) * (1 + 0.55 * pull)
            tone = tone * (1 - 0.35 * smooth(0.085, 0.070, r)) * (1 - 0.25 * smooth(0.225, 0.240, r))
            pits = np.clip(noise(at + 7.7, 0.007, 17) * 3 - 1.95, 0, 1)      # forge.py's pits: skin has none
            # hair left at the edge straggles in over the bare skin
            lock = noise(round_ * 0.31 + r[:, None] * 0.04, 0.010, 55)
            hair = smooth(0.0, 0.004, r - 0.250 + 0.026 * lock)[:, None] * 0.85
            tone = (tone / (1 - 0.35 * pits))[:, None] * (1 - hair) + np.array([0.30, 0.30, 0.33]) * hair
            return tone, 0.0030 * pull + 0.0005 * pits + 0.0012 * hair[:, 0]
        if kind == "fur":
            lock = noise(round_ * 0.31 + r[:, None] * 0.10, 0.012, 53)
            hair = noise(round_ * 0.31 + r[:, None] * 0.05, 0.0035, 54)
            pits = np.clip(noise(at + 7.7, 0.007, 17) * 3 - 1.95, 0, 1)
            return (0.80 + 0.45 * smooth(0.15, 0.85, lock) + 0.55 * (hair - 0.5)) / (1 - 0.35 * pits), 0.002 * lock + 0.001 * hair
        if kind == "board":
            plank = (x + 0.30) / 0.105
            gap = smooth(0.035, 0.0, np.abs(plank - np.round(plank)))
            each = np.array([0.9, 1.12, 0.84, 1.05, 0.95, 1.15, 0.9])[np.clip(np.floor(plank), 0, 6).astype(int)]
            return each * (1 - 0.7 * gap), -0.0015 * gap
        if kind == "leather":
            boss = z > 0
            top = smooth(0.015, 0.06, z) * boss
            seam = smooth(0.0035, 0.0, np.abs(np.abs(y - STRAP[1]) - 0.019)) * ~boss
            pits = np.clip(noise(at + 7.7, 0.007, 17) * 3 - 1.95, 0, 1)
            return (1.0 + 0.45 * top - 0.35 * seam) / (1 - 0.35 * pits), 0.0005 * pits - 0.0005 * seam
        return None

    return forge.finish(s, "OffHand_Targe", {"grip_off": (BAR[0], -BAR[2], BAR[1]), "tip": (0, -0.0675, 0)},
                        os.path.join(out, "hide_targe.glb"), marks,
                        {"leather": (0.150, 0.132, 0.122), "fur": (0.190, 0.172, 0.160), "board": (0.270, 0.245, 0.215),
                         "rawhide": (0.570, 0.510, 0.405), "dark_wood": (0.165, 0.148, 0.132), "cord": (0.390, 0.360, 0.305), "ash": (0.40, 0.37, 0.32)},
                        dirt=0.45, seed=5)


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    hand_axe(sys.argv[1])
    targe(sys.argv[1])
