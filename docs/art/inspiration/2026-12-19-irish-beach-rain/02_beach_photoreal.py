"""Photoreal Blender (Cycles) render of M's Irish beach prompt. Standalone concept art.
Run: pip install bpy; FOG=0.006 python 02_beach_photoreal.py -- out.png 40; python tools/art/inspiration/blender/post.py out.png 02_beach_photoreal.jpg"""
import math, random, sys, bpy, bmesh
from mathutils import Vector, noise

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/scene/beach.png"
SAMPLES = int(sys.argv[sys.argv.index("--") + 2]) if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 2 else 64
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    return m, m.node_tree.nodes, m.node_tree.links

# ---------- terrain: beach sloping into the sea, dunes rising on the right
def height(x, y):
    # x across (right positive), y away from camera (sea far)
    beach = -0.06 * (y - 4) - 0.004 * x          # gentle slope down to the sea
    dune_mask = max(0.0, min(1.0, (x - 3.5) / 8))
    dunes = dune_mask * (3.5 + 2.5 * noise.noise(Vector((x * 0.08, y * 0.08, 0.3))) + 1.2 * noise.noise(Vector((x * 0.25, y * 0.25, 1.7))))
    small = 0.08 * noise.noise(Vector((x * 0.9, y * 0.9, 4.2)))
    return beach + dunes + small

bm = bmesh.new()
NX, NY, X0, X1, Y0, Y1 = 220, 260, -60, 60, -4, 90
verts = []
for j in range(NY + 1):
    row = []
    for i in range(NX + 1):
        x = X0 + (X1 - X0) * i / NX; y = Y0 + (Y1 - Y0) * (j / NY) ** 1.6
        row.append(bm.verts.new((x, y, height(x, y))))
    verts.append(row)
for j in range(NY):
    for i in range(NX):
        bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i]))
me = bpy.data.meshes.new("Terrain"); bm.to_mesh(me); bm.free()
for p in me.polygons: p.use_smooth = True
terrain = bpy.data.objects.new("Terrain", me); sc.collection.objects.link(terrain)

m, n, l = mat("Sand")
bsdf = n["Principled BSDF"]
geo = n.new("ShaderNodeNewGeometry"); sep = n.new("ShaderNodeSeparateXYZ"); l.new(geo.outputs["Position"], sep.inputs[0])
wet = n.new("ShaderNodeMapRange"); wet.inputs[1].default_value = -0.5; wet.inputs[2].default_value = 0.6
l.new(sep.outputs["Z"], wet.inputs[0])
dry_c = n.new("ShaderNodeRGB"); dry_c.outputs[0].default_value = (0.5, 0.39, 0.19, 1)
wet_c = n.new("ShaderNodeRGB"); wet_c.outputs[0].default_value = (0.2, 0.17, 0.115, 1)
mixc = n.new("ShaderNodeMix"); mixc.data_type = "RGBA"
l.new(wet.outputs[0], mixc.inputs[0]); l.new(wet_c.outputs[0], mixc.inputs[6]); l.new(dry_c.outputs[0], mixc.inputs[7])
nz = n.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 40
mixv = n.new("ShaderNodeMix"); mixv.data_type = "RGBA"; mixv.blend_type = "MULTIPLY"; mixv.inputs[0].default_value = 0.25
l.new(mixc.outputs[2], mixv.inputs[6]); l.new(nz.outputs["Color"], mixv.inputs[7]); fz = n.new("ShaderNodeMapRange"); fz.inputs[1].default_value = -0.5; fz.inputs[2].default_value = -0.15; fz.clamp = True
l.new(sep.outputs["Z"], fz.inputs[0])
fband = n.new("ShaderNodeMath"); fband.operation = "PINGPONG"; fband.inputs[1].default_value = 0.5; l.new(fz.outputs[0], fband.inputs[0])
fn2 = n.new("ShaderNodeTexNoise"); fn2.inputs["Scale"].default_value = 3.0; fn2.inputs["Detail"].default_value = 14
fmul = n.new("ShaderNodeMath"); fmul.operation = "MULTIPLY"; l.new(fband.outputs[0], fmul.inputs[0]); l.new(fn2.outputs["Fac"], fmul.inputs[1])
fcr = n.new("ShaderNodeValToRGB"); fcr.color_ramp.elements[0].position = 0.24; fcr.color_ramp.elements[1].position = 0.3
l.new(fmul.outputs[0], fcr.inputs[0])
fmix = n.new("ShaderNodeMix"); fmix.data_type = "RGBA"; fmix.inputs[7].default_value = (0.62, 0.64, 0.64, 1)
l.new(fcr.outputs[0], fmix.inputs[0]); l.new(mixv.outputs[2], fmix.inputs[6]); l.new(fmix.outputs[2], bsdf.inputs["Base Color"])
rough = n.new("ShaderNodeMapRange"); rough.inputs[3].default_value = 0.12; rough.inputs[4].default_value = 0.95
l.new(wet.outputs[0], rough.inputs[0]); l.new(rough.outputs[0], bsdf.inputs["Roughness"])
bump = n.new("ShaderNodeBump"); bump.inputs["Strength"].default_value = 0.25
rip = n.new("ShaderNodeTexWave"); rip.inputs["Scale"].default_value = 6; rip.inputs["Distortion"].default_value = 8
l.new(rip.outputs["Fac"], bump.inputs["Height"]); l.new(bump.outputs[0], bsdf.inputs["Normal"])
terrain.data.materials.append(m)

