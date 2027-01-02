"""Which points of the hero lie well under a worn piece, so that the game can press them flat.

  python covers.py HERO.glb PIECE.glb      # writes PIECE_covers.png

One dot for each covered point, at its place in the hero's own pictures: his skin in the upper half, his rags in
the lower. painterly.gdshaderinc draws those points UNDER metres further in, so nothing of them comes through when
he bends; the picture's alpha is what counts, so the pictures of several pieces can be laid over each other.

Under the arms a shirt folds and stretches up to 10 cm past the mail when he reaches forward, too far to press. There
the rags that are shut in by the piece get the full alpha, and the game leaves them out altogether. Nor does
it draw his old boots and the torn ends of his trousers inside a pair of boots: some of that is wider than they are.
Inside gloves his hands are left out too: a finger is thinner than UNDER, pressed in it would come out on its other side.
"""
import os
import sys

import bpy  # noqa: F401  (mathutils comes with it)
import numpy as np
from mathutils import Vector
from PIL import Image

SIZE = 1024
MARGIN = 0.035  # metres from the piece's edges that are left alone
UNDER = 0.02  # as in painterly.gdshaderinc
ROWS = ("Skin", "Kit")
PRESSED, GONE = 128, 255  # alpha: painterly.gdshaderinc presses from 0.25 on and leaves out from 0.99 on
ARMPIT = (0.01, 0.14)  # metres from the shoulder joint, inwards and down
AROUND = 0.12  # metres round there
TUCKED = 0.012  # metres that his trouser legs reach down into a boot or into the hose that stands out of it
KNEE = 0.10  # metres below the knee down to which his skin is pressed in that hose
IN_GLOVE = 0.022  # metres his skin still reaches down into a glove from its edge: one triangle and a little
HAND = 0.24  # metres from the wrist past every fingertip, and short of his legs
SHUT_IN = 0.9  # share of the directions from a point in which the piece is in the way


def dots(part, kind):
    uv = part.uv % 1.0
    x, y = np.floor(uv * SIZE).astype(int).clip(0, SIZE - 1).T
    return y + SIZE * ROWS.index(kind), x


def picture_of(path):
    return os.path.splitext(path)[0] + "_covers.png"


def pressed(piece, part, kind):
    """Metres each point of PART is drawn further in under the PIECE at this path."""
    if not os.path.exists(picture_of(piece)):
        return np.zeros(len(part.at))
    return (np.asarray(Image.open(picture_of(piece)))[:, :, 3] >= PRESSED)[dots(part, kind)] * UNDER


def gone(piece, part, kind):
    """Which points of PART the game leaves out under the PIECE at this path."""
    if not os.path.exists(picture_of(piece)):
        return np.zeros(len(part.at), bool)
    return (np.asarray(Image.open(picture_of(piece)))[:, :, 3] == GONE)[dots(part, kind)]


def shut_in(tree, part, near):
    """Which of the points NEAR can't be seen for the piece from nearly any side."""
    k = np.arange(64) + 0.5
    up, turn = 1 - 2 * k / 64, k * np.pi * (1 + 5**0.5)
    flat = np.sqrt(1 - up * up)
    ways = [Vector(w) for w in np.c_[flat * np.cos(turn), up, flat * np.sin(turn)]]
    shut = np.zeros(len(part.at), bool)
    for i in np.flatnonzero(near):
        hits = [tree.ray_cast(Vector(part.at[i]), way)[0] is not None for way in ways]
        shut[i] = np.mean(hits) >= SHUT_IN
    return shut


def round_armpits(piece, part):
    near = np.zeros(len(part.at), bool)
    for side in ("Left", "Right"):
        joint = piece.heads[side + "UpperArm"]
        armpit = joint - [np.sign(joint[0]) * ARMPIT[0], ARMPIT[1], 0]
        near |= np.linalg.norm(part.at - armpit, axis=1) < AROUND
    return near


