extends "res://tools/world/levels/lair_rock.gd"
## Ballywrack's cliff (World & Levels tool, not shipped): the same basalt columns
## as the strand below and the lair along the shore, standing wherever the
## headland breaks off in view of the camera. The face goes down in broken
## tiers, a few columns to a block: some have slipped, some lean out, and
## the lowest stand in the surf. Original work.

## How far out from the headland's edge the lowest columns stand, metres.
const FOOT := 6.5
const DOWN_SCREEN := Vector2(0.7071, -0.7071)

## Column tops that hold enough soil for grass, in the upper part of the face: [plan point,
## height, how far off it the top still reaches]. The dresser plants them.
var ledges := []
## Where a knot of columns has snapped off.
var breaks: Array[Vector2] = []


func build(builder: Object, holder: Node) -> void:
	b = builder
	rng.seed = int(b.z["seed"]) + 40
	var m := ShaderMaterial.new()
	m.shader = COLUMN_SHADER
	m.set_shader_parameter("moss_share", 0.62)
	m.set_shader_parameter("cap_value", 0.84)
	m.set_shader_parameter("hoar_share", 0.16)
	b.save_res(m, "basalt_column_material")
	var field: Object = FIELD.new(SHELF_PITCH, UNEVEN)
	for column: Array in _columns(field):
		var p: Vector2 = column[0]
		var stack := _skerry(p)
		if stack > -900.0:
			_stand(field, p, column[1], stack, _block(p, 2.2))
			continue
		var out: float = -float(b.lerp_field(b.sd_sea, p.x, p.y))
		var steep := _is_sheer(field, column[1], p)
		if out > FOOT or out < -3.2 or (out < -1.4 and not steep):
			continue  # further in, a steep bank is turf, and people walk there
		if float(b.lerp_field(b.sd_walk, p.x, p.y)) < 0.4:
			continue
		var away := _seaward(p)
		if away.dot(DOWN_SCREEN) < 0.1 and not steep:
			continue
		var top := _tier(p, out, away)
		if top < -900.0 and steep:
			top = _highest(p)  # never a gap with the bare slope behind it
		if top > -900.0:
			if out < 1.6:
				top = maxf(top, _turf_under(field.outline(column[1]), p) + 0.03)
			top = _stand(field, p, column[1], top, _block(p, 3.0))
			var soil: float = b.noise.get_noise_2d(p.x * 4.0 + 90.0, p.y * 4.0) + 0.08 * (3.0 - out)
			if out > 0.3 and top > 3.0 and soil > 0.0:
				ledges.append([p, top, _reach(field.outline(column[1]))])
	var slivers: int = field.fill_slivers(field.standing.keys())
	_raise(field, holder, _merged(m))
	_lodged(holder, m)
	print("ballywrack basalt: %d columns, %d slivers filled" % [field.count, slivers])


## True where the ground breaks away anywhere under the column, so that leaving it out would
## show the smooth slope behind the rock.
func _is_sheer(field: Object, cell: Vector2i, p: Vector2) -> bool:
	if _drop(p) > 0.45:
		return true
	var high := float(b.h_at(p.x, p.y))
	var low := high
	for q: Vector2 in field.outline(cell):
		var h := float(b.h_at(p.x + q.x * 1.1, p.y - q.y * 1.1))
		high = maxf(high, h)
		low = minf(low, h)
	return high - low > 0.45


## The highest the turf is drawn anywhere under a column's outline. The drawn ground is two
## flat triangles a metre: where it breaks away, a corner of it comes up through a column
## that only clears the ground at its own corners, and shows its sheer side as a black slot.
func _turf_under(ring: PackedVector2Array, p: Vector2) -> float:
	var high := -INF
	var box := Rect2(p, Vector2.ZERO)
	for k in range(ring.size()):
		var q := ring[k] * 1.04
		box = box.expand(p + Vector2(q.x, -q.y))
		for share: float in [0.0, 0.25, 0.5, 0.75]:
			var on := q.lerp(ring[(k + 1) % ring.size()] * 1.04, share)
			high = maxf(high, _drawn(p + Vector2(on.x, -on.y)))
	for x in range(ceili(box.position.x), floori(box.end.x) + 1):
		for y in range(ceili(box.position.y), floori(box.end.y) + 1):
			var off := Vector2(x, y) - p
			if Geometry2D.is_point_in_polygon(Vector2(off.x, -off.y), ring):
				high = maxf(high, float(b.h_at(x, y)))
	return high


