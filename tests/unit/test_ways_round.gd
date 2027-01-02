extends "res://tests/test_case.gd"
## "Ways round" in spec 0007 (#438): the chaser, the crab and the water-horse get past
## posts, carts and walls to a hero who stands still, at 60 and 120 ticks a second.

const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce_mob.tscn"
const MOBS: Array[String] = [CHASER, CRAB, HORSE]
const RATES: Array[int] = [60, 120]
const WAYS := preload("res://data/enemies/ways_round.tres")
const CHASER_DATA := preload("res://data/enemies/chaser.tres")
const HERO := Vector3(0, 0, -9)
## What stands in its way: radius of a post and where, or the size of a wall.
const IN_THE_WAY := {
	"post 0.3 m": [0.3, -4.0],
	"post 0.8 m": [0.8, -4.0],
	"cart 2.2 m": [2.2, -4.5],
	"wall 4 m": [Vector3(4.0, 3.0, 0.5), -4.0],
	"low stone": [Vector3(3.0, 0.4, 1.0), -4.0],
	"hero right behind a post": [0.3, -8.3],
}

var stage: Ticker
var prey: Prey
var mob: CharacterBody3D
var hz := 60
## Wind-ups that began with something solid between the two at chest height.
var blind := 0
var _was_hz := Engine.physics_ticks_per_second


## Somebody to go after who stands where he is put and counts the blows.
class Prey:
	extends Node3D
	var blows := 0

	func take_hit(_amount: float, _from: Vector3, _heavy := false) -> bool:
		blows += 1
		return true


## Says when everybody has had their turn in a tick.
class Ticker:
	extends Node3D
	signal ticked

	func _physics_process(_delta: float) -> void:
		ticked.emit()


func after_each() -> void:
	await _close()
	Engine.physics_ticks_per_second = _was_hz


func test_the_data_holds_the_numbers_of_the_spec() -> void:
	assert_eq([WAYS.feel_ahead, WAYS.feel_lift, WAYS.keep_side_time], [1.0, 0.3, 0.5])
	assert_eq([WAYS.held_speed, WAYS.held_time], [0.5, 1.0])
	assert_eq([WAYS.ask_every, WAYS.corner_near], [0.25, 0.4])


func test_nothing_solid_keeps_it_from_him_for_long() -> void:
	for path in MOBS:
		for rate in RATES:
			await _open(path, rate)
			var open := await _time_to_blow(6.0)
			for what: String in IN_THE_WAY:
				# Head on, and a little to one side.
				for off: float in [0.0, 0.25]:
					await _open(path, rate)
					_put(IN_THE_WAY[what][0], Vector3(off, 0.0, IN_THE_WAY[what][1]))
					var time := await _time_to_blow(open + 2.0)
					var label := "%s, %s %.2f m aside" % [_label(path), what, off]
					assert_true(time < INF, label + ": not within 2 s of the open way")
					assert_eq(blind, 0, label + ": it winds up at somebody it can't see")


func test_it_goes_round_in_one_steady_line() -> void:
	for path in MOBS:
		for rate in RATES:
			for radius: float in [0.3, 0.8, 2.2]:
				await _open(path, rate, Vector3(0, 0, -11))
				_put(radius, Vector3(0.05, 0, -5.0))
				_brain().hear_call(0.0)
				var sides := PackedFloat32Array([0.0])
				var ways := PackedVector3Array()
				while _brain().state != ChaserBrain.State.WINDUP and ways.size() < 10 * 20:
					var before := mob.global_position
					for i in hz / 20:
						await _ticks(1)
						if _solid().side != sides[-1]:
							sides.append(_solid().side)
					ways.append(mob.global_position - before)
				var label := "%s, post %.1f m" % [_label(path), radius]
				# The post's middle is to its right, so it goes round by its left, once.
				assert_eq(sides.slice(0, 2), PackedFloat32Array([0.0, 1.0]), label)
				assert_true(sides.size() <= 3, "%s: sides %s" % [label, sides])
				assert_true(_wiggles(ways) <= 1, "%s: %d" % [label, _wiggles(ways)])


func test_seven_all_reach_him_past_a_post() -> void:
	await _open(CHASER, 60, Vector3.ZERO)
	_put(0.8, Vector3(0, 0, 2.6))
	var blows := PackedInt32Array()
	blows.resize(7)
	for i in 7:
		var way := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(-50.0 + i * 16.6))
		var chaser := mob as MeleeChaser if i == 0 else _spawn(CHASER) as MeleeChaser
		chaser.global_position = way * (8.0 + i % 3)
		chaser.struck.connect(func(landed: bool) -> void: blows[i] += int(landed))
		chaser.brain.hear_call(0.0)
	await _ticks(20 * hz)
	for count in blows:
		assert_true(count >= 5, "blows of each in 20 s: %s" % blows)


