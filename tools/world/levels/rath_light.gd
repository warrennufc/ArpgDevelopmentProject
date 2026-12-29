extends "res://tools/world/levels/solasi_light.gd"
## Light of the Queen's Rath (World & Levels tool, not shipped): the household's
## fires in the outer ward, cold star-glass in the inner one, and then the Ember
## Heart, the only warm light on the crown. Original work.

const EMBER_LIGHT := Color(1.0, 0.6, 0.3)


func _layout_fire(l: Dictionary) -> void:
	var why := String(l["why"])
	var p := Vector2(l["pos"][0], l["pos"][1])
	var lamp := _lamp_named(why)
	var h: float = l["height"]
	if why.contains("Ember Heart"):
		# In front of the wound, so it lights the hall and not the back of the glass, and
		# clear of the cradle, which burned white with the lamp at its rim.
		lamp.position = _at(p, h + 0.4) + TO_CAMERA * 4.6
		_tune(lamp, EMBER_LIGHT, l["energy"], l["range"], 0.75, true)
		_glow("Halo_heart", _at(p, h) + TO_CAMERA * 1.6, 11.0, FIRE_FAR, 0.2)
		_sparks("Embers_heart", _at(p, h), 1.2, 70)
		_flicker[String(lamp.name)] = 0.2
	elif why.contains("star-glass") or why.contains("glass fruit") or why.contains("lamp pillars"):
		lamp.position = _at(p, h) + TO_CAMERA * 2.4
		_tune(lamp, COLD, l["energy"], l["range"], 0.85, why.contains("Beacon"))
		if not (why.contains("garden") or why.contains("coach")):
			_glow("Halo_%s" % String(lamp.name), _at(p, h) + TO_CAMERA * 0.8, 7.0, COLD, 0.14)
	else:
		super(l)
