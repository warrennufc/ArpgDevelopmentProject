"""Bake a class kit's procedural materials into one textured atlas (glTF-ready).

python bake_kit.py OUT_DIR castaway|warrior|ranger|mage [--alt]
Reads OUT_DIR/<class>_kit.blend (or <class>_alt.blend), writes OUT_DIR/<class>_textured.blend,
OUT_DIR/emberfall_<class>.glb and the atlas PNGs (<class>_basecolor/_mr/_emissive/_normal.png).

Every gear object shares one 2048 atlas (4096 for the castaway hero; emissive 1024): base colour (colour x baked AO for a
hand-painted look), metallic-roughness (G roughness, B metal), emissive and a
tangent normal map carrying the procedural bump (mail rings, quilting, grain).
The body keeps its own painted skin material.
"""
import os
import sys

import bpy
import numpy as np

OUT, KIT = sys.argv[1], sys.argv[2]
ALT = "--alt" in sys.argv
TEX = int(os.environ.get("EMBER_TEX", 4096)) if KIT == "castaway" else 2048  # 4K is for the hero only (M, 20 Dec: 'a real good texture')
EMISSIVE_TEX = 1024  # a few glowing details on black: 4K would cost 21 MB of VRAM for nothing
SKIP = {"Body", "Body_EyeLeft", "Body_EyeRight"}

bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, KIT + ("_alt" if ALT else "_kit") + ".blend"))
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.render.bake.margin = 8
sc.render.bake.use_selected_to_active = False  # the body file keeps this on from its normal-map bake
gear = [o for o in bpy.data.objects if o.type == "MESH" and o.name not in SKIP
        and not o.name.endswith("Cards")]  # hair cards keep their own alpha strand texture


def activate(obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


# ---- one shared UV layout (each object gets a fresh UV map for the atlas)
for o in gear:
    o.data = o.data.copy() if o.data.users > 1 else o.data
    uv = o.data.uv_layers.get("Atlas") or o.data.uv_layers.new(name="Atlas")
    o.data.uv_layers.active = uv
activate(gear)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
# wide gaps between islands: at the game camera distance the atlas is read from small mips, and
# narrow gaps let one piece's colour (brown gambeson) bleed onto another (grey mail) in patches
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.008, area_weight=0.0)
bpy.ops.object.mode_set(mode="OBJECT")
for o in gear:  # the ember is 5 cm across and the thing people look at: true to size it got 11 emissive texels
    if o.name.startswith("Chest_Ember") and KIT == "castaway":
        uv = o.data.uv_layers["Atlas"].data
        grow = 7.0 if o.name == "Chest_Ember" else 3.0
        for corner in uv:
            corner.uv = corner.uv * grow
activate(gear)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.pack_islands(margin=0.008)
bpy.ops.object.mode_set(mode="OBJECT")


def new_img(name, color=False):
    """Float (linear) bake targets, so pixel values are unambiguous."""
    img = bpy.data.images.new(name, TEX, TEX, alpha=False, float_buffer=True)
    img.colorspace_settings.name = "Linear Rec.709" if color else "Non-Color"
    return img


def target(img):
    """Make img the active bake target in every gear material."""
    for o in gear:
        for slot in o.material_slots:
            m = slot.material
            n = m.node_tree.nodes.get("_bake") or m.node_tree.nodes.new("ShaderNodeTexImage")
            n.name = "_bake"
            n.image = img
            m.node_tree.nodes.active = n


