extends "res://tests/test_case.gd"
## "Weight" in spec 0007 (#410): the chaser, the crab and the water-horse notice,
## gather speed, turn and come to rest, at 60 and 120 ticks a second.

const FREE_CLOCK := true
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const CRAB := "res://scenes/world/mobs/shellback_crab_mob.tscn"
const HORSE := "res://scenes/world/mobs/each_uisce_mob.tscn"
const MOBS: Array[String] = [CHASER, CRAB, HORSE]
const DATA := preload("res://data/enemies/chaser.tres")
const RATES: Array[int] = [60, 120]
## The spec's table: notice_time, speed_up, stop_brake, and the most it glides into its
## wind-up with the hero standing and with the hero running at it.
const TABLE := {
	CHASER: [0.3, 14.0, 35.0, 0.18, 0.18],
	CRAB: [0.3, 7.0, 20.0, 0.10, 0.15],
	HORSE: [0.3, 6.0, 20.0, 0.10, 0.63],
}
const HERO_SPEED := 6.0

var stage: Ticker
var prey: Prey
var mob: CharacterBody3D
var hz := 60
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
	assert_eq([DATA.notice_time, DATA.speed_up, DATA.stop_brake], TABLE[CHASER].slice(0, 3))
	for path: String in [CRAB, HORSE]:
		var creature := (load(path) as PackedScene).instantiate() as CreatureMob
		var row := [creature.notice_time, creature.speed_up, creature.stop_brake]
		assert_eq(row, TABLE[path].slice(0, 3), path.get_file())
		assert_eq([creature.slow_down, creature.arrive_speed], [12.0, 2.0])
		assert_eq([creature.full_speed_within, creature.no_speed_from], [30.0, 90.0])
		creature.free()


func test_it_notices_him_then_gathers_speed() -> void:
	for path in MOBS:
		for rate in RATES:
			await _open(path, rate, Vector3(0, 0, -11))
			mob.rotation.y = 0.5
			var label := _label(path)
			var last := 0.0
			var noticed := roundi(float(TABLE[path][0]) * hz)
			var full := -1
			for i in hz * 2:
				var before := mob.global_position
				await _ticks(1)
				var speed := _way(before).length() * hz
				if i < noticed:
					assert_almost_eq(speed, 0.0, 0.001, label + ": stands and looks")
				if i == noticed - 1:
					assert_true(absf(mob.rotation.y) < 0.1, label + ": has turned to him")
				var most: float = TABLE[path][1] / hz
				assert_true(speed - last <= most + 0.01, "%s: +%.2f" % [label, speed - last])
				last = speed
				if full < 0 and speed >= _speed() * 0.99:
					full = i + 1
			var due := noticed + roundi(_speed() / float(TABLE[path][1]) * hz)
			assert_true(absi(full - due) <= 2, "%s: full at tick %d, not %d" % [label, full, due])


func test_a_slowed_one_gathers_speed_as_much_slower() -> void:
	for path in MOBS:
		await _open(path, 60, Vector3(0, 0, -11))
		mob.set(&"move_speed", _speed() / 2.0)
		await _ticks(20)
		var before := mob.global_position
		await _ticks(1)
		# 21 ticks, of which it stood for the first 18.
		var due := float(TABLE[path][1]) / 2.0 * 3.0 / 60.0
		assert_almost_eq(_way(before).length() * hz, due, 0.01, _label(path))


