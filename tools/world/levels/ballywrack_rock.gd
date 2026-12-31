extends "res://tools/world/levels/lair_rock.gd"
## Ballywrack's cliff (World & Levels tool, not shipped): the same basalt columns
## as the strand below and the lair along the shore, standing wherever the
## headland breaks off in view of the camera. The face goes down in broken
## tiers, a few columns to a block: some have slipped, some lean out, and
## the lowest stand in the surf. Original work.

## How far out from the headland's edge the lowest columns stand, metres.
const FOOT := 6.5
const DOWN_SCREEN := Vector2(0.7071, -0.7071)


func build(builder: Object, holder: Node) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 40
	var m := ShaderMaterial.new()
	m.shader = COLUMN_SHADER
	m.set_shader_parameter("moss_share", 0.62)
	m.set_shader_parameter("cap_value", 0.84)
	m.set_shader_parameter("hoar_share", 0.16)
	b.save_res(m, "basalt_column_material")
	var field: Object = FIELD.new(SHELF_PITCH)
	for column: Array in _columns(field):
		var p: Vector2 = column[0]
		var stack := _skerry(p)
		if stack > -900.0:
			_stand(field, p, column[1], stack, _block(p, 2.2))
			continue
		var out: float = -float(b.lerp_field(b.sd_sea, p.x, p.y))
		var steep := _drop(p) > 0.7
		if out > FOOT or (out < -1.4 and not steep):
			continue
		var away := _seaward(p)
		if away.dot(DOWN_SCREEN) < 0.1 and not steep:
			continue
		var top := _tier(p, out, away)
		if top < -900.0 and steep:
			top = _highest(p)  # never a gap with the bare slope behind it
		if top > -900.0:
			_stand(field, p, column[1], top, _block(p, 3.0))
	_raise(field, holder, _merged(m))
	print("ballywrack basalt: %d columns" % field.count)


## How high a skerry's column stands here, or -1000 in open water ("skerries" in the
## layout: [x, y, radius, height]). Highest off its middle, broken down to the surf.
func _skerry(p: Vector2) -> float:
	for q: Array in b.z.get("ballywrack", {}).get("skerries", []):
		var off := p - Vector2(q[0], q[1])
		var reach := off.length() / float(q[2])
		reach += b.noise.get_noise_2d(p.x * 9.0, p.y * 9.0) * 0.35
		if reach > 1.0:
			continue
		var peak := (off / float(q[2]) - Vector2(-0.25, 0.2)).length()
		var top := float(q[3]) * (1.0 - smoothstep(0.1, 1.15, peak))
		return top * rng.randf_range(0.82, 1.0) + rng.randf_range(-0.1, 0.3)
	return -1000.0


## How high the column here stands, or -1000 where there is none.
func _tier(p: Vector2, out: float, away: Vector2) -> float:
	var block := _block(p, 3.0)
	var c: Vector2 = block[0]
	var brow := 0.0
	for back: float in [1.6, 2.6, 3.6]:
		var q := p - away * (maxf(out, 0.0) + back)
		brow = maxf(brow, float(b.h_at(q.x, q.y)))
	var ground: float = b.h_at(p.x, p.y)
	if out < 0.0:
		# The brink itself: a kerb of column heads under the coarse grass.
		return maxf(ground + 0.04, brow - 0.1 - 0.4 * rng.randf())
	# Bays and buttresses: whole blocks stand further out or further back.
	var bay: float = b.noise.get_noise_2d(c.x * 2.4 + 31.0, c.y * 2.4) * 2.6
	# The first rank stays up: behind it is only bare slope.
	var t := clampf((out - 1.1 + bay * smoothstep(1.1, 2.4, out)) / (FOOT - 1.1), 0.0, 1.0)
	var left := 1.0 - smoothstep(0.0, 0.92, t)
	left = lerpf(left, snappedf(left, 0.2), 0.75)
	if float(block[1]) < 0.22:
		left *= 0.72  # a stack that has slipped
	if t > 0.7 and rng.randf() < 0.45:
		return -1000.0
	var top := brow * left - rng.randf_range(0.05, 0.4)
	if rng.randf() < 0.1:
		top -= rng.randf_range(0.5, 1.8)
	return maxf(top, rng.randf_range(-0.2, 0.9))


## The way the ground falls to the sea here, as a plan direction.
func _seaward(p: Vector2) -> Vector2:
	var dx: float = b.lerp_field(b.sd_sea, p.x - 1, p.y) - b.lerp_field(b.sd_sea, p.x + 1, p.y)
	var dy: float = b.lerp_field(b.sd_sea, p.x, p.y - 1) - b.lerp_field(b.sd_sea, p.x, p.y + 1)
	return Vector2(dx, dy).normalized()
