"""Worn, dark materials for the PROPOSED gear fit board: riveted mail, quilted linen, hide, wool, iron.

make(work) writes three small pattern images (mail, plait, weave) drawn in code and returns a dict of materials.
Orange exists in one place only: the chest ember and the stitches next to it.
"""
import math
import os

import bpy
import numpy as np
from PIL import Image


def mail_tile(path, px=512, cells=8, seed=2):
    """Riveted 4-in-1 mail: R = ring height, G = ring mask, B = per-ring tone. CELLS ring pitches per side."""
    rng = np.random.default_rng(seed)
    p = px / cells
    yy, xx = np.mgrid[0:px, 0:px].astype(float)
    H = np.zeros((px, px))
    T = np.zeros((px, px))
    R, w = 0.42 * p, 0.095 * p
    for row in range(cells * 2):
        lean = 1 if row % 2 else -1
        for c in range(cells):
            cx, cy = (c + 0.5 * (row % 2)) * p, row * 0.5 * p
            dx = (xx - cx + px / 2) % px - px / 2
            dy = (yy - cy + px / 2) % px - px / 2
            r = np.hypot(dx, dy * 1.02)
            tube = np.sqrt(np.clip(w * w - (r - R) ** 2, 0, None)) / w
            h = np.where(tube > 0, 0.35 + 0.35 * tube + 0.28 * lean * dy / R, 0)
            rivet = np.exp(-((dx - R * 0.75) ** 2 + (dy + R * 0.65) ** 2) / (w * 0.9) ** 2)
            h = np.where(tube > 0, h + 0.12 * rivet, h)
            sel = h > H
            H[sel] = h[sel]
            T[sel] = rng.uniform(0.45, 1.0)
    img = np.dstack([H / H.max(), (H > 0.02).astype(float), T])
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(path)


def plait_tile(path, px=512, h=128):
    """One repeat of a three-strand plait (knot stitch), u along the band. R = thread mask, G = over/under tone."""
    u = np.arange(px) / px * 2 * math.pi
    v = np.arange(h)[:, None] / (h - 1) * 2 - 1
    M, G = np.zeros((h, px)), np.zeros((h, px))
    Z = np.full((h, px), -9.0)
    for k in range(3):
        ph = k * 2 * math.pi / 3
        c = 0.62 * np.sin(u + ph)
        z = np.cos(2 * (u + ph))
        slope = np.abs(0.62 * np.cos(u + ph)) * h / px * 2 * math.pi / 2
        d = np.abs(v - c) / np.sqrt(1 + slope ** 2)
        inside, gapm = d < 0.12, d < 0.2
        zz = np.broadcast_to(z, (h, px))
        M = np.where(gapm & (zz > Z), 0, M)
        up = inside & (zz > Z)
        M = np.where(up, 1.0, M)
        G = np.where(up, 0.75 + 0.25 * np.cos(d / 0.12 * math.pi / 2), G)
        Z = np.where(gapm & (zz > Z), zz, Z)
    stitch = 0.6 + 0.4 * (np.sin(np.arange(px) / px * 2 * math.pi * 26) > -0.5)
    Image.fromarray((np.dstack([M, G * stitch, M]) * 255).astype(np.uint8)).save(path)


