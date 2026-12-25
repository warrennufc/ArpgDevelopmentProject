"""Render one built gear figure at the game camera (Cycles, CPU).

python render_figure.py FIG.blend OUT_PREFIX [--ppm 430] [--samples 64] [--size 800x1000] [--close NAME:x,y,z,HEIGHT ...]
Writes OUT_PREFIX.png (lit, on a dark navy-grey ground) and OUT_PREFIX_mask.png (the figure alone, for the black
outline test), or OUT_PREFIX_NAME.png for each --close shot (centre in metres, frame height in metres).
The camera is the game's: orthographic, 45 degrees yaw, 35.264 degrees down. The hero stands turned 15 degrees
toward it on his heel, so the camera sits 30 degrees off his front.
"""
import argparse
import math
import sys

import bpy
from mathutils import Vector

ap = argparse.ArgumentParser()
ap.add_argument("blend")
ap.add_argument("out")
ap.add_argument("--ppm", type=float, default=430)
ap.add_argument("--samples", type=int, default=64)
ap.add_argument("--size", default="800x1000")
ap.add_argument("--centre", default="0,0,0.93")
ap.add_argument("--turn", type=float, default=15)
ap.add_argument("--pitch", type=float, default=35.264)
ap.add_argument("--close", action="append", default=[])
ap.add_argument("--nomask", action="store_true")
a = ap.parse_args(sys.argv[1:])
bpy.ops.wm.open_mainfile(filepath=a.blend)
sc = bpy.context.scene
yaw = math.radians(45 - a.turn)
W, H = map(int, a.size.split("x"))
r = sc.render
r.engine, r.resolution_x, r.resolution_y = "CYCLES", W, H
r.threads_mode, r.threads = "FIXED", 4
sc.cycles.device, sc.cycles.samples, sc.cycles.use_denoising = "CPU", a.samples, True
sc.cycles.max_bounces = 6
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
sc.view_settings.exposure = 0.0

w = sc.world = bpy.data.worlds.new("Dusk")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.11, 0.125, 0.155, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.32

bpy.ops.mesh.primitive_plane_add(size=30)
floor = bpy.context.object
fm = bpy.data.materials.new("Ground")
fm.use_nodes = True
p = fm.node_tree.nodes["Principled BSDF"]
p.inputs["Base Color"].default_value = (0.017, 0.0195, 0.025, 1)
p.inputs["Roughness"].default_value = 1.0
p.inputs["Specular IOR Level"].default_value = 0.0
floor.data.materials.append(fm)


def cam_space(x, y, z):
    """Direction from right / toward-camera / up, relative to the camera's heading."""
    right = Vector((math.cos(yaw), -math.sin(yaw), 0))
    toward = Vector((-math.sin(yaw), -math.cos(yaw), 0))
    return right * x + toward * y + Vector((0, 0, z))


def area(loc, energy, col, size):
    ld = bpy.data.lights.new("L", "AREA")
    ld.energy, ld.color, ld.size = energy, col, size
    ob = bpy.data.objects.new("L", ld)
    sc.collection.objects.link(ob)
    ob.location = cam_space(*loc)
    ob.rotation_euler = (Vector((0, 0, 1.0)) - ob.location).to_track_quat("-Z", "Y").to_euler()


area((-2.6, 2.4, 3.4), 360, (1.0, 0.93, 0.84), 1.5)  # soft key, neutral (no orange light on the gear)
area((2.4, -2.6, 2.9), 420, (0.50, 0.68, 1.0), 0.9)  # cold rim from behind
area((-2.7, -2.0, 2.4), 210, (0.50, 0.68, 1.0), 0.9)  # cold rim, other side
area((3.0, 2.2, 1.5), 60, (0.62, 0.72, 0.95), 2.6)  # weak cool fill

cd = bpy.data.cameras.new("Cam")
cam = bpy.data.objects.new("Cam", cd)
sc.collection.objects.link(cam)
sc.camera = cam
cd.type = "ORTHO"
cd.clip_end = 100


def shoot(centre, frame_h, path, pitch=a.pitch):
    pt = math.radians(pitch)
    cd.ortho_scale = frame_h * max(1.0, r.resolution_x / r.resolution_y)
    d = Vector((-math.sin(yaw) * math.cos(pt), -math.cos(yaw) * math.cos(pt), math.sin(pt)))
    cam.location = Vector(centre) + d * 12
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    r.filepath = path
    bpy.ops.render.render(write_still=True)
    print("WROTE", path, flush=True)


if a.close:
    for c in a.close:
        name, v = c.split(":")
        x, y, z, h = map(float, v.split(","))
        shoot((x, y, z), h, "%s_%s.png" % (a.out, name))
else:
    ctr = tuple(float(x) for x in a.centre.split(","))
    shoot(ctr, H / a.ppm, a.out + ".png")
    if not a.nomask:
        floor.hide_render = True
        r.film_transparent = True
        sc.cycles.samples, sc.cycles.use_denoising = 8, False
        shoot(ctr, H / a.ppm, a.out + "_mask.png")
