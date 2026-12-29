extends "res://tools/world/levels/city_fire.gd"
## Light of the Hospice of the Last Lantern (World & Levels tool, not shipped):
## the Last Lantern, lamplit windows, the forge, hearths, lantern posts and
## candles. Every lamp stands at a source the player can see. Original work.

const LAMP := Color(1.0, 0.6, 0.28)


func build_fuel() -> void:
	for h in b.z["hospice"]["hearths"]:
		_timbers(Vector2(h[0], h[1]), float(h[2]) * 0.8, 6)


func build(holder: Node) -> void:
	_fx = holder
	_lamps = b.zroot.get_node("Lights")
	_disc = _soft_disc()
	for l in b.z["lights"]:
		_layout_fire(l)
	for h in b.z["hospice"]["hearths"]:
		_hearth(Vector2(h[0], h[1]), h[2])
	var i := 0
	for p in b.z["hospice"]["lantern_posts"]:
		# The lantern hangs 0.55 m out from its post (hospice_buildings.gd).
		var at := _at(Vector2(p[0] + 0.55, p[1]), 2.02)
		var lamp := _lamp("Post_%02d" % i, "lantern on a post", at + Vector3(0, -0.1, 0.25))
		_tune(lamp, LAMP, 2.3, 8.5, 1.1, false)
		_glow("Halo_post_%02d" % i, at, 2.6, LAMP, 0.3)
		i += 1
	for s in b.z["town"]["services"]:
		if s["service"] == "story":  # the Lantern-keeper carries one of his own
			var ahead := (
				Vector2(s["face"][0] - s["pos"][0], s["face"][1] - s["pos"][1]).normalized()
			)
			var hand := Vector2(s["pos"][0], s["pos"][1]) + ahead * 0.42 + ahead.orthogonal() * 0.24
			var lamp := _lamp("Keeper", "the Lantern-keeper's hand lantern", _at(hand, 1.15))
			lamp.position += Vector3(ahead.x, 0, -ahead.y) * 0.5
			_tune(lamp, LAMP, 1.3, 5.0, 1.0, false)
			_glow("Halo_keeper", _at(hand, 1.0), 1.5, LAMP, 0.3)
	i = 0
	for c in b.z["hospice"]["candles"]:
		var lamp := _lamp("Candles_%02d" % i, "candles", _at(Vector2(c[0], c[1]), 0.8))
		_tune(lamp, LAMP, 0.9, 2.6 + float(c[2]), 1.0, false)
		_glow("Halo_candles_%02d" % i, _at(Vector2(c[0], c[1]), 0.3), 2.0 + c[2], LAMP, 0.1)
		i += 1
	_bake_flicker()


func _hearth(p: Vector2, r: float) -> void:
	var id := "hearth_%d_%d" % [int(p.x), int(p.y)]
	for k in range(2):
		var off := Vector2(k - 0.5, 0.0) * r * 0.5
		var size := r * (2.3 if k == 0 else 1.8)
		_flame("Flame_%s_%d" % [id, k], _at(p + off, 0.08), Vector2(size * 0.8, size), 1.4, 0.3)
	_glow("Halo_%s" % id, _at(p, 0.8), 5.5, FIRE_FAR, 0.13)
	_sparks("Embers_%s" % id, _at(p, 0.7), 0.25, 20)
	var lamp := _lamp("Fire_%s" % id, "camp hearth", _at(p, 1.3))
	_tune(lamp, FIRE, 3.2, 11.0, 1.0, true)
	# Low and close, it speckled round shapes with their own shadow.
	lamp.shadow_bias = 0.18
	lamp.shadow_normal_bias = 3.0


func _layout_fire(l: Dictionary) -> void:
	var why := String(l["why"])
	var p := Vector2(l["pos"][0], l["pos"][1])
	var lamp := _lamp_named(why)
	var energy: float = l["energy"]
	var reach: float = l["range"]
	if why == "the Last Lantern":
		_tune(lamp, Color(l["color"][0], l["color"][1], l["color"][2]), energy, reach, 0.8, true)
		_flicker[String(lamp.name)] = 0.05  # it hardly wavers
		# The candles on its steps light the shaft the Lantern itself cannot reach.
		var steps := _lamp("Candles_lantern", "candles on the Lantern's steps", _at(p, 1.5))
		steps.position += TO_CAMERA * 2.3
		_tune(steps, LAMP, 1.5, 5.5, 1.0, false)
		_glow("Halo_last_lantern", lamp.position, 9.0, LAMP, 0.17)
		_glow("Halo_last_lantern_heart", lamp.position, 3.2, Color(1.0, 0.74, 0.42), 0.55)
	elif why.contains("pentice"):
		_glow("Halo_pentice", lamp.position, 2.4, LAMP, 0.25)
		_tune(lamp, LAMP, energy, reach, 1.0, false)
	elif why.contains("windows") or why.contains("great window"):
		_tune(lamp, LAMP, energy, reach, 1.0, false)
		_flicker[String(lamp.name)] = 0.05
	elif why.contains("forge"):
		_flame("Flame_forge", _at(p, 0.95), Vector2(0.7, 0.8), 1.4, 0.5)
		_glow("Halo_forge", _at(p, 1.3), 4.5, FIRE_FAR, 0.16)
		_sparks("Embers_forge", _at(p, 1.2), 0.25, 30)
		lamp.position = _at(p, 1.6) + TO_CAMERA * 1.2
		_tune(lamp, FIRE, energy, reach, 1.0, true)
	elif why.begins_with("watch lantern"):
		_glow("Halo_%s" % why.right(4).strip_edges(), lamp.position, 3.0, LAMP, 0.3)
		_tune(lamp, LAMP, energy, reach, 1.0, false)
	elif why.contains("waypoint"):
		_light_waypoint(lamp)
	else:
		lamp.shadow_enabled = false