class NT:
    """Tiny node-graph writer."""

    def __init__(self, name):
        self.m = bpy.data.materials.new("Fit_" + name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.p = self.t.nodes["Principled BSDF"]

    def n(self, kind, props=None, **ins):
        x = self.t.nodes.new("ShaderNode" + kind)
        for k, v in (props or {}).items():
            setattr(x, k, v)
        for k, v in ins.items():
            self.put(x.inputs[int(k[1:]) if k[0] == "_" else k.replace("_", " ")], v)
        return x

    def put(self, sock, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.t.links.new(v, sock)
        else:
            sock.default_value = (*v, 1) if isinstance(v, tuple) and len(v) == 3 and sock.type == "RGBA" else v

    def math(self, op, a, b=0.0, clamp=False):
        return self.n("Math", {"operation": op, "use_clamp": clamp}, _0=a, _1=b).outputs[0]

    def mix(self, f, a, b, mode="MIX"):
        x = self.n("Mix", {"data_type": "RGBA", "blend_type": mode})
        self.put(x.inputs[0], f)
        self.put(x.inputs[6], a)
        self.put(x.inputs[7], b)
        return x.outputs[2]

    def noise(self, vec, scale, lo=0.35, hi=0.65, detail=5.0, stretch=None):
        if stretch:
            vec = self.n("Mapping", _0=vec, Scale=stretch).outputs[0]
        x = self.n("TexNoise", Vector=vec, Scale=scale, Detail=detail).outputs[0]
        return self.n("MapRange", _0=x, _1=lo, _2=hi).outputs[0]


def common(k, base, rough, metal=0.0, blotch=7, dirt=0.55, grime=(0.018, 0.015, 0.012), mud=0.5, ao=0.035, rest=True):
    """Blotches, dirt in every hollow, mud climbing from the hem, handling wear."""
    co = k.n("Attribute", {"attribute_name": "rest"}).outputs["Vector"] if rest else k.n("TexCoord").outputs["Object"]
    c = k.mix(k.noise(co, blotch, 0.3, 0.72), tuple(x * 0.55 for x in base), tuple(min(1, x * 1.25) for x in base))
    c = k.mix(k.math("MULTIPLY", k.noise(co, 28, 0.5, 0.75), 0.35), c, grime)
    a = k.n("AmbientOcclusion", {"samples": 6}, Distance=ao).outputs["AO"]
    c = k.mix(k.math("MULTIPLY", k.math("SUBTRACT", 1.0, a), dirt * 1.6, True), c, grime)
    if mud:
        z = k.n("SeparateXYZ", _0=k.n("NewGeometry").outputs["Position"]).outputs[2]
        h = k.n("MapRange", _0=z, _1=0.55, _2=0.05).outputs[0]
        c = k.mix(k.math("MULTIPLY", k.math("MULTIPLY", h, k.noise(co, 11, 0.3, 0.6)), mud, True), c, (0.024, 0.019, 0.014))
    k.p.inputs["Metallic"].default_value = metal
    k.p.inputs["Roughness"].default_value = rough
    k.p.inputs["Specular IOR Level"].default_value = 0.3
    return co, c


def bump(k, h, strength, dist, prev=None):
    b = k.n("Bump", Strength=strength, Distance=dist, Height=h)
    if prev is not None:
        k.put(b.inputs["Normal"], prev)
    return b.outputs[0]


def cloth(name, base, rough=0.95, weave=900, fuzz=0.25, mud=0.6, fine=0.35, **kw):
    k = NT(name)
    co, c = common(k, base, rough, mud=mud, **kw)
    k.put(k.p.inputs["Base Color"], c)
    n = bump(k, k.noise(co, weave * 0.4, 0.2, 0.8, 2), fine, 0.0012)
    n = bump(k, k.noise(co, 45, 0.2, 0.8, 4), 0.35, 0.004, n)
    k.put(k.p.inputs["Normal"], n)
    k.p.inputs["Sheen Weight"].default_value = fuzz
    k.p.inputs["Sheen Roughness"].default_value = 0.6
    k.p.inputs["Sheen Tint"].default_value = (*[min(1, x * 5) for x in base], 1)
    return k.m


def hide(name, base, rough=0.62, grain=170, mud=0.6, scuff=0.5):
    k = NT(name)
    co, c = common(k, base, rough, mud=mud)
    s = k.math("MULTIPLY", k.noise(co, 60, 0.58, 0.8, 8, (1, 1, 0.35)), scuff)
    c = k.mix(s, c, tuple(min(1, x * 2.6 + 0.01) for x in base))
    k.put(k.p.inputs["Base Color"], c)
    k.put(k.p.inputs["Roughness"], k.n("MapRange", _0=k.noise(co, 18), _3=rough - 0.12, _4=rough + 0.2).outputs[0])
    n = bump(k, k.n("TexVoronoi", Vector=co, Scale=grain).outputs[0], 0.25, 0.001)
    n = bump(k, k.noise(co, 30, 0.2, 0.8, 6), 0.4, 0.004, n)
    k.put(k.p.inputs["Normal"], n)
    return k.m


def metal(name, base, rough=0.5, rust=0.45, hammer=0.35, rust_col=(0.05, 0.025, 0.016), edge=0.35):
    k = NT(name)
    co, c = common(k, base, rough, 1.0, mud=0.0, dirt=0.5, blotch=34, rest=False)
    geo = k.n("NewGeometry")
    w = k.n("MapRange", _0=geo.outputs["Pointiness"], _1=0.52, _2=0.6).outputs[0]
    c = k.mix(k.math("MULTIPLY", w, edge), c, tuple(min(1, x * 2.4) for x in base))
    c = k.mix(k.math("MULTIPLY", k.n("Attribute", {"attribute_name": "ground"}).outputs["Fac"], 0.8), c, (0.30, 0.305, 0.315))
    r = k.math("MULTIPLY", k.noise(co, 42, 0.38, 0.78, 9), rust, True)
    c = k.mix(r, c, rust_col)
    k.put(k.p.inputs["Base Color"], c)
    k.put(k.p.inputs["Metallic"], k.n("MapRange", _0=r, _3=1.0, _4=0.25).outputs[0])
    k.put(k.p.inputs["Roughness"], k.n("MapRange", _0=k.noise(co, 40), _3=rough - 0.1, _4=rough + 0.22).outputs[0])
    n = bump(k, k.n("TexVoronoi", {"feature": "SMOOTH_F1"}, Vector=co, Scale=42).outputs[0], hammer, 0.004)
    n = bump(k, k.noise(co, 160, 0.3, 0.7, 4), 0.25, 0.0008, n)
    k.put(k.p.inputs["Normal"], n)
    return k.m


def wood(name, base, rough=0.6):
    k = NT(name)
    co, c = common(k, base, rough, mud=0.0, rest=False)
    grain = k.noise(co, 16, 0.3, 0.7, 7, (9, 9, 0.6))
    k.put(k.p.inputs["Base Color"], k.mix(grain, c, tuple(x * 0.4 for x in base)))
    k.put(k.p.inputs["Normal"], bump(k, grain, 0.35, 0.0015))
    return k.m


def mail(name, img, base=(0.19, 0.195, 0.205), pitch=0.0125, cells=8, rust=0.5):
    k = NT(name)
    co, c = common(k, base, 0.42, 1.0, mud=0.5, dirt=0.7, ao=0.03)
    uv = k.n("UVMap").outputs[0]
    s = 1.0 / (pitch * cells)
    t = k.n("TexImage", Vector=k.n("Mapping", _0=uv, Scale=(s, s, s)).outputs[0])
    t.image = img
    rgb = k.n("SeparateColor", _0=t.outputs[0])
    h, mask, tone = rgb.outputs[0], rgb.outputs[1], rgb.outputs[2]
    r = k.math("MULTIPLY", k.noise(co, 9, 0.45, 0.68, 6), rust, True)
    c = k.mix(r, c, (0.062, 0.036, 0.026))
    c = k.mix(1.0, c, k.n("CombineColor", _0=tone, _1=tone, _2=tone).outputs[0], "MULTIPLY")
    c = k.mix(mask, (0.008, 0.008, 0.009), c)
    k.put(k.p.inputs["Base Color"], c)
    k.put(k.p.inputs["Metallic"], k.math("MULTIPLY", mask, k.n("MapRange", _0=r, _3=1.0, _4=0.45).outputs[0]))
    k.put(k.p.inputs["Roughness"], k.n("MapRange", _0=mask, _3=1.0, _4=0.4).outputs[0])
    k.put(k.p.inputs["Normal"], bump(k, h, 0.9, 0.004))
    return k.m


def band(name, cloth_col, thread, img, repeat=0.09, lit=0.0):
    """Knot-stitched band: UV u along the band in metres, v 0..1 across. LIT: ember light in the thread, by the
    vertex colour 'glow' (1 at the ember, 0 at the far ends)."""
    k = NT(name)
    co, c = common(k, cloth_col, 0.95, mud=0.3)
    uv = k.n("SeparateXYZ", _0=k.n("UVMap").outputs[0])
    vec = k.n("CombineXYZ", _0=k.math("DIVIDE", uv.outputs[0], repeat), _1=uv.outputs[1]).outputs[0]
    t = k.n("TexImage", Vector=vec)
    t.image = img
    rgb = k.n("SeparateColor", _0=t.outputs[0])
    th = k.mix(rgb.outputs[1], tuple(x * 0.3 for x in thread), thread)
    k.put(k.p.inputs["Base Color"], k.mix(rgb.outputs[0], c, th))
    k.put(k.p.inputs["Normal"], bump(k, rgb.outputs[1], 0.8, 0.002))
    if lit:
        gl = k.n("Attribute", {"attribute_name": "glow"}).outputs["Fac"]
        k.p.inputs["Emission Color"].default_value = (1.0, 0.18, 0.012, 1)
        k.put(k.p.inputs["Emission Strength"], k.math("MULTIPLY", k.math("MULTIPLY", gl, rgb.outputs[0]), lit))
    return k.m


def make(work):
    a, b = os.path.join(work, "mail.png"), os.path.join(work, "plait.png")
    mail_tile(a)
    plait_tile(b)
    im, ip = bpy.data.images.load(a), bpy.data.images.load(b)
    for i in (im, ip):
        i.colorspace_settings.name = "Non-Color"
        i.pack()
    M = {
        "mail": mail("Mail", im),
        "mailfine": mail("MailCoif", im, base=(0.21, 0.215, 0.225), pitch=0.0105, rust=0.4),
        "aketon": cloth("Aketon", (0.150, 0.122, 0.088), weave=700, fuzz=0.1, mud=0.8),
        "hose": cloth("Hose", (0.052, 0.050, 0.052), mud=0.9),
        "linen": cloth("Linen", (0.185, 0.165, 0.130), weave=800, fuzz=0.05, mud=0.7),
        "wool": cloth("WoolBlue", (0.040, 0.044, 0.049), weave=450, fuzz=0.5),
        "woollock": cloth("WoolLock", (0.060, 0.065, 0.070), weave=450, fuzz=0.4),
        "charcoal": cloth("Charcoal", (0.050, 0.050, 0.058), weave=500, fuzz=0.35, mud=0.8),
        "robe": cloth("Robe", (0.088, 0.084, 0.080), weave=650, fuzz=0.3, mud=1.0),
        "panel": cloth("Panel", (0.034, 0.040, 0.056), weave=650, fuzz=0.3, mud=0.9),
        "wrap": cloth("Wrap", (0.105, 0.096, 0.082), weave=600, fuzz=0.1, mud=0.9),
        "felt": cloth("Felt", (0.040, 0.037, 0.034), weave=400, fuzz=0.4),
        "leather": hide("Leather", (0.040, 0.027, 0.019)),
        "jerkin": hide("Jerkin", (0.052, 0.033, 0.022), 0.55, scuff=0.6),
        "brig": hide("BrigFace", (0.040, 0.023, 0.018), 0.7, scuff=0.4),
        "waxed": hide("Waxed", (0.036, 0.037, 0.034), 0.56, grain=260, scuff=0.45),
        "hair": cloth("Hair", (0.075, 0.046, 0.028), 0.5, fuzz=0.0, mud=0.0),
        "hairroot": cloth("HairRoot", (0.022, 0.014, 0.010), 0.8, fuzz=0.0, mud=0.0),
        "boot": hide("Boot", (0.034, 0.023, 0.016), 0.68, mud=0.6),
        "mailedge": metal("MailEdge", (0.13, 0.132, 0.138), 0.5, rust=0.5, hammer=0.9),
        "iron": metal("Iron", (0.085, 0.087, 0.092), 0.62, rust=0.6),
        "helm": metal("Helm", (0.095, 0.097, 0.102), 0.66, rust=0.8, hammer=0.5),
        "blade": metal("Blade", (0.115, 0.117, 0.122), 0.52, rust=0.28, hammer=0.25, edge=0.5),
        "bronze": metal("Bronze", (0.075, 0.055, 0.032), 0.62, rust=0.6, rust_col=(0.03, 0.035, 0.03)),
        "rivet": metal("Rivet", (0.24, 0.215, 0.18), 0.5, rust=0.25, hammer=0.0),
        "darkash": wood("DarkAsh", (0.085, 0.058, 0.036)),
        "yew": wood("Yew", (0.21, 0.135, 0.075)),
        "blackthorn": wood("Blackthorn", (0.050, 0.034, 0.028)),
        "cord": cloth("Cord", (0.115, 0.098, 0.072), fuzz=0.05, mud=0.4),
        "bone": cloth("Bone", (0.30, 0.27, 0.21), 0.6, fuzz=0.0, mud=0.0),
        "thread": cloth("Thread", (0.24, 0.225, 0.19), 0.8, fuzz=0.0, mud=0.4),
        "knot": band("Knot", (0.050, 0.050, 0.058), (0.20, 0.19, 0.175), ip, lit=0.18),
        "knotdark": band("KnotDark", (0.045, 0.030, 0.022), (0.15, 0.105, 0.07), ip),
    }
    st = NT("Starglass")
    st.p.inputs["Base Color"].default_value = (0.36, 0.44, 0.55, 1)
    st.p.inputs["Roughness"].default_value = 0.12
    st.p.inputs["Emission Color"].default_value = (0.5, 0.65, 0.9, 1)
    st.p.inputs["Emission Strength"].default_value = 0.12
    M["starglass"] = st.m
    e = NT("Ember")
    e.p.inputs["Base Color"].default_value = (0.5, 0.12, 0.02, 1)
    e.p.inputs["Emission Color"].default_value = (1.0, 0.18, 0.012, 1)
    e.p.inputs["Emission Strength"].default_value = 1.2
    M["ember"] = e.m
    return M
