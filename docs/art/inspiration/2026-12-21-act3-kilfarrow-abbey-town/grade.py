"""Kilfarrow pack grade: the camera-side half of the graphical ambience.

Usage: python3 grade.py IN.png OUT.jpg   (env RAIN=0..1 drizzle amount, SAT=saturation, CA=chromatic aberration px at the corners)

Order, as a game post stack would run it: bloom from the light sources -> lamp-lit drizzle -> split-tone grade
(cool shadows, warm highlights) -> vignette -> subtle chromatic aberration -> film grain. Plain Pillow + numpy, no other code loaded.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
RAIN = float(os.environ.get("RAIN", "0.25"))
SAT = float(os.environ.get("SAT", "1.0"))
CA = float(os.environ.get("CA", "1.2"))
rng = np.random.default_rng(1121)

im = Image.open(src).convert("RGB")
W, Hh = im.size
a = np.asarray(im).astype(np.float32) / 255.0
lum = a @ np.array([0.2126, 0.7152, 0.0722], np.float32)

# 1. bloom: only what is really bright (flames, lamps, glowing panes) spills, done at quarter size
q = (W // 4, Hh // 4)
bright = np.clip((lum - 0.62) / 0.38, 0, 1)[..., None] * a
bq = Image.fromarray((bright * 255).astype(np.uint8)).resize(q, Image.BILINEAR)
b1 = np.asarray(bq.filter(ImageFilter.GaussianBlur(3)).resize((W, Hh), Image.BILINEAR)).astype(np.float32) / 255.0
b2 = np.asarray(bq.filter(ImageFilter.GaussianBlur(12)).resize((W, Hh), Image.BILINEAR)).astype(np.float32) / 255.0
a = a + 0.35 * b1 + 0.3 * b2 * np.array([1.0, 0.85, 0.7], np.float32)

# 2. drizzle: fine slanted streaks, visible only where something bright is behind them (lamps, fires, sky)
if RAIN > 0:
    layer = Image.new("L", (W, Hh), 0)
    d = ImageDraw.Draw(layer)
    n = int(5200 * RAIN)
    xs = rng.uniform(-60, W, n)
    ys = rng.uniform(-40, Hh, n)
    ln = rng.uniform(10, 34, n)
    for x, y, l_ in zip(xs, ys, ln):
        d.line([(x, y), (x + l_ * 0.22, y + l_)], fill=int(rng.uniform(60, 160)), width=1)
    layer = layer.filter(ImageFilter.GaussianBlur(0.6))
    st = np.asarray(layer).astype(np.float32)[..., None] / 255.0
    lq = Image.fromarray((np.clip(lum, 0, 1) * 255).astype(np.uint8)).resize(q, Image.BILINEAR).filter(ImageFilter.GaussianBlur(6))
    back = np.asarray(lq.resize((W, Hh), Image.BILINEAR)).astype(np.float32)[..., None] / 255.0
    a = a + st * (0.03 + 0.32 * back ** 1.5) * np.array([1.0, 0.96, 0.9], np.float32)

# 3. grade: saturation, then split-tone (navy shadows, warm highlights), the dusk palette's ambient colour
l2 = (a @ np.array([0.2126, 0.7152, 0.0722], np.float32))[..., None]
a = l2 + (a - l2) * SAT
sh = np.clip(1 - l2 / 0.35, 0, 1)
hi = np.clip((l2 - 0.55) / 0.45, 0, 1)
a = a * (1 + sh * np.array([-0.04, -0.01, 0.06], np.float32) + hi * np.array([0.04, 0.01, -0.04], np.float32))

# 4. vignette
yy, xx = np.mgrid[0:Hh, 0:W].astype(np.float32)
r = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - Hh / 2) / (Hh / 2)) ** 2) / np.sqrt(2)
a = a * (1 - 0.32 * r[..., None] ** 2.2)

# 5. chromatic aberration: red scaled out, blue in, by CA pixels at the corners (subtle; zero at the centre)
a8 = (np.clip(a, 0, 1) * 255).astype(np.uint8)
if CA > 0:
    out = a8.copy()
    for ch, s in ((0, 1), (2, -1)):
        k = 1 + s * CA / (np.hypot(W, Hh) / 2)
        sw, shh = int(round(W * k)), int(round(Hh * k))
        c = Image.fromarray(a8[..., ch]).resize((sw, shh), Image.BICUBIC)
        if k > 1:
            ox, oy = (sw - W) // 2, (shh - Hh) // 2
            out[..., ch] = np.asarray(c.crop((ox, oy, ox + W, oy + Hh)))
        else:
            pad = Image.fromarray(a8[..., ch])
            pad.paste(c, ((W - sw) // 2, (Hh - shh) // 2))
            out[..., ch] = np.asarray(pad)
    a8 = out

# 6. grain
g = rng.normal(0, 2.2, (Hh, W, 1))
a8 = np.clip(a8.astype(np.int16) + g.astype(np.int16), 0, 255).astype(np.uint8)
Image.fromarray(a8).save(dst, quality=92)
print("graded", dst)