def bake(kind, img, **kw):
    """Bake every gear object into the shared image, one object at a time."""
    target(img)
    # hair (a long tail above all) is left out of every other piece's bake: it swings, so the shade it
    # cast at rest would stay painted on the shirt as a dark stripe wherever the tail goes (QA, PR 145)
    hair = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Head_Hair")]
    for i, o in enumerate(gear):
        for h in hair:
            h.hide_render = h is not o and o not in hair
        activate([o])
        bpy.ops.object.bake(type=kind, use_clear=(i == 0), margin=12, **kw)
    for h in hair:
        h.hide_render = False
    a = np.empty(TEX * TEX * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(TEX, TEX, 4)[..., :3]


# materials are shared by several objects; make them unique per kit file is not needed
mats = {s.material for o in gear for s in o.material_slots if s.material}

def emit_bake(socket, name):
    """Bake a Principled input (linked or constant) by routing it through emission."""
    saved = {}
    for m in mats:
        nt = m.node_tree
        p = nt.nodes.get("Principled BSDF")
        out = nt.nodes["Material Output"]
        saved[m] = [lk.from_socket for lk in out.inputs["Surface"].links]
        e = nt.nodes.new("ShaderNodeEmission")
        e.name = "_tmp"
        e.inputs["Strength"].default_value = 1.0
        inp = p.inputs[socket]
        if inp.is_linked:
            nt.links.new(inp.links[0].from_socket, e.inputs["Color"])
        else:
            v = inp.default_value
            e.inputs["Color"].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
        nt.links.new(e.outputs["Emission"], out.inputs["Surface"])
    res = bake("EMIT", new_img(name, socket == "Base Color"))
    for m in mats:
        nt = m.node_tree
        out = nt.nodes["Material Output"]
        for s_ in saved[m]:
            nt.links.new(s_, out.inputs["Surface"])
        nt.nodes.remove(nt.nodes["_tmp"])
    return res


def field_bake():
    """Bake world-space wear fields: R = large stain noise, G = fine grit noise, B = height / 2."""
    saved = {}
    for m in mats:
        nt = m.node_tree
        out = nt.nodes["Material Output"]
        saved[m] = [lk.from_socket for lk in out.inputs["Surface"].links]
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        big = nt.nodes.new("ShaderNodeTexNoise")
        big.inputs["Scale"].default_value = 3.5
        big.inputs["Detail"].default_value = 6
        fine = nt.nodes.new("ShaderNodeTexNoise")
        fine.inputs["Scale"].default_value = 16  # broad, distorted dabs read as brush strokes, not grit
        fine.inputs["Detail"].default_value = 3
        fine.inputs["Distortion"].default_value = 1.6
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        half = nt.nodes.new("ShaderNodeMath")
        half.operation = "MULTIPLY"
        half.inputs[1].default_value = 0.5
        comb = nt.nodes.new("ShaderNodeCombineColor")
        e = nt.nodes.new("ShaderNodeEmission")
        tmp = [geo, big, fine, sep, half, comb, e]
        for n in tmp:
            n.label = "_field"
        nt.links.new(geo.outputs["Position"], big.inputs["Vector"])
        nt.links.new(geo.outputs["Position"], fine.inputs["Vector"])
        nt.links.new(geo.outputs["Position"], sep.inputs["Vector"])
        nt.links.new(sep.outputs["Z"], half.inputs[0])
        nt.links.new(big.outputs["Fac"], comb.inputs[0])
        nt.links.new(fine.outputs["Fac"], comb.inputs[1])
        nt.links.new(half.outputs[0], comb.inputs[2])
        nt.links.new(comb.outputs["Color"], e.inputs["Color"])
        nt.links.new(e.outputs["Emission"], out.inputs["Surface"])
    res = bake("EMIT", new_img("field"))
    for m in mats:
        nt = m.node_tree
        out = nt.nodes["Material Output"]
        for s_ in saved[m]:
            nt.links.new(s_, out.inputs["Surface"])
        for n in [n for n in nt.nodes if n.label == "_field"]:
            nt.nodes.remove(n)
    return res


def detail_bake():
    """Bake world-space material detail: R = linen weave (two thread sets ~2.5 mm apart with slub
    noise), G = 1 on leather and 0.5 on hair materials, B = leather grain (fine cells)."""
    saved = {}
    for m in mats:
        nt = m.node_tree
        out = nt.nodes["Material Output"]
        saved[m] = [lk.from_socket for lk in out.inputs["Surface"].links]
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Position"], sep.inputs["Vector"])
        slub = nt.nodes.new("ShaderNodeTexNoise")
        slub.inputs["Scale"].default_value = 60
        nt.links.new(geo.outputs["Position"], slub.inputs["Vector"])
        tmp = [geo, sep, slub]
        waves = []
        for axis in ("X", "Z"):
            w = nt.nodes.new("ShaderNodeTexWave")
            w.wave_type = "BANDS"
            w.bands_direction = axis
            w.inputs["Scale"].default_value = 125  # ~2.5 mm thread period: coarse, hand-loomed
            w.inputs["Distortion"].default_value = 2.0
            nt.links.new(geo.outputs["Position"], w.inputs["Vector"])
            waves.append(w)
            tmp.append(w)
        mul = nt.nodes.new("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        nt.links.new(waves[0].outputs["Fac"], mul.inputs[0])
        nt.links.new(waves[1].outputs["Fac"], mul.inputs[1])
        mix = nt.nodes.new("ShaderNodeMath")
        mix.operation = "MULTIPLY_ADD"
        nt.links.new(mul.outputs[0], mix.inputs[0])
        mix.inputs[1].default_value = 0.8
        nt.links.new(slub.outputs["Fac"], mix.inputs[2])
        grain = nt.nodes.new("ShaderNodeTexVoronoi")
        grain.inputs["Scale"].default_value = 350
        grain.feature = "DISTANCE_TO_EDGE"
        nt.links.new(geo.outputs["Position"], grain.inputs["Vector"])
        comb = nt.nodes.new("ShaderNodeCombineColor")
        nt.links.new(mix.outputs[0], comb.inputs[0])
        comb.inputs[1].default_value = next((v for k, v in (("leather", 1.0), ("hair", 0.5)) if k in m.name.lower()), 0.0)
        nt.links.new(grain.outputs["Distance"], comb.inputs[2])
        e = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(comb.outputs["Color"], e.inputs["Color"])
        nt.links.new(e.outputs["Emission"], out.inputs["Surface"])
        tmp += [mul, mix, grain, comb, e]
        for n in tmp:
            n.label = "_detail"
    res = bake("EMIT", new_img("detail"))
    for m in mats:
        nt = m.node_tree
        out = nt.nodes["Material Output"]
        for s_ in saved[m]:
            nt.links.new(s_, out.inputs["Surface"])
        for n in [n for n in nt.nodes if n.label == "_detail"]:
            nt.nodes.remove(n)
    return res


sc.cycles.samples = 1
detail = detail_bake()
field = field_bake()
col = emit_bake("Base Color", "col")
rough = emit_bake("Roughness", "rough")
metal = emit_bake("Metallic", "metal")[..., 0]
emit = bake("EMIT", new_img("emit", True))
sc.cycles.samples = 24
ao = bake("AO", new_img("ao"))[..., 0]
sc.cycles.samples = 1
nrm = bake("NORMAL", new_img("nrm"), normal_space="TANGENT")  # bump nodes -> tangent normals

# ---- paint: AO into colour (grime in folds), brighter worn metal edges from AO gradient
from PIL import Image, ImageFilter  # noqa: E402

aoi = Image.fromarray((np.clip(ao, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5))
ao = np.asarray(aoi).astype(np.float32) / 255
# ---- wear: everything is old, dirty and broken in (M, 19 Dec: dark, gritty, rags, worn leather, dull steel)
stain, grit, height = field[..., 0], field[..., 1], field[..., 2] * 2.0


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


cloth = 1.0 - metal
lum = (col * np.array([0.3, 0.59, 0.11], dtype=np.float32)).sum(-1, keepdims=True)
col = col * 0.7 + lum * 0.3  # faded dyes
# hand-painted pass: occlusion is painted cool and dark (not neutral grey), colour drifts warm/cool
# across a piece in broad patches, brush dabs vary the value, and exposed edges catch a warm light
grime = np.array([0.022, 0.026, 0.045], dtype=np.float32)
leather, hair = (detail[..., 1] > 0.75).astype(np.float32), (np.abs(detail[..., 1] - 0.5) < 0.2).astype(np.float32)
base = col * (0.4 + 0.6 * ao[..., None])
base = base + (grime * (1 - ao[..., None]) * 0.5) * (1 - hair[..., None])  # cool dirt in folds; it turned hair navy
drift = (stain - 0.5)[..., None] * np.array([0.16, 0.02, -0.12], dtype=np.float32)  # warm <-> cool patches
base = base * (1.0 + drift)
base = base * (0.86 + 0.28 * grit[..., None])  # brush dabs
blot = smooth(0.52, 0.68, stain)  # old stains and sweat marks
base = base * (1 - 0.35 * blot[..., None])
mud = np.array([0.04, 0.03, 0.02], dtype=np.float32)
hem = smooth(0.6, 0.08, height) * (0.55 + 0.45 * stain) * (0.4 + 0.6 * cloth)  # mud splashed up from the ground
base = base * (1 - hem[..., None] * 0.6) + mud * hem[..., None] * 0.6
rust_m = smooth(0.62, 0.78, stain) * metal * (0.4 + 0.6 * (1 - ao))  # rust blooms in hollows of the steel
rust = np.array([0.03, 0.026, 0.023], dtype=np.float32)  # near-neutral dark: orange stays for the ember and fire
base = base * (1 - rust_m[..., None] * 0.45) + rust * rust_m[..., None] * 0.45
edge = np.clip((ao - 0.93) / 0.07, 0, 1)
base = base + (edge * metal * (1 - rust_m) * 0.04)[..., None]  # only exposed edges keep a dull shine
warm_edge = np.array([0.05, 0.038, 0.026], dtype=np.float32)
base = base + edge[..., None] * cloth[..., None] * warm_edge * (0.6 + 0.8 * grit[..., None])  # painted edge light
# fine material detail at 4K: woven threads on cloth, pebbled grain on leather (colour + normals)
weave, grain = detail[..., 0], np.clip(detail[..., 2] * 8.0, 0, 1)
cloth_only = cloth * (1 - leather) * (1 - hair)
# the weave is barely raised: any deeper and the painted light's hard steps catch on every thread, which
# turned the shirt into ribbed plastic with saw-toothed shadows. Its colour is faint too: threads run straight through the room, so on a chest or a
# shoulder they draw rings like wood grain (27 Dec)
dh = cloth_only * (weave - 0.5) * 0.15 + leather * (grain - 0.5) * 0.6
base = base * (1 + (cloth_only * (weave - 0.45) * 0.09 + leather * (grain - 0.6) * 0.14))[..., None]
gy, gx = np.gradient(dh)
nrm = nrm * 2 - 1
relief = 1.4 * TEX / 4096  # tuned at 4K; a 2K texel spans twice the distance, so its step is twice as big
nrm[..., 0] -= gx * relief
nrm[..., 1] -= gy * relief
nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=-1, keepdims=True), 1e-6) * 0.5 + 0.5
base = np.clip(base, 0, 1)
metal = metal * (1 - rust_m * 0.2)
mr = np.zeros_like(col)
mr[..., 1] = np.clip(rough[..., 0] + (1 - ao) * 0.15 + rust_m * 0.4 + cloth * 0.05, 0, 1)
mr[..., 2] = metal


# an emission strength above 1 bakes to values far above 1, and clipping those per channel turned the
# ember's orange white in the PNG (#71): scale by the brightest channel to keep the hue
emit = emit / np.maximum(emit.max(-1, keepdims=True), 1.0)


def save(arr, name, color, size=TEX):
    """Write a PNG (sRGB values for colour maps) and load it back as an image."""
    if size < TEX:
        k = TEX // size
        arr = arr.reshape(size, k, size, k, -1).mean(axis=(1, 3))
    a = np.clip(arr, 0, 1)
    if color:  # Blender float pixels are linear; store sRGB
        a = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)
    path = os.path.join(OUT, f"{KIT}{'_alt' if ALT else ''}_{name}.png")  # alt bakes must not share PNGs
    Image.fromarray((a[::-1] * 255).astype(np.uint8)).save(path)
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = "sRGB" if color else "Non-Color"
    img.pack()
    return img