# ---------- ocean with real wave simulation and foam
bpy.ops.mesh.primitive_plane_add(size=2, location=(0, 0, 0))
ocean = bpy.context.object; ocean.name = "Ocean"
mod = ocean.modifiers.new("Ocean", "OCEAN")
mod.geometry_mode = "GENERATE"; mod.size = 1.0; mod.spatial_size = 400; mod.resolution = 20
mod.repeat_x = 1; mod.repeat_y = 1
mod.wave_scale = 4.0; mod.choppiness = 2.2; mod.wind_velocity = 22; mod.wave_alignment = 0.6; mod.wave_direction = math.radians(-90)
mod.use_foam = True; mod.foam_layer_name = "foam"; mod.foam_coverage = 0.35
ocean.location = (-40, 230, -0.55)
m, n, l = mat("Sea")
bsdf = n["Principled BSDF"]
bsdf.inputs["Base Color"].default_value = (0.012, 0.03, 0.035, 1); bsdf.inputs["Roughness"].default_value = 0.06
bsdf.inputs["IOR"].default_value = 1.333
attr = n.new("ShaderNodeAttribute"); attr.attribute_name = "foam"
fr = n.new("ShaderNodeMapRange"); fr.inputs[1].default_value = 0.15; fr.inputs[2].default_value = 0.7
l.new(attr.outputs["Fac"], fr.inputs[0])
foam = n.new("ShaderNodeBsdfPrincipled"); foam.inputs["Base Color"].default_value = (0.7, 0.72, 0.72, 1); foam.inputs["Roughness"].default_value = 0.8
mix = n.new("ShaderNodeMixShader"); out = n["Material Output"]
l.new(fr.outputs[0], mix.inputs[0]); l.new(bsdf.outputs[0], mix.inputs[1]); l.new(foam.outputs[0], mix.inputs[2]); l.new(mix.outputs[0], out.inputs["Surface"])
ocean.data.materials.append(m)
# shore break: a band of foam where water meets sand
bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
surf = bpy.context.object; surf.name = "Surf"; surf.scale = (160, 9, 1); surf.location = (-20, 38, -0.42)
sm = surf.modifiers.new("Disp", "DISPLACE"); tx = bpy.data.textures.new("surfn", "CLOUDS"); tx.noise_scale = 0.6; sm.texture = tx; sm.strength = 0.12
surf.modifiers.new("Sub", "SUBSURF").levels = 5; surf.modifiers.move(1, 0)
m, n, l = mat("Surf"); b = n["Principled BSDF"]; b.inputs["Base Color"].default_value = (0.75, 0.77, 0.77, 1); b.inputs["Roughness"].default_value = 0.7
w = n.new("ShaderNodeTexNoise"); w.inputs["Scale"].default_value = 3; w.inputs["Detail"].default_value = 12
cr = n.new("ShaderNodeValToRGB"); cr.color_ramp.elements[0].position = 0.5; cr.color_ramp.elements[1].position = 0.62
l.new(w.outputs["Fac"], cr.inputs[0]); l.new(cr.outputs[0], b.inputs["Alpha"])
surf.data.materials.append(m)
bpy.data.objects.remove(surf)

