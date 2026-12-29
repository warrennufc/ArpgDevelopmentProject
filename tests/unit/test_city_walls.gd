extends "res://tests/test_case.gd"
## The capital's walls (tools/world/levels/city_walls.gd): one unbroken run of masonry, no
## higher than the camera rule allows, with whole battlements only where all of it may stand.

const CLOTH := preload("res://tools/world/levels/city_cloth.gd")
const WALLS := preload("res://tools/world/levels/city_walls.gd")
const HEIGHT := 8.0
const THICK := 2.4


## Stands in for the city dresser: flat ground, and a camera rule that lets the wall stand
## whole up to `free_to` along x and ever lower past it.
class Dresser:
	extends RefCounted
	const STONE := Color(0.4, 0.4, 0.4, 1.0)
	const STONE_DARK := Color(0.3, 0.3, 0.3, 1.0)
	const CHAR := Color(0.1, 0.1, 0.1, 0.0)
	const OPENING := Color(0.0, 0.0, 0.0, 0.0)
	var town := Rect2(0, 0, 100, 100)
	var free_to := 1000.0
	var stones := SurfaceTool.new()

	func _init() -> void:
		stones.begin(Mesh.PRIMITIVE_TRIANGLES)

	func ground(_x: float, _y: float) -> float:
		return 0.0

	func cap_at(x: float, _y: float) -> float:
		return 20.0 if x < free_to else maxf(20.0 - (x - free_to) * 1.5, 3.0)

	func st_at(_kind: String, _p: Vector2) -> SurfaceTool:
		return stones


func _faces(dresser: Dresser) -> Array:
	var arrays := dresser.stones.commit_to_arrays()
	return [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR]]


func _built(points: Array, free_to: float, broken: Array) -> Array:
	var dresser := Dresser.new()
	dresser.free_to = free_to
	WALLS.new(dresser).wall("test", points, HEIGHT, THICK, broken)
	return _faces(dresser)


func test_no_joint_shows_between_lengths_of_a_whole_wall() -> void:
	## Lengths standing side by side had end faces of their own, and where the wall bends
	## they stood open as black slots from top to bottom.
	var faces := _built([[10, 0], [30, -1], [50, 0], [70, 4]], 1000.0, [false, false])
	var v: PackedVector3Array = faces[0]
	var n: PackedVector3Array = faces[1]
	var c: PackedColorArray = faces[2]
	var across := 0
	for i in range(0, v.size(), 3):
		var x := (v[i].x + v[i + 1].x + v[i + 2].x) / 3.0
		var foot := minf(v[i].y, minf(v[i + 1].y, v[i + 2].y))
		if c[i].a > 0.9 and absf(n[i].x) > 0.9 and foot < HEIGHT - 1.0 and x > 10.5 and x < 69.5:
			across += 1
	assert_eq(across, 0, "coursed faces across the wall, away from its ends")


func test_the_wall_keeps_to_the_camera_rule() -> void:
	var faces := _built([[0, 0], [60, 0]], 25.0, [false, false])
	var v: PackedVector3Array = faces[0]
	var highest := 0.0
	var over := 0.0
	for p in v:
		highest = maxf(highest, p.y)
		var may := maxf(20.0 - (p.x - 25.0) * 1.5, 3.0) if p.x > 25.0 else 20.0
		if may < HEIGHT:
			over = maxf(over, p.y - may)
	assert_true(highest > HEIGHT + 1.0, "battlements where it stands whole, %.1f m" % highest)
	assert_true(over < 0.45, "a loose core stone at most over the rule, got %.2f m" % over)


func test_a_broken_end_goes_down_like_a_stair() -> void:
	var faces := _built([[0, 0], [40, 0]], 1000.0, [false, true])
	var v: PackedVector3Array = faces[0]
	var c: PackedColorArray = faces[2]
	var tops := PackedFloat32Array()
	tops.resize(20)
	for i in range(v.size()):
		if c[i].a > 0.9:
			var k := clampi(int((40.0 - v[i].x) / 0.8), 0, 19)
			tops[k] = maxf(tops[k], v[i].y)
	assert_true(tops[0] < 2.0, "nearly down at the breach, %.1f m" % tops[0])
	assert_true(tops[19] > HEIGHT - 0.1, "whole again further on, %.1f m" % tops[19])
	for k in range(19):
		var step := tops[k + 1] - tops[k]
		assert_true(step < 1.8, "no leap of %.1f m, %d stones from the breach" % [step, k])


func test_a_tower_is_closed_and_stands_on_its_own_ground() -> void:
	var dresser := Dresser.new()
	WALLS.new(dresser).tower(Vector2(50, 50), 11.0)
	var v: PackedVector3Array = _faces(dresser)[0]
	var box := AABB(v[0], Vector3.ZERO)
	for p in v:
		box = box.expand(p)
	assert_true(box.size.x < 7.6 and box.size.z < 7.6, "as wide as its foot, %s" % box.size)
	assert_true(box.position.y < -1.0 and box.end.y > 12.0, "foot to merlons, %s" % box)


func test_an_awning_hangs_from_its_batten_and_its_pole() -> void:
	## It was two flat cards. Cloth sags between what holds it and never rises over it.
	var back := [Vector3(-1.3, 2.85, 0.0), Vector3(1.3, 2.85, 0.0)]
	var front := [Vector3(-1.3, 2.45, 1.1), Vector3(1.3, 2.45, 1.1)]
	var torn := 0
	for looks in range(12):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		CLOTH.awning(st, Transform3D.IDENTITY, back, front, Color(0.5, 0.15, 0.1, 0.0), looks)
		var v: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
		var low := INF
		var high := -INF
		for p in v:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		assert_true(high < 2.95, "nothing over the batten, %.2f m" % high)
		assert_true(low > 1.2 and low < 2.3, "a valance, or a corner torn loose: %.2f m" % low)
		torn += 1 if low < 1.85 else 0
	assert_true(torn > 0 and torn < 12, "some are torn, %d of 12" % torn)