func test_it_follows_the_map_out_of_a_dead_end_and_past_its_edge() -> void:
	# He stands 2 m beyond the end of the map, past a wall with two arms toward it.
	# Without the map it stays between the arms.
	for path in MOBS:
		for rate in RATES:
			await _open(path, rate, Vector3(0, 0, -12))
			_put(Vector3(6, 3, 0.4), Vector3(0, 0, -5))
			for x: float in [-2.8, 2.8]:
				_put(Vector3(0.4, 3, 3), Vector3(x, 0, -3.5))
			await _lay_map()
			assert_true(await _time_to_blow(10.0) < INF, _label(path))


func test_it_feels_ahead_with_its_own_body_every_third_tick() -> void:
	for path in MOBS:
		await _open(path, 60)
		_brain().hear_call(0.0)
		await _ticks(40)
		var shape := mob.get_node(^"CollisionShape3D") as CollisionShape3D
		assert_eq(_solid()._feeler.shape, shape.shape, path)
		assert_eq(_solid()._shape_at, shape.transform, path)
	var turns: Array[int] = [0, 0, 0]
	var asks: Array[int] = [0, 0, 0, 0]
	await _open(CHASER, 60)
	for i in 60:
		var place := Vector3(20 + i % 8 * 1.1, 0, floori(i / 8.0) * 1.1)
		var one := _spawn(CHASER)
		one.global_position = place
		var solid := SolidRound.new()
		solid._get_ready(one)
		turns[solid._think_in] += 1
		asks[floori(solid._ask_in / WAYS.ask_every * 4.0)] += 1
	assert_true(turns.min() >= 8, "a crowd takes turns to feel ahead: %s" % [turns])
	assert_true(asks.min() >= 6, "and to ask the map: %s" % [asks])


func test_the_same_fight_plays_the_same_way_twice() -> void:
	for path in MOBS:
		var courses: Array[PackedVector3Array] = []
		# The second begins on another tick of the game's clock.
		for wait: int in [0, 7]:
			await _open(path, 60)
			_put(0.8, Vector3(0, 0, -4))
			await _ticks(wait)
			_brain().hear_call(0.0)
			var course := PackedVector3Array()
			for i in 5 * hz:
				await _ticks(1)
				course.append(mob.global_position)
			courses.append(course)
		assert_eq(courses[0], courses[1], path)


func test_one_held_in_a_pen_never_strikes_early() -> void:
	# The low wall of test_mob_weight.gd, but closed all round, or it would walk round.
	for rate in RATES:
		await _open(CHASER, rate, Vector3(0, 0, -1.7))
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			_put(Vector3(0.2, 0.8, 0.2) + side.cross(Vector3.UP).abs(), side * 0.51)
		_brain().hear_call(0.0)
		for i in hz * 4:
			await _ticks(1)
			if _brain().state != ChaserBrain.State.CHASE:
				break
		var gap := MeleeChaser.planar_distance(mob.global_position, prey.global_position)
		assert_true(gap > 1.68, "it pushes against its pen, %.3f m from him" % gap)
		assert_eq(_brain().state, ChaserBrain.State.CHASE, "%d Hz" % hz)


func test_one_held_as_its_wind_up_begins_stands_by_its_circle() -> void:
	# It runs into another body on the very tick before its wind-up, and that body is
	# gone on the next. It has nothing to glide with then, though it ran until now.
	for rate in RATES:
		await _open(CHASER, rate, Vector3(0, 0, -20))
		var weight: MobWeight = mob.get(&"_weight")
		_brain().hear_call(0.0)
		await _ticks(hz)
		assert_almost_eq(weight.velocity.length(), CHASER_DATA.move_speed, 0.01, "at a run")
		var crab := _spawn(CRAB)
		crab.set_physics_process(false)
		crab.global_position = mob.global_position + Vector3(0, 0, -1.302)
		await _ticks(1)
		assert_true(weight.moved.length() < 1.0, "the crab holds it")
		assert_true(weight.velocity.length() > 3.0, "and it still wants to run")
		crab.free()
		prey.global_position = mob.global_position + Vector3(0, 0, -1.55)
		var at := mob.global_position
		await _ticks(1)
		assert_eq(_brain().state, ChaserBrain.State.WINDUP, "%d Hz" % hz)
		await _ticks(roundi(0.2 * hz))
		var glide := MeleeChaser.planar_distance(at, mob.global_position)
		assert_true(glide < 0.01, "%d Hz: glides %.3f m" % [hz, glide])
		var ahead := MeleeChaser.planar_distance(mob.global_position, mob.get(&"_strike_at"))
		assert_almost_eq(ahead, CHASER_DATA.strike_ahead, 0.02, "its circle is its own")