## How high the ground is drawn at a plan point.
func _drawn(p: Vector2) -> float:
	var at := p.floor()
	var f := p - at
	var near: float = b.h_at(at.x, at.y)
	var far: float = b.h_at(at.x + 1.0, at.y + 1.0)
	if f.x > f.y:
		var right: float = b.h_at(at.x + 1.0, at.y)
		return near + (right - near) * f.x + (far - right) * f.y
	var left: float = b.h_at(at.x, at.y + 1.0)
	return near + (left - near) * f.y + (far - left) * f.x


## How far a column's outline keeps off its own middle at the nearest.
func _reach(ring: PackedVector2Array) -> float:
	var near := INF
	for k in range(ring.size()):
		var side := Geometry2D.get_closest_point_to_segment(
			Vector2.ZERO, ring[k], ring[(k + 1) % ring.size()]
		)
		near = minf(near, side.length())
	return near


## Lengths of the columns that came down and lodged on the breaks below them.
func _lodged(holder: Node, m: Material) -> void:
	var field: Object = FIELD.new(0.74)
	var drums: Array[Mesh] = []
	var lists := [[], [], [], []]
	for column: Array in field.columns(Vector2(3, 3), Vector2(6, 6)):
		if drums.size() < lists.size():
			var st: SurfaceTool = field.drum(column[1], 0.55 + 0.22 * drums.size())
			st.set_material(m)
			drums.append(b.save_res(st.commit(), "mesh_basalt_drum_%d" % drums.size()))
	for k in range(breaks.size()):
		var at := breaks[k]
		var turn := Vector3(
			PI * 0.5 + rng.randf_range(-0.1, 0.1), rng.randf() * TAU, rng.randf_range(-0.1, 0.1)
		)
		var size := rng.randf_range(0.6, 1.05)
		var lie := Basis.from_euler(turn).scaled(Vector3.ONE * size)
		var top := maxf(top_at(at.x, at.y), 0.2)
		lists[k % 4].append(Transform3D(lie, w3(at.x, at.y, top + 0.2 * size)))
	for i in range(drums.size()):
		b.call("_scatter", holder, "BasaltDrums_%d" % i, drums[i], lists[i], true)
	print("ballywrack: %d drums lodged on the cliff" % breaks.size())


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
		return maxf(ground + 0.04, brow - 0.06 - 0.2 * rng.randf())
	# Bays and buttresses: whole blocks stand further out or further back.
	var bay: float = b.noise.get_noise_2d(c.x * 2.4 + 31.0, c.y * 2.4) * 2.6
	# The first rank stays up: behind it is only bare slope.
	var t := clampf((out - 1.1 + bay * smoothstep(1.1, 2.4, out)) / (FOOT - 1.1), 0.0, 1.0)
	var left := 1.0 - smoothstep(0.0, 0.92, t)
	left = lerpf(left, snappedf(left, 0.2), 0.75)
	if float(block[1]) < 0.22:
		left *= lerpf(1.0, 0.72, smoothstep(0.9, 2.2, out))  # a stack that has slipped
	if t > 0.7 and rng.randf() < 0.45:
		return -1000.0
	# A few columns break off together, along one joint. Each at a height of its own, they
	# stood like the stakes of a fence.
	var knot := _block(p, 2.1)
	var fallen := 0.95 * pow(float(knot[1]), 2.0)
	if float(knot[2]) < 0.16:
		fallen += 0.7 + 7.0 * float(knot[2])
	# The rank against the brink keeps its height, or a black slot opens behind it.
	if fallen > 0.8 and out > 2.2 and rng.randf() < 0.55:
		breaks.append(p)
	var top := brow * left - 0.05 - fallen * smoothstep(1.4, 3.0, out) - rng.randf() * 0.1
	return maxf(top, rng.randf_range(-0.2, 0.9))


## The way the ground falls to the sea here, as a plan direction.
func _seaward(p: Vector2) -> Vector2:
	var dx: float = b.lerp_field(b.sd_sea, p.x - 1, p.y) - b.lerp_field(b.sd_sea, p.x + 1, p.y)
	var dy: float = b.lerp_field(b.sd_sea, p.x, p.y - 1) - b.lerp_field(b.sd_sea, p.x, p.y + 1)
	return Vector2(dx, dy).normalized()
