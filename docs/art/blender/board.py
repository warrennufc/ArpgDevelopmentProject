"""Compose the base-character board.  python board.py RENDER_DIR OUT.png

Expects f_front, f_back, f_bones, f_head, f_hand, f_fist, f_hero (800x1100) in RENDER_DIR.
"""
import sys

from PIL import Image, ImageDraw, ImageFont

D, OUT = sys.argv[1], sys.argv[2]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
f_t, f_l, f_s = ImageFont.truetype(BOLD, 40), ImageFont.truetype(BOLD, 22), ImageFont.truetype(FONT, 21)
TW, TH = 480, 660
tiles = [("f_front", "Base body, front"), ("f_back", "Back"), ("f_bones", "56-bone skeleton"),
         ("f_head", "Head: eyes, lids, lips, ears"), ("f_hand", "Five-finger hands"),
         ("f_fist", "Weights test: fists, elbows, knee"), ("f_hero", "Same body, Warrior kit")]
W = TW * 4
board = Image.new("RGB", (W, 110 + TH * 2 + 20), (10, 13, 22))
dr = ImageDraw.Draw(board)
dr.text((32, 34), "Emberfall - base character model v1.1 (painted skin, rigging master)", font=f_t, fill=(225, 228, 235))
for i, (n, label) in enumerate(tiles):
    x, y = (i % 4) * TW, 110 + (i // 4) * TH
    board.paste(Image.open(f"{D}/{n}.png").resize((TW, TH)), (x, y))
    dr.text((x + 16, y + TH - 40), label, font=f_l, fill=(230, 232, 238))
x, y = 3 * TW + 24, 110 + TH + 24
notes = ["Game mesh: 22k triangles", "Detail: 2048 normal map baked", "from a 1.5M-triangle sculpt", "",
         "Skeleton: Godot humanoid names,", "fingers, toes, jaw, eyes, clavicles", "4 weights per vertex (glTF)", "",
         "One body for every class.", "Gear is cut from or skinned to it,", "so any item fits and deforms.", "",
         "Exported: emberfall_base_body.glb"]
for t in notes:
    dr.text((x, y), t, font=f_s, fill=(215, 220, 230))
    y += 33
board.save(OUT)
