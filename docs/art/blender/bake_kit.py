"""Bake a class kit's procedural materials into one textured atlas (glTF-ready).

python bake_kit.py OUT_DIR warrior|ranger|mage [--alt]
Reads OUT_DIR/<class>_kit.blend (or <class>_alt.blend), writes OUT_DIR/<class>_textured.blend,
OUT_DIR/emberfall_<class>.glb and the atlas PNGs (<class>[_alt]_basecolor/_mr/_emissive/_normal.png).

Every gear object shares one 2048 atlas: base colour (colour x baked AO for a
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
TEX = 2048
SKIP = {"Body", "Body_EyeLeft", "Body_EyeRight"}

bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT, KIT + ("_alt" if ALT else "_kit") + ".blend"))
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.render.bake.margin = 8
sc.render.bake.use_selected_to_active = False  # the body file keeps this on from its normal-map bake
gear = [o for o in bpy.data.objects if o.type == "MESH" and o.name not in SKIP]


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
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.003, area_weight=0.0)
bpy.ops.uv.pack_islands(margin=0.003)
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
    for i, o in enumerate(gear):
        activate([o])
        bpy.ops.object.bake(type=kind, use_clear=(i == 0), margin=4, **kw)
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


sc.cycles.samples = 1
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
grime = np.array([0.05, 0.04, 0.035], dtype=np.float32)
base = col * (0.4 + 0.6 * ao[..., None]) + grime * (1 - ao[..., None]) * 0.3
edge = np.clip((ao - 0.92) / 0.08, 0, 1) * metal  # exposed metal catches light
base = np.clip(base + edge[..., None] * 0.12, 0, 1)
mr = np.zeros_like(col)
mr[..., 1] = np.clip(rough[..., 0] + (1 - ao) * 0.15, 0, 1)
mr[..., 2] = metal


def save(arr, name, color):
    """Write a PNG (sRGB values for colour maps) and load it back as an image."""
    a = np.clip(arr, 0, 1)
    if color:  # Blender float pixels are linear; store sRGB
        a = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)
    path = os.path.join(OUT, f"{KIT}{'_alt' if ALT else ''}_{name}.png")  # own files per setup: parallel bakes raced
    Image.fromarray((a[::-1] * 255).astype(np.uint8)).save(path)
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = "sRGB" if color else "Non-Color"
    img.pack()
    return img


b_img, mr_img, e_img = save(base, "basecolor", True), save(mr, "mr", False), save(emit, "emissive", True)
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
p.inputs["Emission Strength"].default_value = 8.0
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
