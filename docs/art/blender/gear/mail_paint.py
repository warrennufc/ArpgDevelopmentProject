"""Paint worn mail, iron and lining onto a piece whose UVs are laid out at one scale.

paint(ob, kinds, name, ...) draws colour, roughness + metal and normal pictures from the finished mesh alone:
rings and pits are drawn from numbers, dirt from where the surface is. Orange never appears (it belongs to the
ember), and worn iron stays darker than a hero's skin.
"""
import os
import tempfile

import bpy
import numpy as np
from scipy import ndimage, spatial

SIZE = 2048  # drawn at this size,
SAVED = 1024  # and saved at this one, the rig standard's for one piece, unless it asks for more
RING = 0.0098  # metres from ring to ring: a little over life size, so mail reads as mail from the game camera
MAIL, GAP = (0.40, 0.395, 0.395), (0.035, 0.033, 0.036)
# The painted look lights metal with a strong highlight, and on rings of full metal it broke into white specks. So mail is
# under half metal, and the lightness of its barest rings is held down (colours 0 to 1): from CALM up only that share of it
# counts. All of it is then lifted as much as keeps the mail's mean, which the hero light reckons with.
MAIL_METAL = 0.45
CALM, SHARE, LIFT = 0.26, 0.45, 1.12
IRON, RUST = (0.30, 0.305, 0.32), (0.17, 0.125, 0.10)
COAT, CORD = (0.555, 0.535, 0.495), (0.36, 0.33, 0.28)  # worn linen, over twice as light as mail
WITHIN = (0.36, 0.34, 0.31)  # the coat's inner side: the same linen, unbleached and never in the light
PAD = (0.285, 0.265, 0.24)  # padding on a leg: darker than the coat, whose pale hem tells Plate apart
HIDE, STRAP = (0.275, 0.225, 0.185), (0.15, 0.12, 0.10)  # tanned hide long past its best, and the blacker straps
HOSE = (0.265, 0.258, 0.260)  # as his trousers, so that a tear in them reads as patched
LINING, GRIME = (0.13, 0.115, 0.10), (0.07, 0.06, 0.05)


def noise(at, size, seed):
    """Smooth noise from 0 to 1 over points in space, SIZE metres from lump to lump."""
    rng = np.random.default_rng(seed)
    out, total = np.zeros(len(at)), 0.0
    for octave in range(4):
        cells = ndimage.zoom(rng.random((24, 24, 24)), 1)
        q = (at / size * 2**octave) % 24
        out += ndimage.map_coordinates(cells, q.T, order=1, mode="grid-wrap") / 2**octave
        total += 1 / 2**octave
    return np.clip((out / total - 0.5) * 1.8 + 0.5, 0, 1)


def rasterise(ob, mail, along):
    """For every texel: which face, where on the piece, its outside and ALONG. Then texels to a metre of mail (of everything, without mail)."""
    me = ob.data
    me.calc_loop_triangles()
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2) * SIZE - 0.5
    face = np.full((SIZE, SIZE), -1)
    where = np.zeros((SIZE, SIZE, 3), np.float32)  # single precision, or a 4096 picture needs over 10 GB
    normal = np.zeros((SIZE, SIZE, 3), np.float32)
    run = np.zeros((SIZE, SIZE))
    scale = []
    stuff = me.attributes["stuff"].data
    corner = np.array([v.co for v in me.vertices])
    out = np.array([v.normal for v in me.vertices])
    for t in me.loop_triangles:
        a, b, c = uv[list(t.loops)]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-6:
            continue
        if mail is None or stuff[t.polygon_index].value == mail:
            scale.append((abs(area) / 2, t.area))
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int).clip(0)
        x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int).clip(0, SIZE - 1)
        x, y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        v = ((x - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y - a[1])) / area
        w = ((b[0] - a[0]) * (y - a[1]) - (x - a[0]) * (b[1] - a[1])) / area
        inside = (v >= -0.02) & (w >= -0.02) & (v + w <= 1.02)
        x, y, v, w = x[inside], y[inside], v[inside][:, None], w[inside][:, None]
        p, q, r = corner[list(t.vertices)]
        face[y, x] = t.polygon_index
        where[y, x] = p * (1 - v - w) + q * v + r * w
        p, q, r = out[list(t.vertices)]
        normal[y, x] = p * (1 - v - w) + q * v + r * w
        if along is not None:
            (p, n), (q, _), (r, _) = along[list(t.vertices)]
            q, r = q - np.round((q - p) / n) * n, r - np.round((r - p) / n) * n  # where the count starts again
            run[y, x] = (p * (1 - v - w) + q * v + r * w)[:, 0]
    pixels, metres = np.array(scale).sum(0)
    return face, where, normal, run, np.sqrt(pixels / metres)


