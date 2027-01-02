extends RefCounted
## Sky, fog, grading, lights and fire effects for the Act 1 coast (World & Levels
## tool, not shipped). Called by dress_coast.gd while build_zone.gd builds the
## zone. Every light has a visible source: lamps are matched to the fire, ember
## or lantern they stand for by the layout's "why" and moved onto it, so the
## layout can be re-laid without touching this file. Original work.

const CoastContact := preload("res://tools/world/levels/coast_contact.gd")
const FLAME_SHADER := preload("res://assets/shaders/world/fire_flame.gdshader")
const GLOW_SHADER := preload("res://assets/shaders/world/fire_glow.gdshader")

const FIRE := Color(1.0, 0.68, 0.36)
const FIRE_FAR := Color(1.0, 0.6, 0.27)
const EMBER := Color(1.0, 0.36, 0.08)
## What the way-marks on the strand throw on the sand: amber. Redder light there reads as
## the red circles that announce an attack.
const WAY_LIGHT := Color(1.0, 0.68, 0.18)
const WITCH := Color(0.45, 0.9, 0.5)
## Unit vector from the ground toward the fixed game camera, level.
const TO_CAMERA := Vector3(0.7071, 0.0, 0.7071)
## Seconds in the looping flicker; every key track is this long.
const FLICKER_LOOP := 6.4

var b: Object
var _fx: Node
var _lamps: Node
var _disc: GradientTexture2D
## Light name -> flicker depth (0 to 1), baked into one looping animation.
var _flicker := {}


static func w3(x: float, y: float, h: float) -> Vector3:
	return Vector3(x, h, -y)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	# Cold dusk after the storm (dunes, living-sea and Ballywrack packs): a navy
	# sky fills the shadows, a weak grey light from low cloud shapes the forms.
	sky.sky_top_color = Color(0.13, 0.17, 0.25)
	sky.sky_horizon_color = Color(0.33, 0.38, 0.46)
	sky.ground_horizon_color = Color(0.17, 0.21, 0.28)
	sky.ground_bottom_color = Color(0.05, 0.07, 0.11)
	env.ambient_light_color = Color(0.44, 0.49, 0.58)
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_energy = 0.8
	# The water shader mirrors for itself: engine SSR finds nothing at this camera.
	env.ssr_enabled = false
	env.tonemap_exposure = 1.0
	# The camera sits 40 m off, so even thin fog lays an even grey veil over the
	# whole frame: keep it low, dark and blue, and let the mist banks do the work.
	env.fog_light_color = Color(0.2, 0.26, 0.36)
	env.fog_density = 0.0012
	env.fog_height = 0.4
	env.fog_height_density = 0.04
	env.volumetric_fog_density = 0.0022
	env.volumetric_fog_albedo = Color(0.55, 0.64, 0.78)
	env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
	env.volumetric_fog_ambient_inject = 0.35
	# Screen-space AO is faint at this camera (orthographic, 40 m off), so it runs
	# wide and strong for the hollows under gorse, hulls and banks; coast_contact.gd
	# grounds the props.
	env.ssao_radius = 8.0
	env.ssao_intensity = 7.5
	env.ssao_power = 1.2
	env.ssao_detail = 0.3
	env.ssao_light_affect = 0.55
	# Only fires and foam glints bloom.
	env.glow_intensity = 0.6
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.0
	env.adjustment_color_correction = _grade()
	# Light through cloud: high and soft, so towers and heroes throw a pale, blurred shadow
	# instead of a black wedge, and the shade of a cliff ends in a fade and not a line drawn
	# across pale sand. Much wider, and thin timbers throw a sieve of dots.
	sun.rotation_degrees = Vector3(-46.0, -100.0, 0.0)
	sun.light_color = Color(0.87, 0.88, 0.9)
	sun.light_energy = 0.6
	sun.light_angular_distance = 0.8
	sun.shadow_blur = 2.4
	sun.shadow_opacity = 0.63
	sun.shadow_normal_bias = 2.5


