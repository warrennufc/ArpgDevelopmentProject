"""Render the hit and death VFX mock-up sheet for issue #14.

Draws hit sparks per damage type, Sluagh death reactions per damage type,
a melee chaser silhouette and a colour-clash proof (CIEDE2000) for the
reserved signal colours. Pure Pillow; run from the repo root:

    python3 docs/art/vfx/make_hit_death_sheet.py

Writes docs/art/vfx/hit_death_vfx_sheet.png and prints the colour table.
Everything here is original placeholder art.
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).with_name("hit_death_vfx_sheet.png")
W, H = 2400, 1560
RNG = random.Random(14)

# Palette. Reserved signals come from docs/art/art-direction.md (PR #20).
FLOOR_WHITE = (236, 236, 232)
FLOOR_DARK = (22, 28, 44)  # Long Dusk navy, never pure black
INK = (18, 20, 26)
TEXT = (226, 228, 234)
SUB = (150, 158, 176)
BG = (12, 14, 20)

DAMAGE = {
    # name: (core, spark, glow)
    "Physical": ((255, 255, 255), (255, 214, 130), (255, 236, 190)),
    "Fire": ((255, 236, 170), (255, 138, 42), (255, 96, 24)),
    "Frost": ((236, 248, 255), (140, 206, 255), (96, 170, 240)),
    "Lightning": ((250, 248, 255), (190, 172, 255), (150, 120, 255)),
    "Chaos": ((40, 14, 58), (124, 62, 178), (74, 30, 110)),
}

SIGNALS = {
    "Telegraph red": (224, 53, 43),
    "Blood (living)": (94, 11, 18),
    "Sluagh ichor": (20, 16, 24),
    "Hostile green": (182, 255, 58),
    "Chaos purple": (74, 30, 110),
    "Lightning violet": (190, 172, 255),
    "Player ember": (255, 138, 42),
    "Unique amber-gold": (232, 162, 28),
}

# Pairs that must never be confused in a fight. Minimum CIEDE2000 distance.
CLASH_PAIRS = [
    ("Telegraph red", "Blood (living)"),
    ("Telegraph red", "Sluagh ichor"),
    ("Telegraph red", "Player ember"),
    ("Blood (living)", "Sluagh ichor"),
    ("Chaos purple", "Hostile green"),
    ("Chaos purple", "Lightning violet"),
    ("Chaos purple", "Sluagh ichor"),
    ("Player ember", "Unique amber-gold"),
]
MIN_DE = 12.0


def font(size: int) -> ImageFont.ImageFont:
    for name in ("DejaVuSans-Bold.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


# --- colour science -------------------------------------------------------


def _lin(c: float) -> float:
    c /= 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def to_lab(rgb):
    r, g, b = (_lin(v) for v in rgb)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883

    def f(t):
        return t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116

    fx, fy, fz = f(x), f(y), f(z)
    return 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)


def delta_e2000(c1, c2) -> float:
    l1, a1, b1 = to_lab(c1)
    l2, a2, b2 = to_lab(c2)
    cbar = (math.hypot(a1, b1) + math.hypot(a2, b2)) / 2
    g = 0.5 * (1 - math.sqrt(cbar**7 / (cbar**7 + 25**7)))
    a1p, a2p = a1 * (1 + g), a2 * (1 + g)
    c1p, c2p = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1p = math.degrees(math.atan2(b1, a1p)) % 360
    h2p = math.degrees(math.atan2(b2, a2p)) % 360
    dlp, dcp = l2 - l1, c2p - c1p
    dh = h2p - h1p
    if c1p * c2p == 0:
        dh = 0
    elif dh > 180:
        dh -= 360
    elif dh < -180:
        dh += 360
    dhp = 2 * math.sqrt(c1p * c2p) * math.sin(math.radians(dh / 2))
    lbar, cbarp = (l1 + l2) / 2, (c1p + c2p) / 2
    if c1p * c2p == 0:
        hbar = h1p + h2p
    elif abs(h1p - h2p) <= 180:
        hbar = (h1p + h2p) / 2
    else:
        hbar = (h1p + h2p + 360) / 2 if h1p + h2p < 360 else (h1p + h2p - 360) / 2
    t = (
        1
        - 0.17 * math.cos(math.radians(hbar - 30))
        + 0.24 * math.cos(math.radians(2 * hbar))
        + 0.32 * math.cos(math.radians(3 * hbar + 6))
        - 0.20 * math.cos(math.radians(4 * hbar - 63))
    )
    sl = 1 + 0.015 * (lbar - 50) ** 2 / math.sqrt(20 + (lbar - 50) ** 2)
    sc = 1 + 0.045 * cbarp
    sh = 1 + 0.015 * cbarp * t
    dtheta = 30 * math.exp(-(((hbar - 275) / 25) ** 2))
    rc = 2 * math.sqrt(cbarp**7 / (cbarp**7 + 25**7))
    rt = -math.sin(math.radians(2 * dtheta)) * rc
    return math.sqrt(
        (dlp / sl) ** 2
        + (dcp / sc) ** 2
        + (dhp / sh) ** 2
        + rt * (dcp / sc) * (dhp / sh)
    )


# --- drawing helpers ------------------------------------------------------


def glow(img: Image.Image, draw_fn, radius: int) -> None:
    """Draw onto a transparent layer, blur it, add it, then draw it sharp."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(layer))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(radius)))
    img.alpha_composite(layer)


