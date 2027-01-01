"""Paints the each-uisce: colour, roughness and metal, and the sculpt's relief as a normal picture."""
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

import each_uisce_form as form
import each_uisce_parts as kit

SIZE = 2048


def rgb(text):
    return np.array([int(text[i : i + 2], 16) for i in (0, 2, 4)]) / 255.0


DEEP, HIDE, SHEEN = rgb("0d1212"), rgb("1b2321"), rgb("46514a")
SALT, CRUST, BONE, STAIN = rgb("69726a"), rgb("a0a394"), rgb("a9a894"), rgb("252b1c")
HORN, MOUTH, GUM = rgb("24241f"), rgb("120a0d"), rgb("3c2226")
KELP = [rgb("3d3f22"), rgb("2f3620"), rgb("4a452a"), rgb("2a331e")]
IRON, RUST, WORN = rgb("23262a"), rgb("43342b"), rgb("6a6e70")

# Colonies of barnacles, not the same on both sides: middle and radii.
PATCHES = [
    ([-0.14, 1.47, 0.52], [0.17, 0.20, 0.27]),
    ([0.16, 1.40, -0.36], [0.16, 0.27, 0.17]),
    ([-0.11, 1.52, -0.62], [0.14, 0.23, 0.16]),
    ([0.16, 1.30, 0.66], [0.13, 0.20, 0.15]),
]


class Noise:
    """Smooth noise from a fixed cube of numbers."""

    def __init__(self, seed):
        self.cube = np.random.default_rng(seed).random((48, 48, 48)).astype(np.float32)

    def __call__(self, p, scale, stretch=(1, 1, 1)):
        q = [(p[:, i] * scale / stretch[i]) % 48 for i in range(3)]
        q = [np.floor(c) + (c - np.floor(c)) ** 2 * (3 - 2 * (c - np.floor(c))) for c in q]
        return map_coordinates(self.cube, q, order=1, mode="grid-wrap") * 2 - 1


