extends "res://tools/world/levels/abbey_ponds_kit.gd"
## The drowned row: the nuns' cells standing in the west pond, each sunk in its own way
## (World & Levels tool, not shipped). Laid out in layouts/abbey_ponds.py.
##
## References: single-room stone cells under thatch between coped gables, as round Irish
## friaries; villages that show again in a low reservoir (ridges, a gable, a chimney).
## General form only. Original work.

const CELL := Vector2(2.35, 1.7)  # half along the ridge, half across
const HEAD := 1.95  # the wall's head
const RIDGE := 3.9


func row(holder: Node, place: Dictionary) -> void:
	for c: Dictionary in place["cells"]:
		var tilt := Basis(Vector3.BACK, c["heave"]) * Basis(Vector3.RIGHT, c["roll"])
		float_at(c["pos"][0], c["pos"][1], c["yaw"], c["sink"], tilt)
		call("_cell_" + String(c["kind"]), float(c["sink"]))
		close(holder, "Cell_" + String(c["id"]))
	_stack(holder, place["chimney"])
	_garden_wall(holder, place["row_wall"])


func _shell(open_side := false) -> void:
	_cell_wall(frame(Vector3(0, 0, -CELL.y), Vector3.FORWARD), CELL.x * 2.0, [0.0, HEAD, 0.0], true)
	if not open_side:
		_cell_wall(frame(Vector3(0, 0, CELL.y), Vector3.BACK), CELL.x * 2.0, [0.0, HEAD, 0.0], true)
	_end_wall(-1.0)


func _end_wall(s: float) -> void:
	var out := Vector3(s, 0, 0)
	_cell_wall(frame(out * CELL.x, out), CELL.y * 2.0, [0.0, HEAD, RIDGE - HEAD], true)
	coped_gable(s * (CELL.x - 0.2), CELL.y, HEAD, RIDGE)


func _slope(side: float, holes: Array, under := false) -> void:
	old_thatch(
		{
			"half": CELL.x - 0.42,
			"deep": CELL.y,
			"low": HEAD,
			"high": RIDGE,
			"side": side,
			"holes": holes,
			"under": under
		}
	)


func _rafters(side: float, from: int, to: int) -> void:
	for k in range(from, to):
		var x := lerpf(-1.8, 1.8, k / 6.0)
		var low := Vector3(x, HEAD - 0.1, side * (CELL.y + 0.15))
		KIT.beam(st, low, Vector3(x, RIDGE - 0.1, 0), 0.13, vary(SILVERED, 0.2))
	for v: float in [0.3, 0.66]:
		var mid := Vector3(0, lerpf(HEAD, RIDGE, v) - 0.02, side * CELL.y * (1.0 - v))
		var a := lerpf(-1.8, 1.8, from / 6.0)
		var c := lerpf(-1.8, 1.8, (to - 1) / 6.0)
		KIT.beam(st, mid + Vector3(a, 0, 0), mid + Vector3(c, 0, 0), 0.07, vary(SILVERED, 0.2))


## A dark way in with its dressed stones, sunk in a wall's face.
func _black_door(t: Transform3D, half: float, tall: float) -> void:
	box(t, Vector3(0, tall * 0.5, -0.02), Vector3(half * 2.0, tall, 0.1), NIGHT)
	for s in [-1.0, 1.0]:
		for k in range(int(tall / 0.3)):
			var w := 0.34 if k % 2 else 0.2
			var c := Vector3(s * (half + w * 0.5), 0.15 + k * 0.3, 0.02)
			box(t, c, Vector3(w, 0.28, 0.14), vary(DRESSED, 0.12))
	box(t, Vector3(0, tall + 0.13, 0.03), Vector3(half * 2.0 + 0.7, 0.28, 0.18), DRESSED)


func _pale_cross(t: Transform3D, tall: float) -> void:
	_ringed_stone(t, tall, dim(DRESSED, 1.05))


func _cell_whole(_sink: float) -> void:
	## Down to its window sill, still standing: the first of the row, a light in it.
	_shell()
	_end_wall(1.0)
	_rafters(1.0, 1, 5)
	_slope(1.0, [[0.36, 0.52, 0.17]])
	_slope(-1.0, [])
	ridge_roll(CELL.x - 0.42, RIDGE)
	var front := frame(Vector3(-0.85, 0, CELL.y + 0.3), Vector3.BACK)
	opening(front, [-0.34, 0.34, 0.95, 1.62], DRESSED, "violet")
	source("violet_pane", front * Vector3(0, 1.2, 0.5))
	_black_door(frame(Vector3(0.6, 0, CELL.y), Vector3.BACK), 0.42, 1.55)
	# A small light high in the gable, blind now.
	var east := frame(Vector3(CELL.x, 0, 0), Vector3.RIGHT)
	box(east, Vector3(0, 2.5, 0), Vector3(0.3, 0.7, 0.06), NIGHT)
	for s in [-1.0, 1.0]:
		box(east, Vector3(s * 0.24, 2.5, 0.03), Vector3(0.17, 0.84, 0.12), DRESSED)
	box(east, Vector3(0, 3.0, 0.03), Vector3(0.66, 0.2, 0.14), DRESSED)


