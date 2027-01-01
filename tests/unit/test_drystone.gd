extends "res://tests/test_case.gd"
## Drystone walls (tools/world/levels/drystone.gd): the stones fill the wall, none lies in
## another, and no joint runs level along it the way brickwork does.

const DRY := preload("res://tools/world/levels/drystone.gd")
const SPLIT := preload("res://tools/world/levels/split_stone.gd")
const LONG := 9.0
const TALL := 1.6


func _wall(from: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = from
	return DRY.lay(LONG, func(_x: float) -> float: return TALL, rng)


## The heights a stone lies between at x, or an empty array beside it.
func _at(s: Array, x: float) -> Array:
	if x <= s[0] or x >= s[1]:
		return []
	var t: float = (x - s[0]) / (s[1] - s[0])
	return [lerpf(s[2], s[3], t), lerpf(s[4], s[5], t)]


func test_the_stones_fill_the_wall_and_never_share_a_place() -> void:
	for from in range(6):
		var laid := _wall(from)
		var held := 0
		var looked := 0
		var doubled := 0
		for i in range(60):
			for j in range(16):
				var x := (i + 0.5) * LONG / 60.0
				var h := (j + 0.5) * TALL / 16.0
				var here := 0
				for s: Array in laid:
					var span := _at(s, x)
					here += 1 if not span.is_empty() and h > span[0] and h < span[1] else 0
				looked += 1
				held += 1 if here > 0 else 0
				doubled += 1 if here > 1 else 0
		assert_true(
			held > looked * 0.9, "wall %d: %d of %d places hold stone" % [from, held, looked]
		)
		assert_true(doubled < looked * 0.03, "wall %d: %d places hold two" % [from, doubled])


func test_no_joint_runs_level_along_the_wall() -> void:
	# In courses the eye runs along one joint for metres. Here a stone soon stands in the way.
	for from in range(6):
		var laid := _wall(from)
		var longest := 0.0
		for band in range(4, 29):
			var h := band * 0.05
			var run := 0.0
			for i in range(180):
				var joint := false
				for s: Array in laid:
					var span := _at(s, (i + 0.5) * LONG / 180.0)
					joint = joint or (not span.is_empty() and absf(span[1] - h) < 0.03)
				run = run + LONG / 180.0 if joint else 0.0
				longest = maxf(longest, run)
		assert_true(longest < 1.5, "wall %d has a level joint %.2f m long" % [from, longest])


func test_a_laid_stone_keeps_to_its_own_place() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for s: Array in _wall(2):
		var mid := DRY.heart(s)
		var top := maxf(s[4], s[5]) + 0.03
		var foot := minf(s[2], s[3]) - 0.03
		for ring: PackedVector3Array in SPLIT.faces(DRY.planes(s, 0.6, rng)):
			for p in ring:
				var at := mid + Vector2(p.x, p.y)
				assert_true(at.x > s[0] - 0.06 and at.x < s[1] + 0.06, "x %.2f of %s" % [at.x, s])
				assert_true(at.y > foot and at.y < top, "height %.2f of %s" % [at.y, s])
				assert_true(absf(p.z) < 0.37, "depth %.2f" % p.z)


func test_a_house_wall_leaves_its_door_and_window_open() -> void:
	# A door with its lintel and a window with its own, as coast_houses.gd asks for them.
	var holes := [
		[2.0, 3.0, -1.0, 1.1], [1.75, 3.25, 1.1, 1.3], [5.0, 5.6, 0.7, 1.15], [4.8, 5.8, 1.15, 1.35]
	]
	for from in range(6):
		var rng := RandomNumberGenerator.new()
		rng.seed = from
		var top := func(_x: float) -> float: return TALL
		var laid := DRY.lay(LONG, top, rng, 0.6, holes, 0.8)
		assert_true(laid.size() > 60, "the wall is laid, got %d stones" % laid.size())
		var inside := 0
		var over := 0
		for s: Array in laid:
			for k in range(1, 20):
				var x := lerpf(s[0], s[1], k / 20.0)
				var span := _at(s, x)
				for h: Array in holes:
					if x > h[0] + 0.05 and x < h[1] - 0.05:
						inside += 1 if span[1] > h[2] + 0.02 and span[0] < h[3] - 0.02 else 0
						over += 1 if span[0] >= h[3] - 0.02 else 0
		assert_eq(inside, 0, "wall %d has stone in a door or window" % from)
		assert_true(over > 0, "wall %d goes on over the lintels" % from)


func test_a_mason_beds_his_stones_flat() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var laid := DRY.lay(LONG, func(_x: float) -> float: return TALL, rng, 0.6, [], 0.8)
	var on_end := 0
	for s: Array in laid:
		var tall: float = (s[4] + s[5] - s[2] - s[3]) * 0.5
		on_end += 1 if tall > (s[1] - s[0]) * 1.5 else 0
	assert_true(on_end < laid.size() * 0.1, "%d of %d stones stand on end" % [on_end, laid.size()])
