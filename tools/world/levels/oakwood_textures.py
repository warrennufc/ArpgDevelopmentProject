#!/usr/bin/env python3
"""Draws the oakwood's textures for Doirewood (World & Levels tool, not shipped).

Everything here is drawn by code, leaf by leaf, so the wood's art is original
and can be redrawn at any size:

* ``foliage_atlas.webp``  4 x 4 cells with alpha: oak sprigs, holly, ivy, bare
  twigs, bracken, fern, bramble and grasses. Drawn near neutral grey-value with
  a little hue drift; the mesh tints each card, so one cell serves both russet
  and olive leaves.
* ``floor_litter / floor_moss / floor_mud.webp``  tileable ground, 8 m a side,
  with a height field in alpha for blending and relief.

Usage: python3 tools/world/levels/oakwood_textures.py assets/textures/world/oakwood
Reference: concept pack 2026-12-20-act3-doirewood-arrival (views 02 and 03).
"""

import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CELL = 256
SUPER = 3
TILE = 1024


def oak_leaf(length, width, lobes=4):
    """Outline of one sessile-oak leaf, stalk at the origin, tip along +y."""
    right = []
    steps = lobes * 6
    for i in range(steps + 1):
        t = i / steps
        body = math.sin(math.pi * min(1.0, t**0.75 * 0.96 + 0.02)) ** 0.8
        wave = 0.72 + 0.28 * math.cos(2.0 * math.pi * lobes * t + math.pi)
        right.append((0.5 * width * body * wave, t * length))
    return right + [(-x, y) for x, y in reversed(right)]


def plain_leaf(length, width, point=0.9):
    right = []
    for i in range(9):
        t = i / 8.0
        right.append((0.5 * width * math.sin(math.pi * t**point), t * length))
    return right + [(-x, y) for x, y in reversed(right)]


def holly_leaf(length, width):
    right = []
    for i in range(13):
        t = i / 12.0
        spine = 1.25 if i % 2 else 0.72
        right.append((0.5 * width * math.sin(math.pi * t) * spine, t * length))
    return right + [(-x, y) for x, y in reversed(right)]


def place(points, x, y, angle, scale=1.0):
    c, s = math.cos(angle), math.sin(angle)
    return [(x + (px * c - py * s) * scale, y + (px * s + py * c) * scale) for px, py in points]


def tone(rng, value, hue=0.06):
    """A near-neutral tone; the red and blue drift gives leaves their own colour."""
    drift = rng.uniform(-hue, hue)
    return tuple(
        int(max(0, min(255, 255 * value * k))) for k in (1.0 + drift, 1.0 - drift * 0.3, 0.86 - drift)
    )


def draw_leaf(d, rng, outline, x, y, ang, value):
    """Two-tone leaf (one half catches the light) with a pale midrib."""
    half = len(outline) // 2
    shade = tone(rng, value)
    lit = tone(rng, min(1.0, value * 1.28))
    d.polygon(place(outline, x, y, ang), fill=shade + (255,))
    d.polygon(place(outline[:half], x, y, ang), fill=lit + (255,))
    tip = place([(0, 0), outline[half - 1]], x, y, ang)
    d.line(tip, fill=tone(rng, min(1.0, value * 1.5)) + (255,), width=2)