func _cell_open(sink: float) -> void:
	## Its front and roof fell in. Her bed floats in there over a light under the water.
	_shell(true)
	var tone: Color = WASH["rubble"]
	var core := dim(DRESSED, 0.55)
	# What is left of the front and the near gable: a corner, then a ragged foot.
	var front := frame(Vector3(0, 0, CELL.y), Vector3.BACK)
	var tops := [1.9, 1.75, 1.3, 0.95, 0.75, 0.6, 0.66, 0.85, 0.95]
	_ragged(front, tops, CELL.x * 2.0, tone, core)
	var near := frame(Vector3(CELL.x, 0, 0), Vector3.RIGHT)
	_ragged(near, [0.9, 0.7, 0.95, 1.3, 1.8, 2.3], CELL.y * 2.0, tone, core)
	_slope(-1.0, [[0.8, 0.2, 0.2], [1.0, 0.0, 0.2]], true)
	_slope(1.0, [[0.72, 0.5, 0.5], [0.42, 0.9, 0.3]], true)
	_rafters(1.0, 1, 5)
	KIT.beam(st, Vector3(-2.1, RIDGE, 0), Vector3(1.5, RIDGE - 0.12, 0), 0.17, SILVERED)
	# Two rafters down across the front, their feet in the pond.
	KIT.beam(st, Vector3(0.9, 0.3, 2.9), Vector3(1.1, 2.3, 0.6), 0.13, SILVERED)
	KIT.beam(st, Vector3(1.7, 0.4, 2.5), Vector3(0.5, 1.6, 0.9), 0.12, SILVERED)
	_bed(Transform3D(Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, 0.1), Vector3(0.25, sink, 0)))
	# Her cross on the far wall, and a shelf with her cup and book.
	var wall := frame(Vector3(0.1, 0, -CELL.y + 0.5), Vector3.BACK)
	box(wall, Vector3(0, 1.62, 0.04), Vector3(0.1, 0.7, 0.07), dim(OAK, 0.6))
	box(wall, Vector3(0, 1.75, 0.04), Vector3(0.42, 0.1, 0.07), dim(OAK, 0.6))
	source("violet_pane", Vector3(1.0, sink + 0.4, 1.0))


## A wall broken down to the heights given, left to right, its core showing on top.
func _ragged(t: Transform3D, tops: Array, long: float, tone: Color, core: Color) -> void:
	var n := tops.size() - 1
	for k in range(n):
		var x0 := lerpf(-long * 0.5, long * 0.5, float(k) / n)
		var x1 := lerpf(-long * 0.5, long * 0.5, float(k + 1) / n)
		KIT.column(st, t, x0, x1, -0.5, 0.0, -0.6, tops[k], tops[k + 1], tone, core)
		for z: float in [-0.36, -0.13]:
			var at := Vector3((x0 + x1) * 0.5, (tops[k] + tops[k + 1]) * 0.5 + 0.03, z)
			var lean := Basis(Vector3.BACK, atan2(tops[k + 1] - tops[k], x1 - x0) * 0.8)
			var size := Vector3((x1 - x0) * 0.9, rng.randf_range(0.14, 0.26), 0.28)
			_sett(t * Transform3D(lean, at), size, vary(dim(DRESSED, 0.75), 0.2))
	for k in range(7):  # what fell out of it
		var x := rng.randf_range(-long * 0.4, long * 0.4)
		var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.3), rng.randf() * TAU, 0.2))
		var at := Vector3(x, 0.66 + rng.randf() * 0.12, rng.randf_range(0.3, 1.0))
		_sett(t * Transform3D(turn, at), Vector3(0.5, 0.26, 0.34), vary(dim(DRESSED, 0.7), 0.2))


## A box bed afloat: posts, a straw tick and the sheet still turned down.
func _bed(t: Transform3D) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.5, 0.5]:
			var tall := 0.95 if x < 0.0 else 0.6
			box(t, Vector3(x, tall * 0.5 - 0.2, z), Vector3(0.11, tall, 0.11), SILVERED)
		box(t, Vector3(x, 0.3, 0), Vector3(0.06, 0.5 if x < 0.0 else 0.3, 0.95), dim(SILVERED, 0.8))
	for z: float in [-0.5, 0.5]:
		box(t, Vector3(0, 0.12, z), Vector3(2.0, 0.18, 0.07), SILVERED)
	box(t, Vector3(0, 0.22, 0), Vector3(1.9, 0.2, 0.9), Color(0.5, 0.47, 0.42, 0.0))
	box(t, Vector3(-0.72, 0.38, 0), Vector3(0.4, 0.14, 0.66), Color(0.62, 0.59, 0.55, 0.0))
	box(t, Vector3(0.3, 0.335, 0), Vector3(1.25, 0.05, 1.0), Color(0.27, 0.22, 0.34, 0.0))
	box(t, Vector3(0.35, 0.16, 0.53), Vector3(1.0, 0.36, 0.05), Color(0.23, 0.19, 0.3, 0.0))