func _grade() -> GradientTexture1D:
	## Per-channel grading curve: a toe that deepens the darks into navy (never
	## pure black) and leaves the highlights, so fire keeps its colour.
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	g.set_color(0, Color(0.024, 0.034, 0.054))
	g.set_color(1, Color(1.0, 0.985, 0.96))
	g.add_point(0.2, Color(0.165, 0.176, 0.198))
	g.add_point(0.45, Color(0.415, 0.42, 0.43))
	g.add_point(0.75, Color(0.77, 0.765, 0.755))
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 256
	return t


# --- fires ------------------------------------------------------------------


func build_fires(builder: Object, holder: Node) -> void:
	b = builder
	_fx = holder
	_lamps = b.zroot.get_node("Lights")
	_disc = _soft_disc()
	_flicker.clear()
	for lm in b.z["landmarks"]:
		var id := String(lm["id"])
		match String(lm["kind"]):
			"campfire":
				_camp_fire(id, w3(lm["pos"][0], lm["pos"][1], b.h_at(lm["pos"][0], lm["pos"][1])))
			"round_tower":
				_tower_fire(id, lm)
			"banner_spar":
				_witch_light(id)
			"town_gate":
				_gate_lanterns(id)
	_waypoint_ember()
	for q: Array in b.z.get("strand", {}).get("way_marks", []):
		_way_mark(q[0], int(q[6]) > 0)
	_bake_flicker()
	_sky_fill()
	_straw_grass()
	var contact := CoastContact.new()
	contact.strength = 0.36
	contact.reach = 1.15
	contact.margin = 0.2
	contact.build(b)


func _sky_fill(color := Color(0.68, 0.75, 0.86), energy := 0.42) -> void:
	## The open western sky behind the camera: a weak, shadowless blue light that
	## keeps form on whatever faces the player, heroes and mobs above all.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-28.0, 62.0, 0.0)
	fill.light_color = color
	fill.light_energy = energy
	fill.light_specular = 0.0
	fill.light_volumetric_fog_energy = 0.0
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill.set_meta("why", "open sky behind the camera")
	b.add(_lamps, fill, "SkyFill")


func _straw_grass() -> void:
	## Winter marram is straw gold and lets light through; without that its blades
	## go black against the sand and compete with the mobs.
	var done := {}
	for n in b.zroot.get_node("Foliage").get_children():
		var mmi := n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null:
			continue
		var mesh := mmi.multimesh.mesh
		var m := mesh.surface_get_material(0) as StandardMaterial3D
		if m == null or done.has(mesh) or m.cull_mode != BaseMaterial3D.CULL_DISABLED:
			continue
		done[mesh] = true
		m.albedo_color = Color(1.06, 1.0, 0.88)
		m.backlight_enabled = true
		m.backlight = Color(0.13, 0.125, 0.09)
		ResourceSaver.save(mesh, mesh.resource_path)


func _camp_fire(id: String, p: Vector3) -> void:
	_hide("LM_%s_flame" % id)
	var fire := _flame("Flame_%s" % id, p + Vector3(0, 0.02, 0), Vector2(1.5, 1.7), 1.35, 0.12)
	fire.set_shader_parameter("spread", 0.36)
	_glow("Halo_%s" % id, p + Vector3(0, 0.5, 0), 4.6, FIRE_FAR, 0.11)
	_sparks("Embers_%s" % id, p + Vector3(0, 0.6, 0), 0.25, 26, EMBER)
	_smoke("Smoke_%s" % id, p + Vector3(0, 1.3, 0), 0.22, 26, 1.0, true)
	# The layout's lamp hangs inside the cooking pot, which shadowed all of it.
	# Lift it over the tripod: chest, keg, lean-to and hero now throw fire shadows.
	var lamp := _lamp_at("castaway", p)
	if lamp == null:
		return
	lamp.position = p + Vector3(0, 1.55, 0)
	_tune(lamp, FIRE_FAR, 2.9, 11.0, 1.0)
	lamp.shadow_enabled = true
	lamp.shadow_opacity = 0.75
	lamp.shadow_blur = 2.0
	# The hot heart of the pool, at the coals: stones, logs and the pot's belly.
	var heart := _lamp("%s_heart" % lamp.name, "castaway fire, coals", p + Vector3(0, 0.45, 0))
	_tune(heart, FIRE, 1.3, 4.5, 1.0)


