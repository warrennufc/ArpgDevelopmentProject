"""Render Emberfall Blender assets (Cycles CPU, works headless).

python render.py BLEND OUT.png VIEW [--pose NAME] [--w 900 --h 1200] [--samples 48]
VIEW: front | three_q | side | back | game  (game = the fixed 45/35 ortho camera)
"""
import argparse
import math
import sys

import bpy
from mathutils import Euler, Vector

ap = argparse.ArgumentParser()
ap.add_argument("blend")
ap.add_argument("out")
ap.add_argument("view")
ap.add_argument("--pose", default="")
ap.add_argument("--w", type=int, default=900)
ap.add_argument("--h", type=int, default=1200)
ap.add_argument("--samples", type=int, default=48)
ap.add_argument("--floor", default="studio")  # studio | dungeon
ap.add_argument("--bloom", type=float, default=0.6)
ap.add_argument("--hide", default="")
args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])

bpy.ops.wm.open_mainfile(filepath=args.blend)
sc = bpy.context.scene
for n in filter(None, args.hide.split(",")):
    if n in bpy.data.objects:
        bpy.data.objects[n].hide_render = True

if args.pose:
    import poses  # noqa: E402  (same folder)
    poses.apply(bpy.data.objects["Skeleton"], args.pose)

# ---- render settings
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = args.samples
sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = args.w, args.h
sc.render.film_transparent = False
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"

# ---- world: navy dusk
w = bpy.data.worlds.new("Dusk")
sc.world = w
w.use_nodes = True
bg = w.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.012, 0.016, 0.03, 1)
bg.inputs[1].default_value = 1.0

# ---- floor
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
fl = bpy.context.object
fm = bpy.data.materials.new("Floor")
fm.use_nodes = True
nt = fm.node_tree
p = nt.nodes["Principled BSDF"]
if args.floor == "dungeon":
    tex = nt.nodes.new("ShaderNodeTexVoronoi")
    tex.inputs["Scale"].default_value = 1.8
    tcn = nt.nodes.new("ShaderNodeTexCoord")
    nt.links.new(tcn.outputs["Object"], tex.inputs["Vector"])
    tex.feature = "DISTANCE_TO_EDGE"
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.004, 0.005, 0.008, 1)
    ramp.color_ramp.elements[1].position = 0.06
    ramp.color_ramp.elements[1].color = (0.03, 0.033, 0.04, 1)
    nt.links.new(tex.outputs["Distance"], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], p.inputs["Base Color"])
    p.inputs["Roughness"].default_value = 0.85
else:
    p.inputs["Base Color"].default_value = (0.035, 0.04, 0.05, 1)
    p.inputs["Roughness"].default_value = 0.9
fl.data.materials.append(fm)


def light(kind, loc, energy, color, size=1.0, rot=None, target=Vector((0, 0, 1.0))):
    ld = bpy.data.lights.new(kind + "L", kind)
    ld.energy = energy
    ld.color = color
    if kind == "AREA":
        ld.size = size
    elif kind == "POINT":
        ld.shadow_soft_size = size
    ob = bpy.data.objects.new(kind, ld)
    sc.collection.objects.link(ob)
    ob.location = loc
    d = target - Vector(loc)
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return ob


