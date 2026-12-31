extends "res://tests/test_case.gd"
## Blink over ground that isn't flat (issue #221): the real player at 60 and 120
## ticks a second on slopes, hills, steps, walls and one real zone.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const BLINK := preload("res://data/dodges/mage_blink.tres")
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const COAST := "res://scenes/zones/act1/ballywrack.tscn"
const ZONE := "res://scenes/zones/act2/slieve_morne.tscn"

var stage: CombatStage


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_blink_covers_its_distance_up_and_down_a_slope() -> void:
	for hz in TICK_RATES:
		for degrees: float in [0.0, 3.0, 8.0, 15.0, 30.0, 40.0]:
			for side: float in [1.0, -1.0]:
				var player := await _open(hz, degrees * side)
				var from := player.global_position
				await _blink()
				var gone := player.global_position - from
				var label := "%d Hz, %+.0f degrees" % [hz, degrees * side]
				assert_almost_eq(gone.x, BLINK.distance, 0.02, label + ": full distance")
				assert_almost_eq(gone.z, 0.0, 0.01, label + ": straight")
				var rise := BLINK.distance * tan(deg_to_rad(degrees * side))
				assert_almost_eq(gone.y, rise, 0.03, label + ": on the ground")
				await _check_stands(label)


func test_across_a_slope_and_at_an_angle() -> void:
	for toward: Vector3 in [Vector3(0, 0, 20), Vector3(15, 0, 15), Vector3(-15, 0, 15)]:
		var player := await _open(120, 15.0)
		stage.aim_at(player.global_position + toward)
		var from := player.global_position
		await _blink()
		var gone := player.global_position - from
		var flat := Vector2(gone.x, gone.z)
		var want := Vector2(toward.x, toward.z).normalized() * BLINK.distance
		assert_true(flat.distance_to(want) < 0.05, "%s: went %s" % [toward, flat])
		assert_almost_eq(gone.y, gone.x * tan(deg_to_rad(15.0)), 0.03, "%s" % toward)


func test_over_a_hilltop_and_through_a_dip() -> void:
	for hz in TICK_RATES:
		for height: float in [1.0, -1.0]:
			var player := await _open(hz, 0.0)
			_floor().queue_free()
			# Up 1 m and down again (or the other way round) within the 6 m.
			_add_hills(
				func(x: float) -> float: return height * maxf(0.0, 1.0 - absf(x - 3.0) / 2.0)
			)
			await stage.ticks(4)
			await _blink()
			var label := "%d Hz, %+.0f m" % [hz, height]
			assert_almost_eq(player.global_position, Vector3(6, 0, 0), 0.04, label)
			await _check_stands(label)


func test_ends_on_the_top_of_a_hill() -> void:
	var player := await _open(120, 0.0)
	_floor().queue_free()
	_add_hills(func(x: float) -> float: return clampf((x - 2.0) * 0.5, 0.0, 1.5))
	await stage.ticks(4)
	await _blink()
	assert_almost_eq(player.global_position, Vector3(6, 1.5, 0), 0.04)
	await _check_stands("on top")


func test_a_wall_or_a_cliff_on_a_slope_still_stops_it() -> void:
	for hz in TICK_RATES:
		for degrees: float in [0.0, 15.0, -15.0]:
			for lean: float in [0.0, 30.0]:
				# Upright, and as a cliff too steep to climb.
				var player := await _open(hz, degrees)
				_add_wall(3.0, lean)
				await stage.ticks(2)
				await _blink()
				var label := "%d Hz, %+.0f degrees, cliff leans %.0f" % [hz, degrees, lean]
				var x := player.global_position.x
				assert_true(x > 1.5 and x < 3.0, "%s: stops at %.2f m" % [label, x])
				await _check_stands(label)


func test_past_a_ledge_he_is_on_the_ground_if_a_walk_could_have_led_there() -> void:
	# The ledge is 2.5 to 3 m off, so ground up to 3 m down counts. A deeper one
	# leaves him level with the ledge, to fall as he does on running off it.
	for drop: float in [0.5, 2.0, 8.0]:
		var player := await _open(120, 0.0)
		_floor().queue_free()
		_add_hills(func(x: float) -> float: return 0.0 if x < 3.0 else -drop)
		await stage.ticks(4)
		await stage.tap(&"dodge")
		await stage.ticks(19)
		assert_almost_eq(player.global_position.x, 6.0, 0.02, "%.1f m drop" % drop)
		var y := -drop if drop < 3.0 else 0.0
		# The ledge's rounded edge may lower him a little.
		assert_almost_eq(player.global_position.y, y, 0.12, "%.1f m drop" % drop)


func test_steep_ground_beside_the_way_costs_few_strides() -> void:
	# One tick pays for the whole way, so it may not creep along a ditch's side.
	var player := await _open(120, 0.0)
	_floor().queue_free()
	_add_hills(func(x: float) -> float: return 0.0 if x < 1.0 else -4.0 * fmod(x, 1.0))
	await stage.ticks(4)
	var path := GroundTravel.path(player, Vector3.RIGHT, 6.0)
	var most := ceili(6.0 / GroundTravel.STRIDE) + GroundTravel.CLOSER_LOOKS + 1
	assert_true(path.size() <= most, "%d strides" % path.size())
	assert_almost_eq(path[-1].x, 6.0, 0.02)


