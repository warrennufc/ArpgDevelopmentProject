extends "res://tests/test_case.gd"
## A mob finds its neighbours without looking at everyone (#299), and finds
## exactly those it found by looking at everyone.

const DATA := preload("res://data/enemies/chaser.tres")
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const DUMMY := "res://scenes/world/mobs/training_dummy.tscn"
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
## Twice the mobs take a little over twice the time. With physics between them, or
## the squares filled for every mob anew, it was three times or more.
const MOST_GROWTH := 2.8

var stage: CombatStage


func before_each() -> void:
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, 120)
	await stage.settle()


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func test_it_finds_the_same_mobs_as_looking_at_everyone() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 299
	var mobs: Array[Node3D] = []
	for i in 40:
		# Both sides of zero, where squares are easy to get wrong.
		var at := Vector3(rng.randf_range(-6, 6), rng.randf_range(0, 2), rng.randf_range(-6, 6))
		mobs.append(stage.spawn(CRAB if i % 5 == 0 else CHASER, at))
		mobs[-1].set_physics_process(false)
	(mobs[3] as MeleeChaser).take_hit(INF, Vector3.ZERO)
	var crowd := MobCrowd.of(tree)
	# Less than a tick's walk since the squares were filled.
	for mob in mobs:
		mob.position += Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	(mobs[4] as MeleeChaser).take_hit(INF, Vector3.ZERO)
	var pairs := 0
	for gap: float in [0.0, 0.7, 6.0]:
		for mob in mobs:
			var wanted: Array[Node3D] = []
			for other in MeleeAim.living(tree):
				var apart := MeleeChaser.planar_distance(mob.global_position, other.global_position)
				if other != mob and apart - MeleeAim.radius_of(other) < gap:
					wanted.append(other)
			var found := crowd.within(mob.global_position, gap, mob)
			assert_eq(found.size(), wanted.size(), "within %.1f m" % gap)
			assert_true(wanted.all(func(other: Node3D) -> bool: return other in found))
			pairs += wanted.size()
	assert_true(pairs > 100, "they do stand close together")


func test_it_knows_who_came_and_went_since_the_tick_began() -> void:
	var first := stage.spawn(CHASER, Vector3(5, 0, 0))
	assert_eq(MobCrowd.of(tree).within(Vector3(5, 0, 0), 1.0), [first] as Array[Node3D])
	var second := stage.spawn(CHASER, Vector3(6, 0, 0))
	assert_eq(MobCrowd.of(tree).within(Vector3(5, 0, 0), 1.0, first), [second] as Array[Node3D])
	second.free()
	assert_true(MobCrowd.of(tree).within(Vector3(5, 0, 0), 1.0, first).is_empty())


func test_in_a_big_crowd_each_looks_only_at_those_around_it() -> void:
	var mobs: Array[Node3D] = []
	for i in 144:
		# As close as they can stand.
		mobs.append(stage.spawn(CHASER, Vector3(i % 12, 0, floori(i / 12.0)) * 0.85))
		mobs[-1].set_physics_process(false)
	var crowd := MobCrowd.of(tree)
	var most := 0
	for mob in mobs:
		var here := Vector2(mob.global_position.x, mob.global_position.z)
		most = maxi(most, crowd._look_at(here, 0.7 + 0.4 + MobCrowd.DRIFT).size())
	assert_true(most > 8, "its neighbours at least")
	assert_true(most <= 60, "%d of 144" % most)


func test_a_tight_crowd_never_overlaps_and_holds_its_ground_in_a_wind_up() -> void:
	for hz: int in [60, 120]:
		await _reopen(hz)
		var mobs := _ring_of(30)
		var stood: Dictionary[MeleeChaser, Vector3] = {}
		var deepest := 0.0
		var moved := 0.0
		# The start of a wind-up, in which it may still glide to its place.
		var glides := 0.12 / DATA.windup_time
		var began: Dictionary[MeleeChaser, Vector3] = {}
		var glided := 0.0
		stage.hurry(4)
		for i in 10 * hz:
			if i % 20 == 0:
				mobs[i / 20 % mobs.size()].push_away(stage.player.global_position, 1.0)
			await stage.ticks(1)
			for mob in mobs:
				if mob.brain.state != ChaserBrain.State.WINDUP:
					began.erase(mob)
				elif not began.has(mob):
					began[mob] = mob.global_position
				else:
					glided = maxf(glided, mob.global_position.distance_to(began[mob]))
				if mob.brain.windup_share() < glides:
					stood.erase(mob)
				elif not stood.has(mob):
					stood[mob] = mob.global_position
				else:
					moved = maxf(moved, mob.global_position.distance_to(stood[mob]))
			if i % 4 == 0:
				deepest = maxf(deepest, _deepest(mobs))
		print("  %d Hz: deepest overlap %.3f m, moved in a wind-up %.3f m" % [hz, deepest, moved])
		assert_true(deepest < 0.03, "%d Hz: %.3f m into each other" % [hz, deepest])
		assert_true(glided < 0.18, "%d Hz: glided %.3f m" % [hz, glided])
		assert_true(moved < 0.01, "%d Hz: shoved %.3f m in a wind-up" % [hz, moved])


