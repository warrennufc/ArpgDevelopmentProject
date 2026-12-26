extends SceneTree
# Full-body walk with cloth: three kits walk a loop under the game camera.
# godot --path . --rendering-driver opengl3 --resolution 960x600 --fixed-fps 30 --write-movie walk.avi -s walk_demo.gd -- cloth=1
var kits: Array[Node3D] = []
var skels: Array[Skeleton3D] = []
var t := 0.0
var cloth := 1
var who := -1
var cam: Camera3D
var shader: Shader
const ClothRigScript = preload("res://cloth_rig.gd")  # copy of scripts/art/cloth_rig.gd

func _init():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cloth="):
			cloth = int(a.split("=")[1])
		if a.begins_with("who="):
			who = int(a.split("=")[1])
	shader = load("res://painterly.gdshader")
	var root := Node3D.new()
	get_root().add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.6)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(16, 16)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.22, 0.26)
	fl.material_override = fm
	root.add_child(fl)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.74, 1.0)
	moon.light_energy = 1.3
	moon.rotation_degrees = Vector3(-45, 200, 0)
	moon.shadow_enabled = true
	root.add_child(moon)
	var names := ["warrior", "ranger", "mage"]
	if who >= 0:
		names = [names[who]]
	for f in names:
		var kit: Node3D = (load("res://models/emberfall_%s_merged.glb" % f) as PackedScene).instantiate()
		root.add_child(kit)
		var sk: Skeleton3D = kit.find_children("*", "Skeleton3D", true, false)[0]
		for m in kit.find_children("*", "MeshInstance3D", true, false):
			_paint(m)
		if cloth == 1:
			var rig: SpringBoneSimulator3D = ClothRigScript.new()
			sk.add_child(rig)
		kits.append(kit)
		skels.append(sk)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.5 if who < 0 else 3.4
	cam.rotation_degrees = Vector3(-35, 45, 0)
	cam.position = Vector3(0, 0.8, 0) + cam.basis.z * 14.0
	root.add_child(cam)
	cam.current = true

func _paint(mi: MeshInstance3D):
	for s in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
		if src == null:
			continue
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
		sm.set_shader_parameter("albedo_color", src.albedo_color)
		sm.set_shader_parameter("emission_tex", src.emission_texture)
		sm.set_shader_parameter("emission_color", Color.WHITE if src.emission_texture else src.emission)
		sm.set_shader_parameter("emission_energy", 3.0 if src.emission_enabled else 0.0)
		sm.set_shader_parameter("mr_tex", src.metallic_texture if src.metallic_texture else src.roughness_texture)
		sm.set_shader_parameter("metallic_scale", 1.0 if src.metallic_texture else src.metallic)
		if src.normal_enabled and src.normal_texture:
			sm.set_shader_parameter("normal_tex", src.normal_texture)
			sm.set_shader_parameter("use_normal", true)
		mi.set_surface_override_material(s, sm)

# rotate a bone by an angle about a SKELETON-space axis (rest frame), on top of its rest pose
func _rot(sk: Skeleton3D, bone: String, axis: Vector3, ang: float, acc: Dictionary):
	var b := sk.find_bone(bone)
	if b < 0:
		return
	var g := sk.get_bone_global_rest(b).basis.orthonormalized()
	var q := Quaternion((g.inverse() * axis).normalized(), ang)
	acc[b] = (acc.get(b, Quaternion.IDENTITY) as Quaternion) * q

func _gait(sk: Skeleton3D, p: float):
	var acc := {}
	var X := Vector3.RIGHT
	var Y := Vector3.UP
	var Z := Vector3.BACK  # +Z, the way the character faces
	var s := sin(p)
	var c := cos(p)
	# hips: bob, sway, twist
	var hb := sk.find_bone("Hips")
	sk.set_bone_pose_position(hb, sk.get_bone_rest(hb).origin + Vector3(0, -0.02 + 0.025 * abs(c), 0))
	_rot(sk, "Hips", Y, 0.10 * s, acc)
	_rot(sk, "Hips", Z, 0.04 * c, acc)
	# spine counter-twist and lean, head steadies
	_rot(sk, "Spine", X, 0.05, acc)
	_rot(sk, "Spine", Y, -0.06 * s, acc)
	_rot(sk, "Chest", Y, -0.07 * s, acc)
	_rot(sk, "UpperChest", Z, -0.03 * c, acc)
	_rot(sk, "Neck", Y, 0.06 * s, acc)
	_rot(sk, "Head", X, 0.06 + 0.02 * sin(2.0 * p), acc)
	_rot(sk, "Head", Y, 0.04 * s, acc)
	for side in [["Left", 1.0], ["Right", -1.0]]:
		var n: String = side[0]
		var k: float = side[1]
		var ls := s * k  # >0: this leg forward
		var lc := c * k  # >0: this leg swinging forward
		var thigh := -0.38 * ls + 0.06 * lc
		var knee: float = 0.1 + 0.6 * max(0.0, lc) * (1.0 - 0.6 * max(0.0, -ls))
		_rot(sk, n + "UpperLeg", X, thigh - 0.05, acc)
		_rot(sk, n + "LowerLeg", X, knee, acc)
		_rot(sk, n + "Foot", X, -(thigh + knee) * 0.55 + 0.2 * max(0.0, ls) - 0.25 * max(0.0, -lc) * max(0.0, -ls), acc)
		_rot(sk, n + "Toes", X, 0.35 * max(0.0, -ls) * max(0.0, -lc), acc)
		# arms: down from the A pose, swing against the legs, elbows soft
		_rot(sk, n + "Shoulder", Z, -0.06 * k, acc)
		_rot(sk, n + "UpperArm", Z, -0.75 * k, acc)
		_rot(sk, n + "UpperArm", X, 0.38 * ls, acc)
		_rot(sk, n + "LowerArm", X, -0.35 - 0.25 * max(0.0, ls), acc)
		_rot(sk, n + "Hand", X, -0.12, acc)
		for f in ["Index", "Middle", "Ring", "Little"]:
			for seg in ["Proximal", "Intermediate", "Distal"]:
				_rot(sk, n + f + seg, Z, -0.35 * k, acc)
		_rot(sk, n + "ThumbProximal", X, -0.2, acc)
	for b in acc:
		sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * (acc[b] as Quaternion))

func _process(delta):
	t += delta
	for i in kits.size():
		var fwd: Vector3
		if who < 0:
			var a: float = t * 0.55 + TAU * i / 3.0
			kits[i].position = Vector3(cos(a) * 1.6, 0, sin(a) * 1.6)
			fwd = Vector3(-sin(a), 0, cos(a))
		else:
			# walk toward the camera, weaving so the cloth swings on the turns
			var heading := PI / 4.0 + 0.45 * sin(t * 1.3)
			fwd = Vector3(sin(heading), 0, cos(heading))
			kits[i].position += fwd * 1.3 * delta
		kits[i].basis = Basis.looking_at(-fwd, Vector3.UP)
		_gait(skels[i], t * 6.2 + i)
		if who >= 0:
			cam.position = kits[i].position + Vector3(0, 1.0, 0) + cam.basis.z * 14.0
	return false
