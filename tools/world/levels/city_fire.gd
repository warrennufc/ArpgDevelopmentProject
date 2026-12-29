extends RefCounted
## Fires, firelight, smoke and embers for the Act 4 city (World & Levels tool, not
## shipped). dress_city.gd calls build() while build_zone.gd builds the zone.
##
## M, 2026-12-21: light comes from a source the player can see, and a burning
## house throws a warm red glow over the street. So every fire here is a set: a
## flame, a halo in the smoke, embers, an underlit smoke column, and lamps that
## stand in the open in front of the fire (never inside the shell, whose walls
## would swallow the light). The halo shader is shared with the Act 1 coast
## (fire_glow). Original work.

const KIT := preload("res://tools/world/levels/city_kit.gd")
const FLAME_SHADER := preload("res://assets/shaders/world/city_flame.gdshader")
const GLOW_SHADER := preload("res://assets/shaders/world/fire_glow.gdshader")

## Firelight near the flames, and the redder light that reaches down the street.
const FIRE := Color(1.0, 0.5, 0.2)
const FIRE_FAR := Color(1.0, 0.36, 0.1)
const WET := preload("res://tools/world/levels/city_wet.gd")
const EMBER := Color(1.0, 0.36, 0.08)
const CHAR := Color(0.05, 0.042, 0.038, 0.0)
const COAL := Color(1.0, 0.42, 0.1, 0.0)
## The most glow a halo may lay over the hero on the walked line, or over a pack. A halo
## hangs before the ground (fire_glow.gdshader), so it greys them as much as what is behind
## them: at the chandlers' stair the mobs stood orange on orange.
const HAZE_ON_HIM := 0.018
## The middle of his body over the ground, in metres.
const CHEST := 1.0
## How much of its smoke a fire keeps where the column would drift across the hero.
const THIN_SMOKE := 0.3
## Unit vector from the ground toward the fixed game camera, level.
const TO_CAMERA := Vector3(0.7071, 0.0, 0.7071)
## Seconds in the looping flicker; every key track is this long.
const FLICKER_LOOP := 6.4
## Only this many lamps in the whole zone cast shadows (the frame budget).
const MAX_SHADOWS := 6

var d: Object  # the city dresser
var b: Object  # the zone builder
var rng := RandomNumberGenerator.new()
var _fx: Node
var _lamps: Node
var _disc: GradientTexture2D
var _flicker := {}
var _shadows := 0
var _watched := PackedVector2Array()
var _wet: RefCounted


func _init(dresser: Object) -> void:
	d = dresser
	b = dresser.get("b")
	rng.seed = int(b.z["seed"]) + 900
	_wet = WET.new(dresser)


## Charred timbers and coals at every open fire; runs before the city meshes are
## written, so the wood joins the 40 m chunks.
func build_fuel() -> void:
	for l in b.z["lights"]:
		if String(l["why"]).begins_with("house fire"):
			_timbers(Vector2(l["pos"][0], l["pos"][1]), 2.4, 12)
	for f in b.z["city"].get("street_fires", []):
		_timbers(Vector2(f[0], f[1]), f[2], 7)


## Lets the paving mirror what stands on it; runs once the ground has its colours.
func wet_streets() -> void:
	_wet.call("lay")


func build(holder: Node) -> void:
	_fx = holder
	_lamps = b.zroot.get_node("Lights")
	_disc = _soft_disc()
	for l in b.z["lights"]:
		_layout_fire(l)
	for f in b.z["city"].get("street_fires", []):
		_street_fire(Vector2(f[0], f[1]), f[2])
	for h in d.get("houses"):
		if h["burning"] == 2:
			_burning_house(h)
		elif h["burning"] == 1:
			_smouldering_house(h)
	_bake_flicker()


# --- fires ------------------------------------------------------------------


func _at(p: Vector2, h: float) -> Vector3:
	return Vector3(p.x, d.call("ground", p.x, p.y) + h, -p.y)