func _tower_fire(id: String, lm: Dictionary) -> void:
	var base := w3(lm["pos"][0], lm["pos"][1], 0.0)
	_smoke(
		"Smoke_%s" % id,
		base + Vector3(0, b.h_at(lm["pos"][0], lm["pos"][1]) + 13.0, 0),
		0.9,
		22,
		1.8,
		false
	)
	_face_camera(id, base)
	var doors := _hide("LM_%s_fire" % id)
	if doors.is_empty():
		return
	var door: Vector3 = doors[0]
	var out := Vector3(door.x - base.x, 0.0, door.z - base.z).normalized()
	_flame("Flame_%s" % id, door + out * 0.45 + Vector3(0, -0.35, 0), Vector2(1.1, 1.3), 1.6, 0.6)
	_glow("Halo_%s" % id, door + out * 0.5, 5.0, FIRE_FAR, 0.35)
	# Jambs and the wall round the door.
	var lamp := _lamp_at("tower", door)
	if lamp == null:
		return
	lamp.position = door + out * 1.0 + Vector3(0, 0.2, 0)
	_tune(lamp, FIRE, 1.6, 5.0, 1.2)
	lamp.shadow_enabled = false
	# The spill down the knoll: a wide cone out of the door, dying off softly.
	var spill := SpotLight3D.new()
	spill.position = door + out * 0.6 + Vector3(0, 0.4, 0)
	var aim := (out + Vector3(0, -1.15, 0)).normalized()
	spill.basis = Basis.looking_at(aim, Vector3.UP)
	spill.light_color = FIRE
	spill.light_energy = 2.2
	spill.spot_range = 9.0
	spill.spot_attenuation = 1.0
	spill.spot_angle = 62.0
	spill.spot_angle_attenuation = 0.45
	spill.light_specular = 0.3
	spill.set_meta("why", "fire in the round tower's door, spill on the knoll")
	b.add(_lamps, spill, "%s_spill" % lamp.name)
	_flicker[String(spill.name)] = 0.2


func _face_camera(id: String, base: Vector3) -> void:
	## The fire must be seen to light the knoll. The tower is round, so if its
	## door is turned away from the fixed camera, turn the tower (looks only).
	var fire := b.zroot.get_node_or_null("Props/LM_%s_fire" % id) as Node3D
	var tower := b.zroot.get_node_or_null("Props/LM_%s" % id) as Node3D
	var doors := _sources(fire)
	if doors.is_empty() or tower == null:
		return
	var out := Vector3(doors[0].x - base.x, 0.0, doors[0].z - base.z).normalized()
	if out.dot(TO_CAMERA) > 0.8:
		return
	var turn := Basis(Vector3.UP, out.signed_angle_to(TO_CAMERA, Vector3.UP))
	fire.basis = turn * fire.basis
	tower.basis = turn * tower.basis


func _waypoint_ember() -> void:
	## PLACEHOLDER stone (issue #125): the pool belongs under its own ember.
	var stone := b.zroot.get_node_or_null("Props/WaypointStone") as Node3D
	if stone == null or not stone.has_node("Ember"):
		return
	var ember := stone.get_node("Ember") as MeshInstance3D
	var p := stone.transform * ember.position
	ember.material_override = _coal(EMBER, 1.1)
	_glow("Halo_waypoint", p, 1.8, FIRE_FAR, 0.16)
	_glow("Heart_waypoint", p, 0.45, FIRE, 0.7)
	_sparks("Embers_waypoint", p, 0.12, 8, EMBER)
	var lamp := _lamp_at("waypoint", p)
	if lamp == null:
		return
	# Far enough off that the stone's own face keeps its grey.
	lamp.position = p + TO_CAMERA * 1.1
	_tune(lamp, FIRE, 0.45, 6.5, 1.0)
	lamp.shadow_enabled = false


