"""Lay out the finished renders as the three PROPOSED board images (Pillow only).

python compose_board.py RENDER_DIR OUT_DIR
Reads RENDER_DIR/FIGURE.png and FIGURE_mask.png (render_figure.py at 430 pixels per metre, 800 x 1000), plus the
close-ups FIGURE_NAME.png and ring_hauberk_female.png. Writes gear_fit_board.jpg, gear_fit_both_heroes.jpg,
gear_fit_true_size.jpg and gear_fit_closeups.jpg.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1:3]
PPM = 430  # pixels per metre in the source renders
GAME = 60  # pixels per metre in the game at 1080p
FIGS = [
    ("ring_hauberk", "Ring Hauberk", "Plate, band 3", "with Ring Coif and Iron Sparth"),
    ("ember_lit", "Quilted Ember-Lit Mail", "Plate and Cloth, band 4", "with Ember-Lit Helm, Bearded Axe and Targe"),
    ("kern_jerkin", "Kern Jerkin", "Leather, band 5", "with Kern Hood, wool mantle and Kern Bow"),
    ("ogham_robe", "Ogham-Stitched Robe", "Cloth, band 4", "with Ogham-Stitched Cowl and Ogham Staff"),
    ("brigandine", "Sturdy Brigandine", "Plate and Leather, band 3", "with Sturdy Kettle Hat and Iron Hand Axe"),
    ("waxed_coat", "Quilted Waxed Coat", "Leather and Cloth, band 4", "with Hooded Mantle and Kern Skeans"),
]
CLOSE = [
    ("ring_hauberk", "chest", "Ring Coif cape over the mail, one iron lame a side, ember in the mail"),
    ("ring_hauberk", "hands", "Both fists closed on the sparth's haft"),
    ("ember_lit", "chest", "Tabard over mail; the stitches carry a faint ember light"),
    ("kern_jerkin", "chest", "Laced jerkin under the fringed mantle and hood"),
    ("brigandine", "chest", "Plate rows and rivets under a dark hide face"),
    ("waxed_coat", "chest", "Waxed coat under the Hooded Mantle, cloth-wrapped cuffs"),
]
INK, DIM, BG = (222, 224, 228), (158, 166, 178), (18, 22, 30)


def font(size, bold=False):
    for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""),
              "/usr/share/fonts/truetype/liberation/LiberationSans-%s.ttf" % ("Bold" if bold else "Regular")):
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default(size)


def load(name):
    return Image.open(os.path.join(SRC, name + ".png"))


def save(im, name, limit=690_000):
    p = os.path.join(OUT, name)
    for q in range(93, 60, -2):
        im.save(p, quality=q, subsampling=0)
        if os.path.getsize(p) < limit:
            break
    print(name, im.size, os.path.getsize(p) // 1024, "KB, quality", q)


def header(d, w, title, sub):
    d.text((36, 22), title, font=font(38, True), fill=INK)
    d.text((36, 72), sub, font=font(22), fill=DIM)
    s = "PROPOSED mock-up"
    b = d.textlength(s, font=font(28, True))
    d.rectangle((w - b - 64, 24, w - 32, 72), outline=(190, 194, 200), width=2)
    d.text((w - b - 48, 31), s, font=font(28, True), fill=INK)


def board():
    w, h, top, cap = 800, 1000, 112, 108
    im = Image.new("RGB", (3 * w, top + 2 * (h + cap)), BG)
    d = ImageDraw.Draw(im)
    header(d, im.width, "Gear fit board: six key pieces on the hero's own body",
           "Game camera angle (45 degrees round, 35 degrees down). Rough fit renders, not final models or textures.")
    for i, (f, name, mat, extra) in enumerate(FIGS):
        x, y = (i % 3) * w, top + (i // 3) * (h + cap)
        im.paste(load(f).convert("RGB"), (x, y))
        d.text((x + 30, y + h + 10), "%d  %s" % (i + 1, name), font=font(34, True), fill=INK)
        d.text((x + 30, y + h + 54), mat, font=font(23), fill=DIM)
        d.text((x + 30, y + h + 80), extra, font=font(23), fill=DIM)
    for k in (1, 2):
        d.line((k * w, top, k * w, im.height), fill=BG, width=6)
    save(im, "gear_fit_board.jpg")


def both_heroes():
    w, h, top, cap = 800, 1000, 112, 64
    im = Image.new("RGB", (2 * w, top + h + cap), BG)
    d = ImageDraw.Draw(im)
    header(d, im.width, "One harness, both heroes", "Same Ring Hauberk design, fitted again on each body.")
    for i, (f, name) in enumerate((("ring_hauberk", "Male hero, 1.84 m"), ("ring_hauberk_female", "Female hero, 1.74 m"))):
        im.paste(load(f).convert("RGB"), (i * w, top))
        d.text((i * w + 30, top + h + 12), name, font=font(30, True), fill=INK)
    d.line((w, top, w, im.height), fill=BG, width=6)
    save(im, "gear_fit_both_heroes.jpg")


def true_size():
    n = len(FIGS)
    k = GAME / PPM
    sw, sh = round(800 * k), round(1000 * k)
    small, flat = [], []
    for f, *_ in FIGS:
        small.append(load(f).convert("RGB").resize((sw, sh), Image.BOX))
        a = np.asarray(load(f + "_mask").convert("RGBA").resize((sw, sh), Image.BOX))[..., 3:4] / 255.0
        flat.append(Image.fromarray((np.array((150, 156, 166)) * (1 - a)).astype(np.uint8)))
    cell = 380
    W = cell * n + 60
    z = 3
    rows = [("In-game size at 1080p (60 pixels per metre), colour", small, 1), ("In-game size, flat black outline", flat, 1),
            ("The same pixels enlarged 3 times, colour", small, z), ("The same pixels enlarged 3 times, outline", flat, z)]
    H = 120 + sum(sh * m + 46 for _, _, m in rows) + 50
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    header(d, W, "True in-game size: does the outline read?", "View this image at 100% to see the first two rows as a player would.")
    y = 120
    for text, ims, m in rows:
        d.text((36, y + 4), text, font=font(22, True), fill=INK)
        y += 40
        for i, s in enumerate(ims):
            s = s.resize((sw * m, sh * m), Image.NEAREST)
            im.paste(s, (30 + i * cell + (cell - sw * m) // 2, y))
        y += sh * m + 6
    for i, (_, name, *_r) in enumerate(FIGS):
        t = "%d  %s" % (i + 1, name)
        d.text((30 + i * cell + (cell - d.textlength(t, font=font(21, True))) / 2, y + 8), t, font=font(21, True), fill=INK)
    save(im, "gear_fit_true_size.jpg")


def closeups():
    w, h, top, cap = 800, 760, 112, 52
    im = Image.new("RGB", (3 * w, top + 2 * (h + cap)), BG)
    d = ImageDraw.Draw(im)
    header(d, im.width, "Close-ups: how the pieces sit on the body", "Same models, same camera direction. The surface detail here is not visible at game size.")
    for i, (f, shot, text) in enumerate(CLOSE):
        x, y = (i % 3) * w, top + (i // 3) * (h + cap)
        im.paste(load("%s_%s" % (f, shot)).convert("RGB"), (x, y))
        d.text((x + 24, y + h + 12), text, font=font(20), fill=INK)
        if i % 3:
            d.line((x, y, x, y + h), fill=BG, width=6)
    save(im, "gear_fit_closeups.jpg")


if __name__ == "__main__":
    board()
    both_heroes()
    true_size()
    closeups()