func _timbers(p: Vector2, r: float, count: int) -> void:
	if d.has_method("deal"):
		d.call("deal", 40, p.x, p.y, rng)
	var st: SurfaceTool = d.call("st_at", "stone", p)
	var glow: SurfaceTool = d.call("st_at", "fire", p)
	for k in range(count):
		var a := rng.randf() * TAU
		var foot := p + Vector2(cos(a), sin(a)) * r * rng.randf_range(0.6, 1.05)
		var head := p + Vector2(cos(a), sin(a)) * r * rng.randf_range(-0.3, 0.2)
		KIT.beam(
			st,
			_at(foot, 0.05),
			_at(head, r * rng.randf_range(0.15, 0.65)),
			rng.randf_range(0.12, 0.2),
			CHAR
		)
	for k in range(count * 2):
		var a := rng.randf() * TAU
		var q := p + Vector2(cos(a), sin(a)) * r * sqrt(rng.randf()) * 0.75
		var s := rng.randf_range(0.12, 0.26)
		KIT.rubble(glow, _at(q, 0.06), Vector3(s, s * 0.5, s), COAL, rng)
		KIT.rubble(st, _at(q + Vector2(0.2, 0.1), 0.06), Vector3(s, s * 0.5, s), CHAR, rng)


func _layout_fire(l: Dictionary) -> void:
	## A lamp the layout names: moved onto the flame it stands for.
	var why := String(l["why"])
	var p := Vector2(l["pos"][0], l["pos"][1])
	var lamp := _lamp_named(why)
	var id := why.replace(" ", "_").replace(",", "").replace("-", "_")
	if d.has_method("deal"):
		d.call("deal", 41, p.x, p.y, rng)
	if why.begins_with("house fire"):
		for k in range(5):
			var a := TAU * k / 5.0 + 0.4
			var off := Vector2(cos(a), sin(a)) * (1.7 if k > 0 else 0.0)
			var size := rng.randf_range(2.2, 3.2) * (1.25 if k == 0 else 1.0)
			_flame(
				"Flame_%s_%d" % [id, k], _at(p + off, 0.1), Vector2(size * 0.95, size), 1.35, 1.0
			)
		_glow("Halo_%s" % id, _at(p, 3.0), 15.0, FIRE_FAR, 0.12)
		_sparks("Embers_%s" % id, _at(p, 2.0), 1.6, 60)
		_smoke("Smoke_%s" % id, _at(p, 4.2), 1.2, 30, 3.4)
		lamp.position = _at(p, 4.6)
		_tune(lamp, FIRE_FAR, 5.0, 19.0, 0.9, true)
	elif why.contains("arcade"):
		_flame("Flame_%s" % id, _at(p, 0.1), Vector2(1.6, 2.0), 1.4, 0.6)
		_glow("Halo_%s" % id, _at(p, 1.4), 8.0, FIRE_FAR, 0.13)
		_sparks("Embers_%s" % id, _at(p, 1.0), 0.5, 26)
		lamp.position = _at(p + Vector2(0.6, -3.4), 2.4)
		_tune(lamp, FIRE, 3.4, 14.0, 1.0, false)
	elif why.begins_with("brazier"):
		_flame("Flame_%s" % id, _at(p, 1.05), Vector2(0.9, 1.35), 1.5, 0.4)
		_glow("Halo_%s" % id, _at(p, 1.6), 5.5, FIRE_FAR, 0.16)
		_sparks("Embers_%s" % id, _at(p, 1.5), 0.25, 24)
		lamp.position = _at(p, 2.3)
		_tune(lamp, FIRE, 3.6, 13.0, 0.95, true)
	elif why.contains("embers"):
		for k in range(3):
			var off := Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7))
			_flame("Flame_%s_%d" % [id, k], _at(p + off, 0.15), Vector2(0.8, 1.0), 1.3, 0.8)
		_glow("Halo_%s" % id, _at(p, 0.9), 5.0, FIRE_FAR, 0.09)
		_sparks("Embers_%s" % id, _at(p, 0.8), 0.7, 30)
		_smoke("Smoke_%s" % id, _at(p, 1.6), 0.5, 18, 1.6)
		lamp.position = _at(p, 1.9)
		_tune(lamp, FIRE, 3.0, 12.0, 1.0, false)
	elif why.contains("candles"):
		_glow("Halo_%s" % id, _at(p, 1.0), 6.5, Color(1.0, 0.5, 0.2), 0.2)
		lamp.position = _at(p, 2.1) + TO_CAMERA * 2.2
		_tune(lamp, Color(1.0, 0.62, 0.32), 2.8, 12.0, 1.0, false)
	elif why.contains("waypoint"):
		_light_waypoint(lamp)


