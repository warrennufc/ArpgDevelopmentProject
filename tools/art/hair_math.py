"""Numbers behind docs/art/blender/finish_tail.py and finish_hairline.py.

Only numpy, so CI can test them without Blender.
"""

import numpy as np


def smoothstep(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def let_go(joints, weights, names, heights, gaps, tie, over=0.05, lies=(0.008, 0.022)):
    """Bones and weights of long hair that nothing but the head and its own bones holds.

    Points that hang on no Hair bone are left alone. The rest forget trunk and neck, and share themselves
    between the head and the Hair bones: all head at the height of the tie, none `over` metres below it, but
    hair that lies on the skull (gaps: metres off it) stays on the head wherever it is."""
    names = np.array(names)
    hair = np.char.startswith(names, "Hair")[joints] & (weights > 0)
    own = np.where(hair, weights, 0.0)
    on_tail = own.sum(axis=1) > 0.0
    head = 1.0 - smoothstep(0.0, over, tie - heights)
    head = np.maximum(head, 1.0 - smoothstep(*lies, gaps))
    share = own / np.maximum(own.sum(axis=1), 1e-9)[:, None] * (1.0 - head)[:, None]
    # the Hair bones (two at most on a chain) go first, the head takes the last place
    order = np.argsort(-share, axis=1, kind="stable")
    new_joints, new = np.take_along_axis(joints, order, 1), np.take_along_axis(share, order, 1)
    assert (new[on_tail, 3] == 0).all(), "no room for the head"
    new_joints[:, 3], new[:, 3] = np.flatnonzero(names == "Head")[0], head
    new_joints[new == 0] = 0
    keep = ~on_tail[:, None]
    return np.where(keep, joints, new_joints), np.where(keep, weights, new).astype(np.float32)


def root_chance(distance, near=0.001, far=0.018):
    """How likely a hair is to grow this far (metres) outside the hair's edge: thinner and thinner, never a line."""
    t = np.clip((distance - near) / (far - near), 0.0, 1.0)
    return np.where(distance < near, 0.0, (1.0 - t) ** 1.5)


def strand(root, normal, towards, length, width, segments, lift):
    """Middle line and side of one flat strand that leaves root flat against the skin and runs towards a point."""
    way = towards - root
    way = way - normal * (way @ normal)
    way /= max(np.linalg.norm(way), 1e-9)
    side = np.cross(normal, way)
    steps = np.linspace(0.0, 1.0, segments + 1)
    middle = root + way * (steps * length)[:, None] + normal * (lift[0] + (lift[1] - lift[0]) * steps)[:, None]
    return middle, side * width / 2


def under(spots, middle, half):
    """Which spots lie within half a width (metres) of a strand's middle line."""
    near = np.full(len(spots), np.inf)
    for a, b in zip(middle[:-1], middle[1:]):
        along = np.clip((spots - a) @ (b - a) / max((b - a) @ (b - a), 1e-12), 0.0, 1.0)
        near = np.minimum(near, np.linalg.norm(a + along[:, None] * (b - a) - spots, axis=1))
    return near <= half