func test_only_enemies_it_could_be_pushed_past_are_looked_at() -> void:
	# From and to metres at which he would stand in an enemy, nearest first.
	var far := Vector2(58.0, 61.0)
	var at_end := Vector2(5.0, 7.0)
	var touching := Vector2(6.5, 9.0)
	assert_almost_eq(DodgeRoom.longest_way(6.0, [far]), 6.0)
	assert_almost_eq(DodgeRoom.longest_way(6.0, [at_end, far]), 7.0)
	assert_almost_eq(DodgeRoom.longest_way(6.0, [at_end, touching, far]), 9.0)
	assert_almost_eq(DodgeRoom.longest_way(6.0, [Vector2(1.0, 3.0)]), 6.0)


func test_beside_a_crab_on_a_slope() -> void:
	# The worked examples of spec 0006, up and down hill.
	for degrees: float in [15.0, -15.0, 30.0]:
		for want: Array in [[5.6, 6.9], [6.4, 5.1]]:
			var player := await _open(120, degrees)
			var up := tan(deg_to_rad(degrees))
			var crab := stage.spawn(CRAB, Vector3(want[0], want[0] * up + 0.1, 0))
			crab.brain.aggro_range = 0.0
			await stage.ticks(20)
			await _blink()
			var label := "%+.0f degrees, crab at %.1f" % [degrees, want[0]]
			assert_almost_eq(player.global_position.x, want[1], 0.1, label)
			await _check_stands(label)


func test_up_and_down_the_old_road_in_slieve_morne() -> void:
	# Real ground: a height map in 1 m cells with the zone's own walls and navmesh.
	var zone: Node3D = (load_once(ZONE) as PackedScene).instantiate()
	var low := Vector3(57.67, 9.81, -190.33)
	var up := Vector3.RIGHT.rotated(Vector3.UP, TAU * 3 / 8)
	for hz in TICK_RATES:
		var player := await _open(hz, 0.0)
		_floor().queue_free()
		stage.add_child(zone)
		player.global_position = low
		await stage.seconds(0.5)
		var heights: Array[float] = []
		for way: Vector3 in [up, -up]:
			var from := player.global_position
			player.dodge.reset()
			stage.aim_at(from + way * 20.0)
			await _blink()
			var gone := player.global_position - from
			var label := "%d Hz, toward %s" % [hz, way.snappedf(0.1)]
			assert_almost_eq(Vector2(gone.x, gone.z).length(), BLINK.distance, 0.1, label)
			heights.append(gone.y)
			await _check_stands(label)
		assert_true(heights[0] > 0.8, "%d Hz: up the hill, %.2f m" % [hz, heights[0]])
		assert_almost_eq(heights[1], -heights[0], 0.05, "%d Hz: and back down" % hz)
		stage.remove_child(zone)
	zone.free()


func test_a_mob_far_down_the_line_changes_nothing_in_ballywrack() -> void:
	# Two crabs where the end was once picked from ground 60 m away.
	var zone: Node3D = (load_once(COAST) as PackedScene).instantiate()
	var player := await _open(120, 0.0)
	_floor().queue_free()
	stage.add_child(zone)
	player.global_position = Vector3(59.58, 13.64, -39.58)
	await stage.seconds(0.5)
	var from := player.global_position
	var near := stage.spawn(CRAB, from + Vector3(0, 0.2, 5.99))
	var far := stage.spawn(CRAB, from + Vector3(0, 0, 60))
	for crab: Node3D in [near, far]:
		crab.brain.aggro_range = 0.0
	far.set_physics_process(false)
	# The camera has to look down on this high ground for a cursor to exist.
	stage.camera.position.y += 30.0
	stage.aim_at(from + Vector3(0, 0, 20))
	await stage.seconds(0.2)
	await _blink()
	assert_almost_eq(player.global_position.z - from.z, 5.99 + 1.3, 0.05)


func _open(hz: int, degrees: float) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	_floor().rotation.z = deg_to_rad(degrees)
	stage.player.dodge_data = BLINK
	stage.aim_at(Vector3(20, 0, 0))
	await stage.settle()
	stage.hurry(8)
	await stage.seconds(0.3)
	stage.aim_at(stage.player.global_position + Vector3(20, 0, 0))
	return stage.player


func _blink() -> void:
	await stage.tap(&"dodge")
	while stage.player.dodge.is_running():
		await stage.ticks(1)


## He is on the ground where he appeared: no drop, no pop up, no slide.
func _check_stands(label: String) -> void:
	var at := stage.player.global_position
	await stage.seconds(0.3)
	var moved := stage.player.global_position - at
	assert_true(moved.length() < 0.03, "%s: then moves %s" % [label, moved])
	assert_true(stage.player.is_on_floor(), label + ": stands")


func _floor() -> StaticBody3D:
	return stage.get_child(0) as StaticBody3D


## Ground whose height depends on x only, in half-metre cells like a zone's.
func _add_hills(height: Callable) -> void:
	var map := HeightMapShape3D.new()
	map.map_width = 81
	map.map_depth = 81
	var heights := PackedFloat32Array()
	for z in 81:
		for x in 81:
			heights.append(height.call((x - 40) * 0.5) * 2.0)
	map.map_data = heights
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = map
	shape.scale = Vector3.ONE * 0.5
	body.add_child(shape)
	stage.add_child(body)


## A thick slab across the way, its near face at x on the ground, leaning back.
func _add_wall(x: float, lean: float) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1, 12, 12)
	shape.position.x = 0.5
	wall.add_child(shape)
	wall.position = Vector3(x, x * tan(_floor().rotation.z), 0)
	wall.rotation.z = -deg_to_rad(lean)
	stage.add_child(wall)