## The ember burns in the stone, 3.4 m north of where the hero arrives (see
## build_zone.gd), so its light stands before that face and not on bare ground.
func _light_waypoint(lamp: OmniLight3D) -> void:
	lamp.shadow_enabled = false
	lamp.light_specular = 0.16
	var stone := b.zroot.find_child("WaypointStone", true, false) as Node3D
	if stone != null:
		lamp.position = stone.position + Vector3(0, 1.6, 0) + TO_CAMERA * 1.1


func _street_fire(p: Vector2, r: float) -> void:
	## Fallen rafters burning at the street's edge.
	var id := "street_%d_%d" % [int(p.x), int(p.y)]
	if d.has_method("deal"):
		d.call("deal", 42, p.x, p.y, rng)
	for k in range(2):
		var off := Vector2(k - 0.5, 0.0).rotated(0.8 + p.x) * r * 0.55
		var size := r * rng.randf_range(1.5, 1.9) * (1.2 if k == 1 else 0.85)
		_flame("Flame_%s_%d" % [id, k], _at(p + off, 0.1), Vector2(size * 1.05, size), 1.4, 0.8)
	_glow("Halo_%s" % id, _at(p, 1.3), 6.0 + r * 2.0, FIRE_FAR, 0.13)
	_sparks("Embers_%s" % id, _at(p, 0.9), r * 0.6, 30)
	_smoke("Smoke_%s" % id, _at(p, 1.0 + r * 1.4), r * 0.5, 20, 1.5 + r * 0.5)
	var lamp := _lamp("Fire_%s" % id, "street fire, burning rafters", _at(p, 1.0 + r))
	_tune(lamp, FIRE, 3.4 + r, 11.0 + r * 2.5, 0.95, false)


func _burning_house(h: Dictionary) -> void:
	## The street in front of a burning house glows; its flames show over the wall.
	var p: Vector2 = h["p"]
	var f: Vector2 = h["f"]
	var hw: float = h["hw"]
	var id := "house_%d_%d" % [int(p.x), int(p.y)]
	var mid: Vector2 = p - f * float(h["d"]) * 0.5
	if d.has_method("deal"):
		d.call("deal", 43, p.x, p.y, rng)
	for k in range(3):
		var off := Vector2(rng.randf_range(-0.28, 0.28) * float(h["w"]), 0.0).rotated(f.angle())
		var size := rng.randf_range(2.0, 3.0)
		var base := maxf(hw * 0.7 - 0.6, 0.2)
		_flame("Flame_%s_%d" % [id, k], _at(mid + off, base), Vector2(size * 1.0, size), 1.35, 0.6)
	_sparks("Embers_%s" % id, _at(mid, hw), 1.4, 44)
	_smoke("Smoke_%s" % id, _at(mid, hw + 2.0), 1.1, 24, 3.0)
	if not h["street"]:
		return
	_glow("Halo_%s" % id, _at(p + f * 0.6, 2.4), 11.0, FIRE_FAR, 0.1)
	var lamp := _lamp(
		"Fire_%s" % id, "burning house, light from its openings", _at(p + f * 2.0, 2.7)
	)
	_tune(lamp, FIRE, 4.6, 15.0, 0.95, true)


