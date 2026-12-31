extends "res://tests/test_case.gd"
## Rules 5 to 8 and 10 of spec 0007 (#12): chasers surround the hero, strike one
## after another, wake each other and give up. Real player, real ticks.

const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const DATA := preload("res://data/enemies/chaser.tres")
const RATES: Array[int] = [60, 120]
const FIGHT_SECONDS := 20.0
const LEAST_BLOWS := 8

var stage: CombatStage
var chasers: Array[MeleeChaser] = []
var tick := 0
## Blows each chaser landed, and the ticks of all blows and wind-ups.
var blows: Dictionary[MeleeChaser, int] = {}
var landed_at: Array[int] = []
var warned_at: Array[int] = []


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null
	chasers.clear()
	blows.clear()


func test_the_data_holds_the_pack_numbers_of_the_spec() -> void:
	assert_almost_eq(DATA.turn_gap, 0.15)
	assert_almost_eq(DATA.call_range, 6.0)
	assert_almost_eq(DATA.call_delay, 0.2)
	assert_almost_eq(DATA.forget_range, 20.0)
	assert_almost_eq(DATA.forget_time, 3.0)
	assert_almost_eq(DATA.block_gap, 0.3)
	assert_almost_eq(DATA.block_degrees, 70.0)
	assert_almost_eq(DATA.stuck_distance, 0.6)
	assert_almost_eq(DATA.stuck_time, 1.0)
	assert_almost_eq(DATA.keep_side_time, 0.5)
	assert_almost_eq(DATA.bend_speed, 600.0)


func test_seven_from_one_side_all_reach_him_and_strike_in_turn() -> void:
	for fight in 6:
		await _surround(60, fight)
	await _surround(120, 0)


func test_a_crab_in_the_way_holds_nobody_up() -> void:
	for fight in 3:
		await _open(60)
		stage.spawn(CRAB, Vector3(0, 0, -2.6))
		_spawn_arc(7, fight)
		await _fight()
		_check_everyone_strikes("with a crab, fight %d" % fight)


func test_nobody_waits_behind_a_body() -> void:
	await _open(60)
	_spawn_arc(7, 2)
	chasers.sort_custom(
		func(a: MeleeChaser, b: MeleeChaser) -> bool:
			return a.position.length() < b.position.length()
	)
	await stage.seconds(1.0)
	var front: MeleeChaser = chasers.pop_front()
	front.corpse_time = 1000.0
	front.take_hit(INF, Vector3.ZERO)
	assert_eq(front.collision_layer, 0, "nobody bumps into it")
	await _fight()
	_check_everyone_strikes("with one dead in front")


func test_a_hit_from_afar_wakes_it_and_it_calls_the_near_ones() -> void:
	for hz in RATES:
		await _open(hz)
		var hit := _spawn(Vector3(0, 0, -14))
		var near := _spawn(Vector3(5, 0, -14))
		var far := _spawn(Vector3(-7, 0, -14))
		# Hears the one that was called, but not the one that called.
		var next_to_near := _spawn(Vector3(10, 0, -14))
		await stage.seconds(0.3)
		for mob in chasers:
			assert_eq(mob.brain.state, ChaserBrain.State.IDLE, "nobody noticed him")
		hit.take_hit(1.0, Vector3.ZERO)
		await stage.seconds(0.15)
		assert_eq(near.brain.state, ChaserBrain.State.IDLE, "%d Hz: not at once" % hz)
		await stage.seconds(0.1)
		assert_eq(near.brain.state, ChaserBrain.State.CHASE, "%d Hz: it joins" % hz)
		await stage.seconds(0.3)
		assert_eq(hit.brain.state, ChaserBrain.State.CHASE, "%d Hz: it comes" % hz)
		assert_eq(far.brain.state, ChaserBrain.State.IDLE, "7 m is too far to hear")
		assert_eq(next_to_near.brain.state, ChaserBrain.State.IDLE, "one call, no chain")


