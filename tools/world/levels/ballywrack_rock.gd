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
	b.save_res(m, "basalt_column_material")
	var column := _column("mesh_column_tall", HEX_PITCH, TALL, m)
	var face := []
	for p in _cells(HEX_PITCH):
		var out: float = -float(b.lerp_field(b.sd_sea, p.x, p.y))
		if out < -1.4 or out > FOOT:
			continue
		var away := _seaward(p)
		if away.dot(DOWN_SCREEN) < 0.1:
			continue
		var at := _tier(p, out, away)
		if at != Transform3D():
			face.append(at)
	b.call("_scatter", holder, "CliffColumns", column, face, true)
	print("ballywrack basalt: %d columns" % face.size())


func _tier(p: Vector2, out: float, away: Vector2) -> Transform3D:
	var block := _block(p, 3.0)
	var c: Vector2 = block[0]
	var brow := 0.0
	for back: float in [1.6, 2.6, 3.6]:
		var q := p - away * (maxf(out, 0.0) + back)
		brow = maxf(brow, float(b.h_at(q.x, q.y)))
	var ground: float = b.h_at(p.x, p.y)
	if out < 0.0:
		# The brink itself: a kerb of column heads under the coarse grass.
		return _at(p, maxf(ground + 0.04, brow - 0.1 - 0.4 * rng.randf()), 0.02)
	# Bays and buttresses: whole blocks stand further out or further back.
	var bay: float = b.noise.get_noise_2d(c.x * 2.4 + 31.0, c.y * 2.4) * 2.6
	# The first rank stays up: behind it is only bare slope.
	var t := clampf((out - 1.1 + bay * smoothstep(1.1, 2.4, out)) / (FOOT - 1.1), 0.0, 1.0)
	var left := 1.0 - smoothstep(0.0, 0.92, t)
	left = lerpf(left, snappedf(left, 0.2), 0.75)
	if float(block[1]) < 0.22:
		left *= 0.72  # a stack that has slipped
	if t > 0.7 and rng.randf() < 0.45:
		return Transform3D()
	var top := brow * left - rng.randf_range(0.05, 0.4)
	if rng.randf() < 0.1:
		top -= rng.randf_range(0.5, 1.8)
	top = maxf(top, rng.randf_range(-0.2, 0.9))
	# A block leans as one piece, so its columns fan and never read as a fence.
	var lean := (float(block[2]) - 0.35) * 0.13
	var tip := Basis(Vector3(away.x, 0.0, -away.y).cross(Vector3.UP).normalized(), -lean)
	var at := _at(p, top, 0.012, rng.randf_range(0.97, 1.03))
	return Transform3D(tip * at.basis, at.origin)


## The way the ground falls to the sea here, as a plan direction.
func _seaward(p: Vector2) -> Vector2:
	var dx: float = b.lerp_field(b.sd_sea, p.x - 1, p.y) - b.lerp_field(b.sd_sea, p.x + 1, p.y)
	var dy: float = b.lerp_field(b.sd_sea, p.x, p.y - 1) - b.lerp_field(b.sd_sea, p.x, p.y + 1)
	return Vector2(dx, dy).normalized()
