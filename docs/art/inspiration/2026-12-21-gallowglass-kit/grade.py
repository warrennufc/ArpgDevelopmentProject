"""Interior grade for the gallowglass pack: soft bloom on the flames and window, navy shadows,
vignette and fine grain. No rain (the scene is indoors). Usage: python grade.py in.png out.jpg"""
import sys

import numpy as np
from PIL import Image, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGB")
W, H = im.size
a = np.asarray(im).astype(np.float32) / 255.0

# bloom: only the brightest parts (rushlight flame, slit window), blurred at quarter size
lum = a @ np.array([0.2126, 0.7152, 0.0722], np.float32)
hi = np.clip((lum - 0.72) / 0.28, 0, 1)[..., None] * a
small = Image.fromarray((hi * 255).astype(np.uint8)).resize((W // 4, H // 4), Image.BILINEAR)
glow = np.asarray(small.filter(ImageFilter.GaussianBlur(6)).resize((W, H), Image.BILINEAR)).astype(np.float32) / 255
a = 1 - (1 - a) * (1 - glow * 0.55)

# split tone: lift the deepest shadows toward navy so darkness is never pure black
shadow = np.clip(1 - lum / 0.18, 0, 1)[..., None]
a = a + shadow * np.array([0.004, 0.008, 0.02], np.float32)

# vignette
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
r = np.hypot((xx - W / 2) / (W / 2), (yy - H / 2) / (H / 2))
a *= (1 - 0.28 * np.clip(r - 0.45, 0, 1) ** 1.6)[..., None]

# grain
rng = np.random.default_rng(5)
a += rng.normal(0, 0.012, (H, W, 1)).astype(np.float32)

Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(dst, quality=90)
print("wrote", dst)
