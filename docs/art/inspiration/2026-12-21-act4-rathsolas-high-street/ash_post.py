"""Falling ash, a gentle cold grade, a soft vignette and grain for the Rathsolas high street renders.
No rain: the city is dry and still smouldering.
Usage: python ash_post.py in.png out.jpg [ash_density] [shadow_lift]
shadow_lift > 1 opens up the darkest tones (a gamma on the low end only) without greying the highlights.
"""
import random
import sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
dens = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
lift = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
im = Image.open(src).convert("RGB")
if lift != 1.0:
    lut = [int(255 * ((v / 255) ** (1 / lift) * (1 - v / 255) + (v / 255) * (v / 255))) for v in range(256)]
    im = im.point(lut * 3)
W, H = im.size
random.seed(73)
far = Image.new("L", im.size, 0)
near = Image.new("L", (W // 4, H // 4), 0)
df, dn = ImageDraw.Draw(far), ImageDraw.Draw(near)
for _ in range(int(W * H / 3200 * dens)):  # small flakes, drifting slightly
    x, y = random.uniform(0, W), random.uniform(0, H)
    r = random.uniform(0.5, 1.4)
    dx = random.uniform(0.6, 2.2)
    df.ellipse([x - r - dx, y - r * 0.7, x + r + dx, y + r * 0.7], fill=random.randint(50, 130))
for _ in range(int(40 * dens)):  # out-of-focus flakes close to the lens, drawn at quarter size
    x, y = random.uniform(0, W / 4), random.uniform(0, H / 4)
    r = random.uniform(0.8, 2.2)
    dn.ellipse([x - r, y - r, x + r, y + r], fill=random.randint(30, 90))
far = far.filter(ImageFilter.GaussianBlur(0.7))
near = near.filter(ImageFilter.GaussianBlur(1.6)).resize(im.size, Image.BILINEAR)
ash = Image.new("RGB", im.size, (165, 163, 160))
im = Image.composite(ash, im, far.point(lambda v: int(v * 0.5)))
im = Image.composite(ash, im, near.point(lambda v: int(v * 0.4)))
# vignette, drawn at quarter size and blurred
vg = Image.new("L", (W // 4, H // 4), 0)
ImageDraw.Draw(vg).ellipse([-W // 16, -H // 14, W // 4 + W // 16, H // 4 + H // 14], fill=255)
vg = vg.filter(ImageFilter.GaussianBlur(W // 40)).resize(im.size, Image.BILINEAR)
im = Image.composite(im, ImageEnhance.Brightness(im).enhance(0.72), vg)
im = ImageEnhance.Color(im).enhance(0.95)
im = ImageEnhance.Contrast(im).enhance(1.03)
noise = Image.effect_noise(im.size, 10).convert("RGB")
im = Image.blend(im, noise, 0.03)
im.save(dst, quality=90)
print("wrote", dst)