# breaking waves: long foaming crests rolling in parallel to the shore
foam_m, n, l = mat("Breaker"); b = n["Principled BSDF"]; b.inputs["Base Color"].default_value = (0.9, 0.92, 0.92, 1); b.inputs["Roughness"].default_value = 0.85; b.inputs["Emission Color"].default_value = (0.75, 0.8, 0.82, 1); b.inputs["Emission Strength"].default_value = 0.35
fnz = n.new("ShaderNodeTexNoise"); fnz.inputs["Scale"].default_value = 1.6; fnz.inputs["Detail"].default_value = 14; fnz.inputs["Roughness"].default_value = 0.65
ftc = n.new("ShaderNodeTexCoord"); fmp = n.new("ShaderNodeMapping"); fmp.inputs["Scale"].default_value = (90, 6, 1)
l.new(ftc.outputs["Generated"], fmp.inputs[0]); l.new(fmp.outputs[0], fnz.inputs["Vector"])
fr2 = n.new("ShaderNodeValToRGB"); fr2.color_ramp.elements[0].position = 0.36; fr2.color_ramp.elements[1].position = 0.5
l.new(fnz.outputs["Fac"], fr2.inputs[0]); l.new(fr2.outputs[0], b.inputs["Alpha"])
for (yy, rad, zz) in [(17, 0.3, -0.5), (24, 0.5, -0.45), (35, 0.8, -0.38), (52, 1.0, -0.3), (75, 1.1, -0.3)]:
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=rad, depth=260, location=(-30, yy, zz), rotation=(0, math.radians(90), 0))
    cr = bpy.context.object; cr.scale = (1, 1.0, 1)
    cr.modifiers.new("S", "SUBSURF").levels = 2
    dd = cr.modifiers.new("D", "DISPLACE"); t3 = bpy.data.textures.new("br", "CLOUDS"); t3.noise_scale = 2.0; dd.texture = t3; dd.strength = rad * 1.2
    cr.data.materials.append(foam_m); bpy.data.objects.remove(cr)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(-30, yy - rad * 4, zz + 0.75)); sp = bpy.context.object; sp.scale = (260, rad * 7, 1)
    sd = sp.modifiers.new('S', 'SUBSURF'); sd.subdivision_type = 'SIMPLE'; sd.levels = 6
    dp = sp.modifiers.new('D', 'DISPLACE'); dp.texture = t3; dp.strength = 0.25
    sp.data.materials.append(foam_m)

# ---------- igneous cliffs across the bay, with dykes
bm = bmesh.new()
CX, CZ = 160, 60
rows = []
for k in range(CZ + 1):
    row = []
    for i in range(CX + 1):
        u = i / CX; v = k / CZ
        x = -160 + 150 * u
        top = 34 + 10 * noise.noise(Vector((u * 4, 0.5, 0))) - 26 * max(0, u - 0.75) * 4
        z = -2 + v * max(4.0, top)
        y = 170 - 40 * u + 6 * noise.noise(Vector((u * 8, v * 3, 2))) + 3 * noise.noise(Vector((u * 30, v * 12, 5))) - v * 4
        row.append(bm.verts.new((x, y, z)))
    rows.append(row)
for k in range(CZ):
    for i in range(CX):
        bm.faces.new((rows[k][i], rows[k][i + 1], rows[k + 1][i + 1], rows[k + 1][i]))
