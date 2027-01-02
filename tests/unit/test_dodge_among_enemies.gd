extends "res://tests/test_case.gd"
## Dodges through, onto and next to enemies (spec 0006, rules 4 to 7, issue
## #217): the real player and the real mobs at 60 and 120 ticks a second.

const FREE_CLOCK := true
const TICK_RATES: Array[int] = [60, 120]
## Tick rate and control scheme.
const SETUPS: Array[Array] = [[60, 0], [60, 1], [120, 0], [120, 1]]
const LEAP := preload("res://data/dodges/warrior_leap.tres")
const DASH := preload("res://data/dodges/ranger_dash.tres")
const BLINK := preload("res://data/dodges/mage_blink.tres")
const DODGES: Array[DodgeData] = [LEAP, DASH, BLINK]
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce_mob.tscn"
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const HERO_RADIUS := 0.4

var stage: CombatStage
var scheme := Player.ControlScheme.WASD_MOUSE_AIM


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_a_dodge_goes_through_an_enemy_and_leaves_it_be() -> void:
	for setup in SETUPS:
		var hz := _use(setup)
		for data in DODGES:
			for path: String in [CHASER, CRAB]:
				# As near as a mob stands when it winds up.
				var near := 1.5 if path == CHASER else 1.9
				var player := await _open(hz, data)
				var mob := stage.spawn(path, Vector3(near, 0, 0))
				var label := "%s, %s, %d Hz, scheme %d" % [data.kind, mob.name, hz, scheme]
				await _until_windup(mob)
				var from := player.global_position
				var at := mob.global_position
				await stage.tap(&"dodge")
				while player.dodge.is_running():
					await stage.ticks(1)
				var gone := player.global_position - from
				assert_almost_eq(gone.x, data.distance, 0.02, label + ": full distance")
				await stage.seconds(0.3)
				var moved := mob.global_position - at
				assert_true(moved.length() < 0.01, "%s: it moved %s" % [label, moved])
				await stage.seconds(0.4)
				assert_eq(player.health.life, player.health.max_life, label + ": no harm")


func test_something_too_big_to_pass_stops_a_dash_and_a_leap() -> void:
	for setup in SETUPS:
		var hz := _use(setup)
		for data in DODGES:
			# Head on, and off centre, where a wall would let the hero slide along.
			for aside: float in [0.0, 0.7]:
				var player := await _open(hz, data)
				var boss := stage.spawn(CRAB, Vector3(3, 0, aside))
				var label := "%s, %d Hz, %.1f m off centre" % [data.kind, hz, aside]
				_stand_still(boss)
				boss.set(&"hit_radius", 1.1)
				var shape := boss.get_node(^"CollisionShape3D") as CollisionShape3D
				shape.shape = shape.shape.duplicate()
				(shape.shape as CapsuleShape3D).radius = 1.1
				(shape.shape as CapsuleShape3D).height = 2.4
				await stage.tap(&"dodge")
				await stage.seconds(0.8)
				if data == BLINK:
					assert_almost_eq(player.global_position.x, 6.0, 0.02, label + ": passes")
					continue
				var gap := _gap(player, boss)
				assert_true(absf(gap) <= 0.05, "%s: stops at its edge, %.2f m" % [label, gap])
				var x := 3.0 - sqrt(1.5 * 1.5 - aside * aside)
				assert_almost_eq(player.global_position.x, x, 0.08, label + ": and there")


func test_a_dodge_never_ends_inside_an_enemy() -> void:
	for setup in SETUPS:
		var hz := _use(setup)
		for data in DODGES:
			for path: String in [CHASER, HORSE, CRAB]:
				var offsets: Array[Vector3] = [
					Vector3.ZERO,
					Vector3(-1.0, 0, 0),
					Vector3(-0.5, 0, 0),
					Vector3(0.5, 0, 0),
					Vector3(1.0, 0, 0),
					Vector3(0, 0, 0.5),
					Vector3(0, 0, 1.0),
				]
				for offset in offsets:
					await _check_clear_end(hz, data, path, offset)


func test_the_shorter_change_wins() -> void:
	# The two worked examples of spec 0006.
	for setup in SETUPS:
		var hz := _use(setup)
		for want: Array in [[5.6, 6.9], [6.4, 5.1]]:
			var player := await _open(hz, BLINK)
			_stand_still(stage.spawn(CRAB, Vector3(want[0], 0, 0)))
			await stage.tap(&"dodge")
			await stage.seconds(0.4)
			assert_almost_eq(player.global_position.x, want[1], 0.02, "%d Hz" % hz)


