extends "res://tests/test_case.gd"
## The melee chaser's numbers and rules 2, 3, 4 and 8 of spec 0007 (#12): the
## real player and the real chaser at 60 and 120 ticks a second.

const Formulas := preload("res://tools/design/fundamentals/combat_math.gd")
const DATA := preload("res://data/enemies/chaser.tres")
const CHASER := "res://scenes/world/mobs/melee_chaser.tscn"
const RATES: Array[int] = [60, 120]
const NEAR := Vector3(0, 0, -1.5)

var stage: CombatStage
var chaser: MeleeChaser
## Ticks since the chaser appeared, and the ticks its wind-ups and blows came on.
var tick := 0
var warned: Array[int] = []
var struck: Array[int] = []
var landed := 0


func after_each() -> void:
	await CombatStage.close(stage)
	stage = null


func _open(hz: int, at := NEAR) -> void:
	await CombatStage.close(stage)
	stage = CombatStage.create(tree, Player.ControlScheme.WASD_MOUSE_AIM, hz)
	await stage.settle()
	stage.player.health.life_regen_per_second = 0.0
	stage.hurry(8)
	tick = 0
	warned.clear()
	struck.clear()
	landed = 0
	stage.ticked.connect(func() -> void: tick += 1)
	chaser = stage.spawn(CHASER, at) as MeleeChaser
	chaser.brain.state_changed.connect(
		func(state: ChaserBrain.State) -> void:
			if state == ChaserBrain.State.WINDUP:
				warned.append(tick)
	)
	chaser.struck.connect(
		func(hit: bool) -> void:
			struck.append(tick)
			landed += int(hit)
	)


func _until(events: Array[int], count := 1) -> void:
	for i in stage.hz * 10:
		if events.size() >= count:
			return
		await stage.ticks(1)
	fail("it never happened")


func test_the_data_holds_the_numbers_of_the_spec() -> void:
	assert_almost_eq(DATA.windup_time, 0.6)
	assert_almost_eq(DATA.rest_time, 1.0)
	assert_almost_eq(DATA.strike_radius, 1.0)
	assert_almost_eq(DATA.strike_ahead, 1.4)
	assert_almost_eq(DATA.attack_range, 1.6)
	assert_almost_eq(DATA.move_speed, 3.5)
	assert_almost_eq(DATA.notice_range, 12.0)
	var table := Formulas.load_tunables()
	var interval: float = table["mobs"]["roles"]["chaser"]["attack_interval"]
	assert_almost_eq(DATA.windup_time + DATA.rest_time, interval, 0.001, "one blow each interval")


func test_life_and_damage_come_from_the_fundamentals() -> void:
	await _open(60)
	assert_almost_eq(chaser.health.max_life, 80.0, 0.001)
	assert_almost_eq(chaser.health.life, 80.0, 0.001)
	assert_almost_eq(chaser.hit_radius, 0.4)
	await _until(struck)
	assert_almost_eq(stage.player.health.max_life - stage.player.health.life, 10.0, 0.001)
	var older: MeleeChaser = (load(CHASER) as PackedScene).instantiate()
	older.level = 11
	older.position = Vector3(30, 0, 0)
	stage.add_child(older)
	var table := Formulas.load_tunables()
	assert_almost_eq(older.health.life, Formulas.mob_life(table, 11, "chaser"), 0.001)
	assert_almost_eq(older.attack_damage, Formulas.mob_hit(table, 11, "chaser"), 0.001)


func test_blows_keep_a_steady_rhythm() -> void:
	for hz in RATES:
		await _open(hz)
		_make_endless()
		await _until(struck, 5)
		for i in 5:
			var label := "%d Hz, blow %d" % [hz, i + 1]
			assert_eq(struck[i] - warned[i], roundi(0.6 * hz), label + ": the warning")
			if i > 0:
				var apart := struck[i] - struck[i - 1]
				assert_true(absi(apart - roundi(1.6 * hz)) <= 2, "%s: %d ticks" % [label, apart])


