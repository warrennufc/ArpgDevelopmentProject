"""Compose the three-class lineup board.  python lineup.py RENDER_DIR OUT.png

Expects L_w/L_r/L_m (800x1100 studio) and G_warrior/G_ranger/G_mage (800x800 game camera).
"""
import sys

from PIL import Image, ImageDraw, ImageFont

D, OUT = sys.argv[1], sys.argv[2]
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
f_t, f_l, f_s = ImageFont.truetype(BOLD, 40), ImageFont.truetype(BOLD, 26), ImageFont.truetype(FONT, 20)
TW, TH, GH = 640, 880, 640
cols = [("L_w", "G_warrior", "Warrior (Gallowglass)", "Heavy kit: bascinet, mail, long axe"),
        ("L_r", "G_ranger", "Ranger (Kern)", "Light kit: hood, fringed mantle, longbow"),
        ("L_m", "G_mage", "Mage (Solasi)", "Caster kit: cowl, robe, glyph wraps, staff")]
board = Image.new("RGB", (TW * 3, 110 + TH + GH + 20), (10, 13, 22))
dr = ImageDraw.Draw(board)
dr.text((32, 34), "Emberfall - three classes, one body (kit blockouts on base character v1)", font=f_t,
        fill=(225, 228, 235))
for i, (s, g, name, sub) in enumerate(cols):
    x = i * TW
    board.paste(Image.open(f"{D}/{s}.png").resize((TW, TH)), (x, 110))
    dr.text((x + 20, 110 + TH - 78), name, font=f_l, fill=(235, 237, 242))
    dr.text((x + 20, 110 + TH - 40), sub, font=f_s, fill=(205, 210, 220))
    board.paste(Image.open(f"{D}/{g}.png").resize((TW, GH)), (x, 110 + TH))
dr.text((20, 110 + TH + GH - 34), "In-game camera (45/35 ortho), carried ember light, brazier, bloom", font=f_s,
        fill=(205, 210, 220))
board.save(OUT)