def step(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * (t[:, None] if np.ndim(t) == 1 else t)


def face_coords(p):
    d = p - form.POLL
    return d @ form.DOWN_FACE, d @ form.OFF_FACE


def salt(p, noise):
    """How much salt lies here, 0 to 1: dried on along the back and run down in tongues."""
    ragged = 0.55 * noise(p, 8, (1, 2.6, 1)) + 0.25 * noise(p, 21, (1, 2.0, 1)) + 0.12 * noise(p, 47)
    best = np.full(len(p), -9.0)
    for at, radii in PATCHES:
        best = np.maximum(best, 1 - np.linalg.norm((p - at) / radii, axis=1))
    colony = step(-0.02, 0.22, best + 0.75 * ragged)
    top = np.interp(p[:, 2], form.BARREL[:, 0], form.BARREL[:, 1])
    deep = 0.05 + 0.10 * np.exp(-(((p[:, 2] - 0.55) / 0.2) ** 2)) + 0.07 * np.exp(-(((p[:, 2] + 0.22) / 0.16) ** 2))
    runs = np.maximum(noise(p, 13, (1, 9, 1)), 0) * 0.28 + 0.06 * ragged
    back = step(0.05, -0.02, top - p[:, 1] - deep * 0.55 - runs * (0.3 + 6 * deep)) * step(-0.52, -0.38, p[:, 2])
    tide = np.where(p[:, 2] > 0.1, 0.36, 0.30) + 0.16 * noise(p, 11, (1, 5, 1)) + 0.05 * ragged
    legs = step(0.0, 0.10, tide - p[:, 1]) * (0.6 + 0.4 * step(-0.1, 0.3, ragged))
    return np.maximum(np.maximum(colony, back * 0.85), legs * 0.8)


def bare_bone(p, noise):
    """The skull shows through the hide of the face."""
    s, h = face_coords(p)
    ragged = noise(p, 14, (1, 2, 1)) * 0.035 + noise(p, 34) * 0.014
    return step(0.03, 0.14, s + ragged) * step(-0.035, 0.005, h + ragged) * step(1.5, 1.52, p[:, 1]) * (p[:, 2] < -1.1)


def relief(p, noise):
    """Small forms too fine for the sculpt, in metres: skin folds, crust, hoof rings."""
    crust = salt(p, noise)
    up = 0.0012 * noise(p, 45) * crust + 0.0022 * step(0.2, 0.7, noise(p, 52)) * crust
    up = up + 0.0016 * crust
    folds = np.abs(noise(p, 16, (1, 0.45, 1)))
    up = up - 0.0012 * step(0.16, 0.0, folds) * (1 - crust) * (p[:, 1] > 0.5)
    hoof = step(0.085, 0.075, p[:, 1])
    return up * (1 - hoof) + hoof * 0.0007 * np.sin(p[:, 1] * 620 + 2 * noise(p, 20))


def occlusion(field, p, n):
    total, weight = 0.0, 0.0
    for far, w in [(0.012, 1.0), (0.03, 1.2), (0.06, 1.0), (0.1, 0.7)]:
        total = total + w * np.clip(field.sample(p + n * far) / far, 0, 1)
        weight += w
    return total / weight


def hide(field, p, n):
    """Colour and roughness of points on the hide, and the normal with its small forms."""
    noise = Noise(11)
    for _ in range(2):
        p = p - n * np.clip(field.sample(p), -0.012, 0.012)[:, None]
        n = field.gradient(p, 0.006)
    e, r0 = 0.0015, relief(p, noise)
    slope = np.stack([(relief(p + e * np.eye(3)[i], noise) - r0) / e for i in range(3)], -1)
    slope -= n * (slope * n).sum(1, keepdims=True)
    bent = n - slope
    bent /= np.maximum(np.linalg.norm(bent, axis=1, keepdims=True), 1e-9)

    ao = occlusion(field, p, n)
    bulge = np.clip(field.blurred(p) / 0.006, -1, 1)  # above 0 on ridges, below 0 in hollows
    brush = 0.6 * noise(p, 7, (1, 1.8, 1)) + 0.4 * noise(p, 18, (1, 2.2, 1))
    color = mix(np.tile(DEEP, (len(p), 1)), HIDE, step(0.3, 0.85, ao + 0.12 * brush))
    color = mix(color, DEEP, step(0.0, -0.45, bulge) * 0.8)
    lit = 0.55 * step(0.0, 0.9, bulge + 0.2 * brush) + 0.45 * step(-0.2, 0.9, n[:, 1] + 0.3 * brush)
    color = mix(color, SHEEN, np.clip(lit * step(0.4, 0.9, ao), 0, 1) * 0.72)
    color = mix(color, STAIN, step(0.1, 0.6, noise(p, 5)) * 0.6)
    color = mix(color, DEEP, step(1.15, 0.9, p[:, 1]) * 0.45)  # darker underneath
    wave, inside = form.ribs(p[:, 1], p[:, 2], (p[:, 1] - 1.24) / 0.31)
    inside = inside * step(0.12, 0.17, np.abs(p[:, 0]))
    color = mix(color, DEEP * 0.7, step(0.1, -0.7, wave) * inside * 0.85)
    color = mix(color, SHEEN * 1.1, step(0.2, 0.95, wave) * inside * 0.5)

    crust = salt(p, noise)
    thick = step(0.4, 1.0, crust) * step(-0.5, 0.6, noise(p, 10, (1, 3, 1)) + 0.3 * noise(p, 40))
    shade = (0.5 + 0.5 * step(0.2, 0.75, ao)) * (0.85 + 0.15 * np.clip(bulge * 2, -1, 1))
    pale = mix(np.tile(SALT, (len(p), 1)), CRUST, thick * 0.9) * shade[:, None]
    color = mix(color, pale, crust * 0.88)
    bone = bare_bone(p, noise)
    color = mix(color, mix(np.tile(SALT, (len(p), 1)), BONE, step(-0.4, 0.5, bulge + 0.5 * brush)) * shade[:, None], bone * 0.92)
    rough = 0.34 + 0.1 * brush + 0.5 * np.maximum(crust, bone)

    s, h = face_coords(p)
    hoof = step(0.088, 0.078, p[:, 1])
    horn = mix(np.tile(HORN, (len(p), 1)), SALT * 0.6, step(0.2, 0.6, noise(p, 20, (1, 0.25, 1))) * 0.5)
    color, rough = mix(color, horn, hoof), rough * (1 - hoof) + 0.6 * hoof
    middle, half = form.mouth(s)
    front = (s > form.MOUTH_BACK - 0.02) & (s < 0.66) & (p[:, 1] > 1.5) & (p[:, 2] < -1.2)
    lips = front * step(0.016, 0.004, np.abs(h - middle) - half)
    inner = front * step(0.004, -0.001, np.abs(h - middle) - half)
    color = mix(color, GUM, lips * 0.9)
    color = mix(color, MOUTH, inner)
    hole = np.array(form.head(0.064, 0.552, 0.024))
    away = np.linalg.norm(np.abs(p) * [1, 0, 0] + p * [0, 1, 1] - hole, axis=1)
    color = mix(color, MOUTH, step(0.027, 0.014, away))
    socket = np.array(form.head(0.083, form.EYE[1], form.EYE[2]))
    away = np.linalg.norm(np.abs(p) * [1, 0, 0] + p * [0, 1, 1] - socket, axis=1)
    color = mix(color, DEEP * 0.6, step(0.062, 0.03, away) * 0.9)
    return color, np.clip(rough, 0.2, 0.95), bent, p


def raster(uv, faces, size):
    """For every texel the face it shows and its place in it; -1 where there is none."""
    owner = np.full((size, size), -1, np.int32)
    bary = np.zeros((size, size, 3), np.float32)
    xy = uv * size - 0.5
    for i, (a, b, c) in enumerate(xy[faces]):
        low = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int), 0)
        high = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1, size)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9:
            continue
        x, y = np.meshgrid(np.arange(low[0], high[0]), np.arange(low[1], high[1]))
        v = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        w = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        u = 1 - v - w
        inside = (u > -0.02) & (v > -0.02) & (w > -0.02)
        owner[y[inside], x[inside]] = i
        bary[y[inside], x[inside]] = np.stack([u, v, w], -1)[inside]
    return owner, bary


