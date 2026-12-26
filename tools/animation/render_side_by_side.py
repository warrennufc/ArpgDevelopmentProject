"""Render the old run next to the captured run (both loop on their own cycle).

usage: python tools/animation/render_side_by_side.py <blend from retarget_bvh.py> <outdir> <nframes> <game|side> <step> [samples] [res_x]
Cycles CPU, headless. Weapons are hidden so the comparison is the body alone.
Old run: 40-frame cycle; 100STYLE run: 48 frames, so 240 source frames (120 at step 2) loop seamlessly.
"""
import sys, math, os
import bpy
from mathutils import Vector
blend, outdir, nf, view, step = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], float(sys.argv[5])
samples = int(sys.argv[6]) if len(sys.argv) > 6 else 12
rx = int(sys.argv[7]) if len(sys.argv) > 7 else 960
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
for ob in bpy.data.objects:
    if "MainHand" in ob.name:
        ob.hide_render = True
old = bpy.data.objects["old_rig"]; new = bpy.data.objects["mocap_rig"]
old.animation_data.action = bpy.data.actions["run"]
if view == "side":
    old.location = Vector((0, -0.9, 0)); new.location = Vector((0, 0.9, 0))
    cam_loc, target, oscale = Vector((10, 0, 1.0)), Vector((0, 0, 0.95)), 4.4
else:
    old.location = Vector((-0.8, 0, 0)); new.location = Vector((0.8, 0, 0))
    yaw, pitch = math.radians(35), math.radians(38)
    target = Vector((0, 0, 0.85))
    cam_loc = target + 14 * Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
    oscale = 4.6
bpy.ops.mesh.primitive_plane_add(size=60)
fl = bpy.context.active_object
m = bpy.data.materials.new("floor"); m.use_nodes = True
bsdf = m.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Base Color"].default_value = (0.30, 0.29, 0.27, 1); bsdf.inputs["Roughness"].default_value = 0.9
fl.data.materials.append(m)
bpy.ops.object.light_add(type="SUN", rotation=(math.radians(45), math.radians(10), math.radians(-35)))
bpy.context.active_object.data.energy = 4.0
bpy.context.active_object.data.angle = math.radians(8)
if not sc.world:
    sc.world = bpy.data.worlds.new("w")
sc.world.use_nodes = True
bg = sc.world.node_tree.nodes["Background"]
bg.inputs["Color"].default_value = (0.42, 0.45, 0.5, 1); bg.inputs["Strength"].default_value = 0.7
cd = bpy.data.cameras.new("cam"); cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
cd.type = "ORTHO"; cd.ortho_scale = oscale
cam.location = cam_loc
cam.rotation_euler = (target - cam_loc).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.samples = samples; sc.cycles.use_denoising = True; sc.cycles.device = "CPU"
sc.render.resolution_x = rx; sc.render.resolution_y = rx * 9 // 16
sc.view_settings.view_transform = "AgX" if "AgX" in [i.identifier for i in sc.view_settings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
os.makedirs(outdir, exist_ok=True)
for i in range(nf):
    f = 1 + i * step
    sc.frame_set(int(f), subframe=f - int(f))
    sc.render.filepath = os.path.join(outdir, f"f_{i:04d}.png")
    bpy.ops.render.render(write_still=True)