me = bpy.data.meshes.new("Cliffs"); bm.to_mesh(me); bm.free()
cliffs = bpy.data.objects.new("Cliffs", me); sc.collection.objects.link(cliffs)
cliffs.modifiers.new("Sub", "SUBSURF").levels = 1
m, n, l = mat("Basalt"); b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.75
tc = n.new("ShaderNodeTexCoord")
vor = n.new("ShaderNodeTexVoronoi"); vor.inputs["Scale"].default_value = 0.45
mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1, 1, 0.08)  # stretched: columns
l.new(tc.outputs["Object"], mp.inputs[0]); l.new(mp.outputs[0], vor.inputs[0])
wave = n.new("ShaderNodeTexWave"); wave.wave_type = "BANDS"; wave.bands_direction = "X"; wave.inputs["Scale"].default_value = 0.011; wave.inputs["Distortion"].default_value = 4
wr = n.new("ShaderNodeValToRGB"); wr.color_ramp.elements[0].position = 0.93; wr.color_ramp.elements[1].position = 0.955
l.new(tc.outputs["Object"], wave.inputs[0]); l.new(wave.outputs["Fac"], wr.inputs[0])
base = n.new("ShaderNodeMix"); base.data_type = "RGBA"; base.inputs[6].default_value = (0.018, 0.02, 0.022, 1); base.inputs[7].default_value = (0.05, 0.052, 0.05, 1)
l.new(vor.outputs["Distance"], base.inputs[0])
dyke = n.new("ShaderNodeMix"); dyke.data_type = "RGBA"; dyke.inputs[7].default_value = (0.17, 0.16, 0.14, 1)
l.new(wr.outputs[0], dyke.inputs[0]); l.new(base.outputs[2], dyke.inputs[6]); l.new(dyke.outputs[2], b.inputs["Base Color"])
bp = n.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = 0.35
l.new(vor.outputs["Distance"], bp.inputs["Height"]); l.new(bp.outputs[0], b.inputs["Normal"])
cliffs.data.materials.append(m)
# grass cap is implied by fog; add two sea stacks
for (x, y, h, r) in [(-40, 140, 22, 4), (-28, 132, 12, 2.5)]:
    bpy.ops.mesh.primitive_cylinder_add(vertices=7, radius=r, depth=h, location=(x, y, h / 2 - 1))
    s = bpy.context.object; s.data.materials.append(m)
    d = s.modifiers.new("D", "DISPLACE"); t2 = bpy.data.textures.new("st", "CLOUDS"); t2.noise_scale = 1.5; d.texture = t2; d.strength = 0.8

# ---------- marram and reeds on the dunes (instanced blades)
blade = bpy.data.meshes.new("Blade")
bm = bmesh.new(); prev = None; segs = 6
for s in range(segs + 1):
    t = s / segs; w = 0.018 * (1 - t) + 0.0015
    bend = 0.25 * t * t
    a = bm.verts.new((-w, bend, t)); b2 = bm.verts.new((w, bend, t))
    if prev: bm.faces.new((prev[0], prev[1], b2, a))
    prev = (a, b2)