def iso_ellipse(d, cx, cy, r, **kw):
    d.ellipse((cx - r, cy - r * 0.5, cx + r, cy + r * 0.5), **kw)


def floor_tile(img, box, dark: bool) -> None:
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    tile = Image.new("RGBA", (w, h), (FLOOR_DARK if dark else FLOOR_WHITE) + (255,))
    d = ImageDraw.Draw(tile)
    grid = (34, 42, 62) if dark else (214, 214, 208)
    for i in range(-2 * h, w + 2 * h, 28):
        d.line((i, h, i + h * 2, 0), fill=grid)
        d.line((i, 0, i + h * 2, h), fill=grid)
    d.rectangle((0, 0, w - 1, h - 1), outline=(60, 66, 84), width=2)
    img.alpha_composite(tile, (x0, y0))


def sluagh_body(d, cx, cy, scale=1.0, lean=0.0, fill=INK, eyes=True):
    """Hunched drowned rower: bent spine, long arms, oar. Original design."""
    s = scale
    iso_ellipse(d, cx, cy, 34 * s, fill=(0, 0, 0, 70))
    hx = cx + (18 + lean) * s
    d.polygon(
        [
            (cx - 16 * s, cy),
            (cx - 20 * s, cy - 46 * s),
            (cx - 8 * s, cy - 84 * s),
            (hx, cy - 96 * s),
            (hx + 14 * s, cy - 78 * s),
            (cx + 12 * s, cy - 44 * s),
            (cx + 16 * s, cy),
        ],
        fill=fill,
    )
    d.ellipse((hx - 12 * s, cy - 118 * s, hx + 12 * s, cy - 92 * s), fill=fill)
    d.line((hx + 4 * s, cy - 84 * s, hx + 34 * s, cy - 30 * s), fill=fill, width=int(9 * s))
    d.line((cx - 6 * s, cy - 80 * s, cx - 40 * s, cy - 120 * s), fill=fill, width=int(6 * s))
    d.polygon(
        [
            (cx - 40 * s, cy - 120 * s),
            (cx - 58 * s, cy - 150 * s),
            (cx - 46 * s, cy - 156 * s),
            (cx - 34 * s, cy - 124 * s),
        ],
        fill=fill,
    )
    for k in range(5):
        x = cx - 14 * s + k * 7 * s
        d.line((x, cy - 4 * s, x + RNG.uniform(-3, 3) * s, cy + 10 * s), fill=fill, width=int(2 * s))
    if eyes:
        for ex in (hx - 4 * s, hx + 5 * s):
            d.ellipse((ex - 2.5 * s, cy - 108 * s, ex + 2.5 * s, cy - 103 * s), fill=SIGNALS["Hostile green"])