func test_with_him_suddenly_behind_it_it_turns_before_it_runs_back() -> void:
	# Close to straight behind, body and path could go round opposite ways. He has just
	# crossed in front of it, so its body lags a little behind its path.
	for path: String in [CHASER, HORSE]:
		for rate in RATES:
			for aside: float in [0.0, 1.0, 3.0, 8.0, -8.0]:
				await _open(path, rate, Vector3(0, 0, -11))
				await _ticks(roundi(1.3 * hz))
				for i in roundi(0.1 * hz):
					prey.global_position.x += HERO_SPEED * 3.0 / hz
					await _ticks(1)
				var back := mob.global_basis.z.rotated(Vector3.UP, deg_to_rad(aside)) * 5.0
				prey.global_position = mob.global_position + back
				var worst := 0.0
				for i in hz * 2:
					var before := mob.global_position
					await _ticks(1)
					var way := _way(before)
					if way.length() * hz > 1.0:
						var off := angle_difference(mob.rotation.y, Player.facing_yaw(way))
						worst = maxf(worst, absf(rad_to_deg(off)))
				var label := (
					"%s, %d degrees aside: %.0f off its nose" % [_label(path), aside, worst]
				)
				assert_true(worst <= (60.0 if path == CHASER else 45.0), label)
				var left := MeleeChaser.planar_distance(mob.global_position, prey.global_position)
				assert_true(left < 3.0, label + ", and it came after him")


func test_a_horse_turns_on_the_spot_to_somebody_behind_it() -> void:
	for rate in RATES:
		await _open(HORSE, rate, Vector3(0, 0, 8))
		var beside := 0
		for i in hz * 2:
			await _ticks(1)
			var way := Player.direction_to_target(mob.global_position, prey.global_position, 0.0)
			var off := absf(angle_difference(mob.rotation.y, Player.facing_yaw(way)))
			if off > PI / 2:
				beside += 1
				assert_almost_eq(mob.global_position.z, 0.0, 0.001, "%d Hz: it stands" % hz)
		assert_true(beside > 0.3 * hz and mob.global_position.z > 1.0, "then it goes")
	var weight := MobWeight.new()
	for row: Array in [[0.0, 1.0], [30.0, 1.0], [-60.0, 0.5], [90.0, 0.0], [170.0, 0.0]]:
		assert_almost_eq(weight.nose_share(deg_to_rad(row[0])), row[1], 0.001)


func test_a_crab_loses_its_speed_before_it_goes_the_other_way() -> void:
	await _open(CRAB, 120, Vector3(0, 0, -11))
	await _ticks(roundi(1.3 * hz))
	prey.global_position = mob.global_position + Vector3(0, 0, 5)
	var before := mob.global_position
	await _ticks(1)
	var last := _way(before) * hz
	var facing := mob.rotation.y
	for i in hz / 2:
		before = mob.global_position
		await _ticks(1)
		var now := _way(before) * hz
		assert_true((now - last).length() <= 12.0 / hz + 0.02, "no jump")
		last = now
		var turned := absf(angle_difference(facing, mob.rotation.y))
		assert_true(turned < 0.2, "it runs back sideways and doesn't turn round")
	assert_true(last.z > 2.0, "and then it does")


func test_it_glides_to_rest_and_the_circle_counts_from_there() -> void:
	for path in MOBS:
		for rate in RATES:
			for runs: bool in [false, true]:
				await _open(path, rate, Vector3(0, 0, -11))
				var label := "%s, hero %s" % [_label(path), "runs at it" if runs else "stands"]
				await _ticks(roundi(1.2 * hz))
				while _brain().state != ChaserBrain.State.WINDUP:
					if runs:
						prey.global_position.z += HERO_SPEED / hz
					await _ticks(1)
				# Its first tick is over: what it glided in that one counts too.
				var glide := _walk().moved.length() / hz
				var at := mob.global_position
				var circle: Vector3 = mob.get(&"_strike_at")
				await _ticks(roundi(0.12 * hz) if not runs else roundi(0.3 * hz))
				glide += MeleeChaser.planar_distance(at, mob.global_position)
				var most: float = TABLE[path][4 if runs else 3]
				assert_true(glide <= most + 0.005, "%s: glides %.3f m" % [label, glide])
				# With him running at it, the crab is still turning its claws on him, and stands.
				assert_true(glide > 0.0 or (runs and path == CRAB), label + ": no dead stop")
				var rest := mob.global_position
				await _ticks(5)
				assert_almost_eq(mob.global_position, rest, 0.001, label + ": at rest")
				assert_eq(mob.get(&"_strike_at"), circle, label + ": the circle stays")
				var ahead := MeleeChaser.planar_distance(rest, circle)
				assert_almost_eq(ahead, _strike_ahead(), 0.02, label)
				if not runs:
					var gap := MeleeChaser.planar_distance(rest, prey.global_position)
					assert_true(gap <= _reach() + 0.001, "%s: stands %.3f m off" % [label, gap])
					assert_true(gap > _reach() - 0.07, "%s: stands %.3f m off" % [label, gap])


