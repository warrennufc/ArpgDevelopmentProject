extends "res://tools/world/levels/coast_water.gd"
## The sea under Ballywrack (World & Levels tool, not shipped): the Act 1 sea, which
## also breaks round the skerries off the headland ("skerries" in the layout's
## "ballywrack" object). The water shader reads how far it is to the shore; here a
## skerry is a shore too, so its foam and swell need nothing of their own.
## Original work.

## The swell feels a skerry this much later than it feels the land, metres.
const LATE := 0.6


func _sea_d(x: float, y: float) -> float:
	var d := super(x, y)
	for q: Array in b.z.get("ballywrack", {}).get("skerries", []):
		var off := Vector2(x - q[0], y - q[1]).length() - float(q[2])
		# Never quite ashore: there is rock there, not sand.
		d = maxf(d, minf(-off - LATE, -0.3))
	return d


## The way out to the open sea from a point in the water.
func seaward(x: float, y: float) -> Vector2:
	var fall := Vector2(
		b.lerp_field(b.sd_sea, x - 2.0, y) - b.lerp_field(b.sd_sea, x + 2.0, y),
		b.lerp_field(b.sd_sea, x, y - 2.0) - b.lerp_field(b.sd_sea, x, y + 2.0)
	)
	return fall.normalized()