def rings(per_metre):
    """Four-in-one mail over the whole picture: height, and a tone for each ring."""
    pitch = RING * per_metre
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(float)
    height, tone = np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE))
    radius, wire = 0.55 * pitch, 0.105 * pitch
    seeds = np.random.default_rng(3).random((997,))
    for shift in (0, 1):
        lean = 1 if shift else -1
        # each row overlaps the next two, so look at the nearest rows on both sides
        for dy in (-1, 0, 1):
            row = np.floor(y / pitch) + dy
            for dx in (-1, 0, 1):
                col = np.floor(x / pitch) + dx
                u = x - (col + 0.5 + 0.5 * shift) * pitch
                v = y - (row + 0.5 + 0.5 * shift) * pitch
                away = np.abs(np.hypot(u, v) - radius)
                tube = np.sqrt(np.clip(1 - (away / wire) ** 2, 0, None))
                # a ring lies under its neighbours on one side and over them on the other
                h = np.where(tube > 0, 0.40 + 0.22 * tube + 0.38 * lean * v / radius, 0)
                over = h > height
                height[over] = h[over]
                tone[over] = seeds[((row * 31 + col * 57 + shift * 13).astype(int) % 997)[over]]
    return np.clip(height, 0, 1), tone


def calm(colour):
    """Mail with its palest rings brought near the rest, so that a lit back shows one broad sheen."""
    light = colour @ [0.2126, 0.7152, 0.0722]
    held = np.where(light > CALM, CALM + (light - CALM) * SHARE, light)
    return colour * (held / np.maximum(light, 1e-6) * LIFT)[..., None]


