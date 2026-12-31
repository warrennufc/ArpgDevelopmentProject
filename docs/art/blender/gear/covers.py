"""Which points of the hero lie well under a worn piece, so that the game can press them flat.

  python covers.py HERO.glb PIECE.glb      # writes PIECE_covers.png

One dot for each covered point, at its place in the hero's own pictures: his skin in the upper half, his rags in
the lower. painterly.gdshaderinc draws those points UNDER metres further in, so nothing of them comes through when
he bends; the picture's alpha is what counts, so the pictures of several pieces can be laid over each other.

Under the arms a shirt folds and stretches up to 10 cm past the mail when he reaches forward, too far to press. There
the rags that are shut in by the piece get the full alpha, and the game leaves them out altogether.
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


def shut_in_armpits(piece, tree, part):
    """The points of PART round the armpits that can't be seen for the PIECE from nearly any side."""
    k = np.arange(64) + 0.5
    up, turn = 1 - 2 * k / 64, k * np.pi * (1 + 5**0.5)
    flat = np.sqrt(1 - up * up)
    ways = [Vector(w) for w in np.c_[flat * np.cos(turn), up, flat * np.sin(turn)]]
    shut = np.zeros(len(part.at), bool)
    for side in ("Left", "Right"):
        joint = piece.heads[side + "UpperArm"]
        armpit = joint - [np.sign(joint[0]) * ARMPIT[0], ARMPIT[1], 0]
        for i in np.flatnonzero(np.linalg.norm(part.at - armpit, axis=1) < AROUND):
            hits = [tree.ray_cast(Vector(part.at[i]), way)[0] is not None for way in ways]
            shut[i] = np.mean(hits) >= SHUT_IN
    return shut


if __name__ == "__main__":
    import pokes

    hero, piece = pokes.Glb(sys.argv[1]), pokes.piece_of(sys.argv[2])
    tree = pokes.tree_of(piece, piece.at)
    out = np.zeros((SIZE * 2, SIZE, 4), np.uint8)
    out[:, :, :3] = 255
    for kind in ROWS:
        part = hero.part(kind)
        under = np.zeros(len(part.at), bool)
        under[pokes.covered_by(piece, tree, part, MARGIN)] = True
        y, x = dots(part, kind)
        hidden = shut_in_armpits(piece, tree, part) if kind == "Kit" else np.zeros(len(part.at), bool)
        out[y[hidden], x[hidden], 3] = GONE
        out[y[under & ~hidden], x[under & ~hidden], 3] = PRESSED
        still = ~(under | hidden)
        out[y[still], x[still], 3] = 0  # where two points share a dot, neither moves
        print("%s: of %d points %d pressed, %d gone" % (kind, len(under), (under & ~hidden).sum(), hidden.sum()))
    Image.fromarray(out).save(picture_of(sys.argv[2]), optimize=True)