def tangents(points, normals, uv, faces):
    """Per point, as Godot makes them from the same uv: along u, and the sign of v."""
    p, t = points[faces], uv[faces]
    e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
    d1, d2 = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]
    sign = np.sign(det)
    along = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * sign[:, None]
    out, turn = np.zeros_like(points), np.zeros(len(points))
    for i in range(3):
        np.add.at(out, faces[:, i], along)
        np.add.at(turn, faces[:, i], sign)
    out -= normals * (out * normals).sum(1, keepdims=True)
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
    return out, np.where(turn < 0, -1.0, 1.0)


def paint_hide(field, points, normals, uv, faces, pictures):
    """Fills the hide's part of the pictures. uv has v upward, pictures start at the top."""
    color, mr, normal = pictures
    flipped = np.stack([uv[:, 0], 1 - uv[:, 1]], -1)
    owner, bary = raster(flipped, faces, SIZE)
    ys, xs = np.nonzero(owner >= 0)
    f, b = faces[owner[ys, xs]], bary[ys, xs][:, :, None]
    at = (points[f] * b).sum(1)
    n = (normals[f] * b).sum(1)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    along, sign = tangents(points, normals, uv, faces)
    t = (along[f] * b).sum(1)
    hue, rough, bent, _ = hide(field, at, n)
    across = np.cross(n, t) * sign[f[:, 0]][:, None]
    local = np.stack([(bent * t).sum(1), (bent * across).sum(1), (bent * n).sum(1)], -1)
    local[:, 2] = np.maximum(local[:, 2], 0.6)
    local /= np.linalg.norm(local, axis=1, keepdims=True)
    color[ys, xs, :3] = hue
    mr[ys, xs] = np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], -1)
    normal[ys, xs] = local * 0.5 + 0.5
    empty = owner < 0
    empty[:, int(SIZE * kit.STRIP) :] = False
    near = distance_transform_edt(owner < 0, return_distances=False, return_indices=True)
    for picture in pictures:
        picture[empty] = picture[near[0][empty], near[1][empty]]


