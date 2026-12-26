"""Interior grade for the nest render: cold split-tone, soft vignette and fine grain, no rain (it is indoors).
Usage: python grade.py in.png out.jpg"""
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGB")
W, H = im.size
# cold shadows, neutral highlights
r, g, b = im.split()
b = b.point(lambda v: min(255, int(v * 1.04 + 4)))
r = r.point(lambda v: int(v * 0.97))
im = Image.merge("RGB", (r, g, b))
im = ImageEnhance.Contrast(im).enhance(1.06)
im = ImageEnhance.Color(im).enhance(0.9)
# vignette (drawn at quarter size, blurred, scaled up)
vg = Image.new("L", (W // 4, H // 4), 0)
ImageDraw.Draw(vg).ellipse((-W // 16, -H // 14, W // 4 + W // 16, H // 4 + H // 14), fill=255)
vg = vg.filter(ImageFilter.GaussianBlur(W // 40)).resize((W, H))
dark = ImageEnhance.Brightness(im).enhance(0.72)
im = Image.composite(im, dark, vg)
# grain
noise = Image.effect_noise((W, H), 12).convert("RGB")
im = ImageChops.add(Image.blend(im, noise, 0.035), Image.new("RGB", (W, H), (0, 0, 0)))
im.save(dst, quality=91)
print("wrote", dst)
