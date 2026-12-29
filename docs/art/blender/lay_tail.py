"""Let the shirt's loose tail hang down onto a hero's thighs instead of flaring out like a stiff skirt.

  python lay_tail.py IN_merged.glb OUT_merged.glb

The tail was cut as a cone and stood up to 10 cm off the trousers in front. It moves with the thighs, so in a
lunge that whole gap turned with the leg and the front stood out like a shelf. Here every point moves straight
towards the middle of the body until the cloth, folds and all, hangs ROOM off the trousers. Between the legs it
spans from thigh to thigh as cloth does. The seam stays where it is, and behind it keeps some of its flare to
swing with. Only places and normals of the tail change. Run it after half_joints.py and before
drop_showing_skin.py; on a model that has been through it, it hardly moves.
"""

import sys

import numpy as np
from drop_showing_skin import Glb, garments
from scipy.spatial import ConvexHull

ROOM = 0.016  # metres between the trousers and the middle of the tail's folds
HANGS = (0.0, 0.13)  # metres under the seam: where it starts to fall in, and where it hangs free
BEHIND = 0.55  # share of the way in that the back goes
MIDDLE = 0.02  # metres in front of the hips: the middle that the cloth moves to
BAND = 0.02  # metres of height that count as one ring
ANGLE = 0.35  # radians: folds are narrower than this
FOLD = 0.05  # radians: the cloth's own thickness and torn edge are narrower than this and stay
EVEN = 0.6  # share of the folds that goes: pulled in as deep as they were, they drew a hard dark blotch
WAYS = 180


def smoothstep(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def find(cloth):
    """Triangles of the tail (it alone hangs on the skirt chains) and of the trousers (they alone reach the shins)."""
    chains = np.array([n.startswith("Skirt") for n in cloth.names])
    shins = np.array([n.endswith("LowerLeg") for n in cloth.names])
    on_chains = (cloth.weights * chains[cloth.joints]).sum(axis=1)
    on_shins = (cloth.weights * shins[cloth.joints]).sum(axis=1)
    hips = cloth.heads["Hips"][1]
    garment = garments(cloth)
    reach = {}
    for k in np.unique(garment):
        own = np.unique(cloth.faces[garment == k])
        reach[k] = (on_chains[own].sum(), on_shins[own].sum() if cloth.at[own, 1].max() > hips else 0.0)
    tail, trousers = (max(reach, key=lambda k: reach[k][i]) for i in (0, 1))
    if not reach[tail][0] or tail == trousers:
        raise SystemExit("no shirt tail found")
    return cloth.faces[garment == tail].astype(int), cloth.faces[garment == trousers].astype(int)


def round_the_legs(points, heights):
    """How far out a cloth wound tight round the trousers lies, for each height and each of WAYS directions."""
    turn = 2 * np.pi * np.arange(WAYS) / WAYS
    ways = np.stack([np.sin(turn), np.cos(turn)], axis=1)
    out = np.empty((len(heights), WAYS))
    for i, y in enumerate(np.minimum(heights, points[:, 1].max() - BAND)):  # above the waistband: as at it
        ring = points[np.abs(points[:, 1] - y) < BAND][:, [0, 2]] - [0.0, MIDDLE]
        sides = ConvexHull(ring).equations  # normal . p + offset = 0 on each side
        with np.errstate(divide="ignore"):
            far = np.where(ways @ sides[:, :2].T > 1e-6, -sides[:, 2] / (ways @ sides[:, :2].T), np.inf)
        out[i] = far.min(axis=1)
    return out


def averaged(away, turn, y, heights, angle):
    """How far out the tail lies, averaged over angle, for each height and each of WAYS directions."""
    out = np.empty((len(heights), WAYS))
    for i, height in enumerate(heights):
        for j in range(WAYS):
            off = np.angle(np.exp(1j * (turn - 2 * np.pi * j / WAYS)))
            near = np.exp(-0.5 * (off / angle) ** 2 - 0.5 * ((y - height) / BAND) ** 2) + 1e-30
            out[i, j] = (away * near).sum() / near.sum()
    return out


def looked_up(grid, y, turn, heights):
    row = np.clip((y - heights[0]) / (heights[1] - heights[0]), 0, len(heights) - 1.001)
    column = (turn / (2 * np.pi) * WAYS) % WAYS
    r, c = row.astype(int), column.astype(int) % WAYS
    fr, fc = row - r, column - np.floor(column)
    after = (c + 1) % WAYS
    low = grid[r, c] * (1 - fc) + grid[r, after] * fc
    return low * (1 - fr) + (grid[r + 1, c] * (1 - fc) + grid[r + 1, after] * fc) * fr


def shifts(at, trousers):
    """How far each point of the tail moves towards the middle of the body."""
    x, y, z = at[:, 0], at[:, 1], at[:, 2] - MIDDLE
    away, turn = np.hypot(x, z), np.arctan2(x, z)
    heights = np.arange(y.min(), y.max() + BAND, BAND / 2)
    cone = averaged(away, turn, y, heights, ANGLE)
    folds = averaged(away, turn, y, heights, FOLD) - cone
    # it hangs straight past a hollow from what stands out below, or light from above leaves a dark spot there
    legs = np.maximum.accumulate(round_the_legs(trousers, heights), axis=0)
    too_far = np.maximum(cone - legs - ROOM, 0.0)
    move = looked_up(too_far + EVEN * folds, y, turn, heights)
    hangs = smoothstep(HANGS[0], HANGS[1], y.max() - y)
    return move * hangs * (BEHIND + (1 - BEHIND) * smoothstep(-0.05, 0.04, z))


def smooth_normals(at, faces):
    """Normals from the shape alone, the same for points that share a place."""
    _, place = np.unique(np.round(at, 5), axis=0, return_inverse=True)
    place = place.ravel()
    corners = at[faces]
    flat = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    total = np.zeros((place.max() + 1, 3))
    for k in range(3):
        np.add.at(total, place[faces[:, k]], flat)
    total /= np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1e-12)
    return total[place]


def turned(normals, before, after):
    """Each normal turned as the shape under it turned from before to after."""
    axis = np.cross(before, after)
    cosine = (before * after).sum(axis=1, keepdims=True)
    along = axis * (axis * normals).sum(axis=1, keepdims=True) / np.maximum(1 + cosine, 1e-3)
    out = normals * cosine + np.cross(axis, normals) + along
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)


def main():
    source, target = sys.argv[1:]
    glb = Glb(source)
    cloth = glb.part("Kit")
    tail, trousers = find(cloth)
    own = np.unique(tail)
    at = cloth.at[own].astype(float)
    moved = shifts(at, cloth.at[np.unique(trousers)])
    inward = np.stack([at[:, 0], np.zeros(len(at)), at[:, 2] - MIDDLE], axis=1)
    inward /= -np.maximum(np.linalg.norm(inward, axis=1, keepdims=True), 1e-9)
    before = smooth_normals(cloth.at.astype(float), tail)[own]
    cloth.at[own] = at + inward * moved[:, None]
    after = smooth_normals(cloth.at.astype(float), tail)[own]
    cloth.normals[own] = turned(cloth.normals[own], before, after)
    print("tail: %d points, moved in %.1f cm on average, %.1f at most" % (len(own), moved.mean() * 100, moved.max() * 100))
    with open(target, "wb") as f:
        f.write(glb.data)


if __name__ == "__main__":
    main()
