from PIL import Image, ImageDraw, ImageFont
import sys
F='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'; FB='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
import os; O=os.environ.get('OUT','out')+'/'
items=[("01_class_lineup.png","Warrior, Ranger, Wizard + Gloam wretch"),("02_class_silhouettes.png","Silhouette test: wide / tall-cloaked / narrow-staff"),
("03_combat_readability_test_floor.png","Combat readability on the alpha test floor"),("10_panel03_the_wreck.png","Panel 3: the wreck (Act 1)"),
("11_panel04_coast_town.png","Panel 4: coast town under the dead lighthouse"),("12_act2_mountains_mood.png","Act 2 mood: frozen pass, mine mouth, lamp slits"),
("13_act3_jungle_mood.png","Act 3 mood: glowing jungle"),("14_panel11_ruined_capital.png","Panel 11: ruined capital, the warm circle")]
tw,th=900,506; cols=2; pad=24; cap=44; top=90
rows=(len(items)+1)//2
W=pad+cols*(tw+pad); H=top+rows*(th+cap+pad)+pad
im=Image.new('RGB',(W,H),'#121416'); d=ImageDraw.Draw(im)
d.text((pad,28),"Emberfall art direction v0.1: early mock-ups",font=ImageFont.truetype(FB,34),fill='#E8E2D4')
f=ImageFont.truetype(F,20)
for i,(fn,c) in enumerate(items):
    x=pad+(i%cols)*(tw+pad); y=top+(i//cols)*(th+cap+pad)
    im.paste(Image.open(O+fn).convert('RGB').resize((tw,th),Image.LANCZOS),(x,y))
    d.text((x,y+th+10),c,font=f,fill='#CFC8B8')
im.save(O+'art_direction_board.png'); print(im.size)
