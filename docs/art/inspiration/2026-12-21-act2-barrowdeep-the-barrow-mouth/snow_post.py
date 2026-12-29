# Copied unchanged from the cold-beacon pack (PR 112) so this pack runs on its own.
"""Falling snow, a cold grade and grain for the Slieve Morne Gap renders. Usage: snow_post.py in.png out.jpg [flakes_scale]
Flakes are soft discs in three depth layers (small and sharp far away, large and blurred close), drifting on a wind slant."""
import random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageChops

src, dst = sys.argv[1], sys.argv[2]
k = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0
im = Image.open(src).convert("RGB")
W, H = im.size
random.seed(11)
for layer, (count, rmin, rmax, blur, alpha) in enumerate(((2600, 0.6, 1.2, 0.3, 150), (700, 1.4, 2.4, 0.9, 140), (90, 3.5, 7.0, 2.8, 110))):
    m = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(m)
    for _ in range(int(count * k * W * H / (1600 * 900))):
        x, y = random.uniform(0, W), random.uniform(0, H)
        r = random.uniform(rmin, rmax)
        streak = r * 1.6  # a short slant: flakes falling in the wind during the exposure
        d.line([(x, y), (x - streak * 0.6, y - streak)], fill=random.randint(alpha // 2, alpha), width=max(1, int(r * 1.3)))
    m = m.filter(ImageFilter.GaussianBlur(blur))
    im = Image.composite(Image.new("RGB", im.size, (226, 230, 236)), im, m)
# cold grade: lift the blacks toward navy (never pure black), pull a touch of saturation
navy = Image.new("RGB", im.size, (14, 17, 26))
im = ImageChops.lighter(im, navy)
im = ImageEnhance.Color(im).enhance(0.92)
noise = Image.effect_noise(im.size, 10).convert("RGB")
im = Image.blend(im, noise, 0.035)
im.save(dst, quality=91)
print("wrote", dst)
