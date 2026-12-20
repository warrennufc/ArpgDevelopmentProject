"""Add rain streaks, a cold grade and grain to a render. Usage: post.py in.png out.jpg
Env: RAIN (streak density, default 1.0; 0 = none), SAT (colour, default 0.85)."""
import os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGB"); W, H = im.size
random.seed(5)
rain = Image.new("L", im.size, 0); d = ImageDraw.Draw(rain)
for _ in range(int(W * H / 700 * float(os.environ.get("RAIN", "1.0")))):
    x, y, near = random.uniform(-100, W + 100), random.uniform(0, H), random.random() ** 2.4
    ln = 8 + near * 60
    d.line([(x, y), (x - ln * 0.18, y + ln)], fill=int(40 + near * 110), width=1 if near < 0.6 else 2)
rain = rain.filter(ImageFilter.GaussianBlur(1.0))
im = Image.composite(Image.new("RGB", im.size, (190, 200, 210)), im, rain.point(lambda v: int(v * 0.35)))
im = ImageEnhance.Color(im).enhance(float(os.environ.get("SAT", "0.85")))
noise = Image.effect_noise(im.size, 10).convert("RGB")
im = Image.blend(im, noise, 0.04)
im.save(dst, quality=90)
print("wrote", dst)