func test_one_killed_from_afar_by_a_single_hit_still_calls_the_near_ones() -> void:
	for hz in RATES:
		await _open(hz)
		var hit := _spawn(Vector3(0, 0, -14))
		var near := _spawn(Vector3(5, 0, -14))
		var far := _spawn(Vector3(-7, 0, -14))
		await stage.seconds(0.3)
		hit.take_hit(INF, Vector3.ZERO)
		assert_eq(hit.brain.state, ChaserBrain.State.DEAD)
		await stage.seconds(0.15)
		assert_eq(near.brain.state, ChaserBrain.State.IDLE, "%d Hz: not at once" % hz)
		await stage.seconds(0.1)
		assert_eq(near.brain.state, ChaserBrain.State.CHASE, "%d Hz: it joins" % hz)
		assert_eq(far.brain.state, ChaserBrain.State.IDLE, "7 m is too far to hear")


func test_one_that_was_already_awake_does_not_call_as_it_dies() -> void:
	await _open(60)
	var awake := _spawn(Vector3(0, 0, -14))
	awake.brain.hear_call(0.0)
	var beside := _spawn(Vector3(5, 0, -14))
	await stage.ticks(2)
	assert_eq(awake.brain.state, ChaserBrain.State.CHASE)
	awake.take_hit(INF, Vector3.ZERO)
	await stage.seconds(0.4)
	assert_eq(beside.brain.state, ChaserBrain.State.IDLE)


func test_noticing_him_calls_too_but_not_through_a_wall() -> void:
	await _open(60)
	var wall := _wall(Vector3(0, 1.5, -5), Vector3(6, 3, 0.2))
	var hidden := _spawn(Vector3(0, 0, -10))
	var beside := _spawn(Vector3(0, 0, -14))
	await stage.seconds(0.5)
	assert_eq(hidden.brain.state, ChaserBrain.State.IDLE, "it can't see him")
	assert_eq(beside.brain.state, ChaserBrain.State.IDLE)
	wall.free()
	await stage.seconds(0.3)
	assert_eq(hidden.brain.state, ChaserBrain.State.CHASE)
	assert_eq(beside.brain.state, ChaserBrain.State.CHASE, "called")


func test_it_remembers_him_within_20_metres_and_gives_up_beyond() -> void:
	for hz in RATES:
		await _open(hz)
		var mob := _spawn(Vector3(0, 0, -5))
		await stage.seconds(0.2)
		mob.move_speed = 0.0
		stage.player.global_position = Vector3(0, 0, 10)
		mob.take_hit(1.0, Vector3.ZERO)
		await stage.seconds(4.0)
		assert_eq(mob.brain.state, ChaserBrain.State.CHASE, "%d Hz: 15 m, after a flinch" % hz)
		for trip in 2:
			stage.player.global_position = Vector3(0, 0, 16)
			await stage.seconds(2.0)
			stage.player.global_position = Vector3(0, 0, 10)
			await stage.seconds(0.5)
			assert_eq(mob.brain.state, ChaserBrain.State.CHASE, "%d Hz: he came back" % hz)
		stage.player.global_position = Vector3(0, 0, 16)
		await stage.seconds(2.9)
		assert_eq(mob.brain.state, ChaserBrain.State.CHASE, "%d Hz: not yet" % hz)
		await stage.seconds(0.2)
		assert_eq(mob.brain.state, ChaserBrain.State.IDLE, "%d Hz: 21 m for 3 s" % hz)
		mob.move_speed = DATA.move_speed
		var at := mob.global_position
		var facing := mob.rotation.y
		stage.player.global_position = Vector3(16, 0, 8)
		await stage.seconds(0.5)
		assert_almost_eq(mob.global_position, at, 0.01, "it stays where it is")
		assert_almost_eq(mob.rotation.y, facing, 0.001, "and doesn't watch him")


func test_a_dead_hero_who_comes_back_far_away_is_left_alone() -> void:
	await _open(60)
	for at: Vector3 in [Vector3(0, 0, -1.5), Vector3(1.5, 0, 0), Vector3(0, 0, -6)]:
		_spawn(at)
	await stage.seconds(0.4)
	stage.player.take_hit(INF, Vector3.ZERO)
	await stage.ticks(2)
	stage.player.global_position = Vector3(0, 0, 15)
	stage.player.health.restore_full()
	await stage.seconds(1.0)
	assert_eq(landed_at.size(), 0)
	for mob in chasers:
		assert_eq(mob.brain.state, ChaserBrain.State.IDLE)