func test_a_longer_dodge_never_goes_through_a_wall_or_into_the_next_enemy() -> void:
	for blocker: String in ["wall", "crab"]:
		for data in DODGES:
			var player := await _open(120, data)
			# Alone, the longer way round this crab would be the nearer one.
			_stand_still(stage.spawn(CRAB, Vector3(data.distance - 0.3, 0, 0)))
			if blocker == "wall":
				_add_wall(Vector3(data.distance + 1.0, 0, 0), 0.0)
			else:
				_stand_still(stage.spawn(CRAB, Vector3(data.distance + 1.6, 0, 0)))
			await stage.tap(&"dodge")
			await stage.seconds(0.9)
			var label := "%s, %s behind" % [data.kind, blocker]
			assert_almost_eq(player.global_position.x, data.distance - 1.6, 0.03, label)


func test_among_a_whole_pack_it_goes_back_to_the_nearest_clear_spot() -> void:
	var player := await _open(120, BLINK)
	for x: float in [3.0, 5.0, 7.0, 9.0]:
		_stand_still(stage.spawn(CRAB, Vector3(x, 0, 0)))
	await stage.tap(&"dodge")
	await stage.seconds(0.4)
	assert_almost_eq(player.global_position.x, 1.7, 0.03)


func test_he_steps_out_of_an_enemy_a_wall_slid_him_into() -> void:
	# Along this wall the Dash ends near (2.4, 0, 2.6). Between him and the open,
	# the shortest way out leads into the wall; else it is a straight one.
	for hz in TICK_RATES:
		for at: Vector3 in [Vector3(2.2, 0, 3.0), Vector3(2.6, 0, 3.0), Vector3(2.0, 0, 2.2)]:
			await _check_step_out(hz, at)


func test_in_a_corner_he_waits_instead_of_walking_on_the_spot() -> void:
	var player := await _open(120, DASH)
	_add_wall(Vector3(0.6, 0, 0), deg_to_rad(45.0))
	_add_wall(Vector3(2.6, 0, 2.0), deg_to_rad(-45.0))
	_stand_still(stage.spawn(CHASER, Vector3(1.6, 0, 2.0)))
	await stage.tap(&"dodge")
	await stage.seconds(0.6)
	assert_almost_eq(player.current_speed(), 0.0, 0.01)
	Input.action_press(&"move_left")
	await stage.seconds(0.5)
	assert_eq(player.get_collision_exceptions().size(), 0, "a key still walks him out")


func test_surrounded_he_walks_out_once_and_does_not_shake() -> void:
	for path: String in [CHASER, CRAB]:
		for count: int in [2, 3, 4]:
			var player := await _open(120, DASH)
			await stage.tap(&"dodge")
			await stage.ticks(20)
			var ring: Array[Node3D] = []
			for i in count:
				var away := Vector3(0.7, 0, 0).rotated(Vector3.UP, TAU * i / count)
				var mob := stage.spawn(path, Vector3(5, 0, 0) + away)
				# Only the hero matters here: they may stand in each other.
				mob.set_physics_process(false)
				ring.append(mob)
			while player.dodge.is_running():
				await stage.ticks(1)
			var walked := 0.0
			for i in 120:
				var before := player.global_position
				await stage.ticks(1)
				walked += player.global_position.distance_to(before)
			var label := "%d of %s" % [count, path.get_file()]
			for mob in ring:
				assert_true(_gap(player, mob) >= -0.01, label + ": out of all of them")
			assert_true(walked < 2.5, "%s: walked %.1f m" % [label, walked])
			assert_eq(player.current_speed(), 0.0, label + ": stands")


func test_a_walking_hero_is_never_held_in_an_enemy() -> void:
	var player := await _open(120, DASH)
	await stage.tap(&"dodge")
	await stage.ticks(20)
	for i in 4:
		var away := Vector3(0.7, 0, 0).rotated(Vector3.UP, TAU * i / 4)
		stage.spawn(CHASER, Vector3(5, 0, 0) + away).set_physics_process(false)
	Input.action_press(&"move_up")
	while player.dodge.is_running():
		await stage.ticks(1)
	var from := player.global_position
	await stage.seconds(0.5)
	assert_true(player.global_position.distance_to(from) > 2.0, "walks off")
	assert_true(player.current_speed() < player.move_speed + 0.01, "at his own speed")


func test_an_enemy_freed_while_passed_leaves_nothing_behind() -> void:
	var player := await _open(120, DASH)
	var chaser := stage.spawn(CHASER, Vector3(1.5, 0, 0))
	await stage.tap(&"dodge")
	await stage.ticks(5)
	assert_eq(player.get_collision_exceptions().size(), 1)
	chaser.free()
	assert_eq(player.get_collision_exceptions().size(), 0)
	await stage.seconds(0.5)
	assert_almost_eq(player.global_position.x, 5.0, 0.02)


