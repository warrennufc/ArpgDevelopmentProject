extends "res://tools/world/levels/coast_light.gd"
## Fires and lamps of Ballywrack (World & Levels tool, not shipped), on the Act 1
## coast's sky, grade and flame. Every lamp stands at something burning that the
## player can see: the salvage fire, the forge, hearths through open doors,
## lanterns and the watch fire on the tower house. Original work.

const HORN := Color(1.0, 0.58, 0.26)


func tune_environment(
	env: Environment, sky: ProceduralSkyMaterial, sun: DirectionalLight3D
) -> void:
	super(env, sky, sun)
	# Later in the same dusk than the strand: the doors and fires lead the eye.
	sky.sky_top_color = Color(0.09, 0.12, 0.19)
	sky.sky_horizon_color = Color(0.26, 0.31, 0.4)
	env.ambient_light_color = Color(0.39, 0.45, 0.57)
	env.ambient_light_energy = 0.74
	env.fog_density = 0.0016
	env.adjustment_saturation = 1.08
	sun.light_color = Color(0.72, 0.78, 0.9)
	sun.light_energy = 0.5


func build_fires(builder: Object, holder: Node) -> void:
	b = builder
	_fx = holder
	_lamps = b.zroot.get_node("Lights")
	_disc = _soft_disc()
	_flicker.clear()
	for lm in b.z["landmarks"]:
		var at := _spot(lm["pos"], 0.0)
		match String(lm["kind"]):
			"town_fire":
				_town_fire(String(lm["id"]), at)
			"forge":
				_forge(at)
			"tower_house":
				_watch_fire(b.dresser.watch_fire_at())
			"holy_well":
				var c := _lamp(
					"Candles_well",
					"candles at the holy well",
					at + TO_CAMERA * 1.7 + Vector3(0, 0.7, 0)
				)
				_tune(c, HORN, 0.8, 3.6, 1.0)
	_waypoint_ember()
	_lanterns()
	_hearths()
	_bake_flicker()
	_sky_fill()
	_straw_grass()
	var contact := CoastContact.new()
	contact.strength = 0.4
	contact.reach = 1.15
	contact.margin = 0.2
	contact.build(b)


func _spot(p: Array, lift: float) -> Vector3:
	return w3(p[0], p[1], float(b.h_at(p[0], p[1])) + lift)


func _town_fire(id: String, at: Vector3) -> void:
	var f := _flame("Flame_" + id, at + Vector3(0, 0.1, 0), Vector2(1.9, 2.4), 1.5, 0.5)
	f.set_shader_parameter("spread", 0.17)
	_glow("Halo_" + id, at + Vector3(0, 0.9, 0), 7.0, FIRE_FAR, 0.12)
	_sparks("Embers_" + id, at + Vector3(0, 1.0, 0), 0.35, 40, EMBER)
	_smoke("Smoke_" + id, at + Vector3(0, 2.0, 0), 0.3, 28, 1.3, true)
	var lamp := _lamp_at("salvage fire", at)
	lamp.position = at + Vector3(0, 1.7, 0)
	_tune(lamp, FIRE_FAR, 3.6, 14.5, 0.9)
	lamp.shadow_enabled = true
	lamp.shadow_opacity = 0.8
	lamp.shadow_blur = 2.0


func _forge(at: Vector3) -> void:
	_flame("Flame_forge", at + Vector3(0, 0.88, 0), Vector2(0.75, 0.85), 1.4, 0.4)
	_glow("Halo_forge", at + Vector3(0, 1.2, 0), 4.5, FIRE_FAR, 0.16)
	_sparks("Embers_forge", at + Vector3(0, 1.1, 0), 0.25, 26, EMBER)
	var lamp := _lamp_at("forge", at)
	lamp.position = at + Vector3(0, 1.6, 0) + TO_CAMERA * 0.8
	_tune(lamp, FIRE, 2.6, 8.5, 1.0)
	lamp.shadow_enabled = true
	lamp.shadow_blur = 2.0


func _watch_fire(at: Vector3) -> void:
	var f := _flame("Flame_watch", at + Vector3(0, -0.15, 0), Vector2(1.7, 2.5), 1.6, 0.8)
	f.set_shader_parameter("spread", 0.22)
	_glow("Halo_watch", at + Vector3(0, 0.7, 0), 8.0, FIRE_FAR, 0.2)
	_sparks("Embers_watch", at + Vector3(0, 0.8, 0), 0.3, 40, EMBER)
	_smoke("Smoke_watch", at + Vector3(0, 1.8, 0), 0.3, 26, 1.5, true)
	var lamp := _lamp_at("watch fire", at)
	lamp.position = at + Vector3(0.3, 1.3, 0.3)
	_tune(lamp, FIRE_FAR, 4.2, 15.0, 0.9)
	lamp.shadow_enabled = true
	lamp.shadow_blur = 2.0


func _lanterns() -> void:
	## The gate and stair lanterns from the layout, and one per lantern post. All
	## are found on the props themselves, so the light sits in the horn.
	for q in b.dresser.lantern_spots():
		var at: Vector3 = q[1]
		var lamp: OmniLight3D
		if q[0] == "":
			lamp = _lamp("Lantern_%d_%d" % [int(at.x), int(-at.z)], "lantern on a post", at)
		else:
			lamp = _lamp_at(q[0], at)
		lamp.position = at + TO_CAMERA * 0.4 + Vector3(0, 0.1, 0)
		_tune(lamp, HORN, 2.0, 7.5, 1.1)
		lamp.shadow_enabled = false
		var id := "%d_%d" % [int(at.x * 10.0), int(-at.z * 10.0)]
		_glow("Halo_lantern_" + id, at, 2.8, FIRE_FAR, 0.3)
		_glow("Heart_lantern_" + id, at, 0.7, FIRE, 0.7)


func _hearths() -> void:
	## Light spilling from every lit door onto the wet ground, and turf smoke
	## seeping through the ridge.
	for c in b.z["ballywrack"]["cabins"]:
		var pos := Vector2(c["pos"][0], c["pos"][1])
		var to := (Vector2(c["face"][0], c["face"][1]) - pos).normalized()
		if c["smoke"]:
			_smoke(
				"Smoke_%s" % c["id"],
				w3(pos.x, pos.y, float(b.h_at(pos.x, pos.y)) + 4.7),
				0.5,
				20,
				1.5,
				false
			)
		if not c["lit"]:
			continue
		var a: float = c["size"][0] * 0.5
		var w: float = c["size"][1] * 0.5
		var right := Vector2(-to.y, to.x)
		for q in [["door", -a * 0.12, 1.2, 2.3, 6.5], ["window", a * 0.52, 1.4, 1.0, 3.6]]:
			var p: Vector2 = pos + to * (w + 0.55) + right * float(q[1])
			var lamp := _lamp(
				"%s_%s" % [c["id"], q[0]],
				"hearth light through the %s" % q[0],
				_spot([p.x, p.y], q[2])
			)
			_tune(lamp, FIRE, q[3], q[4], 1.0)
			_flicker[String(lamp.name)] = 0.1
			_glow(
				"Halo_%s_%s" % [c["id"], q[0]],
				_spot([p.x, p.y], q[2] - 0.2),
				2.6 if q[0] == "door" else 1.7,
				FIRE_FAR,
				0.13
			)