if args.floor == "dungeon":
    # in-game: navy dark, warm safe circle from the ember, brazier pool, cold moon rim
    light("POINT", (0.15, -0.55, 1.75), 14, (1.0, 0.6, 0.3), size=0.08)  # carried ember light
    light("POINT", (-1.4, 1.1, 1.1), 320, (1.0, 0.5, 0.18), size=0.15)  # brazier
    light("AREA", (2.4, 2.8, 2.6), 90, (0.45, 0.62, 1.0), size=1.2)
    light("SUN", (0, 0, 10), 0.06, (0.4, 0.5, 0.8))
    bg.inputs[1].default_value = 0.4
    # brazier: iron bowl with emissive coals
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.04, depth=0.75, location=(-1.4, 1.1, 0.375))
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=0.12, radius2=0.26, depth=0.16, location=(-1.4, 1.1, 0.8),
                                    end_fill_type="NOTHING")
    bowl = bpy.context.object
    iron = bpy.data.materials.new("Iron")
    iron.use_nodes = True
    ip = iron.node_tree.nodes["Principled BSDF"]
    ip.inputs["Base Color"].default_value = (0.03, 0.03, 0.03, 1)
    ip.inputs["Metallic"].default_value = 0.8
    ip.inputs["Roughness"].default_value = 0.6
    bowl.data.materials.append(iron)
    bowl.modifiers.new("t", "SOLIDIFY").thickness = 0.01
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22, location=(-1.4, 1.1, 0.84))
    coal = bpy.context.object
    coal.scale = (1, 1, 0.25)
    coal.visible_shadow = False
    cm = bpy.data.materials.new("Coals")
    cm.use_nodes = True
    cp = cm.node_tree.nodes["Principled BSDF"]
    cp.inputs["Emission Color"].default_value = (1.0, 0.3, 0.04, 1)
    cp.inputs["Emission Strength"].default_value = 3.5
    coal.data.materials.append(cm)
    # faint ember ring under the hero (selection / safe-circle read)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.55, minor_radius=0.012, location=(0, 0, 0.01))
    rg = bpy.context.object
    rg.scale = (1, 1, 0.2)
    rmm = bpy.data.materials.new("Ring")
    rmm.use_nodes = True
    rp = rmm.node_tree.nodes["Principled BSDF"]
    rp.inputs["Emission Color"].default_value = (1.0, 0.5, 0.2, 1)
    rp.inputs["Emission Strength"].default_value = 2.5
    rg.data.materials.append(rmm)
else:
    # studio turnaround: warm key, cold rim from behind, faint blue fill
    light("AREA", (-2.2, -2.6, 3.2), 260, (1.0, 0.72, 0.48), size=1.6)
    light("AREA", (2.4, 2.8, 2.6), 420, (0.45, 0.62, 1.0), size=1.2)
    light("AREA", (2.8, -2.0, 1.4), 45, (0.5, 0.6, 0.85), size=3.0)

# ---- camera
cd = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cd)
sc.collection.objects.link(cam)
sc.camera = cam
if args.view == "game":
    cd.type = "ORTHO"
    cd.ortho_scale = 5.0
    yaw, pitch, dist = math.radians(45), math.radians(35), 20
    tgt = Vector((0, 0, 0.9))
    off = Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch))) * dist
    off.x = -off.x
    cam.location = tgt + off
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
else:
    cd.type = "ORTHO"
    cd.ortho_scale = 2.25
    ang = {"front": 0, "three_q": -35, "side": -90, "back": 180}[args.view]
    a = math.radians(ang)
    cam.location = Vector((math.sin(a) * -10, -math.cos(a) * 10, 1.0))
    cam.rotation_euler = Euler((math.radians(90), 0, a), "XYZ")
    cam.rotation_euler.z = -a if False else math.atan2(cam.location.x, -cam.location.y)
    cam.rotation_euler = (Vector((0, 0, 1.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()

sc.render.filepath = args.out
bpy.ops.render.render(write_still=True)
if args.bloom > 0:  # post bloom (the Blender 5 compositor needs a GPU context)
    import numpy as np
    from PIL import Image, ImageFilter

    im = Image.open(args.out).convert("RGB")
    a = np.asarray(im).astype(np.float32) / 255
    lum = a.max(axis=2, keepdims=True)
    bright = np.clip((lum - 0.72) / 0.28, 0, 1) * a
    glow = np.zeros_like(a)
    for r in (4, 12, 30):
        g = Image.fromarray((bright * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r * args.w / 900))
        glow += np.asarray(g).astype(np.float32) / 255
    out = 1 - (1 - a) * (1 - np.clip(glow * args.bloom, 0, 1))
    Image.fromarray((out * 255).astype(np.uint8)).save(args.out)
print("WROTE", args.out)