func _smouldering_house(h: Dictionary) -> void:
	## Embers behind the windows: a low red light on the sill and the setts.
	if not h["street"] or float(h["hw"]) < 2.4:
		return
	var p: Vector2 = h["p"]
	var f: Vector2 = h["f"]
	var id := "house_%d_%d" % [int(p.x), int(p.y)]
	var lamp := _lamp("Ember_%s" % id, "embers behind the windows", _at(p + f * 1.3, 1.7))
	_tune(lamp, FIRE_FAR, 2.2, 8.5, 1.0, false)
	_glow("Halo_%s" % id, _at(p + f * 0.4, 1.8), 5.0, FIRE_FAR, 0.09)
	var mid: Vector2 = p - f * float(h["d"]) * 0.5
	_smoke("Smoke_%s" % id, _at(mid, float(h["hw"]) + 0.6), 0.8, 14, 2.2)


# --- lamps ------------------------------------------------------------------


func _lamp_named(why: String) -> OmniLight3D:
	for n in _lamps.get_children():
		if n is OmniLight3D and String(n.get_meta("why", "")) == why:
			return n
	return null


func _lamp(lamp_name: String, why: String, p: Vector3) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = p
	o.set_meta("why", why)
	b.add(_lamps, o, lamp_name)
	return o


func _tune(
	o: OmniLight3D, col: Color, energy: float, reach: float, falloff: float, shadow: bool
) -> void:
	o.light_color = col
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = falloff
	o.light_specular = 0.16
	o.light_size = 0.35
	o.light_volumetric_fog_energy = 0.7
	if _before_the_way(o.position):
		o.light_volumetric_fog_energy = 0.25
	o.shadow_enabled = shadow and _shadows < MAX_SHADOWS
	if o.shadow_enabled:
		_shadows += 1
		o.shadow_blur = 2.0
		o.shadow_opacity = 0.8
	# The camera sits 40 m from the hero: past the screen's edge a lamp costs
	# nothing.
	o.distance_fade_enabled = true
	o.distance_fade_begin = 74.0
	o.distance_fade_shadow = 70.0
	o.distance_fade_length = 12.0
	_flicker[String(o.name)] = 0.14


func _bake_flicker() -> void:
	## Gentle flicker as one looping animation, so the zone needs no script.
	var anim := Animation.new()
	anim.length = FLICKER_LOOP
	anim.loop_mode = Animation.LOOP_LINEAR
	for lamp_name: String in _flicker:
		var lamp := _lamps.get_node(lamp_name) as Light3D
		var depth: float = _flicker[lamp_name]
		if d.has_method("deal"):
			d.call("deal_named", "flicker %s" % lamp_name, rng)
		var tr := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(tr, "%s:light_energy" % lamp_name)
		anim.track_set_interpolation_type(tr, Animation.INTERPOLATION_CUBIC)
		var t := 0.0
		while t < FLICKER_LOOP - 0.1:
			var k := 1.0 + rng.randf_range(-depth, depth * 0.6)
			anim.track_insert_key(tr, t, lamp.light_energy * (1.0 if t == 0.0 else k))
			t += rng.randf_range(0.14, 0.4)
	var lib := AnimationLibrary.new()
	lib.add_animation("flicker", anim)
	b.save_res(lib, "fire_flicker")
	var player := AnimationPlayer.new()
	player.add_animation_library("", lib)
	player.autoplay = "flicker"
	b.add(_lamps, player, "FireFlicker")


# --- effects ----------------------------------------------------------------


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


