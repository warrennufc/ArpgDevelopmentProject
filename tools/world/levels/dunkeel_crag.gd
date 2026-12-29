extends "res://tools/world/levels/dunkeel_piece.gd"
## The living rock of Dunkeel's crack (World & Levels tool, not shipped; called by
## dunkeel_rock.gd): granite as it stands in a cliff. Long joints cut a face into
## ribs, each rib is broken along its own dipping beds, and every block between two
## joints is modelled, stands in or out by itself and carries its own snow on the
## ledge it leaves.
##
## A face is laid in (u, h): u metres along the ledge, h metres up. `out_at(u, h)`
## says how far the face stands out there (v), `place(u, v, h)` where that is.
##
## References: the concept view in docs/art/inspiration/2026-12-26-act2-dunkeel,
## the jointed granite of the Mournes, the Luganure mine cliffs in snow. Original work.

const GREY := Color(0.27, 0.262, 0.275)
const DARK_GREY := Color(0.165, 0.163, 0.18)
const WARM_GREY := Color(0.3, 0.255, 0.235)
## Width of a rib between two long joints, metres.
const RIB := Vector2(2.2, 5.6)
## How far a block's top and sides run back into the rock.
const BACK := 2.3
## Render layer of the rock.
const ROCK_LAYER := 2
## The narrowest ledge that holds a drift, metres.
const LEDGE := 0.2

var _drift := FastNoiseLite.new()


func _init(dresser: Object) -> void:
	super(dresser)
	_drift.seed = 71
	_drift.frequency = 0.35


## A stretch of rock from u0 to u1 and `low` to `high`, one mesh per `reach` metres.
## `open` is a doorway (u, h, wide, tall) that stays clear. Returns the lips that ice
## could hang from: [left, right, metres of free fall].
func face(
	holder: Node,
	id: String,
	span: Vector2,
	tall: Vector2,
	reach: float,
	out_at: Callable,
	place: Callable,
	open := Rect2()
) -> Array:
	rng.seed = hash("crag_" + id)
	var lips := []
	var joint := [span.x, 0.0]
	for part in range(ceili((span.y - span.x) / reach)):
		var until := minf(span.x + reach * (part + 1), span.y)
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# The last stretch ends on the span's end, the others wherever a joint falls.
		while joint[0] < until - (0.01 if until == span.y else 1.0):
			var next := [
				minf(float(joint[0]) + rng.randf_range(RIB.x, RIB.y), span.y),
				rng.randf_range(-0.3, 0.3)
			]
			_rib(joint, next, tall, out_at, place, open, lips)
			joint = next
		_commit(holder, "%s_%02d" % [id, part])
	return lips


func _commit(holder: Node, id: String) -> void:
	var mesh := st.commit()
	mesh.surface_set_material(0, d.call("crag_mat"))
	b.save_res(mesh, "mesh_%s" % id.to_lower())
	var node: Node3D = b.call("_prop_body", holder, id, mesh, Transform3D.IDENTITY)
	# The low sun shades it, the lamps' shadow passes leave it out (dunkeel_light.gd):
	# nothing it would hide from a lamp is ever seen.
	(node.get_node("Mesh") as MeshInstance3D).layers = ROCK_LAYER


## One rib: its beds dip their own way, so no line runs level along the cliff.
func _rib(
	left: Array,
	right: Array,
	tall: Vector2,
	out_at: Callable,
	place: Callable,
	open: Rect2,
	lips: Array
) -> void:
	var mid := (float(left[0]) + float(right[0])) * 0.5
	var dip := rng.randf_range(-0.16, 0.42)
	# A rib stands out or back as a whole, so the face is buttresses and clefts.
	var stand := rng.randf_range(-0.75, 0.3)
	var h := tall.x - rng.randf() * 0.8
	while h < tall.y:
		var bed := rng.randf_range(0.42, 1.05) if rng.randf() < 0.7 else rng.randf_range(1.1, 2.1)
		var wide := float(right[0]) - float(left[0])
		var n := clampi(roundi(wide / (bed * rng.randf_range(1.3, 2.6))), 1, 4)
		var cuts := [left]
		for k in range(1, n):
			var u := lerpf(left[0], right[0], (k + rng.randf_range(-0.32, 0.32)) / n)
			cuts.append([u, rng.randf_range(-0.55, 0.55)])
		cuts.append(right)
		for k in range(n):
			var ring := []
			for q in [[k, h], [k + 1, h], [k + 1, h + bed], [k, h + bed]]:
				var cut: Array = cuts[q[0]]
				# The long joints run on from bed to bed; a short one is its bed's own.
				var rise: float = float(q[1]) - (tall.x if q[0] in [0, n] else h + bed * 0.5)
				var u: float = (
					float(cut[0]) + float(cut[1]) * rise * (0.3 if q[0] in [0, n] else 1.0)
				)
				if q[0] in [0, n]:
					# Both ribs step alike where they meet, so no joint is a ruled line.
					u += 1.3 * _drift.get_noise_2d(float(cut[0]) * 9.0, float(q[1]) * 1.7)
				var up: float = float(q[1]) + dip * (u - mid)
				ring.append(Vector2(u, clampf(up, tall.x - 0.5, tall.y)))
			_block(ring, tall.y, stand, out_at, place, open, lips)
		h += bed