bm.to_mesh(blade); bm.free()
reed_m, n, l = mat("Reed"); b = n["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.55
rc = n.new("ShaderNodeObjectInfo"); rr = n.new("ShaderNodeValToRGB")
rr.color_ramp.elements[0].color = (0.16, 0.14, 0.06, 1); rr.color_ramp.elements[1].color = (0.32, 0.27, 0.12, 1)
l.new(rc.outputs["Random"], rr.inputs[0]); l.new(rr.outputs[0], b.inputs["Base Color"])
b.inputs["Subsurface Weight"].default_value = 0.0
blade.materials.append(reed_m)
coll = bpy.data.collections.new("Reeds"); sc.collection.children.link(coll)
count = 0
spots = [(random.uniform(3, 40), random.uniform(-2, 45)) for _ in range(90000)]
spots += [(random.uniform(1.2, 7), random.uniform(-0.5, 7)) for _ in range(9000)]  # clump right beside the camera
for (x, y) in spots:
    z = height(x, y)
    near_cam = x < 7 and y < 7
    if z < 1.2 and not near_cam: continue
    # denser near the camera so the foreground is a wall of reeds
    if not near_cam and random.random() > 0.35 + 0.65 * max(0, 1 - y / 30): continue
    o = bpy.data.objects.new("r", blade); coll.objects.link(o)
    o.location = (x, y, z - 0.05)
    hgt = random.uniform(0.9, 2.2) * (1.4 if random.random() < 0.2 else 1) * (1.15 if near_cam else 1)
    o.scale = (1, 1, hgt)
    o.rotation_euler = (random.uniform(-0.25, 0.1), random.uniform(-0.3, 0.3) - 0.25, random.uniform(0, 6.28))
    count += 1
print("reeds", count)

# ---------- world: overcast sky + volumetric sea mist
world = bpy.data.worlds.new("Overcast"); sc.world = world; world.use_nodes = True
wn, wl = world.node_tree.nodes, world.node_tree.links
bg = wn["Background"]; grad = wn.new("ShaderNodeTexGradient"); tco = wn.new("ShaderNodeTexCoord")
sepw = wn.new("ShaderNodeSeparateXYZ"); wl.new(tco.outputs["Generated"], sepw.inputs[0])
ramp = wn.new("ShaderNodeValToRGB"); ramp.color_ramp.elements[0].color = (0.07, 0.08, 0.095, 1); ramp.color_ramp.elements[1].color = (0.012, 0.015, 0.022, 1)
ramp.color_ramp.elements[0].position = 0.5; ramp.color_ramp.elements[1].position = 0.75
wl.new(sepw.outputs["Z"], ramp.inputs[0]); wl.new(ramp.outputs[0], bg.inputs["Color"]); bg.inputs["Strength"].default_value = 5.0
noisew = wn.new("ShaderNodeTexNoise"); noisew.inputs["Scale"].default_value = 7; noisew.inputs["Detail"].default_value = 8
wl.new(tco.outputs["Generated"], noisew.inputs["Vector"])
cm = wn.new("ShaderNodeMix"); cm.data_type = "RGBA"; cm.blend_type = "MULTIPLY"; cm.inputs[0].default_value = 0.8
wl.new(ramp.outputs[0], cm.inputs[6]); wl.new(noisew.outputs["Fac"], cm.inputs[7]); wl.new(cm.outputs[2], bg.inputs["Color"])
vol = wn.new("ShaderNodeVolumePrincipled"); vol.inputs["Density"].default_value = float(__import__("os").environ.get("FOG","0.009")); vol.inputs["Color"].default_value = (0.8, 0.85, 0.9, 1)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 150, 25)); fogbox = bpy.context.object; fogbox.scale = (500, 340, 50)
fm, fn, fl = mat("Fog"); fn.remove(fn["Principled BSDF"]); fl.new(vol.outputs[0], fn["Material Output"].inputs["Volume"]); tr = fn.new("ShaderNodeBsdfTransparent"); fl.new(tr.outputs[0], fn["Material Output"].inputs["Surface"]); fogbox.data.materials.append(fm)
fogbox.visible_shadow = False
bpy.ops.mesh.primitive_cube_add(size=1, location=(-40, 220, 3)); mist = bpy.context.object; mist.scale = (500, 360, 10)
mm, mn, ml = mat("Mist"); mn.remove(mn["Principled BSDF"])
mv = mn.new("ShaderNodeVolumePrincipled"); mv.inputs["Color"].default_value = (0.8, 0.84, 0.88, 1)
mtc = mn.new("ShaderNodeTexCoord"); mno = mn.new("ShaderNodeTexNoise"); mno.inputs["Scale"].default_value = 0.012; mno.inputs["Detail"].default_value = 4
mmp = mn.new("ShaderNodeMapping"); mmp.inputs["Scale"].default_value = (1, 1, 6)
ml.new(mtc.outputs["Object"], mmp.inputs[0]); ml.new(mmp.outputs[0], mno.inputs["Vector"])
mcr = mn.new("ShaderNodeMapRange"); mcr.inputs[1].default_value = 0.42; mcr.inputs[2].default_value = 0.7; mcr.inputs[3].default_value = 0.0; mcr.inputs[4].default_value = 0.05
ml.new(mno.outputs["Fac"], mcr.inputs[0]); ml.new(mcr.outputs[0], mv.inputs["Density"])
mtr = mn.new("ShaderNodeBsdfTransparent"); ml.new(mtr.outputs[0], mn["Material Output"].inputs["Surface"]); ml.new(mv.outputs[0], mn["Material Output"].inputs["Volume"])
mist.data.materials.append(mm); mist.visible_shadow = False
sun = bpy.data.lights.new("Sun", "SUN"); sun.energy = 0.6; sun.angle = math.radians(25); sun.color = (0.8, 0.85, 0.9)
so = bpy.data.objects.new("Sun", sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(55), 0, math.radians(160))

# ---------- camera at eye level on the beach
cam = bpy.data.cameras.new("Cam"); cam.lens = 26
co = bpy.data.objects.new("Cam", cam); sc.collection.objects.link(co); sc.camera = co
co.location = (0.5, -2.0, height(0.5, -2) + 2.1)
target = Vector((-18, 60, 1.5)); co.rotation_euler = (target - co.location).to_track_quat("-Z", "Y").to_euler()

r = sc.render; r.engine = "CYCLES"; r.resolution_x = 1600; r.resolution_y = 900; r.resolution_percentage = int(__import__("os").environ.get("PCT","100"))
sc.cycles.device = "CPU"; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True
sc.cycles.max_bounces = 4; sc.cycles.volume_bounces = 0; sc.cycles.volume_step_rate = 4
sc.view_settings.view_transform = "AgX"; sc.view_settings.look = "AgX - Medium High Contrast"; sc.view_settings.exposure = -0.3
r.filepath = OUT; r.image_settings.file_format = "PNG"
bpy.ops.render.render(write_still=True)
print("wrote", OUT)
