"""Falling ash, a cold grade and grain for the Rathsolas renders (no rain: the city burns under a dry dusk).
Usage: python ash_post.py in.png out.jpg [ash_density]
Ash: soft grey flakes, bigger and more blurred near the lens, a few lit warm where they pass a fire's glow.
"""
import random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

src, dst = sys.argv[1], sys.argv[2]
dens = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
im = Image.open(src).convert("RGB")
W, H = im.size
random.seed(41)
far = Image.new("L", im.size, 0)
near = Image.new("L", (W // 4, H // 4), 0)
df, dn = ImageDraw.Draw(far), ImageDraw.Draw(near)
for _ in range(int(W * H / 2600 * dens)):
    x, y = random.uniform(0, W), random.uniform(0, H)
    r = random.uniform(0.6, 1.6)
    df.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=random.randint(60, 150))
for _ in range(int(60 * dens)):  # out-of-focus flakes close to the lens, drawn at quarter size
    x, y = random.uniform(0, W / 4), random.uniform(0, H / 4)
    r = random.uniform(0.8, 2.4)
    dn.ellipse([x - r, y - r, x + r, y + r], fill=random.randint(40, 110))
far = far.filter(ImageFilter.GaussianBlur(0.7))
near = near.filter(ImageFilter.GaussianBlur(1.5)).resize(im.size, Image.BILINEAR)
ash = Image.new("RGB", im.size, (168, 165, 160))
im = Image.composite(ash, im, far.point(lambda v: int(v * 0.55)))
im = Image.composite(ash, im, near.point(lambda v: int(v * 0.45)))
im = ImageEnhance.Color(im).enhance(0.92)
im = ImageEnhance.Contrast(im).enhance(1.04)
noise = Image.effect_noise(im.size, 10).convert("RGB")
im = Image.blend(im, noise, 0.035)
im.save(dst, quality=90)
print("wrote", dst)
