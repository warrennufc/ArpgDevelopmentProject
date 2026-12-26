"""Mock-up boards for the hero variants: one board for the heroes, one for the heroines.

python3 heroes/board.py RENDER_PREFIX OUT_DIR [MALE_GLOB FEMALE_GLOB]
Reads RENDER_PREFIX<id>_face.png / _side.png / _body.png (heroes/mockup_render.py) for every hero file
in heroes/ and writes OUT_DIR/heroes_male.png and OUT_DIR/heroes_female.png.
"""
import glob
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
PREFIX, OUT = sys.argv[1], sys.argv[2]
GLOBS = sys.argv[3:5] if len(sys.argv) > 4 else ["m*_*.json", "f*_*.json"]  # hero files per board
TH = 560  # tile height
BG = (14, 18, 28)


def font(size):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/dejavu/DejaVuSans.ttf"):
        if os.path.exists(f):
            return ImageFont.truetype(f, size)
    return ImageFont.load_default()


def tile(hid, hero):
    ims = []
    for view in ("face", "side", "body"):
        p = "%s%s_%s.png" % (PREFIX, hid, view)
        if os.path.exists(p):
            im = Image.open(p).convert("RGB")
            ims.append(im.resize((round(im.width * TH / im.height), TH), Image.LANCZOS))
    w = sum(i.width for i in ims) + 8 * (len(ims) - 1)
    t = Image.new("RGB", (w, TH + 46), BG)
    x = 0
    for im in ims:
        t.paste(im, (x, 46))
        x += im.width + 8
    d = ImageDraw.Draw(t)
    num = hid.split("_")[0].upper()
    d.text((4, 8), "%s  %s" % (num, hero["name"]), fill=(232, 222, 205), font=font(26))
    return t


def board(pattern, title, path):
    hs = sorted(glob.glob(os.path.join(HERE, pattern)))
    tiles = [tile(os.path.basename(h)[:-5], json.load(open(h))) for h in hs]
    tiles = [t for t in tiles if t.width > 50]
    cols = 2
    rows = (len(tiles) + cols - 1) // cols
    cw = max(t.width for t in tiles)
    W, H = cols * cw + (cols + 1) * 24, rows * (TH + 46) + (rows + 1) * 24 + 70
    b = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(b)
    d.text((24, 22), title, fill=(240, 196, 140), font=font(34))
    for i, t in enumerate(tiles):
        r, c = divmod(i, cols)
        b.paste(t, (24 + c * (cw + 24), 70 + 24 + r * (TH + 46 + 24)))
    b.save(path)
    print("WROTE", path, b.size)


board(GLOBS[0], "Emberfall heroes: look-dev mock-ups (castaway rags)",
      os.path.join(OUT, "heroes_male.png"))
board(GLOBS[1], "Emberfall heroines: look-dev mock-ups (castaway rags)",
      os.path.join(OUT, "heroes_female.png"))