func _block(
	ring: Array,
	limit: float,
	stand: float,
	out_at: Callable,
	place: Callable,
	open: Rect2,
	lips: Array
) -> void:
	var c: Vector2 = (ring[0] + ring[1] + ring[2] + ring[3]) * 0.25
	if (ring[3] as Vector2).y - (ring[0] as Vector2).y < 0.1:
		return
	var box_2d := Rect2(ring[0], Vector2.ZERO).expand(ring[1]).expand(ring[2]).expand(ring[3])
	if open.has_area() and open.intersects(box_2d):
		if open.has_point(c):
			return
		# Beside or over the doorway: cut back to its edge.
		for k in range(4):
			var p: Vector2 = ring[k]
			if c.x > open.end.x:
				p.x = maxf(p.x, open.end.x)
			elif c.x < open.position.x:
				p.x = minf(p.x, open.position.x)
			else:
				p.y = maxf(p.y, open.end.y)
			ring[k] = p
	var v0: float = out_at.call(c.x, c.y) + rng.randf_range(-0.3, 0.12)
	v0 += minf(stand, 0.0) if open.has_area() else stand  # the cliff never leans over the lane
	if rng.randf() < 0.1:
		v0 -= rng.randf_range(0.3, 0.8)  # a block has fallen away
	var lean := Vector2(rng.randf_range(-0.42, 0.42), rng.randf_range(-0.34, 0.04))
	var out := func(p: Vector2) -> float: return v0 + lean.x * (p.x - c.x) + lean.y * (p.y - c.y)
	var tone := GREY.lerp(DARK_GREY, rng.randf())
	tone = tone.lerp(WARM_GREY, rng.randf() * rng.randf())
	tone.a = 0.0
	# The arris is worn back; the face is broken once round a high point.
	var rim := []
	var front := []
	var back := []
	var sill := minf(0.5, box_2d.size.y * 0.35)
	for p: Vector2 in ring:
		var to := (c - p).normalized()
		var worn := rng.randf_range(0.05, 0.13)
		rim.append(place.call(p.x, float(out.call(p)) - rng.randf_range(0.05, 0.14), p.y))
		var q := p + to * minf(worn + 0.04, sill)
		front.append(place.call(q.x, float(out.call(q)), q.y))
		# Under a brow the top course stops short, or it comes up through the snow.
		var deep := BACK if p.y < limit - 1.0 else 0.9
		back.append(place.call(p.x, float(out.call(p)) - deep, p.y - 0.3))
	var hub := c.lerp(ring[rng.randi() % 4], rng.randf_range(0.05, 0.62))
	var peak: Vector3 = place.call(hub.x, float(out.call(hub)) + rng.randf_range(0.0, 0.17), hub.y)
	var middle: Vector3 = place.call(c.x, float(out.call(c)) - 0.8, c.y)
	for k in range(4):
		var j := (k + 1) % 4
		facet([front[k], front[j], peak], middle, tone * rng.randf_range(0.93, 1.07))
		facet([rim[k], rim[j], front[j]], middle, _shade(tone, 0.86))
		facet([rim[k], front[j], front[k]], middle, _shade(tone, 0.86))
		var side := _shade(tone, 0.95 if k == 2 else 0.45)
		facet([rim[k], rim[j], back[j]], middle, side)
		facet([rim[k], back[j], back[k]], middle, side)
	_drift_on(ring, out, out_at, place, lips)


static func _shade(col: Color, k: float) -> Color:
	return Color(col.r * k, col.g * k, col.b * k, col.a)


## A flat triangle facing away from `inside`. Colour alpha 0 is rock, 1 snow.
func facet(p: Array, inside: Vector3, col: Color) -> void:
	var n: Vector3 = ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0])
	if n.length_squared() < 1e-9:
		return
	var order := [0, 1, 2]
	if n.dot((p[0] as Vector3) - inside) < 0.0:
		n = -n
		order = [0, 2, 1]
	n = n.normalized()
	for k: int in order:
		st.set_normal(n)
		st.set_color(Color(col.r, col.g, col.b, clampf(col.a, 0.0, 1.0)))
		st.add_vertex(p[k])