func test_hitting_it_never_brings_the_next_blow_sooner() -> void:
	for hz in RATES:
		await _open(hz)
		_make_endless()
		await _until(struck)
		await stage.seconds(0.1)
		chaser.take_hit(1.0, Vector3.ZERO)
		chaser.push_away(Vector3.ZERO, 1.0)
		await _until(warned, 2)
		var wait := warned[1] - struck[0]
		var label := "%d Hz: next wind-up after %d ticks" % [hz, wait]
		assert_true(wait >= hz and wait <= hz + 2, label)


func test_after_a_flinch_it_follows_at_once() -> void:
	await _open(60)
	_make_endless()
	await _until(struck)
	chaser.take_hit(1.0, Vector3.ZERO)
	stage.player.global_position = Vector3(0, 0, 4)
	await stage.seconds(0.5)
	assert_true(chaser.global_position.z > NEAR.z + 0.7, "it walks after him")


func test_what_you_see_is_what_hits() -> void:
	for hz in RATES:
		for i in 8:
			var way := Vector3.BACK.rotated(Vector3.UP, i * PI / 4)
			if i == 4:
				# That way stands the chaser itself.
				continue
			for gap: float in [0.95, 1.05]:
				await _open(hz)
				await _until(warned)
				var circle := chaser.global_position + Vector3(0, 0, 1.4)
				await stage.ticks(roundi(0.6 * hz) - 1)
				assert_eq(struck.size(), 0)
				stage.player.global_position = circle + way * gap
				await stage.ticks(2)
				assert_eq(struck.size(), 1)
				var label := "%d Hz, %.2f m from the middle, way %d" % [hz, gap, i]
				assert_eq(landed, int(gap < 1.0), label)
				var hurt := stage.player.health.life < stage.player.health.max_life
				assert_eq(hurt, gap < 1.0, label)


func test_the_ring_shows_the_circle_and_never_follows_the_hero() -> void:
	for hz in RATES:
		await _open(hz)
		await _until(warned)
		var ring := chaser._ring
		var circle := chaser.global_position + Vector3(0, 0, 1.4)
		assert_true(ring.visible, "from the first tick")
		assert_almost_eq(_strength(ring._fill), 0.10, 0.01, "the light style")
		assert_almost_eq((ring._line.mesh as TorusMesh).outer_radius, 1.0)
		stage.player.global_position = Vector3(5, 0, 2)
		var at := chaser.global_position
		var facing := 0.0
		while struck.is_empty():
			facing = chaser.rotation.y
			assert_true(ring.visible)
			assert_true(MeleeChaser.planar_distance(ring.global_position, circle) < 0.01)
			await stage.ticks(1)
		assert_eq(landed, 0, "he left it")
		assert_false(ring.visible, "gone with the blow")
		assert_almost_eq(chaser.global_position, at, 0.01)
		assert_almost_eq(absf(angle_difference(facing, PI)), 0.0, 0.01, "facing it")


func test_it_turns_to_the_circle_at_one_speed_within_the_time() -> void:
	for hz in RATES:
		await _open(hz, Vector3(0, 0, -30))
		await stage.ticks(1)
		chaser.rotation.y = 0.0
		chaser.global_position = NEAR
		chaser.brain.step(0.0, 1.5)
		chaser.brain.step(0.0, 1.5)
		var turns: Array[float] = []
		var last := 0.0
		for i in roundi(0.15 * hz):
			await stage.ticks(1)
			turns.append(absf(angle_difference(last, chaser.rotation.y)))
			last = chaser.rotation.y
		assert_almost_eq(absf(angle_difference(0.0, last)), PI, 0.01, "%d Hz: right round" % hz)
		for turn in turns:
			assert_almost_eq(turn, PI / turns.size(), 0.01, "%d Hz: steadily" % hz)