def in_boots(piece, part, top):
    """What of PART is in a pair of boots that end TOP[0] under the knee in front and TOP[1] behind: the points to
    leave out, and those to press. The game leaves out every triangle with a point left out, whole, so a point whose
    triangles reach up out of the boot is pressed instead, or his trousers would have holes above it. That goes for
    their outer side only: pressing moves a point against its normal, so the inner side would come out through the boot."""
    hidden, outer = np.zeros(len(part.at), bool), np.ones(len(part.at), bool)
    for side in ("Left", "Right"):
        knee = piece.heads[side + "LowerLeg"]
        off = part.at - knee
        behind = 0.5 - 0.5 * off[:, 2] / np.maximum(np.hypot(off[:, 0], off[:, 2]), 1e-6)
        rim = top[0] + (top[1] - top[0]) * behind**1.5
        mine = np.sign(part.at[:, 0]) == np.sign(knee[0])
        foot = piece.heads[side + "Foot"]
        axis = knee + (foot - knee) * (off[:, 1] / (foot - knee)[1])[:, None]
        outer[mine] = ((part.at - axis) * part.normals)[:, [0, 2]].sum(1)[mine] > 0
        hidden |= (off[:, 0] * np.sign(knee[0]) > -abs(knee[0])) & (off[:, 1] < -rim - TUCKED)
    reach_out = np.zeros(len(part.at), bool)
    reach_out[part.faces[~hidden[part.faces].all(1) & outer[part.faces].all(1)]] = True
    return hidden & ~reach_out, hidden & reach_out


def in_hose(piece, part, top):
    """His skin round the knee, in the hose that stands out of a pair of boots: pressed, however near the hose's edge."""
    under = np.zeros(len(part.at), bool)
    for side in ("Left", "Right"):
        knee = piece.heads[side + "LowerLeg"]
        off = part.at - knee
        mine = np.sign(part.at[:, 0]) == np.sign(knee[0])
        under |= mine & (off[:, 1] < -max(top) - TUCKED) & (off[:, 1] > -KNEE)
    return under


def in_gloves(piece, part, top):
    """What of PART is in a pair of gloves that end TOP above the wrist: the points to leave out, and those to press."""
    hidden, under = np.zeros(len(part.at), bool), np.zeros(len(part.at), bool)
    for side in ("Left", "Right"):
        elbow, wrist = piece.heads[side + "LowerArm"], piece.heads[side + "Hand"]
        hand = np.linalg.norm(part.at - wrist, axis=1) < HAND
        up = (part.at - wrist) @ (elbow - wrist) / np.linalg.norm(elbow - wrist)
        hidden |= hand & (up < top - IN_GLOVE)
        under |= hand & (up < top - 0.005)
    return hidden, under


if __name__ == "__main__":
    import pokes

    hero, piece = pokes.Glb(sys.argv[1]), pokes.piece_of(sys.argv[2])
    marks = next(n for n in pokes.Glb(sys.argv[2]).json["nodes"] if "mesh" in n).get("extras", {})
    boot_top, glove_top = marks.get("boot_top"), marks.get("glove_top")
    tree = pokes.tree_of(piece, piece.at)
    out = np.zeros((SIZE * 2, SIZE, 4), np.uint8)
    out[:, :, :3] = 255
    for kind in ROWS:
        part = hero.part(kind)
        under = np.zeros(len(part.at), bool)
        under[pokes.covered_by(piece, tree, part, MARGIN)] = True
        y, x = dots(part, kind)
        hidden = np.zeros(len(part.at), bool)  # his skin stays, or there would be a hole in him, but for his hands in gloves
        if glove_top:
            hidden, under = in_gloves(piece, part, glove_top)
        elif boot_top and kind == "Skin":
            under |= in_hose(piece, part, boot_top)
        elif kind == "Kit":
            if boot_top:
                hidden, under = in_boots(piece, part, boot_top)
            else:
                hidden = shut_in(tree, part, round_armpits(piece, part))
        out[y[hidden], x[hidden], 3] = GONE
        out[y[under & ~hidden], x[under & ~hidden], 3] = PRESSED
        still = ~(under | hidden)
        out[y[still], x[still], 3] = 0  # where two points share a dot, neither moves
        print("%s: of %d points %d pressed, %d gone" % (kind, len(under), (under & ~hidden).sum(), hidden.sum()))
    Image.fromarray(out).save(picture_of(sys.argv[2]), optimize=True)