func test_whoever_waited_longest_goes_first() -> void:
	var turns := AttackTurns.new()
	turns.advance(1, 0.05)
	assert_true(turns.take(10, 0.15), "nobody before it")
	turns.advance(2, 0.05)
	assert_false(turns.take(20, 0.15), "too soon")
	for at in [3, 4]:
		turns.advance(at, 0.05)
		var third := turns.take(30, 0.15)
		assert_false(third, "20 has waited longer")
		if at == 3:
			assert_false(turns.take(20, 0.15), "0.10 s is still too soon")
		else:
			assert_true(turns.take(20, 0.15), "0.15 s after the first")
	# One that waits and is then killed holds nobody up.
	for at in [5, 6]:
		turns.advance(at, 0.05)
		turns.advance(at, 0.05)
		turns.take(30, 0.15)
		turns.take(40, 0.15)
	turns.advance(7, 0.05)
	assert_false(turns.take(40, 0.15), "30 asked on the last tick")
	turns.advance(8, 0.05)
	assert_true(turns.take(40, 0.15), "30 is gone")


func test_it_goes_round_the_emptier_side_and_left_on_a_tie() -> void:
	var path := WalkRound.new()
	path.bend_speed = 100000.0
	var other := Node3D.new()
	tree.root.add_child(other)
	var ways := {
		Vector3(0, 0, -1): Vector3.LEFT,
		Vector3(0.3, 0, -1): Vector3.LEFT,
		Vector3(-0.3, 0, -1): Vector3.RIGHT,
		# Beside it, behind it and too far off: not in the way.
		Vector3(1, 0, -0.3): Vector3.FORWARD,
		Vector3(0, 0, 1): Vector3.FORWARD,
		Vector3(0, 0, -1.15): Vector3.FORWARD,
	}
	var others: Array[Node3D] = [other]
	for at: Vector3 in ways:
		path.stop()
		other.global_position = at
		var way := path.way(0.1, Vector3.ZERO, Vector3(0, 0, -5), 0.4, others)
		assert_almost_eq(way, ways[at], 0.001, "with one at %s" % at)
	other.global_position = Vector3(0, 0, -1)
	path.stop()
	for i in 12:
		var way := path.way(0.125, Vector3.ZERO, Vector3(0, 0, -5), 0.4, others)
		assert_almost_eq(way, Vector3.LEFT if i < 7 else Vector3.RIGHT, 0.001, "step %d" % i)
	# A gap that opens for a moment doesn't turn it back; a free path does.
	for free: int in [2, 5]:
		others.clear()
		for i in free:
			path.way(0.125, Vector3.ZERO, Vector3(0, 0, -5), 0.4, others)
		others.append(other)
		var way := path.way(0.125, Vector3.ZERO, Vector3(0, 0, -5), 0.4, others)
		assert_almost_eq(way, Vector3.RIGHT if free == 2 else Vector3.LEFT)
	other.free()


func test_a_pack_walks_in_smooth_lines() -> void:
	for hz in RATES:
		await _open(hz)
		_spawn_arc(7, 1)
		stage.player.health.base_life = 1000000.0
		stage.player.health.stamina = 0
		stage.player.health.restore_full()
		var last: Dictionary[MeleeChaser, Vector3] = {}
		var sharpest := 0.0
		for i in 5 * hz:
			await stage.ticks(1)
			for mob in chasers:
				var heading := mob._path._heading
				if last.has(mob) and last[mob] != Vector3.ZERO and heading != Vector3.ZERO:
					sharpest = maxf(sharpest, last[mob].angle_to(heading))
				last[mob] = heading
		var most := deg_to_rad(DATA.bend_speed) / hz
		assert_true(sharpest > 0.0, "they do walk round")
		assert_true(sharpest <= most + 0.01, "%d Hz: %.2f rad in a tick" % [hz, sharpest])


func test_a_spawner_waits_until_its_place_is_clear() -> void:
	await _open(60)
	var spawner := MobSpawner.new()
	spawner.mob_scene = load(CHASER)
	stage.add_child(spawner)
	await stage.seconds(1.0)
	assert_true(spawner.mob == null, "the hero stands on it")
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	await stage.seconds(3.0)
	var more := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - orphans
	assert_true(more <= 0, "waiting leaves nothing behind")
	stage.player.global_position = Vector3(3, 0, 0)
	await stage.seconds(0.4)
	assert_not_null(spawner.mob)