## Snow on the ledge a block leaves in front of the rock above it: banked against the
## wall, rounded over the lip, sunk to nothing at both ends.
func _drift_on(ring: Array, out: Callable, out_at: Callable, place: Callable, lips: Array) -> void:
	var a: Vector2 = ring[3]
	var e: Vector2 = ring[2]
	var cols := clampi(int((e.x - a.x) / 0.45) + 3, 4, 9)
	var rows := []
	var widest := 0.0
	for k in range(cols):
		var t := float(k) / (cols - 1)
		var p := a.lerp(e, t)
		var v: float = float(out.call(p)) - 0.06
		var deep := clampf(v - float(out_at.call(p.x, p.y + 0.4)), 0.0, BACK - 0.3)
		widest = maxf(widest, deep)
		var n := _drift.get_noise_2d(p.x * 2.0, p.y * 5.0)
		var end := smoothstep(0.0, 0.2, minf(t, 1.0 - t))
		var thick := (0.07 + 0.17 * minf(deep, 1.0)) * (1.0 + 0.9 * n) * end - 0.05 * (1.0 - end)
		thick *= smoothstep(LEDGE * 0.5, LEDGE * 2.0, deep)
		var lip := v - 0.05 - 0.2 * deep * (0.5 + n)
		var row := []
		for q in [[0.04, -0.03], [0.0, 0.45], [-0.13, 0.95], [-0.45, 1.15], [-1.0, 1.7]]:
			var w: float = (
				lip + (float(q[0]) if float(q[0]) > -0.2 else float(q[0]) * (deep + 0.25))
			)
			row.append(place.call(p.x, w, p.y + thick * float(q[1]) - 0.02))
		rows.append(row)
	if widest < LEDGE:
		return
	if widest > 0.6:
		lips.append([place.call(a.x, out.call(a), a.y), place.call(e.x, out.call(e), e.y)])
	sheet(rows, Color(1, 1, 1, 1))


## A smooth sheet through rows of points that faces up and out.
func sheet(rows: Array, col: Color) -> void:
	var m: int = rows[0].size()
	var normals := []
	for i in range(rows.size()):
		var line := []
		for j in range(m):
			var along: Vector3 = rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
			var over: Vector3 = rows[i][mini(j + 1, m - 1)] - rows[i][maxi(j - 1, 0)]
			var n := along.cross(over).normalized()
			line.append(-n if n.y < 0.0 else n)
		normals.append(line)
	for i in range(rows.size() - 1):
		for j in range(m - 1):
			for tri in [[[i, j], [i + 1, j], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i, j + 1]]]:
				var p: Array = tri.map(func(q: Array) -> Vector3: return rows[q[0]][q[1]])
				var f: Vector3 = ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0])
				if f.length_squared() < 1e-10:
					continue
				var lit_side: Vector3 = normals[tri[0][0]][tri[0][1]]
				for k: int in [0, 1, 2] if f.dot(lit_side) >= 0.0 else [0, 2, 1]:
					st.set_normal(normals[tri[k][0]][tri[k][1]])
					st.set_color(col)
					st.add_vertex(p[k])


## A block that has come off the face: flat sides and knocked-off corners.
func fallen(c: Vector3, r: Vector3) -> void:
	var planes: Array[Plane] = []
	var turn := Basis.from_euler(
		Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
	)
	for n: Vector3 in [
		Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD
	]:
		var bent := n + Vector3(rng.randfn(0, 0.14), rng.randfn(0, 0.14), rng.randfn(0, 0.14))
		planes.append(Plane(bent.normalized(), rng.randf_range(0.62, 0.95)))
	for k in range(7):
		var n := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		planes.append(Plane(n, rng.randf_range(0.8, 1.02)))
	var points := Geometry3D.compute_convex_mesh_points(planes)
	var tone := GREY.lerp(DARK_GREY, rng.randf()).lerp(WARM_GREY, rng.randf() * rng.randf())
	tone.a = 0.0
	for plane in planes:
		var on := []
		for p in points:
			if absf(plane.distance_to(p)) < 0.002:
				on.append(p)
		if on.size() < 3:
			continue
		var mid := Vector3.ZERO
		for p: Vector3 in on:
			mid += p / on.size()
		var x: Vector3 = ((on[0] as Vector3) - mid).normalized()
		var y := plane.normal.cross(x)
		on.sort_custom(
			func(p: Vector3, q: Vector3) -> bool:
				return (
					atan2((p - mid).dot(y), (p - mid).dot(x))
					< atan2((q - mid).dot(y), (q - mid).dot(x))
				)
		)
		var col := tone * rng.randf_range(0.9, 1.1)
		for k in range(on.size()):
			facet(
				[
					c + turn * ((on[k] as Vector3) * r),
					c + turn * ((on[(k + 1) % on.size()] as Vector3) * r),
					c + turn * (mid * r)
				],
				c,
				col
			)