func test_one_held_by_a_wall_never_strikes_early() -> void:
	for rate in RATES:
		await _open(CHASER, rate, Vector3(0, 0, -5))
		# Too low to be felt ahead (#438), so it runs into it. It stops the body a
		# hair nearer than where a running one may begin its wind-up, between two steps.
		var stops: float = {60: 1.74, 120: 1.76}[rate]
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(40, 0.28, 0.2)
		shape.shape = box
		wall.add_child(shape)
		wall.position = Vector3(0, 0.14, -5 + stops - 0.382 - 0.1)
		stage.add_child(wall)
		var fastest := 0.0
		var held := 0
		for i in hz * 4:
			var before := mob.global_position
			await _ticks(1)
			var speed := _way(before).length() * hz
			fastest = maxf(fastest, speed)
			held += 1 if fastest > 1.0 and speed < 0.1 else 0
			if held >= 0.15 * hz or _brain().state == ChaserBrain.State.WINDUP:
				break
		var gap := MeleeChaser.planar_distance(mob.global_position, prey.global_position)
		assert_true(fastest > _speed() * 0.95, "it comes at a run, %.2f m/s" % fastest)
		assert_almost_eq(gap, stops, 0.01, "it pushes against the wall")
		assert_eq(_brain().state, ChaserBrain.State.CHASE, "%d Hz" % hz)


func test_one_that_comes_free_gathers_speed_again() -> void:
	for path in MOBS:
		for rate in RATES:
			await _open(path, rate, Vector3(0, 0, -11))
			var pen := _pen_in(3.0)
			_brain().hear_call(0.0)
			await _ticks(hz * 3)
			pen.free()
			var last := 0.0
			for i in hz:
				var before := mob.global_position
				await _ticks(1)
				var speed := _way(before).length() * hz
				var most := MobWeight.PUSHES if last < 0.05 else 0.0
				most += float(TABLE[path][1]) / hz + 0.05
				assert_true(speed - last <= most, "%s: +%.2f" % [_label(path), speed - last])
				last = speed
			assert_true(last > _speed() * 0.9, _label(path) + ": and it goes")


func test_one_that_walks_round_him_is_no_nearer_for_its_speed() -> void:
	for rate in RATES:
		await _open(CHASER, rate, Vector3(0, 0, -11))
		await _ticks(hz)
		prey.global_position = mob.global_position + Vector3(0, 0, -1.7)
		_walk().velocity = Vector3(3.5, 0, 0)
		_walk().moved = _walk().velocity
		await _ticks(1)
		assert_eq(_brain().state, ChaserBrain.State.CHASE, "its glide goes past him")
	var weight := MobWeight.new()
	weight.velocity = Vector3(0, 0, -3.5)
	weight.moved = weight.velocity
	var straight := weight.closes_in(0.01, Vector3.ZERO, Vector3(0, 0, -5))
	assert_almost_eq(straight, weight.glide(0.01).length(), 0.0001)
	assert_eq(weight.closes_in(0.01, Vector3.ZERO, Vector3(5, 0, 0)), 0.0)