def burst(d, cx, cy, kind, crit=False):
    core, spark, glow_c = DAMAGE[kind]
    n = 18 if crit else 11
    reach = 86 if crit else 58
    rng = random.Random(hash(kind) & 0xFFFF)
    if kind == "Lightning":
        for _ in range(n // 2 + 2):
            pts = [(cx, cy)]
            ang = rng.uniform(0, math.tau)
            for step in range(5):
                r = reach * (step + 1) / 5
                a = ang + rng.uniform(-0.45, 0.45)
                pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r * 0.62))
            d.line(pts, fill=spark + (255,), width=3)
    elif kind == "Frost":
        for _ in range(n):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(0.5, 1.0) * reach
            tip = (cx + math.cos(a) * r, cy + math.sin(a) * r * 0.62)
            side = (math.cos(a + 1.57) * 5, math.sin(a + 1.57) * 5)
            d.polygon(
                [(cx + side[0], cy + side[1]), tip, (cx - side[0], cy - side[1])],
                fill=spark + (235,),
            )
    elif kind == "Chaos":
        for _ in range(n):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(0.3, 1.0) * reach
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r * 0.62
            rr = rng.uniform(6, 14)
            d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=glow_c + (220,), outline=spark + (255,), width=2)
    else:
        for _ in range(n):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(0.55, 1.0) * reach
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r * 0.62
            d.line((cx + math.cos(a) * 10, cy + math.sin(a) * 6, x, y), fill=spark + (255,), width=4 if crit else 3)
    cr = 22 if crit else 15
    d.ellipse((cx - cr, cy - cr * 0.8, cx + cr, cy + cr * 0.8), fill=core + (255,))
    if kind == "Chaos":
        d.ellipse((cx - cr, cy - cr * 0.8, cx + cr, cy + cr * 0.8), outline=spark + (255,), width=3)


