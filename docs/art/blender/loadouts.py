"""Compose the six-loadout board.  python loadouts.py RENDER_DIR OUT.png  (L_* main, A_* second setup)"""
import sys

from PIL import Image, ImageDraw, ImageFont

D, OUT = sys.argv[1], sys.argv[2]
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
f_t, f_l, f_s = ImageFont.truetype(BOLD, 40), ImageFont.truetype(BOLD, 24), ImageFont.truetype(FONT, 20)
TW, TH = 560, 770
rows = [[("L_w", "Warrior: two-handed", "Long axe (sparth)"), ("L_r", "Ranger: bow", "Yew longbow, quiver"),
         ("L_m", "Mage: staff", "Staff with starglass shard")],
        [("A_w", "Warrior: one-hand + shield", "Bearded axe, round targe"),
         ("A_r", "Ranger: paired daggers", "Two skeans"), ("A_m", "Mage: wand + focus", "Wand, caged starglass")]]
board = Image.new("RGB", (TW * 3, 100 + TH * 2 + 10), (10, 13, 22))
dr = ImageDraw.Draw(board)
dr.text((28, 30), "Emberfall - six loadouts (two weapon setups per class)", font=f_t, fill=(225, 228, 235))
for r, row in enumerate(rows):
    for c, (n, name, sub) in enumerate(row):
        x, y = c * TW, 100 + r * TH
        board.paste(Image.open(f"{D}/{n}.png").resize((TW, TH)), (x, y))
        dr.text((x + 18, y + TH - 70), name, font=f_l, fill=(235, 237, 242))
        dr.text((x + 18, y + TH - 36), sub, font=f_s, fill=(205, 210, 220))
board.save(OUT)