def paint(ob, kinds, name, dirty, dirty_stuff=None, saved=SAVED, along=None, marks=None):
    """DIRTY: soot and mud gather below this height, fading in over this many metres, on DIRTY_STUFF (or all).
    ALONG: for each point which padded channel of a coat it lies in, and how many go round there.
    MARKS: for points of hide or of iron, how much lighter they are and how far they stand out (seams, a sole, a keel)."""
    face, where, normal, run, per_metre = rasterise(ob, kinds.index("mail") if "mail" in kinds else None, along)
    used = face >= 0
    stuff = np.empty(len(ob.data.polygons), int)
    ob.data.attributes["stuff"].data.foreach_get("value", stuff)
    is_ = {k: np.zeros_like(used) for k in ("mail", "iron", "strip", "stud", "lining", "coat", "within", "cord", "hide", "strap", "hose", "pad")}
    is_.update({k: used & (stuff[face] == i) for i, k in enumerate(kinds)})
    bare = [k for i, k in enumerate(kinds) if not (used & (stuff[face] == i)).any()]
    assert not bare, "nothing in the picture for %s: the flat pieces are laid out wrongly, build again" % bare
    at = where[used]
    lumps = {k: np.zeros((SIZE, SIZE)) for k in ("dent", "pit", "rust", "dirt")}
    for (k, picture), size in zip(lumps.items(), (0.05, 0.007, 0.028, 0.06)):
        picture[used] = noise(at, size, len(k) + int(size * 1e4))
    ring, tone = rings(per_metre)
    height = np.zeros((SIZE, SIZE))
    colour = np.zeros((SIZE, SIZE, 3), np.float32)
    rough, metal = np.ones((SIZE, SIZE)), np.zeros((SIZE, SIZE))

    mail = is_["mail"]
    solid = np.clip(ring * 2.2, 0, 1)
    shade = (0.62 + 0.5 * tone) * (0.55 + 0.6 * ring) * (0.75 + 0.45 * lumps["dirt"])
    worn = np.clip(lumps["rust"] * 2.6 - 1.35, 0, 1)[..., None] * 0.55
    steel = np.array(MAIL) * (1 - worn) + np.array(RUST) * 1.15 * worn
    rim = np.clip(1.25 - 2.4 * np.abs(ndimage.gaussian_filter(ring, 1.5) - ring), 0.35, 1.1)
    shade *= rim  # dark where one wire passes under another
    colour[mail] = (np.array(GAP) * (1 - solid[..., None]) + steel * shade[..., None] * solid[..., None])[mail]
    rough[mail], metal[mail] = (0.66 + 0.2 * lumps["dirt"])[mail], (solid * MAIL_METAL)[mail]
    height[mail] = ring[mail] * 0.0021

    plates = is_["iron"] | is_["strip"] | is_["stud"]
    pits = np.clip(lumps["pit"] * 3.0 - 1.95, 0, 1)
    rust = np.clip(lumps["rust"] * 2.4 - 1.25 + pits * 0.3, 0, 1)[..., None] * 0.75
    rust[is_["strip"]] *= 0.4  # hands and weather keep the raised strips barer than the plates
    base = np.array(IRON) * (0.72 + 0.5 * lumps["dent"])[..., None]
    base = base * np.where(is_["iron"], 1.08, np.where(is_["strip"], 1.35, 1.7))[..., None]
    plate = (base * (1 - rust) + np.array(RUST) * (0.7 + 0.5 * lumps["dirt"][..., None]) * rust) * (1 - 0.5 * pits)[..., None]
    colour[plates] = plate[plates]
    rough[plates] = (0.76 + 0.3 * (lumps["dent"] - 0.4) + 0.16 * rust[..., 0]).clip(0.7, 1)[plates]
    metal[plates] = (0.95 - 0.7 * rust[..., 0])[plates]
    height[plates] = (lumps["dent"] * 0.0022 - pits * 0.0005)[plates]

    # soot and rust gather where a strip lies on its plate: the line keeps the two apart from far away
    strips = spatial.cKDTree(where[is_["strip"]][::7])
    beside, _ = strips.query(where[is_["iron"]], distance_upper_bound=0.03, workers=-1)
    beside = np.minimum(beside, 0.03)
    stain = np.exp(-(beside / 0.014) ** 2) * np.clip(lumps["dirt"][is_["iron"]] * 1.6 - 0.35, 0, 1) * 0.75
    colour[is_["iron"]] += (np.array(RUST) * 1.2 - colour[is_["iron"]]) * stain[:, None]
    colour[is_["iron"]] *= (1 - 0.65 * np.exp(-(beside / 0.005) ** 2))[:, None]

    edge = ndimage.distance_transform_edt(is_["strip"]) / per_metre  # where strips rub they are bright
    rub = np.clip(1 - edge / 0.003, 0, 1) * is_["strip"] * (0.4 + 0.6 * lumps["pit"])
    colour += rub[..., None] * 0.13

    lining = is_["lining"]
    colour[lining] = (np.array(LINING) * (0.7 + 0.6 * lumps["dirt"])[..., None])[lining]

    for kind, tint in (("coat", COAT), ("within", WITHIN), ("cord", CORD), ("hose", HOSE), ("pad", PAD)):
        cloth = is_[kind]
        thread = ndimage.gaussian_filter(np.random.default_rng(5).random((SIZE, SIZE)), 1.2)
        weave = 0.82 + 1.1 * (thread - 0.5) + 0.42 * (lumps["dirt"] - 0.4)
        colour[cloth] = (np.array(tint) * weave[..., None])[cloth]
        rough[cloth] = 0.95
    for kind, tint in (("hide", HIDE), ("strap", STRAP)):
        hide = is_[kind]
        bare = np.clip(lumps["dent"] * 2.2 - 1.1, 0, 1)  # and where it rubs the colour has gone
        tone = (0.72 + 0.45 * lumps["dirt"]) * (1 - 0.3 * np.clip(lumps["pit"] * 2.4 - 1.4, 0, 1)) + 0.3 * bare
        colour[hide] = (np.array(tint) * tone[..., None])[hide]
        rough[hide] = (0.82 - 0.12 * bare)[hide]
        height[hide] = (lumps["pit"] * 0.0006 + lumps["dent"] * 0.003)[hide]
    if marks is not None:
        for kind in ("hide", "iron"):
            tone, out = marks(kind, where[is_[kind]])
            colour[is_[kind]] *= tone.reshape(len(tone), -1)  # one number a point, or one for each colour
            height[is_[kind]] += out
    puff = np.abs(np.sin(run * np.pi))  # padded channels between rows of stitches
    coat = is_["coat"] | is_["within"] | is_["pad"]
    colour[coat] *= (0.62 + 0.4 * np.clip(puff * 1.7, 0, 1))[coat][:, None]
    height[coat] = (puff**0.5 * 0.006)[coat]
    twist = np.sin((where @ [1.0, 1.0, 1.0]) / 0.016 * 2 * np.pi)
    colour[is_["cord"]] *= (0.75 + 0.3 * twist)[is_["cord"]][:, None]

    # soot, salt and mud settle low down and in whatever faces down
    on = used if dirty_stuff is None else np.any([is_[k] for k in dirty_stuff], axis=0)
    low = np.clip((dirty[0] - where[..., 2]) / dirty[1], 0, 1) * on * 0.35 + np.clip(-normal[..., 2], 0, 1) * 0.4
    low = np.clip(low * (0.4 + lumps["dirt"]), 0, 0.6)[..., None]
    colour = colour * (1 - low) + np.array(GRIME) * low

    colour[mail] = calm(colour[mail])

    grey = np.where(colour <= 0.04045, colour / 12.92, ((np.maximum(colour, 0) + 0.055) / 1.055) ** 2.4) @ [0.2126, 0.7152, 0.0722]
    print("light, linear: " + ", ".join("%s %.3f" % (k, grey[i].mean()) for k, i in is_.items() if i.any()))

    height = spread(height, used)
    dy, dx = np.gradient(ndimage.gaussian_filter(height, 0.7) * per_metre)
    bumps = np.dstack([-dx, -dy, np.ones_like(dx)])
    bumps /= np.linalg.norm(bumps, axis=2, keepdims=True)
    colour = spread(colour, used)
    rough, metal = spread(rough, used), spread(metal, used)
    save(ob, name, colour, np.dstack([np.ones_like(rough), rough, metal]), bumps * 0.5 + 0.5, saved)