def death_frame(img, cx, cy, kind, t):
    """t in {0,1,2}: impact, break, aftermath."""
    d = ImageDraw.Draw(img)
    core, spark, glow_c = DAMAGE[kind]
    ichor = SIGNALS["Sluagh ichor"]
    rng = random.Random(kind.__len__() * 31 + t)
    if t == 0:
        sluagh_body(d, cx, cy, 0.62, lean=-10)
        glow(img, lambda g: burst(g, cx + 4, cy - 50, kind), 6)
        return
    if t == 1:
        if kind == "Physical":
            sluagh_body(d, cx - 6, cy, 0.62, lean=-26)
            for _ in range(16):
                x, y = cx + rng.uniform(-40, 40), cy - rng.uniform(10, 80)
                d.ellipse((x - 4, y - 3, x + 4, y + 3), fill=ichor)
            for _ in range(5):
                x, y = cx + rng.uniform(-30, 40), cy - rng.uniform(20, 70)
                d.line((x, y, x + 10, y - 4), fill=(214, 206, 188), width=3)
        elif kind == "Fire":
            sluagh_body(d, cx, cy, 0.62, fill=(46, 22, 14))
            glow(img, lambda g: [g.polygon([(cx - 20 + k * 10, cy), (cx - 14 + k * 10, cy - 70 - rng.uniform(0, 30)), (cx - 8 + k * 10, cy)], fill=spark + (230,)) for k in range(4)], 8)
        elif kind == "Frost":
            sluagh_body(d, cx, cy, 0.62, fill=(150, 196, 226))
            for _ in range(8):
                x, y = cx + rng.uniform(-30, 30), cy - rng.uniform(10, 80)
                d.line((x, y, x + rng.uniform(-12, 12), y + rng.uniform(-12, 12)), fill=(236, 248, 255), width=2)
        elif kind == "Lightning":
            sluagh_body(d, cx, cy - 6, 0.62, fill=(30, 26, 34))
            glow(img, lambda g: [g.line([(cx + rng.uniform(-30, 30), cy - rng.uniform(0, 90)) for _ in range(4)], fill=spark + (255,), width=2) for _ in range(3)], 5)
        else:
            sluagh_body(d, cx, cy, 0.62, fill=(36, 18, 50))
            glow(img, lambda g: [g.ellipse((cx + rng.uniform(-40, 30), cy - rng.uniform(10, 100), cx + rng.uniform(32, 44), cy - rng.uniform(0, 8)), outline=spark + (200,), width=2) for _ in range(2)], 7)
        return
    # aftermath
    if kind == "Physical":
        iso_ellipse(d, cx, cy, 40, fill=ichor)
        iso_ellipse(d, cx + 8, cy - 2, 14, fill=(43, 36, 64))
        for _ in range(4):
            x = cx + rng.uniform(-40, 40)
            d.line((x, cy - 2, x + 12, cy + 2), fill=(214, 206, 188), width=3)
        for _ in range(3):
            x, y = cx + rng.uniform(-30, 30), cy - rng.uniform(60, 110)
            d.polygon([(x - 9, y), (x, y - 4), (x + 9, y), (x, y + 2)], fill=INK)
    elif kind == "Fire":
        iso_ellipse(d, cx, cy, 30, fill=(70, 64, 60))
        embers = [(cx + rng.uniform(-24, 24), cy - rng.uniform(0, 70)) for _ in range(14)]
        glow(img, lambda g: [g.ellipse((x - 2, y - 2, x + 2, y + 2), fill=core + (255,)) for x, y in embers], 3)
    elif kind == "Frost":
        for _ in range(10):
            x, y = cx + rng.uniform(-44, 44), cy + rng.uniform(-10, 10)
            d.polygon([(x, y - 10), (x + 6, y), (x, y + 4), (x - 6, y)], fill=(170, 214, 240), outline=(236, 248, 255))
    elif kind == "Lightning":
        iso_ellipse(d, cx, cy, 30, fill=(24, 22, 28))
        iso_ellipse(d, cx, cy, 30, outline=spark, width=2)
        for _ in range(3):
            x = cx + rng.uniform(-20, 20)
            d.line((x, cy, x + 2, cy - 30), fill=(120, 116, 128), width=2)
    else:
        layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
        g = ImageDraw.Draw(layer)
        for k in range(6):
            r = 12 + k * 5
            g.ellipse((cx - r, cy - 30 - k * 12 - r * 0.6, cx + r, cy - 30 - k * 12 + r * 0.6), fill=glow_c + (150 - k * 20,))
        img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(6)))
        iso_ellipse(d, cx, cy, 26, fill=(36, 18, 50))


def label(d, xy, text, size=22, fill=TEXT, anchor="la"):
    d.text(xy, text, font=font(size), fill=fill, anchor=anchor)


