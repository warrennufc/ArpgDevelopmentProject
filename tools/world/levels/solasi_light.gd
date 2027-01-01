extends "res://tools/world/levels/city_fire.gd"
## Light of the Solasi quarter (World & Levels tool, not shipped): the red heart
## of the glass furnace and the still hearths against the cold light held in the
## Binding Lens, the star tower and a few lamps that never quite went out. Every
## lamp stands at a source the player can see. Original work.

const COLD := Color(0.6, 0.74, 1.0)
const LAMP := Color(1.0, 0.6, 0.28)


func build(holder: Node) -> void:
	super(holder)
	var posts: Array = d.get("lamp_posts")
	var i := 0
	for p in posts:
		if p[1]:
			var at := _at(p[0], float(d.get("GLOBE_H")))
			var lamp := _lamp("Spark_%02d" % i, "cold spark in a street lamp", at + TO_CAMERA * 0.7)
			_tune(lamp, COLD, 2.8, 11.0, 1.0, false)
			_glow("Halo_spark_%02d" % i, at, 2.8, COLD, 0.34)
		i += 1
	i = 0
	for at: Vector3 in d.call("bridge_lamps"):
		var globe := at + Vector3.UP * 0.42
		var lamp := _lamp("Pier_%d" % i, "cold spark on a bridge's pier", globe + TO_CAMERA * 0.7)
		_tune(lamp, COLD, 2.6, 10.0, 1.0, false)
		_glow("Halo_pier_%d" % i, globe, 2.4, COLD, 0.3)
		i += 1


func _bake_flicker() -> void:
	# The cold light breathes slowly in its shader; only fire flickers.
	for lamp_name: String in _flicker.keys():
		var c := (_lamps.get_node(lamp_name) as OmniLight3D).light_color
		if c.b > c.r:
			_flicker.erase(lamp_name)
	super()


func _layout_fire(l: Dictionary) -> void:
	var why := String(l["why"])
	var p := Vector2(l["pos"][0], l["pos"][1])
	var lamp := _lamp_named(why)
	var energy: float = l["energy"]
	var reach: float = l["range"]
	if why.begins_with("glass furnace"):
		# Its three glory holes face the yard; the light spills across the floor.
		lamp.position = _at(p, 2.0) + TO_CAMERA * 4.4
		_tune(lamp, FIRE_FAR, energy, reach, 0.8, true)
		_glow("Halo_furnace", _at(p, 1.8) + TO_CAMERA * 3.2, 11.0, FIRE_FAR, 0.2)
		_sparks("Embers_furnace", _at(p, 6.8), 0.5, 60)
		_smoke("Smoke_furnace", _at(p, 7.2), 0.6, 30, 2.8)
	elif why.begins_with("still hearth"):
		_flame(
			"Flame_%s" % why.right(4), _at(p + Vector2(0, 4.5), 0.3), Vector2(1.3, 1.4), 1.4, 0.4
		)
		lamp.position = _at(p, 1.7)
		_tune(lamp, FIRE, energy, reach, 0.95, false)
		_glow("Halo_%s" % why.right(4), _at(p + Vector2(0, 0.8), 1.0), 5.0, FIRE_FAR, 0.14)
		_sparks("Embers_%s" % why.right(4), _at(p + Vector2(0, 4.0), 0.8), 0.3, 20)
	elif why.begins_with("college library"):
		_tune(lamp, FIRE_FAR, energy, reach, 0.85, true)
		for dy in [-8.0, 8.0]:
			var more := _lamp(
				"Library_%d" % int(dy), "college library, embers", _at(p + Vector2(0, dy), 2.6)
			)
			_tune(more, FIRE_FAR, energy * 0.7, reach * 0.75, 0.9, false)
		for dy in [-8.5, 0.0, 8.0]:
			_smoke("Smoke_library_%d" % int(dy), _at(p + Vector2(-8, dy), 9.0), 1.4, 24, 3.6)
			_sparks("Embers_library_%d" % int(dy), _at(p + Vector2(-8, dy), 8.5), 1.8, 40)
		_glow("Halo_library", _at(p, 4.0), 17.0, FIRE_FAR, 0.1)
	elif why.contains("Binding Lens"):
		# In front of the glass, so it lights the court and the steps.
		lamp.position = _at(p, 5.0) + TO_CAMERA * 4.5
		_tune(lamp, COLD, energy, reach, 0.8, true)
		_glow("Halo_lens", _at(p, 5.2) + TO_CAMERA * 1.5, 14.0, COLD, 0.13)
	elif why.contains("armillary"):
		lamp.position = _at(p, 3.0) + TO_CAMERA * 1.9
		_tune(lamp, COLD, energy, reach, 1.0, false)
		_glow("Halo_armillary", _at(p, 3.9), 5.0, COLD, 0.3)
	elif why.contains("Queen's arch"):
		_tune(lamp, COLD, energy, reach, 0.9, false)
		_glow("Halo_arch", _at(p + Vector2(0, 1.0), 3.2), 8.0, COLD, 0.22)
	elif why.contains("star tower"):
		lamp.position = _at(p, float(l["height"])) + TO_CAMERA * 4.0
		_tune(lamp, COLD, energy, reach, 0.8, false)
		_glow("Halo_tower", _at(p, 18.0), 13.0, COLD, 0.16)
	elif why.contains("glassblower's bench"):
		# The one lamp in the yard that still works: it stands among the unsold ones.
		_glow("Halo_bench", _at(p, 1.1), 2.8, COLD, 0.2)
		_glow("Heart_bench", _at(p, 1.1), 0.7, COLD, 0.6)
		lamp.position = _at(p, 1.7)
		_tune(lamp, COLD, energy, reach, 1.0, false)
	elif why.begins_with("watch lantern"):
		_glow("Halo_watch", lamp.position, 3.0, LAMP, 0.3)
		_tune(lamp, LAMP, energy, reach, 1.0, false)
	else:
		super(l)