func _way_mark(id: String, burning: bool) -> void:
	## A castaways' way-mark (strand_marks.gd): embers and an amber pool, or a thread of smoke.
	var node := b.zroot.get_node_or_null("Props/WayMark_%s_fire" % id) as Node3D
	var spots := _sources(node)
	if spots.is_empty():
		return
	var p := spots[0]
	if not burning:
		_smoke("Smoke_mark_%s" % id, p, 0.03, 22, 0.42, false)
		# Paler than a chimney's: it has only dark ground behind it.
		var thread := _fx.get_node("Smoke_mark_%s" % id) as GPUParticles3D
		var grey := Color(0.42, 0.46, 0.52)
		(thread.process_material as ParticleProcessMaterial).color_ramp = _ramp(
			{0.0: Color(grey, 0.0), 0.08: Color(grey, 0.3), 1.0: Color(grey, 0.0)}
		)
		return
	(node.get_node("Mesh") as MeshInstance3D).material_override = _coal(EMBER, 1.5)
	# In the sun's shadow only the fire's light was left: a red shape on the sand.
	var stand := b.zroot.get_node("Props/WayMark_%s/Mesh" % id) as MeshInstance3D
	stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fire := _flame("Flame_mark_%s" % id, p + Vector3(0, 0.06, 0), Vector2(0.66, 0.8), 1.45, 0.5)
	fire.set_shader_parameter("spread", 0.2)
	fire.set_shader_parameter("core_color", Color(1.0, 0.64, 0.24))
	_glow("Halo_mark_%s" % id, p, 2.2, FIRE_FAR, 0.12)
	_sparks("Embers_mark_%s" % id, p + Vector3(0, 0.15, 0), 0.14, 12, EMBER)
	_smoke("Smoke_mark_%s" % id, p + Vector3(0, 0.5, 0), 0.06, 10, 0.4, true)
	var lamp := _lamp_at("way-mark ember: %s" % id, p)
	if lamp == null:
		return
	# Out over the way, so that the pool lies before the mark and its own wood stays grey.
	lamp.position = p + TO_CAMERA * 1.45 + Vector3(0, 0.4, 0)
	_tune(lamp, WAY_LIGHT, lamp.light_energy, lamp.omni_range, 1.0)
	lamp.shadow_enabled = false


func _gate_lanterns(id: String) -> void:
	var node := b.zroot.get_node_or_null("Props/LM_%s_lantern" % id) as Node3D
	var spots := _sources(node)
	if spots.is_empty():
		return
	(node.get_node("Mesh") as MeshInstance3D).material_override = _coal(Color(1.0, 0.45, 0.13), 1.2)
	for i in range(spots.size()):
		_glow("Halo_%s_%d" % [id, i], spots[i], 3.2 if i == 0 else 2.2, FIRE_FAR, 0.35)
		_glow("Heart_%s_%d" % [id, i], spots[i], 0.75, FIRE, 0.8)
	var lamp := _lamp_at("lantern", spots[0])
	if lamp == null:
		return
	lamp.position = spots[0] + TO_CAMERA * 0.45 + Vector3(0, 0.25, 0)
	_tune(lamp, FIRE, 2.6, 10.0, 1.2)
	lamp.shadow_enabled = true
	lamp.light_size = 0.2
	lamp.shadow_opacity = 0.6
	lamp.shadow_blur = 2.5