def main() -> int:
    img = Image.new("RGBA", (W, H), BG + (255,))
    d = ImageDraw.Draw(img)
    label(d, (60, 40), "Emberfall: hit and death VFX by damage type (mock-up v0.1)", 40)
    label(d, (60, 92), "Issue #14. Contact frame, no hit-stop: punch comes from flinch, flash, particles and sound on the same frame.", 22, SUB)

    names = list(DAMAGE)
    cell_w = (W - 120) // 5

    # Row 1: hit sparks on white and dusk floors, normal and crit.
    y0 = 150
    label(d, (60, y0), "1  Hit sparks (normal on white test floor, crit on Long Dusk floor)", 28)
    for i, kind in enumerate(names):
        x0 = 60 + i * cell_w
        floor_tile(img, (x0 + 6, y0 + 50, x0 + cell_w - 6, y0 + 220), False)
        floor_tile(img, (x0 + 6, y0 + 224, x0 + cell_w - 6, y0 + 394), True)
        d = ImageDraw.Draw(img)
        sluagh_body(d, x0 + cell_w // 2 + 40, y0 + 205, 0.7)
        glow(img, lambda g, k=kind, cx=x0 + cell_w // 2 + 30: burst(g, cx, y0 + 140, k), 8)
        sluagh_body(ImageDraw.Draw(img), x0 + cell_w // 2 + 40, y0 + 380, 0.7)
        glow(img, lambda g, k=kind, cx=x0 + cell_w // 2 + 30: burst(g, cx, y0 + 312, k, crit=True), 12)
        d = ImageDraw.Draw(img)
        label(d, (x0 + 16, y0 + 404), kind, 26)

    # Row 2: death reactions, three beats each.
    y1 = 600
    label(d, (60, y1), "2  Sluagh deaths: impact, break, aftermath (Sluagh never bleed red; black ichor, ash, bone, crows)", 28)
    notes = {
        "Physical": "ichor spray, bone chips, crows lift",
        "Fire": "burns to ash, embers drift up",
        "Frost": "freezes pale, shatters to shards",
        "Lightning": "charred, scorch ring, smoking stubs",
        "Chaos": "unravels into dark purple smoke",
    }
    for i, kind in enumerate(names):
        x0 = 60 + i * cell_w
        floor_tile(img, (x0 + 6, y1 + 50, x0 + cell_w - 6, y1 + 250), False)
        for t in range(3):
            death_frame(img, x0 + 70 + t * 132, y1 + 220, kind, t)
        d = ImageDraw.Draw(img)
        label(d, (x0 + 16, y1 + 262), kind, 26)
        label(d, (x0 + 16, y1 + 296), notes[kind], 19, SUB)

    # Row 3 left: chaser read test.
    y2 = 960
    label(d, (60, y2), "3  Melee chaser read test (placeholder: Drowned Oarsman)", 28)
    floor_tile(img, (66, y2 + 50, 560, y2 + 540), False)
    floor_tile(img, (566, y2 + 50, 1060, y2 + 540), True)
    d = ImageDraw.Draw(img)
    sluagh_body(d, 300, y2 + 440, 2.2)
    sluagh_body(d, 800, y2 + 440, 2.2, fill=(8, 8, 12))
    iso_ellipse(d, 800, y2 + 440, 74, outline=SIGNALS["Hostile green"], width=3)
    label(d, (80, y2 + 510), "Oar raised = wind-up.", 20, (70, 74, 86))
    label(d, (580, y2 + 510), "Dusk: eyes + ring carry it.", 20, SUB)

    # Row 3 right: colour clash proof.
    x3 = 1140
    label(d, (x3, y2), "4  Colour clash proof (CIEDE2000, pass at 12 or more)", 28)
    sw = 118
    for j, (nm, c) in enumerate(SIGNALS.items()):
        col, row = j % 4, j // 4
        sx, sy = x3 + col * (sw + 160), y2 + 56 + row * 120
        d.rectangle((sx, sy, sx + sw // 2, sy + 70), fill=FLOOR_WHITE)
        d.rectangle((sx + sw // 2, sy, sx + sw, sy + 70), fill=FLOOR_DARK)
        d.ellipse((sx + 14, sy + 14, sx + sw - 14, sy + 56), fill=c)
        label(d, (sx + sw + 10, sy + 14), nm, 17)
        label(d, (sx + sw + 10, sy + 40), "#%02X%02X%02X" % c, 16, SUB)
    rows = []
    ok = True
    for a, b in CLASH_PAIRS:
        de = delta_e2000(SIGNALS[a], SIGNALS[b])
        passed = de >= MIN_DE
        ok &= passed
        rows.append((a, b, de, passed))
    for k, (a, b, de, passed) in enumerate(rows):
        ty = y2 + 316 + k * 28
        label(d, (x3, ty), f"{a}  vs  {b}", 19)
        label(d, (x3 + 700, ty), f"{de:5.1f}", 19, (150, 220, 140) if passed else (240, 110, 100))
        print(f"{a:20s} vs {b:20s} dE00 = {de:5.1f} {'ok' if passed else 'CLASH'}")

    img.convert("RGB").save(OUT, optimize=True)
    print(f"wrote {OUT}")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
