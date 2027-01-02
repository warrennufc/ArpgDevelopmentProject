extends "res://tests/test_case.gd"
## A fall out of the world brings the hero back to the zone's start; a zone that goes
## deep doesn't (#266). The stage's own floor lies far below everything here.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
const THICK := 1.0

var stage: CombatStage
var returns: Array[int] = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


## Ends with the hero standing at the zone's start, at this height above the floor.
func _open(hz: int, height: float) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.CLICK_TO_MOVE, hz)
	await stage.settle()
	_block(Vector3(0, height, 0), Vector3(6, THICK, 6))
	await stage.ticks(2)
	var hero := stage.player
	hero.global_position = Vector3(0, height, 0)
	hero.vitals.respawn_point = hero.global_position
	await stage.ticks(4)
	assert_true(hero.is_on_floor(), "stands at the start")
	returns = []
	hero.vitals.respawned.connect(func() -> void: returns.append(Engine.get_physics_frames()))
	stage.hurry(8)
	return hero


## A box whose top is centred on a place.
func _block(top: Vector3, size: Vector3, tilt := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.rotation.z = -tilt
	body.position = top - body.basis.y * size.y / 2.0
	stage.add_child(body)


## A slope down along +x from the start's edge, and the ledge at its foot.
func _slope_down(height: float, drop: float) -> void:
	var tilt := deg_to_rad(30.0)
	var run := drop / tan(tilt)
	var middle := Vector3(3.0 + run / 2.0, height - drop / 2.0, 0)
	_block(middle, Vector3(drop / sin(tilt), THICK, 6), tilt)
	_block(Vector3(3.0 + run + 2.0, height - drop, 0), Vector3(4, THICK, 6))


## Walks him along +x and returns the lowest he got.
func _walk(hero: Player, to_x: float, time: float) -> float:
	var lowest := hero.global_position.y
	hero.set_move_target(Vector3(to_x, 0, 0))
	for i in ceili(time * stage.hz):
		await stage.ticks(1)
		lowest = minf(lowest, hero.global_position.y)
		if not hero.has_move_target() and hero.is_on_floor():
			break
	return lowest


func test_walking_down_a_deep_zone_never_moves_him() -> void:
	for hz in TICK_RATES:
		var hero: Player = await _open(hz, 60.0)
		_slope_down(60.0, 20.0)
		await stage.ticks(2)
		var foot := 3.0 + 20.0 / tan(deg_to_rad(30.0)) + 2.0
		await _walk(hero, foot, 12.0)
		assert_eq(returns.size(), 0, "%d Hz: sent back" % hz)
		var there := Vector3(foot, 40.0, 0)
		assert_almost_eq(hero.global_position, there, 0.3, "%d Hz: at the bottom" % hz)


func test_falling_off_the_world_down_there_still_brings_him_back() -> void:
	for hz in TICK_RATES:
		var hero: Player = await _open(hz, 60.0)
		_slope_down(60.0, 20.0)
		await stage.ticks(2)
		var lowest: float = await _walk(hero, 100.0, 12.0)
		var label := "%d Hz: lowest %.1f m" % [hz, lowest]
		assert_eq(returns.size(), 1, label + ", brought back once")
		assert_almost_eq(hero.global_position, hero.vitals.respawn_point, 0.05, label)
		assert_true(lowest > 40.0 - hero.vitals.fall_limit - 1.0, label + ": soon")
		assert_true(lowest < 40.0 - hero.vitals.fall_limit + 1.0, label + ": not too soon")


func test_a_drop_he_survives_counts_from_where_he_lands() -> void:
	for hz in TICK_RATES:
		var hero: Player = await _open(hz, 60.0)
		_block(Vector3(11, 52, 0), Vector3(16, THICK, 6))
		_block(Vector3(27, 44, 0), Vector3(16, THICK, 6))
		await stage.ticks(2)
		await _walk(hero, 29.0, 9.0)
		assert_eq(returns.size(), 0, "%d Hz: sent back" % hz)
		assert_almost_eq(hero.global_position.y, 44.0, 0.05, "%d Hz: two drops down" % hz)


func test_a_fall_from_high_above_the_start_brings_him_back_once() -> void:
	for hz in TICK_RATES:
		var hero: Player = await _open(hz, 60.0)
		# The start lies lower than where he falls, by more than the limit, and he is put
		# back a little above its ground.
		hero.vitals.respawn_point = Vector3(-20, 40.5, 0)
		_block(Vector3(-20, 40, 0), Vector3(6, THICK, 6))
		await stage.ticks(2)
		await _walk(hero, 100.0, 5.0)
		await stage.seconds(1.0)
		assert_eq(returns.size(), 1, "%d Hz: brought back once" % hz)
		assert_almost_eq(hero.global_position, Vector3(-20, 40, 0), 0.05, "%d Hz" % hz)


func test_a_start_set_before_his_first_tick_sends_nobody_away() -> void:
	for height: float in [-20.0, 60.0]:
		await _open(120, 60.0)
		_block(Vector3(50, height, 0), Vector3(6, THICK, 6))
		var late: Player = CombatStage.PLAYER.instantiate()
		late.position = Vector3(50, height + 0.3, 0)
		late.get_node(^"Vitals").set(&"respawn_point", Vector3(0, height, 0))
		stage.add_child(late)
		await stage.seconds(0.5)
		assert_almost_eq(late.global_position.x, 50.0, 0.05, "at %.0f m" % height)


func test_put_down_on_ground_far_below_he_stays_there() -> void:
	for hz in TICK_RATES:
		var hero: Player = await _open(hz, 60.0)
		_block(Vector3(50, 20, 0), Vector3(6, THICK, 6))
		await stage.ticks(2)
		# As a tool or a waypoint does it, from standing.
		hero.global_position = Vector3(50, 20.3, 0)
		await stage.seconds(0.5)
		assert_eq(returns.size(), 0, "%d Hz: sent back" % hz)
		assert_almost_eq(hero.global_position, Vector3(50, 20, 0), 0.05, "%d Hz" % hz)