func test_nobody_is_pushed_into_a_dummy_a_crab_or_another_beside_a_wall() -> void:
	for hz: int in [60, 120]:
		for path: String in [DUMMY, CRAB, CHASER]:
			await _reopen(hz)
			stage.player.global_position = Vector3(0, 0, 20)
			var wall := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			(shape.shape as BoxShape3D).size = Vector3(20, 3, 0.2)
			wall.add_child(shape)
			wall.position = Vector3(0, 1.5, -0.55)
			stage.add_child(wall)
			var pushed := stage.spawn(CHASER, Vector3.ZERO) as MeleeChaser
			var other := stage.spawn(path, Vector3(1.6, 0, 0.45))
			other.set_physics_process(false)
			await stage.ticks(3)
			# Off the wall at a slant, and on into the other one.
			for from: Vector3 in [Vector3(-1, 0, 0.5), Vector3(-1, 0, 0), Vector3(-1, 0, -0.5)]:
				pushed.push_away(pushed.global_position + from, 1.0)
				await stage.seconds(0.2)
				var gap := MeleeAim.edge_distance(pushed.global_position, other) - 0.4
				var label := "%s %d Hz: %.3f m" % [path.get_file(), hz, gap]
				assert_true(gap > -0.02, label + " inside it")
				assert_true(pushed.global_position.x > 0.05, label + ": it was pushed")


func test_twice_the_chasers_take_about_twice_the_time() -> void:
	_make_him_undying()
	# 20 and 40 take turns, so a machine that is busy for a second slows both (#431).
	# Each chaser is timed by itself. One long measurement of all 40 is interrupted
	# more often than one of 20, and would look slower on a busy machine.
	var counts: Array[int] = [20, 40]
	var took: Array[Array] = [[], []]
	for turn in 8:
		var which := turn % 2
		var mobs := _ring_of(counts[which])
		stage.hurry(8)
		await stage.seconds(2.0)
		stage.hurry(1)
		for i in 30:
			await stage.ticks(1)
			MobCrowd._now = null
			for k in mobs.size():
				var start := Time.get_ticks_usec()
				mobs[k]._physics_process(0.0001)
				var time := Time.get_ticks_usec() - start
				if took[which].size() <= k:
					took[which].append(PackedInt64Array())
				took[which][k].append(time)
		for mob in mobs:
			mob.free()
	var times: Array[float] = [_sum_of_medians(took[0]), _sum_of_medians(took[1])]
	print("  20 chasers %.2f ms, 40 chasers %.2f ms" % [times[0] / 1000.0, times[1] / 1000.0])
	assert_true(times[1] < times[0] * MOST_GROWTH, "%.1f times" % (times[1] / times[0]))


## What a tick costs when nothing interrupts it, in microseconds.
func _sum_of_medians(took: Array) -> float:
	var sum := 0.0
	for times: PackedInt64Array in took:
		times.sort()
		sum += times[times.size() / 2]
	return sum


func _reopen(hz: int) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	_make_him_undying()


func _make_him_undying() -> void:
	stage.player.health.base_life = 1000000.0
	stage.player.health.stamina = 0
	stage.player.health.restore_full()


## Chasers all round the hero, in three rows.
func _ring_of(count: int) -> Array[MeleeChaser]:
	var mobs: Array[MeleeChaser] = []
	for i in count:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / count)
		mobs.append(stage.spawn(CHASER, way * (5.0 + i % 3)) as MeleeChaser)
	return mobs


func _deepest(mobs: Array[MeleeChaser]) -> float:
	var deepest := 0.0
	for i in mobs.size():
		for j in i:
			var apart := MeleeChaser.planar_distance(
				mobs[i].global_position, mobs[j].global_position
			)
			deepest = maxf(deepest, 0.8 - apart)
	return deepest