def bumps(height, strength):
    gy, gx = np.gradient(height)
    n = np.stack([-gx * strength, gy * strength, np.ones_like(gx)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def blade(i, across, down):
    """Shape of one of the kelp blades: wavy sides, torn into two or three pointed tongues."""
    wavy = 0.90 - 0.10 * np.sin(down * 11 + i * 2) ** 2 - 0.10 * (1 - step(0.0, 0.15, down))
    bite = np.exp(-(((down - 0.35 - 0.06 * i) / 0.035) ** 2)) * 0.35 * np.where(across * (i % 2 - 0.5) > 0, 1, 0)
    keep = (np.abs(across) < wavy - bite) & (down < 0.52)
    cuts = [[-1, -0.25, 0.4, 1], [-1, 0.1, 1], [-1, -0.45, 0.3, 1], [-1, -0.1, 1]][i]
    ends = [[0.8, 1.0, 0.88], [1.0, 0.82], [0.86, 0.94, 1.0], [0.84, 1.0]][i]
    for low, high, end in zip(cuts[:-1], cuts[1:], ends):
        t = np.clip((down - 0.5) / (end - 0.5), 0, 1)
        middle = (low + high) / 2 + 0.10 * np.sin(down * 14 + 3 * low)* t
        wide = (high - low) / 2 * (1 - t**2.2) * 0.95
        keep |= (down >= 0.5) & (down < end) & (np.abs(across - middle) < wide) & (np.abs(across) < wavy)
    return keep


def paint_strip(pictures):
    """Kelp blades, iron, teeth and barnacles, in the strip on the right."""
    color, mr, normal = pictures
    noise = Noise(23)
    left = int(SIZE * kit.STRIP)
    wide = SIZE - left
    y, x = np.mgrid[0:SIZE, left:SIZE]
    v, u = 1 - (y + 0.5) / SIZE, (x - left + 0.5) / wide
    shape = u.shape
    hue = np.zeros((*shape, 4))
    hue[..., 3] = 1.0
    hue[..., :3] = IRON
    rough, metal, flesh = np.full(shape, 0.6), np.zeros(shape), np.ones(shape)
    height = np.zeros(shape)

    def n2(scale, a=1.0, b=1.0):
        at = np.stack([u.ravel() * wide / 100 * a, v.ravel() * SIZE / 100 * b, np.full(u.size, 0.37 * scale)], -1)
        return noise(at, scale).reshape(shape)

    down = np.clip((v - 0.005) / (kit.BLADE_LONG - 0.01), 0, 1)
    which = np.minimum((u * kit.BLADES).astype(int), kit.BLADES - 1)
    across = (u * kit.BLADES - which - 0.5) / 0.47
    for i in range(kit.BLADES):
        here = (which == i) & (v < kit.BLADE_LONG)
        keep = blade(i, across, down)
        vein = np.exp(-((across / 0.1) ** 2)) * step(0.95, 0.3, down)
        ruffle = n2(5, 1.6, 0.7) * 0.6 + n2(13, 1.5, 0.5) * 0.4
        tone = mix(np.tile(KELP[i] * 0.55, (u.size, 1)), KELP[i] * 1.25, np.clip(0.5 + 0.55 * ruffle + 0.3 * down - 0.3 * vein, 0, 1).ravel())
        tone = mix(tone, SALT * 0.75, (step(0.3, 0.7, n2(4)) * step(0.35, 0.9, down) * 0.35).ravel()).reshape(*shape, 3)
        hue[..., :3][here] = tone[here]
        hue[..., 3][here] = keep[here]
        rough[here] = (0.42 + 0.12 * ruffle)[here]
        height[here] = (ruffle * 1.6 + vein * 2.5)[here]

    low, high = kit.TILES["iron"]
    here = (v > low - 0.012) & (v < high + 0.006)
    pit = 0.6 * n2(8) + 0.4 * n2(22)
    rust = step(-0.35, 0.3, pit)
    tone = mix(mix(np.tile(IRON, (u.size, 1)), RUST, (rust * 0.75).ravel()), WORN, (step(0.35, 0.7, -pit) * 0.7).ravel())
    hue[..., :3][here] = tone.reshape(*shape, 3)[here]
    rough[here], metal[here] = (0.55 + 0.3 * rust)[here], (0.85 - 0.6 * rust)[here]
    flesh[here], height[here] = 0.0, (pit * 2.0)[here]

    low, high = kit.TILES["tooth"]
    here = (v > low - 0.01) & (v < high + 0.01)
    t = np.clip((v - low) / (high - low), 0, 1)
    tone = mix(np.tile(rgb("4b4233"), (u.size, 1)), rgb("b9b296"), step(0.0, 0.6, t + 0.15 * n2(10)).ravel())
    hue[..., :3][here], rough[here] = tone.reshape(*shape, 3)[here], 0.35

    low, high = kit.TILES["barnacle"]
    here = (v > low - 0.01) & (v < high + 0.01)
    t = np.clip((v - low) / (high - low), 0, 1)
    plates = 0.5 + 0.5 * np.abs(np.sin(u * np.pi * 6))
    tone = mix(np.tile(SALT * 0.62, (u.size, 1)), CRUST * 1.04, (step(0, 0.6, t) * plates).ravel())
    tone = mix(tone, rgb("14181a"), step(0.76, 0.84, t).ravel())
    hue[..., :3][here], rough[here] = tone.reshape(*shape, 3)[here], 0.9
    height[here] = (plates * 3)[here]

    color[:, left:] = hue
    mr[:, left:] = np.stack([flesh, rough, metal], -1)
    normal[:, left:] = bumps(gaussian_filter(height, 1.0), 0.7)
    # Colour runs on under the torn edges, so that they do not fray to black from afar.
    gone = color[:, left:, 3] < 0.5
    near = distance_transform_edt(gone, return_distances=False, return_indices=True)
    color[:, left:, :3] = color[:, left:, :3][near[0], near[1]]