func _witch_light(id: String) -> void:
	## The one hostile green in the zone: a corpse-light in a cage by the herald's banner.
	## Its flame burns behind the near bars, and its lamp hangs out before the cloth, so that
	## the white device on it is the brightest thing there.
	var spots := _hide("LM_%s_light" % id)
	if spots.is_empty():
		return
	var p := spots[0]
	var f := _flame("Flame_%s" % id, p + Vector3(0, -0.72, 0), Vector2(1.5, 1.6), 1.7, 0.0)
	f.set_shader_parameter("spread", 0.22)
	f.set_shader_parameter("core_color", Color(0.75, 1.0, 0.72))
	f.set_shader_parameter("body_color", Color(0.3, 0.85, 0.42))
	f.set_shader_parameter("edge_color", Color(0.05, 0.32, 0.2))
	f.set_shader_parameter("speed", 0.8)
	_glow("Halo_%s" % id, p, 5.5, WITCH, 0.3)
	_sparks("WitchMotes_%s" % id, p - Vector3(0, 1.4, 0), 1.2, 14, WITCH)
	var lamp := _lamp_at("witch-light", p)
	if lamp == null:
		return
	lamp.position = p + TO_CAMERA * 2.1 + Vector3(-1.5, -1.5, 1.5)
	_tune(lamp, WITCH, lamp.light_energy, lamp.omni_range, 1.0)
	lamp.shadow_enabled = false


# --- lamps ------------------------------------------------------------------


func _lamp_at(why: String, near: Vector3) -> OmniLight3D:
	## The layout lamp whose "why" names this source, the nearest if several do.
	var best: OmniLight3D = null
	for n in _lamps.get_children():
		var o := n as OmniLight3D
		if o == null or not String(o.get_meta("why", "")).to_lower().contains(why):
			continue
		if best == null or o.position.distance_to(near) < best.position.distance_to(near):
			best = o
	if best == null:
		push_warning("coast_light: no layout lamp for '%s'" % why)
	return best


func _lamp(lamp_name: String, why: String, p: Vector3) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = p
	o.set_meta("why", why)
	b.add(_lamps, o, lamp_name)
	return o


func _tune(o: OmniLight3D, col: Color, energy: float, reach: float, falloff: float) -> void:
	o.light_color = col
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = falloff
	o.light_specular = 0.35
	o.light_volumetric_fog_energy = 1.0
	_flicker[String(o.name)] = 0.16


func _bake_flicker() -> void:
	## Gentle flicker as one looping animation: no script. The lamps never move,
	## so a fire's shadow map is only redrawn when something in it moves.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(b.z["seed"]) + 900
	var anim := Animation.new()
	anim.length = FLICKER_LOOP
	anim.loop_mode = Animation.LOOP_LINEAR
	for lamp_name: String in _flicker:
		var lamp := _lamps.get_node(lamp_name) as Light3D
		var depth: float = _flicker[lamp_name]
		var tr := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(tr, "%s:light_energy" % lamp_name)
		anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
		var t := 0.0
		while t < FLICKER_LOOP - 0.1:
			var k := 1.0 + rng.randf_range(-depth, depth * 0.6)
			anim.track_insert_key(tr, t, lamp.light_energy * (1.0 if t == 0.0 else k))
			t += rng.randf_range(0.12, 0.34)
	var lib := AnimationLibrary.new()
	lib.add_animation("flicker", anim)
	var player := AnimationPlayer.new()
	player.add_animation_library("", lib)
	player.autoplay = "flicker"
	b.add(_lamps, player, "FireFlicker")


# --- sources ----------------------------------------------------------------