func test_a_push_at_a_run_moves_it_no_farther_than_the_push() -> void:
	for rate in RATES:
		await _open(CHASER, rate, Vector3(0, 0, -11))
		await _ticks(hz)
		var chaser := mob as MeleeChaser
		var at := mob.global_position
		chaser.take_hit(1.0, at + Vector3.BACK)
		chaser.push_away(at + Vector3.BACK, 0.5)
		await _ticks(roundi(0.2 * hz))
		assert_almost_eq(_way(at), Vector3(0, 0, -0.5), 0.01, "%d Hz" % hz)
		at = mob.global_position
		while chaser.brain.state == ChaserBrain.State.FLINCH:
			at = mob.global_position
			await _ticks(1)
		assert_almost_eq(_way(at).length() * hz, 14.0 / hz, 0.01, "then it starts afresh")


func test_a_hero_who_appears_beside_it_has_time() -> void:
	for path in MOBS:
		for rate in RATES:
			await _open(path, rate, Vector3(0, 0, -1.0 if path == CHASER else -1.9))
			await _ticks(roundi(0.9 * hz) - 1)
			assert_eq(prey.blows, 0, _label(path))
			await _ticks(roundi(0.5 * hz) + 2)
			assert_eq(prey.blows, 1, _label(path) + ": then it strikes")


func test_a_hit_from_afar_wakes_a_creature() -> void:
	for path: String in [CRAB, HORSE]:
		for share: float in [0.01, 0.5]:
			await _open(path, 60, Vector3(0, 0, -15))
			var creature := mob as CreatureMob
			await _ticks(10)
			assert_eq(creature.brain.state, ChaserBrain.State.IDLE, "too far to notice him")
			creature.take_hit(creature.health.max_life * share, prey.global_position, true)
			await _ticks(5)
			assert_almost_eq(mob.global_position.z, 0.0, 0.001, "not at once")
			await _ticks(hz * 3)
			assert_true(mob.global_position.z < -1.0, "%s, %.2f of its life" % [path, share])


func _open(path: String, rate: int, hero_at: Vector3) -> void:
	await _close()
	hz = rate
	Engine.physics_ticks_per_second = hz
	stage = Ticker.new()
	stage.process_physics_priority = 100000
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	stage.add_child(ground)
	prey = Prey.new()
	prey.position = hero_at
	prey.add_to_group(&"player")
	tree.root.add_child(stage)
	mob = (load(path) as PackedScene).instantiate()
	stage.add_child(mob)
	# It falls the last hair to the ground before anyone is there.
	await _ticks(5)
	mob.global_position = Vector3(0, mob.global_position.y, 0)
	stage.add_child(prey)


## Four walls so close round it that it can only push against them.
func _pen_in(height: float) -> StaticBody3D:
	var pen := StaticBody3D.new()
	var out: float = mob.get(&"hit_radius") + 0.11
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.2, height, 0.2) + side.cross(Vector3.UP).abs() * out * 2.0
		shape.shape = box
		shape.position = mob.global_position + side * out + Vector3.UP * height / 2.0
		pen.add_child(shape)
	stage.add_child(pen)
	return pen


func _close() -> void:
	if stage != null:
		# A tick may still be busy with it.
		await tree.process_frame
		stage.free()
	stage = null


func _ticks(count: int) -> void:
	for i in count:
		await stage.ticked


func _way(from: Vector3) -> Vector3:
	return (mob.global_position - from) * Vector3(1, 0, 1)


func _brain() -> ChaserBrain:
	return mob.get(&"brain")


func _walk() -> MobWeight:
	return mob.get(&"_weight")


func _speed() -> float:
	return mob.get(&"move_speed")


func _reach() -> float:
	return _brain().attack_range


func _strike_ahead() -> float:
	if mob is MeleeChaser:
		return DATA.strike_ahead
	var at := (mob as CreatureMob).creature.data.find_move(&"attack").strike_point
	return Vector2(at.x, at.z).length()


func _label(path: String) -> String:
	return "%s %d Hz" % [path.get_file().get_basename(), hz]