func _flame(node_name: String, p: Vector3, size: Vector2, energy: float, push: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = FLAME_SHADER
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("push", push)
	m.set_shader_parameter("detail", clampf(size.y / 1.7, 0.9, 2.2))
	m.set_shader_parameter("speed", 1.5 / sqrt(maxf(size.y, 0.6)))
	m.render_priority = 1
	_quad(node_name, p, size, size.y * 0.5, m)
	_wet.call("flame_image", _fx, node_name, p, size, m)


func _glow(node_name: String, p: Vector3, size: float, col: Color, strength: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("color", col)
	var over_him := _halo_over_the_way(p, size)
	m.set_shader_parameter("strength", minf(strength, HAZE_ON_HIM / maxf(over_him, 0.001)))
	m.set_shader_parameter("push", minf(size * 0.5, 7.0))
	_quad(node_name, p, Vector2(size, size), 0.0, m)


## Every spot where the player must see somebody: the layout's "walked" lines a metre
## apart, and each pack's own ground, on whichever arm of a fork it stands.
func _seen_ground() -> PackedVector2Array:
	if not _watched.is_empty():
		return _watched
	for line: Array in b.z["city"].get("walked", []):
		for i in range(line.size() - 1):
			var from := Vector2(line[i][0], line[i][1])
			var to := Vector2(line[i + 1][0], line[i + 1][1])
			var steps := maxi(1, ceili(from.distance_to(to)))
			for k in range(steps + 1):
				_watched.append(from.lerp(to, float(k) / steps))
	for pack: Dictionary in b.z.get("packs", []):
		var middle := Vector2(pack["pos"][0], pack["pos"][1])
		_watched.append(middle)
		for k in range(6):
			_watched.append(middle + Vector2.from_angle(TAU * k / 6.0) * float(pack["radius"]))
	return _watched


## How much of a halo's middle strength lies over the hero or a mob, at worst: the falloff
## of fire_glow.gdshader at chest height on screen.
func _halo_over_the_way(p: Vector3, size: float) -> float:
	var nearest := INF
	for q in _seen_ground():
		var off := _at(q, CHEST) - p
		# Right and up on the screen of the fixed camera (yaw 45, pitch 35.264).
		var right := (off.x - off.z) * 0.7071
		var up := (-off.x - off.z) * 0.4082 + off.y * 0.8165
		nearest = minf(nearest, Vector2(right, up).length())
	return pow(maxf(0.0, 1.0 - nearest / (size * 0.5)), 2.6)


## Whether a lamp burns between the camera and that ground, close enough that the smoke
## it lights hangs in front of whoever stands there. Its light on the ground stays as it is.
func _before_the_way(p: Vector3) -> bool:
	for q in _seen_ground():
		var off := Vector2(p.x, -p.z) - q
		var nearer := (off.x - off.y) * 0.7071
		if nearer > 1.0 and nearer < 14.0 and absf(off.x + off.y) * 0.7071 < 6.0:
			return true
	return false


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
	return b.save_res(tex, "soft_disc")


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
	node.visibility_aabb = AABB(Vector3(-7, -2, -7), Vector3(14, 16, 14))
	b.add(_fx, node, node_name)


func _sparks(node_name: String, p: Vector3, radius: float, amount: int) -> void:
	## Embers that rise, wander and burn out.
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	pm.direction = Vector3(0.25, 1.0, 0.0)
	pm.spread = 24.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0.25, 0.1, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 3.0
	pm.color_ramp = _ramp(
		{
			0.0: Color(EMBER.r, EMBER.g, EMBER.b, 0.0),
			0.1: EMBER.lerp(Color(1, 0.8, 0.45), 0.4),
			0.6: EMBER,
			1.0: Color(EMBER.r * 0.5, EMBER.g * 0.3, EMBER.b * 0.3, 0.0),
		}
	)
	_puffs(node_name, p, pm, amount, 3.2, 0.09, 1.6)


func _smoke(node_name: String, p: Vector3, radius: float, amount: int, size: float) -> void:
	## A column that leans with the wind, its foot lit red by the fire below. It rises up
	## the screen, so one that starts nearer the camera than the way is kept thin.
	var thick := THIN_SMOKE if _before_the_way(p) else 1.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	pm.direction = Vector3(0.4, 1.0, 0.1)
	pm.spread = 10.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0.14, 0.0, 0.03)
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var grow := Curve.new()
	grow.max_value = 2.5
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.9))
	var gt := CurveTexture.new()
	gt.curve = grow
	pm.scale_curve = gt
	pm.color_ramp = _ramp(
		{
			0.0: Color(0.42, 0.07, 0.012, 0.0),
			0.1: Color(0.34, 0.06, 0.014, 0.24 * thick),
			0.34: Color(0.12, 0.042, 0.026, 0.26 * thick),
			0.6: Color(0.04, 0.034, 0.036, 0.2 * thick),
			1.0: Color(0.03, 0.03, 0.036, 0.0),
		}
	)
	_puffs(node_name, p, pm, amount, 6.0, size, 1.0)
