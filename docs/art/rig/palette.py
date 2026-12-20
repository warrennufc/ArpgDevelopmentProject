from PIL import Image, ImageDraw, ImageFont
F='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'; FB='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
groups=[
 ("World: the Long Dusk (cold, low saturation)",[("Dusk black","#07090C"),("Ash slate","#2A2D31"),("Wet sand","#1E1E1F"),("Drift timber","#4B4038"),("Bone","#CFC6B0"),("Moonlight","#9FB4D0"),("Sea black-blue","#0C1A24")]),
 ("Ember: player, fire, safety (the only warm colours)",[("Ember core","#FF8A2A"),("Flame gold","#FFC46A"),("Hearth amber","#FFA040"),("Ember rust","#7A3F24")]),
 ("Reserved gameplay signals",[("Gloam eye / hostile","#B6FF3A"),("Telegraph red","#E0352B"),("Player ring","#E8742A"),("UI text","#E8E2D4"),("UI panel","#121416")]),
 ("Loot rarity (label, beam, item frame)",[("Common","#CFC8B8"),("Magic","#6A9BE8"),("Rare","#E8C547"),("Unique (starglass)","#C8A8FF")]),
 ("Act accents",[("A1 foam","#7D8A92"),("A1 sea","#0C1A24"),("A2 snow","#A6B0BB"),("A2 rock","#353B45"),("A2 ice","#47C8FF"),("A3 moss","#1E2B22"),("A3 spore teal","#3AFFD0"),("A3 bloom violet","#B45CFF"),("A4 char","#1B1A19"),("A4 tarnished gilt","#8A6A2C")]),
 ("Peoples (class accents)",[("Warrior iron","#6D6A66"),("Warrior rust","#7A3F24"),("Warrior fur","#4A3B2E"),("Ranger sea-green","#3F6A62"),("Ranger sailcloth","#8A8470"),("Ranger leather","#5A3F2A"),("Wizard robe","#C9C4B8"),("Wizard wrap","#2B2838"),("Wizard glyph","#7A8CFF")]),
]
W=1920; sw=150; pad=40
H=pad+70+sum(60+sw+50 for _ in groups)
im=Image.new('RGB',(W,H),'#121416'); d=ImageDraw.Draw(im)
d.text((pad,pad),"Emberfall palette v0.1",font=ImageFont.truetype(FB,40),fill='#E8E2D4')
y=pad+70; ft=ImageFont.truetype(FB,24); fl=ImageFont.truetype(F,17)
for title,cols in groups:
    d.text((pad,y+18),title,font=ft,fill='#E8E2D4'); y+=60
    for i,(n,h) in enumerate(cols):
        x=pad+i*(sw+28)
        d.rounded_rectangle([x,y,x+sw,y+sw],radius=10,fill=h,outline='#2e3236')
        d.text((x,y+sw+6),n,font=fl,fill='#CFC8B8'); d.text((x,y+sw+26),h,font=fl,fill='#8a8780')
    y+=sw+50
im.save(__import__('os').environ.get('OUT','out')+'/00_palette.png'); print(im.size)