func test_the_test_keys_put_out_one_three_or_seven() -> void:
	var main: Node = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	for i in 5:
		await tree.physics_frame
	var player := main.get_node(^"Player") as Player
	for turn in 4:
		if turn == 3:
			# In a corner of the map, looking out.
			player.global_position = Vector3(38, 0, 38)
			player.look_at(Vector3(50, 0, 50))
			await tree.physics_frame
		for key: int in [KEY_4, KEY_5, KEY_6]:
			var count: int = {KEY_4: 1, KEY_5: 3, KEY_6: 7}[key]
			var event := InputEventKey.new()
			event.keycode = key as Key
			event.pressed = true
			(main.get_node(^"SandboxControls") as SandboxControls)._unhandled_key_input(event)
			await tree.physics_frame
			await tree.process_frame
			var out := MeleeAim.living(tree).filter(
				func(mob: Node3D) -> bool: return mob is MeleeChaser
			)
			assert_eq(out.size(), count, "only the new ones")
			for mob: MeleeChaser in out:
				var gap := MeleeChaser.planar_distance(mob.global_position, player.global_position)
				assert_true(absf(mob.global_position.y) < 0.2, "on the ground, not on a rock")
				assert_true(gap > 4.0 and gap < 10.0, "near, but not on top of him")
		player.rotation.y += TAU / 3.0
	main.free()


func _open(hz: int) -> void:
	await CombatStage.close(stage)
	chasers.clear()
	blows.clear()
	landed_at.clear()
	warned_at.clear()
	tick = 0
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	stage.player.health.life_regen_per_second = 0.0
	stage.hurry(8)
	stage.ticked.connect(func() -> void: tick += 1)


func _spawn(at: Vector3) -> MeleeChaser:
	var mob := stage.spawn(CHASER, at) as MeleeChaser
	mob.health.base_life = 1000000.0
	mob.health.stamina = 0
	mob.health.restore_full()
	chasers.append(mob)
	blows[mob] = 0
	mob.struck.connect(
		func(hit: bool) -> void:
			if hit:
				blows[mob] += 1
				landed_at.append(tick)
	)
	mob.brain.state_changed.connect(
		func(state: ChaserBrain.State) -> void:
			if state == ChaserBrain.State.WINDUP:
				warned_at.append(tick)
	)
	return mob


## Chasers 4 to 6 m away inside a 100 degree arc, none inside another.
func _spawn_arc(count: int, fight: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = fight
	while chasers.size() < count:
		var angle := deg_to_rad(rng.randf_range(-50.0, 50.0))
		var at := Vector3(0, 0, -rng.randf_range(4.0, 6.0)).rotated(Vector3.UP, angle)
		if chasers.all(func(mob: MeleeChaser) -> bool: return mob.position.distance_to(at) > 0.9):
			_spawn(at)


## An idle hero who can't die, for the length of a fight.
func _fight() -> void:
	stage.player.health.base_life = 1000000.0
	stage.player.health.stamina = 0
	stage.player.health.restore_full()
	stage.hurry(16)
	await stage.seconds(FIGHT_SECONDS)


func _surround(hz: int, fight: int) -> void:
	await _open(hz)
	_spawn_arc(7, fight)
	await _fight()
	var label := "%d Hz, fight %d" % [hz, fight]
	_check_everyone_strikes(label)
	var closest := 10000
	for i in range(1, warned_at.size()):
		closest = mini(closest, warned_at[i] - warned_at[i - 1])
	assert_true(closest >= roundi(0.15 * hz), "%s: wind-ups %d ticks apart" % [label, closest])
	var most := 0
	for first in landed_at:
		var together := landed_at.filter(
			func(at: int) -> bool: return at >= first and at - first <= roundi(0.25 * hz)
		)
		most = maxi(most, together.size())
	assert_true(most <= 2, "%s: %d blows within 0.25 s" % [label, most])


func _check_everyone_strikes(label: String) -> void:
	var counts := chasers.map(func(mob: MeleeChaser) -> int: return blows[mob])
	print("  %s: blows per chaser %s" % [label, counts])
	for count: int in counts:
		assert_true(count >= LEAST_BLOWS, "%s: one landed only %d blows" % [label, count])


func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	wall.position = at
	stage.add_child(wall)
	return wall