func _sources(node: Node3D) -> Array[Vector3]:
	## Zone positions of the glowing lumps in a fire or lantern mesh (one mesh may
	## hold several), so light and flame always sit on what the player sees.
	var out: Array[Vector3] = []
	if node == null or not node.has_node("Mesh"):
		return out
	var verts: PackedVector3Array = (
		(node.get_node("Mesh") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	)
	var boxes: Array[AABB] = []
	for v in verts:
		var found := false
		for i in range(boxes.size()):
			if boxes[i].grow(0.6).has_point(v):
				boxes[i] = boxes[i].expand(v)
				found = true
				break
		if not found:
			boxes.append(AABB(v, Vector3.ZERO))
	for box in boxes:
		out.append(node.transform * box.get_center())
	return out


func _hide(prop: String) -> Array[Vector3]:
	## Hides a solid stand-in flame (the flame shader replaces it) and returns
	## where it was.
	var node := b.zroot.get_node_or_null("Props/" + prop) as Node3D
	var at := _sources(node)
	if node != null:
		node.visible = false
	return at


# --- effects ----------------------------------------------------------------


func _coal(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 0.4
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


func _quad(node_name: String, p: Vector3, size: Vector2, lift: float, m: Material) -> void:
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0, lift, 0)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader turns the quad to the camera, so cull it as a ball.
	var r := size.length() + 1.0
	mi.custom_aabb = AABB(Vector3.ONE * -r, Vector3.ONE * r * 2.0)
	b.add(_fx, mi, node_name)


func _flame(
	node_name: String, p: Vector3, size: Vector2, energy: float, push: float
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLAME_SHADER
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("push", push)
	m.render_priority = 1
	_quad(node_name, p, size, size.y * 0.5, m)
	return m


func _glow(node_name: String, p: Vector3, size: float, col: Color, strength: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("strength", strength)
	_quad(node_name, p, Vector2(size, size), 0.0, m)


func _soft_disc() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.5, Color(1, 1, 1, 0.35))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


func _ramp(stops: Dictionary) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.keys())
	g.colors = PackedColorArray(stops.values())
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 64
	return t


func _puffs(
	node_name: String,
	p: Vector3,
	pm: ParticleProcessMaterial,
	amount: int,
	life: float,
	size: float,
	energy: float
) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(energy, energy, energy, 1.0)
	m.albedo_texture = _disc
	m.disable_fog = true
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = m
	var node := GPUParticles3D.new()
	node.amount = amount
	node.lifetime = life
	node.preprocess = life
	node.process_material = pm
	node.draw_pass_1 = q
	node.position = p
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_aabb = AABB(Vector3(-5, -2, -5), Vector3(10, 12, 10))
	b.add(_fx, node, node_name)


func _sparks(node_name: String, p: Vector3, radius: float, amount: int, col: Color) -> void:
	## Embers that rise, wander and burn out.
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	pm.direction = Vector3(0.25, 1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0.15, 0.1, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 3.0
	pm.color_ramp = _ramp(
		{
			0.0: Color(col.r, col.g, col.b, 0.0),
			0.1: col.lerp(Color(1, 0.8, 0.45), 0.4),
			0.6: col,
			1.0: Color(col.r * 0.5, col.g * 0.3, col.b * 0.3, 0.0),
		}
	)
	_puffs(node_name, p, pm, amount, 2.6, 0.085, 1.5)


func _smoke(
	node_name: String, p: Vector3, radius: float, amount: int, size: float, underlit: bool
) -> void:
	## Thin smoke; over an open fire its foot catches the flame's colour.
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	pm.direction = Vector3(0.45, 1.0, 0.1)
	pm.spread = 9.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0.12, 0.0, 0.03)
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var grow := Curve.new()
	grow.max_value = 2.5
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 2.2))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	var foot := Color(0.75, 0.33, 0.13, 0.26) if underlit else Color(0.16, 0.19, 0.25, 0.2)
	pm.color_ramp = _ramp(
		{
			0.0: Color(foot.r, foot.g, foot.b, 0.0),
			0.08: foot,
			0.35: Color(0.24, 0.23, 0.25, 0.2),
			1.0: Color(0.15, 0.18, 0.24, 0.0),
		}
	)
	_puffs(node_name, p, pm, amount, 5.0, size, 1.0)
