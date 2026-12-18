"""Compose the Blender character board.  python board.py RENDER_DIR OUT.png"""
import sys

from PIL import Image, ImageDraw, ImageFont

D, OUT = sys.argv[1], sys.argv[2]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
f_t, f_l, f_s = ImageFont.truetype(BOLD, 40), ImageFont.truetype(BOLD, 22), ImageFont.truetype(FONT, 21)

tiles = [("f_body_front", "Base body (11k tris)"), ("f_body_tq", "17 bones, auto-skinned"),
         ("f_kit_front", "Warrior heavy kit"), ("f_kit_three_q", "Mail, aketon, bascinet"),
         ("f_kit_back", "Back"), ("f_hero", "Posed + long axe")]
W = 2400
board = Image.new("RGB", (W, 120 + 560 + 40 + 900 + 40), (10, 13, 22))
dr = ImageDraw.Draw(board)
dr.text((40, 36), "Emberfall - universal character in Blender (script-built blockout v0.3)", font=f_t, fill=(225, 228, 235))
for i, (n, label) in enumerate(tiles):
    im = Image.open(f"{D}/{n}.png").resize((400, 550))
    board.paste(im, (i * 400, 120))
    dr.text((i * 400 + 16, 120 + 515), label, font=f_l, fill=(230, 232, 238))
g = Image.open(f"{D}/f_game.png")
board.paste(g, (0, 720))
x = 1640
lines = [("In-game camera (45/35 ortho)", f_l), ("", f_s),
         ("One body, gear on 10 slots.", f_s), ("Worn pieces are cut from the body", f_s),
         ("surface and share its skin weights,", f_s), ("so any kit deforms with the same", f_s),
         ("skeleton. Weapons ride a hand bone.", f_s), ("", f_s),
         ("Kit total ~70k tris before LODs:", f_s), ("trim to 25-30k in production.", f_s), ("", f_s),
         ("Lighting: carried ember light, warm", f_s), ("brazier pool, cold rim, bloom.", f_s), ("", f_s),
         ("Exported: emberfall_warrior.glb", f_s), ("(skinned, Godot-ready).", f_s), ("", f_s),
         ("Blockout only: next pass adds a", f_s), ("sculpted face, real chain-mail", f_s),
         ("texture and hand-painted maps.", f_s)]
y = 750
for t, f in lines:
    dr.text((x, y), t, font=f, fill=(215, 220, 230))
    y += 34
board.save(OUT)