def cell_image():
    im = Image.new("RGBA", (CELL * SUPER, CELL * SUPER), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def sprig(rng, leaf_fn, leaves, size, spread=1.0, stem=True, values=(0.35, 0.75)):
    """A twig from the cell's bottom centre with leaves fanned along it."""
    im, d = cell_image()
    s = CELL * SUPER
    twigs = []
    for k in range(5):
        a = (k - 2) * 0.42 * spread + rng.uniform(-0.12, 0.12)
        reach = s * rng.uniform(0.55, 0.78) * (1.0 - 0.1 * abs(k - 2))
        pts = []
        for i in range(8):
            t = i / 7.0
            bend = a * (0.4 + 0.6 * t)
            pts.append((s / 2 + math.sin(bend) * reach * t, s * 0.97 - math.cos(bend) * reach * t))
        twigs.append(pts)
        if stem:
            d.line(pts, fill=tone(rng, 0.2) + (255,), width=5)
    spots = []
    for _ in range(leaves):
        pts = twigs[rng.randrange(5)]
        t = rng.uniform(0.3, 1.0)
        i = min(6, int(t * 7))
        spots.append((pts[i], t))
    spots.sort(key=lambda q: q[1])
    for (x, y), t in spots:
        ang = math.pi + rng.uniform(-1.25, 1.25)
        length = size * s * rng.uniform(0.75, 1.15)
        value = rng.uniform(*values) * (0.75 + 0.3 * t)
        draw_leaf(d, rng, leaf_fn(length), x, y, ang, value)
    return im


def frond(rng, pinnae, droop, values):
    """A bracken or fern frond: a stalk with paired, tapering, toothed pinnae."""
    im, d = cell_image()
    s = CELL * SUPER
    stalk = [(s / 2 + droop * s * (i / 20) ** 2, s * 0.99 - s * 0.95 * i / 20) for i in range(21)]
    d.line(stalk, fill=tone(rng, 0.42) + (255,), width=7)
    for i in range(pinnae):
        t = 0.16 + 0.82 * i / (pinnae - 1)
        x, y = stalk[int(t * 20)]
        reach = s * 0.44 * (1.0 - t) ** 0.75 * min(1.0, 0.55 + 2.0 * t) + 6
        for side in (-1, 1):
            a = side * (1.25 - 0.45 * t) + rng.uniform(-0.08, 0.08)
            dx, dy = math.sin(a), -math.cos(a)
            value = rng.uniform(*values)
            teeth = max(3, int(reach / 15))
            for k in range(teeth):
                u = (k + 0.4) / teeth
                w = reach * 0.17 * (1.0 - u) + 7
                px, py = x + dx * reach * u, y + dy * reach * u + reach * 0.10 * u * u
                for lr in (-1, 1):
                    la = math.atan2(dy, dx) - math.pi / 2 + lr * 1.05
                    leaf = plain_leaf(w * 1.7, w * 0.8)
                    fill = tone(rng, value * (1.15 if lr > 0 else 0.85)) + (255,)
                    d.polygon(place(leaf, px, py, la), fill=fill)
            d.line([(x, y), (x + dx * reach, y + dy * reach + reach * 0.1)],
                   fill=tone(rng, value * 0.7) + (255,), width=3)
    return im


def tuft(rng, blades, lean, width, heads=0):
    im, d = cell_image()
    s = CELL * SUPER
    for k in range(blades):
        a = rng.uniform(-lean, lean)
        h = s * rng.uniform(0.5, 0.96)
        x0 = s / 2 + rng.uniform(-0.13, 0.13) * s
        value = rng.uniform(0.3, 0.8)
        left, right = [], []
        for i in range(9):
            t = i / 8.0
            x = x0 + math.sin(a * (0.3 + t)) * h * t
            y = s * 0.99 - math.cos(a * 0.8 * t) * h * t
            w = width * (1.0 - t) ** 0.7 + 0.8
            left.append((x - w, y))
            right.append((x + w, y))
        d.polygon(left + right[::-1], fill=tone(rng, value) + (255,))
        if k < heads:
            x, y = left[-1]
            for _ in range(16):
                ex, ey = x + rng.gauss(0, 11), y + rng.gauss(0, 10)
                r = rng.uniform(5, 12)
                d.ellipse((ex - r, ey - r, ex + r, ey + r), fill=tone(rng, rng.uniform(0.75, 1)) + (255,))
    return im


def twig_fan(rng):
    im, d = cell_image()
    s = CELL * SUPER

    def grow(x, y, a, length, w, depth):
        for _ in range(4):
            nx, ny = x + math.sin(a) * length / 4, y - math.cos(a) * length / 4
            d.line([(x, y), (nx, ny)], fill=tone(rng, rng.uniform(0.32, 0.5)) + (255,), width=max(3, int(w)))
            x, y = nx, ny
            a += rng.uniform(-0.28, 0.28)
            if depth and rng.random() < 0.8:
                side = rng.choice((-1, 1))
                grow(x, y, a + side * rng.uniform(0.4, 0.9), length * 0.55, w * 0.6, depth - 1)

    for a in (-0.45, 0.0, 0.45):
        grow(s / 2, s * 0.98, a, s * 0.8, 9, 2)
    return im


def bleed(im):
    """Push leaf colour out under the transparent texels so mips keep no dark rim."""
    rgb = np.asarray(im.convert("RGB")).astype(np.float32)
    alpha = np.asarray(im.getchannel("A")).astype(np.float32) / 255.0
    acc = rgb * alpha[..., None]
    wsum = alpha.copy()
    out = rgb.copy()
    filled = alpha > 0.5
    for radius in (2, 6, 18, 60):
        w = np.asarray(Image.fromarray(np.uint8(wsum * 255)).filter(ImageFilter.GaussianBlur(radius)))
        w = w.astype(np.float32) / 255.0
        chans = []
        for c in range(3):
            layer = Image.fromarray(np.uint8(np.clip(acc[..., c], 0, 255)))
            chans.append(np.asarray(layer.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32))
        take = (~filled) & (w > 0.03)
        for c in range(3):
            out[..., c][take] = np.clip(chans[c][take] / w[take], 0, 255)
        filled |= take
    mean = (acc.reshape(-1, 3).sum(0) / max(alpha.sum(), 1.0))
    out[~filled] = mean
    a8 = np.uint8(alpha * 255)
    return Image.fromarray(np.dstack([np.uint8(out), a8]), "RGBA")


def build_atlas(path):
    rng = random.Random(3101)
    def oak(n):
        return oak_leaf(n, n * 0.62)

    def holly(n):
        return holly_leaf(n, n * 0.6)

    def ivy(n):
        return oak_leaf(n, n * 1.05, 2)

    def bramble(n):
        return plain_leaf(n, n * 0.72)

    cells = [
        sprig(rng, oak, 66, 0.15),
        sprig(rng, oak, 48, 0.16, 1.2),
        sprig(rng, oak, 80, 0.135, 0.9),
        sprig(rng, oak, 22, 0.15, 1.1),
        sprig(rng, holly, 80, 0.13, 1.0, True, (0.25, 0.8)),
        sprig(rng, holly, 64, 0.14, 1.2, True, (0.25, 0.8)),
        sprig(rng, ivy, 80, 0.12, 1.2, True, (0.25, 0.65)),
        twig_fan(rng),
        frond(rng, 15, 0.12, (0.4, 0.75)),
        frond(rng, 13, -0.16, (0.35, 0.7)),
        frond(rng, 24, 0.08, (0.4, 0.7)),
        sprig(rng, bramble, 22, 0.17, 1.3, True, (0.3, 0.7)),
        tuft(rng, 46, 0.7, 5.0),
        tuft(rng, 34, 1.0, 5.5),
        tuft(rng, 40, 0.28, 6.0),
        tuft(rng, 34, 0.55, 4.0, 9),
    ]
    atlas = Image.new("RGBA", (CELL * 4, CELL * 4))
    for i, im in enumerate(cells):
        small = im.resize((CELL, CELL), Image.LANCZOS)
        # A clear border keeps a card's edge from picking up its neighbour.
        a = np.asarray(small).copy()
        a[:3, :, 3] = 0
        a[:, :3, 3] = 0
        a[:, -3:, 3] = 0
        atlas.paste(bleed(Image.fromarray(a, "RGBA")), ((i % 4) * CELL, (i // 4) * CELL))
    atlas.save(path, quality=92, method=4, exact=True)


def tile_noise(rng, size, cells, octaves=4):
    """Tileable smooth noise in 0..1."""
    out = np.zeros((size, size), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        n = cells * 2**o
        g = rng.random((n, n), dtype=np.float32)
        t = np.arange(size, dtype=np.float32) * n / size
        i = t.astype(int)
        f = t - i
        f = f * f * (3 - 2 * f)
        a = g[i % n][:, i % n]
        b = g[i % n][:, (i + 1) % n]
        c = g[(i + 1) % n][:, i % n]
        e = g[(i + 1) % n][:, (i + 1) % n]
        fx, fy = f[None, :], f[:, None]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + e * fx) * fy)
        total += amp
        amp *= 0.5
    return out / total


def stamp(d, h, poly, fill, lum, size):
    """Draw a polygon wrapped at the tile edge into colour and height layers."""
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    for ox in (-size, 0, size):
        for oy in (-size, 0, size):
            if max(xs) + ox < 0 or min(xs) + ox > size or max(ys) + oy < 0 or min(ys) + oy > size:
                continue
            moved = [(x + ox, y + oy) for x, y in poly]
            d.polygon(moved, fill=fill)
            if h is not None:
                h.polygon(moved, fill=lum)


def ground(path, base, variation, scatter, seed):
    """A tileable floor: noisy base colour, then `scatter` draws objects on top."""
    nrng = np.random.default_rng(seed)
    size = TILE * 2
    lo = tile_noise(nrng, size, 6)
    hi = tile_noise(nrng, size, 48, 3)
    mix = np.clip(lo * 0.6 + hi * 0.4, 0, 1)[..., None]
    a, b = np.array(base, np.float32), np.array(variation, np.float32)
    rgb = (a * (1 - mix) + b * mix) * (0.75 + 0.5 * hi[..., None])
    im = Image.fromarray(np.uint8(np.clip(rgb, 0, 255)))
    height = Image.fromarray(np.uint8(np.clip(hi * 110, 0, 255)))
    scatter(random.Random(seed), ImageDraw.Draw(im), ImageDraw.Draw(height), size)
    im = im.resize((TILE, TILE), Image.LANCZOS)
    height = height.filter(ImageFilter.GaussianBlur(1.2)).resize((TILE, TILE), Image.LANCZOS)
    im.putalpha(height)
    im.save(path, quality=90, method=4, exact=True)


# Dull browns only: orange is kept for fire and embers (palette rule).
OAK_DEAD = [(98, 72, 54), (112, 82, 58), (82, 58, 46), (124, 100, 74), (70, 54, 45), (104, 86, 68)]


def scatter_leaves(count, colours, size_range):
    def run(rng, d, h, size):
        for k in range(count):
            t = k / count
            x, y = rng.uniform(0, size), rng.uniform(0, size)
            n = rng.uniform(*size_range)
            ang = rng.uniform(0, 2 * math.pi)
            outline = oak_leaf(n, n * rng.uniform(0.42, 0.66))
            c = rng.choice(colours)
            v = rng.uniform(0.55, 1.12) * (0.62 + 0.4 * t)
            poly = place(outline, x, y, ang)
            stamp(d, None, [(px + 5, py + 6) for px, py in poly], (20, 14, 11), 0, size)
            stamp(d, h, poly, tuple(int(q * v) for q in c), int(90 + 130 * t), size)
            lit = tuple(min(255, int(q * v * 1.3)) for q in c)
            stamp(d, None, place(outline[: len(outline) // 2], x, y, ang), lit, 0, size)
            if k % 14 == 0:  # a fallen twig among them
                a2 = rng.uniform(0, 2 * math.pi)
                twig = place([(-3, 0), (3, 0), (1.5, 130), (-1.5, 130)], x, y, a2)
                stamp(d, h, twig, (52, 42, 34), 200, size)

    return run


def scatter_moss(rng, d, h, size):
    cols = [(56, 66, 36), (74, 82, 42), (44, 55, 32), (92, 94, 52), (64, 72, 42)]
    for k in range(26000):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        n = rng.uniform(12, 34)
        ang = rng.uniform(0, 2 * math.pi)
        v = rng.uniform(0.55, 1.1) * (0.6 + 0.45 * k / 26000)
        c = tuple(int(q * v) for q in rng.choice(cols))
        stamp(d, h, place([(-3, 0), (3, 0), (0, n)], x, y, ang), c, int(70 + 130 * k / 26000), size)
    scatter_leaves(170, OAK_DEAD, (34, 52))(rng, d, h, size)


def scatter_mud(rng, d, h, size):
    for k in range(1500):  # stones trodden into the road
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        r = rng.uniform(5, 13) if k % 12 else rng.uniform(18, 40)
        n = 9
        poly = [
            (x + math.cos(2 * math.pi * i / n) * r * rng.uniform(0.75, 1.1),
             y + math.sin(2 * math.pi * i / n) * r * rng.uniform(0.6, 0.95))
            for i in range(n)
        ]
        v = rng.uniform(0.55, 1.0)
        stamp(d, None, [(px + 4, py + 5) for px, py in poly], (22, 18, 16), 0, size)
        stamp(d, h, poly, (int(104 * v), int(98 * v), int(92 * v)), 190, size)
        cap = [((px - x) * 0.6 + x - r * 0.12, (py - y) * 0.6 + y - r * 0.15) for px, py in poly]
        stamp(d, None, cap, (int(128 * v), int(121 * v), int(112 * v)), 0, size)
    scatter_leaves(420, OAK_DEAD, (30, 50))(rng, d, h, size)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    build_atlas(os.path.join(out, "foliage_atlas.webp"))
    ground(os.path.join(out, "floor_litter.webp"), (42, 34, 29), (58, 47, 39),
           scatter_leaves(9000, OAK_DEAD, (36, 62)), 11)
    ground(os.path.join(out, "floor_moss.webp"), (34, 44, 20), (62, 70, 30), scatter_moss, 12)
    ground(os.path.join(out, "floor_mud.webp"), (48, 40, 34), (76, 64, 54), scatter_mud, 13)


if __name__ == "__main__":
    main()
