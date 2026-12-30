"""Which points of the hero lie well under a worn piece, so that the game can press them flat.

  python covers.py HERO.glb PIECE.glb      # writes PIECE_covers.png

One dot for each covered point, at its place in the hero's own pictures: his skin in the upper half, his rags in
the lower. painterly.gdshader draws those points UNDER metres further in, so nothing of them comes through when
he bends; the picture's alpha is what counts, so the pictures of several pieces can be laid over each other.
"""
import os
import sys

import numpy as np
from PIL import Image

SIZE = 1024
MARGIN = 0.035  # metres from the piece's edges that are left alone
UNDER = 0.02  # as in painterly.gdshader
ROWS = ("Skin", "Kit")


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
    return (np.asarray(Image.open(picture_of(piece)))[:, :, 3] > 127)[dots(part, kind)] * UNDER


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
        out[y[under], x[under], 3] = 255
        out[y[~under], x[~under], 3] = 0  # where two points share a dot, neither moves
        print("%s: %d of %d points pressed" % (kind, under.sum(), len(under)))
    Image.fromarray(out).save(picture_of(sys.argv[2]), optimize=True)