def spread(picture, used):
    """Carry the edge of each island outward, so blurred copies never pick up the empty ground."""
    nearest = ndimage.distance_transform_edt(~used, return_distances=False, return_indices=True)
    return picture[tuple(nearest)]


def save(ob, name, colour, rough_metal, bumps, saved):
    mat = bpy.data.materials.new("Gear_" + name)
    mat.use_nodes = True
    mat.use_backface_culling = True
    tree = mat.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    nodes = {}
    folder = tempfile.mkdtemp()  # its own, or two heroes built at once swap pictures
    for kind, picture in (("basecolor", colour), ("mr", rough_metal), ("normal", bumps)):
        step = SIZE // saved
        picture = picture.reshape(saved, step, saved, step, 3).mean(axis=(1, 3))
        image = bpy.data.images.new(kind, saved, saved, alpha=False)
        image.colorspace_settings.name = "sRGB" if kind == "basecolor" else "Non-Color"
        full = np.dstack([np.clip(picture, 0, 1), np.ones((saved, saved))]).astype(np.float32)
        image.pixels.foreach_set(full.ravel())
        image.filepath_raw = os.path.join(folder, image.name + ".png")
        image.file_format = "PNG"
        image.save()
        nodes[kind] = tree.nodes.new("ShaderNodeTexImage")
        nodes[kind].image = image
    tree.links.new(nodes["basecolor"].outputs[0], shader.inputs["Base Color"])
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(nodes["mr"].outputs[0], split.inputs[0])
    tree.links.new(split.outputs[1], shader.inputs["Roughness"])
    tree.links.new(split.outputs[2], shader.inputs["Metallic"])
    turn = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(nodes["normal"].outputs[0], turn.inputs["Color"])
    tree.links.new(turn.outputs[0], shader.inputs["Normal"])
    ob.data.materials.append(mat)