func _cell_bow(_sink: float) -> void:
	## Went down by the far end: its gable stands up out of the pond like a ship's bow.
	_shell()
	_end_wall(1.0)
	_rafters(1.0, 2, 6)
	_slope(1.0, [[0.62, 0.6, 0.16]])
	_slope(-1.0, [])
	ridge_roll(CELL.x - 0.42, RIDGE)
	_pale_cross(
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(CELL.x - 0.2, RIDGE + 0.6, 0)), 1.15
	)
	var east := frame(Vector3(CELL.x, 0, 0), Vector3.RIGHT)
	_black_door(east * Transform3D(Basis(), Vector3(0, 0.1, 0)), 0.45, 1.7)
	box(east, Vector3(0, 2.75, 0), Vector3(0.34, 0.34, 0.06), NIGHT)
	for q: Array in [[0.26, 0.0, 0.16, 0.66], [-0.26, 0.0, 0.16, 0.66], [0, 0.25, 0.4, 0.16]]:
		box(east, Vector3(q[0], 2.75 + q[1], 0.03), Vector3(q[2], q[3], 0.12), DRESSED)


func _cell_ridge(_sink: float) -> void:
	## Only the top of its roof is left, a hole stove in it.
	_end_wall(1.0)
	_end_wall(-1.0)
	_rafters(1.0, 2, 6)
	_slope(1.0, [[0.64, 0.14, 0.14]])
	_slope(-1.0, [])
	ridge_roll(CELL.x - 0.42, RIDGE, [[0.66, 0.1]])


func _stack(holder: Node, at: Array) -> void:
	## The warming stack at the row's end, and the heron that took it over.
	float_at(at[0], at[1], 24.0, 0.0, Basis(Vector3.BACK, 0.09) * Basis(Vector3.RIGHT, 0.06))
	var tone: Color = WASH["rubble"]
	box(Transform3D(), Vector3(0, 0.3, 0), Vector3(1.5, 1.6, 1.2), tone)
	box(Transform3D(), Vector3(0, 1.16, 0), Vector3(1.62, 0.14, 1.32), dim(DRESSED, 0.85))
	box(Transform3D(), Vector3(0, 2.0, 0), Vector3(1.0, 1.7, 0.85), tone)
	box(Transform3D(), Vector3(0, 2.75, 0), Vector3(1.24, 0.2, 1.08), dim(DRESSED, 0.9))
	box(Transform3D(), Vector3(0, 2.92, 0), Vector3(1.08, 0.16, 0.92), dim(DRESSED, 0.75))
	# A cartload of sticks, wider than the stack, hollow in the middle.
	for k in range(90):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.45, 0.82)
		var h := 3.02 + 0.34 * rng.randf() + 0.12 * r
		var c := Vector3(cos(a) * r, h, sin(a) * r)
		var along := Vector3(-sin(a), rng.randfn(0, 0.2), cos(a)).rotated(
			Vector3.UP, rng.randfn(0, 0.45)
		)
		var reach := rng.randf_range(0.3, 0.55)
		KIT.beam(st, c - along * reach, c + along * reach, 0.045, vary(SILVERED, 0.35))
	KIT.prism(st, Transform3D(), Vector3(0, 3.0, 0), 0.6, 0.6, 0.2, 9, dim(OAK, 0.6), dim(OAK, 0.5))
	for q: Array in [[0.05, 0.1], [-0.12, -0.05], [0.14, -0.12]]:
		var egg := Vector3(q[0], 3.18, q[1])
		KIT.prism(st, Transform3D(), egg, 0.09, 0.03, 0.12, 7, LINEN, LINEN)
	# Whitewash down the side she sees.
	for x: float in [-0.25, 0.12, 0.3]:
		var run := rng.randf_range(0.4, 0.9)
		box(Transform3D(), Vector3(x, 2.6 - run * 0.5, 0.435), Vector3(0.07, run, 0.02), LINEN)
	close(holder, "Chimney")


func _garden_wall(holder: Node, runs: Array) -> void:
	## Heads of the wall that joined the cells, just out of the water.
	float_at(runs[0][0], runs[0][1], 0.0)
	var home := xf
	for q: Array in runs:
		var a := Vector3(q[0] - runs[0][0], 0, runs[0][1] - q[1])
		var c := Vector3(q[2] - runs[0][0], 0, runs[0][1] - q[3])
		var n := int(a.distance_to(c) / 0.52)
		for k in range(n):
			var p := a.lerp(c, (k + 0.5) / n)
			p.y = 0.16 - 0.34 * absf(2.0 * k / n - 0.9) + rng.randfn(0, 0.05)
			var turn := Basis(Vector3.UP, atan2(-(c - a).z, (c - a).x) + rng.randfn(0, 0.06))
			var size := Vector3(0.5, 0.42, rng.randf_range(0.46, 0.6))
			_sett(Transform3D(turn, p), size, vary(dim(DRESSED, 0.78), 0.18))
	xf = home
	close(holder, "RowWall", false)