## Seconds until the first blow, or INF after so many without one.
func _time_to_blow(longest: float) -> float:
	_brain().hear_call(0.0)
	for i in ceili(longest * hz):
		await _ticks(1)
		if prey.blows > 0:
			return float(i) / hz
	return INF


## Times its way bent more than 5 degrees to one side and then to the other.
func _wiggles(ways: PackedVector3Array) -> int:
	var changes := 0
	var last := 0.0
	for i in range(1, ways.size()):
		if ways[i].length() < 0.02 or ways[i - 1].length() < 0.02:
			continue
		var bend := rad_to_deg(ways[i - 1].signed_angle_to(ways[i], Vector3.UP))
		if absf(bend) > 5.0:
			changes += int(last * bend < 0.0)
			last = bend
	return changes


func _open(path: String, rate: int, hero_at := HERO) -> void:
	await _close()
	hz = rate
	blind = 0
	Engine.physics_ticks_per_second = hz
	stage = Ticker.new()
	stage.process_physics_priority = 100000
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	stage.add_child(ground)
	tree.root.add_child(stage)
	prey = Prey.new()
	prey.position = hero_at
	prey.add_to_group(&"player")
	stage.add_child(prey)
	mob = _spawn(path)
	await _ticks(3)


func _spawn(path: String) -> CharacterBody3D:
	var one := (load(path) as PackedScene).instantiate() as CharacterBody3D
	stage.add_child(one)
	# Nobody notices him by itself before the test is ready.
	var brain: ChaserBrain = one.get(&"brain")
	brain.aggro_range = 0.0
	brain.state_changed.connect(
		func(state: ChaserBrain.State) -> void:
			if state == ChaserBrain.State.WINDUP:
				blind += int(not MeleeChaser.no_wall_between(one, prey))
	)
	return one


## A post of this radius, or a wall of this size, on the ground.
func _put(what: Variant, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	if what is Vector3:
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = what
	else:
		shape.shape = CylinderShape3D.new()
		(shape.shape as CylinderShape3D).radius = what
		(shape.shape as CylinderShape3D).height = 3.0
	body.add_child(shape)
	body.position = at
	body.position.y = (what as Vector3).y / 2.0 if what is Vector3 else 1.5
	stage.add_child(body)


## Floor for a body of 0.5 m round that wall with its two arms, as the zones have it.
func _lay_map() -> void:
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array(
		[
			Vector3(-8, 0, 3),
			Vector3(-3.5, 0, 3),
			Vector3(3.5, 0, 3),
			Vector3(8, 0, 3),
			Vector3(-3.5, 0, -1.5),
			Vector3(3.5, 0, -1.5),
			Vector3(-8, 0, -5.7),
			Vector3(-3.5, 0, -5.7),
			Vector3(3.5, 0, -5.7),
			Vector3(8, 0, -5.7),
			Vector3(-8, 0, -10),
			Vector3(-3.5, 0, -10),
			Vector3(3.5, 0, -10),
			Vector3(8, 0, -10),
			Vector3(-8, 0, -1.5),
			Vector3(8, 0, -1.5),
			Vector3(-2.1, 0, -1.5),
			Vector3(2.1, 0, -1.5),
			Vector3(-2.1, 0, -4.3),
			Vector3(2.1, 0, -4.3),
		]
	)
	for face: Array in [
		[0, 1, 4, 14],
		[1, 2, 5, 17, 16, 4],
		[2, 3, 15, 5],
		[16, 17, 19, 18],
		[14, 4, 7, 6],
		[5, 15, 9, 8],
		[6, 7, 11, 10],
		[7, 8, 12, 11],
		[8, 9, 13, 12],
	]:
		mesh.add_polygon(PackedInt32Array(face))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = mesh
	stage.add_child(region)
	# The server builds it in a thread of its own.
	var map := stage.get_world_3d().navigation_map
	for i in 1000:
		await _ticks(1)
		if absf(NavigationServer3D.map_get_closest_point(map, prey.global_position).z + 10.0) < 0.1:
			return
		OS.delay_msec(1)
	fail("the map, which ends 2 m before him, is not there")


func _close() -> void:
	if stage != null:
		# A tick may still be busy with it.
		await tree.process_frame
		stage.free()
	stage = null


func _ticks(count: int) -> void:
	for i in count:
		await stage.ticked


func _brain() -> ChaserBrain:
	return mob.get(&"brain")


func _solid() -> SolidRound:
	return mob.get(&"_solid")


func _label(path: String) -> String:
	return "%s %d Hz" % [path.get_file().get_basename(), hz]