func test_a_wall_stops_the_blow() -> void:
	for thick: bool in [false, true]:
		await _open(60)
		await _until(warned)
		if thick:
			var wall := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(4, 3, 0.1)
			shape.shape = box
			wall.add_child(shape)
			wall.position = Vector3(0, 1.5, -0.75)
			stage.add_child(wall)
		await _until(struck)
		assert_eq(landed, int(not thick))


func test_a_dead_hero_is_left_alone() -> void:
	for hz in RATES:
		await _open(hz)
		var third := stage.spawn(CHASER, Vector3(0, 0, 1.5)) as MeleeChaser
		await _until(warned)
		var second := stage.spawn(CHASER, Vector3(5, 0, 0)) as MeleeChaser
		await stage.ticks(5)
		assert_eq(second.brain.state, ChaserBrain.State.CHASE)
		third.take_hit(1.0, Vector3.ZERO)
		third.brain.stagger()
		stage.player.take_hit(9999.0, Vector3.ZERO)
		await stage.ticks(1)
		for mob: MeleeChaser in [chaser, second, third]:
			assert_eq(mob.brain.state, ChaserBrain.State.IDLE, "%d Hz" % hz)
		assert_false(chaser._ring.visible)
		await stage.seconds(0.7)
		assert_eq(struck.size(), 0, "no blow on the body")


func test_what_breaks_a_windup_takes_the_ring_away() -> void:
	for kill: bool in [true, false]:
		await _open(60)
		await _until(warned)
		await stage.ticks(5)
		chaser.take_hit(1.0, Vector3.ZERO)
		assert_true(chaser._ring.visible, "a plain hit leaves it")
		if kill:
			chaser.take_hit(9999.0, Vector3.ZERO)
		else:
			chaser.push_away(Vector3.ZERO, 1.0, true)
		assert_false(chaser._ring.visible, "on the same tick")
		await stage.seconds(0.7)
		assert_eq(struck.size(), 0)


func test_a_normal_ring_is_lighter_than_a_heavy_one_and_both_have_a_dark_edge() -> void:
	var ring := AttackRing.new()
	tree.root.add_child(ring)
	# Line width, line strength and fill strength in spec 0007.
	var looks := {
		AttackRing.Style.NORMAL: [0.04, 0.75, 0.10], AttackRing.Style.HEAVY: [0.07, 0.9, 0.45]
	}
	for style: AttackRing.Style in looks:
		ring.warn(Vector3.ZERO, 1.5, 0.6, style)
		var look: Array = looks[style]
		var line := ring._line.mesh as TorusMesh
		var outer := ring._outer_edge.mesh as TorusMesh
		var inner := ring._inner_edge.mesh as TorusMesh
		assert_almost_eq(line.outer_radius, 1.5, 0.001, "red ends where the blow does")
		assert_almost_eq(line.outer_radius - line.inner_radius, look[0], 0.001)
		assert_almost_eq(outer.inner_radius, line.outer_radius, 0.001)
		assert_almost_eq(inner.outer_radius, line.inner_radius, 0.001)
		for edge: TorusMesh in [outer, inner]:
			assert_almost_eq(edge.outer_radius - edge.inner_radius, 0.03, 0.001)
		assert_almost_eq(_strength(ring._line), look[1], 0.01)
		assert_almost_eq(_strength(ring._fill), look[2], 0.01)
		for edge: MeshInstance3D in [ring._outer_edge, ring._inner_edge]:
			assert_almost_eq(_strength(edge), 0.7, 0.01)
			var colour := (edge.material_override as StandardMaterial3D).albedo_color
			assert_true(colour.get_luminance() < 0.05, "near black")
	ring.free()


func _strength(part: MeshInstance3D) -> float:
	return (part.material_override as StandardMaterial3D).albedo_color.a


func _make_endless() -> void:
	for health: Health in [stage.player.health, chaser.health]:
		health.base_life = 1000000.0
		health.stamina = 0
		health.restore_full()