func test_leap_lands_with_a_shove_that_breaks_a_windup() -> void:
	for setup in SETUPS:
		var hz := _use(setup)
		for at: Vector3 in [Vector3(6.0, 0, 0), Vector3(4.8, 0, 1.2), Vector3(3.6, 0, 0)]:
			var player := await _open(hz, LEAP)
			var chaser := stage.spawn(CHASER, at) as MeleeChaser
			chaser.move_speed = 0.0
			var label := "%d Hz, chaser at %s" % [hz, at]
			await stage.tap(&"dodge")
			while not player.dodge.happens_now(&"land"):
				if chaser.brain.state == ChaserBrain.State.IDLE:
					chaser.brain.step(0.0, 0.0)
				if chaser.brain.state == ChaserBrain.State.CHASE:
					chaser.brain.step(0.0, 0.0)
				await stage.ticks(1)
			var state := chaser.brain.state
			assert_eq(state, ChaserBrain.State.FLINCH, label + ": broken off as he lands")
			await stage.seconds(0.2)
			var pushed := MeleeChaser.planar_distance(at, chaser.global_position)
			assert_almost_eq(pushed, 1.0, 0.05, label + ": pushed")
			assert_eq(player.health.life, player.health.max_life, label + ": its blow never lands")
			assert_eq(chaser.health.life, chaser.health.max_life, label + ": no damage")


func test_a_bruiser_stands_firm_under_a_leap() -> void:
	for hz in TICK_RATES:
		await _open(hz, LEAP)
		var crab := stage.spawn(CRAB, Vector3(6.6, 0, 0)) as CreatureMob
		crab.move_speed = 0.0
		crab.turn_speed = 100.0
		await stage.seconds(0.1)
		crab.brain.attack_range = 7.0
		await _until_windup(crab)
		await stage.tap(&"dodge")
		await stage.seconds(0.6)
		assert_eq(crab.brain.state, ChaserBrain.State.WINDUP, "%d Hz: its attack goes on" % hz)
		assert_almost_eq(crab.global_position.x, 6.6, 0.01, "%d Hz: stands firm" % hz)


## A dodge toward an enemy whose middle is this far from the full distance.
func _check_clear_end(hz: int, data: DodgeData, path: String, offset: Vector3) -> void:
	var player := await _open(hz, data)
	var at := Vector3(data.distance, 0, 0) + offset
	var mob := stage.spawn(path, at)
	_stand_still(mob)
	await stage.ticks(2)
	var label := "%s, %s %s off, %d Hz" % [data.kind, mob.name, offset, hz]
	await stage.tap(&"dodge")
	while player.dodge.is_running():
		await stage.ticks(1)
	var gap := _gap(player, mob)
	assert_true(gap >= -0.01, "%s: %.2f m inside it" % [label, -gap])
	assert_almost_eq(player.global_position.z, 0.0, 0.01, label + ": still straight")
	if data != LEAP or path != CHASER:
		assert_almost_eq(mob.global_position, at, 0.01, label + ": not moved")


## Sets the control scheme for the next stages and returns the tick rate.
func _use(setup: Array) -> int:
	scheme = setup[1]
	return setup[0]


func _check_step_out(hz: int, at: Vector3) -> void:
	var player := await _open(hz, DASH)
	_add_wall(Vector3(0.6, 0, 0), deg_to_rad(45.0))
	var chaser := stage.spawn(CHASER, at)
	_stand_still(chaser)
	var label := "%d Hz, chaser at %s" % [hz, at]
	await stage.tap(&"dodge")
	while player.dodge.is_running():
		await stage.ticks(1)
	assert_true(_gap(player, chaser) < -0.1, label + ": the slide does end in it")
	var before := player.global_position
	await stage.ticks(1)
	var step := player.global_position.distance_to(before)
	assert_true(step <= player.move_speed / hz + 0.001, label + ": a step, no jump")
	assert_true(step > 0.01, label + ": at once")
	await stage.seconds(0.3)
	assert_true(_gap(player, chaser) >= -0.01, label + ": out of it")
	assert_almost_eq(player.current_speed(), 0.0, 0.01, label + ": and stands")
	assert_almost_eq(chaser.global_position, at, 0.01, label + ": not pushed")
	assert_eq(player.get_collision_exceptions().size(), 0, label + ": solid again")


func _open(hz: int, data: DodgeData) -> Player:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, scheme, hz)
	stage.player.dodge_data = data
	stage.aim_at(Vector3(20, 0, 0))
	await stage.settle()
	# Every tick stays as long as it was; there are just more of them a second.
	stage.hurry(8)
	return stage.player


func _until_windup(mob: Node3D) -> void:
	for i in stage.hz * 2:
		if mob.brain.state == ChaserBrain.State.WINDUP:
			return
		await stage.ticks(1)
	fail("%s never winds up" % mob.name)


## It neither walks nor attacks.
func _stand_still(mob: Node3D) -> void:
	mob.brain.aggro_range = 0.0


func _gap(player: Player, mob: Node3D) -> float:
	var apart := MeleeChaser.planar_distance(player.global_position, mob.global_position)
	return apart - HERO_RADIUS - MeleeAim.radius_of(mob)


## A long wall whose near face passes this point.
func _add_wall(at: Vector3, yaw: float) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(0.2, 3, 30)
	shape.position = Vector3(0.1, 1.5, 0)
	wall.add_child(shape)
	wall.position = at
	wall.rotation.y = yaw
	stage.add_child(wall)