b_img, mr_img, e_img = save(base, "basecolor", True), save(mr, "mr", False), save(emit, "emissive", True, EMISSIVE_TEX)
n_img = save(nrm, "normal", False)

# ---- one atlas material for the whole kit
km = bpy.data.materials.new("Kit_" + KIT)
km.use_nodes = True
nt = km.node_tree
p = nt.nodes["Principled BSDF"]
tb = nt.nodes.new("ShaderNodeTexImage")
tb.image = b_img
nt.links.new(tb.outputs["Color"], p.inputs["Base Color"])
tm = nt.nodes.new("ShaderNodeTexImage")
tm.image = mr_img
sep = nt.nodes.new("ShaderNodeSeparateColor")
nt.links.new(tm.outputs["Color"], sep.inputs["Color"])
nt.links.new(sep.outputs["Green"], p.inputs["Roughness"])
nt.links.new(sep.outputs["Blue"], p.inputs["Metallic"])
te = nt.nodes.new("ShaderNodeTexImage")
te.image = e_img
nt.links.new(te.outputs["Color"], p.inputs["Emission Color"])
p.inputs["Emission Strength"].default_value = 2.5  # 8 clipped the ember to yellow under Filmic (#71)
tn = nt.nodes.new("ShaderNodeTexImage")
tn.image = n_img
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
for o in gear:
    o.data.materials.clear()
    o.data.materials.append(km)
    # keep only the atlas UVs so glTF exports the right map
    for uv in [u for u in o.data.uv_layers if u.name != "Atlas"]:
        o.data.uv_layers.remove(uv)

name = KIT + ("_alt" if ALT else "")
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, name + "_textured.blend"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "emberfall_" + name + ".glb"), export_format="GLB",
                          use_selection=False, export_skins=True)
print("BAKED", name, len(gear), "objects")
